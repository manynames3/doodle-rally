extends Control
const Data = preload("res://scripts/rally_data.gd")
const FONT = preload("res://assets/fonts/Kalam-Bold.ttf")
const RACE_FONT = preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const Sim = preload("res://scripts/race_sim.gd")
const Core = preload("res://scripts/cat_core_assets.gd")
signal pause_requested
var sim: RefCounted
var course := 1
var best_time := -1.0
var countdown := 3.0
var announcement := ""
var announcement_time := 0.0
var using_controller := false
## Button labels for the connected pad: "xbox", "playstation" or "nintendo".
var pad_style := "xbox"
const PAD_LABELS := {"xbox": ["X", "RB", "RT", "LB"], "playstation": ["□", "R1", "R2", "L1"], "nintendo": ["Y", "R", "ZR", "L"]}
var reduced_motion := false
var map_points := PackedVector2Array()
var map_min := Vector2.ZERO
var map_span := Vector2.ONE
var pause_button: Button
var _time := 0.0
var cat_portraits: Array[Texture2D] = []
var block_portraits: Array[Texture2D] = []
var _world: Node3D
## Which racer this HUD follows: 0 for player one, 1 for player two.
var player_index := 0
## Split-screen: drop the standings list and tutorial prompt, enlarge the rest.
var compact := false
var _scale := 1.0
## Time trial: seconds behind (+) or ahead (-) of the ghost; NAN with no ghost.
var ghost_delta := NAN
var skill_earned := false
var touch: Control

func _ready() -> void:
	for i in range(8):
		var path := Core.portrait(i)
		cat_portraits.append(load(path) as Texture2D if ResourceLoader.exists(path) else null)
		path = "res://assets/portraits/block_%d.png" % i
		block_portraits.append(load(path) as Texture2D if ResourceLoader.exists(path) else null)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_button = Button.new()
	pause_button.text = "Ⅱ"
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = GLASS if state == "normal" else Color("354675")
		style.set_corner_radius_all(14)
		pause_button.add_theme_stylebox_override(state, style)
	pause_button.add_theme_color_override("font_color", PAPER)
	pause_button.tooltip_text = "Pause · Esc / Start"
	pause_button.add_theme_font_size_override("font_size", 24)
	pause_button.position = Vector2(684, 17)
	pause_button.size = Vector2(50, 40)
	pause_button.pressed.connect(func(): pause_requested.emit())
	if touch:
		add_child(touch)
		pause_button.size = Vector2(106, 90)
		pause_button.add_theme_font_size_override("font_size", 36)
		pause_button.tooltip_text = "Pause"
	add_child(pause_button)
	resized.connect(_layout_pause)
	_layout_pause()

func _layout_pause() -> void:
	if pause_button:
		pause_button.visible = not compact
		if touch:
			# Keep the controls inside both landscape safe areas after rotation.
			var pad := clampf((get_viewport_rect().size.x - 1440) * .5, 0, 142)
			offset_left = pad
			offset_right = -pad
		pause_button.position = Vector2((size.x - pause_button.size.x) * .5, 20 if touch else 14)

# Set by the game during a cup, e.g. "  ·  CUP 2/3"; empty for single races.
var cup_tag := ""

func configure(race: RefCounted, world: Node3D, course_index: int, record: float) -> void:
	sim = race
	_world = world
	course = course_index
	best_time = record
	var samples := PackedVector2Array()
	map_min = Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for i in range(161):
		var point: Vector3 = world.sample(float(i) / 160.0 * float(world.length))
		var p := Vector2(point.x, point.z)
		map_min = map_min.min(p)
		maximum = maximum.max(p)
		samples.append(p)
	map_span = maximum - map_min
	var max_axis := maxf(map_span.x, map_span.y)
	map_min -= (Vector2.ONE * max_axis - map_span) / 2
	map_span = Vector2.ONE * max_axis
	map_points.clear()
	for p in samples: map_points.append(_map(p))

func announce(message: String, duration: float = 2.0) -> void:
	announcement = message
	announcement_time = duration

func _process(delta: float) -> void:
	_time += delta
	announcement_time = maxf(0, announcement_time - delta)
	queue_redraw()

