extends Node3D
## 3D chess: board, pieces, touch input, animations, AI turns and the in-game HUD.

signal exit_to_menu

const Rules = preload("res://scripts/chess_rules.gd")
const AI = preload("res://scripts/chess_ai.gd")
const Themes = preload("res://scripts/themes.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Studio = preload("res://scripts/studio.gd")
const Opponent = preload("res://scripts/opponent.gd")

const MODEL_PATHS := {
	1: "res://models/chess_pawn.glb",
	2: "res://models/chess_knight.glb",
	3: "res://models/chess_bishop.glb",
	4: "res://models/chess_rook.glb",
	5: "res://models/chess_queen.glb",
	6: "res://models/chess_king.glb",
}
const HEIGHTS := {1: 0.95, 2: 1.2, 3: 1.3, 4: 1.05, 5: 1.5, 6: 1.7}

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
var table_node: MeshInstance3D
var grid_node: Node3D
var lamp: SpotLight3D
var cam_pivot: Node3D
var camera: Camera3D
var opp: Node3D
var opp_light: SpotLight3D

# HUD
var status_label: Label
var promo_box: PanelContainer
var settings_box: PanelContainer
var theme_name: Label
var top_clock: Label
var top_name: Label
var bottom_clock: Label
var bottom_name: Label
var clocks := {1: 0.0, -1: 0.0}
var view_side := 1
var hinting := false
var move_left := 0.0
var _last_tick := -1
var top_move: Label
var bottom_move: Label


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
	env = Studio.make_env()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# One lamp above the board: a pool of warm light, dark surroundings.
	lamp = SpotLight3D.new()
	lamp.position = Vector3(-10.0, 6.0, 0.5) # low side light (option D)
	lamp.look_at_from_position(lamp.position, Vector3(0, 0, 0.3), Vector3.UP)
	lamp.spot_range = 30.0
	lamp.spot_angle = 34.0
	lamp.spot_angle_attenuation = 1.6
	lamp.spot_attenuation = 0.4
	lamp.light_energy = 9.0
	lamp.light_specular = 1.6
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.shadow_enabled = false   # players said the long piece shadows make the board hard to read
	lamp.shadow_blur = 1.5
	add_child(lamp)

	cam_pivot = Node3D.new()
	add_child(cam_pivot)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 50.0
	cam_pivot.add_child(camera)
	camera.look_at_from_position(Vector3(0, 9.4, 6.2), Vector3(0, 0, 0.55), Vector3.UP)
	camera.current = true

	# Funny AI opponent sitting behind the far side of the board.
	opp = Opponent.new()
	opp.position = Vector3(0, -0.385, -6.2)
	opp.scale = Vector3.ONE * 2.5
	add_child(opp)
	opp_light = SpotLight3D.new()
	opp_light.position = Vector3(0, 5.5, -1.0)
	opp_light.look_at_from_position(opp_light.position, Vector3(0, 2.6, -6.2), Vector3.UP)
	opp_light.spot_range = 12.0
	opp_light.spot_angle = 17.0
	opp_light.spot_angle_attenuation = 2.0
	opp_light.light_energy = 0.8
	opp_light.light_color = Color(1.0, 0.93, 0.85)
	add_child(opp_light)


func _build_board() -> void:
	table_node = MeshInstance3D.new()
	var tm := PlaneMesh.new()
	tm.size = Vector2(60, 60)
	table_node.mesh = tm
	table_node.position = Vector3(0, -0.385, 0)
	add_child(table_node)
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
	lamp.light_energy = 9.0 * float(th.get("lamp", 1.0))
	_build_grid()
	table_node.material_override = th.table
	env.background_color = th.bg
	for sq in piece_nodes:
		_paint(piece_nodes[sq], rules.board[sq] > 0)


func _build_grid() -> void:
	if grid_node:
		grid_node.queue_free()
		grid_node = null
	if not th.has("grid"):
		return
	grid_node = Node3D.new()
	add_child(grid_node)
	for i in 9:
		var p := -4.0 + i
		for horizontal in [true, false]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(8.04, 0.02, 0.035) if horizontal else Vector3(0.035, 0.02, 8.04)
			mi.mesh = bm
			mi.position = Vector3(0, 0.004, p) if horizontal else Vector3(p, 0.004, 0)
			mi.material_override = th.grid
			grid_node.add_child(mi)
	# glowing strip around the frame edge
	for side in 4:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var horiz: bool = side < 2
		bm.size = Vector3(9.36, 0.06, 0.06) if horiz else Vector3(0.06, 0.06, 9.36)
		mi.mesh = bm
		var o := 4.65 * (1 if side % 2 == 0 else -1)
		mi.position = Vector3(0, -0.03, o) if horiz else Vector3(o, -0.03, 0)
		mi.material_override = th.rim
		grid_node.add_child(mi)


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
	if App.mode == "online" and not rules.history.is_empty():
		return
	if busy and thread and thread.is_started():
		return
	if not rules.history.is_empty():
		App.ads.game_finished()
	App.ads.new_game_started()
	rules.reset()
	over = false
	selected = -1
	targets.clear()
	_clear_markers()
	_spawn_all()
	_mark_last(-1)
	human_side = App.online_side if App.mode == "online" else 1
	opp.visible = App.mode == "ai"
	opp_light.visible = opp.visible
	if opp.visible:
		opp.setup(App.difficulty)
	_face_side(human_side, false)
	promo_box.visible = false
	_reset_clocks()
	_update_status()


func undo() -> void:
	if App.mode == "online" or busy or rules.history.is_empty():
		return
	_reset_move_timer()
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
	_react_rest("idle")
	_update_status()


func _face_side(s: int, animate: bool) -> void:
	view_side = s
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
	if App.mode != "local" and rules.side != human_side:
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
	if sq >= 0 and sq != selected:
		App.sfx("pick")
	selected = sq
	targets.clear()
	if sq >= 0:
		for m in rules.legal_moves():
			if Rules.mv_from(m) == sq and not targets.has(Rules.mv_to(m)):
				targets.append(Rules.mv_to(m))
	_show_markers()


func play_move(m: int, remote: bool = false) -> void:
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
	if App.mode == "ai":
		if side_before != human_side:
			_react("taunt" if victim else "point")
		elif victim:
			_react("hit")
	rules.make_move(m)
	if App.clock_minutes > 0 and not remote:
		clocks[side_before] = clocks[side_before] + App.increment_seconds
	if App.mode == "online" and not remote:
		App.net.send_move(rules.history.size() - 1, m, clocks[human_side])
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
		rtw.tween_callback(App.sfx.bind("move", -4.0))
	await tw.finished
	App.sfx("capture" if victim else "move")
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
	_reset_move_timer()
	var state: String = rules.game_state()
	if state != "":
		App.sfx("end")
		over = true
		if state == "checkmate":
			_react_rest("sad" if -rules.side == human_side else "dance")
		else:
			_react_rest("idle")
		_update_status(state)
		return
	_update_status()
	if rules.in_check(rules.side):
		App.sfx("check", -3.0)
		if App.mode == "ai" and rules.side == human_side:
			_react("happy")
	if App.mode == "local":
		_face_side(rules.side, true)
	elif App.mode == "ai" and rules.side != human_side:
		_start_ai()


func _start_ai() -> void:
	busy = true
	status_label.text = App.t("thinking")
	_react_rest("think")
	thread = Thread.new()
	thread.start(_ai_work.bind(rules.copy(), App.difficulty))


func _ai_work(r, level: int) -> void:
	var m: int = ai.best_move(r, level)
	call_deferred("_ai_done", m)


func _ai_done(m: int) -> void:
	thread.wait_to_finish()
	busy = false
	if hinting:
		hinting = false
		_show_hint_move(m)
		return
	if m >= 0 and not over:
		_react_rest("idle", false)
		play_move(m)


func _update_status(state: String = "") -> void:
	var txt := ""
	match state:
		"checkmate":
			var winner: int = -rules.side
			if App.mode == "online":
				txt = App.t("you_win") if winner == human_side else App.t("friend_wins")
			elif App.mode == "ai":
				txt = App.t("you_win") if winner == human_side else App.t("you_lose")
			else:
				txt = App.t("checkmate_w") if winner == 1 else App.t("checkmate_b")
		"stalemate", "fifty", "repetition":
			txt = App.t(state)
		"material":
			txt = App.t("material_draw")
		_:
			if App.mode == "online":
				txt = App.t("your_turn") if rules.side == human_side else App.t("friend_turn")
			elif App.mode == "ai":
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
	top.offset_top = 36
	top.offset_left = 20
	top.offset_right = -20
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 32)
	top.add_child(status_label)

	# opponent clock (top) and own clock (bottom)
	var top_row := _clock_row(root)
	top_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_row.offset_top = 128
	top_row.offset_left = 20
	top_row.offset_right = -20
	var bottom_row := _clock_row(root)
	bottom_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_row.offset_top = -300
	bottom_row.offset_bottom = -206
	bottom_row.offset_left = 20
	bottom_row.offset_right = -20
	top_clock = top_row.get_meta("clock")
	top_name = top_row.get_meta("name")
	bottom_clock = bottom_row.get_meta("clock")
	bottom_name = bottom_row.get_meta("name")
	top_move = top_row.get_meta("move")
	bottom_move = bottom_row.get_meta("move")
	top_row.visible = App.clock_minutes > 0 or App.move_seconds > 0
	bottom_row.visible = top_row.visible

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -196
	bar.offset_bottom = -30
	bar.offset_left = 10
	bar.offset_right = -10
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)
	_icon_button(bar, "res://ui/settings.png", _open_settings)
	_icon_button(bar, "res://ui/hint.png", show_hint)
	_icon_button(bar, "res://ui/undo.png", undo)
	_icon_button(bar, "res://ui/new.png", new_game)

	promo_box = PanelContainer.new()
	promo_box.set_anchors_preset(Control.PRESET_CENTER)
	promo_box.visible = false
	root.add_child(promo_box)

	settings_box = PanelContainer.new()
	settings_box.visible = false
	root.add_child(settings_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	settings_box.add_child(col)
	var title := Label.new()
	title.text = App.t("settings")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	col.add_child(title)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	col.add_child(trow)
	var prev := Button.new()
	prev.text = "◀"
	prev.custom_minimum_size = Vector2(90, 84)
	trow.add_child(prev)
	theme_name = Label.new()
	theme_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	theme_name.custom_minimum_size = Vector2(320, 0)
	trow.add_child(theme_name)
	var nxt := Button.new()
	nxt.text = "▶"
	nxt.custom_minimum_size = Vector2(90, 84)
	trow.add_child(nxt)
	prev.pressed.connect(func(): _step_theme(-1))
	nxt.pressed.connect(func(): _step_theme(1))
	var bl := Label.new()
	bl.text = App.t("brightness")
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(bl)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = App.brightness
	slider.custom_minimum_size = Vector2(0, 70)
	slider.value_changed.connect(func(v: float):
		App.brightness = v
		Studio.apply_brightness(env)
		App.save())
	col.add_child(slider)
	var snd := Button.new()
	snd.text = App.t("sound_on") if App.sound_on else App.t("sound_off")
	snd.custom_minimum_size = Vector2(0, 90)
	snd.pressed.connect(func():
		App.sound_on = not App.sound_on
		App.save()
		snd.text = App.t("sound_on") if App.sound_on else App.t("sound_off"))
	col.add_child(snd)
	for pair in [["back", func(): exit_to_menu.emit()], ["close", func(): settings_box.visible = false]]:
		var b := Button.new()
		b.text = App.t(pair[0])
		b.custom_minimum_size = Vector2(0, 90)
		b.pressed.connect(pair[1])
		col.add_child(b)


func _clock_row(root: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	root.add_child(row)
	var name_p := PanelContainer.new()
	name_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_p)
	var name_l := Label.new()
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", 30)
	name_p.add_child(name_l)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(220, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(panel)
	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 50)
	panel.add_child(lbl)
	var mpanel := PanelContainer.new()
	mpanel.custom_minimum_size = Vector2(120, 0)
	mpanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mpanel)
	row.move_child(mpanel, 2)
	var mlbl := Label.new()
	mlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mlbl.add_theme_font_size_override("font_size", 40)
	mpanel.add_child(mlbl)
	mpanel.visible = App.move_seconds > 0
	panel.visible = App.clock_minutes > 0
	row.set_meta("move", mlbl)
	row.set_meta("clock", lbl)
	row.set_meta("name", name_l)
	return row


