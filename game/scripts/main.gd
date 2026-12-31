extends Node
const Sim = preload("res://scripts/race_sim.gd")
const RaceLighting = preload("res://scripts/race_lighting.gd")
const CourseStars = preload("res://scripts/course_stars.gd")
const TouchDrive = preload("res://scripts/touch_drive.gd")
const FinishShow = preload("res://scripts/finish_show.gd")
const Hud = preload("res://scripts/race_hud.gd")
const Objects = preload("res://scripts/race_objects.gd")
const Prefs = preload("res://scripts/preferences.gd")
const Sound = preload("res://scripts/rally_sound.gd")
const Data = preload("res://scripts/rally_data.gd")
const Splash = preload("res://scripts/startup_splash.gd")
const FONT = preload("res://assets/fonts/Kalam-Bold.ttf")

var state := "menu"
var previous_state := "racing"
var preferences := Prefs.new()
var sound: Node
var menu: Control
var ui_layer: CanvasLayer
var hud: Control
var overlay: Control
var race_root: Node3D
var world: Node3D
var camera: Camera3D
var objects: Node3D
var karts: Array[Node3D] = []
var kart_lights: Array[RaceLighting] = []
var sim: RefCounted
var countdown := 3.0
var character := 0
var course := 1
var racer_mode := "cats"
var controller := -1
var _last_count := 4
var _qa := false
var _qa_driver := false
var _qa_drive_elapsed := 0.0
var _qa_frame_times: Array[float] = []
# Split-screen: one camera, follow state and HUD per human racer.
var players := 1
var cameras: Array[Camera3D] = []
var huds: Array[Control] = []
var _views: Array[SubViewport] = []
var _split_layer: CanvasLayer
var _camera_follow: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _camera_aim: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _pad_previous: Array[Dictionary] = [{}, {}, {}, {}]
const FULL_DETAIL_PIXEL_BUDGET := 2560.0 * 1440.0
# Adaptive sharpness. Smooth motion and Balanced start at their preset 3D
# scale. Each second the game sharpens one step if frames have stayed on
# budget, and softens one step if they ran long. It learns a ceiling when a
# sharper step proves too heavy, and a floor when softening does not help
# (the processor, not the resolution, is the limit), so it settles.
const ADAPT_STEP := 0.05
const ADAPT_SLOW_FRAME_MS := 18.7  # 12% past the 60 Hz budget
const ADAPT_CALM_FRAME_MS := 17.5
const ADAPT_CALM_SECONDS := 3
var _adapt := {}
var _adapt_elapsed := 0.0
var _adapt_window: Array[float] = []
var _graphics_window_size := Vector2i.ZERO
# Cup: one race on each track, points per finish. Keyed by character so a
# rival keeps its total across races. Empty when racing a single track.
var cup_points: Dictionary = {}
var cup_race := -1
var cup := 0
# Time trial: a solo run against the saved ghost of your best run.
var trial := false
var _ghost_run := PackedFloat32Array()
var _ghost: Dictionary = {}
var _ghost_kart: Node3D
var _ghost_cursor := 0
var startup_splash: CanvasLayer

func _ready() -> void:
	get_window().title = "Doodle Rally — Cat Racers · 2.0.0"
	_qa = "--qa" in OS.get_cmdline_user_args()
	preferences.enabled = not _qa
	if TouchDrive.enabled(): preferences.values.auto_accelerate = true
	preferences.load_data()
	_setup_input()
	Input.joy_connection_changed.connect(_controller_changed)
	var devices := Input.get_connected_joypads()
	if not devices.is_empty(): controller = devices[0]
	sound = Sound.new()
	add_child(sound)
	sound.set_mix(float(preferences.values.master_volume), float(preferences.values.music_volume), float(preferences.values.effects_volume))
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	menu = load("res://scripts/menu_ui.gd").new()
	ui_layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.set_preferences(preferences.values.duplicate())
	menu.selected_character = preferences.selected_character
	menu.selected_course = preferences.selected_course
	menu.progress = preferences
	menu.selected_mode = preferences.selected_mode
	menu.start_race.connect(_start_single_race)
	menu.start_cup.connect(_start_cup)
	menu.start_trial.connect(_start_trial)
	menu.quit_requested.connect(func(): get_tree().quit())
	menu.settings_changed.connect(_settings_changed)
	if _qa and _arg("--qa-screen") not in ["splash", "startup"]:
		_begin_title()
	else:
		_show_startup()
	if _qa: call_deferred("_qa_run")

func _show_startup() -> void:
	state = "splash"
	menu.hide()
	startup_splash = Splash.new()
	startup_splash.finished.connect(_begin_title)
	add_child(startup_splash)

func _begin_title() -> void:
	startup_splash = null
	state = "menu"
	menu.show()
	menu.show_title()
	sound.play_theme(Sound.MENU_THEME)

const DEFAULT_KEYS := {"r_left": [KEY_A, KEY_LEFT], "r_right": [KEY_D, KEY_RIGHT], "r_gas": [KEY_W, KEY_UP], "r_brake": [KEY_S, KEY_DOWN], "r_drift": [KEY_SPACE], "r_boost": [KEY_SHIFT], "r_item": [KEY_E], "r_reset": [KEY_R], "r_pause": [KEY_ESCAPE], "r_look": [KEY_C]}

func _setup_input() -> void:
	for action in ["r_left", "r_right", "r_gas", "r_brake", "r_drift", "r_boost", "r_item", "r_reset", "r_pause", "r_look"]:
		if not InputMap.has_action(action): InputMap.add_action(action, .18)
	_apply_key_bindings(preferences.values.key_bindings)
	var buttons := {"r_drift": JOY_BUTTON_LEFT_SHOULDER, "r_boost": JOY_BUTTON_RIGHT_SHOULDER, "r_item": JOY_BUTTON_X, "r_pause": JOY_BUTTON_START, "r_reset": JOY_BUTTON_Y, "r_look": JOY_BUTTON_RIGHT_STICK}
	for action in buttons:
		var event := InputEventJoypadButton.new()
		event.button_index = buttons[action]
		InputMap.action_add_event(action, event)
	# Split-screen keyboard halves. Pads are read per device in _controls_for.
	var halves := {
		"p1_left": [KEY_A], "p1_right": [KEY_D], "p1_gas": [KEY_W], "p1_brake": [KEY_S], "p1_drift": [KEY_SPACE],
		"p1_boost": [KEY_Q], "p1_item": [KEY_E], "p1_reset": [KEY_R], "p1_look": [KEY_C],
		"p2_left": [KEY_LEFT], "p2_right": [KEY_RIGHT], "p2_gas": [KEY_UP], "p2_brake": [KEY_DOWN], "p2_drift": [KEY_PERIOD],
		"p2_boost": [KEY_SLASH], "p2_item": [KEY_COMMA], "p2_reset": [KEY_L], "p2_look": [KEY_K]}
	for action in halves:
		if not InputMap.has_action(action): InputMap.add_action(action, .18)
		for code in halves[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code
			InputMap.action_add_event(action, key)
	# MenuUI installs shared D-pad, stick and south/east bindings for native UI controls.

## Rebuilds each action's keyboard keys: the player's chosen main key (or the
## default), then any default extra key (arrows) that no main key has claimed.
static func _apply_key_bindings(bindings: Dictionary) -> void:
	var mains := {}
	for action in DEFAULT_KEYS:
		mains[action] = int(bindings.get(action, DEFAULT_KEYS[action][0]))
	for action in DEFAULT_KEYS:
		for event in InputMap.action_get_events(action):
			if event is InputEventKey: InputMap.action_erase_event(action, event)
		var keys: Array = [mains[action]]
		for extra in DEFAULT_KEYS[action].slice(1):
			if extra not in mains.values(): keys.append(extra)
		for code in keys:
			var key := InputEventKey.new()
			key.physical_keycode = code
			InputMap.action_add_event(action, key)

func _input(event: InputEvent) -> void:
	if state == "splash":
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventJoypadButton and event.pressed):
			startup_splash.skip()
		# Consume releases too: the skip button must never activate the title menu.
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		controller = event.device
		if hud and players == 1:
			hud.using_controller = true
			hud.pad_style = Hud.pad_style_for(controller)
	elif event is InputEventKey:
		if hud and players == 1: hud.using_controller = false
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("r_pause"):
		if state in ["racing", "countdown"]:
			_pause()
			get_viewport().set_input_as_handled()
		elif state == "paused":
			_resume()
			get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not _qa and state in ["racing", "countdown"]:
		_pause("Race paused while the window is in the background.")

