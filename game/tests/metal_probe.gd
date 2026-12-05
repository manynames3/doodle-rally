extends SceneTree
## Metal shader bisect: builds a race scene, then strips one material feature
## at a time and redraws. Each step prints a marker; Metal compile errors that
## follow a marker belong to that step. Run on a Mac with a window (not headless):
##   Godot --path game --script res://tests/metal_probe.gd -- --course=1

func _initialize() -> void:
	_run.call_deferred()

func _arg(name: String, fallback: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(name + "="): return arg.substr(name.length() + 1)
	return fallback

func _draw_frames() -> void:
	for i in range(4):
		RenderingServer.force_draw(false)
		await process_frame

func _run() -> void:
	var world: Node3D = load("res://scripts/track_world.gd").new()
	root.add_child(world)
	world.build(int(_arg("--course", "1")), "cats")
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = world.sample(60.0) + Vector3.UP * 4 - world.tangent(60.0) * 8
	camera.look_at(world.sample(80.0) + Vector3.UP * 2, Vector3.UP)
	camera.make_current()
	var materials: Array = world._materials.values()
	print("PROBE_STEP baseline materials=", materials.size())
	await _draw_frames()
	var steps := {
		"no_anisotropic": func(m: StandardMaterial3D): if m.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC: m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
		"no_normal_map": func(m: StandardMaterial3D): m.normal_enabled = false,
		"no_triplanar": func(m: StandardMaterial3D):
			m.uv1_triplanar = false
			m.uv1_world_triplanar = false,
		"no_albedo_texture": func(m: StandardMaterial3D): m.albedo_texture = null,
	}
	for step in steps:
		for material in materials:
			if material is StandardMaterial3D: steps[step].call(material)
		print("PROBE_STEP ", step)
		await _draw_frames()
	print("PROBE_STEP done")
	quit()
