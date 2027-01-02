extends Node
## Entry point: main menu with a 3D showcase, then the selected game.

const ChessGame = preload("res://scripts/chess_game.gd")
const BackgammonGame = preload("res://scripts/backgammon_game.gd")
const DominoesGame = preload("res://scripts/dominoes_game.gd")
const Themes = preload("res://scripts/themes.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Studio = preload("res://scripts/studio.gd")

var menu_layer: CanvasLayer
var showcase: Node3D
var showcase_piece: Node3D
var game: Node
var theme_label: Label
var level_row: VBoxContainer
var menu_root: Control
var lobby: PanelContainer
var lobby_info: Label
var lobby_code: Label
var lobby_share: Button
var lobby_waiting := false
var env: Environment
var table: MeshInstance3D


func _ready() -> void:
	App.net.room_created.connect(_on_room_created)
	App.net.joined.connect(func(): _start_online(-1))
	App.net.failed.connect(func(reason: String):
		if lobby_info:
			lobby_info.text = App.t("err_" + reason))
	_show_menu()


func _process(delta: float) -> void:
	if lobby_waiting and App.net.status == "playing":
		lobby_waiting = false
		_start_online(1)
	if showcase_piece:
		showcase_piece.rotation.y += delta * 0.6


# ---------------------------------------------------------------- showcase

func _build_showcase() -> void:
	showcase = Node3D.new()
	add_child(showcase)
	env = Studio.make_env()
	var we := WorldEnvironment.new()
	we.environment = env
	showcase.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.4
	showcase.add_child(sun)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 40
	showcase.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.6, 4.2), Vector3(0, 0.55, 0), Vector3.UP)
	cam.current = true
	_refresh_showcase()


func _refresh_showcase() -> void:
	var th: Dictionary = Themes.build(App.theme_id)
	env.background_color = th.bg
	if showcase_piece:
		showcase_piece.queue_free()
	showcase_piece = Node3D.new()
	showcase.add_child(showcase_piece)
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.1
	cyl.bottom_radius = 1.15
	cyl.height = 0.12
	base.mesh = cyl
	base.position.y = -0.06
	base.material_override = th.frame
	showcase_piece.add_child(base)
	var top := MeshInstance3D.new()
	var cyl2 := CylinderMesh.new()
	cyl2.top_radius = 1.0
	cyl2.bottom_radius = 1.0
	cyl2.height = 0.02
	top.mesh = cyl2
	top.position.y = 0.01
	top.material_override = th.dark
	showcase_piece.add_child(top)
	_add_model(showcase_piece, "res://models/chess_king.glb", 1.3, Vector3(-0.35, 0.02, 0), th.white)
	_add_model(showcase_piece, "res://models/chess_queen.glb", 1.15, Vector3(0.35, 0.02, 0.1), th.black)


func _add_model(parent: Node3D, path: String, height: float, pos: Vector3, mat: Material) -> void:
	var model: Node3D = load(path).instantiate()
	parent.add_child(model)
	var box := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
		var a: AABB = (mi as MeshInstance3D).get_aabb()
		box = a if first else box.merge(a)
		first = false
	if box.size.y > 0:
		var s := height / box.size.y
		model.scale = Vector3(s, s, s)
		var c := box.get_center()
		model.position = pos + Vector3(-c.x * s, -box.position.y * s, -c.z * s)


# ---------------------------------------------------------------- menu

