extends Node3D
## 3D dominoes (double-six, draw game, first to 100): luxury tray, tiles with pips,
## snake-shaped chain, computer opponent with the funny characters, 2 players or online.

signal exit_to_menu

const Rules = preload("res://scripts/dom_rules.gd")
const AI = preload("res://scripts/dom_ai.gd")
const Themes = preload("res://scripts/themes.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Studio = preload("res://scripts/studio.gd")
const Opponent = preload("res://scripts/opponent.gd")

const TL := 1.0      # tile length
const TW := 0.5      # tile width
const TH := 0.16     # tile height
const GAP := 0.04
const CHAIN_Z := -0.9
const ROW_DZ := 0.66
const EDGE_X := 3.35
const HAND_Z := 4.35
const OPP_Z := -4.6

var rules = Rules.new()
var ai = AI.new()
var th: Dictionary = {}
var me := 0               # which rules player is at the bottom of this screen
var round_no := 0
var busy := false
var match_over := false
var selected := -1
var actions_done := 0     # online: actions applied

var env: Environment
var lamp: SpotLight3D
var camera: Camera3D
var opp: Node3D
var opp_light: SpotLight3D
var board_root: Node3D
var chain_root: Node3D
var hand_root: Node3D
var markers: Array[Node3D] = []
var hand_nodes: Array[Node3D] = []
var end_targets := {}     # end -> Vector3 position for markers / taps

var status_label: Label
var score_label: Label
var draw_button: Button
var settings_box: PanelContainer
var theme_name: Label

var tile_mat: Material
var pip_mat: Material
var back_mat: Material


func _ready() -> void:
	_build_world()
	_build_hud()
	apply_theme(App.theme_id)
	new_game()


# ---------------------------------------------------------------- world

func _build_world() -> void:
	env = Studio.make_env()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	lamp = SpotLight3D.new()
	lamp.position = Vector3(-10.0, 7.0, 1.0)
	lamp.look_at_from_position(lamp.position, Vector3(0, 0, 0.4), Vector3.UP)
	lamp.spot_range = 32.0
	lamp.spot_angle = 38.0
	lamp.spot_angle_attenuation = 1.5
	lamp.spot_attenuation = 0.4
	lamp.light_energy = 9.0
	lamp.light_specular = 1.6
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.shadow_enabled = false   # players said the long piece shadows make the board hard to read
	lamp.shadow_blur = 1.5
	add_child(lamp)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 50.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 9.0, 5.2), Vector3(0, 0, 0.55), Vector3.UP)
	camera.current = true
	opp = Opponent.new()
	opp.position = Vector3(0, -0.385, -7.2)
	opp.scale = Vector3.ONE * 2.6
	add_child(opp)
	opp_light = SpotLight3D.new()
	opp_light.position = Vector3(0, 7.0, -2.0)
	opp_light.look_at_from_position(opp_light.position, Vector3(0, 2.7, -7.2), Vector3.UP)
	opp_light.spot_range = 14.0
	opp_light.spot_angle = 17.0
	opp_light.spot_angle_attenuation = 2.0
	opp_light.light_energy = 0.8
	add_child(opp_light)
	chain_root = Node3D.new()
	add_child(chain_root)
	hand_root = Node3D.new()
	add_child(hand_root)


func apply_theme(id: int) -> void:
	App.theme_id = id
	th = Themes.build(id)
	lamp.light_energy = 9.0 * float(th.get("lamp", 1.0))
	env.background_color = th.bg
	# classic ivory tiles with black pips read well on every material
	var ivory := StandardMaterial3D.new()
	ivory.albedo_color = Color(0.95, 0.92, 0.84)
	ivory.roughness = 0.28
	ivory.clearcoat_enabled = true
	ivory.clearcoat = 0.6
	tile_mat = ivory
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.05, 0.05, 0.06)
	ink.roughness = 0.5
	pip_mat = ink
	back_mat = th.frame
	_build_board()
	if rules.hands[0].size() + rules.hands[1].size() > 0:
		_rebuild_all()


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	board_root.add_child(mi)
	return mi


