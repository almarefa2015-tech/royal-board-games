extends Node3D
## 3D backgammon: procedural luxury board, glb checkers, rolling dice, tap-to-move,
## computer opponent (with the funny characters) or two players on one phone.

signal exit_to_menu

const Rules = preload("res://scripts/bg_rules.gd")
const AI = preload("res://scripts/bg_ai.gd")
const Themes = preload("res://scripts/themes.gd")
const Boards = preload("res://scripts/bg_boards.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Studio = preload("res://scripts/studio.gd")
const Opponent = preload("res://scripts/opponent.gd")

const SLOT := 0.8
const CHECKER_D := 0.7
const CHECKER_H := 0.17
const COL_EDGE := 3.6
const TRAY_Z := 5.62

var rules = Rules.new()
var ai = AI.new()
var th: Dictionary = {}
var checker_scene: PackedScene

var stacks := {}          # key -> Array[Node3D]
var seqs: Array = []
var played: Array = []
var allowed: Array[Vector3i] = []
var turn_start := {}
var selected := -99
var busy := false
var over := false
var human_side := 1
var awaiting_roll := false
var net_index := 0

var env: Environment
var lamp: SpotLight3D
var camera: Camera3D
var opp: Node3D
var opp_light: SpotLight3D
var board_root: Node3D
var markers: Array[Node3D] = []
var dice_nodes: Array[Node3D] = []

var status_label: Label
var roll_button: Button
var settings_box: PanelContainer
var theme_name: Label


func _ready() -> void:
	checker_scene = load("res://models/backgammon_checker.glb")
	_build_world()
	_build_hud()
	apply_theme(App.bg_board)
	new_game()


# ---------------------------------------------------------------- world

func _build_world() -> void:
	env = Studio.make_env()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	lamp = SpotLight3D.new()
	lamp.position = Vector3(-10.0, 7.0, 1.0)
	lamp.look_at_from_position(lamp.position, Vector3(0, 0, 0.6), Vector3.UP)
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
	camera.look_at_from_position(Vector3(0, 9.2, 5.0), Vector3(0, 0, 0.75), Vector3.UP)
	camera.current = true

	opp = Opponent.new()
	opp.position = Vector3(0, -0.385, -7.6)
	opp.scale = Vector3.ONE * 2.7
	add_child(opp)
	opp_light = SpotLight3D.new()
	opp_light.position = Vector3(0, 7.0, -2.5)
	opp_light.look_at_from_position(opp_light.position, Vector3(0, 2.8, -7.6), Vector3.UP)
	opp_light.spot_range = 14.0
	opp_light.spot_angle = 17.0
	opp_light.spot_angle_attenuation = 2.0
	opp_light.light_energy = 0.8
	opp_light.light_color = Color(1.0, 0.93, 0.85)
	add_child(opp_light)


func apply_theme(id: int) -> void:
	App.bg_board = posmod(id, Boards.COUNT)
	th = Boards.build(App.bg_board)
	lamp.light_energy = 9.0 * float(th.get("lamp", 1.0))
	env.background_color = th.bg
	_build_board()
	for key in stacks:
		var white: bool = _key_side(key) == 1
		if key.begins_with("p"):
			white = rules.points[int(key.substr(1))] > 0
		for n in stacks[key]:
			_paint(n, white)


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
	# table
	var table := MeshInstance3D.new()
	var tm := PlaneMesh.new()
	tm.size = Vector2(70, 70)
	table.mesh = tm
	table.position = Vector3(0, -0.385, 0)
	table.material_override = th.table
	board_root.add_child(table)
	# frame (with the bear-off tray area at the bottom)
	_box(Vector3(8.3, 0.36, 12.3), Vector3(0, -0.205, 0.35), th.frame)
	# playing beds
	var bed: Material = th.bed
	_box(Vector3(7.2, 0.02, 4.6), Vector3(0, 0.0, -2.7), bed)
	_box(Vector3(7.2, 0.02, 4.6), Vector3(0, 0.0, 2.7), bed)
	# raised bar across the middle and side rails
	_box(Vector3(8.3, 0.26, 0.72), Vector3(0, 0.1, 0), th.bar)
	_box(Vector3(8.3, 0.22, 0.3), Vector3(0, 0.08, -5.15), th.frame)
	_box(Vector3(8.3, 0.22, 0.3), Vector3(0, 0.08, 5.15), th.frame)
	_box(Vector3(0.3, 0.22, 10.6), Vector3(-3.85, 0.08, 0), th.frame)
	_box(Vector3(0.3, 0.22, 10.6), Vector3(3.85, 0.08, 0), th.frame)
	# bear-off trays
	_box(Vector3(3.5, 0.03, 0.9), Vector3(1.85, 0.0, TRAY_Z), bed)
	_box(Vector3(3.5, 0.03, 0.9), Vector3(-1.85, 0.0, TRAY_Z), bed)
	# the 24 points
	for i in 24:
		var mi := MeshInstance3D.new()
		mi.mesh = _triangle_mesh(i)
		mi.material_override = th.light if i % 2 == 0 else th.point_b
		mi.position = Vector3(0, 0.012, 0)
		board_root.add_child(mi)
	if th.has("rim"):
		# fine inlay framing each playing field
		for zc in [-2.7, 2.7]:
			for dz in [-2.32, 2.32]:
				_box(Vector3(7.24, 0.035, 0.04), Vector3(0, 0.012, zc + dz), th.rim)
			for x in [-3.62, 3.62]:
				_box(Vector3(0.04, 0.035, 4.68), Vector3(x, 0.012, zc), th.rim)
		for x in [-2.6, 2.6]:
			_box(Vector3(0.5, 0.03, 0.74), Vector3(x, 0.235, 0), th.rim)
		for z in [-5.32, 5.32, 6.48]:
			_box(Vector3(8.36, 0.05, 0.05), Vector3(0, 0.0, z), th.rim)
		for x in [-4.02, 4.02]:
			_box(Vector3(0.05, 0.05, 12.3), Vector3(x, 0.0, 0.35), th.rim)


func _triangle_mesh(i: int) -> ArrayMesh:
	var cx := _col(i)
	var z := _zc(i)
	var base_x := cx * COL_EDGE
	var tip_x := cx * 0.35
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var a := Vector3(base_x, 0, z - SLOT * 0.47)
	var b := Vector3(base_x, 0, z + SLOT * 0.47)
	var c := Vector3(tip_x, 0, z)
	if cx > 0:
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
	else:
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
	return st.commit()


# ---------------------------------------------------------------- geometry

func _col(i: int) -> float:
	return 1.0 if i <= 11 else -1.0


func _zc(i: int) -> float:
	if i <= 5:
		return 4.6 - i * SLOT
	if i <= 11:
		return -0.6 - (i - 6) * SLOT
	if i <= 17:
		return -4.6 + (i - 12) * SLOT
	return 0.6 + (i - 18) * SLOT


func _key_point(i: int) -> String:
	return "p%d" % i


func _key_side(key: String) -> int:
	if key.ends_with("_w"):
		return 1
	if key.ends_with("_b"):
		return -1
	return 0


func _bar_key(s: int) -> String:
	return "bar_w" if s == 1 else "bar_b"


func _off_key(s: int) -> String:
	return "off_w" if s == 1 else "off_b"


func _slot_pos(key: String, n: int) -> Vector3:
	if key.begins_with("p"):
		var i := int(key.substr(1))
		var layer := n / 5
		var k := n % 5
		var x := _col(i) * (COL_EDGE - CHECKER_D * 0.5 - 0.02 - k * (CHECKER_D + 0.01) - layer * 0.36)
		return Vector3(x, 0.02 + layer * CHECKER_H, _zc(i))
	if key.begins_with("bar"):
		var s := _key_side(key)
		return Vector3(s * (0.75 + (n % 4) * 0.72), 0.24 + (n / 4) * CHECKER_H, 0)
	var s2 := _key_side(key)
	return Vector3(s2 * (3.45 - n * 0.215), 0.38, TRAY_Z)


# ---------------------------------------------------------------- checkers

func _make_checker(white: bool) -> Node3D:
	var holder := Node3D.new()
	var model: Node3D = checker_scene.instantiate()
	holder.add_child(model)
	var box := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).get_aabb()
		box = a if first else box.merge(a)
		first = false
	if box.size.x > 0:
		var s := CHECKER_D / maxf(box.size.x, box.size.z)
		var sy := CHECKER_H / box.size.y
		model.scale = Vector3(s, sy, s)
		var c := box.get_center()
		model.position = Vector3(-c.x * s, -box.position.y * sy, -c.z * s)
	_paint(holder, white)
	return holder


