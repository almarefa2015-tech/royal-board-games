extends Node3D
## Funny AI opponent that sits behind the board and reacts to the game.
## Levels 1-3 = donkey, 4-6 = panda, 7-9 = monkey.

const CHARS := [
	"res://models/char_donkey.glb",
	"res://models/char_panda.glb",
	"res://models/char_monkey.glb",
]
const FALLBACK := "res://models/char_panda.glb"

# Hyper3D clip ids -> roles (same ids for every character).
const CLIP := {
	"idle": "human_000093",
	"happy": "human_000063",
	"sad": "human_000050",
	"hit": "human_000026",
	"jump": "human_000030",
	"point": "human_000052",
	"taunt": "human_000025",
	"think": "human_000071",
	"dance": "human_000027",
	"greet": "human_000041",
}
const LOOPING := ["idle", "think", "sad", "dance"]

var anim: AnimationPlayer
var model: Node3D
var base_state := "idle"
var level := 0


func setup(difficulty: int) -> void:
	level = clampi(difficulty, 0, 8) / 3   # levels 1-3 donkey, 4-6 panda, 7-9 monkey
	if model:
		model.queue_free()
		model = null
		anim = null
	var path: String = CHARS[level]
	if not ResourceLoader.exists(path):
		path = FALLBACK
	if not ResourceLoader.exists(path):
		return
	var ps: PackedScene = load(path)
	model = ps.instantiate()
	add_child(model)
	anim = _find_player(model)
	_vivid(model)
	if anim:
		for role in LOOPING:
			var a := _clip(role)
			if a:
				a.loop_mode = Animation.LOOP_LINEAR
		anim.animation_finished.connect(_on_finished)
	base_state = "idle"
	play("greet")


## Keep the painted colours bright even in the dim corner behind the board.
func _vivid(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null:
				continue
			var c := m.duplicate() as StandardMaterial3D
			c.roughness = 0.85
			c.emission_enabled = true
			c.emission_texture = c.albedo_texture
			c.emission = Color.WHITE
			c.emission_energy_multiplier = 0.12
			mi.set_surface_override_material(i, c)
	for ch in n.get_children():
		_vivid(ch)


func _find_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_player(c)
		if r:
			return r
	return null


func _clip(role: String) -> Animation:
	if not anim:
		return null
	var nm: String = CLIP.get(role, "")
	for lib_name in anim.get_animation_library_list():
		var lib := anim.get_animation_library(lib_name)
		if lib.has_animation(nm):
			return lib.get_animation(nm)
	return null


func _full_name(role: String) -> String:
	var nm: String = CLIP.get(role, "")
	for lib_name in anim.get_animation_library_list():
		if anim.get_animation_library(lib_name).has_animation(nm):
			return nm if lib_name == "" else "%s/%s" % [lib_name, nm]
	return ""


## Play a reaction. Looping roles become the new resting state.
func play(role: String) -> void:
	if not anim:
		return
	var full := _full_name(role)
	if full == "":
		return
	if role in LOOPING:
		base_state = role
	anim.play(full, 0.25)


func rest(role: String = "idle") -> void:
	base_state = role
	play(role)


func _on_finished(_name: StringName) -> void:
	play(base_state)


func has_model() -> bool:
	return model != null
