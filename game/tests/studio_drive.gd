extends SceneTree
## Reproducible race and camera steps. Readbacks happen after timing.
const DT := 1.0 / 60
const METRICS := [Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME,
	Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME, Performance.RENDER_TOTAL_OBJECTS_IN_FRAME]
const PIPELINES := [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE,
	Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_CANVAS,
	Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]

func _initialize() -> void:
	run.call_deferred()

func pipelines() -> int:
	var total := 0
	for counter in PIPELINES: total += int(Performance.get_monitor(counter))
	return total

func census(scene: Node) -> Dictionary:
	var materials := {}
	var instances := 0
	for node in scene.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh
		if node is MeshInstance3D: mesh = node.mesh
		if node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
			instances += node.multimesh.instance_count
		if not mesh: continue
		for i in mesh.get_surface_count():
			var mat: Material = node.get_active_material(i) if node is MeshInstance3D else node.material_override
			if mat == null: mat = mesh.surface_get_material(i)
			if mat: materials[mat] = true
	return {"materials":materials.size(), "instances":instances, "nodes":scene.find_children("*", "", true, false).size()}

func pose(main: Node, distance: float) -> void:
	for i in main.sim.racers.size():
		var r: Dictionary = main.sim.racers[i]
		r.distance = distance + [0,16,25,8,11,39,32,-14][i]
		r.lane = [-1.0,3.5,-3.0,-5.4,5.4,0.0,4.0,2.0][i]
		r.speed = 35.0
		r.hop = 0.0
		r.turbo = 0.0
		r.angle = 0.0
		r.steer = 0.0
	main.sim._update_transforms()
	main.sim.snap_interpolation()
	main._update_karts(DT)
	main._update_camera(1.0, true)

func run() -> void:
	if not "--qa" in OS.get_cmdline_user_args():
		quit(2)
		return
	root.size = Vector2i(1280, 800)
	root.content_scale_size = root.size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 20: await process_frame
	main.menu.show_tracks()
	await process_frame
	main.menu.players = int(main._arg("--players","1"))
	main.menu.second_character = 1
	var quality := int(main._arg("--quality","1"))
	main.preferences.values.graphics_quality = quality
	var course := int(main._arg("--course","0"))
	var output: String = main._arg("--folder")
	var film: String = main._arg("--film")
	var initial := pipelines()
	var load_start := Time.get_ticks_usec()
	await main._start_race(0, course)
	var load_ms := (Time.get_ticks_usec()-load_start)/1000.0
	main.set_physics_process(false)
	main.set_process(false)
	main.state = "racing"
	main.countdown = -2
	main._qa_driver = true
	for hud in main.huds: hud.countdown = -2
	pose(main,40.0)
	var result := census(main.race_root)
	var frames: Array[float] = []
	var counts := [0,0,0]
	var draw := [0]
	var count_frame := func(): draw[0] += 1
	RenderingServer.frame_post_draw.connect(count_frame)
	var warm := 0
	for i in 420:
		if i == 60: warm = pipelines()
		var t := Time.get_ticks_usec()
		main._physics_process(DT)
		main._update_karts(DT)
		main._update_camera(DT)
		await process_frame
		if not film.is_empty() and i % 2 == 0:
			var filename := film.path_join("%03d.png" % (i / 2))
			if root.get_texture().get_image().save_png(filename) != OK:
				quit(1)
				return
		if i < 60: continue
		frames.append((Time.get_ticks_usec()-t)/1000.0)
		for n in METRICS.size(): counts[n] += int(Performance.get_monitor(METRICS[n]))
	RenderingServer.frame_post_draw.disconnect(count_frame)
	frames.sort()
	result.merge({"players":main.players, "quality":quality, "course":course, "load_ms":load_ms,
		"scale":main._render_targets()[0].scaling_3d_scale, "frames":draw[0], "samples":frames.size(),
		"median_ms":frames[180], "p95_ms":frames[342], "triangles":counts[0]/360, "draws":counts[1]/360,
		"objects":counts[2]/360, "texture_bytes":RenderingServer.get_rendering_device().get_memory_usage(RenderingDevice.MEMORY_TEXTURES),
		"warm_pipelines":warm-initial, "race_pipelines":pipelines()-warm, "distance":main.sim.racers[0].distance})
	if film.is_empty():
		print("STUDIO ", JSON.stringify(result))
	else:
		print("FILM frames=210 distance=", main.sim.racers[0].distance)
	if not output.is_empty():
		var shots := {"run":-1,"gate":97,"pit":168,"turn":220,"drift":780}
		for key in shots:
			if shots[key] >= 0:
				if main.players > 1: break
				main.sim.race_time = 48.27
				pose(main,shots[key])
			for i in 3: await RenderingServer.frame_post_draw
			var error := root.get_texture().get_image().save_png(output.path_join(key+".png"))
			if error != OK:
				quit(1)
				return
	main.queue_free()
	for i in 3: await process_frame
	quit()
