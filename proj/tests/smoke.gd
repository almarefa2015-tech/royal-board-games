extends SceneTree
## CI smoke test: rules perft, AI move, and booting the menu + chess scene headless.

const Rules = preload("res://scripts/chess_rules.gd")
const AI = preload("res://scripts/chess_ai.gd")

var fails := 0


func perft(r, depth: int) -> int:
	if depth == 0:
		return 1
	var n := 0
	for m in r.legal_moves():
		r.make_move(m)
		n += perft(r, depth - 1)
		r.undo_move()
	return n


func check(name: String, got, want) -> void:
	if got == want:
		print("PASS ", name, " = ", got)
	else:
		print("FAIL ", name, " got ", got, " want ", want)
		fails += 1


func _initialize() -> void:
	var r = Rules.new()
	r.track = false
	check("perft1", perft(r, 1), 20)
	check("perft2", perft(r, 2), 400)
	check("perft3", perft(r, 3), 8902)
	# "Kiwipete" position: castling, en passant, promotions
	var k = Rules.new()
	k.track = false
	k.board.fill(0)
	var fen_rows := ["r3k2r", "p1ppqpb1", "bn2pnp1", "3PN3", "1p2P3", "2N2Q1p", "PPPBBPPP", "R3K2R"]
	var map := {"p": 1, "n": 2, "b": 3, "r": 4, "q": 5, "k": 6}
	for i in 8:
		var rank := 7 - i
		var f := 0
		for ch in fen_rows[i]:
			if ch.is_valid_int():
				f += int(ch)
			else:
				var v: int = map[ch.to_lower()]
				k.board[rank * 8 + f] = v if ch == ch.to_upper() else -v
				f += 1
	k.side = 1
	k.castling = 15
	k.ep = -1
	check("kiwipete1", perft(k, 1), 48)
	check("kiwipete2", perft(k, 2), 2039)
	var ai = AI.new()
	var r2 = Rules.new()
	for lvl in 3:
		var m: int = ai.best_move(r2, lvl)
		check("ai level %d legal" % lvl, r2.legal_moves().has(m), true)
	# scholar's mate detection
	var s = Rules.new()
	for mv in [[12, 28], [52, 36], [5, 26], [57, 42], [3, 39], [62, 45], [39, 53]]:
		for lm in s.legal_moves():
			if Rules.mv_from(lm) == mv[0] and Rules.mv_to(lm) == mv[1]:
				s.make_move(lm)
				break
	check("checkmate", s.game_state(), "checkmate")
	# boot the real game scene for a few frames
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.call("_start_game")
	for i in 10:
		await process_frame
	print("scene boot OK")
	var app0 = root.get_node("App")
	app0.clock_minutes = 5
	app0.increment_seconds = 2
	app0.move_seconds = 15
	var tg = load("res://scripts/chess_game.gd").new()
	root.add_child(tg)
	for i in 5:
		await process_frame
	var before: float = tg.clocks[1]
	tg.play_move(tg.rules.legal_moves()[0])
	for i in 40:
		await process_frame
	check("increment added", tg.clocks[1] > before, true)
	check("move timer reset", tg.move_left > 14.0, true)
	tg.queue_free()
	app0.move_seconds = 0
	app0.increment_seconds = 0
	var app = root.get_node("App")
	app.mode = "online"
	app.online_side = -1
	main.call("_show_menu")
	await process_frame
	main.call("_open_lobby")
	var og = load("res://scripts/chess_game.gd").new()
	root.add_child(og)
	for i in 10:
		await process_frame
	check("online side", og.human_side, -1)
	og.queue_free()
	app.mode = "ai"
	print("SMOKE RESULT: ", "OK" if fails == 0 else "FAILED %d" % fails)
	quit(1 if fails else 0)
