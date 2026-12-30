extends SceneTree
## Approximate the illustrated pack's uneven sequence (including its second front).
const AZIMUTH := [0, 33, 47, 67, 90, 109, 135, 158, 180, 202, 230, 253, 270, 300, 326, 355]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var output := ""
	var index := 0
	var closeup := "--showcase" in OS.get_cmdline_user_args()
	var blink := "--blink" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): output = arg.trim_prefix("--folder=")
		if arg.begins_with("--racer="): index = int(arg.trim_prefix("--racer="))
	root.size = Vector2i(768,768)
	root.content_scale_size = root.size
	root.msaa_3d = Viewport.MSAA_4X
	var stage := Node3D.new()
	root.add_child(stage)
	var kart: Node3D = load("res://scripts/kart_visual.gd").new()
	stage.add_child(kart)
	kart.build(index)
	if blink:
		kart._blink_clock = 0
		kart.animate(0.09,0,0,0,false)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.make_current()
	# The original halo stands well above the ears. Use identical framing
	# for both versions of Mak-Doong so the whole ring stays in view.
	cam.fov = 27.0 if index == 6 else 24.5
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("bcb6bd")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e7eeff")
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 0.24
	cam.environment = env
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.scale = Vector3.ONE * 100
	floor_mesh.position.y = -0.012
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("988579")
	floor_mesh.material_override = mat
	stage.add_child(floor_mesh)
	for spec in [[Vector3(-44,-38,0),Color("fff1df"),1.32], [Vector3(-22,142,0),Color("ffdaa3"),1.35], [Vector3(-26,41,0),Color("deefff"),0.56]]:
		var light := DirectionalLight3D.new()
		stage.add_child(light)
		light.rotation_degrees = spec[0]
		light.light_color = spec[1]
		light.light_energy = spec[2]
		light.shadow_enabled = spec[2] == 1.32
		light.directional_shadow_max_distance = 22
		light.light_angular_distance = 5
	cam.position = Vector3(0,3.54,-12.4)
	cam.look_at(Vector3(0,2.35 if index == 6 else 2.07,0))
	# Optional front-on fit check. Leave the matched regression rig unchanged.
	if closeup:
		cam.position = Vector3(0,2.41,-13.8)
		cam.fov = 19.8 if index == 6 else 18.25
		cam.look_at(Vector3(0,2.03 if index == 6 else 1.82,0))
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 0.85
		env.background_color = Color("474257")
		env.ambient_light_color = Color("e1e3ff")
		env.ambient_light_energy = 0.38
		mat.albedo_color = Color("373347")
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 16
		env.fog_depth_end = 27
		env.fog_density = 1
		env.fog_light_color = env.background_color
		env.fog_light_energy = 1.0
		env.fog_sky_affect = 1
	for i in (1 if blink else AZIMUTH.size()):
		kart.rotation.y = deg_to_rad(AZIMUTH[i])
		for n in 4: await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(output.path_join("view_%02d.png" % i)) != OK:
			quit(1)
			return
	stage.queue_free()
	await process_frame
	quit()
