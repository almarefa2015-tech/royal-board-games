extends RefCounted
## Shared lighting: a studio HDRI gives ambient light and reflections, the visible background stays a plain colour.


static func make_env() -> Environment:
	var env := Environment.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load("res://env/studio.png")
	pano.energy_multiplier = 3.2
	var sky := Sky.new()
	sky.sky_material = pano
	sky.radiance_size = Sky.RADIANCE_SIZE_512
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.62)
	env.ambient_light_energy = 0.35
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	apply_brightness(env)
	return env


## brightness 0..1 (0.5 = default) scales exposure and ambient light.
static func apply_brightness(env: Environment) -> void:
	var b: float = App.brightness
	env.tonemap_exposure = lerpf(0.7, 1.3, b)
	env.ambient_light_energy = lerpf(0.04, 0.3, b)