func _paint(holder: Node3D, white: bool) -> void:
	var m: Material = th.white if white else th.black
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m


func _spawn_all() -> void:
	for key in stacks:
		for n in stacks[key]:
			n.queue_free()
	stacks.clear()
	for i in 24:
		stacks[_key_point(i)] = []
		var v: int = rules.points[i]
		for k in absi(v):
			_add_checker(_key_point(i), v > 0)
	for s in [1, -1]:
		stacks[_bar_key(s)] = []
		stacks[_off_key(s)] = []
		for k in rules.bar[s]:
			_add_checker(_bar_key(s), s == 1)
		for k in rules.off[s]:
			_add_checker(_off_key(s), s == 1)


func _add_checker(key: String, white: bool) -> void:
	var n := _make_checker(white)
	var arr: Array = stacks[key]
	n.position = _slot_pos(key, arr.size())
	if key.begins_with("off"):
		n.rotation.z = PI * 0.5
	add_child(n)
	arr.append(n)


func _src_key(st: Vector3i, s: int) -> String:
	return _bar_key(s) if st.x == Rules.BAR else _key_point(st.x)


func _dst_key(st: Vector3i, s: int) -> String:
	return _off_key(s) if st.y == Rules.OFF else _key_point(st.y)


func _animate_to(n: Node3D, key: String, idx: int, delay: float = 0.0) -> void:
	var dest := _slot_pos(key, idx)
	var tw := create_tween()
	if delay > 0:
		tw.tween_interval(delay)
	var mid := (n.position + dest) * 0.5 + Vector3(0, 1.1, 0)
	tw.tween_property(n, "position", mid, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position", dest, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var rz := PI * 0.5 if key.begins_with("off") else 0.0
	if absf(n.rotation.z - rz) > 0.01:
		var rt := create_tween()
		rt.tween_interval(delay)
		rt.tween_property(n, "rotation:z", rz, 0.4)


# ---------------------------------------------------------------- dice

func _make_die() -> Node3D:
	var die := Node3D.new()
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.5, 0.5)
	body.mesh = bm
	var ivory := StandardMaterial3D.new()
	ivory.albedo_color = Color(0.96, 0.94, 0.89)
	ivory.roughness = 0.3
	ivory.clearcoat_enabled = true
	body.material_override = ivory
	die.add_child(body)
	var pip_mat := StandardMaterial3D.new()
	pip_mat.albedo_color = Color(0.08, 0.06, 0.05)
	pip_mat.roughness = 0.4
	var pip_mesh := SphereMesh.new()
	pip_mesh.radius = 0.045
	pip_mesh.height = 0.03
	# face normal, u axis, v axis, value
	var faces := [
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK, 1],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD, 6],
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP, 3],
		[Vector3.LEFT, Vector3.FORWARD, Vector3.UP, 4],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP, 2],
		[Vector3.FORWARD, Vector3.LEFT, Vector3.UP, 5],
	]
	var layouts := {
		1: [Vector2(0, 0)],
		2: [Vector2(-1, -1), Vector2(1, 1)],
		3: [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
		4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
		5: [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)],
	}
	for f in faces:
		for p in layouts[f[3]]:
			var pip := MeshInstance3D.new()
			pip.mesh = pip_mesh
			pip.material_override = pip_mat
			pip.position = f[0] * 0.25 + f[1] * p.x * 0.13 + f[2] * p.y * 0.13
			die.add_child(pip)
	return die


