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
	for lvl in 9:
		var t0 := Time.get_ticks_msec()
		var m: int = ai.best_move(r2, lvl)
		print("chess level %d: %d ms" % [lvl + 1, Time.get_ticks_msec() - t0])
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
	# ---- backgammon rules: specific cases
	var BG = load("res://scripts/bg_rules.gd")
	var b = BG.new()
	b.roll(6, 5)
	var opening: Array = b.sequences()
	check("bg opening has sequences", opening.size() > 5, true)
	check("bg opening uses both dice", opening[0].size(), 2)
	b.roll(3, 3)
	check("bg doubles four steps", b.sequences()[0].size(), 4)
	# entering from the bar against a closed board
	var c = BG.new()
	c.points.fill(0)
	for i in range(18, 24):
		c.points[i] = -2
	c.points[3] = -3
	c.bar[1] = 1
	c.points[10] = 14
	c.roll(2, 5)
	check("bg blocked entry no moves", c.sequences(), [[]])
	# bearing off with a higher die
	var d = BG.new()
	d.points.fill(0)
	d.points[0] = 2
	d.points[23] = -15
	d.off[1] = 13
	d.roll(6, 1)
	var bo: Array = d.sequences()
	var bears := 0
	for st in bo[0]:
		if st.y == BG.OFF:
			bears += 1
	check("bg bear off both", bears, 2)
	# full random games between two computer players
	var BAI = load("res://scripts/bg_ai.gd")
	var bai = BAI.new()
	var finished := 0
	for g in 6:
		var rr = BG.new()
		var turns := 0
		while rr.winner() == 0 and turns < 600:
			rr.roll()
			var seq: Array = bai.choose(rr.copy(), g % 3)
			for st in seq:
				rr.apply_step(st)
			var total_w: int = rr.bar[1] + rr.off[1]
			var total_b: int = rr.bar[-1] + rr.off[-1]
			for i in 24:
				total_w += rr.count(i, 1)
				total_b += rr.count(i, -1)
			if total_w != 15 or total_b != 15:
				check("bg checker count", [total_w, total_b], [15, 15])
				break
			rr.end_turn()
			turns += 1
		if rr.winner() != 0:
			finished += 1
	check("bg ai games finish", finished, 6)
	# the backgammon scene boots and the human can roll
	app.game = "backgammon"
	var bgs = load("res://scripts/backgammon_game.gd").new()
	root.add_child(bgs)
	for i in 10:
		await process_frame
	check("bg checkers spawned", bgs.stacks["p23"].size(), 2)
	bgs._on_roll()
	await create_timer(1.2).timeout
	check("bg allowed after roll", bgs.allowed.size() > 0, true)
	bgs.queue_free()
	app.game = "chess"
	# ---- dominoes: computer vs computer matches
	var DR = load("res://scripts/dom_rules.gd")
	var DA = load("res://scripts/dom_ai.gd")
	var dai = DA.new()
	var matches := 0
	for g in 4:
		var dr = DR.new()
		dr.reset_match()
		var starter := 0
		var rounds := 0
		while dr.match_winner() < 0 and rounds < 60:
			dr.new_round(1000 + g * 100 + rounds, starter)
			var guard := 0
			while not dr.round_over and guard < 300:
				guard += 1
				var dc: Vector3i = dai.choose(dr, dr.turn, g % 3)
				if dc.x >= 0:
					dr.play(dc.x, dc.y)
				elif not dr.boneyard.is_empty():
					dr.draw()
				else:
					dr.pass_turn()
			var tiles: int = dr.hands[0].size() + dr.hands[1].size() + dr.boneyard.size() + dr.chain.size()
			if tiles != 28:
				check("dom tile count", tiles, 28)
			# the chain must always match end to end
			for q in range(1, dr.chain.size()):
				var aa: Vector2i = DR.shown(dr.chain[q - 1])
				var bb: Vector2i = DR.shown(dr.chain[q])
				if aa.y != bb.x:
					check("dom chain links", [aa, bb], "matching")
					break
			starter = maxi(dr.round_winner, 0)
			rounds += 1
		if dr.match_winner() >= 0:
			matches += 1
	check("dom matches finish", matches, 4)
	var same_a = DR.new()
	var same_b = DR.new()
	same_a.new_round(777, 0)
	same_b.new_round(777, 0)
	check("dom deterministic deal", str(same_a.hands), str(same_b.hands))
	app.game = "dominoes"
	var dgs = load("res://scripts/dominoes_game.gd").new()
	root.add_child(dgs)
	for i in 10:
		await process_frame
	check("dom hand dealt", dgs.hand_nodes.size(), 7)
	dgs.queue_free()
	app.game = "chess"
	print("SMOKE RESULT: ", "OK" if fails == 0 else "FAILED %d" % fails)
	quit(1 if fails else 0)
