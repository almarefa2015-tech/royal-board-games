extends RefCounted
## The 8 free materials. Each theme returns materials for the board squares, frame, table and both piece colours.
## Reflections come from a studio HDRI (res://env/studio.hdr), so glossy and metal surfaces get real highlights.


static func _noise(freq: float, seed_v: int, ntype: int = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, octaves: int = 4) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = ntype
	n.frequency = freq
	n.seed = seed_v
	n.fractal_octaves = octaves
	return n


static func _tex(n: FastNoiseLite, ramp: Gradient, size: int = 512) -> NoiseTexture2D:
	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.noise = n
	tex.color_ramp = ramp
	return tex


static func _nrm(n: FastNoiseLite, strength: float, size: int = 512) -> NoiseTexture2D:
	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = strength
	tex.noise = n
	return tex


static func _ramp(colors: Array, offsets: Array) -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	return g


static func _mat(color: Color, metallic: float, rough: float, spec: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	m.metallic_specular = spec
	return m


## Attach a triplanar albedo (and optional normal) map. world = true keeps patterns continuous across squares.
static func _tri(m: StandardMaterial3D, albedo: Texture2D, scale: float, normal: Texture2D = null, nscale: float = 1.0, world: bool = true) -> StandardMaterial3D:
	if albedo:
		m.albedo_texture = albedo
	if normal:
		m.normal_enabled = true
		m.normal_texture = normal
		m.normal_scale = nscale
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3(scale, scale, scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static func _glass(color: Color, rough: float) -> StandardMaterial3D:
	var m := _mat(color, 0.0, rough, 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.2
	return m


static func _emissive(color: Color, energy: float, base_dark: float = 0.7) -> StandardMaterial3D:
	var m := _mat(color.darkened(base_dark), 0.0, 0.15, 0.8)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


# ---- texture recipes

static func _marble(base: Color, vein: Color, seed_v: int) -> NoiseTexture2D:
	var n := _noise(0.006, seed_v, FastNoiseLite.TYPE_SIMPLEX, 5)
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.domain_warp_enabled = true
	n.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	n.domain_warp_amplitude = 60.0
	n.domain_warp_frequency = 0.008
	return _tex(n, _ramp([base.darkened(0.04), base, base.lerp(vein, 0.35), vein], [0.0, 0.55, 0.86, 1.0]))


static func _wood_noise(seed_v: int) -> FastNoiseLite:
	var n := _noise(0.004, seed_v, FastNoiseLite.TYPE_SIMPLEX, 2)
	n.fractal_type = FastNoiseLite.FRACTAL_PING_PONG
	n.fractal_ping_pong_strength = 3.0
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 25.0
	n.domain_warp_frequency = 0.02
	return n


static func _wood(light: Color, dark: Color, seed_v: int) -> NoiseTexture2D:
	return _tex(_wood_noise(seed_v), _ramp([dark, light.lerp(dark, 0.4), light, light.lightened(0.07)], [0.0, 0.3, 0.65, 1.0]))


static func _wood_n(seed_v: int) -> NoiseTexture2D:
	return _nrm(_wood_noise(seed_v), 4.0)


static func _sparkle_noise(seed_v: int, freq: float) -> FastNoiseLite:
	var n := _noise(freq, seed_v, FastNoiseLite.TYPE_CELLULAR, 1)
	n.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	return n


static func _sparkle_n(seed_v: int, freq: float = 0.35) -> NoiseTexture2D:
	return _nrm(_sparkle_noise(seed_v, freq), 24.0)


static func _sparkle(base: Color, glint: Color, seed_v: int, freq: float = 0.35) -> NoiseTexture2D:
	return _tex(_sparkle_noise(seed_v, freq), _ramp([base.darkened(0.25), base, base.lightened(0.15), glint], [0.0, 0.5, 0.88, 0.97]))


static func _soft_n(seed_v: int, freq: float, strength: float) -> NoiseTexture2D:
	return _nrm(_noise(freq, seed_v, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3), strength)


static func _resin(deep: Color, mid: Color, foam: Color, seed_v: int) -> NoiseTexture2D:
	var n := _noise(0.005, seed_v, FastNoiseLite.TYPE_SIMPLEX, 5)
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 80.0
	n.domain_warp_frequency = 0.01
	return _tex(n, _ramp([deep, mid, mid.lightened(0.2), foam, mid], [0.0, 0.5, 0.74, 0.8, 0.86]))


static func _cells(seed_v: int) -> FastNoiseLite:
	var n := _noise(0.012, seed_v, FastNoiseLite.TYPE_CELLULAR, 3)
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 30.0
	return n


static func _brushed_n(seed_v: int) -> NoiseTexture2D:
	var tex := NoiseTexture2D.new()
	tex.width = 1024
	tex.height = 8
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = 2.0
	tex.noise = _noise(0.5, seed_v, FastNoiseLite.TYPE_VALUE, 1)
	return tex


## Returns {light, dark, frame, table, white, black, bg}
static func build(id: int) -> Dictionary:
	var d := {}
	match id:
		0: # Red epoxy & gold leaf
			var red_tex := _tex(_cells(3), _ramp([Color(0.32, 0.0, 0.03), Color(0.62, 0.02, 0.06), Color(0.75, 0.05, 0.08), Color(1.0, 0.78, 0.32)], [0.0, 0.6, 0.9, 0.95]))
			d.light = _tri(_mat(Color.WHITE, 0.0, 0.12, 0.7), _marble(Color(0.97, 0.94, 0.88), Color(0.86, 0.66, 0.3), 11), 0.25)
			d.dark = _tri(_mat(Color.WHITE, 0.25, 0.06, 0.8), red_tex, 0.3, _soft_n(4, 0.02, 1.5), 0.3)
			d.frame = _tri(_mat(Color(1.0, 0.72, 0.28), 1.0, 0.16, 1.0), null, 1.0, _sparkle_n(5, 0.08), 0.3)
			d.table = _mat(Color(0.12, 0.02, 0.03), 0.0, 0.85)
			d.white = _mat(Color(1.0, 0.72, 0.28), 1.0, 0.07, 1.0)
			d.black = _tri(_mat(Color.WHITE, 0.25, 0.05, 0.8), red_tex, 1.6)
			d.bg = Color(0.08, 0.02, 0.02)
		1: # Sea resin
			var sea := _resin(Color(0.0, 0.12, 0.3), Color(0.0, 0.45, 0.6), Color(0.92, 0.98, 1.0), 9)
			d.light = _tri(_mat(Color.WHITE, 0.0, 0.35, 0.5), _tex(_noise(0.05, 7, FastNoiseLite.TYPE_VALUE, 3), _ramp([Color(0.86, 0.79, 0.66), Color(0.96, 0.92, 0.84)], [0.0, 1.0])), 0.5, _soft_n(8, 0.12, 6.0), 0.6)
			d.dark = _tri(_mat(Color.WHITE, 0.1, 0.04, 0.9), sea, 0.22, _soft_n(10, 0.01, 2.0), 0.35)
			d.frame = _mat(Color(0.96, 0.96, 0.97), 0.0, 0.08, 0.8)
			d.table = _mat(Color(0.02, 0.07, 0.12), 0.0, 0.8)
			d.white = _mat(Color(0.97, 0.96, 0.93), 0.0, 0.1, 0.8)
			d.black = _glass(Color(0.0, 0.42, 0.62, 0.85), 0.04)
			d.bg = Color(0.01, 0.05, 0.09)
		2: # Wood & resin river
			d.light = _tri(_mat(Color.WHITE, 0.0, 0.25, 0.6), _wood(Color(0.88, 0.67, 0.42), Color(0.6, 0.4, 0.2), 5), 0.35, _wood_n(5), 0.5)
			d.dark = _tri(_mat(Color.WHITE, 0.0, 0.25, 0.6), _wood(Color(0.45, 0.26, 0.13), Color(0.18, 0.09, 0.04), 8), 0.35, _wood_n(8), 0.5)
			d.frame = _tri(_glass(Color(0.05, 0.55, 0.65, 0.8), 0.03), _resin(Color(0.0, 0.25, 0.35), Color(0.05, 0.6, 0.7), Color(0.85, 1.0, 1.0), 2), 0.2)
			d.table = _tri(_mat(Color.WHITE, 0.0, 0.7), _wood(Color(0.3, 0.18, 0.1), Color(0.12, 0.06, 0.03), 3), 0.08, _wood_n(3), 0.6)
			d.white = _tri(_mat(Color.WHITE, 0.0, 0.22, 0.6), _wood(Color(0.92, 0.75, 0.52), Color(0.7, 0.5, 0.3), 13), 1.6, _wood_n(13), 0.4)
			d.black = _tri(_mat(Color.WHITE, 0.0, 0.22, 0.6), _wood(Color(0.36, 0.2, 0.1), Color(0.12, 0.06, 0.03), 17), 1.6, _wood_n(17), 0.4)
			d.bg = Color(0.06, 0.04, 0.03)
		3: # Silver glitter on navy
			d.light = _tri(_mat(Color.WHITE, 0.75, 0.3, 0.8), _sparkle(Color(0.7, 0.72, 0.76), Color.WHITE, 21), 1.0, _sparkle_n(21), 1.0)
			d.dark = _tri(_mat(Color.WHITE, 0.55, 0.3, 0.8), _sparkle(Color(0.04, 0.07, 0.24), Color(0.85, 0.9, 1.0), 22), 1.0, _sparkle_n(22), 1.0)
			d.frame = _mat(Color(0.95, 0.95, 0.97), 1.0, 0.06, 1.0)
			d.table = _tri(_mat(Color(0.02, 0.03, 0.08), 0.3, 0.6), null, 0.5, _sparkle_n(23, 0.5), 0.5)
			d.white = _tri(_mat(Color.WHITE, 0.8, 0.25, 0.8), _sparkle(Color(0.78, 0.8, 0.84), Color.WHITE, 24, 0.6), 4.0, _sparkle_n(24, 0.6), 1.0)
			d.black = _tri(_mat(Color.WHITE, 0.6, 0.26, 0.8), _sparkle(Color(0.05, 0.09, 0.3), Color(0.8, 0.85, 1.0), 25, 0.6), 4.0, _sparkle_n(25, 0.6), 1.0)
			d.bg = Color(0.01, 0.015, 0.05)
		4: # Marble & agate
			d.light = _tri(_mat(Color.WHITE, 0.0, 0.08, 0.7), _marble(Color(0.95, 0.95, 0.94), Color(0.45, 0.45, 0.5), 31), 0.22)
			d.dark = _tri(_mat(Color.WHITE, 0.0, 0.06, 0.7), _marble(Color(0.03, 0.22, 0.16), Color(0.75, 0.9, 0.8), 32), 0.22)
			d.frame = _mat(Color(1.0, 0.72, 0.28), 1.0, 0.16, 1.0)
			d.table = _tri(_mat(Color.WHITE, 0.0, 0.4), _marble(Color(0.1, 0.1, 0.11), Color(0.35, 0.35, 0.36), 35), 0.06)
			d.white = _tri(_mat(Color.WHITE, 0.0, 0.08, 0.7), _marble(Color(0.97, 0.97, 0.96), Color(0.5, 0.5, 0.55), 33), 1.3)
			d.black = _tri(_mat(Color.WHITE, 0.0, 0.08, 0.7), _marble(Color(0.05, 0.05, 0.06), Color(0.8, 0.8, 0.8), 34), 1.3)
			d.bg = Color(0.05, 0.05, 0.055)
		5: # Frosted glass
			d.light = _tri(_glass(Color(0.9, 0.95, 1.0, 0.5), 0.35), null, 1.0, _soft_n(41, 0.3, 3.0), 0.4)
			d.dark = _tri(_glass(Color(0.18, 0.22, 0.3, 0.72), 0.3), null, 1.0, _soft_n(42, 0.3, 3.0), 0.4)
			d.frame = _mat(Color(0.88, 0.9, 0.94), 0.85, 0.15, 0.8)
			d.table = _mat(Color(0.75, 0.78, 0.82), 0.0, 0.5)
			d.white = _glass(Color(0.95, 0.98, 1.0, 0.55), 0.12)
			d.black = _glass(Color(0.06, 0.08, 0.12, 0.82), 0.1)
			d.bg = Color(0.55, 0.6, 0.68)
		6: # Gold & gunmetal on polished marble (like a luxury metal chess set)
			d.light = _tri(_mat(Color.WHITE, 0.0, 0.05, 0.8), _marble(Color(0.96, 0.95, 0.93), Color(0.6, 0.58, 0.55), 61), 0.22)
			d.dark = _tri(_mat(Color.WHITE, 0.0, 0.05, 0.8), _marble(Color(0.04, 0.04, 0.045), Color(0.45, 0.42, 0.4), 62), 0.22)
			d.frame = _mat(Color(1.0, 0.72, 0.28), 1.0, 0.14, 1.0)
			d.table = _mat(Color(0.03, 0.025, 0.02), 0.0, 0.9)
			d.white = _mat(Color(1.0, 0.72, 0.28), 1.0, 0.06, 1.0)
			d.black = _mat(Color(0.32, 0.33, 0.36), 1.0, 0.07, 1.0)
			d.bg = Color(0.02, 0.018, 0.015)
		8: # Classic tournament (default)
			d.light = _mat(Color(0.93, 0.93, 0.92), 0.0, 0.5, 0.4)
			d.dark = _mat(Color(0.16, 0.17, 0.18), 0.0, 0.45, 0.4)
			d.frame = _mat(Color(0.05, 0.05, 0.06), 0.0, 0.35, 0.5)
			d.table = _mat(Color(0.82, 0.83, 0.85), 0.0, 0.7)
			d.white = _mat(Color(0.86, 0.87, 0.88), 0.0, 0.38, 0.5)
			d.black = _mat(Color(0.035, 0.035, 0.04), 0.0, 0.32, 0.5)
			d.bg = Color(0.9, 0.9, 0.92)
		_: # Neon: black glass, glowing grid and edge-lit pieces
			d.light = _mat(Color(0.05, 0.03, 0.12), 0.4, 0.06, 1.0)
			d.dark = _mat(Color(0.008, 0.008, 0.015), 0.4, 0.05, 1.0)
			d.frame = _mat(Color(0.01, 0.01, 0.02), 0.2, 0.3, 0.5)
			d.table = _mat(Color(0.004, 0.003, 0.008), 0.0, 0.95, 0.1)
			d.white = _neon_piece(Color(0.1, 0.95, 1.0))
			d.black = _neon_piece(Color(1.0, 0.15, 0.75))
			d.grid = _emissive(Color(0.25, 0.45, 1.0), 3.5, 0.2)
			d.rim = _emissive(Color(1.0, 0.1, 0.8), 4.0, 0.2)
			d.lamp = 0.12
			d.bg = Color(0.01, 0.0, 0.03)
	return d


static func _neon_piece(c: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform vec4 glow : source_color;
uniform float power = 2.2;
uniform float strength = 4.0;
uniform float core = 0.12;
void fragment() {
	ALBEDO = vec3(0.015, 0.015, 0.03);
	METALLIC = 0.3;
	ROUGHNESS = 0.06;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), power);
	EMISSION = glow.rgb * (f * strength + core);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("glow", c)
	return m