func _build_board() -> void:
	if board_root:
		board_root.queue_free()
	board_root = Node3D.new()
	add_child(board_root)
	var table := MeshInstance3D.new()
	var tm := PlaneMesh.new()
	tm.size = Vector2(70, 70)
	table.mesh = tm
	table.position = Vector3(0, -0.385, 0)
	table.material_override = th.table
	board_root.add_child(table)
	# luxury tray: frame with a recessed playing bed
	_box(Vector3(8.2, 0.36, 11.4), Vector3(0, -0.205, 0.0), th.frame)
	_box(Vector3(7.6, 0.02, 10.8), Vector3(0, 0.0, 0.0), th.dark)
	if th.has("rim"):
		for z in [-5.7, 5.7]:
			_box(Vector3(8.24, 0.05, 0.05), Vector3(0, 0.0, z), th.rim)
		for x in [-4.1, 4.1]:
			_box(Vector3(0.05, 0.05, 11.4), Vector3(x, 0.0, 0), th.rim)


# ---------------------------------------------------------------- tiles

func _make_tile(a: int, b: int, face_up: bool = true) -> Node3D:
	## Local +x is the "b" half, -x the "a" half. Pips on +y.
	var n := Node3D.new()
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(TL, TH, TW)
	body.mesh = bm
	body.material_override = tile_mat if face_up else back_mat
	body.position.y = TH * 0.5
	n.add_child(body)
	if not face_up:
		return n
	var line := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.02, 0.01, TW * 0.8)
	line.mesh = lm
	line.material_override = pip_mat
	line.position = Vector3(0, TH + 0.003, 0)
	n.add_child(line)
	_pips(n, a, -TL * 0.25)
	_pips(n, b, TL * 0.25)
	return n


func _pips(n: Node3D, v: int, cx: float) -> void:
	var layouts := {
		0: [],
		1: [Vector2(0, 0)],
		2: [Vector2(-1, -1), Vector2(1, 1)],
		3: [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
		4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
		5: [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1)],
	}
	var pm := CylinderMesh.new()
	pm.top_radius = 0.042
	pm.bottom_radius = 0.042
	pm.height = 0.012
	for p in layouts[v]:
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = pip_mat
		mi.position = Vector3(cx + p.x * 0.13, TH + 0.002, p.y * 0.13)
		n.add_child(mi)


# ---------------------------------------------------------------- layout

## Positions for one arm of the snake: Array of [center: Vector3, dir: float(+1/-1)].
func _arm_slots(count: int, sgn: float) -> Array:
	var out: Array = []
	var x := sgn * (TL * 0.5 + GAP + TL * 0.5)
	var dir := sgn
	var row := 0
	for k in count:
		if absf(x) + TL * 0.5 > EDGE_X + 0.01:
			row += 1
			dir = -dir
			x = -dir * (EDGE_X - TL * 0.5)
		out.append([Vector3(x, 0.0, CHAIN_Z + sgn * row * ROW_DZ), dir])
		x += dir * (TL + GAP)
	return out


func _first_index() -> int:
	for i in rules.chain.size():
		if rules.chain[i].get("first", false):
			return i
	return 0


func _layout_chain() -> void:
	for c in chain_root.get_children():
		c.queue_free()
	end_targets.clear()
	if rules.chain.is_empty():
		end_targets[1] = Vector3(0, 0, CHAIN_Z)
		end_targets[0] = Vector3(0, 0, CHAIN_Z)
		return
	var fi := _first_index()
	var left_n: int = fi
	var right_n: int = rules.chain.size() - fi - 1
	var center: Dictionary = rules.chain[fi]
	var sv := Rules.shown(center)
	var ct := _make_tile(sv.x, sv.y)
	ct.position = Vector3(0, 0, CHAIN_Z)
	chain_root.add_child(ct)
	var rs := _arm_slots(right_n + 1, 1.0)
	for k in right_n:
		var e: Dictionary = rules.chain[fi + 1 + k]
		var s := Rules.shown(e)
		# right arm: shown.x touches the previous (inner) tile
		_place(s.x, s.y, rs[k][0], rs[k][1])
	end_targets[1] = rs[right_n][0]
	var ls := _arm_slots(left_n + 1, -1.0)
	for k in left_n:
		var e2: Dictionary = rules.chain[fi - 1 - k]
		var s2 := Rules.shown(e2)
		# left arm: shown.y touches the inner tile, shown.x is the outer end
		_place(s2.y, s2.x, ls[k][0], ls[k][1])
	end_targets[0] = ls[left_n][0]


