extends RefCounted
## Alpha-beta chess engine for the "vs computer" mode.

const VAL := [0, 100, 320, 330, 500, 900, 0]
const MATE := 100000

# Piece-square tables written as seen from white's side (first row = rank 8).
const PST_P := [
	0, 0, 0, 0, 0, 0, 0, 0,
	50, 50, 50, 50, 50, 50, 50, 50,
	10, 10, 20, 30, 30, 20, 10, 10,
	5, 5, 10, 25, 25, 10, 5, 5,
	0, 0, 0, 20, 20, 0, 0, 0,
	5, -5, -10, 0, 0, -10, -5, 5,
	5, 10, 10, -20, -20, 10, 10, 5,
	0, 0, 0, 0, 0, 0, 0, 0]
const PST_N := [
	-50, -40, -30, -30, -30, -30, -40, -50,
	-40, -20, 0, 0, 0, 0, -20, -40,
	-30, 0, 10, 15, 15, 10, 0, -30,
	-30, 5, 15, 20, 20, 15, 5, -30,
	-30, 0, 15, 20, 20, 15, 0, -30,
	-30, 5, 10, 15, 15, 10, 5, -30,
	-40, -20, 0, 5, 5, 0, -20, -40,
	-50, -40, -30, -30, -30, -30, -40, -50]
const PST_B := [
	-20, -10, -10, -10, -10, -10, -10, -20,
	-10, 0, 0, 0, 0, 0, 0, -10,
	-10, 0, 5, 10, 10, 5, 0, -10,
	-10, 5, 5, 10, 10, 5, 5, -10,
	-10, 0, 10, 10, 10, 10, 0, -10,
	-10, 10, 10, 10, 10, 10, 10, -10,
	-10, 5, 0, 0, 0, 0, 5, -10,
	-20, -10, -10, -10, -10, -10, -10, -20]
const PST_R := [
	0, 0, 0, 0, 0, 0, 0, 0,
	5, 10, 10, 10, 10, 10, 10, 5,
	-5, 0, 0, 0, 0, 0, 0, -5,
	-5, 0, 0, 0, 0, 0, 0, -5,
	-5, 0, 0, 0, 0, 0, 0, -5,
	-5, 0, 0, 0, 0, 0, 0, -5,
	-5, 0, 0, 0, 0, 0, 0, -5,
	0, 0, 0, 5, 5, 0, 0, 0]
const PST_Q := [
	-20, -10, -10, -5, -5, -10, -10, -20,
	-10, 0, 0, 0, 0, 0, 0, -10,
	-10, 0, 5, 5, 5, 5, 0, -10,
	-5, 0, 5, 5, 5, 5, 0, -5,
	0, 0, 5, 5, 5, 5, 0, -5,
	-10, 5, 5, 5, 5, 5, 0, -10,
	-10, 0, 5, 0, 0, 0, 0, -10,
	-20, -10, -10, -5, -5, -10, -10, -20]
const PST_K := [
	-30, -40, -40, -50, -50, -40, -40, -30,
	-30, -40, -40, -50, -50, -40, -40, -30,
	-30, -40, -40, -50, -50, -40, -40, -30,
	-30, -40, -40, -50, -50, -40, -40, -30,
	-20, -30, -30, -40, -40, -30, -30, -20,
	-10, -20, -20, -20, -20, -20, -20, -10,
	20, 20, 0, 0, 0, 0, 20, 20,
	20, 30, 10, 0, 0, 10, 30, 20]

var pst: Array = []
var nodes := 0
var node_limit := 60000


func _init() -> void:
	pst = [[], PST_P, PST_N, PST_B, PST_R, PST_Q, PST_K]


func evaluate(r) -> int:
	var score := 0
	for sq in 64:
		var p: int = r.board[sq]
		if p == 0:
			continue
		var t: int = abs(p)
		var rank := sq >> 3
		var file := sq & 7
		if p > 0:
			score += VAL[t] + pst[t][(7 - rank) * 8 + file]
		else:
			score -= VAL[t] + pst[t][rank * 8 + file]
	return score * r.side


func _order(r, moves: Array[int]) -> Array[int]:
	var scored := []
	for m in moves:
		var to: int = (m >> 6) & 63
		var from: int = m & 63
		var victim: int = abs(r.board[to])
		var s := 0
		if victim:
			s = 10 * VAL[victim] - VAL[abs(r.board[from])]
		if (m >> 12) & 15:
			s += 800
		scored.append([s, m])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var out: Array[int] = []
	for e in scored:
		out.append(e[1])
	return out


func quiesce(r, alpha: int, beta: int, qdepth: int) -> int:
	nodes += 1
	var stand := evaluate(r)
	if stand >= beta:
		return beta
	if stand > alpha:
		alpha = stand
	if qdepth <= 0:
		return alpha
	var s: int = r.side
	for m in _order(r, r.pseudo_moves(true)):
		r.make_move(m)
		if not r.in_check(s):
			var v := -quiesce(r, -beta, -alpha, qdepth - 1)
			r.undo_move()
			if v >= beta:
				return beta
			if v > alpha:
				alpha = v
		else:
			r.undo_move()
	return alpha


func negamax(r, depth: int, alpha: int, beta: int, ply: int) -> int:
	if depth <= 0 or nodes > node_limit:
		return quiesce(r, alpha, beta, 4)
	nodes += 1
	var s: int = r.side
	var any := false
	for m in _order(r, r.pseudo_moves()):
		r.make_move(m)
		if r.in_check(s):
			r.undo_move()
			continue
		any = true
		var v := -negamax(r, depth - 1, -beta, -alpha, ply + 1)
		r.undo_move()
		if v >= beta:
			return beta
		if v > alpha:
			alpha = v
	if not any:
		return -MATE + ply if r.in_check(s) else 0
	return alpha


# per level 1..9: search depth, node budget, random noise on scores, "equally good" window, chance of a random move
const DEPTH := [1, 1, 1, 2, 2, 2, 3, 3, 4]
const NODES := [3000, 3000, 4000, 15000, 25000, 30000, 90000, 120000, 220000]
const NOISE := [180, 110, 60, 70, 35, 12, 20, 6, 0]
const NEAR := [25, 20, 15, 15, 15, 10, 8, 5, 0]
const BLUNDER := [0.3, 0.15, 0.05, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


## level: 0..8 (levels 1..9, higher = stronger). Returns a move int, or -1 when there is none.
func best_move(rules, level: int) -> int:
	level = clampi(level, 0, 8)
	var r = rules.copy()
	r.track = false
	nodes = 0
	var depth: int = DEPTH[level]
	node_limit = NODES[level]
	var moves: Array[int] = _order(r, r.legal_moves())
	if moves.is_empty():
		return -1
	if randf() < BLUNDER[level]:
		return moves[randi() % moves.size()]
	var best := moves[0]
	var best_v := -MATE * 2
	var scored := []
	for m in moves:
		r.make_move(m)
		var v := -negamax(r, depth - 1, -MATE * 2, MATE * 2, 1)
		r.undo_move()
		if NOISE[level] > 0:
			v += randi_range(-NOISE[level], NOISE[level])
		scored.append([v, m])
		if v > best_v:
			best_v = v
			best = m
	# a little variety among equally good moves
	var near := []
	for e in scored:
		if e[0] >= best_v - NEAR[level]:
			near.append(e[1])
	if near.size() > 1:
		return near[randi() % near.size()]
	return best