func _controller_changed(device: int, connected: bool) -> void:
	if connected and controller < 0: controller = device
	if not connected and device == controller:
		controller = -1
		if state in ["racing", "countdown"]: _pause("Controller disconnected. Reconnect it or use the keyboard.")

func _settings_changed(values: Dictionary) -> void:
	for key in values:
		if preferences.values.has(key): preferences.values[key] = values[key]
	_apply_key_bindings(preferences.values.key_bindings)
	sound.set_mix(float(preferences.values.master_volume), float(preferences.values.music_volume), float(preferences.values.effects_volume))
	preferences.save_data()

func _start_single_race(chosen_character: int, chosen_course: int) -> void:
	trial = false
	cup_race = -1
	cup_points.clear()
	_start_race(chosen_character, chosen_course)

func _start_cup(chosen_character: int, chosen_cup: int = 0) -> void:
	cup = clampi(chosen_cup, 0, Data.CUPS.size() - 1)
	trial = false
	cup_race = 0
	cup_points.clear()
	_start_race(chosen_character, Data.cup_tracks(cup)[0])

func _start_trial(chosen_character: int, chosen_course: int) -> void:
	trial = true
	cup_race = -1
	cup_points.clear()
	_start_race(chosen_character, chosen_course)

func _cup_standings() -> Array:
	var order: Array = cup_points.keys()
	# Ties go to the player, then to roster order, so the table is stable.
	order.sort_custom(func(a: int, b: int) -> bool:
		if int(cup_points[a]) != int(cup_points[b]): return int(cup_points[a]) > int(cup_points[b])
		if a == character or b == character: return a == character
		return a < b)
	return order