func _icon_button(parent: Control, path: String, cb: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(path)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(160, 160)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	b.pressed.connect(App.sfx.bind("click"))
	b.button_down.connect(func():
		b.pivot_offset = b.size * 0.5
		b.scale = Vector2(0.9, 0.9)
		b.modulate = Color(1.3, 1.3, 1.5))
	b.button_up.connect(func():
		b.scale = Vector2.ONE
		b.modulate = Color.WHITE)
	parent.add_child(b)
	return b


func _open_settings() -> void:
	theme_name.text = App.t("t%d" % App.theme_id)
	settings_box.visible = true
	settings_box.reset_size()
	settings_box.position = (get_viewport().get_visible_rect().size - settings_box.size) * 0.5


func _step_theme(step: int) -> void:
	apply_theme(posmod(App.theme_id + step, App.THEME_COUNT))
	App.save()
	theme_name.text = App.t("t%d" % App.theme_id)


# ---------------------------------------------------------------- clocks

func _reset_clocks() -> void:
	clocks = {1: App.clock_minutes * 60.0, -1: App.clock_minutes * 60.0}
	_reset_move_timer()
	_refresh_clocks()


func _reset_move_timer() -> void:
	move_left = float(App.move_seconds)
	_last_tick = -1


func _bottom_side() -> int:
	return view_side if App.mode == "local" else human_side


func _fmt(t: float) -> String:
	var s := int(ceil(maxf(t, 0.0)))
	return "%d:%02d" % [s / 60, s % 60]


func _refresh_clocks() -> void:
	if top_clock == null:
		return
	var bs := _bottom_side()
	for pair in [[bottom_clock, bottom_name, bs, bottom_move], [top_clock, top_name, -bs, top_move]]:
		var lbl: Label = pair[0]
		var nm: Label = pair[1]
		var s: int = pair[2]
		var ml: Label = pair[3]
		if App.move_seconds > 0:
			var mine: bool = s == rules.side and not over
			ml.text = str(int(ceil(maxf(move_left, 0.0)))) if mine else "–"
			ml.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3) if mine and move_left <= 5.0 else Color(1.0, 0.85, 0.4))
			(ml.get_parent() as Control).modulate = Color(1.2, 1.2, 1.3) if mine else Color(0.6, 0.6, 0.7)
		var t: float = clocks.get(s, 0.0)
		lbl.text = _fmt(t)
		var active: bool = s == rules.side and not over
		lbl.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3) if t < 30.0 else (Color(0.6, 1.0, 1.0) if active else Color(0.55, 0.6, 0.75)))
		(lbl.get_parent() as Control).modulate = Color(1.2, 1.2, 1.3) if active else Color(0.7, 0.7, 0.8)
		if App.mode == "online":
			nm.text = App.t("you") if s == human_side else App.t("friend")
		elif App.mode == "ai":
			nm.text = App.t("you") if s == human_side else App.t("computer")
		else:
			nm.text = App.t("white") if s == 1 else App.t("black")


