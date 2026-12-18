extends RefCounted
## Full chess rules. Board: 64 ints, square = rank * 8 + file (rank 0 = white's first rank).
## Pieces: +white / -black. 1 pawn, 2 knight, 3 bishop, 4 rook, 5 queen, 6 king.
## Move int: from | to << 6 | promo << 12 | flag << 16  (flag 1 = en passant, 2 = castle, 4 = double push)

const PAWN := 1
const KNIGHT := 2
const BISHOP := 3
const ROOK := 4
const QUEEN := 5
const KING := 6

const F_EP := 1
const F_CASTLE := 2
const F_DOUBLE := 4

const KNIGHT_D := [[1, 2], [2, 1], [2, -1], [1, -2], [-1, -2], [-2, -1], [-2, 1], [-1, 2]]
const KING_D := [[1, 0], [1, 1], [0, 1], [-1, 1], [-1, 0], [-1, -1], [0, -1], [1, -1]]
const BISHOP_D := [[1, 1], [1, -1], [-1, 1], [-1, -1]]
const ROOK_D := [[1, 0], [-1, 0], [0, 1], [0, -1]]

var board: Array[int] = []
var side: int = 1
var castling: int = 15 # 1 = white king side, 2 = white queen side, 4 = black king side, 8 = black queen side
var ep: int = -1
var halfmove: int = 0
var history: Array = []
var positions: Array = [] # for threefold repetition
var track: bool = true # AI copies turn this off for speed


func _init() -> void:
	reset()


func reset() -> void:
	board.clear()
	board.resize(64)
	board.fill(0)
	var back := [ROOK, KNIGHT, BISHOP, QUEEN, KING, BISHOP, KNIGHT, ROOK]
	for f in 8:
		board[f] = back[f]
		board[8 + f] = PAWN
		board[48 + f] = -PAWN
		board[56 + f] = -back[f]
	side = 1
	castling = 15
	ep = -1
	halfmove = 0
	history.clear()
	positions.clear()
	positions.append(position_key())


func copy() -> RefCounted:
	var c = get_script().new()
	c.board = board.duplicate()
	c.side = side
	c.castling = castling
	c.ep = ep
	c.halfmove = halfmove
	c.positions = positions.duplicate()
	return c


static func mv_from(m: int) -> int:
	return m & 63


static func mv_to(m: int) -> int:
	return (m >> 6) & 63


static func mv_promo(m: int) -> int:
	return (m >> 12) & 15


static func mv_flag(m: int) -> int:
	return (m >> 16) & 15


static func make_mv(from: int, to: int, promo: int = 0, flag: int = 0) -> int:
	return from | (to << 6) | (promo << 12) | (flag << 16)


func position_key() -> String:
	return "%s|%d|%d|%d" % [str(board), side, castling, ep]


func king_square(s: int) -> int:
	var k := KING * s
	for i in 64:
		if board[i] == k:
			return i
	return -1


func is_attacked(sq: int, by: int) -> bool:
	var r := sq >> 3
	var f := sq & 7
	# pawns
	var pr := r - by
	if pr >= 0 and pr < 8:
		for df in [-1, 1]:
			var pf: int = f + df
			if pf >= 0 and pf < 8 and board[pr * 8 + pf] == PAWN * by:
				return true
	for d in KNIGHT_D:
		var nr: int = r + d[1]
		var nf: int = f + d[0]
		if nr >= 0 and nr < 8 and nf >= 0 and nf < 8 and board[nr * 8 + nf] == KNIGHT * by:
			return true
	for d in KING_D:
		var nr: int = r + d[1]
		var nf: int = f + d[0]
		if nr >= 0 and nr < 8 and nf >= 0 and nf < 8 and board[nr * 8 + nf] == KING * by:
			return true
	for d in BISHOP_D:
		var nr: int = r + d[1]
		var nf: int = f + d[0]
		while nr >= 0 and nr < 8 and nf >= 0 and nf < 8:
			var p: int = board[nr * 8 + nf]
			if p != 0:
				if p == BISHOP * by or p == QUEEN * by:
					return true
				break
			nr += d[1]
			nf += d[0]
	for d in ROOK_D:
		var nr: int = r + d[1]
		var nf: int = f + d[0]
		while nr >= 0 and nr < 8 and nf >= 0 and nf < 8:
			var p: int = board[nr * 8 + nf]
			if p != 0:
				if p == ROOK * by or p == QUEEN * by:
					return true
				break
			nr += d[1]
			nf += d[0]
	return false


