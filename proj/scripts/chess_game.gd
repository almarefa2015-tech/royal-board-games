extends Node3D
## 3D chess: board, pieces, touch input, animations, AI turns and the in-game HUD.

signal exit_to_menu

const Rules = preload("res://scripts/chess_rules.gd")
const AI = preload("res://scripts/chess_ai.gd")
const Themes = preload("res://scripts/themes.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

const MODEL_PATHS := {
	1: "res://models/chess_pawn.glb",
	2: "res://models/chess_knight.glb",
	3: "res://models/chess_bishop.glb",
	4: "res://models/chess_rook.glb",
	5: "res://models/chess_queen.glb",
	6: "res://models/chess_king.glb",
}
const HEIGHTS := {1: 0.78, 2: 0.98, 3: 1.05, 4: 0.88, 5: 1.22, 6: 1.38}

var rules = Rules.new()
var ai = AI.new()
var th: Dictionary = {}
var scenes := {}

var square_nodes: Array[MeshInstance3D] = []
var frame_node: MeshInstance3D
var piece_nodes := {} # square -> Node3D
var markers: Array[Node3D] = []
var last_marks: Array[Node3D] = []

var selected := -1
var targets: Array[int] = []
var busy := false
var over := false
var human_side := 1
var thread: Thread

var env: Environment
var sky_mat: ProceduralSkyMaterial
var cam_pivot: Node3D
var camera: Camera3D

# HUD
var status_label: Label
var promo_box: PanelContainer
var pending_promos: Array[int] = []


func _ready() -> void:
	for t in MODEL_PATHS:
		scenes[t] = load(MODEL_PATHS[t])
	_build_world()
	_build_board()
	_build_hud()
	apply_theme(App.theme_id)
	new_game()


func _exit_tree() -> void:
	if thread and thread.is_started():
		thread.wait_to_finish()


# ---------------------------------------------------------------- world

func _build_world() -> void:
	env = Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-4, 5, 5)
	fill.omni_range = 18.0
	fill.light_energy = 0.6
	add_child(fill)

	cam_pivot = Node3D.new()
	add_child(cam_pivot)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 52.0
	cam_pivot.add_child(camera)
	camera.position = Vector3(0, 11.5, 7.0)
	camera.look_at_from_position(camera.position, Vector3(0, 0, 0.6), Vector3.UP)
	camera.current = true


func _build_board() -> void:
	frame_node = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(9.3, 0.36, 9.3)
	frame_node.mesh = fm
	frame_node.position = Vector3(0, -0.205, 0)
	add_child(frame_node)
	var sq_mesh := BoxMesh.new()
	sq_mesh.size = Vector3(1.0, 0.2, 1.0)
	square_nodes.clear()
	for sq in 64:
		var mi := MeshInstance3D.new()
		mi.mesh = sq_mesh
		mi.position = sq_pos(sq) + Vector3(0, -0.1, 0)
		add_child(mi)
		square_nodes.append(mi)


func apply_theme(id: int) -> void:
	App.theme_id = id
	th = Themes.build(id)
	for sq in 64:
		var r := sq >> 3
		var f := sq & 7
		square_nodes[sq].material_override = th.light if (r + f) % 2 == 1 else th.dark
	frame_node.material_override = th.frame
	sky_mat.sky_top_color = th.sky[0]
	sky_mat.sky_horizon_color = th.sky[1]
	sky_mat.ground_horizon_color = th.sky[1]
	sky_mat.ground_bottom_color = th.sky[0].darkened(0.5)
	for sq in piece_nodes:
		_paint(piece_nodes[sq], rules.board[sq] > 0)


func sq_pos(sq: int) -> Vector3:
	return Vector3((sq & 7) - 3.5, 0.0, 3.5 - (sq >> 3))


# ---------------------------------------------------------------- pieces

func _make_piece(p: int) -> Node3D:
	var t: int = abs(p)
	var holder := Node3D.new()
	var model: Node3D = scenes[t].instantiate()
	holder.add_child(model)
	var aabb := _mesh_aabb(model)
	if aabb.size.y > 0.0:
		var s: float = HEIGHTS[t] / aabb.size.y
		model.scale = Vector3(s, s, s)
		var c := aabb.get_center()
		model.position = Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
	if p < 0:
		holder.rotation.y = PI
	_paint(holder, p > 0)
	return holder


func _mesh_aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).get_aabb()
		if first:
			box = a
			first = false
		else:
			box = box.merge(a)
	if n is MeshInstance3D:
		box = (n as MeshInstance3D).get_aabb()
	return box


func _paint(holder: Node3D, white: bool) -> void:
	var m: Material = th.white if white else th.black
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m