func _start_race(chosen_character: int, chosen_course: int) -> void:
	if state == "loading": return
	state = "loading"
	character = clampi(chosen_character, 0, 7)
	course = clampi(chosen_course, 0, Data.TRACK_COUNT - 1)
	racer_mode = "minecraft" if menu.selected_mode == "minecraft" else "cats"
	preferences.selected_character = character
	preferences.selected_course = course
	preferences.selected_mode = racer_mode
	preferences.save_data()
	menu.hide()
	_clear_overlay()
	_show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	_clear_race()
	race_root = Node3D.new()
	race_root.name = "Race"
	add_child(race_root)
	world = load("res://scripts/track_world.gd").new()
	race_root.add_child(world)
	world.build(course, racer_mode)
	players = 1 if trial else clampi(menu.players, 1, 4)
	_build_views()
	_apply_race_graphics()
	world.set_animations_enabled(not bool(preferences.values.reduced_motion))
	sim = Sim.new()
	sim.setup(world, character, int(preferences.values.difficulty), racer_mode, menu.other_characters().slice(0, players - 1) if players > 1 else -1, 0 if trial else 7)
	for r in sim.racers:
		var kart: Node3D = load("res://scripts/kart_visual.gd").new()
		if karts.is_empty(): kart.paint_override = Data.PAINT_COLORS[preferences.active_paint()]
		race_root.add_child(kart)
		kart.build(int(r.character), racer_mode)
		if karts.size() >= players and players == 1: sound.attach_rival_engine(kart)
		if world._studio_enabled() and "--legacy-art=kart" not in OS.get_cmdline_user_args():
			kart_lights.append(RaceLighting.new(kart, Data.THEME[course], kart._paint()))
		karts.append(kart)
	_ghost_run.clear()
	_ghost_cursor = 0
	_ghost = preferences.load_ghost(course, racer_mode) if trial else {}
	if not _ghost.is_empty():
		_ghost_kart = load("res://scripts/kart_visual.gd").new()
		_ghost_kart.name = "Ghost"
		race_root.add_child(_ghost_kart)
		_ghost_kart.reduced_motion = bool(preferences.values.reduced_motion)
		_ghost_kart.build(int(_ghost.character), racer_mode)
		for node in _ghost_kart.find_children("*", "GeometryInstance3D", true, false):
			(node as GeometryInstance3D).transparency = 0.6
			(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	objects = Objects.new()
	race_root.add_child(objects)
	objects.build(world, sim)
	if players == 1:
		camera = _new_camera()
		race_root.add_child(camera)
		camera.make_current()
		cameras = [camera]
		hud = Hud.new()
		if TouchDrive.enabled():
			hud.touch = TouchDrive.new()
			hud.touch.automatic = bool(preferences.values.auto_accelerate)
			hud.touch.trial = trial
		ui_layer.add_child(hud)
		huds = [hud]
	_update_karts(0)
	_update_camera(1, true)
	for h in huds:
		h.cup_tag = "  ·  %s %d/3" % [str(Data.CUPS[cup]).to_upper(), cup_race + 1] if cup_race >= 0 else ""
		var best := preferences.trial_best(course, racer_mode) if trial else preferences.best(course, int(preferences.values.difficulty), racer_mode)
		h.race_camera = cameras[h.player_index]
		h.configure(sim, world, course, best if players == 1 else -1.0)
		h.skill_earned = preferences.stars(course, racer_mode)[1]
		h.pause_requested.connect(_pause)
		h.using_controller = controller >= 0 if players == 1 else _pad_for(int(h.player_index)) >= 0
		h.pad_style = Hud.pad_style_for(controller if players == 1 else _pad_for(int(h.player_index)))
		h.reduced_motion = bool(preferences.values.reduced_motion)
	countdown = 3.25
	_last_count = 4
	for h in huds: h.countdown = countdown
	sound.play_theme(Data.THEME[course])
	await get_tree().process_frame
	_clear_overlay()
	state = "countdown"

func _new_camera() -> Camera3D:
	var cam := Camera3D.new()
	cam.near = .25
	cam.far = 1600
	cam.fov = 64
	return cam

## Split-screen panes (stacked for two players, a 2x2 grid for three or four),
## each a viewport onto the shared race world with its own camera and compact
## HUD. The main view stops drawing 3D so nothing renders twice.
func _build_views() -> void:
	if players == 1: return
	_split_layer = CanvasLayer.new()
	_split_layer.layer = 0
	add_child(_split_layer)
	var box := GridContainer.new()
	box.columns = 1 if players == 2 else 2
	box.add_theme_constant_override("v_separation", 4)
	box.add_theme_constant_override("h_separation", 4)
	_split_layer.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for p in range(players):
		var pane := TextureRect.new()
		pane.name = "PlayerView%d" % (p + 1)
		pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pane.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pane.stretch_mode = TextureRect.STRETCH_SCALE
		pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(pane)
		var view := SubViewport.new()
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.msaa_3d = get_viewport().msaa_3d
		pane.add_child(view)
		var cam := _new_camera()
		view.add_child(cam)
		cam.make_current()
		pane.texture = view.get_texture()
		var pane_hud: Control = Hud.new()
		pane_hud.player_index = p
		pane_hud.compact = true
		pane.add_child(pane_hud)
		_views.append(view)
		cameras.append(cam)
		huds.append(pane_hud)
	if players == 3:
		# The empty fourth cell shows the logo rather than a black hole.
		var filler := ColorRect.new()
		filler.color = Color("161c24")
		filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
		filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(filler)
		var logo := Label.new()
		logo.text = "DOODLE RALLY"
		logo.add_theme_font_override("font", FONT)
		logo.add_theme_font_size_override("font_size", 64)
		logo.add_theme_color_override("font_color", Color("fff6dc"))
		logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		logo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		filler.add_child(logo)
		logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camera = cameras[0]
	hud = huds[0]
	get_viewport().disable_3d = true

func _render_targets() -> Array[Viewport]:
	var targets: Array[Viewport] = []
	if _views.is_empty(): targets.append(get_viewport())
	else: targets.append_array(_views)
	return targets

func _apply_race_graphics() -> void:
	var quality: int = clampi(int(preferences.values.graphics_quality), 0, 2)
	# Forward Mobile supports resolution scaling but has no FSR1 pass.
	var upscale := Viewport.SCALING_3D_MODE_BILINEAR if RenderingServer.get_current_rendering_method() == "mobile" else Viewport.SCALING_3D_MODE_FSR
	_graphics_window_size = get_window().size
	_adapt_elapsed = 0.0
	_adapt_window.clear()
	_adapt = {}
	if not _views.is_empty():
		# Panes render at the window's real pixel size, not the 1440x900 canvas.
		var columns := 1 if players == 2 else 2
		var pane_size := Vector2i(maxi(1, (_graphics_window_size.x - 4 * (columns - 1)) / columns), maxi(1, (_graphics_window_size.y - 4) / 2))
		for view in _views: view.size = pane_size
	if quality == 2:
		# Full detail is native up to a 1440p pixel budget. Beyond that (4K and
		# Retina-scaled windows) it upscales, since native 4K costs four times
		# the shading for little visible gain at race speed.
		var full_scale := minf(1.0, sqrt(FULL_DETAIL_PIXEL_BUDGET / maxf(1.0, float(_graphics_window_size.x) * float(_graphics_window_size.y))))
		for target in _render_targets():
			target.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if full_scale >= 1.0 else upscale
			target.scaling_3d_scale = full_scale
	else:
		var scale := _race_render_scale(float(_graphics_window_size.x), quality)
		for target in _render_targets():
			target.scaling_3d_mode = upscale
			target.scaling_3d_scale = scale
		_adapt = adapt_start(scale, 0.50 if quality == 0 else 0.65)
	for environment_node in world.find_children("*", "WorldEnvironment", true, false):
		var scene_environment := environment_node as WorldEnvironment
		# Split-screen draws the scene twice; drop ambient occlusion to pay for it.
		scene_environment.environment.ssao_enabled = quality > 0 and players == 1 and RenderingServer.get_current_rendering_method() == "forward_plus"
	for light_node in world.find_children("*", "DirectionalLight3D", true, false):
		var light := light_node as DirectionalLight3D
		if light.shadow_enabled:
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality == 2 and players == 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			# Three or four views each render their own shadow maps: keep one
			# short cascade, enough to ground the nearby karts.
			if players >= 3:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				light.directional_shadow_max_distance = 70.0

static func adapt_start(scale: float, minimum: float) -> Dictionary:
	return {"scale": scale, "ceiling": 1.0, "floor": minimum, "calm": 0, "dropped": false, "last_ms": 0.0}

## One decision per second of racing. Pure, so it is covered by tests.
static func adapt_step(state: Dictionary, frame_ms: float) -> Dictionary:
	var next := state.duplicate()
	var scale := float(state.scale)
	if frame_ms > ADAPT_SLOW_FRAME_MS:
		next.calm = 0
		if bool(state.dropped) and frame_ms > float(state.last_ms) * 0.97:
			# The last softening bought nothing: undo it and stop softening.
			next.scale = minf(1.0, scale + ADAPT_STEP)
			next.floor = next.scale
			next.dropped = false
		elif scale - ADAPT_STEP >= float(state.floor) - 0.001:
			next.scale = scale - ADAPT_STEP
			next.ceiling = next.scale
			next.dropped = true
		else:
			next.dropped = false
	else:
		next.dropped = false
		next.calm = int(state.calm) + 1 if frame_ms <= ADAPT_CALM_FRAME_MS else 0
		if int(next.calm) >= ADAPT_CALM_SECONDS and scale + ADAPT_STEP <= float(state.ceiling) + 0.001:
			next.scale = scale + ADAPT_STEP
			next.calm = 0
	next.last_ms = frame_ms
	return next

func _adapt_resolution(dt: float) -> void:
	if _adapt.is_empty(): return
	_adapt_elapsed += dt
	_adapt_window.append(dt * 1000.0)
	if _adapt_elapsed < 1.0: return
	# Judge the second by its 75th-percentile frame: a single hitch is ignored,
	# but a quarter of frames running long counts as slow.
	_adapt_window.sort()
	_adapt = adapt_step(_adapt, _adapt_window[int(_adapt_window.size() * 0.75)])
	for target in _render_targets(): target.scaling_3d_scale = float(_adapt.scale)
	_adapt_elapsed = 0.0
	_adapt_window.clear()

func _race_render_scale(window_width: float, quality: int) -> float:
	var base_scale := (0.75 if Data.THEME[course] == 1 else 0.85) if quality == 0 else 0.90
	var minimum_scale := 0.50 if quality == 0 else 0.65
	return clampf(base_scale * sqrt(1280.0 / maxf(1280.0, window_width)), minimum_scale, base_scale)

func _physics_process(dt: float) -> void:
	if state == "countdown":
		countdown -= dt
		var value := int(ceilf(countdown))
		if value != _last_count:
			_last_count = value
			if value <= 3: sound.event("countdown" if value > 0 else "go")
		if countdown <= 0: state = "racing"
	elif state == "racing":
		countdown = maxf(-2, countdown - dt)
		if players == 1:
			var controls := _controls()
			if hud.touch: hud.touch.apply(controls)
			sim.tick(dt, controls)
		else:
			var others: Array = []
			for p in range(1, players): others.append(_controls_for(p))
			sim.tick(dt, _controls_for(0), others)
		if trial: _record_trial_tick()
		for event in sim.drain_events():
			var kind := str(event.kind)
			if kind == "projectile": objects.launch_fish(int(event.from), int(event.to))
			if kind == "purr_wave": objects.launch_purr_wave(int(event.from))
			if kind == "yarn_toss": objects.launch_yarn_toss(int(event.from), bool(preferences.values.reduced_motion))
			if kind == "feather_fan": objects.launch_feather_fan(int(event.from), bool(preferences.values.reduced_motion))
			if kind == "treat_toss": objects.launch_treat_toss(int(event.from), bool(preferences.values.reduced_motion))
			var who := clampi(int(event.get("player", 0)), 0, huds.size() - 1)
			huds[who].race_event(event)
			if kind == "lap" and str(event.get("text", "")) == "FINAL LAP!" and who == 0: sound.final_lap()
			sound.event(kind)
			var pad := controller if players == 1 else _pad_for(who)
			if pad >= 0 and not bool(preferences.values.reduced_motion) and kind in ["hit", "wall", "boost", "drift"] and not _qa:
				Input.start_joy_vibration(pad, .18, .32, .13)
		if sim.finished: _show_results()
	if state in ["racing", "countdown"]:
		objects.update_visuals(dt, bool(preferences.values.reduced_motion))
		for h in huds: h.countdown = countdown
		sound.update_engine(float(sim.racers[0].speed), true)
		var rival_speeds: Array[float] = []
		for i in range(1, sim.racers.size()): rival_speeds.append(float(sim.racers[i].speed))
		sound.update_rivals(rival_speeds)

func _process(dt: float) -> void:
	if state == "results" and sim != null and not bool(preferences.values.reduced_motion):
		for kart in karts: kart.celebrate(dt)
	if state in ["racing", "countdown"]:
		if get_window().size != _graphics_window_size:
			_apply_race_graphics()
		if state == "racing" and (not _qa or "--qa-adaptive" in OS.get_cmdline_user_args()):
			_adapt_resolution(dt)
		if _qa_driver:
			_qa_drive_elapsed += dt
			if _qa_drive_elapsed > 2.0: _qa_frame_times.append(dt * 1000.0)
		_update_karts(dt, clampf(Engine.get_physics_interpolation_fraction(), 0, 1))
		_update_ghost(clampf(Engine.get_physics_interpolation_fraction(), 0, 1))
		_update_camera(dt)

func _controls() -> Dictionary:
	var steer := Input.get_axis("r_left", "r_right")
	var throttle := Input.get_action_strength("r_gas")
	var brake := Input.get_action_strength("r_brake")
	if controller >= 0:
		var axis := Input.get_joy_axis(controller, JOY_AXIS_LEFT_X)
		if absf(axis) > .16: steer = axis
		if Input.is_joy_button_pressed(controller, JOY_BUTTON_DPAD_LEFT): steer = -1
		if Input.is_joy_button_pressed(controller, JOY_BUTTON_DPAD_RIGHT): steer = 1
		throttle = maxf(throttle, Input.get_joy_axis(controller, JOY_AXIS_TRIGGER_RIGHT))
		brake = maxf(brake, Input.get_joy_axis(controller, JOY_AXIS_TRIGGER_LEFT))
	if bool(preferences.values.auto_accelerate): throttle = 1.0
	var trailer_item := false
	var trailer_boost := false
	if _qa_driver:
		var r: Dictionary = sim.racers[0]
		steer = clampf(-float(r.lane) * .3 - float(r.angle) * 2.0, -1, 1)
		throttle = 1
		if "--qa-trailer" in OS.get_cmdline_user_args():
			# Trailer footage: fire items and boosts on a rhythm so clips show action.
			var tick := int(float(sim.race_time) * 60.0)
			trailer_item = tick % 150 == 40
			trailer_boost = tick % 240 == 100
	if trailer_item or trailer_boost:
		return {"steer": steer, "throttle": throttle, "brake": 0.0, "drift": false, "boost": trailer_boost, "item": trailer_item, "reset": false}
	return {"steer": steer, "throttle": throttle, "brake": brake, "drift": Input.is_action_pressed("r_drift"), "boost": Input.is_action_just_pressed("r_boost"), "item": Input.is_action_just_pressed("r_item"), "reset": Input.is_action_just_pressed("r_reset")}

## Split-screen pad owner. Players one and two also have keyboard halves, so
## pads go to the last players first: with as many pads as players each has
## one; with fewer, players three and four (then two) get them.
func _pad_for(player: int) -> int:
	var pads := Input.get_connected_joypads()
	var slot := pad_slot(player, players, pads.size())
	return pads[slot] if slot >= 0 else -1

## Which connected pad (by order) a player gets, or -1 for keyboard only.
static func pad_slot(player: int, player_count: int, pad_count: int) -> int:
	var first := maxi(0, player_count - pad_count)
	var slot := player - first
	return slot if slot >= 0 and slot < pad_count else -1

func _controls_for(player: int) -> Dictionary:
	var steer := 0.0
	var throttle := 0.0
	var brake := 0.0
	var drift := false
	var held := {"boost": false, "item": false, "reset": false}
	if player < 2:
		var prefix := "p%d_" % (player + 1)
		steer = Input.get_axis(prefix + "left", prefix + "right")
		throttle = Input.get_action_strength(prefix + "gas")
		brake = Input.get_action_strength(prefix + "brake")
		drift = Input.is_action_pressed(prefix + "drift")
		held = {"boost": Input.is_action_pressed(prefix + "boost"), "item": Input.is_action_pressed(prefix + "item"), "reset": Input.is_action_pressed(prefix + "reset")}
	var pad := _pad_for(player)
	if pad >= 0:
		var axis := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		if absf(axis) > .16: steer = axis
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT): steer = -1
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT): steer = 1
		throttle = maxf(throttle, Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT))
		brake = maxf(brake, Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT))
		drift = drift or Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER)
		held.boost = held.boost or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER)
		held.item = held.item or Input.is_joy_button_pressed(pad, JOY_BUTTON_X)
		held.reset = held.reset or Input.is_joy_button_pressed(pad, JOY_BUTTON_Y)
	if bool(preferences.values.auto_accelerate): throttle = 1.0
	if _qa_driver:
		var r: Dictionary = sim.racers[player]
		steer = clampf(-float(r.lane) * .3 - float(r.angle) * 2.0, -1, 1)
		throttle = 1.0
		if "--qa-trailer" in OS.get_cmdline_user_args():
			held.item = int(float(sim.race_time) * 60.0) % 150 == 40 + player * 30
	# Press edges per player, since the shared actions cannot tell pads apart.
	var pressed := {}
	for key in held: pressed[key] = bool(held[key]) and not bool(_pad_previous[player].get(key, false))
	_pad_previous[player] = held
	return {"steer": steer, "throttle": throttle, "brake": brake, "drift": drift, "boost": pressed.boost, "item": pressed.item, "reset": pressed.reset}

