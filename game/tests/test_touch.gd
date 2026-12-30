extends SceneTree
## Run with --headless --script res://tests/test_touch.gd -- --qa --qa-touch.
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1

func finger(pad: Control, key: String, index: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = pad.get_global_transform_with_canvas() * pad.buttons[key]
	event.pressed = down
	root.push_input(event, true)

func run() -> void:
	if not ("--qa-touch" in OS.get_cmdline_user_args() and "--qa" in OS.get_cmdline_user_args()):
		quit(1)
		return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 12: await process_frame
	main.set_physics_process(false)
	await main._start_race(0, 0)
	var pad: Control = main.hud.touch
	check(pad.automatic and not pad.buttons.has("gas"), "Default touch acceleration")
	finger(pad, "left", 0, true)
	finger(pad, "drift", 1, true)
	finger(pad, "item", 2, true)
	finger(pad, "item", 2, false)
	var controls: Dictionary = main._controls()
	pad.apply(controls)
	check(controls.steer == -1 and controls.drift and controls.item and controls.throttle == 1, "Three simultaneous fingers and short item tap")
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = pad.get_global_transform_with_canvas() * pad.buttons.right
	root.push_input(drag, true)
	controls = main._controls()
	pad.apply(controls)
	check(controls.steer == 1 and controls.drift and not controls.item, "Slide steering without repeating an item or interrupting drift")
	finger(pad, "boost", 2, true)
	controls = main._controls()
	pad.apply(controls)
	check(controls.boost, "Boost press")
	controls = main._controls()
	pad.apply(controls)
	check(not controls.boost, "Holding boost does not consume another charge")
	finger(pad, "brake", 3, true)
	pad.apply(controls)
	check(controls.brake == 1 and controls.throttle == 0, "Braking cuts automatic throttle")
	main._pause()
	check(pad.fingers.is_empty() and not pad.visible, "Pause cancels fingers")
	main._resume()
	check(pad.visible and pad.pending.is_empty(), "Resume has no stuck input")
	main.preferences.values.auto_accelerate = false
	main.trial = true
	await main._start_race(1, 2)
	pad = main.hud.touch
	check(pad.buttons.has("gas") and not pad.buttons.has("item"), "Manual trial layout")
	finger(pad, "gas", 0, true)
	finger(pad, "look", 1, true)
	finger(pad, "reset", 2, true)
	controls = main._controls()
	pad.apply(controls)
	check(controls.throttle == 1 and controls.reset and main._looking_back(0), "Manual gas, look and recover")
	main._back_to_title()
	print("TOUCH QA: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