func _draw() -> void:
	if sim == null or sim.racers.is_empty(): return
	# Uniform scale from the 1440x900 design, with each group pinned to its own
	# corner or edge, so wide windows and half-height split panes do not stretch it.
	_scale = minf(size.x / 1440.0, size.y / 900.0) * (1.3 if compact else 1.0)
	_anchor(0, 0)
	var player: Dictionary = sim.racers[player_index]
	var rank: int = sim.player_place(player_index)
	var yellow := Color("ffdc53")
	var trial: bool = sim.racers.size() == 1
	var order: Array[int] = sim.standings()
	_standings(rank, order, trial)
	_timing(player)
	if map_points.size() > 2:
		draw_polyline(map_points, Color(0.035, 0.03, 0.05, 0.85), 12, true)
		draw_polyline(map_points, Color(0.94, 0.93, 0.91, 0.85), 7, true)
		var f := map_points[0]
		for x in range(3):
			for y in range(3): draw_rect(Rect2(f + Vector2(x * 5, y * 5) - Vector2(7, 7), Vector2(5, 5)), Color.WHITE if (x + y) % 2 == 0 else Color("252234"))
		for j in range(order.size() - 1, -1, -1):
			var index: int = order[j]
			var r: Dictionary = sim.racers[index]
			var p3: Vector3 = r.position
			if index != player_index:
				var point := _map(Vector2(p3.x, p3.z))
				draw_circle(point, 7, INK)
				draw_circle(point, 5, Data.COLORS[int(r.character)])
		var pos: Vector3 = player.position
		var pin := _map(Vector2(pos.x, pos.z))
		draw_circle(pin, 17, INK)
		_cat_icon(pin, 12, int(player.character), true)
		# Trap pins keep road items legible on the course map when a kart hides
		# their small 3D model in a tight pack. Show nearby threats only.
		for hazard in sim.hazards:
			if float(hazard.get("life", 0.0)) <= 0: continue
			var forward := fposmod(float(hazard.distance) - float(player.distance), float(sim.track_length))
			var behind := fposmod(float(player.distance) - float(hazard.distance), float(sim.track_length))
			if minf(forward, behind) > 150.0: continue
			var hazard_position: Vector3 = _world.sample(float(hazard.distance), float(hazard.lane))
			_draw_hazard_pin(_map(Vector2(hazard_position.x, hazard_position.z)), str(hazard.get("kind", "yarn")))
	if float(player.finish_time) >= 0 and not sim.finished:
		_anchor(0.5, 0.5)
		_panel(Rect2(510, 304, 420, 113), GLASS, 18)
		_center_race_text(Vector2(720, 362), "%s   ·   %s" % [Data.ordinal(rank).to_upper(), Data.time_string(player.finish_time)], 46, GOLD, 0)
		_center_race_text(Vector2(720, 396), "WAITING FOR THE OTHER RACERS", 21, PAPER, 0)
		return
	if touch:
		draw_set_transform(Vector2.ZERO)
		if touch.visible and not trial:
			var at: Vector2 = touch.buttons.item
			draw_circle(at, 72, GLASS)
			draw_arc(at, 72, 0, TAU, 64, GOLD, 4, true)
			_draw_item(at, str(player.item))
			_center_race_text(at + Vector2(0, 61), "ITEM", 23, PAPER, 0)
			if player.shield > 0:
				_center_race_text(at - Vector2(0, 88), "SHIELD  %.0fs" % ceilf(player.shield), 25, ICE, 2)
		_panel(Rect2(size.x / 2 - 95, size.y - 100, 190, 58), GLASS, 14)
		_center_race_text(Vector2(size.x / 2, size.y - 59), "%d km/h" % int(player.speed * 3.6), 36, GOLD if player.turbo > 0 else PAPER, 0)
		draw_set_transform(Vector2(size.x / 2 - 1267, size.y - 827))
	else:
		if not trial: _item_slot(player)
		_dash(player)
	if bool(player.drifting):
		var color := GOLD if float(player.drift) >= 1.6 else ICE
		_stripe(Rect2(1124, 653, 289, 47), GLASS)
		_center_race_text(Vector2(1270, 685), "RELEASE FOR TURBO!" if float(player.drift) >= .75 else "HOLD THE DRIFT…", 26, color, 0)
		var amount := minf(1, float(player.drift) / 1.6)
		draw_rect(Rect2(1126, 695, 278 * amount, 5), color)
	elif float(player.draft) > 0.0:
		_stripe(Rect2(1124, 653, 289, 47), GLASS)
		_center_race_text(Vector2(1270, 684), "SLIPSTREAM", 26, ICE, 0)
		draw_rect(Rect2(1126, 695, 278 * float(player.draft) / Sim.DRAFT_TIME, 5), ICE)
	_anchor(0.5, 0.5)
	if countdown > 0:
		var value := str(int(ceilf(countdown)))
		_center_race_text(Vector2(720, 446), value, 155, yellow, 9)
		_center_text(Vector2(720, 500), "READY, LITTLE RACER?", 30, Color.WHITE)
	elif countdown > -0.75:
		_center_race_text(Vector2(720, 446), "GO!", 143, yellow, 8)
	_anchor(0.5, 0)
	if announcement_time > 0 and countdown <= -0.75:
		_center_text(Vector2(720, 200), announcement, 41, Color("ffdf68"), 4)
	_anchor(0.5, 1)
	if compact: return
	if not touch and float(sim.race_time) < 14:
		_panel(Rect2(380, 837, 501, 41), Color(0.02, .03, .05, .62), 11)
		var prompt := "%s  Gas   •   Stick  Steer   •   %s  Drift" % [_pad(2), _pad(3)] if using_controller else "%s  Gas    %s %s  Steer    %s  Drift" % [_key_name("r_gas"), _key_name("r_left"), _key_name("r_right"), _key_name("r_drift")]
		_center_text(Vector2(630, 865), prompt, 18, Color("fff4d9"), 1)
	_anchor(0, 0)
	var course_name := str(Data.COURSES[course]).to_upper() + cup_tag
	var label_width := RACE_FONT.get_string_size(course_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 32
	var label_y := 151 if trial else (132 if touch else 421)
	_stripe(Rect2(24, label_y, label_width, 31), INK, 6)
	_race_text(Vector2(39, label_y + 23), course_name, 20, GOLD, 0)
	if trial:
		_panel(Rect2(28, 190, 245, 50 + 34 * player.splits.size()), GLASS, 12)
		_race_text(Vector2(42, 223), "TARGET    " + Data.target_label(course), 26, GOLD, 0)
		for i in player.splits.size():
			var time: float = player.splits[i]
			_race_text(Vector2(42, 258 + i * 34), "LAP %d     %s" % [i + 1, Data.time_string(time)], 23, ICE if time == player.best_lap else PAPER, 0)
	elif not skill_earned:
		var goal: Array = Data.CHALLENGES[course]
		var count: int = player.skills[goal[0]]
		var done := count >= int(goal[1])
		var status := "%s    %d / %d" % [str(Data.SKILLS[goal[0]]).to_upper(), count, goal[1]]
		_stripe(Rect2(24, label_y + 38, 207, 32), GOLD if done else GLASS, 6)
		_race_text(Vector2(39, label_y + 61), "GOAL COMPLETE" if done else status, 19, INK if done else PAPER, 0)

const INK := Color("10152b")
const GLASS := Color("10152bea")
const GOLD := Color("ffda42")
const ICE := Color("51edff")
const PAPER := Color("fff9ed")
const MUTED := Color("b9c8e6")

# Slanted shapes share the forward lean of the condensed race type.
func _stripe(rect: Rect2, color: Color, slant: float = 9.0) -> void:
	var p := rect.position
	var end := rect.end
	var points := PackedVector2Array([p + Vector2(slant, 0), Vector2(end.x, p.y),
		end - Vector2(slant, 0), Vector2(p.x, end.y)])
	draw_colored_polygon(points, color)
	draw_polyline(PackedVector2Array([points[3], points[0], points[1], points[2]]), color, 1, true)

func _checks(origin: Vector2, step: int, color: Color) -> void:
	for y in 3:
		for x in 5:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(origin + Vector2(x, y) * step, Vector2.ONE * step), color)