func _place(inner: int, outer: int, pos: Vector3, dir: float) -> Node3D:
	var t := _make_tile(inner, outer)
	t.position = pos
	t.rotation.y = 0.0 if dir > 0 else PI
	chain_root.add_child(t)
	return t


func _layout_hands() -> void:
	for c in hand_root.get_children():
		c.queue_free()
	hand_nodes.clear()
	var mine: Array = rules.hands[me]
	var n := mine.size()
	var step := minf(0.62, 7.2 / maxf(n, 1))
	for i in n:
		var t: Vector2i = mine[i]
		var node := _make_tile(t.x, t.y)
		node.rotation.y = PI * 0.5
		node.position = Vector3((i - (n - 1) * 0.5) * step, 0.0, HAND_Z)
		if i == selected:
			node.position.y = 0.25
			node.position.z -= 0.25
		hand_root.add_child(node)
		hand_nodes.append(node)
	var other: Array = rules.hands[1 - me]
	var m := other.size()
	var step2 := minf(0.6, 7.0 / maxf(m, 1))
	var reveal: bool = rules.round_over
	for i in m:
		var t2: Vector2i = other[i]
		var b := _make_tile(t2.x, t2.y, reveal)
		b.rotation.y = PI * 0.5
		b.position = Vector3((i - (m - 1) * 0.5) * step2, 0.0, OPP_Z)
		hand_root.add_child(b)
	# boneyard pile
	for k in rules.boneyard.size():
		var bt := _make_tile(0, 0, false)
		bt.position = Vector3(3.2 - (k % 2) * 0.55, (k / 2) * (TH + 0.01), 2.5)
		bt.rotation.y = PI * 0.5
		hand_root.add_child(bt)


func _rebuild_all() -> void:
	_layout_chain()
	_layout_hands()
	_show_markers()
	_update_scores()


# ---------------------------------------------------------------- flow

func new_game() -> void:
	if busy:
		return
	me = 0
	if App.mode == "online":
		me = 0 if App.net.side == 1 else 1
	rules.reset_match()
	round_no = 0
	match_over = false
	actions_done = 0
	opp.visible = App.mode == "ai"
	opp_light.visible = opp.visible
	if opp.visible:
		opp.setup(App.difficulty)
	_start_round(0)


func _round_seed() -> int:
	if App.mode == "online":
		return App.net.room_seed + round_no * 7919
	return randi()


func _start_round(starter: int) -> void:
	rules.new_round(_round_seed(), starter)
	selected = -1
	_rebuild_all()
	_next_turn()


func _is_human_turn() -> bool:
	if App.mode == "local":
		return true
	return rules.turn == me


func _next_turn() -> void:
	selected = -1
	_clear_markers()
	draw_button.visible = false
	if rules.round_over:
		_round_end()
		return
	if App.mode == "local" and rules.turn != me:
		# pass the phone: the bottom of the screen always shows whose turn it is
		me = rules.turn
		_layout_hands()
	if _is_human_turn():
		var can: bool = rules.can_play(rules.turn)
		if can:
			status_label.text = _turn_label()
		elif not rules.boneyard.is_empty():
			status_label.text = App.t("dom_must_draw")
			draw_button.text = App.t("dom_draw")
			draw_button.visible = true
		else:
			status_label.text = App.t("dom_must_pass")
			draw_button.text = App.t("dom_pass")
			draw_button.visible = true
		_show_markers()
	elif App.mode == "ai":
		status_label.text = App.t("thinking")
		_react_rest("think")
		busy = true
		get_tree().create_timer(0.9).timeout.connect(_ai_turn)
	else:
		status_label.text = App.t("friend_turn")


func _turn_label() -> String:
	if App.mode == "local":
		return App.t("dom_player1") if rules.turn == 0 else App.t("dom_player2")
	return App.t("your_turn")


