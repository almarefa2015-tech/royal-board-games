extends Node
## Online play through Firebase Realtime Database (REST + polling).
## rooms/<code> = {status: "waiting" | "playing" | "left", clock: minutes, host_side: 1, moves: [{m, t}, ...]}

signal room_created(code: String)
signal joined
signal failed(reason: String)

const POLL_SECONDS := 1.0

var code := ""
var side := 1
var room_seed := 0
var status := ""
var moves: Array = [] # [{m:int, t:float}] in order, both players
var active := false

var _poll: HTTPRequest
var _send: HTTPRequest
var _queue: Array = [] # [method, path, body]
var _sending := false
var _timer := 0.0
var _poll_busy := false


func _ready() -> void:
	_poll = HTTPRequest.new()
	_poll.timeout = 8.0
	add_child(_poll)
	_poll.request_completed.connect(_on_poll)
	_send = HTTPRequest.new()
	_send.timeout = 8.0
	add_child(_send)
	_send.request_completed.connect(_on_sent)


func _app() -> Node:
	return get_node("/root/App")


func base_url() -> String:
	return _app().FIREBASE_URL.trim_suffix("/")


func available() -> bool:
	return base_url() != ""


func _url(path: String) -> String:
	return "%s/rooms/%s%s.json" % [base_url(), code, path]


# ---------------------------------------------------------------- lobby

func create_room() -> void:
	reset()
	code = "%06d" % randi_range(0, 999999)
	side = 1
	room_seed = randi() % 1000000000
	var body := {"game": _app().game, "seed": room_seed, "status": "waiting", "clock": _app().clock_minutes, "inc": _app().increment_seconds, "move": _app().move_seconds, "host_side": 1, "created": {".sv": "timestamp"}}
	var req := HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(func(result: int, rc: int, _h, _b):
		req.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and rc == 200:
			status = "waiting"
			active = true
			room_created.emit(code)
		else:
			failed.emit("network"))
	req.request(_url(""), ["Content-Type: application/json"], HTTPClient.METHOD_PUT, JSON.stringify(body))


func join_room(c: String) -> void:
	reset()
	code = c.strip_edges()
	side = -1
	var req := HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(func(result: int, rc: int, _h, b: PackedByteArray):
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or rc != 200:
			failed.emit("network")
			return
		var data = JSON.parse_string(b.get_string_from_utf8())
		if typeof(data) != TYPE_DICTIONARY:
			failed.emit("not_found")
			return
		if str(data.get("status", "")) != "waiting":
			failed.emit("room_full")
			return
		_app().game = str(data.get("game", "chess"))
		room_seed = int(data.get("seed", 0))
		_app().clock_minutes = int(data.get("clock", _app().clock_minutes))
		_app().increment_seconds = int(data.get("inc", 0))
		_app().move_seconds = int(data.get("move", 0))
		_patch({"status": "playing"})
		status = "playing"
		active = true
		joined.emit())
	req.request(_url(""))


func leave() -> void:
	if active and code != "":
		_patch({"status": "left"})
	active = false


func reset() -> void:
	code = ""
	status = ""
	moves.clear()
	active = false
	_queue.clear()


# ---------------------------------------------------------------- game

func send_move(index: int, m, t: float) -> void:
	_queue.append([HTTPClient.METHOD_PUT, "/moves/%d" % index, {"m": m, "t": snappedf(t, 0.1)}])
	_flush()


func _patch(d: Dictionary) -> void:
	_queue.append([HTTPClient.METHOD_PATCH, "", d])
	_flush()


func _flush() -> void:
	if _sending or _queue.is_empty():
		return
	var job: Array = _queue[0]
	_sending = true
	var err := _send.request(_url(job[1]), ["Content-Type: application/json"], job[0], JSON.stringify(job[2]))
	if err != OK:
		_sending = false


func _on_sent(result: int, rc: int, _h, _b) -> void:
	_sending = false
	if result == HTTPRequest.RESULT_SUCCESS and rc == 200:
		_queue.pop_front()
	# on failure the job stays queued and is retried on the next poll tick
	_flush()


func _process(delta: float) -> void:
	if not active:
		return
	_timer += delta
	if _timer < POLL_SECONDS:
		return
	_timer = 0.0
	if not _sending and not _queue.is_empty():
		_flush()
	if not _poll_busy:
		_poll_busy = true
		if _poll.request(_url("")) != OK:
			_poll_busy = false


func _on_poll(result: int, rc: int, _h, b: PackedByteArray) -> void:
	_poll_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or rc != 200:
		return
	var data = JSON.parse_string(b.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		return
	status = str(data.get("status", status))
	var raw = data.get("moves", [])
	var list: Array = []
	if typeof(raw) == TYPE_ARRAY:
		list = raw
	elif typeof(raw) == TYPE_DICTIONARY:
		var keys: Array = raw.keys()
		keys.sort_custom(func(a, b2): return int(a) < int(b2))
		for k in keys:
			if int(k) != list.size():
				break
			list.append(raw[k])
	var parsed: Array = []
	for e in list:
		if typeof(e) != TYPE_DICTIONARY:
			break
		var mv = e.get("m", -1)
		if typeof(mv) == TYPE_FLOAT:
			mv = int(mv)
		parsed.append({"m": mv, "t": float(e.get("t", 0.0))})
	if parsed.size() >= moves.size():
		moves = parsed
