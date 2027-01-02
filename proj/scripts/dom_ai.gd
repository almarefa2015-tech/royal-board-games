extends RefCounted
## Dominoes computer player.

var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


## Returns Vector3i(hand_index, end, 0) for player p, or Vector3i(-1, 0, 0) if it can't play.
func choose(r, p: int, level: int) -> Vector3i:
	var options: Array[Vector3i] = r.plays(p)
	if options.is_empty():
		return Vector3i(-1, 0, 0)
	level = clampi(level, 0, 8)
	var noise: float = [3.0, 2.6, 2.2, 1.8, 1.4, 1.0, 0.6, 0.3, 0.0][level]
	var random_p: float = [0.75, 0.55, 0.35, 0.2, 0.1, 0.05, 0.0, 0.0, 0.0][level]
	level = level / 3   # 0 easy / 1 medium / 2 hard thinking below
	if rng.randf() < random_p:
		return options[rng.randi_range(0, options.size() - 1)]
	var best := options[0]
	var best_v := -1e9
	var hand: Array = r.hands[p]
	for o in options:
		var t: Vector2i = hand[o.x]
		var v := float(t.x + t.y)              # shed heavy tiles
		if t.x == t.y:
			v += 4.0                            # doubles are hard to place later
		# keep numbers we still hold so we can follow later
		var new_end := _new_end(r, t, o.y)
		var follow := 0
		for k in hand.size():
			if k == o.x:
				continue
			var h: Vector2i = hand[k]
			if h.x == new_end or h.y == new_end:
				follow += 1
		v += follow * (1.5 if level >= 1 else 0.5)
		if level >= 2:
			# avoid opening a number the opponent is likely to hold: count what's visible
			var seen := 0
			for e in r.chain:
				var s: Vector2i = e.t
				if s.x == new_end or s.y == new_end:
					seen += 1
			for h in hand:
				if h.x == new_end or h.y == new_end:
					seen += 1
			v += seen * 0.8
		v += rng.randf() * noise
		if v > best_v:
			best_v = v
			best = o
	return best


func _new_end(r, t: Vector2i, end: int) -> int:
	if r.chain.is_empty():
		return t.y
	var cur: int = r.left_end if end == 0 else r.right_end
	return t.y if t.x == cur else t.x
