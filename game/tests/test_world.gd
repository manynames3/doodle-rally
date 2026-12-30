extends SceneTree

func _initialize() -> void:
	var script: Script = load("res://scripts/track_world.gd")
	if script == null:
		quit(1)
		return
	assert(float(script.DESKTOP_SHEET_TOP) - float(script.DESKTOP_DECK_TOP) >= 0.15, "Desktop Dojo paper surface stays above the wooden tabletop to prevent depth-buffer flicker")
	var Data = load("res://scripts/rally_data.gd")
	for mode in ["cats", "minecraft"]:
		for index in range(Data.TRACK_COUNT):
			var world: Node3D = script.new()
			root.add_child(world)
			world.build(index, mode)
			var checked_surfaces: int = 0
			for child in world.get_children():
				if child is MeshInstance3D and child.name.begins_with("RacingSurface_") and child.mesh is ArrayMesh:
					var arrays: Array = child.mesh.surface_get_arrays(0)
					var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
					for normal in normals:
						assert(normal.y > 0.8, "Road normals must face upward")
					var wet: bool = Data.THEME[index] == 2 and world._studio_enabled() and checked_surfaces == 0
					assert((child.material_override is ShaderMaterial) == wet, "Only the neon racing surface reflects the rails")
					if wet:
						var road := child.material_override as ShaderMaterial
						assert(road.get_shader_parameter("width") == world.road_width)
						assert(road.get_shader_parameter("rail").is_equal_approx(script.NEON_RAIL))
						assert(arrays[Mesh.ARRAY_TANGENT].size() == normals.size() * 4)
					checked_surfaces += 1
			assert(checked_surfaces == 3, "Validate road and both shoulders")
			if world._studio_enabled():
				var theme: String = ["desk", "trail", "neon", "coast"][Data.THEME[index]]
				var faces := ["rally", "motto", theme]
				if index == 0: faces.append_array(["write", "drift", "club"])
				if theme == "neon": faces.append("portal")
				for face in faces:
					var print_material: StandardMaterial3D = world._materials["print_" + face]
					assert(print_material.albedo_texture != null, "Missing track print " + face)
					assert(print_material.albedo_texture.get_image().has_mipmaps(), "Track prints must stay stable at speed")
				assert(world._print_font.generate_mipmaps)
			else:
				assert(not world._materials.has("print_rally"), "Block and legacy tracks keep their signs")
			if index == 0:
				assert(world.get_node_or_null("DesktopDojoWriteOfWay") is Label3D, "Desktop Dojo has its ruler checkpoint landmark")
				assert(world.get_node_or_null("DesktopDojoDriftOnce") is Label3D, "Desktop Dojo has its second themed checkpoint landmark")
			elif index == 2:
				assert(world.get_node_or_null("GlitchPortalMeowtrix") is Label3D, "Glitch Core has its first arcade portal landmark")
				assert(world.get_node_or_null("GlitchPortalPawtalSync") is Label3D, "Glitch Core has its second arcade portal landmark")
			if Data.THEME[index] == 3 and world._studio_enabled():
				var water: ShaderMaterial = world._animated_materials[0]
				var environment: WorldEnvironment = world.find_children("*", "WorldEnvironment", true, false)[0]
				var sky := environment.environment.sky.sky_material as ShaderMaterial
				var sun: DirectionalLight3D = world.find_children("*", "DirectionalLight3D", true, false)[0]
				assert(sky.get_shader_parameter("toward_sun").is_equal_approx(sun.basis.z))
				assert(water.get_shader_parameter("toward_sun").is_equal_approx(sun.basis.z))
				world._process(0.25)
				assert(is_equal_approx(water.get_shader_parameter("flow_time"), 0.25))
			world.set_animations_enabled(false)
			assert(not world.is_processing(), "Reduced motion must stop shader time updates")
			world.set_animations_enabled(true)
			assert(world.length > 1150.0 and world.length < 1700.0, "Track length stays in the tuned range")
			assert(world.sample(0).distance_to(world.sample(world.length)) < 0.5, "Lap seam is closed")
			print("WORLD_VALID ", mode, " course=", index, " length=", world.length, " nodes=", world.get_child_count(), " seam=", world.sample(0).distance_to(world.sample(world.length)), " items=", world.item_spots.size())
			root.remove_child(world)
			world.free()
	# Every track must be raceable: an automatic driver and seven AI rivals on
	# Hard all finish three laps, and nobody stalls against a fence.
	var Sim = load("res://scripts/race_sim.gd")
	for index in range(Data.TRACK_COUNT):
		var world: Node3D = script.new()
		root.add_child(world)
		world.build(index, "cats")
		var race = Sim.new()
		race.setup(world, 0, 4, "cats")
		var steps := 0
		while steps < 60 * 400:
			var r: Dictionary = race.racers[0]
			race.tick(1.0 / 60.0, {"steer": clampf(-float(r.lane) * .3 - float(r.angle) * 2.0, -1, 1), "throttle": 1.0, "brake": 0.0, "drift": false, "boost": false, "item": false, "reset": false})
			steps += 1
			var all_done := true
			for racer in race.racers:
				if float(racer.finish_time) < 0: all_done = false
			if all_done: break
		var slowest := 0.0
		for racer in race.racers:
			assert(float(racer.finish_time) > 0, "Every racer finishes track %d" % index)
			slowest = maxf(slowest, float(racer.finish_time))
		assert(slowest < 330.0, "No racer stalls on track %d" % index)
		print("TRACK_RACE ", index, " ", Data.COURSES[index], " length=", snappedf(world.length, 1), " player=", snappedf(float(race.racers[0].finish_time), 0.1), " slowest=", snappedf(slowest, 0.1))
		root.remove_child(world)
		world.free()
	# Split-screen: two humans race, events say whose they are, and the race
	# only ends once both humans have crossed the line.
	var duel_world: Node3D = script.new()
	root.add_child(duel_world)
	duel_world.build(0, "cats")
	var duel = Sim.new()
	duel.setup(duel_world, 2, 2, "cats", 5)
	assert(duel.humans == 2 and int(duel.racers[1].character) == 5, "Player two drives their chosen racer")
	assert(absf(float(duel.racers[0].distance) - float(duel.racers[1].distance)) < 0.01, "Both players start on the same grid row")
	var tagged := {0: 0, 1: 0}
	var finished_alone := false
	for step in range(60 * 400):
		var controls: Array = []
		for h in range(2):
			var r: Dictionary = duel.racers[h]
			# Player two lifts off a little so the players finish apart.
			controls.append({"steer": clampf(-float(r.lane) * .3 - float(r.angle) * 2.0, -1, 1), "throttle": 1.0 if h == 0 else 0.8, "item": step % 240 == 120})
		duel.tick(1.0 / 60.0, controls[0], controls[1])
		for event in duel.drain_events():
			if event.has("player"): tagged[int(event.player)] += 1
		if float(duel.racers[0].finish_time) >= 0 and float(duel.racers[1].finish_time) < 0 and duel.finished: finished_alone = true
		if duel.finished: break
	assert(duel.finished and float(duel.racers[1].finish_time) > float(duel.racers[0].finish_time), "Race ends after both players finish")
	assert(not finished_alone, "Race does not end when only player one has finished")
	assert(int(tagged[0]) > 0 and int(tagged[1]) > 0, "Events are tagged for each player")
	print("SPLIT_RACE p1=", snappedf(float(duel.racers[0].finish_time), 0.1), " p2=", snappedf(float(duel.racers[1].finish_time), 0.1), " events=", tagged)
	root.remove_child(duel_world)
	duel_world.free()
	var trial_world: Node3D = script.new()
	root.add_child(trial_world)
	trial_world.build(4, "cats")
	var trial = Sim.new()
	trial.setup(trial_world, 2, 2, "cats", -1, 0)
	assert(trial.racers.size() == 1 and trial.pickups.is_empty(), "Time trial has one racer and no item boxes")
	for step in range(60 * 300):
		var r: Dictionary = trial.racers[0]
		trial.tick(1.0 / 60.0, {"steer": clampf(-float(r.lane) * .3 - float(r.angle) * 2.0, -1, 1), "throttle": 1.0})
		if trial.finished: break
	assert(trial.finished and trial.player_place() == 1, "A time trial finishes")
	print("TRIAL_RACE time=", snappedf(float(trial.racers[0].finish_time), 0.1))
	root.remove_child(trial_world)
	trial_world.free()
	var party_world: Node3D = script.new()
	root.add_child(party_world)
	party_world.build(2, "cats")
	var party = Sim.new()
	party.setup(party_world, 0, 2, "cats", [3, 5, 6])
	assert(party.humans == 4 and int(party.racers[3].character) == 6, "Four humans race their own cats")
	for step in range(60 * 400):
		var all_controls: Array = []
		for h in range(4):
			var r: Dictionary = party.racers[h]
			all_controls.append({"steer": clampf(-float(r.lane) * .3 - float(r.angle) * 2.0, -1, 1), "throttle": 1.0 - h * 0.06})
		party.tick(1.0 / 60.0, all_controls[0], all_controls.slice(1))
		if party.finished: break
	for h in range(4): assert(float(party.racers[h].finish_time) > 0, "Every human finishes a four-player race")
	print("PARTY_RACE ", [party.racers[0].finish_time, party.racers[3].finish_time])
	root.remove_child(party_world)
	party_world.free()
	# The sculpted tire must close all the way round: a gap shows the tread
	# blocks through it, which flickers like ghosting as the wheel spins.
	var tire: ArrayMesh = load("res://scripts/kart_cat_sculpt.gd").tire()
	var angles: Array[float] = []
	for vertex: Vector3 in tire.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		angles.append(fposmod(atan2(vertex.z, vertex.y), TAU))
	angles.sort()
	var widest := TAU - angles[-1] + angles[0]
	for i in range(1, angles.size()): widest = maxf(widest, angles[i] - angles[i - 1])
	assert(widest < deg_to_rad(12.0), "Tire mesh has no angular gap")
	print("TIRE_GAP_DEG ", snappedf(rad_to_deg(widest), 0.1))
	quit()
