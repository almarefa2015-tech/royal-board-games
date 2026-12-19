extends SceneTree
## CI screenshots of the AI opponent characters and their reactions.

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
	root.size = Vector2i(720, 1600)
	for i in 3:
		await process_frame
	var app = root.get_node("App")
	app.mode = "ai"
	app.theme_id = 8
	for lvl in [1, 2]:
		app.difficulty = lvl
		var g = load("res://scripts/chess_game.gd").new()
		root.add_child(g)
		for i in 30:
			await process_frame
		print("level ", lvl, " model ", g.opp.has_model(), " anim ", g.opp.anim != null)
		if g.opp.anim:
			print("  clips ", g.opp.anim.get_animation_list())
		await snap("c%d_wide" % lvl)
		g.camera.look_at_from_position(Vector3(0, 4.5, -0.5), Vector3(0, 2.2, -6.6), Vector3.UP)
		for role in ["idle", "think", "point", "taunt", "hit", "jump", "happy", "sad", "dance", "greet"]:
			g.opp.play(role)
			for i in 40:
				await process_frame
			await snap("c%d_%s" % [lvl, role])
		g.queue_free()
		for i in 3:
			await process_frame
	print("CHARS DONE")
	quit(0)