func _looking_back(player: int) -> bool:
	if players == 1: return Input.is_action_pressed("r_look") or (hud.touch != null and hud.touch.held("look"))
	var pad := _pad_for(player)
	return (player < 2 and Input.is_action_pressed("p%d_look" % (player + 1))) or (pad >= 0 and Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_STICK))

## One ghost sample per physics tick: distance, lane, heading and hop height.
func _record_trial_tick() -> void:
	var r: Dictionary = sim.racers[0]
	if float(r.finish_time) < 0 and _ghost_run.size() < Prefs.GHOST_MAX_SAMPLES:
		_ghost_run.append_array(PackedFloat32Array([float(r.distance), float(r.lane), float(r.angle), float(r.hop) + float(r.rise)]))
	if _ghost.is_empty(): return
	# Gap = our time now minus the ghost's time when it reached this distance.
	var samples: PackedFloat32Array = _ghost.samples
	var count := samples.size() / 4
	var distance := float(r.distance)
	while _ghost_cursor < count - 1 and samples[_ghost_cursor * 4] < distance: _ghost_cursor += 1
	if samples[_ghost_cursor * 4] >= distance: hud.ghost_delta = float(sim.race_time) - float(_ghost_cursor + 1) / Prefs.GHOST_RATE

func _update_ghost(interpolation: float) -> void:
	if not is_instance_valid(_ghost_kart): return
	var samples: PackedFloat32Array = _ghost.samples
	var count := samples.size() / 4
	var at := float(sim.race_time) * Prefs.GHOST_RATE - 1.0 + interpolation
	var a := clampi(floori(at), 0, count - 1)
	var b := mini(a + 1, count - 1)
	var t := clampf(at - floorf(at), 0, 1)
	_ghost_kart.visible = at < float(count)
	var distance := lerpf(samples[a * 4], samples[b * 4], t)
	var lane := lerpf(samples[a * 4 + 1], samples[b * 4 + 1], t)
	var angle := lerp_angle(samples[a * 4 + 2], samples[b * 4 + 2], t)
	var hop := lerpf(samples[a * 4 + 3], samples[b * 4 + 3], t)
	_ghost_kart.transform = Transform3D(world.frame(distance).rotated(Vector3.UP, -angle), world.sample(distance, lane) + Vector3.UP * hop)
	var speed := (samples[b * 4] - samples[a * 4]) * Prefs.GHOST_RATE
	_ghost_kart.animate(get_process_delta_time(), speed, 0.0, 0.0, false)

func _update_karts(dt: float, interpolation: float = 1.0) -> void:
	for i in range(karts.size()):
		var r: Dictionary = sim.racers[i]
		var distance := lerpf(float(r.get("previous_distance", r.distance)), float(r.distance), interpolation)
		var lane := lerpf(float(r.get("previous_lane", r.lane)), float(r.lane), interpolation)
		var hop := lerpf(float(r.get("previous_hop", r.hop)), float(r.hop)+float(r.rise), interpolation)
		var angle := lerp_angle(float(r.get("previous_angle", r.angle)), float(r.angle), interpolation)
		var base: Basis = world.frame(distance)
		base = base.rotated(Vector3.UP, -angle)
		var origin: Vector3 = world.sample(distance, lane) + Vector3.UP * hop
		if not preferences.values.reduced_motion:
			var pose := Basis.IDENTITY
			if r.on_ramp:
				pose = Basis(Vector3.RIGHT, .30 * sqrt(r.rise/2.1))
			elif r.air_left > 0:
				var progress: float = 1.0-r.air_left/r.air_total
				pose = Basis(Vector3.RIGHT, lerpf(.27,-.17,progress))
				if r.trick:
					# Spin around the centre of the kart instead of swinging the tyres
					# through the deck. Each driver has a distinct takeoff and tilt.
					var spin := smoothstep(r.trick_at,.96,progress)*TAU
					var axis: Vector3 = [Vector3.UP, Vector3.BACK, Vector3(0,.5,1), Vector3(0,1,-.5),
						Vector3(0,.35,-1), Vector3.LEFT, Vector3(0,1,.35), Vector3.DOWN][r.character]
					pose *= Basis(axis.normalized(),spin)
			var pivot := Vector3.UP*1.45
			origin += base * (pivot - pose*pivot)
			base *= pose
			origin.y -= .095*sin(PI*r.land/.32)
		karts[i].transform = Transform3D(base, origin)
		var drift := float(r.drift) if bool(r.drifting) else 0.0
		karts[i].reduced_motion = bool(preferences.values.reduced_motion)
		karts[i].animate(dt, float(r.speed), float(r.steer), drift, float(r.turbo) > 0, hop)
		if i < kart_lights.size():
			kart_lights[i].update(r, drift, dt, karts[i].reduced_motion)
		if is_instance_valid(objects) and i < objects.shields.size():
			objects.shields[i].position = karts[i].global_position + Vector3.UP * 1.7
		# Hits slow the physical kart; do not add a render-only yaw that swings
		# its wheels through another car outside the simulation contact hull.