func in_check(s: int) -> bool:
	var k := king_square(s)
	return k >= 0 and is_attacked(k, -s)


func pseudo_moves(captures_only: bool = false) -> Array[int]:
	var out: Array[int] = []
	var s := side
	for sq in 64:
		var p: int = board[sq]
		if p == 0 or sign(p) != s:
			continue
		var t: int = abs(p)
		var r := sq >> 3
		var f := sq & 7
		match t:
			PAWN:
				var nr := r + s
				var last := 7 if s == 1 else 0
				if nr >= 0 and nr < 8:
					if not captures_only and board[nr * 8 + f] == 0:
						_add_pawn(out, sq, nr * 8 + f, nr == last, 0)
						var start := 1 if s == 1 else 6
						if r == start and board[(r + 2 * s) * 8 + f] == 0:
							out.append(make_mv(sq, (r + 2 * s) * 8 + f, 0, F_DOUBLE))
					for df in [-1, 1]:
						var nf: int = f + df
						if nf < 0 or nf > 7:
							continue
						var to: int = nr * 8 + nf
						if board[to] != 0 and sign(board[to]) == -s:
							_add_pawn(out, sq, to, nr == last, 0)
						elif to == ep:
							out.append(make_mv(sq, to, 0, F_EP))
			KNIGHT:
				_add_steps(out, sq, KNIGHT_D, captures_only)
			KING:
				_add_steps(out, sq, KING_D, captures_only)
				if not captures_only:
					_add_castles(out, sq)
			BISHOP:
				_add_slides(out, sq, BISHOP_D, captures_only)
			ROOK:
				_add_slides(out, sq, ROOK_D, captures_only)
			QUEEN:
				_add_slides(out, sq, BISHOP_D, captures_only)
				_add_slides(out, sq, ROOK_D, captures_only)
	return out


func _add_pawn(out: Array[int], from: int, to: int, promo: bool, flag: int) -> void:
	if promo:
		for pt in [QUEEN, ROOK, BISHOP, KNIGHT]:
			out.append(make_mv(from, to, pt, flag))
	else:
		out.append(make_mv(from, to, 0, flag))


func _add_steps(out: Array[int], sq: int, dirs: Array, captures_only: bool) -> void:
	var r := sq >> 3
	var f := sq & 7
	for d in dirs:
		var nr: int = r + d[1]
		var nf: int = f + d[0]
		if nr < 0 or nr > 7 or nf < 0 or nf > 7:
			continue
		var to: int = nr * 8 + nf
		var q: int = board[to]
		if q == 0:
			if not captures_only:
				out.append(make_mv(sq, to))
		elif sign(q) == -side:
			out.append(make_mv(sq, to))


func _add_slides(out: Array[int], sq: int, dirs: Array, captures_only: bool) -> void:
	var r := sq >> 3
	var f := sq & 7
	for d in dirs:
		var nr: int = r + d[1]
		var nf: int = f + d[0]
		while nr >= 0 and nr < 8 and nf >= 0 and nf < 8:
			var to: int = nr * 8 + nf
			var q: int = board[to]
			if q == 0:
				if not captures_only:
					out.append(make_mv(sq, to))
			else:
				if sign(q) == -side:
					out.append(make_mv(sq, to))
				break
			nr += d[1]
			nf += d[0]


