extends RefCounted
## Luxury backgammon boards: hand-finished woods, resin rivers and epoxy pours.
## Keys: table, frame, bed, light (point A), point_b, bar, rim (inlay), white, black, bg, lamp.

const T = preload("res://scripts/themes.gd")

const COUNT := 8
const NAMES := [
	["Walnut & Ocean Resin", "خشب جوز وريزن البحر"],
	["Ebony & Red Epoxy", "أبنوس وإيبوكسي أحمر"],
	["Olive Wood & Pearl", "خشب زيتون وصدف"],
	["Emerald Resin & Gold", "ريزن زمردي ودهب"],
	["Rosewood & Turquoise River", "خشب ورد ونهر فيروزي"],
	["Galaxy Epoxy", "إيبوكسي جالاكسي"],
	["Neon", "نيون"],
	["Classic", "كلاسيك"],
]


static func name_of(id: int) -> String:
	var n: Array = NAMES[posmod(id, COUNT)]
	return n[1] if App.lang == "ar" else n[0]


static func _coat(m: StandardMaterial3D, rough: float = 0.04) -> StandardMaterial3D:
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = rough
	return m


static func _woodm(light: Color, dark: Color, seed_v: int, scale: float, rough: float = 0.3) -> StandardMaterial3D:
	return _coat(T._tri(T._mat(Color.WHITE, 0.0, rough, 0.6), T._wood(light, dark, seed_v), scale, T._wood_n(seed_v), scale * 1.5), 0.08)


static func _resinm(deep: Color, mid: Color, foam: Color, seed_v: int, scale: float = 0.2) -> StandardMaterial3D:
	return _coat(T._tri(T._mat(Color.WHITE, 0.1, 0.05, 0.9), T._resin(deep, mid, foam, seed_v), scale, T._soft_n(seed_v + 1, 0.01, 1.5), 0.3), 0.02)


static func _gold(rough: float = 0.14) -> StandardMaterial3D:
	return T._mat(Color(1.0, 0.74, 0.3), 1.0, rough, 1.0)