func _update_camera(dt: float, snap: bool = false) -> void:
	if sim == null or cameras.is_empty(): return
	for p in range(cameras.size()):
		_update_camera_for(p, dt, snap)

func _update_camera_for(p: int, dt: float, snap: bool) -> void:
	var cam := cameras[p]
	var r: Dictionary = sim.racers[p]
	var point: Vector3 = karts[p].global_position if karts.size() > p else r.position
	# Match the camera's tangent to the same interpolated distance used by the
	# kart transforms. This removes a one-physics-tick yaw step at render rates
	# that are not an exact multiple of the 60 Hz simulation.
	var interpolation := clampf(Engine.get_physics_interpolation_fraction(), 0, 1)
	var render_distance := lerpf(float(r.get("previous_distance", r.distance)), float(r.distance), interpolation)
	# A trick rotates around the axle midpoint. Follow the flight path itself,
	# not the rotating model origin, so a roll does not lift the chase camera.
	if r.air_left > 0 and r.trick:
		var lane := lerpf(r.previous_lane,r.lane,interpolation)
		var air := lerpf(r.previous_hop,r.hop,interpolation)
		point = world.sample(render_distance,lane) + Vector3.UP*air
	var direction: Vector3 = world.tangent(render_distance + 5)
	var behind: Vector3 = world.tangent(render_distance - 5)
	var looking_back := _looking_back(p) and state == "racing"
	var distance := 7.7
	var height := 3.6
	if looking_back:
		behind = -direction
		direction = -direction
	# Lift early as a rival approaches the chase corridor, keeping every racer opaque.
	# Broad influence starts well before the near plane could intersect a kart.
	var corridor_center := point - behind * 6.4
	for i in range(karts.size()):
		if i == p: continue
		var relative := karts[i].global_position - corridor_center
		var planar_distance := Vector2(relative.x, relative.z).length()
		var influence := 1.0 - smoothstep(3.0, 9.0, planar_distance)
		height = maxf(height, 3.6 + 2.1 * influence)
	if r.air_left > 0:
		var phase: float = 1.0-r.air_left/r.air_total
		height += .8 * sin(phase*PI)
		distance += 1.15 * sin(phase*PI)
	var desired := point - behind * distance + Vector3.UP * height
	var desired_aim := point + direction * 15 + Vector3.UP * 3.3
	if snap: cam.position = desired
	else:
		cam.position += point - _camera_follow[p]
		cam.position = cam.position.lerp(desired, 1 - exp(-dt * 8.5))
	_camera_follow[p] = point
	# Last-resort near-plane clearance after smoothing. The early lift normally
	# clears this guard already, without a sudden zoom or a camera cut.
	for i in range(karts.size()):
		if i == p: continue
		var relative := cam.position - karts[i].global_position
		if Vector2(relative.x, relative.z).length() < 2.9:
			cam.position.y = maxf(cam.position.y, karts[i].global_position.y + 4.65)
	if snap or _camera_aim[p] == Vector3.ZERO:
		_camera_aim[p] = desired_aim
	else:
		_camera_aim[p] = _camera_aim[p].lerp(desired_aim, 1.0 - exp(-dt * 10.0))
	cam.look_at(_camera_aim[p], Vector3.UP)
	var desired_fov := 69.0 if float(r.turbo) > 0 and not bool(preferences.values.reduced_motion) else 64.0
	cam.fov = lerpf(cam.fov, desired_fov, minf(1, dt * 4))

func _pause(reason: String = "") -> void:
	if state not in ["racing", "countdown"]: return
	previous_state = state
	state = "paused"
	if hud.touch:
		hud.touch.hide()
		hud.touch.clear()
	world.set_animations_enabled(false)
	sound.update_engine(0, true, true)
	sound.stop_rivals()
	var box := _overlay_box("TAKE A PIT STOP", "Your race is right here when you're ready." if reason.is_empty() else reason)
	if players == 1:
		var goal: Array = Data.CHALLENGES[course]
		var tip: String = "Three-lap target   " + Data.target_label(course) if trial else Data.SKILL_TIPS[goal[0]]
		_add_label(box, tip, 18, Color("75e4ee"))
	_add_button(box, "Resume race", _resume, true)
	_add_button(box, "Restart race", func(): _start_race(character, course))
	_add_button(box, "Choose track", _back_to_tracks)
	_add_button(box, "Intro menu", _back_to_title)
	if hud.touch:
		_add_label(box, "Hold the arrows to steer. Hold DRIFT through a turn, then release.\nTap BOOST or ITEM. Hold LOOK to check behind you.", 25, Color("fff4d8"))
	else:
		_add_controls_table(box)

## Every action against every player's keys (live bindings) and the controller.
func _add_controls_table(box: VBoxContainer) -> void:
	var pad: Array = {"xbox": ["RT", "LT", "LB", "RB", "X", "R3", "Y"], "playstation": ["R2", "L2", "L1", "R1", "□", "R3", "△"], "nintendo": ["ZR", "ZL", "L", "R", "Y", "RS", "X"]}.get(hud.pad_style if hud else "xbox", [])
	var rows := [["Gas", "gas"], ["Brake", "brake"], ["Steer", ""], ["Drift", "drift"], ["Boost", "boost"], ["Item", "item"], ["Look back", "look"], ["Recover", "reset"]]
	var prefixes: Array = ["r_"] if players == 1 else ["p1_", "p2_"]
	var grid := GridContainer.new()
	grid.name = "ControlsTable"
	grid.columns = prefixes.size() + 2
	grid.add_theme_constant_override("h_separation", 48)
	grid.add_theme_constant_override("v_separation", 2)
	var holder := CenterContainer.new()
	holder.add_child(grid)
	box.add_child(holder)
	var heads: Array = ["", "Keyboard"] if players == 1 else ["", "Player 1", "Player 2"]
	heads.append("Controller" if players <= 2 else "Controller · P3 & P4")
	for head in heads: _add_label(grid, head, 20, Color("ffd76a"))
	for i in rows.size():
		_add_label(grid, rows[i][0], 20, Color("d8dac8")).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		for prefix in prefixes:
			var keys := "%s %s" % [_key_label(prefix + "left"), _key_label(prefix + "right")] if rows[i][1] == "" else _key_label(prefix + rows[i][1])
			_add_label(grid, keys, 20, Color("fff4d8"))
		var stick := "Stick / D-pad"
		_add_label(grid, stick if rows[i][1] == "" else str(pad[[0, 1, -1, 2, 3, 4, 5, 6][i]]), 20, Color("fff4d8"))
	if players >= 3:
		_add_label(box, "Controllers go to the last players first, so players 3 and 4 need one each.", 15, Color("b9c0b8"))

func _key_label(action: String) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: int = event.physical_keycode
			return {KEY_SHIFT: "Shift", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_SPACE: "Space", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_COMMA: ","}.get(code, OS.get_keycode_string(code))
	return "—"