func _spawn_all() -> void:
	for sq in piece_nodes:
		piece_nodes[sq].queue_free()
	piece_nodes.clear()
	for sq in 64:
		var p: int = rules.board[sq]
		if p != 0:
			var n := _make_piece(p)
			n.position = sq_pos(sq)
			add_child(n)
			piece_nodes[sq] = n


# ---------------------------------------------------------------- markers

func _flat_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = false
	return m


func _overlay(sq: int, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.98, 0.98)
	mi.mesh = pm
	mi.material_override = _flat_mat(c)
	mi.position = sq_pos(sq) + Vector3(0, 0.006, 0)
	add_child(mi)
	return mi


func _clear_markers() -> void:
	for m in markers:
		m.queue_free()
	markers.clear()


func _show_markers() -> void:
	_clear_markers()
	if selected < 0:
		return
	markers.append(_overlay(selected, Color(1.0, 0.85, 0.2, 0.45)))
	for to in targets:
		var mi := MeshInstance3D.new()
		var capture: bool = rules.board[to] != 0 or (rules.ep == to and abs(rules.board[selected]) == 1)
		if capture:
			var tm := TorusMesh.new()
			tm.inner_radius = 0.36
			tm.outer_radius = 0.46
			mi.mesh = tm
			mi.material_override = _flat_mat(Color(1.0, 0.25, 0.2, 0.8))
		else:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.14
			cm.bottom_radius = 0.14
			cm.height = 0.02
			mi.mesh = cm
			mi.material_override = _flat_mat(Color(0.2, 1.0, 0.5, 0.75))
		mi.position = sq_pos(to) + Vector3(0, 0.02, 0)
		add_child(mi)
		markers.append(mi)


func _mark_last(m: int) -> void:
	for n in last_marks:
		n.queue_free()
	last_marks.clear()
	if m >= 0:
		last_marks.append(_overlay(Rules.mv_from(m), Color(1.0, 0.9, 0.3, 0.25)))
		last_marks.append(_overlay(Rules.mv_to(m), Color(1.0, 0.9, 0.3, 0.35)))
	if rules.in_check(rules.side):
		last_marks.append(_overlay(rules.king_square(rules.side), Color(1.0, 0.1, 0.1, 0.5)))


# ---------------------------------------------------------------- flow

func new_game() -> void:
	if busy and thread and thread.is_started():
		return
	rules.reset()
	over = false
	selected = -1
	targets.clear()
	_clear_markers()
	_spawn_all()
	_mark_last(-1)
	human_side = 1
	_face_side(1, false)
	promo_box.visible = false
	_update_status()


func undo() -> void:
	if busy or rules.history.is_empty():
		return
	rules.undo_move()
	if App.mode == "ai" and rules.side != human_side and not rules.history.is_empty():
		rules.undo_move()
	over = false
	selected = -1
	_clear_markers()
	_spawn_all()
	var lm: int = rules.history[rules.history.size() - 1][0] if not rules.history.is_empty() else -1
	_mark_last(lm)
	if App.mode == "local":
		_face_side(rules.side, true)
	_update_status()


