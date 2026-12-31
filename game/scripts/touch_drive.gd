extends Control
## Landscape controls. A finger owns its button until release. Steering can slide
## between directions while the other thumb holds a drift or activates a boost.
const Sim = preload("res://scripts/race_sim.gd")
const FONT = preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const INK := Color("10152bea")
const GOLD := Color("ffda42")
const ICE := Color("51edff")
var fingers := {}
var pending := {}
var buttons := {}
var automatic := true
var trial := false
var hud: Control

static func enabled() -> bool:
	return OS.has_feature("ios") or ("--qa" in OS.get_cmdline_user_args() and "--qa-touch" in OS.get_cmdline_user_args())

func _ready() -> void:
	hud = get_parent()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(layout)
	layout()

func layout() -> void:
	clear()
	buttons.clear()
	var bottom := size.y - 122.0
	buttons.left = Vector2(115, bottom)
	buttons.right = Vector2(286, bottom)
	buttons.brake = Vector2(115, bottom - 166)
	buttons.look = Vector2(286, bottom - 166)
	buttons.drift = Vector2(size.x - 119, bottom)
	buttons.boost = Vector2(size.x - 119, bottom - 166)
	if not trial: buttons.item = Vector2(size.x - 290, bottom - 166)
	if not automatic: buttons.gas = Vector2(size.x - 290, bottom)
	buttons.reset = Vector2(size.x * .5 + 161, 68)

func clear() -> void:
	fingers.clear()
	pending.clear()

func _hit(at: Vector2) -> String:
	for key in buttons:
		if at.distance_to(buttons[key]) <= (58 if key == "reset" else 83): return key
	return ""

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventScreenTouch:
		fingers.erase(event.index)
		if event.pressed and not event.canceled:
			var key := _hit(_local_point(event.position))
			if not key.is_empty():
				fingers[event.index] = key
				if key in ["boost", "item", "reset"] or (key == "drift" and hud.sim.racers[0].air_left > 0): pending[key] = true
	elif event is InputEventScreenDrag and fingers.get(event.index, "") in ["left", "right", "neutral"]:
		var target := _hit(_local_point(event.position))
		fingers[event.index] = target if target in ["left", "right"] else "neutral"

func _local_point(at: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * at

func held(action: String) -> bool:
	return action in fingers.values()

func apply(controls: Dictionary) -> void:
	if held("left") or held("right"): controls.steer = float(held("right")) - float(held("left"))
	if held("gas"): controls.throttle = 1.0
	if held("brake"):
		controls.brake = 1.0
		controls.throttle = 0.0
	if held("drift"): controls.drift = true
	for key in pending: controls[key] = true
	pending.clear()

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not hud.sim: return
	var driver: Dictionary = hud.sim.racers[0]
	for key in buttons:
		if key == "item": continue  # Drawn by the parent with the item artwork.
		var at: Vector2 = buttons[key]
		var down := held(key)
		var color := GOLD if key in ["drift", "item", "gas"] else ICE
		var radius := 49.0 if key == "reset" else 72.0
		draw_circle(at, radius, color if down else INK, true, -1, true)
		draw_arc(at, radius, 0, TAU, 64, color, 4, true)
		var ink := INK if down else Color.WHITE
		if key == "left" or key == "right":
			var side := 1 if key == "right" else -1
			draw_polyline(PackedVector2Array([at+Vector2(-14*side,-30), at+Vector2(17*side,0), at+Vector2(-14*side,30)]), ink, 13, true)
		else:
			var caption: String = key.to_upper()
			if key == "drift" and driver.air_left > 0:
				caption = "TRICK"
			elif key == "drift" and driver.drifting:
				if driver.drift >= Sim.MINI_CHARGE: caption = "RELEASE"
				draw_arc(at, radius-8, -PI/2, TAU*clampf(float(driver.drift)/Sim.SUPER_CHARGE,0,1)-PI/2,64,INK,6,true)
			draw_string(FONT, at+Vector2(-74,11), caption, HORIZONTAL_ALIGNMENT_CENTER, 148, 25 if key == "reset" else 33, ink)
		if key == "boost":
			draw_arc(at, radius-8, -PI/2, TAU*clampf(float(driver.boost)/100,0,1)-PI/2, 64, GOLD, 7, true)