func _add_castles(out: Array[int], sq: int) -> void:
	var s := side
	var home := 4 if s == 1 else 60
	if sq != home or is_attacked(home, -s):
		return
	var ks := 1 if s == 1 else 4
	var qs := 2 if s == 1 else 8
	if castling & ks and board[home + 1] == 0 and board[home + 2] == 0 and board[home + 3] == ROOK * s:
		if not is_attacked(home + 1, -s) and not is_attacked(home + 2, -s):
			out.append(make_mv(home, home + 2, 0, F_CASTLE))
	if castling & qs and board[home - 1] == 0 and board[home - 2] == 0 and board[home - 3] == 0 and board[home - 4] == ROOK * s:
		if not is_attacked(home - 1, -s) and not is_attacked(home - 2, -s):
			out.append(make_mv(home, home - 2, 0, F_CASTLE))


func make_move(m: int) -> void:
	var from := mv_from(m)
	var to := mv_to(m)
	var promo := mv_promo(m)
	var flag := mv_flag(m)
	var piece: int = board[from]
	var captured: int = board[to]
	var cap_sq := to
	if flag & F_EP:
		cap_sq = to - 8 * side
		captured = board[cap_sq]
	history.append([m, captured, cap_sq, castling, ep, halfmove])
	board[cap_sq] = 0
	board[to] = piece
	board[from] = 0
	if promo:
		board[to] = promo * side
	if flag & F_CASTLE:
		if to > from:
			board[to - 1] = board[to + 1]
			board[to + 1] = 0
		else:
			board[to + 1] = board[to - 2]
			board[to - 2] = 0
	# castling rights
	if abs(piece) == KING:
		castling &= ~(3 if side == 1 else 12)
	for pair in [[0, 2], [7, 1], [56, 8], [63, 4]]:
		if from == pair[0] or to == pair[0]:
			castling &= ~int(pair[1])
	ep = (from + to) >> 1 if flag & F_DOUBLE else -1
	halfmove = 0 if (abs(piece) == PAWN or captured != 0) else halfmove + 1
	side = -side
	if track:
		positions.append(position_key())


func undo_move() -> void:
	if history.is_empty():
		return
	if track:
		positions.pop_back()
	var h: Array = history.pop_back()
	var m: int = h[0]
	side = -side
	var from := mv_from(m)
	var to := mv_to(m)
	var flag := mv_flag(m)
	var piece: int = board[to]
	if mv_promo(m):
		piece = PAWN * side
	board[from] = piece
	board[to] = 0
	board[h[2]] = h[1]
	if flag & F_CASTLE:
		if to > from:
			board[to + 1] = board[to - 1]
			board[to - 1] = 0
		else:
			board[to - 2] = board[to + 1]
			board[to + 1] = 0
	castling = h[3]
	ep = h[4]
	halfmove = h[5]


func legal_moves() -> Array[int]:
	var out: Array[int] = []
	var s := side
	for m in pseudo_moves():
		make_move(m)
		if not in_check(s):
			out.append(m)
		undo_move()
	return out


func insufficient_material() -> bool:
	var minors := 0
	for p in board:
		var t: int = abs(p)
		if t == PAWN or t == ROOK or t == QUEEN:
			return false
		if t == KNIGHT or t == BISHOP:
			minors += 1
	return minors <= 1


func repetition_count() -> int:
	var key: String = positions[positions.size() - 1]
	var n := 0
	for k in positions:
		if k == key:
			n += 1
	return n


## "" while playing, otherwise "checkmate", "stalemate", "fifty", "repetition", "material"
func game_state() -> String:
	if legal_moves().is_empty():
		return "checkmate" if in_check(side) else "stalemate"
	if halfmove >= 100:
		return "fifty"
	if repetition_count() >= 3:
		return "repetition"
	if insufficient_material():
		return "material"
	return ""
