extends RefCounted
## One small, shadowless pool per active car. The driver catches the same
## colour on the silhouette, leaving the painted face and eye highlights alone.
var lamp := OmniLight3D.new()
var coat: Array[MeshInstance3D] = []
var neon: bool
var accent: Color
var base_rim: Color
var previous := Color.TRANSPARENT

func _init(kart: Node3D, theme: int, paint: Color) -> void:
	neon = theme == 2
	accent = paint
	base_rim = [Color("ffd7a3"), Color("bce8ff"), Color("69dfff"), Color("ffb464")][theme]
	lamp.name = "ExhaustLight"
	lamp.omni_range = 5.8
	lamp.omni_attenuation = 1.3
	lamp.light_specular = 0.42
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 30.0
	lamp.distance_fade_length = 16.0
	kart.add_child(lamp)
	for mesh: MeshInstance3D in kart.find_children("*", "MeshInstance3D", true, false):
		if mesh.name.ends_with("_portrait"):
			coat.append(mesh)

func update(racer: Dictionary, drift: float, dt: float, reduced: bool) -> void:
	var turbo := float(racer.turbo) > 0.0
	var tint := accent
	var energy := 2.6 if neon else 0.0
	var rim := base_rim
	var strength := 0.36 if neon else 0.17
	if turbo or float(racer.shield) > 0.0:
		tint = Color("31dfff")
		energy = 5.1 if turbo else 3.4
		strength = 0.55
		rim = tint
	elif drift > 0.25:
		tint = Color("ffac31") if drift >= 1.6 else Color("48ceff")
		energy = 1.7 + minf(drift, 1.6) * 2.0
		rim = tint
		strength = 0.45
	var blend := 1.0 if dt == 0.0 or previous == Color.TRANSPARENT else 1.0 - exp(-dt * 16.0)
	lamp.position = lamp.position.lerp(Vector3(0, 0.72, 2.46 if turbo else 1.04), blend)
	lamp.light_color = lamp.light_color.lerp(tint, blend)
	lamp.light_energy = lerpf(lamp.light_energy, energy * (0.55 if reduced else 1.0), blend)
	lamp.visible = lamp.light_energy > 0.025
	var target := rim.srgb_to_linear() * strength
	# The fourth channel weights the opposite pink rail on city circuits.
	target.a = strength if neon and rim == base_rim else 0.0
	if previous.is_equal_approx(target): return
	previous = previous.lerp(target, blend)
	for mesh in coat:
		mesh.set_instance_shader_parameter("track_rim", previous)