func _standings(rank: int, order: Array[int], trial: bool) -> void:
	_anchor(0, 0)
	if trial:
		_panel(Rect2(27, 24, 255, 118), GLASS, 15)
		_race_text(Vector2(43, 76), "TIME TRIAL", 44, GOLD, 0)
		if is_nan(ghost_delta):
			_race_text(Vector2(44, 119), "NO GHOST YET · SET THE PACE", 20, PAPER, 0)
		else:
			var ahead := ghost_delta <= 0
			_race_text(Vector2(43, 124), ("−%.2f" if ahead else "+%.2f") % absf(ghost_delta), 40, Color("74e89a") if ahead else Color("ff8a6b"), 0)
			_race_text(Vector2(177, 121), "VS GHOST", 20, PAPER, 0)
		return
	var accent: Color = [GOLD, Color("77d5ff"), Color("81f1a2"), Color("dcb0ff")][player_index]
	var height := 92 if compact or touch else 107 + 35 * order.size()
	_panel(Rect2(28, 25, 190, height), GLASS, 16)
	_stripe(Rect2(20, 22, 100, 92), INK, 17)
	_stripe(Rect2(23, 19, 94, 89), accent, 17)
	_center_race_text(Vector2(68, 92), str(rank), 88, INK, 0)
	_race_text(Vector2(117, 57), "P%d" % (player_index + 1) if compact else "POSITION", 28 if compact else 20, accent, 0)
	_race_text(Vector2(113, 98), "/ %d" % order.size(), 42, PAPER, 0)
	_checks(Vector2(172, 74), 7, Color("7585a8"))
	if compact or touch: return
	for j in order.size():
		var id := order[j]
		var ch := int(sim.racers[id].character)
		var y := 139.0 + j * 35.0
		var mine := id == player_index
		if mine:
			_stripe(Rect2(20, y - 17, 210, 34), GOLD, 7)
		elif j % 2 == 0:
			draw_rect(Rect2(29, y - 17, 188, 34), Color(1, 1, 1, 0.048))
		_center_race_text(Vector2(48, y + 9), str(j + 1), 24, INK if mine else MUTED, 0)
		_cat_icon(Vector2(80, y), 13, ch)
		var label: String = Data.BLOCK_NAMES[ch] if sim.mode == "minecraft" else Data.NAMES[ch]
		_race_text(Vector2(105, y + 9), label, 24, INK if mine else PAPER, 0)