func _resume() -> void:
	if state != "paused": return
	_clear_overlay()
	state = previous_state
	if hud.touch: hud.touch.show()
	world.set_animations_enabled(not bool(preferences.values.reduced_motion))
	sound.update_engine(float(sim.racers[0].speed), true, false)
	if hud: hud.pause_button.release_focus()

# Take the snapshot before updating the save. A single podium can open
# several cups and award a paint at the same time.
func _rewards() -> PackedStringArray:
	var rewards := PackedStringArray()
	for index in Data.CUPS.size():
		if preferences.cup_unlocked(index, racer_mode): rewards.append(Data.CUPS[index])
	for index in range(1, Data.PAINTS.size()):
		if preferences.paint_unlocked(index): rewards.append(Data.PAINTS[index])
	return rewards

func _race_report(box: VBoxContainer, prior: PackedStringArray, old_stars: int) -> void:
	var rewards := PackedStringArray()
	for reward in _rewards():
		if reward not in prior: rewards.append(reward)
	if players == 1:
		var earned := preferences.stars(course, racer_mode)
		var stars := CourseStars.new(course, earned, true)
		stars.name = "CourseStars"
		box.add_child(stars)
		var total := preferences.star_total(racer_mode)
		var summary := "TRACK STARS    %d / 45" % total
		if total > old_stars: summary += "    (+%d)" % (total - old_stars)
		if trial:
			var gap := float(sim.racers[0].finish_time) - float(Data.TRIAL_TARGET[course])
			summary += "      •      %.2f s %s target" % [absf(gap), "over" if gap > 0 else "under"]
		else:
			var goal: Array = Data.CHALLENGES[course]
			var achieved: int = sim.racers[0].skills[goal[0]]
			summary += "      •      %d / %s this race" % [achieved, Data.skill_label(course)]
		_add_label(box, summary, 20, Color("95dbff"))
	if not rewards.is_empty():
		var unlocked := _add_label(box, "UNLOCKED     " + "   •   ".join(rewards), 23, Color("7fe8a0"))
		unlocked.name = "Unlocked"
		unlocked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not preferences.last_error.is_empty():
		_add_label(box, preferences.last_error, 18, Color("ffa493"))

func _show_trial_results(prior: PackedStringArray, old_stars: int) -> void:
	var r: Dictionary = sim.racers[0]
	var seconds := float(r.finish_time)
	var previous := preferences.trial_best(course, racer_mode)
	var record := preferences.record_trial(course, seconds, character, _ghost_run, racer_mode)
	var box := _overlay_box("NEW TRIAL RECORD!" if record else "TIME TRIAL", "%s  ·  %s" % [Data.COURSES[course], Data.time_string(seconds)], 660)
	var laps := HBoxContainer.new()
	laps.alignment = BoxContainer.ALIGNMENT_CENTER
	laps.add_theme_constant_override("separation", 20)
	box.add_child(laps)
	for i in r.splits.size():
		var time: float = r.splits[i]
		var best := is_equal_approx(time, float(r.best_lap))
		_add_label(laps, "LAP %d%s\n%s" % [i + 1, "  ·  BEST" if best else "", Data.time_string(time)], 25, Color("ffdc64") if best else Color("efe6cf"))
	_race_report(box, prior, old_stars)
	if record:
		if preferences.last_error.is_empty():
			_add_label(box, "Ghost saved. Race it next time." if previous < 0 else "%.2f s faster. Your new ghost is saved." % (previous - seconds), 22, Color("7fe8a0"))
	else:
		_add_label(box, "Record  %s   ·   %.2f s off the pace" % [Data.time_string(previous), seconds - previous], 22, Color("ffdc64"))
	_add_button(box, "Try again", func(): _start_race(character, course), true)
	_add_button(box, "Choose track", _back_to_tracks)
	_add_button(box, "Intro menu", _back_to_title)

func _show_results() -> void:
	state = "results"
	for h in huds: h.hide()
	for i in karts.size():
		karts[i].finish_place = sim.player_place(i)
	sound.update_engine(0, false)
	sound.stop_rivals()
	var prior := _rewards()
	var old_stars := preferences.star_total(racer_mode)
	if trial:
		_show_trial_results(prior, old_stars)
		FinishShow.new().reveal(overlay, "FINISH!", preferences.values.reduced_motion)
		return
	var seconds := float(sim.racers[0].finish_time)
	var difficulty := int(preferences.values.difficulty)
	var rank: int = sim.player_place()
	# Records and medals are single-player; split-screen races are for fun.
	var record: bool = players == 1 and preferences.record(course, difficulty, seconds, racer_mode)
	if players == 1:
		preferences.record_place(course, difficulty, rank, racer_mode)
		var skill: String = Data.CHALLENGES[course][0]
		preferences.record_skill(course, int(sim.racers[0].skills[skill]), racer_mode)
	var title_text := "PAWS ON THE PODIUM!" if rank <= 3 else "WHAT A RIDE!"
	if racer_mode == "minecraft": title_text = "A BLOCKBUSTER FINISH!" if rank <= 3 else "NICE RACING, BUILDER!"
	var subtitle := "%s  ·  %s  ·  %s" % [Data.COURSES[course], Data.ordinal(rank).to_upper(), Data.time_string(seconds)]
	if players >= 2:
		var winner := 0
		for h in range(1, players):
			if sim.player_place(h) < sim.player_place(winner): winner = h
		title_text = "PLAYER %d TAKES IT!" % (winner + 1)
		subtitle = "%s  ·  P%d  ·  %s  ·  %s" % [Data.COURSES[course], winner + 1, Data.ordinal(sim.player_place(winner)).to_upper(), Data.time_string(sim.racers[winner].finish_time)]
	var in_cup := cup_race >= 0
	var cup_done := in_cup and cup_race >= 2
	if in_cup:
		for i in range(8):
			var racer_character := int(sim.racers[sim.standings()[i]].character)
			cup_points[racer_character] = int(cup_points.get(racer_character, 0)) + Data.CUP_POINTS[i]
		var cup_place: int = _cup_standings().find(character) + 1
		for h in range(1, players): cup_place = mini(cup_place, _cup_standings().find(int(sim.racers[h].character)) + 1)
		subtitle = "%s RACE %d OF 3  ·  %s" % [str(Data.CUPS[cup]).to_upper(), cup_race + 1, subtitle]
		if cup_done:
			title_text = "CUP CHAMPION!" if cup_place == 1 else "CUP COMPLETE · %s PLACE" % Data.ordinal(cup_place).to_upper()
			preferences.record_trophy(cup, difficulty, cup_place, racer_mode)
	if record: subtitle += "    •    PERSONAL BEST"
	var box := _overlay_box(title_text, subtitle, 800)
	_race_report(box, prior, old_stars)
	_results_podium(box)
	FinishShow.new().reveal(overlay, "FINISH!    " + Data.ordinal(rank).to_upper() if players == 1 else "FINISH!", preferences.values.reduced_motion)
	if in_cup:
		var table: Array = _cup_standings()
		var lines: PackedStringArray = []
		for i in table.size():
			var who: int = table[i]
			var who_name: String = Data.BLOCK_NAMES[who] if racer_mode == "minecraft" else Data.NAMES[who]
			var tag := ""
			for h in range(int(sim.humans)):
				if who == int(sim.racers[h].character): tag = "You · " if players == 1 else "P%d · " % (h + 1)
			lines.append("%d. %s%s  %d" % [i + 1, tag, who_name, int(cup_points[who])])
		var score := _add_label(box, "FINAL CUP POINTS" if cup_done else "CUP POINTS", 19, Color("ffdc64"))
		score.name = "CupPoints"
		var grid := GridContainer.new()
		grid.columns = 4
		box.add_child(grid)
		for line in lines:
			var cell := _add_label(grid, line, 18, Color("ffdc64") if "·" in line else Color("e2e6f3"))
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if cup_done:
			_add_button(box, "Race this cup again", func(): _start_cup(character, cup), true)
		else:
			_add_button(box, "Next race · %s" % Data.COURSES[Data.cup_tracks(cup)[cup_race + 1]], _next_cup_race, true)
	else:
		_add_button(box, "Race again", func(): _start_race(character, course), true)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	for button in [_add_button(actions, "Choose track", _back_to_tracks), _add_button(actions, "Intro menu", _back_to_title)]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

