extends SceneTree
## Play Store screenshots (1080x1920): menu + mid-game positions with each opponent.

var out_dir := ""


func snap(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _initialize() -> void:
	out_dir = OS.get_environment("SHOTS_DIR")
	if out_dir == "":
		out_dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1080, 1920)
	for i in 3:
		await process_frame
	var app = root.get_node("App")
	var lang := OS.get_environment("SHOTS_LANG")
	if lang != "":
		app.lang = lang
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 40:
		await process_frame
	await snap("s0_menu")
	main.queue_free()
	await process_frame
	app.mode = "ai"
	# Italian-style opening so the board looks alive.
	var line := ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5", "c2c3", "g8f6"]
	var setups := [[6, 0, "s1_gold_donkey"], [8, 1, "s2_classic_panda"], [7, 2, "s3_neon_monkey"], [4, 1, "s4_marble_panda"]]
	for st in setups:
		app.theme_id = st[0]
		app.difficulty = st[1]
		var g = load("res://scripts/chess_game.gd").new()
		root.add_child(g)
		for i in 20:
			await process_frame
		for uci in line:
			var m := _find(g.rules, uci)
			if m >= 0:
				g.rules.make_move(m)
		g._spawn_all()
		for i in 40:
			await process_frame
		await snap(st[2])
		g.queue_free()
		for i in 3:
			await process_frame
	print("STORE DONE")
	quit(0)


func _find(rules, uci: String) -> int:
	var f := (uci.unicode_at(0) - 97) + (uci.unicode_at(1) - 49) * 8
	var t := (uci.unicode_at(2) - 97) + (uci.unicode_at(3) - 49) * 8
	for m in rules.legal_moves():
		if (m & 63) == f and ((m >> 6) & 63) == t:
			return m
	return -1
