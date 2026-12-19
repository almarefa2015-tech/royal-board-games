extends SceneTree
## Renders the board with the single lamp placed at different angles.

const SPOTS := {
	"A_front_left": Vector3(-1.5, 11.0, 3.0),
	"B_overhead": Vector3(0.0, 12.0, 0.2),
	"C_back_rim": Vector3(0.0, 8.0, -9.0),
	"D_side_low": Vector3(-10.0, 6.0, 0.5),
	"E_front_right": Vector3(5.0, 9.0, 7.0),
	"F_back_left": Vector3(-6.0, 10.0, -6.0),
}


func snap(dir: String, name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("shot ", name)


func _initialize() -> void:
	var dir := OS.get_environment("SHOTS_DIR")
	DirAccess.make_dir_recursive_absolute(dir)
	root.size = Vector2i(720, 1600)
	var app = root.get_node("App")
	app.theme_id = int(OS.get_environment("LAMP_THEME")) if OS.get_environment("LAMP_THEME") != "" else 6
	var g = load("res://scripts/chess_game.gd").new()
	root.add_child(g)
	for i in 60:
		await process_frame
	for key in SPOTS:
		g.lamp.position = SPOTS[key]
		g.lamp.look_at(Vector3(0, 0, 0.3), Vector3.UP)
		g.camera.look_at_from_position(Vector3(0, 9.4, 6.2), Vector3(0, 0, 0.55), Vector3.UP)
		await snap(dir, key + "_wide")
		g.camera.look_at_from_position(Vector3(1.5, 3.2, 5.6), Vector3(0.0, 0.5, 2.2), Vector3.UP)
		await snap(dir, key + "_close")
	print("SHOTS DONE")
	quit(0)