func _do_play(i: int, end: int, remote: bool = false) -> void:
	var p: int = rules.turn
	var t: Vector2i = rules.hands[p][i]
	var first: bool = rules.chain.is_empty()
	var entry: Dictionary = rules.play(i, end)
	if first:
		entry["first"] = true
	if App.mode == "online" and not remote:
		App.net.send_move(actions_done, {"a": "p", "i": i, "e": end}, 0.0)
	actions_done += 1
	App.sfx("move")
	if App.mode == "ai":
		if p != me:
			_react("point")
		elif t.x == t.y:
			_react("hit")
	selected = -1
	_rebuild_all()
	busy = true
	get_tree().create_timer(0.35).timeout.connect(func():
		busy = false
		_next_turn())


func _do_draw(remote: bool = false) -> void:
	rules.draw()
	if App.mode == "online" and not remote:
		App.net.send_move(actions_done, {"a": "d"}, 0.0)
	actions_done += 1
	App.sfx("pick")
	_rebuild_all()
	_next_turn()


func _do_pass(remote: bool = false) -> void:
	rules.pass_turn()
	if App.mode == "online" and not remote:
		App.net.send_move(actions_done, {"a": "s"}, 0.0)
	actions_done += 1
	App.sfx("click")
	_next_turn()


func _on_draw_button() -> void:
	if busy or not _is_human_turn():
		return
	if rules.boneyard.is_empty():
		_do_pass()
	else:
		_do_draw()


func _round_end() -> void:
	busy = true
	_layout_hands()
	_update_scores()
	App.sfx("end")
	var w: int = rules.round_winner
	var mw: int = rules.match_winner()
	var txt := ""
	if w < 0:
		txt = App.t("dom_round_draw")
	elif App.mode == "local":
		txt = App.t("dom_p1_round") if w == 0 else App.t("dom_p2_round")
	else:
		txt = App.t("dom_you_round") if w == me else App.t("dom_opp_round")
	if mw >= 0:
		match_over = true
		if App.mode == "local":
			txt = App.t("dom_p1_match") if mw == 0 else App.t("dom_p2_match")
		else:
			txt = App.t("bg_you_win") if mw == me else (App.t("bg_you_lose") if App.mode == "ai" else App.t("dom_friend_wins"))
		if App.mode == "ai":
			_react_rest("sad" if mw == me else "dance")
		status_label.text = txt
		busy = false
		return
	if App.mode == "ai" and w >= 0:
		_react("jump" if w != me else "hit")
	status_label.text = txt + "  ·  " + App.t("dom_next_round")
	get_tree().create_timer(3.5).timeout.connect(func():
		busy = false
		round_no += 1
		_start_round(w if w >= 0 else 0))


func _update_scores() -> void:
	var a: int = rules.scores[me]
	var b: int = rules.scores[1 - me]
	var them := App.t("computer") if App.mode == "ai" else (App.t("friend") if App.mode == "online" else App.t("dom_player2"))
	var mine := App.t("you") if App.mode != "local" else App.t("dom_player1")
	if App.mode == "local":
		a = rules.scores[0]
		b = rules.scores[1]
	score_label.text = "%s %d  —  %d %s   ·   %s %d" % [mine, a, b, them, App.t("dom_pile"), rules.boneyard.size()]


# ---------------------------------------------------------------- computer

func _ai_turn() -> void:
	if rules.round_over:
		busy = false
		_next_turn()
		return
	var p: int = rules.turn
	var c: Vector3i = ai.choose(rules, p, App.difficulty)
	if c.x >= 0:
		busy = false
		_react_rest("idle", false)
		_do_play(c.x, c.y)
		return
	if not rules.boneyard.is_empty():
		rules.draw()
		actions_done += 1
		App.sfx("pick")
		_rebuild_all()
		get_tree().create_timer(0.45).timeout.connect(_ai_turn)
		return
	busy = false
	_react_rest("idle", false)
	_do_pass()


# ---------------------------------------------------------------- online

func _process(_d: float) -> void:
	if App.mode != "online" or match_over:
		return
	if App.net.status == "left":
		match_over = true
		status_label.text = App.t("friend_left")
		return
	if busy or rules.turn == me or rules.round_over:
		return
	var mv: Array = App.net.moves
	if mv.size() <= actions_done:
		return
	var a = mv[actions_done].get("m")
	if typeof(a) != TYPE_DICTIONARY:
		return
	match str(a.get("a", "")):
		"p":
			_do_play(int(a.get("i", 0)), int(a.get("e", 1)), true)
		"d":
			_do_draw(true)
		"s":
			_do_pass(true)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_tap(event.position)