## Top three on a podium with portraits; everyone else in a compact list.
func _results_podium(box: VBoxContainer) -> void:
	var order: Array = sim.standings()
	var winner_time := float(sim.racers[order[0]].finish_time)
	var podium := HBoxContainer.new()
	podium.alignment = BoxContainer.ALIGNMENT_CENTER
	podium.add_theme_constant_override("separation", 14)
	box.add_child(podium)
	for place in [2, 1, 3]:
		var step := _result_card(order[place - 1], place, winner_time, true)
		step.size_flags_vertical = Control.SIZE_SHRINK_END  # the winner stands tallest
		podium.add_child(step)
		if not preferences.values.reduced_motion:
			step.modulate.a = 0
			var tween := step.create_tween()
			tween.tween_interval(.76 + .10*(3-place))
			tween.tween_property(step, "modulate:a", 1.0, .2)
			tween.parallel().tween_property(step, "scale", Vector2.ONE, .33).from(Vector2(.88,.88)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var rest := GridContainer.new()
	rest.columns = 2
	rest.add_theme_constant_override("h_separation", 8)
	rest.add_theme_constant_override("v_separation", 4)
	box.add_child(rest)
	for place in range(4, 9):
		var card := _result_card(order[place - 1], place, winner_time, false)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rest.add_child(card)

func _result_card(id: int, place: int, winner_time: float, on_podium: bool) -> Control:
	var r: Dictionary = sim.racers[id]
	var human := id < int(sim.humans)
	var medal: Color = [Color("ffd34d"), Color("d9e2ea"), Color("e09a5a")][place - 1] if place <= 3 else Color("6d7b80")
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("3d3541") if human else Color("1d2944")
	style.border_color = Color("ffdc64") if human else (medal if on_podium else Color(1, 1, 1, 0.08))
	style.set_border_width_all(3 if human or on_podium else 1)
	style.set_corner_radius_all(14 if on_podium else 9)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8 if on_podium else 3
	style.content_margin_bottom = 8 if on_podium else 3
	panel.add_theme_stylebox_override("panel", style)
	var name_text: String = Data.BLOCK_NAMES[int(r.character)] if racer_mode == "minecraft" else Data.NAMES[int(r.character)]
	if human: name_text = ("You · " if players == 1 else "P%d · " % (id + 1)) + name_text
	var finish := float(r.finish_time)
	# Standings freeze with the last human. Show the actual remaining gap for
	# rivals who have not crossed the line, without inventing a finish time.
	var time_text := "%d m left" % maxi(1, ceili(float(sim.track_length) * Sim.LAPS - float(r.distance)))
	if finish >= 0: time_text = Data.time_string(finish) if place == 1 else "+%.2f s" % (finish - winner_time)
	var portraits: Array = []
	if hud != null: portraits = hud.block_portraits if racer_mode == "minecraft" else hud.cat_portraits
	var face: Texture2D = portraits[int(r.character)] if portraits.size() > int(r.character) else null
	var text_color := Color("ffe9a6") if human else Color("eee9dc")
	if on_podium:
		panel.custom_minimum_size = Vector2(196, 0)
		var column := VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 2)
		panel.add_child(column)
		var award := _add_label(column, Data.ordinal(place).to_upper(), 30 if place == 1 else 24, medal)
		award.add_theme_constant_override("outline_size", 4)
		if place == 1:
			style.shadow_color = Color("ffca394a")
			style.shadow_size = 9
			style.bg_color = Color("493928")
		if face != null:
			var picture := TextureRect.new()
			picture.texture = face
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			picture.custom_minimum_size = Vector2.ONE * (92 if place == 1 else 72)
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			column.add_child(picture)
		_add_label(column, name_text, 22, text_color)
		_add_label(column, time_text, 19, medal if finish >= 0 else Color("9aa7aa"))
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		panel.add_child(row)
		var number := _add_label(row, "%d" % place, 20, medal)
		number.custom_minimum_size.x = 30
		if face != null:
			var picture := TextureRect.new()
			picture.texture = face
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			picture.custom_minimum_size = Vector2(30, 30)
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(picture)
		var who := _add_label(row, name_text, 20, text_color)
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var time := _add_label(row, time_text, 19, Color("c9d2d2") if finish >= 0 else Color("8a979a"))
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return panel

func _next_cup_race() -> void:
	cup_race += 1
	await _start_race(character, Data.cup_tracks(cup)[cup_race])

func _back_to_tracks() -> void:
	trial = false
	cup_race = -1
	_clear_overlay()
	_clear_race()
	state = "menu"
	menu.show()
	menu.show_tracks()
	sound.play_theme(Sound.MENU_THEME)

func _back_to_title() -> void:
	trial = false
	cup_race = -1
	_clear_overlay()
	_clear_race()
	state = "menu"
	menu.show()
	menu.show_title()
	sound.play_theme(Sound.MENU_THEME)

func _clear_race() -> void:
	_graphics_window_size = Vector2i.ZERO
	_adapt = {}
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	sound.update_engine(0, false)
	sound.clear_rivals()
	for h in huds:
		if is_instance_valid(h) and h.get_parent() == ui_layer:
			ui_layer.remove_child(h)
			h.queue_free()
	huds.clear()
	hud = null
	if is_instance_valid(_split_layer):
		remove_child(_split_layer)
		_split_layer.queue_free()
	_split_layer = null
	_views.clear()
	cameras.clear()
	get_viewport().disable_3d = false
	if is_instance_valid(race_root):
		remove_child(race_root)
		race_root.queue_free()
	race_root = null
	world = null
	camera = null
	_camera_follow = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	_camera_aim = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	_pad_previous = [{}, {}, {}, {}]
	kart_lights.clear()
	karts.clear()
	_ghost_kart = null
	_ghost = {}
	sim = null

func _clear_overlay() -> void:
	if is_instance_valid(overlay):
		overlay.get_parent().remove_child(overlay)
		overlay.queue_free()
	overlay = null

func _show_loading() -> void:
	_overlay_box("WARMING UP THE KARTS…", "%s  ·  %s" % [Data.COURSES[course], "Block Racers" if racer_mode == "minecraft" else "Cat Racers"], 630)

func _overlay_box(title_text: String, subtitle: String, width: float = 660) -> VBoxContainer:
	_clear_overlay()
	overlay = Control.new()
	ui_layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(.016, .025, .04, .74)
	overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("121a30")
	style.border_color = Color("ffcf54")
	style.set_border_width_all(3)
	style.set_corner_radius_all(22)
	style.content_margin_left = 35
	style.content_margin_right = 35
	style.content_margin_top = 26
	style.content_margin_bottom = 24
	style.shadow_color = Color(0, 0, 0, .35)
	style.shadow_size = 18
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	panel.add_child(box)
	_add_label(box, title_text, 38, Color("ffdc67"))
	_add_label(box, subtitle, 21, Color("efe6cf"))
	return box

func _add_label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", Hud.RACE_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _add_button(parent: Control, text: String, action: Callable, selected: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 49
	button.add_theme_font_override("font", Hud.RACE_FONT)
	button.add_theme_font_size_override("font_size", 25)
	for key in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("edbc55") if key in ["focus", "pressed"] else Color("27334c")
		style.border_color = Color("fff0b4") if key != "normal" else Color("526480")
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		button.add_theme_stylebox_override(key, style)
	button.add_theme_color_override("font_color", Color("fff4d8"))
	button.add_theme_color_override("font_hover_color", Color("fff4d8"))
	button.mouse_entered.connect(button.grab_focus)
	button.add_theme_color_override("font_focus_color", Color("29232b"))
	button.pressed.connect(action)
	parent.add_child(button)
	if selected:
		(func():
			if is_instance_valid(button) and button.is_inside_tree(): button.grab_focus()).call_deferred()
	return button

func _arg(name: String, fallback: String = "") -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(name + "="): return arg.substr(name.length() + 1)
	return fallback