func _process(delta: float) -> void:
	if App.mode == "online":
		_sync_online()
	if over or (settings_box.visible and App.mode != "online"):
		return
	if App.clock_minutes > 0:
		clocks[rules.side] = clocks[rules.side] - delta
		if clocks[rules.side] <= 0.0:
			clocks[rules.side] = 0.0
			_time_out(rules.side)
			return
	if App.move_seconds > 0:
		_tick_move(delta)
	if App.clock_minutes > 0 or App.move_seconds > 0:
		_refresh_clocks()


func _tick_move(delta: float) -> void:
	# the computer plays fast and isn't limited; online, each phone enforces its own player's timer
	if App.mode == "ai" and rules.side != human_side:
		return
	if busy and not hinting:
		return
	move_left -= delta
	var secs := int(ceil(move_left))
	if secs <= 5 and secs > 0 and secs != _last_tick:
		_last_tick = secs
		App.sfx("click", 2.0)
	if move_left > 0.0:
		return
	if App.mode == "online" and rules.side != human_side:
		return
	_auto_move()


func _auto_move() -> void:
	_reset_move_timer()
	if hinting:
		return
	promo_box.visible = false
	var moves: Array[int] = rules.legal_moves()
	if moves.is_empty():
		return
	status_label.text = App.t("auto_move")
	play_move(moves[randi() % moves.size()])


