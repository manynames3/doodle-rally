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
					checked_surfaces += 1
			assert(checked_surfaces == 3, "Validate road and both shoulders")
			if index == 0:
				assert(world.get_node_or_null("DesktopDojoWriteOfWay") is Label3D, "Desktop Dojo has its ruler checkpoint landmark")
				assert(world.get_node_or_null("DesktopDojoDriftOnce") is Label3D, "Desktop Dojo has its second themed checkpoint landmark")
			elif index == 2:
				assert(world.get_node_or_null("GlitchPortalMeowtrix") is Label3D, "Glitch Core has its first arcade portal landmark")
				assert(world.get_node_or_null("GlitchPortalPawtalSync") is Label3D, "Glitch Core has its second arcade portal landmark")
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
	quit()
