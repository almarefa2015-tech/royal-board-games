extends RefCounted
## The 8 free materials. Each theme returns materials for the board squares, the frame and both piece colours.


static func _noise_tex(freq: float, seed_v: int, ramp: Gradient, ntype: int = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, octaves: int = 4, size: int = 512) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = ntype
	n.frequency = freq
	n.seed = seed_v
	n.fractal_octaves = octaves
	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.noise = n
	tex.color_ramp = ramp
	return tex


static func _ramp(colors: Array, offsets: Array) -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	return g


static func _mat(color: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	m.metallic_specular = 0.6
	return m


static func _clearcoat(m: StandardMaterial3D, amount: float = 1.0, rough: float = 0.05) -> StandardMaterial3D:
	m.clearcoat_enabled = true
	m.clearcoat = amount
	m.clearcoat_roughness = rough
	return m


static func _glass(color: Color, rough: float) -> StandardMaterial3D:
	var m := _mat(color, 0.0, rough)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.metallic_specular = 0.9
	return m


static func _textured(tex: Texture2D, tint: Color, metallic: float, rough: float, scale: float = 0.35, world: bool = true) -> StandardMaterial3D:
	var m := _mat(tint, metallic, rough)
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3(scale, scale, scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := _mat(color.darkened(0.6), 0.2, 0.3)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func _marble(base: Color, vein: Color, seed_v: int) -> NoiseTexture2D:
	return _noise_tex(0.012, seed_v, _ramp([base, base, vein, base, base.darkened(0.05)], [0.0, 0.42, 0.5, 0.58, 1.0]), FastNoiseLite.TYPE_PERLIN, 6)


static func _wood(light: Color, dark: Color, seed_v: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = 0.03
	n.seed = seed_v
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 3
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 40.0
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = n
	tex.color_ramp = _ramp([dark, light, light.lightened(0.08), dark.lightened(0.1)], [0.0, 0.35, 0.7, 1.0])
	return tex


static func _glitter(base: Color, sparkle: Color, seed_v: int) -> NoiseTexture2D:
	return _noise_tex(0.9, seed_v, _ramp([base, base, sparkle], [0.0, 0.8, 0.86]), FastNoiseLite.TYPE_CELLULAR, 1)


## Returns {light, dark, frame, white, black, sky_top, sky_horizon, ground, env_energy}
static func build(id: int) -> Dictionary:
	var d := {}
	match id:
		0: # Red epoxy & gold leaf
			d.light = _clearcoat(_textured(_marble(Color(0.96, 0.93, 0.86), Color(0.85, 0.7, 0.35), 11), Color.WHITE, 0.0, 0.25))
			d.dark = _clearcoat(_textured(_noise_tex(0.02, 3, _ramp([Color(0.35, 0.0, 0.02), Color(0.6, 0.02, 0.05), Color(0.95, 0.72, 0.3)], [0.0, 0.86, 0.9]), FastNoiseLite.TYPE_PERLIN, 5), Color.WHITE, 0.15, 0.15))
			d.frame = _mat(Color(0.95, 0.75, 0.35), 1.0, 0.22)
			d.white = _mat(Color(1.0, 0.8, 0.42), 1.0, 0.18)
			d.black = _clearcoat(_mat(Color(0.55, 0.02, 0.05), 0.1, 0.15))
			d.sky = [Color(0.25, 0.1, 0.1), Color(0.75, 0.55, 0.45)]
		1: # Sea resin
			d.light = _clearcoat(_textured(_noise_tex(0.015, 7, _ramp([Color(0.93, 0.88, 0.78), Color(0.98, 0.95, 0.88)], [0.0, 1.0])), Color.WHITE, 0.0, 0.3))
			d.dark = _clearcoat(_textured(_noise_tex(0.01, 9, _ramp([Color(0.0, 0.25, 0.45), Color(0.0, 0.55, 0.65), Color(0.85, 0.97, 1.0)], [0.0, 0.75, 0.95]), FastNoiseLite.TYPE_PERLIN, 5), Color.WHITE, 0.0, 0.08))
			d.frame = _clearcoat(_mat(Color(0.95, 0.95, 0.97), 0.0, 0.2))
			d.white = _clearcoat(_mat(Color(0.97, 0.96, 0.93), 0.0, 0.18))
			d.black = _glass(Color(0.0, 0.45, 0.65, 0.82), 0.05)
			d.sky = [Color(0.2, 0.45, 0.7), Color(0.75, 0.9, 1.0)]
		2: # Wood & resin river
			d.light = _clearcoat(_textured(_wood(Color(0.86, 0.66, 0.42), Color(0.62, 0.42, 0.22), 5), Color.WHITE, 0.0, 0.35, 0.25), 0.6, 0.2)
			d.dark = _clearcoat(_textured(_wood(Color(0.42, 0.25, 0.13), Color(0.22, 0.12, 0.06), 8), Color.WHITE, 0.0, 0.35, 0.25), 0.6, 0.2)
			d.frame = _glass(Color(0.0, 0.6, 0.7, 0.75), 0.05)
			d.white = _clearcoat(_textured(_wood(Color(0.9, 0.72, 0.5), Color(0.7, 0.5, 0.3), 13), Color.WHITE, 0.0, 0.3, 1.2), 0.8, 0.15)
			d.black = _clearcoat(_textured(_wood(Color(0.35, 0.2, 0.1), Color(0.15, 0.08, 0.04), 17), Color.WHITE, 0.0, 0.3, 1.2), 0.8, 0.15)
			d.sky = [Color(0.3, 0.25, 0.2), Color(0.85, 0.75, 0.6)]
		3: # Silver glitter on navy
			d.light = _textured(_glitter(Color(0.65, 0.67, 0.72), Color(1, 1, 1), 21), Color.WHITE, 0.9, 0.3, 1.0)
			d.dark = _textured(_glitter(Color(0.03, 0.06, 0.2), Color(0.75, 0.8, 1.0), 22), Color.WHITE, 0.6, 0.3, 1.0)
			d.frame = _mat(Color(0.8, 0.82, 0.86), 1.0, 0.15)
			d.white = _textured(_glitter(Color(0.78, 0.8, 0.84), Color(1, 1, 1), 23), Color.WHITE, 1.0, 0.25, 3.0)
			d.black = _textured(_glitter(Color(0.04, 0.08, 0.28), Color(0.7, 0.75, 1.0), 24), Color.WHITE, 0.7, 0.25, 3.0)
			d.sky = [Color(0.05, 0.08, 0.2), Color(0.45, 0.5, 0.7)]
		4: # Marble & agate
			d.light = _clearcoat(_textured(_marble(Color(0.95, 0.95, 0.94), Color(0.55, 0.55, 0.58), 31), Color.WHITE, 0.0, 0.2))
			d.dark = _clearcoat(_textured(_noise_tex(0.02, 32, _ramp([Color(0.02, 0.2, 0.15), Color(0.05, 0.45, 0.35), Color(0.8, 0.9, 0.85), Color(0.03, 0.3, 0.22)], [0.0, 0.45, 0.5, 0.6]), FastNoiseLite.TYPE_PERLIN, 6), Color.WHITE, 0.0, 0.15))
			d.frame = _mat(Color(0.95, 0.78, 0.4), 1.0, 0.25)
			d.white = _clearcoat(_textured(_marble(Color(0.97, 0.97, 0.96), Color(0.5, 0.5, 0.55), 33), Color.WHITE, 0.0, 0.2, 1.5))
			d.black = _clearcoat(_textured(_marble(Color(0.06, 0.06, 0.07), Color(0.75, 0.75, 0.75), 34), Color.WHITE, 0.0, 0.2, 1.5))
			d.sky = [Color(0.3, 0.3, 0.32), Color(0.85, 0.85, 0.85)]
		5: # Frosted glass
			d.light = _glass(Color(0.92, 0.96, 1.0, 0.55), 0.45)
			d.dark = _glass(Color(0.2, 0.25, 0.32, 0.7), 0.4)
			d.frame = _mat(Color(0.85, 0.87, 0.9), 1.0, 0.08)
			d.white = _glass(Color(0.95, 0.98, 1.0, 0.6), 0.3)
			d.black = _glass(Color(0.08, 0.1, 0.14, 0.8), 0.25)
			d.sky = [Color(0.4, 0.55, 0.75), Color(0.9, 0.95, 1.0)]
		6: # Gold & silver metal
			d.light = _mat(Color(0.95, 0.82, 0.55), 1.0, 0.3)
			d.dark = _mat(Color(0.35, 0.36, 0.4), 1.0, 0.3)
			d.frame = _mat(Color(0.12, 0.12, 0.14), 0.8, 0.25)
			d.white = _mat(Color(1.0, 0.78, 0.36), 1.0, 0.15)
			d.black = _mat(Color(0.75, 0.77, 0.8), 1.0, 0.12)
			d.sky = [Color(0.2, 0.18, 0.15), Color(0.8, 0.75, 0.65)]
		_: # Neon
			d.light = _emissive(Color(0.15, 0.05, 0.35), 0.6)
			d.dark = _clearcoat(_mat(Color(0.02, 0.02, 0.04), 0.3, 0.1))
			d.frame = _emissive(Color(1.0, 0.1, 0.8), 2.5)
			d.white = _emissive(Color(0.1, 0.95, 1.0), 2.2)
			d.black = _emissive(Color(1.0, 0.15, 0.6), 2.2)
			d.sky = [Color(0.01, 0.0, 0.03), Color(0.08, 0.02, 0.15)]
	return d