func _tap(screen_pos: Vector2) -> void:
	if busy or match_over or rules.round_over or not _is_human_turn() or settings_box.visible:
		return
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return
	var t := (0.1 - from.y) / dir.y
	if t <= 0:
		return
	var hit := from + dir * t
	var plays: Array[Vector3i] = rules.plays(rules.turn)
	# tapped an end marker?
	if selected >= 0:
		for e in end_targets:
			var pos: Vector3 = end_targets[e]
			if hit.distance_to(Vector3(pos.x, hit.y, pos.z)) < 0.6:
				for pl in plays:
					if pl.x == selected and pl.y == e:
						_do_play(pl.x, pl.y)
						return
	# tapped a hand tile?
	if absf(hit.z - HAND_Z) < 0.75:
		var best := -1
		var bd := 9.0
		for i in hand_nodes.size():
			var d := absf(hit.x - hand_nodes[i].position.x)
			if d < bd:
				bd = d
				best = i
		if best >= 0 and bd < 0.4:
			var ends: Array[int] = []
			for pl in plays:
				if pl.x == best:
					ends.append(pl.y)
			if ends.is_empty():
				App.sfx("click", -6.0)
				return
			if ends.size() == 1 or rules.left_end == rules.right_end and ends.size() == 2 and false:
				_do_play(best, ends[0])
				return
			selected = best
			App.sfx("pick")
			_layout_hands()
			_show_markers()
			return
	selected = -1
	_layout_hands()
	_show_markers()


# ---------------------------------------------------------------- markers

func _flat_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	return m


func _clear_markers() -> void:
	for m in markers:
		m.queue_free()
	markers.clear()


func _show_markers() -> void:
	_clear_markers()
	if not _is_human_turn() or rules.round_over or busy:
		return
	var plays: Array[Vector3i] = rules.plays(rules.turn)
	var playable := {}
	for pl in plays:
		playable[pl.x] = true
	for i in hand_nodes.size():
		if playable.has(i):
			var mi := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(TW + 0.14, TL + 0.14)
			mi.mesh = pm
			mi.material_override = _flat_mat(Color(1.0, 0.85, 0.2, 0.75) if i == selected else Color(0.4, 0.9, 1.0, 0.45))
			mi.position = Vector3(hand_nodes[i].position.x, 0.006, HAND_Z)
			add_child(mi)
			markers.append(mi)
	if selected >= 0:
		for pl in plays:
			if pl.x != selected:
				continue
			var mi2 := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.32
			cm.bottom_radius = 0.32
			cm.height = 0.03
			mi2.mesh = cm
			mi2.material_override = _flat_mat(Color(0.2, 1.0, 0.5, 0.85))
			mi2.position = end_targets.get(pl.y, Vector3.ZERO) + Vector3(0, 0.05, 0)
			add_child(mi2)
			markers.append(mi2)


# ---------------------------------------------------------------- opponent

func _react(role: String) -> void:
	if opp and opp.visible:
		opp.play(role)


func _react_rest(role: String, now: bool = true) -> void:
	if not (opp and opp.visible):
		return
	if now:
		opp.rest(role)
	else:
		opp.base_state = role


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
	var tcol := VBoxContainer.new()
	tcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(tcol)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 30)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tcol.add_child(status_label)
	score_label = Label.new()
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.add_theme_font_size_override("font_size", 24)
	score_label.add_theme_color_override("font_color", UiTheme.GOLD)
	tcol.add_child(score_label)

	draw_button = Button.new()
	draw_button.add_theme_font_size_override("font_size", 40)
	draw_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	draw_button.custom_minimum_size = Vector2(360, 100)
	draw_button.offset_left = -180
	draw_button.offset_right = 180
	draw_button.offset_top = -330
	draw_button.offset_bottom = -230
	draw_button.visible = false
	draw_button.pressed.connect(_on_draw_button)
	root.add_child(draw_button)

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
	_icon_button(bar, "res://ui/new.png", func():
		if App.mode != "online":
			new_game())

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


func _icon_button(parent: Control, path: String, cb: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(path)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(160, 160)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	b.pressed.connect(App.sfx.bind("click"))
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
