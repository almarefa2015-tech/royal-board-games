extends RefCounted
## Backgammon rules.
## points[i] > 0: white checkers, < 0: black checkers. White moves 23 -> 0 and bears
## off below 0 (home 0..5). Black moves 0 -> 23 and bears off above 23 (home 18..23).
## A step is a Vector3i(from, to, die); from == BAR for the bar, to == OFF for bearing off.

const BAR := 24
const OFF := 25
const WHITE := 1
const BLACK := -1

var points: Array[int] = []
var bar := {1: 0, -1: 0}
var off := {1: 0, -1: 0}
var side := WHITE
var dice: Array[int] = []      # dice still to play this turn
var rolled: Array[int] = []    # the two dice as rolled
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()
	reset()


func reset() -> void:
	points.clear()
	points.resize(24)
	points.fill(0)
	# standard opening position
	points[23] = 2
	points[12] = 5
	points[7] = 3
	points[5] = 5
	points[0] = -2
	points[11] = -5
	points[16] = -3
	points[18] = -5
	bar = {1: 0, -1: 0}
	off = {1: 0, -1: 0}
	side = WHITE
	dice.clear()
	rolled.clear()


func copy():
	var r = get_script().new()
	r.points = points.duplicate()
	r.bar = bar.duplicate()
	r.off = off.duplicate()
	r.side = side
	r.dice = dice.duplicate()
	r.rolled = rolled.duplicate()
	return r


func snapshot() -> Dictionary:
	return {"p": points.duplicate(), "b": bar.duplicate(), "o": off.duplicate(),
		"s": side, "d": dice.duplicate(), "r": rolled.duplicate()}


func restore(s: Dictionary) -> void:
	points = s.p.duplicate()
	bar = s.b.duplicate()
	off = s.o.duplicate()
	side = s.s
	dice = s.d.duplicate()
	rolled = s.r.duplicate()


func roll(a: int = 0, b: int = 0) -> void:
	if a == 0:
		a = rng.randi_range(1, 6)
		b = rng.randi_range(1, 6)
	rolled = [a, b]
	dice = [a, a, a, a] if a == b else [a, b]


func count(i: int, s: int) -> int:
	var v: int = points[i]
	return v * s if v * s > 0 else 0


func all_home(s: int) -> bool:
	if bar[s] > 0:
		return false
	for i in 24:
		if count(i, s) > 0:
			var home := i <= 5 if s == WHITE else i >= 18
			if not home:
				return false
	return true


func entry_point(s: int, d: int) -> int:
	return 24 - d if s == WHITE else d - 1


func _open(i: int, s: int) -> bool:
	return points[i] * -s < 2


## All legal single steps for side s with die d (ignores the max-dice rule).
func steps_for_die(s: int, d: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if bar[s] > 0:
		var e := entry_point(s, d)
		if _open(e, s):
			out.append(Vector3i(BAR, e, d))
		return out
	var home := all_home(s)
	for i in 24:
		if count(i, s) == 0:
			continue
		var dest := i - d if s == WHITE else i + d
		if dest >= 0 and dest <= 23:
			if _open(dest, s):
				out.append(Vector3i(i, dest, d))
		elif home:
			var exact := dest == -1 if s == WHITE else dest == 24
			if exact or not _has_farther(i, s):
				out.append(Vector3i(i, OFF, d))
	return out


func _has_farther(i: int, s: int) -> bool:
	if s == WHITE:
		for j in range(i + 1, 6):
			if count(j, s) > 0:
				return true
	else:
		for j in range(18, i):
			if count(j, s) > 0:
				return true
	return false


## Apply one step; returns true when it hit an opposing blot.
func apply_step(st: Vector3i) -> bool:
	var s := side
	var hit := false
	if st.x == BAR:
		bar[s] -= 1
	else:
		points[st.x] -= s
	if st.y == OFF:
		off[s] += 1
	else:
		if points[st.y] == -s:
			points[st.y] = 0
			bar[-s] += 1
			hit = true
		points[st.y] += s
	var k := dice.find(st.z)
	if k >= 0:
		dice.remove_at(k)
	return hit


## Every legal way to play the remaining dice: arrays of steps, all of maximal length,
## honouring "use the higher die when only one can be played".
func sequences() -> Array:
	var all: Array = []
	_seq_rec([], all)
	var best := 0
	for seq in all:
		best = maxi(best, seq.size())
	var out: Array = []
	for seq in all:
		if seq.size() == best:
			out.append(seq)
	if best == 1 and dice.size() == 2 and dice[0] != dice[1]:
		var hi := maxi(dice[0], dice[1])
		var with_hi: Array = out.filter(func(q): return q[0].z == hi)
		if not with_hi.is_empty():
			out = with_hi
	if best == 0:
		return [[]]
	return out


func _seq_rec(prefix: Array, out: Array) -> void:
	var tried := {}
	var any := false
	for d in dice:
		if tried.has(d):
			continue
		tried[d] = true
		for st in steps_for_die(side, d):
			any = true
			var snap := snapshot()
			apply_step(st)
			var np := prefix.duplicate()
			np.append(st)
			_seq_rec(np, out)
			restore(snap)
	if not any:
		out.append(prefix)


## Steps allowed next, given legal full sequences and the steps already played this turn.
static func next_steps(seqs: Array, played: Array) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var n := played.size()
	for seq in seqs:
		if seq.size() <= n:
			continue
		var ok := true
		for k in n:
			if seq[k] != played[k]:
				ok = false
				break
		if ok and not out.has(seq[n]):
			out.append(seq[n])
	return out


func end_turn() -> void:
	side = -side
	dice.clear()


func winner() -> int:
	if off[WHITE] == 15:
		return WHITE
	if off[BLACK] == 15:
		return BLACK
	return 0


func pips(s: int) -> int:
	var t := 0
	for i in 24:
		var c := count(i, s)
		if c > 0:
			t += c * (i + 1 if s == WHITE else 24 - i)
	return t + bar[s] * 25
