extends SceneTree
## Validate imported assets, paint and pivot behavior. Report material texture
## payloads separately from Metal's device-wide accounting (which can overflow).
const Kart = preload("res://scripts/kart_visual.gd")
const Track = preload("res://scripts/track_world.gd")
const Paint = preload("res://scripts/rally_data.gd").PAINT_COLORS

func _initialize() -> void:
	run.call_deferred()

func textures_in(scene: Node) -> Dictionary:
	var materials := {}
	for part in scene.find_children("*","GeometryInstance3D",true,false):
		if part.material_override:
			materials[part.material_override] = true
		elif part is MeshInstance3D and part.mesh:
			for i in part.mesh.get_surface_count():
				materials[part.get_active_material(i)] = true
	var textures := {}
	var bytes := 0
	for material in materials:
		if not material: continue
		for prop in material.get_property_list():
			if prop.type != TYPE_OBJECT: continue
			var tex = material.get(prop.name)
			if tex is Texture2D and not textures.has(tex.get_rid()):
				var image: Image = tex.get_image()
				if not image: continue
				bytes += image.get_data_size()
				textures[tex.get_rid()] = true
	return {"unique":textures.size(),"mip_bytes":bytes}

func run() -> void:
	var legacy := "--legacy-art=both" in OS.get_cmdline_user_args()
	var stage := Node3D.new()
	root.add_child(stage)
	var world := Track.new()
	stage.add_child(world)
	world.build(0)
	for i in 8:
		var kart := Kart.new()
		stage.add_child(kart)
		kart.build(i)
		assert(kart._wheels.size() == 4)
		if legacy:
			assert(kart._ears.is_empty())
			continue
		assert(kart._eyes.size() == 2 and kart._ears.size() == 2)
		assert(kart._body.get_node("Suspension_paint").material_override.albedo_color == Kart.PALETTE[i])
		assert(kart._head.has_node("SculptedFace_halo") == (i == 6))
		var face: MeshInstance3D = kart._head.get_node("SculptedFace_portrait")
		var expected := "res://assets/characters/turntable/%s/" % Kart.CAT_NAMES[i].to_lower()
		var portrait := face.material_override as ShaderMaterial
		assert(portrait.shader == Kart.PORTRAIT_SHADER and not portrait.get_shader_parameter("cornea"))
		assert(portrait.get_shader_parameter("face_map").resource_path == expected + "view_00.png")
		assert(portrait.get_shader_parameter("nape_map").resource_path == expected + "view_08.png")
		for surface in [face,kart._ears[0].get_child(0),kart._ears[1].get_child(0)]:
			assert(surface.material_override == portrait)
			assert(surface.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2)
			assert(surface.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR)
		for eye in kart._eyes:
			var iris := eye.get_node(String(eye.name) + "_iris") as MeshInstance3D
			assert(iris.material_override.shader == Kart.PORTRAIT_SHADER)
			assert(iris.material_override.get_shader_parameter("cornea"))
			assert(iris.material_override.get_shader_parameter("face_map") == portrait.get_shader_parameter("face_map"))
		for part in kart._wheels:
			var center: Vector3 = part.global_position.abs()
			assert(center.is_equal_approx(Vector3(1.12, 0.591, 1.08)))
		kart.animate(0.15, 30, 1, 1, true, 0.35)
		# Every seated cat keeps the shared pivot without a visible tail or shadow.
		assert(kart._tail.get_child_count() == 0)
		assert(kart._ears[0].rotation.x > 0.1 and kart._flames[0].visible)
		assert(kart._front_pivots[0].rotation.y < -0.3)
		kart.animate(0.10, 25, 0, 0, false)
		assert(kart._driver.position.y < 1.06)
		kart._blink_clock = 0.0
		kart.animate(0.09, 25, 0, 0, false)
		assert(kart._eyes[0].scale.y < 0.1)
		kart.finish_place = 1
		kart.celebrate(0.21)
		assert(kart._driver.position.y > 1.15)
		kart.finish_place = 6
		kart.celebrate(0.2)
		assert(kart._ears[0].rotation.x > 0.35)
		kart.reduced_motion = true
		kart.animate(0.1, 38, 1, 1, true)
		assert(kart._ears[0].rotation == Vector3.ZERO and kart._head.rotation == Vector3.ZERO)
		assert(kart._tail.rotation.z == 0.0 and is_equal_approx(kart._driver.position.y, 1.1))
		assert(kart._eyes[0].scale.y == 1.0 and kart._driver.rotation == Vector3.ZERO)
	for i in 5: await process_frame
	print("MATERIAL_TEXTURES ", JSON.stringify(textures_in(stage)))
	if not legacy:
		var painted := Kart.new()
		stage.add_child(painted)
		painted.paint_override = Paint[2]
		for i in 8:
			painted.build(i)
			var panel: MeshInstance3D = painted._body.get_node("Suspension_paint")
			assert(panel.material_override.albedo_color == Paint[2])
			assert(stage.get_child(i+1)._body.get_node("Suspension_paint").material_override.albedo_color == Kart.PALETTE[i])
		painted.build(0, "minecraft")
		assert(painted._ears.is_empty() and painted._driver.name == "VoxelDriver")
		for asset in ["gate", "pit", "beacon", "alpine", "wharf"]:
			var source: Node3D = load("res://assets/studio/%s.glb" % asset).instantiate()
			var parts := source.find_children("*","MeshInstance3D",true,false)
			assert(parts.size() == 1 and parts[0].transform == Transform3D.IDENTITY)
			assert(parts[0].mesh.get_surface_count() == 1)
			assert(parts[0].mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR)
			source.free()
		for index in [0,3,6,9]:
			world.build(index)
			assert(world._meshes.has("studio_gate") and world._meshes.has("studio_pit"))
			assert(world.get_node("DesktopDojoWriteOfWay").text == "WRITE OF WAY!")
			assert(world.get_node("DesktopDojoDriftOnce").text == "MEASURE TWICE.\nDRIFT ONCE.")
		world.build(2)
		assert(world._meshes.has("studio_beacon"))
		world.set_animations_enabled(false)
		assert(not world.is_processing())
		for index in [12,13,14]:
			world.build(index)
			assert(world._meshes.has("studio_wharf"))
			for node in world.find_children("*","MultiMeshInstance3D",true,false):
				if node.multimesh.mesh == world._meshes.studio_wharf:
					var center: Vector3 = node.multimesh.get_instance_transform(0).origin
					var best := 0.0
					var best_score := -INF
					for d in range(0,int(world.length),5):
						var delta := center - world.sample(d)
						var score := world.tangent(d).dot(delta.normalized()) - absf(delta.length()-100.0)*0.002
						if score > best_score:
							best_score = score
							best = d
					print("WHARF ", index, " distance=", best)
	stage.queue_free()
	for i in 3: await process_frame
	print("STUDIO_ASSETS_PASS legacy=", legacy)
	quit()