func _show_menu() -> void:
	if game:
		game.queue_free()
		game = null
	_build_showcase()
	menu_layer = CanvasLayer.new()
	add_child(menu_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.make()
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL if App.is_rtl() else Control.LAYOUT_DIRECTION_LTR
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(root)
	menu_root = root

	var logo := TextureRect.new()
	logo.texture = load("res://ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -150
	logo.offset_right = 150
	logo.offset_top = 150
	logo.offset_bottom = 450
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(logo)
	var title := Label.new()
	title.text = App.t("title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 70
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	title.add_theme_constant_override("outline_size", 10)
	root.add_child(title)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 30
	panel.offset_right = -30
	panel.offset_bottom = -40
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	_section(col, App.t("choose_game"))
	var games := HBoxContainer.new()
	games.add_theme_constant_override("separation", 10)
	col.add_child(games)
	var ggroup := ButtonGroup.new()
	var chess_b := _toggle(games, App.t("chess"), ggroup)
	var bg := _toggle(games, App.t("backgammon"), ggroup)
	var dm := _toggle(games, App.t("dominoes"), ggroup)

	_section(col, App.t("mode"))
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 10)
	col.add_child(modes)
	var mgroup := ButtonGroup.new()
	var ai_b := _toggle(modes, App.t("vs_ai"), mgroup)
	var local_b := _toggle(modes, App.t("vs_local"), mgroup)
	ai_b.button_pressed = App.mode == "ai"
	local_b.button_pressed = App.mode == "local"
	var online := Button.new()
	online.text = App.t("online_play") if App.net.available() else App.t("online")
	online.disabled = not App.net.available()
	online.pressed.connect(_open_lobby)
	col.add_child(online)

	level_row = VBoxContainer.new()
	level_row.add_theme_constant_override("separation", 6)
	col.add_child(level_row)
	var level_label := Label.new()
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.add_theme_font_size_override("font_size", 26)
	level_label.add_theme_color_override("font_color", UiTheme.NEON.lightened(0.35))
	level_row.add_child(level_label)
	var nums := HBoxContainer.new()
	nums.add_theme_constant_override("separation", 6)
	level_row.add_child(nums)
	var show_level := func():
		level_label.text = "%s %d  ·  %s" % [App.t("level"), App.difficulty + 1, App.t(["easy", "medium", "hard"][App.tier()])]
	var lgroup := ButtonGroup.new()
	for i in App.LEVELS:
		var lb := _toggle(nums, str(i + 1), lgroup)
		lb.custom_minimum_size = Vector2(0, 76)
		lb.button_pressed = App.difficulty == i
		lb.pressed.connect(func():
			App.difficulty = i
			show_level.call())
	show_level.call()
	level_row.visible = App.mode == "ai"
	ai_b.pressed.connect(func():
		App.mode = "ai"
		level_row.visible = true)
	local_b.pressed.connect(func():
		App.mode = "local"
		level_row.visible = false)

	var clock_title := _section(col, App.t("clock"))
	var clock_b := Button.new()
	clock_b.text = _clock_summary()
	clock_b.custom_minimum_size = Vector2(0, 84)
	clock_b.pressed.connect(func(): _open_clock_panel(clock_b))
	col.add_child(clock_b)
	var refresh_game := func():
		var is_chess: bool = App.game == "chess"
		clock_title.visible = is_chess
		clock_b.visible = is_chess
		online.disabled = not App.net.available()
	chess_b.pressed.connect(func():
		App.game = "chess"
		refresh_game.call())
	bg.pressed.connect(func():
		App.game = "backgammon"
		refresh_game.call())
	dm.pressed.connect(func():
		App.game = "dominoes"
		refresh_game.call())
	if not App.game in ["chess", "backgammon", "dominoes"]:
		App.game = "chess"
	chess_b.button_pressed = App.game == "chess"
	bg.button_pressed = App.game == "backgammon"
	dm.button_pressed = App.game == "dominoes"
	refresh_game.call()

	_section(col, App.t("material"))
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	col.add_child(trow)
	var prev := Button.new()
	prev.text = "◀"
	prev.custom_minimum_size = Vector2(90, 80)
	trow.add_child(prev)
	theme_label = Label.new()
	theme_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trow.add_child(theme_label)
	var next := Button.new()
	next.text = "▶"
	next.custom_minimum_size = Vector2(90, 80)
	trow.add_child(next)
	prev.pressed.connect(func(): _change_theme(-1))
	next.pressed.connect(func(): _change_theme(1))
	theme_label.text = App.t("t%d" % App.theme_id)

	var play := Button.new()
	play.text = App.t("play")
	play.custom_minimum_size = Vector2(0, 110)
	play.add_theme_font_size_override("font_size", 42)
	play.pressed.connect(_start_game)
	col.add_child(play)


func _section(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UiTheme.NEON.lightened(0.35))
	l.add_theme_font_size_override("font_size", 26)
	parent.add_child(l)
	return l


func _toggle(parent: Control, text: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	if group:
		b.button_group = group
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 84)
	parent.add_child(b)
	return b


func _change_theme(step: int) -> void:
	App.theme_id = posmod(App.theme_id + step, App.THEME_COUNT)
	theme_label.text = App.t("t%d" % App.theme_id)
	_refresh_showcase()


func _start_game() -> void:
	App.save()
	menu_layer.queue_free()
	showcase.queue_free()
	showcase_piece = null
	if App.game == "backgammon":
		game = BackgammonGame.new()
	elif App.game == "dominoes":
		game = DominoesGame.new()
	else:
		game = ChessGame.new()
	add_child(game)
	game.exit_to_menu.connect(func():
		if App.mode == "online":
			App.net.leave()
			App.mode = "ai"
		App.save()
		_show_menu.call_deferred())


# ---------------------------------------------------------------- clock settings

func _clock_summary() -> String:
	var parts: Array[String] = []
	if App.clock_minutes > 0:
		var p := "%d %s" % [App.clock_minutes, App.t("min")]
		if App.increment_seconds > 0:
			p += " + %d%s" % [App.increment_seconds, App.t("sec")]
		parts.append(p)
	if App.move_seconds > 0:
		parts.append("%s %d%s" % [App.t("move_timer"), App.move_seconds, App.t("sec")])
	return App.t("no_clock") if parts.is_empty() else " · ".join(parts)


func _open_clock_panel(summary_button: Button) -> void:
	var panel := PanelContainer.new()
	menu_root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size = Vector2(600, 0)
	panel.add_child(col)
	var rows := [
		["total_time", [0, 3, 5, 10, 15], "clock_minutes", "min"],
		["increment", [0, 2, 5, 10], "increment_seconds", "sec"],
		["move_timer", [0, 15, 30, 60], "move_seconds", "sec"],
	]
	for r in rows:
		_section(col, App.t(r[0]))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		col.add_child(row)
		var group := ButtonGroup.new()
		for v in r[1]:
			var label: String = App.t("none")
			if v > 0:
				if r[3] == "min":
					label = "%d %s" % [v, App.t("min")]
				elif r[0] == "increment":
					label = "+%d%s" % [v, App.t("sec")]
				else:
					label = "%d%s" % [v, App.t("sec")]
			var b := _toggle(row, label, group)
			b.custom_minimum_size = Vector2(0, 76)
			b.button_pressed = int(App.get(r[2])) == v
			var key: String = r[2]
			b.pressed.connect(func(): App.set(key, v))
	var done := Button.new()
	done.text = App.t("done")
	done.custom_minimum_size = Vector2(0, 90)
	done.pressed.connect(func():
		App.save()
		summary_button.text = _clock_summary()
		panel.queue_free())
	col.add_child(done)
	panel.reset_size()
	panel.position = (get_viewport().get_visible_rect().size - panel.size) * 0.5


# ---------------------------------------------------------------- online lobby

func _open_lobby() -> void:
	if lobby:
		lobby.queue_free()
	lobby = PanelContainer.new()
	menu_root.add_child(lobby)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size = Vector2(560, 0)
	lobby.add_child(col)
	var title := Label.new()
	title.text = App.t("online_play")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	col.add_child(title)
	var create := Button.new()
	create.text = App.t("create_room")
	create.custom_minimum_size = Vector2(0, 96)
	col.add_child(create)
	lobby_code = Label.new()
	lobby_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_code.add_theme_font_size_override("font_size", 64)
	lobby_code.add_theme_color_override("font_color", Color(0.6, 1.0, 1.0))
	lobby_code.visible = false
	col.add_child(lobby_code)
	lobby_share = Button.new()
	lobby_share.text = App.t("share")
	lobby_share.custom_minimum_size = Vector2(0, 90)
	lobby_share.visible = false
	col.add_child(lobby_share)
	var jrow := HBoxContainer.new()
	jrow.add_theme_constant_override("separation", 10)
	col.add_child(jrow)
	var edit := LineEdit.new()
	edit.placeholder_text = App.t("room_code")
	edit.max_length = 6
	edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	edit.custom_minimum_size = Vector2(0, 90)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.add_theme_font_size_override("font_size", 40)
	jrow.add_child(edit)
	var join := Button.new()
	join.text = App.t("join")
	join.custom_minimum_size = Vector2(170, 90)
	jrow.add_child(join)
	lobby_info = Label.new()
	lobby_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(lobby_info)
	var cancel := Button.new()
	cancel.text = App.t("cancel")
	cancel.custom_minimum_size = Vector2(0, 86)
	col.add_child(cancel)

	create.pressed.connect(func():
		lobby_info.text = App.t("connecting")
		App.net.create_room())
	join.pressed.connect(func():
		if edit.text.strip_edges().length() == 6:
			lobby_info.text = App.t("connecting")
			App.net.join_room(edit.text))
	lobby_share.pressed.connect(func():
		DisplayServer.clipboard_set(App.net.code)
		OS.shell_open("https://wa.me/?text=" + (App.t("share_text") + App.net.code).uri_encode()))
	cancel.pressed.connect(func():
		lobby_waiting = false
		App.net.leave()
		lobby.queue_free()
		lobby = null)
	lobby.reset_size()
	lobby.position = (get_viewport().get_visible_rect().size - lobby.size) * 0.5


func _on_room_created(code: String) -> void:
	if lobby == null:
		return
	lobby_code.text = code
	lobby_code.visible = true
	lobby_share.visible = true
	lobby_info.text = App.t("waiting_friend")
	lobby_waiting = true
	lobby.reset_size()
	lobby.position = (get_viewport().get_visible_rect().size - lobby.size) * 0.5


func _start_online(side: int) -> void:
	lobby_waiting = false
	if lobby:
		lobby.queue_free()
		lobby = null
	App.mode = "online"
	App.online_side = side
	_start_game()
