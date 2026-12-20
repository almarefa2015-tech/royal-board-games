extends SceneTree
## CI screenshots of backgammon: board per theme, after a roll and mid-game.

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
	for i in 3:
		await process_frame
	var app = root.get_node("App")
	app.mode = "ai"
	app.game = "backgammon"
	for st in [[8, 1], [6, 2], [7, 0], [0, 1]]:
		app.theme_id = st[0]
		app.difficulty = st[1]
		var g = load("res://scripts/backgammon_game.gd").new()
		root.add_child(g)
		for i in 30:
			await process_frame
		await snap("bg_t%d_start" % st[0])
		g._on_roll()
		for i in 50:
			await process_frame
		if not g.allowed.is_empty():
			g._select(g.allowed[0].x)
			for i in 5:
				await process_frame
		await snap("bg_t%d_roll" % st[0])
		# let the computer play a full turn
		if not g.allowed.is_empty():
			var seq: Array = g.ai.choose(g.rules.copy(), 2)
			for step in seq:
				g._play_human(step)
				for i in 40:
					await process_frame
		for i in 200:
			await process_frame
		await snap("bg_t%d_after" % st[0])
		g.queue_free()
		for i in 3:
			await process_frame
	print("BG SHOTS DONE")
	quit(0)