static func build(id: int) -> Dictionary:
	var d := {}
	match posmod(id, COUNT):
		0: # Walnut frame, deep ocean resin field, pearl & walnut points, resin river bar
			var walnut := _woodm(Color(0.5, 0.31, 0.17), Color(0.2, 0.1, 0.05), 51, 0.16)
			d.frame = walnut
			d.bed = _resinm(Color(0.0, 0.08, 0.22), Color(0.0, 0.36, 0.55), Color(0.9, 0.98, 1.0), 52)
			d.light = _coat(T._tri(T._mat(Color.WHITE, 0.0, 0.15, 0.7), T._marble(Color(0.97, 0.94, 0.88), Color(0.78, 0.7, 0.58), 53), 0.3))
			d.point_b = _woodm(Color(0.38, 0.22, 0.11), Color(0.14, 0.07, 0.03), 54, 0.2)
			d.bar = T._glass(Color(0.02, 0.45, 0.6, 0.8), 0.03)
			d.rim = _gold()
			d.table = T._tri(T._mat(Color.WHITE, 0.0, 0.7), T._wood(Color(0.24, 0.14, 0.08), Color(0.1, 0.05, 0.02), 55), 0.06, T._wood_n(55), 0.5)
			d.white = _coat(T._mat(Color(0.96, 0.93, 0.86), 0.0, 0.18, 0.7))
			d.black = T._glass(Color(0.0, 0.3, 0.5, 0.9), 0.03)
			d.bg = Color(0.05, 0.035, 0.025)
		1: # Ebony & red epoxy with gold leaf
			var red := T._tex(T._cells(63), T._ramp([Color(0.3, 0.0, 0.03), Color(0.6, 0.02, 0.06), Color(0.74, 0.05, 0.08), Color(1.0, 0.78, 0.32)], [0.0, 0.6, 0.9, 0.95]))
			d.frame = _woodm(Color(0.16, 0.1, 0.07), Color(0.04, 0.025, 0.02), 61, 0.18, 0.2)
			d.bed = _coat(T._tri(T._mat(Color.WHITE, 0.25, 0.06, 0.8), red, 0.3, T._soft_n(64, 0.02, 1.5), 0.3), 0.02)
			d.light = _gold(0.18)
			d.point_b = _coat(T._mat(Color(0.03, 0.02, 0.02), 0.0, 0.1, 0.8))
			d.bar = d.frame
			d.rim = _gold()
			d.table = T._mat(Color(0.1, 0.02, 0.025), 0.0, 0.85)
			d.white = _gold(0.08)
			d.black = _coat(T._tri(T._mat(Color.WHITE, 0.25, 0.05, 0.8), red, 1.6), 0.02)
			d.bg = Color(0.07, 0.02, 0.02)
		2: # Olive wood with mother-of-pearl and rosewood inlay (Damascus style)
			var pearl := T._sparkle(Color(0.9, 0.9, 0.86), Color(0.85, 0.95, 1.0), 71, 0.12)
			d.frame = _woodm(Color(0.78, 0.62, 0.38), Color(0.4, 0.27, 0.12), 72, 0.12)
			d.bed = _woodm(Color(0.86, 0.72, 0.5), Color(0.62, 0.45, 0.26), 73, 0.22, 0.35)
			d.light = _coat(T._tri(T._mat(Color.WHITE, 0.2, 0.12, 0.9), pearl, 1.0, T._sparkle_n(71, 0.12), 0.8))
			d.point_b = _woodm(Color(0.35, 0.15, 0.08), Color(0.12, 0.04, 0.02), 74, 0.25)
			d.bar = d.frame
			d.rim = T._mat(Color(0.82, 0.62, 0.3), 1.0, 0.25, 0.9)
			d.table = T._tri(T._mat(Color.WHITE, 0.0, 0.7), T._wood(Color(0.3, 0.2, 0.12), Color(0.14, 0.08, 0.04), 75), 0.06, T._wood_n(75), 0.5)
			d.white = _coat(T._tri(T._mat(Color.WHITE, 0.2, 0.15, 0.9), pearl, 3.0))
			d.black = _woodm(Color(0.2, 0.1, 0.06), Color(0.05, 0.02, 0.01), 76, 1.2, 0.25)
			d.bg = Color(0.08, 0.06, 0.04)
		3: # Black marble frame, emerald resin with gold flakes
			var emerald := T._sparkle(Color(0.0, 0.3, 0.2), Color(1.0, 0.8, 0.35), 81, 0.5)
			d.frame = _coat(T._tri(T._mat(Color.WHITE, 0.0, 0.06, 0.8), T._marble(Color(0.04, 0.04, 0.045), Color(0.55, 0.5, 0.45), 82), 0.2))
			d.bed = _coat(T._tri(T._mat(Color.WHITE, 0.3, 0.06, 0.9), emerald, 1.2, T._sparkle_n(81, 0.5), 0.6), 0.02)
			d.light = _coat(T._tri(T._mat(Color.WHITE, 0.0, 0.06, 0.8), T._marble(Color(0.96, 0.96, 0.94), Color(0.55, 0.55, 0.55), 83), 0.25))
			d.point_b = _gold(0.12)
			d.bar = d.frame
			d.rim = _gold()
			d.table = T._mat(Color(0.02, 0.03, 0.025), 0.0, 0.9)
			d.white = _coat(T._tri(T._mat(Color.WHITE, 0.0, 0.08, 0.8), T._marble(Color(0.97, 0.97, 0.96), Color(0.5, 0.5, 0.52), 84), 1.3))
			d.black = T._glass(Color(0.0, 0.42, 0.26, 0.9), 0.03)
			d.bg = Color(0.015, 0.025, 0.02)
		4: # Rosewood with a turquoise resin river, maple field
			d.frame = _woodm(Color(0.45, 0.18, 0.1), Color(0.16, 0.05, 0.03), 91, 0.14)
			d.bed = _woodm(Color(0.94, 0.84, 0.66), Color(0.76, 0.6, 0.4), 92, 0.25, 0.35)
			d.light = _resinm(Color(0.0, 0.32, 0.36), Color(0.05, 0.7, 0.72), Color(0.9, 1.0, 1.0), 93, 0.3)
			d.point_b = _woodm(Color(0.4, 0.15, 0.08), Color(0.14, 0.04, 0.02), 94, 0.25)
			d.bar = T._glass(Color(0.05, 0.65, 0.68, 0.8), 0.03)
			d.rim = T._mat(Color(0.9, 0.91, 0.93), 1.0, 0.12, 1.0)
			d.table = T._tri(T._mat(Color.WHITE, 0.0, 0.7), T._wood(Color(0.2, 0.1, 0.06), Color(0.08, 0.03, 0.02), 95), 0.06, T._wood_n(95), 0.5)
			d.white = _woodm(Color(0.95, 0.86, 0.68), Color(0.8, 0.66, 0.46), 96, 1.2)
			d.black = T._glass(Color(0.02, 0.55, 0.58, 0.9), 0.03)
			d.bg = Color(0.06, 0.03, 0.025)
		5: # Galaxy epoxy: black-violet pour with silver stars
			var galaxy := T._sparkle(Color(0.07, 0.02, 0.16), Color(0.9, 0.92, 1.0), 101, 0.6)
			var silver := T._sparkle(Color(0.75, 0.77, 0.8), Color.WHITE, 102, 0.4)
			d.frame = _coat(T._mat(Color(0.02, 0.02, 0.025), 0.2, 0.08, 0.8), 0.02)
			d.bed = _coat(T._tri(T._mat(Color.WHITE, 0.4, 0.08, 0.9), galaxy, 1.0, T._sparkle_n(101, 0.6), 0.8), 0.02)
			d.light = _coat(T._tri(T._mat(Color.WHITE, 0.8, 0.22, 0.9), silver, 1.0, T._sparkle_n(102, 0.4), 0.8))
			d.point_b = T._glass(Color(0.4, 0.1, 0.75, 0.85), 0.04)
			d.bar = d.frame
			d.rim = T._mat(Color(0.9, 0.91, 0.93), 1.0, 0.1, 1.0)
			d.table = T._mat(Color(0.01, 0.005, 0.02), 0.0, 0.9)
			d.white = _coat(T._tri(T._mat(Color.WHITE, 0.8, 0.2, 0.9), silver, 3.0))
			d.black = T._glass(Color(0.35, 0.08, 0.7, 0.9), 0.03)
			d.bg = Color(0.015, 0.005, 0.03)
		6:
			d = _from_chess(7)
		_:
			d = _from_chess(8)
	return d


static func _from_chess(id: int) -> Dictionary:
	var c := T.build(id)
	var d := c.duplicate()
	d.bed = c.dark
	d.point_b = c.frame if id != 8 else T._mat(Color(0.55, 0.06, 0.06), 0.0, 0.4, 0.5)
	d.bar = c.frame
	return d