func _timing(player: Dictionary) -> void:
	_anchor(1, 0)
	_panel(Rect2(1129, 25, 284, 111), GLASS, 16)
	_stripe(Rect2(1121, 20, 96, 89), GOLD, 16)
	_center_race_text(Vector2(1172, 48), "LAP", 21, INK, 0)
	_center_race_text(Vector2(1166, 95), "%d/3" % mini(int(player.lap), 3), 49, INK, 0)
	_center_race_text(Vector2(1310, 74), Data.time_string(float(player.finish_time) if player.finish_time >= 0 else float(sim.race_time)), 43, PAPER, 0)
	_race_text(Vector2(1225, 103), "BEST", 19, GOLD, 0)
	_center_race_text(Vector2(1335, 103), Data.time_string(best_time), 22, MUTED, 0)
	var progress := clampf(float(player.distance) / float(sim.track_length), 0.0, 3.0)
	for i in 3:
		var left := 1143.0 + 86.0 * i
		draw_rect(Rect2(left, 117, 81, 6), Color("43506e"))
		draw_rect(Rect2(left, 117, 81 * clampf(progress - i, 0, 1), 6), GOLD)

func _item_slot(player: Dictionary) -> void:
	_anchor(0, 1)
	var center := Vector2(105, 788)
	var accent := GOLD if not str(player.item).is_empty() else ICE
	# Little ear tabs give the pickup slot the silhouette of the menu cats.
	if sim.mode == "cats":
		for side in [-1, 1]:
			var ear := PackedVector2Array([center + Vector2(side * 60, -23), center + Vector2(side * 56, -81), center + Vector2(side * 9, -58)])
			draw_colored_polygon(ear, INK)
			draw_polyline(ear, accent, 5, true)
	draw_circle(center, 69, GLASS, true, -1, true)
	draw_arc(center, 66, 0, TAU, 72, accent, 5, true)
	draw_arc(center, 58, 0, TAU, 64, Color("536481"), 2, true)
	_draw_item(center, str(player.item))
	_stripe(Rect2(35, 838, 117, 34), accent, 7)
	_center_race_text(Vector2(88, 863), "ITEM", 23, INK, 0)
	_keycap(Vector2(155, 847), _pad(0) if using_controller else ((["E", ","][player_index] if player_index < 2 else "X") if compact else _key_name("r_item")))
	if float(player.shield) > 0:
		_race_text(Vector2(45, 688), "SHIELD  %.0fs" % ceilf(float(player.shield)), 25, ICE)

