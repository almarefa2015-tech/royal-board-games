extends SceneTree
## CI screenshots of dominoes mid-round on several materials.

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
	app.game = "dominoes"
	for st in [[8, 0], [6, 2], [7, 1]]:
		app.theme_id = st[0]
		app.difficulty = st[1]
		var g = load("res://scripts/dominoes_game.gd").new()
		root.add_child(g)
		for i in 20:
			await process_frame
		await snap("dom_t%d_start" % st[0])
		# play 12 actions quickly with the AI for both sides (no animations)
		for k in 14:
			if g.rules.round_over:
				break
			var c: Vector3i = g.ai.choose(g.rules, g.rules.turn, 2)
			if c.x >= 0:
				var first: bool = g.rules.chain.is_empty()
				var e: Dictionary = g.rules.play(c.x, c.y)
				if first:
					e["first"] = true
			elif not g.rules.boneyard.is_empty():
				g.rules.draw()
			else:
				g.rules.pass_turn()
		g.busy = false
		g.rules.turn = g.me
		g._rebuild_all()
		g._next_turn()
		var pl: Array = g.rules.plays(g.me)
		if not pl.is_empty():
			g.selected = pl[0].x
			g._layout_hands()
			g._show_markers()
		for i in 20:
			await process_frame
		await snap("dom_t%d_mid" % st[0])
		g.queue_free()
		for i in 3:
			await process_frame
	print("DOM SHOTS DONE")
	quit(0)