func _sync_online() -> void:
	if over:
		return
	if App.net.status == "left":
		over = true
		status_label.text = App.t("friend_left")
		App.sfx("end")
		return
	if busy or rules.side == human_side:
		return
	var mv: Array = App.net.moves
	var idx: int = rules.history.size()
	if mv.size() <= idx:
		return
	var e: Dictionary = mv[idx]
	var m: int = e["m"]
	if rules.legal_moves().has(m):
		clocks[-human_side] = float(e["t"])
		play_move(m, true)


func _time_out(loser: int) -> void:
	over = true
	selected = -1
	_clear_markers()
	var txt := ""
	if App.mode == "online":
		txt = App.t("you_timeout_f") if loser == human_side else App.t("friend_timeout")
	elif App.mode == "ai":
		txt = App.t("you_timeout") if loser == human_side else App.t("ai_timeout")
	else:
		txt = App.t("timeout_b") if loser == 1 else App.t("timeout_w")
	status_label.text = txt
	App.sfx("end")
	if App.mode == "ai":
		_react_rest("dance" if loser == human_side else "sad")
	_refresh_clocks()


# ---------------------------------------------------------------- opponent

func _react(role: String) -> void:
	if opp and opp.visible:
		opp.play(role)


## Change the opponent's resting loop; play it now unless only queuing.
func _react_rest(role: String, now: bool = true) -> void:
	if not (opp and opp.visible):
		return
	if now:
		opp.rest(role)
	else:
		opp.base_state = role


