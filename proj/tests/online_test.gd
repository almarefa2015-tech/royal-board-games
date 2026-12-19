extends SceneTree
## CI test against the real Firebase database: create room, join, send a move both ways.



func wait_until(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await create_timer(0.1).timeout
		t += 0.1
	return cond.call()


func _initialize() -> void:
	await process_frame
	await process_frame
	print("App present: ", root.has_node("App"))
	var OnlineScript = load("res://scripts/online.gd")
	var host = OnlineScript.new()
	var guest = OnlineScript.new()
	root.add_child(host)
	root.add_child(guest)
	var created := [""]
	var joined := [false]
	var errs := []
	host.room_created.connect(func(c): created[0] = c)
	guest.joined.connect(func(): joined[0] = true)
	host.failed.connect(func(r): errs.append("host " + r))
	guest.failed.connect(func(r): errs.append("guest " + r))
	host.create_room()
	var ok: bool = await wait_until(func(): return created[0] != "" or not errs.is_empty(), 20.0)
	print("room created: ", created[0], " errors: ", errs)
	if created[0] == "":
		print("ONLINE RESULT: FAILED create")
		quit(1)
		return
	guest.join_room(created[0])
	ok = await wait_until(func(): return joined[0] or not errs.is_empty(), 20.0)
	ok = await wait_until(func(): return host.status == "playing", 20.0)
	print("host sees status: ", host.status)
	host.send_move(0, 796, 299.5) # e2-e4 style int
	ok = await wait_until(func(): return guest.moves.size() >= 1, 20.0)
	print("guest got: ", guest.moves)
	guest.send_move(1, 2484, 298.0)
	var ok2: bool = await wait_until(func(): return host.moves.size() >= 2, 20.0)
	print("host got: ", host.moves)
	var good: bool = host.status == "playing" and guest.moves.size() >= 1 and int(guest.moves[0]["m"]) == 796 and ok2 and int(host.moves[1]["m"]) == 2484
	host.leave()
	await wait_until(func(): return guest.status == "left", 10.0)
	print("guest sees status after leave: ", guest.status)
	print("ONLINE RESULT: ", "OK" if good else "FAILED")
	quit(0 if good else 1)
