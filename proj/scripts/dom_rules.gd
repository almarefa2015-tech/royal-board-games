extends RefCounted
## Double-six "draw" dominoes for two players. Tiles are Vector2i(a, b) with a <= b.
## Players: 0 = bottom (white side / host), 1 = top. A round ends when a hand is empty
## or nobody can play; the winner scores the pips left in the other hand. First to TARGET wins.

const TARGET := 100
const HAND := 7

var hands := [[], []]          # Array[Array[Vector2i]]
var boneyard: Array = []
var chain: Array = []          # [{t: Vector2i, flip: bool}] left to right; shown value pair = (x, y) after flip
var left_end := -1
var right_end := -1
var turn := 0
var scores := [0, 0]
var passes := 0
var round_over := false
var round_winner := -1
var rng := RandomNumberGenerator.new()


func new_round(seed_value: int, starter: int) -> void:
	rng.seed = seed_value
	var deck: Array = []
	for a in 7:
		for b in range(a, 7):
			deck.append(Vector2i(a, b))
	# deterministic Fisher-Yates so both phones deal the same tiles online
	for i in range(deck.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	hands = [deck.slice(0, HAND), deck.slice(HAND, HAND * 2)]
	boneyard = deck.slice(HAND * 2)
	chain.clear()
	left_end = -1
	right_end = -1
	turn = starter
	passes = 0
	round_over = false
	round_winner = -1


func reset_match() -> void:
	scores = [0, 0]


## Legal plays for player p: Array of Vector3i(hand_index, end, 0) with end 0 = left, 1 = right.
func plays(p: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var hand: Array = hands[p]
	for i in hand.size():
		var t: Vector2i = hand[i]
		if chain.is_empty():
			out.append(Vector3i(i, 1, 0))
			continue
		if t.x == left_end or t.y == left_end:
			out.append(Vector3i(i, 0, 0))
		if t.x == right_end or t.y == right_end:
			out.append(Vector3i(i, 1, 0))
	return out


func can_play(p: int) -> bool:
	return not plays(p).is_empty()


## Play hand tile i of the current player on an end. Returns the placed chain entry.
func play(i: int, end: int) -> Dictionary:
	var p := turn
	var t: Vector2i = hands[p][i]
	hands[p].remove_at(i)
	var entry := {"t": t, "flip": false, "end": end}
	if chain.is_empty():
		chain.append(entry)
		left_end = t.x
		right_end = t.y
	elif end == 0:
		# shown pair must end with left_end on its right side
		# the shown pair's right number must touch the old left end
		entry.flip = t.y != left_end
		left_end = t.y if entry.flip else t.x
		chain.push_front(entry)
	else:
		entry.flip = t.x != right_end
		right_end = t.x if entry.flip else t.y
		chain.append(entry)
	passes = 0
	_after_action(p)
	return entry


func draw() -> Vector2i:
	var t: Vector2i = boneyard.pop_back()
	hands[turn].append(t)
	return t


func pass_turn() -> void:
	passes += 1
	if passes >= 2:
		_block()
		return
	turn = 1 - turn


func _after_action(p: int) -> void:
	if hands[p].is_empty():
		_end_round(p)
		return
	turn = 1 - turn


func pips(p: int) -> int:
	var s := 0
	for t in hands[p]:
		s += t.x + t.y
	return s


func _block() -> void:
	var a := pips(0)
	var b := pips(1)
	if a == b:
		round_over = true
		round_winner = -1
		return
	_end_round(0 if a < b else 1)


func _end_round(w: int) -> void:
	round_over = true
	round_winner = w
	scores[w] += pips(1 - w)


func match_winner() -> int:
	for p in 2:
		if scores[p] >= TARGET:
			return p
	return -1


## Shown pips of a chain entry, left to right.
static func shown(entry: Dictionary) -> Vector2i:
	var t: Vector2i = entry.t
	return Vector2i(t.y, t.x) if entry.flip else t