func _face_side(s: int, animate: bool) -> void:
	var target_y := 0.0 if s == 1 else PI
	if animate:
		var tw := create_tween()
		tw.tween_property(cam_pivot, "rotation:y", target_y, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		cam_pivot.rotation.y = target_y


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_tap(event.position)


func _tap(screen_pos: Vector2) -> void:
	if busy or over or promo_box.visible:
		return
	if App.mode == "ai" and rules.side != human_side:
		return
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return
	var t := -from.y / dir.y
	if t <= 0:
		return
	var hit := from + dir * t
	var f := int(floor(hit.x + 4.0))
	var r := int(floor(4.0 - hit.z))
	if f < 0 or f > 7 or r < 0 or r > 7:
		_select(-1)
		return
	var sq := r * 8 + f
	if selected >= 0 and sq in targets:
		var options: Array[int] = []
		for m in rules.legal_moves():
			if Rules.mv_from(m) == selected and Rules.mv_to(m) == sq:
				options.append(m)
		if options.size() > 1:
			_ask_promotion(options)
		elif options.size() == 1:
			play_move(options[0])
		return
	var p: int = rules.board[sq]
	if p != 0 and sign(p) == rules.side:
		_select(sq)
	else:
		_select(-1)


func _select(sq: int) -> void:
	selected = sq
	targets.clear()
	if sq >= 0:
		for m in rules.legal_moves():
			if Rules.mv_from(m) == sq and not targets.has(Rules.mv_to(m)):
				targets.append(Rules.mv_to(m))
	_show_markers()


func play_move(m: int) -> void:
	busy = true
	selected = -1
	targets.clear()
	_clear_markers()
	var from := Rules.mv_from(m)
	var to := Rules.mv_to(m)
	var flag := Rules.mv_flag(m)
	var promo := Rules.mv_promo(m)
	var mover: Node3D = piece_nodes.get(from)
	var cap_sq := to
	if flag & Rules.F_EP:
		cap_sq = to - 8 * rules.side
	var victim: Node3D = piece_nodes.get(cap_sq)
	var side_before: int = rules.side
	rules.make_move(m)
	piece_nodes.erase(from)
	piece_nodes.erase(cap_sq)

	var tw := create_tween()
	var dest := sq_pos(to)
	var mid := (mover.position + dest) * 0.5 + Vector3(0, 0.9, 0)
	tw.tween_property(mover, "position", mid, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(mover, "position", dest, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if victim:
		var vt := create_tween()
		vt.tween_interval(0.3)
		vt.tween_property(victim, "scale", Vector3(0.01, 0.01, 0.01), 0.2)
		vt.tween_callback(victim.queue_free)
	if flag & Rules.F_CASTLE:
		var rf := to + 1 if to > from else to - 2
		var rt := to - 1 if to > from else to + 1
		var rook: Node3D = piece_nodes.get(rf)
		piece_nodes.erase(rf)
		piece_nodes[rt] = rook
		var rtw := create_tween()
		rtw.tween_property(rook, "position", sq_pos(rt), 0.4).set_trans(Tween.TRANS_SINE)
	await tw.finished
	if promo:
		mover.queue_free()
		mover = _make_piece(promo * side_before)
		mover.position = dest
		add_child(mover)
	piece_nodes[to] = mover
	_mark_last(m)
	busy = false
	_after_move()


func _after_move() -> void:
	var state: String = rules.game_state()
	if state != "":
		over = true
		_update_status(state)
		return
	_update_status()
	if App.mode == "local":
		_face_side(rules.side, true)
	elif rules.side != human_side:
		_start_ai()


func _start_ai() -> void:
	busy = true
	status_label.text = App.t("thinking")
	thread = Thread.new()
	thread.start(_ai_work.bind(rules.copy(), App.difficulty))


func _ai_work(r, level: int) -> void:
	var m: int = ai.best_move(r, level)
	call_deferred("_ai_done", m)


func _ai_done(m: int) -> void:
	thread.wait_to_finish()
	busy = false
	if m >= 0 and not over:
		play_move(m)


func _update_status(state: String = "") -> void:
	var txt := ""
	match state:
		"checkmate":
			var winner: int = -rules.side
			if App.mode == "ai":
				txt = App.t("you_win") if winner == human_side else App.t("you_lose")
			else:
				txt = App.t("checkmate_w") if winner == 1 else App.t("checkmate_b")
		"stalemate", "fifty", "repetition":
			txt = App.t(state)
		"material":
			txt = App.t("material_draw")
		_:
			if App.mode == "ai":
				txt = App.t("your_turn")
			else:
				txt = App.t("white_turn") if rules.side == 1 else App.t("black_turn")
			if rules.in_check(rules.side):
				txt += "  —  " + App.t("check")
	status_label.text = txt


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if App.is_rtl() else Control.LAYOUT_DIRECTION_LTR
	root.theme = UiTheme.make()
	layer.add_child(root)

	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 40
	top.offset_left = 20
	top.offset_right = -20
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 34)
	top.add_child(status_label)

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -130
	bar.offset_bottom = -40
	bar.offset_left = 20
	bar.offset_right = -20
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 12)
	root.add_child(bar)
	_hud_button(bar, App.t("back"), func(): exit_to_menu.emit())
	_hud_button(bar, App.t("undo"), undo)
	_hud_button(bar, App.t("new"), new_game)
	_hud_button(bar, App.t("material"), func():
		apply_theme((App.theme_id + 1) % App.THEME_COUNT)
		App.save()
		status_label.text = App.t("t%d" % App.theme_id))

	promo_box = PanelContainer.new()
	promo_box.set_anchors_preset(Control.PRESET_CENTER)
	promo_box.visible = false
	root.add_child(promo_box)


func _hud_button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 86)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _ask_promotion(options: Array[int]) -> void:
	for c in promo_box.get_children():
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	promo_box.add_child(box)
	var title := Label.new()
	title.text = App.t("promote")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var names := {5: "queen", 4: "rook", 3: "bishop", 2: "knight"}
	for m in options:
		var pt := Rules.mv_promo(m)
		var b := Button.new()
		b.text = App.t(names[pt])
		b.custom_minimum_size = Vector2(320, 80)
		b.pressed.connect(func():
			promo_box.visible = false
			play_move(m))
		box.add_child(b)
	promo_box.visible = true
	promo_box.reset_size()
	promo_box.position = (get_viewport().get_visible_rect().size - promo_box.size) * 0.5