func _qa_run() -> void:
	var screen := _arg("--qa-screen", "title")
	if screen == "startup":
		while state == "splash": await get_tree().process_frame
	menu.selected_mode = _arg("--qa-mode", "cats")
	menu.selected_course = clampi(int(_arg("--qa-course", "1")), 0, Data.TRACK_COUNT - 1)
	cup = menu.selected_course / 3
	menu.selected_character = clampi(int(_arg("--qa-character", "0")), 0, 7)
	menu.players = clampi(int(_arg("--qa-players", "1")), 1, 4)
	menu.second_character = 1 if menu.selected_character != 1 else 2
	trial = "--qa-trial" in OS.get_cmdline_user_args()
	if screen in ["race", "drive"] and not _arg("--qa-cup").is_empty(): cup_race = clampi(int(_arg("--qa-cup")), 0, 2)
	preferences.values.difficulty = clampi(int(_arg("--qa-difficulty", "2")),2,4)
	menu.preferences.difficulty = preferences.values.difficulty
	if screen == "splash":
		startup_splash.set_process(false)
		startup_splash._process(.8)
	elif screen == "characters": menu.show_characters()
	elif screen == "tracks": menu.show_tracks()
	elif screen == "settings": menu.show_settings()
	elif screen == "controls": menu._show_controls()
	elif screen == "garage": menu._show_garage()
	elif screen in ["race", "pause", "results", "drive"]:
		await _start_race(menu.selected_character, menu.selected_course)
		countdown = -2
		state = "racing"
		var distance := float(_arg("--qa-distance", "65"))
		for i in range(sim.racers.size()):
			var r: Dictionary = sim.racers[i]
			r.distance = distance + ([0, 16, 25, 8, 11, 39, 32, -14][i] as float)
			r.lane = [-1.0, 3.5, -3.0, -5.4, 5.4, 0.0, 4.0, 2.0][i]
			r.speed = 35.0
			r.turbo = 1.2 if i == 0 else 0.0
		sim.race_time = 48.27
		var qa_item := _arg("--qa-item")
		sim.racers[0].item = qa_item if not qa_item.is_empty() else "fish"
		sim._update_transforms()
		sim.snap_interpolation()
		_update_karts(.016)
		_update_camera(1, true)
		_qa_driver = true
		if not qa_item.is_empty():
			sim._use_item(0)
			for item_event in sim.drain_events():
				var kind := str(item_event.kind)
				if kind == "purr_wave": objects.launch_purr_wave(int(item_event.from))
				if kind == "yarn_toss": objects.launch_yarn_toss(int(item_event.from), bool(preferences.values.reduced_motion))
				if kind == "feather_fan": objects.launch_feather_fan(int(item_event.from), bool(preferences.values.reduced_motion))
				if kind == "treat_toss": objects.launch_treat_toss(int(item_event.from), bool(preferences.values.reduced_motion))
				if item_event.has("text"): hud.announce(str(item_event.text))
				sound.event(kind)
			# Freeze item QA captures after the new throws have landed, so the
			# release screenshots prove both the projectile arc and final hazard.
			var item_capture_time := .22
			if qa_item in ["feather_fan", "treat_trail"]: item_capture_time = .84
			elif qa_item == "purrquake": item_capture_time = .72
			objects.update_visuals(item_capture_time, bool(preferences.values.reduced_motion))
			objects.update_visuals(.016, bool(preferences.values.reduced_motion))
			print("QA_ITEM item=", qa_item, " hazards=", sim.hazards.size(), " waves=", objects.waves.size())
			for hazard_index in range(sim.hazards.size()):
				var marker_node: Node3D = objects.hazard_nodes[hazard_index]
				var hazard_id := int(sim.hazards[hazard_index].get("id", -1))
				for toss in objects.tossed_items:
					if int(toss.id) == hazard_id: marker_node = toss.visual
				print("QA_ITEM_MARK index=", hazard_index, " kind=", sim.hazards[hazard_index].get("kind", "yarn"), " visible=", marker_node.visible, " screen=", camera.unproject_position(marker_node.global_position))
				var item_kind := str(sim.hazards[hazard_index].get("kind", "yarn"))
				var variant_node := objects.hazard_parts[hazard_index][item_kind] as Node3D
				var visible_meshes := 0
				for child in variant_node.get_children():
					if child is GeometryInstance3D and child.visible: visible_meshes += 1
				print("QA_ITEM_PART index=", hazard_index, " kind=", item_kind, " visible=", variant_node.visible, " meshes=", visible_meshes, " screen=", camera.unproject_position(variant_node.global_position))
			print("QA_ITEM_MAP markers=", hud.visible_hazard_marker_count())
			if qa_item == "paw_parry" and not objects.parries.is_empty():
				print("QA_ITEM_PARRY visible=", objects.parries[0].visible, " screen=", camera.unproject_position(objects.parries[0].global_position))
			if qa_item == "purrquake" and not objects.waves.is_empty():
				var purr_ring: MeshInstance3D = objects.waves[0].rings[0].mesh
				print("QA_ITEM_WAVE visible=", purr_ring.visible, " screen=", camera.unproject_position(purr_ring.global_position))
		if screen == "pause": _pause()
		if screen == "results":
			sim.racers[0].finish_time = 108.42
			sim.racers[0].distance = float(world.length) * 3
			for i in [1, 2, 3]:  # a few rivals over the line too, so the podium shows gaps
				sim.racers[i].finish_time = 108.42 + i * 1.73
				sim.racers[i].distance = float(world.length) * 3 - i
			if not _arg("--qa-cup").is_empty(): cup_race = clampi(int(_arg("--qa-cup")), 0, 2)
			_show_results()
			await get_tree().create_timer(1.45).timeout
		if screen == "drive":
			for i in range(720): await get_tree().physics_frame
			print("QA_DRIVE distance=", sim.racers[0].distance, " speed=", sim.racers[0].speed, " fps=", Engine.get_frames_per_second())
			print("QA_ADAPT ", _adapt)
			if not _qa_frame_times.is_empty():
				_qa_frame_times.sort()
				print("QA_FRAME_TIMES samples=", _qa_frame_times.size(), " median_ms=", _qa_frame_times[_qa_frame_times.size() / 2], " p95_ms=", _qa_frame_times[int(_qa_frame_times.size() * .95)])
	for i in range(18): await get_tree().process_frame
	print("QA_RENDER draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " triangles=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if screen == "characters" and not _arg("--qa-spin-phase").is_empty():
		# Set the requested phase after the wait so a frame-15 capture cannot
		# advance across the six-second wrap before the screenshot is taken.
		await get_tree().process_frame
		menu._lineup._spin_elapsed = fposmod(float(_arg("--qa-spin-phase")), 6.0)
		menu._lineup._sync_turntable_selection()
		print("QA_SPIN phase=", menu._lineup._spin_elapsed, " frame=", menu._lineup._turntable_frame_index)
	if screen == "garage" and not _arg("--qa-garage-phase").is_empty():
		var core_sprite: Node = menu._stage.find_child("CoreSpriteAnimator", true, false)
		if core_sprite != null:
			core_sprite.get_parent()._process(float(_arg("--qa-garage-phase")))
			core_sprite._process(0.1)
			print("QA_GARAGE state=", core_sprite.motion_state)
			await get_tree().process_frame
	if "--qa-no-hud" in OS.get_cmdline_user_args():
		for h in huds: h.visible = false
		await get_tree().process_frame
	var filename := _arg("--qa-output")
	if not filename.is_empty() and DisplayServer.get_name() != "headless":
		# An inactive macOS test window may suspend automatic draws. Request
		# the capture frame explicitly rather than awaiting a signal forever.
		RenderingServer.force_draw(false)
		var result := get_viewport().get_texture().get_image().save_png(filename)
		print("QA_SCREENSHOT ", filename, " result=", result)
	print("QA_STATE ", state, " screen=", screen, " mode=", menu.selected_mode, " character=", menu.selected_character, " difficulty=", int(preferences.values.difficulty))
	if "--qa-quit" in OS.get_cmdline_user_args(): get_tree().quit()
