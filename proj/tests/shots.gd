extends SceneTree
## CI screenshots: menu + every material, wide view and close-up.

const ChessGame = preload("res://scripts/chess_game.gd")

var out_dir := ""


func snap(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _initialize() -> void:
	out_dir = OS.get_environment("SHOTS_DIR")
	if out_dir == "":
		out_dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(720, 1280)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 40:
		await process_frame
	await snap("00_menu")
	main.queue_free()
	await process_frame
	var only := OS.get_environment("SHOTS_THEMES")
	for id in 8:
		if only != "" and not (str(id) in only.split(",")):
			continue
		root.get_node("App").theme_id = id
		var g = ChessGame.new()
		root.add_child(g)
		for i in 60:
			await process_frame
		await snap("t%d_wide" % id)
		g.camera.look_at_from_position(Vector3(1.5, 3.2, 5.6), Vector3(0.0, 0.5, 2.2), Vector3.UP)
		for i in 5:
			await process_frame
		await snap("t%d_close" % id)
		g.queue_free()
		for i in 3:
			await process_frame
	print("SHOTS DONE")
	quit(0)