func _dash(player: Dictionary) -> void:
	_anchor(1, 1)
	var turbo := float(player.turbo) > 0.0
	var power := clampf(float(player.boost), 0, 100)
	var tint := GOLD if turbo else ICE
	# Speed and reserve share one instrument. Each long cell pays for one boost.
	_panel(Rect2(1098, 781, 314, 94), GLASS, 18)
	_stripe(Rect2(1204, 710, 211, 83), GLASS, 17)
	_stripe(Rect2(1202, 710, 25, 83), tint, 16)
	_center_race_text(Vector2(1289, 779), str(int(float(player.speed) * 3.6)), 80, PAPER, 0)
	_race_text(Vector2(1350, 773), "km/h", 21, tint, 0)
	_race_text(Vector2(1117, 811), "TURBO!" if turbo else "PAW POWER", 23, tint, 0)
	_keycap(Vector2(1137, 843), _pad(1) if using_controller else ((["Q", "/"][player_index] if player_index < 2 else "RB") if compact else _key_name("r_boost")), 18)
	for i in 4:
		var capacity := 100.0 - Sim.BOOST_COST * 3 if i == 3 else Sim.BOOST_COST
		var amount := clampf((power - i * Sim.BOOST_COST) / capacity, 0, 1)
		var bar := Rect2(1170 + i * 67, 826, 25 if i == 3 else 67, 31)
		_stripe(bar, Color("334463"), 6)
		if amount > 0:
			bar.size.x = 6 + (bar.size.x - 6) * amount
			_stripe(bar, tint if amount == 1 else tint.darkened(0.24), 6)
		if i < 3 and amount == 1:
			var p := bar.position + Vector2(34, 15)
			draw_colored_polygon(PackedVector2Array([p+Vector2(4,-11), p+Vector2(-7,2), p+Vector2(-1,2), p+Vector2(-4,11), p+Vector2(7,-2), p+Vector2(1,-2)]), INK)