# ---------------------------------------------------------------- hint

func show_hint() -> void:
	if App.mode == "online" or busy or over or promo_box.visible:
		return
	if App.mode == "ai" and rules.side != human_side:
		return
	if not App.ads.use_free_hint():
		if App.ads.can_watch_for_hint():
			status_label.text = App.t("hint_ad")
			if not App.ads.reward_granted.is_connected(_start_hint):
				App.ads.reward_granted.connect(_start_hint, CONNECT_ONE_SHOT)
			App.ads.watch_for_hint()
		else:
			status_label.text = App.t("no_hints")
		return
	_start_hint()


func _start_hint() -> void:
	if busy or over:
		return
	busy = true
	hinting = true
	status_label.text = App.t("thinking")
	thread = Thread.new()
	thread.start(_ai_work.bind(rules.copy(), 2))


func _show_hint_move(m: int) -> void:
	_update_status()
	if m < 0:
		return
	_select(Rules.mv_from(m))
	var glow := _overlay(Rules.mv_to(m), Color(0.3, 0.9, 1.0, 0.55))
	markers.append(glow)
	var tw := create_tween().set_loops(4)
	tw.tween_property(glow, "transparency", 0.7, 0.35)
	tw.tween_property(glow, "transparency", 0.0, 0.35)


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
