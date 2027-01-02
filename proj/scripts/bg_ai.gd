extends RefCounted
## Backgammon computer player: scores every legal way to play the roll with a
## positional heuristic. Easy plays loosely, medium decently, hard carefully.

var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


## Returns the chosen sequence (Array of Vector3i steps) for r.side and r.dice.
func choose(r, level: int) -> Array:
	var seqs: Array = r.sequences()
	if seqs.size() <= 1:
		return seqs[0] if seqs.size() == 1 else []
	level = clampi(level, 0, 8)
	var tier := level / 3
	var scored: Array = []
	var seen := {}
	var s: int = r.side
	for seq in seqs:
		var t = r.copy()
		for st in seq:
			t.apply_step(st)
		var key := str(t.points) + str(t.bar) + str(t.off)
		if seen.has(key):
			continue
		seen[key] = true
		var v := evaluate(t, s, tier)
		scored.append([v, seq])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	# level 1..9: chance to play the best move, otherwise a pick from the top part of the list
	var best_p: float = [0.1, 0.25, 0.4, 0.55, 0.68, 0.8, 0.88, 0.95, 1.0][level]
	var top: float = [0.7, 0.55, 0.45, 0.35, 0.25, 0.2, 0.15, 0.1, 0.0][level]
	if rng.randf() < best_p:
		return scored[0][1]
	var n := maxi(1, int(ceil(scored.size() * top)))
	return scored[rng.randi_range(0, n - 1)][1]


func evaluate(t, s: int, level: int) -> float:
	var o := -s
	var v := 0.0
	# race: fewer pips to travel is better
	v += (t.pips(o) - t.pips(s)) * 1.0
	# borne off and opponent on the bar
	v += t.off[s] * 6.0
	v += t.bar[o] * (10.0 if level >= 1 else 6.0)
	v -= t.bar[s] * 8.0
	var contact := _contact(t, s)
	var prime := 0
	var best_prime := 0
	for k in 24:
		# walk from my home outward so primes count in my direction
		var i := k if s == 1 else 23 - k
		var c: int = t.count(i, s)
		var rel := k # 0 = deepest home point
		if c >= 2:
			v += 2.5 + (3.0 if rel <= 5 else 0.0) + (2.0 if rel == 4 or rel == 6 else 0.0)
			if c > 3:
				v -= (c - 3) * 0.6 # don't over-stack
			prime += 1
			best_prime = maxi(best_prime, prime)
		else:
			prime = 0
		if c == 1 and contact:
			var shots := _shots(t, i, s)
			v -= (2.0 + shots * (1.6 if level >= 2 else 1.0)) * (1.4 if rel <= 5 else 1.0)
	v += best_prime * best_prime * 0.8
	return v


func _contact(t, s: int) -> bool:
	# are the armies still able to hit each other?
	var my_back := -1
	var their_back := -1
	for i in 24:
		if t.count(i, s) > 0:
			my_back = maxi(my_back, i if s == 1 else 23 - i)
		if t.count(i, -s) > 0:
			their_back = maxi(their_back, i if -s == 1 else 23 - i)
	if t.bar[s] > 0 or t.bar[-s] > 0:
		return true
	return my_back + their_back >= 23


func _shots(t, i: int, s: int) -> int:
	# opposing checkers within 12 pips "behind" this blot (in their travel direction)
	var n := 0
	for d in range(1, 13):
		var j := i - d if s == 1 else i + d
		if j < 0 or j > 23:
			break
		if t.count(j, -s) > 0:
			n += 2 if d <= 6 else 1
	if t.bar[-s] > 0:
		var dist := i + 1 if s == 1 else 24 - i
		if dist <= 6:
			n += 2
	return n