func _face_up_rotation(v: int) -> Vector3:
	match v:
		1:
			return Vector3.ZERO
		6:
			return Vector3(PI, 0, 0)
		3:
			return Vector3(0, 0, PI * 0.5)
		4:
			return Vector3(0, 0, -PI * 0.5)
		2:
			return Vector3(-PI * 0.5, 0, 0)
		_:
			return Vector3(PI * 0.5, 0, 0)


func _show_dice(values: Array, s: int) -> void:
	for d in dice_nodes:
		d.queue_free()
	dice_nodes.clear()
	for k in values.size():
		var die := _make_die()
		add_child(die)
		var target := Vector3(-s * (2.0 + k * 0.8), 0.49, 0.0)
		die.position = target + Vector3(0, 2.2, 1.5)
		die.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(die, "position", target, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		var rot := _face_up_rotation(values[k])
		rot.y = randf_range(-0.4, 0.4)
		tw.tween_property(die, "rotation", rot, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		dice_nodes.append(die)
	App.sfx("click")
	get_tree().create_timer(0.18).timeout.connect(App.sfx.bind("click", -4.0))
	get_tree().create_timer(0.36).timeout.connect(App.sfx.bind("click", -8.0))


func _fade_used_dice() -> void:
	# grey out dice that have been fully used
	var remaining: Array = rules.dice.duplicate()
	for k in dice_nodes.size():
		var v: int = rules.rolled[mini(k, rules.rolled.size() - 1)]
		var used := not remaining.has(v)
		if not used:
			remaining.erase(v)
		dice_nodes[k].scale = Vector3.ONE * (0.75 if used else 1.0)


# ---------------------------------------------------------------- flow

func new_game() -> void:
	if busy:
		return
	rules.reset()
	over = false
	played.clear()
	seqs.clear()
	allowed.clear()
	selected = -99
	_clear_markers()
	for d in dice_nodes:
		d.queue_free()
	dice_nodes.clear()
	_spawn_all()
	human_side = 1
	net_index = 0
	if App.mode == "online":
		human_side = App.net.side
		if human_side == -1:
			camera.look_at_from_position(Vector3(0, 9.2, -5.0), Vector3(0, 0, -0.75), Vector3.UP)
	opp.visible = App.mode == "ai"
	opp_light.visible = opp.visible
	if opp.visible:
		opp.setup(App.difficulty)
	_start_turn()


func _is_ai_turn() -> bool:
	return App.mode == "ai" and rules.side != human_side


func _is_remote_turn() -> bool:
	return App.mode == "online" and rules.side != human_side


func _start_turn() -> void:
	played.clear()
	selected = -99
	_clear_markers()
	if _is_remote_turn():
		awaiting_roll = false
		roll_button.visible = false
		status_label.text = App.t("friend_turn")
		return
	if _is_ai_turn():
		awaiting_roll = false
		roll_button.visible = false
		status_label.text = App.t("thinking")
		_react_rest("think")
		busy = true
		get_tree().create_timer(0.7).timeout.connect(_ai_roll)
	else:
		awaiting_roll = true
		roll_button.visible = true
		status_label.text = _turn_text() + " — " + App.t("roll_prompt")


func _turn_text() -> String:
	if App.mode == "local":
		return App.t("white_turn") if rules.side == 1 else App.t("black_turn")
	return App.t("your_turn")


func _on_roll() -> void:
	if not awaiting_roll or busy or over:
		return
	awaiting_roll = false
	roll_button.visible = false
	rules.roll()
	_send({"a": "r", "d": [rules.rolled[0], rules.rolled[1]]})
	_show_dice(rules.rolled, rules.side)
	turn_start = rules.snapshot()
	seqs = rules.sequences()
	busy = true
	get_tree().create_timer(0.6).timeout.connect(func():
		busy = false
		_refresh_allowed())


func _refresh_allowed() -> void:
	allowed = Rules.next_steps(seqs, played)
	_fade_used_dice()
	if allowed.is_empty():
		if played.is_empty():
			status_label.text = App.t("no_moves")
			busy = true
			get_tree().create_timer(1.4).timeout.connect(func():
				busy = false
				_finish_turn())
		else:
			busy = true
			get_tree().create_timer(0.5).timeout.connect(func():
				busy = false
				_finish_turn())
		return
	status_label.text = _turn_text() + "  ·  " + _dice_text()
	_show_sources()


func _dice_text() -> String:
	var parts: Array[String] = []
	for d in rules.dice:
		parts.append(str(d))
	return " ".join(parts)


func _finish_turn() -> void:
	_clear_markers()
	var w: int = rules.winner()
	if w != 0:
		_game_over(w)
		return
	rules.end_turn()
	_start_turn()


func _game_over(w: int) -> void:
	over = true
	roll_button.visible = false
	App.sfx("end")
	if App.mode == "ai":
		status_label.text = App.t("bg_you_win") if w == human_side else App.t("bg_you_lose")
		_react_rest("sad" if w == human_side else "dance")
	else:
		status_label.text = App.t("white_wins") if w == 1 else App.t("black_wins")


func play_step(st: Vector3i) -> void:
	var s: int = rules.side
	var src := _src_key(st, s)
	var dst := _dst_key(st, s)
	var mover: Node3D = (stacks[src] as Array).pop_back()
	var victim: Node3D = null
	if st.y != Rules.OFF and rules.points[st.y] == -s:
		victim = (stacks[dst] as Array).pop_back()
	var hit: bool = rules.apply_step(st)
	played.append(st)
	(stacks[dst] as Array).append(mover)
	_animate_to(mover, dst, (stacks[dst] as Array).size() - 1)
	if victim:
		var bk := _bar_key(-s)
		(stacks[bk] as Array).append(victim)
		_animate_to(victim, bk, (stacks[bk] as Array).size() - 1, 0.25)
	App.sfx("capture" if hit else "move")
	if App.mode == "ai":
		if s != human_side:
			_react("taunt" if hit else "point")
		elif hit:
			_react("hit")


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_tap(event.position)


func _tap(screen_pos: Vector2) -> void:
	if busy or over or awaiting_roll or _is_ai_turn() or _is_remote_turn() or settings_box.visible:
		return
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return
	var t := (0.1 - from.y) / dir.y
	if t <= 0:
		return
	var hit := from + dir * t
	var loc := _locate(hit)
	if loc == -99:
		_select(-99)
		return
	# destination?
	if selected != -99:
		for st in allowed:
			if st.x == selected and st.y == loc:
				_play_human(st)
				return
	# source?
	for st in allowed:
		if st.x == loc:
			_select(loc)
			return
	_select(-99)


func _locate(p: Vector3) -> int:
	if absf(p.x) > 4.2 or p.z < -5.4 or p.z > 6.3:
		return -99
	if p.z > 5.15:
		return Rules.OFF
	if absf(p.z) < 0.4:
		return Rules.BAR
	var best := -99
	var bd := 9.0
	for i in 24:
		if signf(p.x) != _col(i):
			continue
		var d := absf(p.z - _zc(i))
		if d < bd:
			bd = d
			best = i
	return best if bd <= SLOT * 0.6 else -99


func _select(loc: int) -> void:
	if loc != -99 and loc != selected:
		App.sfx("pick")
	selected = loc
	_show_sources()


func _play_human(st: Vector3i) -> void:
	selected = -99
	_clear_markers()
	_send({"a": "m", "s": [st.x, st.y, st.z]})
	play_step(st)
	busy = true
	get_tree().create_timer(0.45).timeout.connect(func():
		busy = false
		_refresh_allowed())


func undo() -> void:
	if busy or over or _is_ai_turn() or played.is_empty() or App.mode == "online":
		return
	rules.restore(turn_start)
	played.clear()
	_spawn_all()
	_refresh_allowed()


# ---------------------------------------------------------------- online

func _send(action: Dictionary) -> void:
	if App.mode != "online":
		return
	App.net.send_move(net_index, action, 0.0)
	net_index += 1


func _process(_d: float) -> void:
	if App.mode != "online" or over:
		return
	if App.net.status == "left":
		over = true
		status_label.text = App.t("friend_left")
		App.sfx("end")
		return
	if busy or not _is_remote_turn():
		return
	var mv: Array = App.net.moves
	if mv.size() <= net_index:
		return
	var a = mv[net_index].get("m")
	if typeof(a) != TYPE_DICTIONARY:
		return
	net_index += 1
	match str(a.get("a", "")):
		"r":
			var d: Array = a.get("d", [1, 1])
			rules.roll(int(d[0]), int(d[1]))
			_show_dice(rules.rolled, rules.side)
			turn_start = rules.snapshot()
			seqs = rules.sequences()
			played.clear()
			if seqs.size() == 1 and (seqs[0] as Array).is_empty():
				status_label.text = App.t("no_moves")
				busy = true
				get_tree().create_timer(1.4).timeout.connect(func():
					busy = false
					_finish_turn())
		"m":
			var sv: Array = a.get("s", [0, 0, 0])
			play_step(Vector3i(int(sv[0]), int(sv[1]), int(sv[2])))
			_fade_used_dice()
			if Rules.next_steps(seqs, played).is_empty():
				busy = true
				get_tree().create_timer(0.6).timeout.connect(func():
					busy = false
					_finish_turn())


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


func _loc_key(loc: int, s: int) -> String:
	if loc == Rules.BAR:
		return _bar_key(s)
	if loc == Rules.OFF:
		return _off_key(s)
	return _key_point(loc)


func _ring(pos: Vector3, c: Color, r: float = 0.42) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.07
	tm.outer_radius = r
	mi.mesh = tm
	mi.material_override = _flat_mat(c)
	mi.position = pos
	add_child(mi)
	markers.append(mi)


func _show_sources() -> void:
	_clear_markers()
	var s: int = rules.side
	var sources := {}
	for st in allowed:
		sources[st.x] = true
	for src in sources:
		var key := _loc_key(src, s)
		var arr: Array = stacks[key]
		var top := _slot_pos(key, maxi(arr.size() - 1, 0)) + Vector3(0, CHECKER_H + 0.03, 0)
		var sel: bool = src == selected
		_ring(top, Color(1.0, 0.85, 0.2, 0.95) if sel else Color(0.4, 0.9, 1.0, 0.6))
	if selected == -99:
		return
	for st in allowed:
		if st.x != selected:
			continue
		var key := _loc_key(st.y, s)
		var arr: Array = stacks[key]
		var pos := _slot_pos(key, arr.size() if st.y == Rules.OFF or rules.points[st.y] * s >= 0 else 0)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.3
		cm.bottom_radius = 0.3
		cm.height = 0.03
		mi.mesh = cm
		mi.material_override = _flat_mat(Color(0.2, 1.0, 0.5, 0.8))
		mi.position = pos + Vector3(0, 0.05, 0)
		if st.y == Rules.OFF:
			mi.position = Vector3(s * 1.85, 0.06, TRAY_Z)
			cm.top_radius = 0.42
			cm.bottom_radius = 0.42
		add_child(mi)
		markers.append(mi)


# ---------------------------------------------------------------- computer

func _ai_roll() -> void:
	if over:
		return
	rules.roll()
	_show_dice(rules.rolled, rules.side)
	var seq: Array = ai.choose(rules.copy(), App.difficulty)
	if seq.is_empty():
		status_label.text = App.t("no_moves")
		get_tree().create_timer(1.4).timeout.connect(func():
			busy = false
			_react_rest("idle", false)
			_finish_turn())
		return
	_react_rest("idle", false)
	_ai_play(seq, 0)


func _ai_play(seq: Array, k: int) -> void:
	if over:
		return
	if k >= seq.size():
		get_tree().create_timer(0.5).timeout.connect(func():
			busy = false
			_finish_turn())
		return
	get_tree().create_timer(0.75 if k == 0 else 0.55).timeout.connect(func():
		play_step(seq[k])
		_fade_used_dice()
		_ai_play(seq, k + 1))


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
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 30)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(status_label)

	roll_button = Button.new()
	roll_button.text = App.t("roll")
	roll_button.add_theme_font_size_override("font_size", 44)
	roll_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	roll_button.custom_minimum_size = Vector2(360, 110)
	roll_button.offset_left = -180
	roll_button.offset_right = 180
	roll_button.offset_top = -330
	roll_button.offset_bottom = -220
	roll_button.pressed.connect(_on_roll)
	root.add_child(roll_button)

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
	_icon_button(bar, "res://ui/undo.png", undo)
	_icon_button(bar, "res://ui/new.png", new_game)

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
	theme_name.text = Boards.name_of(App.bg_board)
	settings_box.visible = true
	settings_box.reset_size()
	settings_box.position = (get_viewport().get_visible_rect().size - settings_box.size) * 0.5


func _step_theme(step: int) -> void:
	apply_theme(App.bg_board + step)
	App.save()
	theme_name.text = Boards.name_of(App.bg_board)
