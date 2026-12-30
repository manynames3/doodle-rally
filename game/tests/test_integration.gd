extends SceneTree
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func frame(count: int = 1) -> void:
	for i in range(count): await process_frame

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await frame(2)

func run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frame(8)
	check(main.state == "menu" and main.menu.screen == "title", "App starts at intro")
	check(not main.preferences.enabled, "QA uses isolated preferences")
	main._show_startup()
	var splash: CanvasLayer = main.startup_splash
	splash.set_process(false)
	check(main.state == "splash" and not main.menu.visible, "Studio splash blocks the title menu")
	splash._process(.8)
	check(splash.artwork.modulate.a == 1 and main.state == "splash", "Logo holds at full visibility")
	splash._process(1.3)
	await frame(2)
	check(main.state == "menu" and main.menu.screen == "title" and main.startup_splash == null, "Splash automatically enters title after about two seconds")
	for input_kind in ["keyboard", "mouse", "controller"]:
		main._show_startup()
		splash = main.startup_splash
		splash.set_process(false)
		splash._process(.5)
		var event: InputEvent
		if input_kind == "keyboard":
			event = InputEventKey.new()
			event.keycode = KEY_ENTER
			event.physical_keycode = KEY_ENTER
		elif input_kind == "mouse":
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = Vector2(220, 340)
		else:
			event = InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_A
		event.pressed = true
		Input.parse_input_event(event)
		await frame(2)
		check(splash.skipping, input_kind + " skips studio splash")
		event.pressed = false
		Input.parse_input_event(event)
		splash._process(.17)
		await frame(2)
		check(main.state == "menu" and main.menu.screen == "title", input_kind + " skip does not activate a title button")
	main.menu._start_blocks()
	check(main.menu.selected_mode == "minecraft" and main.menu.screen == "characters", "Minecraft title route")
	await key(KEY_RIGHT, true)
	await key(KEY_RIGHT, false)
	check(main.menu.selected_character == 6, "Character arrows use display order with Zizi and Mak-Doong centered")
	await key(KEY_ENTER, true)
	await key(KEY_ENTER, false)
	check(main.menu.screen == "tracks", "Enter opens track selection")
	await key(KEY_LEFT, true)
	await key(KEY_LEFT, false)
	check(main.menu.selected_course == 0, "Track arrows choose Desktop Dojo")
	main.menu._difficulty_buttons[2].pressed.emit()
	check(main.preferences.values.difficulty == 4, "Track-screen Hard choice reaches saved preferences")
	await key(KEY_ENTER, true)
	await key(KEY_ENTER, false)
	for i in range(30):
		if main.state == "countdown": break
		await frame()
	check(main.state == "countdown" and main.racer_mode == "minecraft" and main.sim.difficulty == 4, "Minecraft launch carries selected Hard pace into simulation")
	check(main.get_viewport().scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR and main.get_viewport().scaling_3d_scale < 1.0, "Smooth graphics reduce only the 3D race resolution")
	check(main._race_render_scale(1920.0, 0) < main._race_render_scale(1280.0, 0), "Smooth graphics scale down for a larger race window")
	var adapt: Dictionary = main.adapt_start(0.85, 0.5)
	for second in range(3): adapt = main.adapt_step(adapt, 16.7)
	check(is_equal_approx(float(adapt.scale), 0.90), "Three calm seconds sharpen the 3D scale one step")
	adapt = main.adapt_step(adapt, 21.0)
	check(is_equal_approx(float(adapt.scale), 0.85) and is_equal_approx(float(adapt.ceiling), 0.85), "A sharper step that runs long is undone and becomes the ceiling")
	for second in range(8): adapt = main.adapt_step(adapt, 16.7)
	check(is_equal_approx(float(adapt.scale), 0.85), "The learned ceiling stops repeated probing")
	adapt = main.adapt_start(0.85, 0.5)
	adapt = main.adapt_step(adapt, 24.0)
	adapt = main.adapt_step(adapt, 24.0)
	check(is_equal_approx(float(adapt.scale), 0.85) and is_equal_approx(float(adapt.floor), 0.85), "Softening that does not shorten frames is undone and stops")
	for second in range(6): adapt = main.adapt_step(adapt, 24.0)
	check(is_equal_approx(float(adapt.scale), 0.85), "A processor-bound machine keeps its preset sharpness")
	adapt = main.adapt_start(0.6, 0.5)
	adapt = main.adapt_step(adapt, 30.0)
	adapt = main.adapt_step(adapt, 22.0)
	adapt = main.adapt_step(adapt, 20.0)
	check(is_equal_approx(float(adapt.scale), 0.5), "Softening that helps continues, never below the preset minimum")
	check(main.kart_lights.is_empty(), "Block Racers keeps its original lighting")
	check(main.karts.size() == 8 and main.sim.racers.size() == 8, "Eight actual 3D karts and racers")
	main.countdown = .04
	await key(KEY_W, true)
	for i in range(90): await physics_frame
	print("Input drive: state=", main.state, " time=", main.sim.race_time, " speed=", main.sim.racers[0].speed, " distance=", main.sim.racers[0].distance, " lane=", main.sim.racers[0].lane, " gas=", Input.get_action_strength("r_gas"))
	check(main.state == "racing" and main.sim.racers[0].speed > 10, "Gas key accelerates in native input loop")
	await key(KEY_ESCAPE, true)
	await key(KEY_ESCAPE, false)
	check(main.state == "paused", "Escape opens pause overlay")
	var table: Node = main.find_child("ControlsTable", true, false)
	var shown: Array = [] if table == null else table.get_children().map(func(c: Node): return str(c.get("text")))
	check(table != null and "Shift" in shown and "W" in shown and "Stick / D-pad" in shown, "Pause lists the live key bindings and controller buttons")
	var snapshot: Dictionary = main.sim.racers[0].duplicate(true)
	var time: float = main.sim.race_time
	for i in range(15): await physics_frame
	check(main.sim.race_time == time and main.sim.racers[0] == snapshot, "Pause freezes race and every player timer")
	await key(KEY_ESCAPE, true)
	await key(KEY_ESCAPE, false)
	check(main.state == "racing", "Escape resumes")
	await key(KEY_W, false)
	main.sim.racers[0].item = "bubble"
	await key(KEY_E, true)
	await key(KEY_E, false)
	for i in range(2): await physics_frame
	check(main.sim.racers[0].shield > 0 and main.sim.racers[0].item == "", "E uses the held item")
	main.sim.racers[0].item = "paw_parry"
	main.sim._use_item(0)
	main.objects.update_visuals(.016)
	check(main.sim.racers[0].parry > 1.0 and main.objects.parries[0].visible, "Pawfect Parry opens its timing window and gold paw-ring visual")
	main.sim.racers[0].parry = 0.0
	main.objects.update_visuals(.016)
	main.sim.racers[0].item = "purrquake"
	main.sim._use_item(0)
	await physics_frame
	check(main.objects.waves.size() > 0, "Purrquake simulation event creates the 3D expanding ring")
	if not main.objects.waves.is_empty():
		var purr_ring: MeshInstance3D = main.objects.waves[0].rings[0].mesh
		var purr_mesh := purr_ring.mesh as TorusMesh
		check(purr_ring.scale.x >= 4.2 and purr_mesh.inner_radius <= .94, "Purrquake rings start beyond the kart footprint with a gameplay-visible stroke")
	main.sim.racers[0].item = "feather_fan"
	main.sim._use_item(0)
	for item_event in main.sim.drain_events():
		if str(item_event.kind) == "feather_fan": main.objects.launch_feather_fan(int(item_event.from))
	main.objects.update_visuals(.12)
	check(main.objects.tossed_items.size() == 3 and main.objects.tossed_items.all(func(toss: Dictionary) -> bool: return (toss.visual as Node3D).visible), "Feather Fan launches three visible feather arcs before settling into road hazards")
	main.sim.racers[0].item = "treat_trail"
	main.sim._use_item(0)
	for item_event in main.sim.drain_events():
		if str(item_event.kind) == "treat_toss": main.objects.launch_treat_toss(int(item_event.from))
	main.objects.update_visuals(.12)
	check(main.objects.tossed_items.size() == 4 and (main.objects.tossed_items[3].visual as Node3D).visible, "Treat Trail shows its glowing bait snack flying to the off-line pickup spot")
	main.objects.update_visuals(.84)
	main.objects.update_visuals(.016)
	check(main.objects.tossed_items.is_empty() and main.objects.hazard_nodes.size() >= 4 and main.objects.hazard_nodes[0].visible and main.objects.hazard_parts[0].feather.visible and main.objects.hazard_parts[3].treat.visible, "feather and treat throws land cleanly without a duplicate projectile")
	check(main.hud.race_camera == main.camera, "Rival labels use the player's race camera")
	for item in main.sim.ITEMS:
		check(main.hud.item_art.get(item) is Texture2D and main.hud.ACTIONS.has(item), "Item icon and use prompt for " + item)
	for charged in [true, false]:
		main.hud.race_event({"kind":"drift", "super_charge":charged})
		check(main.hud.super_release == charged and main.hud.release_at == main.sim.race_time, "HUD uses the actual drift reward")
	main.hud.race_event({"kind":"lap"})
	check(main.hud.lap_at == main.sim.race_time, "Lap announcement follows race time")
	check(main.hud.visible_hazard_marker_count() == 4, "nearby road traps remain marked on the minimap when karts occlude their 3D models")
	main._pause()
	main._back_to_tracks()
	await frame(3)
	check(main.state == "menu" and main.menu.screen == "tracks" and main.race_root == null, "Choose track cleans up race")
	check(main.get_viewport().scaling_3d_scale == 1.0, "Menu returns to full-resolution 3D previews")
	main._back_to_title()
	main.menu._start_cats()
	check(main.menu.selected_mode == "cats", "Cat route switches back from Minecraft")
	main.menu.selected_course = 2
	main.menu.show_tracks()
	main.menu._launch()
	for i in range(30):
		if main.state == "countdown": break
		await frame()
	check(main.state == "countdown" and main.course == 2 and main.racer_mode == "cats", "Cat Glitch Core launch")
	main.sim.racers[0].distance = main.world.length * 3 - .1
	main.sim.racers[0].speed = 35.0
	main.countdown = -2
	main.state = "racing"
	for i in range(3): await physics_frame
	check(main.state == "results" and main.sim.finished, "Finish line reaches usable results screen")
	await main._start_race(4, 1)
	check(main.state == "countdown" and main.character == 4 and main.course == 1, "Rematch/restart builds a fresh race")
	check(main.sim.race_time == 0 and main.sim.racers[0].item == "", "Restart clears race clock and items")
	main._back_to_title()
	# Cup: three races, points carried by character, champion screen at the end.
	main.menu._start_cats()
	main.menu.show_tracks()
	check(main.menu._stage.get_node_or_null("Cup") != null, "Track Select offers the three-race cup")
	main.menu._launch_cup()
	for i in range(30):
		if main.state == "countdown": break
		await frame()
	check(main.cup_race == 0 and main.course == 0, "Cup starts on the first track")
	check(main.kart_lights.size() == 8, "One light per competing cat")
	var lighting = main.kart_lights[0]
	var driver: Dictionary = main.sim.racers[0].duplicate()
	check(lighting.coat.size() == 3 and not lighting.lamp.shadow_enabled, "Ear and head rim with one shadowless light")
	driver.turbo = 1.0
	lighting.update(driver, 0.0, 0.0, false)
	var energy: float = lighting.lamp.light_energy
	check(energy > 0.0 and lighting.lamp.light_color.b > lighting.lamp.light_color.r, "Boost lights the exhaust blue")
	lighting.update(driver, 0.0, 0.0, true)
	check(lighting.lamp.light_energy < energy, "Reduced motion softens the boost light")
	driver.turbo = 0.0
	lighting.update(driver, 1.65, 0.0, false)
	check(lighting.lamp.light_color.r > lighting.lamp.light_color.b, "Charged drift changes to gold")
	lighting.update(driver, 0.0, 0.0, false)
	check(not lighting.lamp.visible, "Daylight running needs no exhaust light")
	for race in range(3):
		for id in range(8):
			main.sim.racers[id].finish_time = 100.0 + id
		main.sim.finished = true
		main._show_results()
		check(main.state == "results" and int(main.cup_points[main.character]) == 10 * (race + 1), "Cup race %d awards the winner ten points" % (race + 1))
		if race < 2:
			await main._next_cup_race()
			check(main.course == race + 1 and main.state == "countdown", "Cup advances to track %d" % (race + 2))
	var unlock: Label = main.overlay.find_child("Unlocked", true, false)
	check(unlock != null and "Whisker Cup" in unlock.text and "Seaside Cup" in unlock.text and "Trophy Gold" in unlock.text, "First cup win announces both cups and the new paint")
	check(main.preferences.star_total(main.racer_mode) >= 3, "All three cup podiums earn track stars")
	var cup_total := 0
	for points in main.cup_points.values(): cup_total += int(points)
	check(cup_total == 39 * 3 and main._cup_standings()[0] == main.character, "Cup totals every finishing place and ranks the champion first")
	main._back_to_tracks()
	check(main.cup_race == -1, "Leaving the cup returns to single races")
	main._back_to_title()
	# Rebinding: a key moves to its new action, and the action that held it
	# takes the old key, so no key does two jobs. Reset restores defaults.
	main.menu._show_controls()
	main.menu._start_rebind("r_drift")
	await key(KEY_E, true)
	await key(KEY_E, false)
	check(main.menu._main_key("r_drift") == KEY_E and main.menu._main_key("r_item") == KEY_SPACE, "Rebinding swaps a key that was already in use")
	check(main.preferences.values.key_bindings.get("r_drift") == KEY_E, "Rebound keys are kept in settings")
	main.menu._start_rebind("r_left")
	await key(KEY_ESCAPE, true)
	await key(KEY_ESCAPE, false)
	check(main.menu._main_key("r_left") == KEY_A and main.menu.screen == "controls", "Esc cancels a rebind without leaving the screen")
	main.menu._start_rebind("r_gas")
	await key(KEY_UP, true)
	await key(KEY_UP, false)
	var gas_keys: Array = InputMap.action_get_events("r_gas").map(func(e): return e.physical_keycode)
	check(gas_keys == [KEY_UP], "An extra default key is not duplicated when it becomes the main key")
	main.menu.get_node("Stage/ResetKeys").pressed.emit() if main.menu.has_node("Stage/ResetKeys") else main.menu._preference("key_bindings", {})
	check(main.menu._main_key("r_drift") == KEY_SPACE and main.menu._main_key("r_gas") == KEY_W, "Reset keys restores the defaults")
	# Controllers go to the last players first; players one and two have keyboard halves.
	var Main = main.get_script()
	check(Main.pad_slot(0, 1, 1) == 0, "A single player gets the controller")
	check(Main.pad_slot(0, 2, 1) == -1 and Main.pad_slot(1, 2, 1) == 0, "With one pad in two-player, player two takes it")
	check(Main.pad_slot(0, 2, 2) == 0 and Main.pad_slot(1, 2, 2) == 1, "Two pads give each player one")
	check(Main.pad_slot(1, 4, 2) == -1 and Main.pad_slot(2, 4, 2) == 0 and Main.pad_slot(3, 4, 2) == 1, "Players three and four get the pads first")
	check(Main.pad_slot(3, 4, 0) == -1 and Main.pad_slot(3, 4, 4) == 3, "Four pads cover four players")
	main.menu.players = 4
	var picks: Array = main.menu.other_characters()
	check(picks.size() == 3 and main.menu.selected_character not in picks and picks[0] == main.menu.second_character, "Players two to four get distinct racers")
	main.menu.players = 1
	main.menu.show_title()
	main.queue_free()
	await frame(3)
	print("INTEGRATION_TESTS ", checks, " checks; ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