## Short label for an action's main key, following the player's rebinding.
func _key_name(action: String) -> String:
	if not InputMap.has_action(action): return "?"
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: int = event.physical_keycode
			return {KEY_SHIFT: "⇧", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→"}.get(code, OS.get_keycode_string(code))
	return "?"

func _pad(index: int) -> String:
	return PAD_LABELS.get(pad_style, PAD_LABELS.xbox)[index]

## Guesses the button family from the pad's reported name.
static func pad_style_for(device: int) -> String:
	if device < 0: return "xbox"
	var name := Input.get_joy_name(device).to_lower()
	if name.contains("playstation") or name.contains("dualsense") or name.contains("dualshock") or name.contains("ps4") or name.contains("ps5") or name.contains("sony"): return "playstation"
	if name.contains("nintendo") or name.contains("switch") or name.contains("joy-con"): return "nintendo"
	return "xbox"

func _anchor(h: float, v: float) -> void:
	var extra := size - Vector2(1440, 900) * _scale
	draw_set_transform(Vector2(extra.x * h, extra.y * v), 0, Vector2.ONE * _scale)

func _map(point: Vector2) -> Vector2:
	return Vector2(1209, 167) + (point - map_min) / map_span * 186

func _panel(rect: Rect2, color: Color, radius: int = 10, border: Color = Color.TRANSPARENT, width: int = 0) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.border_color = border
	style.set_border_width_all(width)
	draw_style_box(style, rect)

func _text(pos: Vector2, value: String, font_size: int, color: Color, outline: int = 3) -> void:
	if outline > 0: draw_string_outline(FONT, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Color("10131d"))
	draw_string(FONT, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _center_text(pos: Vector2, value: String, font_size: int, color: Color, outline: int = 3) -> void:
	_text(pos - Vector2(FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2, 0), value, font_size, color, outline)

func _race_text(pos: Vector2, value: String, font_size: int, color: Color, outline: int = 3) -> void:
	if outline > 0: draw_string_outline(RACE_FONT, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Color("10131d"))
	draw_string(RACE_FONT, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _center_race_text(pos: Vector2, value: String, font_size: int, color: Color, outline: int = 3) -> void:
	_race_text(pos - Vector2(RACE_FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2, 0), value, font_size, color, outline)

func _keycap(center: Vector2, value: String, font_size: int = 23) -> void:
	draw_circle(center, 23, Color("1b1e23"))
	draw_arc(center, 22, 0, TAU, 32, Color("fff7e4"), 3, true)
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var fitted := mini(font_size, int(font_size * 36 / maxf(1.0, width)))
	_center_text(center + Vector2(0, fitted * 0.38), value, fitted, Color.WHITE, 0)

func _cat_icon(center: Vector2, radius: float, character: int, selected: bool = false) -> void:
	var portraits := block_portraits if sim != null and str(sim.mode) == "minecraft" else cat_portraits
	if portraits.size() == 8 and portraits[character] != null:
		if selected: draw_circle(center, radius + 4, Color("ffda42"))
		draw_circle(center, radius + 1, Color("171e25"))
		draw_texture_rect(portraits[character], Rect2(center - Vector2.ONE * radius * 1.45, Vector2.ONE * radius * 2.9), false)
		return
	if sim != null and str(sim.mode) == "minecraft":
		var skin: Color = [Color("bc875c"), Color("dba274"), Color("5faf42"), Color("242034"), Color("70a150"), Color("dad3c2"), Color("e9a4a7"), Color("bb906b")][character]
		draw_rect(Rect2(center - Vector2.ONE * (radius + 2), Vector2.ONE * (radius + 2) * 2), Color("ffdc52") if selected else Color("171923"))
		draw_rect(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), skin)
		var eye := Color("cc61ff") if character == 3 else Color("28232d")
		draw_rect(Rect2(center + Vector2(-radius * .6, -radius * .25), Vector2(radius * .38, radius * .35)), eye)
		draw_rect(Rect2(center + Vector2(radius * .25, -radius * .25), Vector2(radius * .38, radius * .35)), eye)
		draw_rect(Rect2(center + Vector2(-radius * .25, radius * .35), Vector2(radius * .5, radius * .25)), eye)
		return
	var fur: Color = [Color("26232b"), Color("99989d"), Color("fff2ed"), Color("eb993b"), Color("dec6a4"), Color("f99a36"), Color("82858c"), Color("8f8f98")][character]
	if selected: draw_circle(center, radius + 4, Color("ffda42"))
	draw_circle(center, radius + 1, Color("171e25"))
	draw_colored_polygon(PackedVector2Array([center + Vector2(-radius, 0), center + Vector2(-radius, -radius * 1.35), center + Vector2(-radius * .1, -radius * .55)]), fur)
	draw_colored_polygon(PackedVector2Array([center + Vector2(radius, 0), center + Vector2(radius, -radius * 1.35), center + Vector2(radius * .1, -radius * .55)]), fur)
	draw_circle(center, radius, fur)
	draw_circle(center + Vector2(-radius * .36, radius * .25), radius * .42, Color("fff0d9"))
	draw_circle(center + Vector2(radius * .36, radius * .25), radius * .42, Color("fff0d9"))
	draw_circle(center + Vector2(-radius * .34, -radius * .16), radius * .18, Color("202427"))
	draw_circle(center + Vector2(radius * .34, -radius * .16), radius * .18, Color("202427"))
	draw_circle(center + Vector2(0, radius * .25), radius * .14, Color("d98687"))

func _draw_item(center: Vector2, item: String) -> void:
	match item:
		"fish":
			draw_circle(center + Vector2(14, 0), 27, Color("fff0d9"))
			draw_line(center + Vector2(-39, 0), center + Vector2(3, 0), Color("fff0d9"), 8, true)
			for i in range(3):
				var x := -31.0 + i * 12
				draw_line(center + Vector2(x + 4, 0), center + Vector2(x - 2, -16), Color("fff0d9"), 6, true)
				draw_line(center + Vector2(x + 4, 0), center + Vector2(x - 2, 16), Color("fff0d9"), 6, true)
			draw_circle(center + Vector2(22, -6), 5, Color("182333"))
		"yarn":
			draw_circle(center, 35, Color("f480b5"))
			for i in range(5): draw_arc(center + Vector2(i * 5 - 10, 0), 27, -1.3, 1.3, 24, Color("973e82"), 3, true)
			draw_arc(center + Vector2(26, 30), 23, -.8, 2.2, 22, Color("ffb4d4"), 5, true)
		"turbo":
			draw_colored_polygon(PackedVector2Array([center + Vector2(6, -42), center + Vector2(-29, 7), center + Vector2(-3, 7), center + Vector2(-11, 44), center + Vector2(31, -9), center + Vector2(4, -9)]), Color("ffd545"))
		"bubble":
			draw_circle(center, 35, Color(.3, .85, 1, .4))
			draw_arc(center, 34, 0, TAU, 48, Color("a9f9ff"), 4, true)
			draw_arc(center + Vector2(-2, -2), 24, PI * 1.1, PI * 1.55, 18, Color.WHITE, 6, true)
		"purrquake":
			for radius in [17.0, 28.0, 39.0]:
				draw_arc(center, radius, -.28, TAU + .28, 48, Color("ff82cf"), 4, true)
			draw_circle(center, 10, Color("fff0d9"))
			draw_circle(center + Vector2(-15, -18), 6, Color("fff0d9"))
			draw_circle(center + Vector2(0, -23), 6, Color("fff0d9"))
			draw_circle(center + Vector2(15, -18), 6, Color("fff0d9"))
		"feather_fan":
			for i in range(3):
				var offset := Vector2(float(i - 1) * 22, 0)
				draw_line(center + offset + Vector2(-11, 15), center + offset + Vector2(12, -15), Color("fff0d9"), 4, true)
				draw_arc(center + offset + Vector2(7, -7), 13, -.25, PI * 1.25, 22, [Color("ffd36b"), Color("f69ac4"), Color("b4e8e5")][i], 8, true)
		"treat_trail":
			draw_circle(center, 32, Color("e8a55f"))
			draw_arc(center, 31, 0, TAU, 48, Color("fff0c6"), 4, true)
			for spot in [Vector2(-10, -9), Vector2(0, -15), Vector2(10, -9)]:
				draw_circle(center + spot, 4, Color("fff0c6"))
			draw_circle(center + Vector2(0, 3), 10, Color("fff0c6"))
		"paw_parry":
			draw_circle(center, 35, Color("d79b36"))
			draw_arc(center, 38, 0, TAU, 48, Color("fff0a8"), 5, true)
			draw_circle(center + Vector2(0, 8), 11, Color("fff8df"))
			for toe in [Vector2(-18, -7), Vector2(-7, -20), Vector2(8, -20), Vector2(19, -7)]:
				draw_circle(center + toe, 6, Color("fff8df"))
			draw_arc(center, 47, -.72, .72, 24, Color("fff0a8"), 4, true)
		_:
			_center_text(center + Vector2(0, 19), "?", 63, Color("b4d4dd"), 2)

func _draw_hazard_pin(center: Vector2, kind: String) -> void:
	var color := Color("f480b5") if kind == "yarn" else Color("79e6ee") if kind == "feather" else Color("ffc45d")
	draw_circle(center + Vector2(1, 2), 10, Color("10131d"))
	draw_circle(center, 9, color)
	draw_arc(center, 8, 0, TAU, 32, Color("fff7e4"), 1.7, true)
	if kind == "treat":
		draw_circle(center + Vector2(0, 1.5), 2.5, Color("4b3421"))
		for toe in [Vector2(-3.5, -2.2), Vector2(-1.1, -4.2), Vector2(1.1, -4.2), Vector2(3.5, -2.2)]:
			draw_circle(center + toe, 1.25, Color("4b3421"))
	elif kind == "feather":
		draw_line(center + Vector2(-4, 4), center + Vector2(4, -4), Color("12333e"), 1.6, true)
		for barb in range(3):
			var along := float(barb) * 2.0 - 1.0
			draw_line(center + Vector2(along, -along) + Vector2(-2.2, 1.4), center + Vector2(along, -along), Color("12333e"), 1.2, true)
	else:
		draw_arc(center, 4, -.7, 2.1, 16, Color("542346"), 1.4, true)
		draw_arc(center + Vector2(-1.5, 0), 3, 1.8, 4.8, 16, Color("542346"), 1.2, true)

func visible_hazard_marker_count() -> int:
	if sim == null or sim.racers.is_empty(): return 0
	var player: Dictionary = sim.racers[player_index]
	var count := 0
	for hazard in sim.hazards:
		if float(hazard.get("life", 0.0)) <= 0: continue
		var forward := fposmod(float(hazard.distance) - float(player.distance), float(sim.track_length))
		var behind := fposmod(float(player.distance) - float(hazard.distance), float(sim.track_length))
		if minf(forward, behind) <= 150.0: count += 1
	return count
