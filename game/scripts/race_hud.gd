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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for item in Sim.ITEMS:
		item_art[item] = load("res://assets/items/%s.svg" % item)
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
	announcement_time = maxf(0, announcement_time - delta)
	queue_redraw()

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
	var offset:=Vector2(1234,160) if not compact else Vector2(1264,122)
	var ratio:=.88 if not compact else .72
	return offset + (point-map_min)/map_span * (186.0*ratio)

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

const NAVY := Color("101d37")
const CREAM := Color("fff7e3")
const SUN := Color("ffd442")
const ORANGE := Color("ff9533")
const AQUA := Color("4aeeef")
const SHADE := Color("0a142956")
const BACK := Color("101b33ee")
const RED := Color("fa5744")
var release_at := -100.0
var super_release := false
var impact_at := -100.0
var lap_at := -100.0
var skill_count := 0
var skill_at := -100.0
var item_art := {}
const ACTIONS := {"fish":"THROW", "turbo":"BOOST", "yarn":"DROP", "bubble":"SHIELD",
	"paw_parry":"PARRY", "purrquake":"PULSE", "feather_fan":"FAN", "treat_trail":"DROP"}
const PLAYERS := [SUN,AQUA,Color("ff99bd"),Color("b0ee77")]

var race_camera: Camera3D
var last_place := -1
var gain_at := -100.0

func disk(c:Vector2, radius:float, color:Color):
	draw_circle(c,radius,color,true,-1,true)

func badge(c:Vector2, radius:float, base:Color):
	disk(c+Vector2(0,4),radius+4,SHADE)
	disk(c,radius+3,CREAM)
	disk(c,radius,NAVY)
	disk(c,radius-5,base)

func label_at(c:Vector2, word:String, pts:int, color:Color, edge:int=0):
	var x:=RACE_FONT.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x*.5
	var at:=(c+Vector2(-x,pts*.35)).round()
	if edge:
		draw_string_outline(RACE_FONT,at+Vector2(0,3),word,HORIZONTAL_ALIGNMENT_LEFT,-1,pts,edge+1,NAVY)
		draw_string_outline(RACE_FONT,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,pts,edge,NAVY)
	draw_string(RACE_FONT,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,pts,color)

func band(x:float,y:float,w:float,h:float,c:Color,s:float=8):
	_stripe(Rect2(x,y,w,h),c,s)

func pill(x:float,y:float,w:float,h:float,c:Color):
	_panel(Rect2(x+1,y+3,w,h),SHADE,roundi(h/2))
	_panel(Rect2(x,y,w,h),c,roundi(h/2))

func shine(c:Vector2,s:float):
	if s < .5: return
	var pts:=PackedVector2Array()
	for i in 8:
		pts.append(c+Vector2.RIGHT.rotated(i*PI/4)*(s if i%2==0 else s*.26))
	draw_colored_polygon(pts,CREAM)

func _rank_card(r:Dictionary,order:Array[int]):
	_anchor(0,0)
	var rank:int=sim.player_place(player_index)
	if last_place > rank: gain_at = sim.race_time
	last_place = rank
	var elapsed:float = sim.race_time - gain_at
	var pop:=0.0 if reduced_motion or elapsed>.42 else sin(PI*elapsed/.42)
	var accent := _accent()
	if compact:
		pill(28,34,140,52,BACK)
		label_at(Vector2(125,60),"P%d"%(player_index+1),31,accent)
		badge(Vector2(61,58),34,accent)
		label_at(Vector2(60,58),str(rank),54,NAVY)
		return
	for n in ([] if touch else [-1,1]):
		var i:int=rank-1+n
		if i<0 or i>=order.size(): continue
		var rival:Dictionary=sim.racers[order[i]]
		var gap:=roundi(absf(float(rival.distance)-float(r.distance)))
		var y:=156 if n<0 else 198
		pill(32,y-19,232,37,BACK)
		_cat_icon(Vector2(53,y-1),15,rival.character)
		_race_text(Vector2(80,y+7),_driver_name(rival.character),22,CREAM,0)
		label_at(Vector2(207,y),"%s  %s"%["<1 m" if gap==0 else "%d m"%gap,"AHEAD" if n<0 else "BACK"],20,AQUA if n<0 else SUN)
	# A round, die-cut character pin behind the race number.
	pill(54,42,203,76,NAVY)
	badge(Vector2(83,77),53,accent)
	disk(Vector2(83,83),40,ORANGE)
	var hit: bool = sim.race_time - impact_at < .62
	var excited: bool = elapsed < .88 or sim.race_time - release_at < .75
	var portraits := cat_portraits if sim.mode == "cats" else block_portraits
	var rect := Rect2(23,12,120,120)
	if not reduced_motion and hit:
		rect.position.x += 3.0*sin((sim.race_time-impact_at)*32)
	rect.position.y -= pop*3
	draw_texture_rect(portraits[r.character],rect,false)
	if sim.mode == "cats" and (hit or excited) and not reduced_motion:
		_expression(rect,r.character,hit)
	draw_arc(Vector2(83,77),50,.55,2.59,48,NAVY,6,true)
	draw_arc(Vector2(83,77),54,.57,2.57,48,CREAM,3,true)
	label_at(Vector2(162,77-pop*6),str(rank),roundi(113+pop*9),accent,10)
	if elapsed<1.05 and not reduced_motion:
		var amount:=smoothstep(0,.12,elapsed)*(1-smoothstep(.75,1.05,elapsed))
		var c:=Vector2(289,80-amount*10)
		var mark:=Color("8affb2")
		mark.a=amount
		var under:=NAVY
		under.a=amount
		disk(c,22,under)
		for y in [2,12]:
			draw_polyline(PackedVector2Array([c+Vector2(-11,y),c+Vector2(0,y-10),c+Vector2(11,y)]),mark,5,true)
		shine(Vector2(127,27),pop*13)
		shine(Vector2(205,112),pop*9)
	var suffix:String = ["ST","ND","RD"][rank-1] if rank<=3 else "TH"
	label_at(Vector2(219,66),suffix,36,accent)
	_checks(Vector2(198,88),7,Color("b0bcd4"))

func lap_card(r:Dictionary):
	_anchor(1,0)
	if compact:
		pill(1242,33,173,52,BACK)
		label_at(Vector2(1290,59),"LAP",28,MUTED)
		label_at(Vector2(1361,58),"%d/3"%r.lap,40,CREAM)
		return
	pill(1124,34,283,78,BACK)
	pill(1130,40,116,66,SUN)
	label_at(Vector2(1161,73),"LAP",21,NAVY)
	label_at(Vector2(1208,73),"%d/3"%r.lap,41,NAVY)
	label_at(Vector2(1323,66),Data.time_string(float(r.finish_time) if r.finish_time>=0 else sim.race_time),38,CREAM)
	if best_time > 0 and not touch:
		label_at(Vector2(1290,132),"BEST  "+Data.time_string(best_time),20,CREAM,4)
	for i in 3:
		var ratio := clampf(float(r.distance)/float(sim.track_length)-i,0,1)
		var left:=1261+i*42
		draw_line(Vector2(left,92),Vector2(left+37,92),Color("485d79"),5)
		if ratio>0: draw_line(Vector2(left,92),Vector2(left+37*ratio,92),SUN,5)

func _route(r:Dictionary,order:Array[int]):
	_anchor(1,0)
	draw_polyline(map_points,Color("0e1932dd"),13,true)
	draw_polyline(map_points,CREAM,6,true)
	var trail:=PackedVector2Array()
	for i in 11:
		var p:Vector3=_world.sample(float(r.distance)+i*7)
		trail.append(_map(Vector2(p.x,p.z)))
	draw_polyline(trail,SUN,6,true)
	var f:=map_points[0]
	draw_rect(Rect2(f-Vector2(10,6),Vector2(20,12)),CREAM)
	_checks(f-Vector2(10,6),4,NAVY)
	var pin:=_map(Vector2(r.position.x,r.position.z))
	for i in order:
		if i==player_index: continue
		var other:Dictionary=sim.racers[i]
		var at:=_map(Vector2(other.position.x,other.position.z))
		disk(at,6,NAVY)
		disk(at,4,Data.COLORS[other.character])
	var arrow:Vector2=(trail[2]-trail[0]).normalized()
	var side:=arrow.orthogonal()
	var color := _accent()
	for j in [18,12]:
		var wings:=PackedVector2Array([pin+arrow*j,pin-arrow*j*.81+side*j*.84,pin-arrow*j*.43,pin-arrow*j*.81-side*j*.84])
		draw_colored_polygon(wings,NAVY if j==18 else color)
		draw_polyline(wings,NAVY if j==18 else color,1.4,true)
	for hazard in sim.hazards:
		var gap:=wrapf(float(hazard.distance-r.distance),-sim.track_length*.5,sim.track_length*.5)
		if hazard.life>0 and absf(gap)<=150:
			var p:Vector3=_world.sample(hazard.distance,hazard.lane)
			_draw_hazard_pin(_map(Vector2(p.x,p.z)),hazard.kind)

func key(c:Vector2,letter:String):
	_panel(Rect2(c-Vector2(17,16),Vector2(34,35)),Color("9bacc6"),8)
	_panel(Rect2(c-Vector2(17,17),Vector2(34,31)),CREAM,8)
	label_at(c-Vector2(0,2),letter,mini(22,int(30.0*22/maxf(1,RACE_FONT.get_string_size(letter,0,-1,22).x))),NAVY)

func paw(p:Vector2,col:Color):
	disk(p+Vector2(-4,5),5,col)
	disk(p+Vector2(4,5),5,col)
	disk(p+Vector2(0,2),6,col)
	for i in [Vector2(-10,-4),Vector2(-4,-10),Vector2(4,-10),Vector2(10,-4)]: disk(p+i,3.3,col)

func _speed(r:Dictionary):
	var release_time: float = sim.race_time-release_at
	_anchor(1,1)
	var fast:bool=r.turbo>0
	var ink:=SUN if fast else AQUA
	var x:=1239 if compact else 1126
	var w:=175 if compact else 281
	var val:=str(roundi(float(r.speed)*3.6))
	var num_pos:=Vector2(x+w-118,775)
	if fast:
		for i in 3:
			band(x+w-229-i*10,761+i*12,85+i*10,6,ORANGE if i!=1 else SUN,8)
	label_at(num_pos,val,91,ink if fast else CREAM,10)
	label_at(Vector2(x+w-33,791),"km/h",24,CREAM,6)
	pill(x,816,w,53,BACK)
	for i in 3:
		var left:=x+(13 if compact else 61)+i*52
		var amount:=clampf((r.boost-i*Sim.BOOST_COST)/Sim.BOOST_COST,0,1)
		_panel(Rect2(left,825,47,35),Color("354965"),10)
		if amount>0:
			_panel(Rect2(left,825,47*amount,35),ink if amount>=1 else Color("1e969d"),mini(10,roundi(23*amount)))
		paw(Vector2(left+23,843),NAVY if amount>=1 else Color("7894a7"))
	if not compact:
		label_at(Vector2(x+33,843),"×%d"%floori(r.boost/Sim.BOOST_COST),31,CREAM)
		key(Vector2(x+248,842),_binding(1))
	else:
		label_at(Vector2(x-20,845),_binding(1),23,CREAM,5)
	if fast and not (release_time>=0 and release_time<.57): label_at(Vector2(x+w-125,716),"TURBO!",31,SUN,6)

func _pickup(r:Dictionary):
	_anchor(0,1)
	var empty:bool = r.item==""
	var c:=Vector2(83,817) if empty else Vector2(93,802)
	var radius:=42 if empty else 59
	if not compact and not empty:
		pill(92,777,199,66,BACK)
		label_at(Vector2(195,809),ACTIONS.get(r.item,"USE"),27,CREAM)
		key(Vector2(258,810),_binding(0))
	elif compact and not empty:
		key(c+Vector2(66,35),_binding(0))
	for side in ([-1,1] if sim.mode == "cats" else []):
		for i in [1.,.89,.66]:
			var p:=PackedVector2Array()
			for point in [Vector2(.19,-.6),Vector2(.86,-1.24),Vector2(.94,-.33)]:
				p.append(c+Vector2(point.x*side,point.y)*(radius*i))
			draw_colored_polygon(p,CREAM if i==1 else (NAVY if i>.7 else Color("ff7897")))
	badge(c,radius,NAVY)
	draw_arc(c,radius-6,0,TAU,64,Color("556882") if empty else SUN,3,true)
	if empty: label_at(c,"?",52,MUTED)
	else: _item_icon(c,r.item)
	if r.shield > 0 or r.parry > 0:
		var status := "SHIELD  %ds" % ceili(r.shield) if r.shield>0 else "PARRY!"
		label_at(c-Vector2(0,99),status,25,AQUA,5)

func _drift(r:Dictionary):
	var release_time: float = sim.race_time - release_at
	_anchor(.5,1)
	var active:bool=release_time>=0 and release_time<.57
	if not r.drifting and not active:return
	var full:bool = super_release if active else r.drift>=Sim.SUPER_CHARGE
	var ready:bool = r.drift>=Sim.MINI_CHARGE or active
	var ink:=SUN if full else AQUA
	var x:=720.
	if race_camera and not reduced_motion and not touch:
		var at:=race_camera.unproject_position(r.position)
		x=clampf(720+(at.x-race_camera.get_viewport().size.x*.5)*size.x/race_camera.get_viewport().size.x/_scale,570,870)
	var span:=192 if touch else (217 if not compact else 167)
	var y:=655 if touch else (718 if not compact else 735)
	var left:=maxf((213 if compact else 304),x-span-154)
	var center:=Vector2(left+78,y)
	var main_text:=("SUPER!" if full else "TURBO") if ready else "DRIFT"
	if active:
		label_at(center-Vector2(0,0 if reduced_motion else release_time*48),main_text,48,ink,8)
		return
	# Two continuous stages. Mirror across the actual projected kart centre.
	for wing in [-1.0,1.0]:
		var base:=Vector2(x+wing*span,y)
		for stage in 2:
			var from:=0.0 if stage==0 else Sim.MINI_CHARGE
			var to:=Sim.MINI_CHARGE if stage==0 else Sim.SUPER_CHARGE
			var fill:=clampf((r.drift-from)/(to-from),0,1)
			var color:=ink if ready else Color("f4f3df")
			var a:=stage*72.0
			for layer in 3:
				if layer==2 and fill<=.005:continue
				var b:=a+66*(fill if layer==2 else 1.0)
				var border:=3 if layer==0 else 0
				var points:=PackedVector2Array()
				for sample in [Vector2(a-border,-border),Vector2(b+border,-border),Vector2(b-6+border,17+border),Vector2(a-6-border,17+border)]:
					points.append(base+Vector2(sample.x*wing,sample.y-sample.x*.12))
				var col:Color=[NAVY,Color("3b4a64"),color][layer]
				draw_colored_polygon(points,col)
				draw_polyline(points,col,1.0,true)
	if ready:
		label_at(Vector2(x-span-68,y-32),main_text,33,ink,6)
		label_at(Vector2(x+span+68,y-32),"RELEASE",26,CREAM,5)


func _trial_panel() -> void:
	_anchor(0,0)
	_panel(Rect2(27, 24, 255, 118), GLASS, 15)
	_race_text(Vector2(43, 76), "TIME TRIAL", 44, GOLD, 0)
	if is_nan(ghost_delta):
		_race_text(Vector2(44, 119), "NO GHOST YET · SET THE PACE", 20, PAPER, 0)
	else:
		var ahead := ghost_delta <= 0
		_race_text(Vector2(43, 124), ("−%.2f" if ahead else "+%.2f") % absf(ghost_delta), 40, Color("74e89a") if ahead else Color("ff8a6b"), 0)
		_race_text(Vector2(177, 121), "VS GHOST", 20, PAPER, 0)

func _course_panel(r:Dictionary, trial:bool) -> void:
	if compact: return
	_anchor(0,0)
	var course_name := str(Data.COURSES[course]).to_upper() + cup_tag
	var label_y := 151 if trial else (140 if touch else 230)
	var goal: Array = Data.CHALLENGES[course]
	var count: int = r.skills[goal[0]]
	if count != skill_count:
		skill_count = count
		skill_at = sim.race_time
	if trial or sim.race_time < 6 or sim.race_time - skill_at < 3:
		var width := RACE_FONT.get_string_size(course_name,0,-1,20).x+32
		band(28,label_y,width,31,INK,6)
		_race_text(Vector2(43,label_y+23),course_name,20,GOLD,0)
		if not trial and not skill_earned:
			var done := count >= int(goal[1])
			var status := "%s    %d / %d" % [str(Data.SKILLS[goal[0]]).to_upper(), count, goal[1]]
			band(28,label_y+37,212,31,GOLD if done else GLASS,6)
			_race_text(Vector2(43,label_y+60),"GOAL COMPLETE" if done else status,19,INK if done else PAPER,0)
	if trial:
		_panel(Rect2(28, 190, 245, 50 + 34 * r.splits.size()), GLASS, 12)
		_race_text(Vector2(42, 223), "TARGET    " + Data.target_label(course), 26, GOLD, 0)
		for i in r.splits.size():
			var time: float = r.splits[i]
			_race_text(Vector2(42, 258 + i * 34), "LAP %d     %s" % [i + 1, Data.time_string(time)], 23, ICE if time == r.best_lap else PAPER, 0)

func _prompt() -> void:
	_anchor(0.5, 1)
	if not compact and not touch and float(sim.race_time) < 8:
		_panel(Rect2(380, 837, 501, 41), Color(0.02, .03, .05, .62), 11)
		var prompt := "%s  Gas   •   Stick  Steer   •   %s  Drift" % [_pad(2), _pad(3)] if using_controller else "%s  Gas    %s %s  Steer    %s  Drift" % [_key_name("r_gas"), _key_name("r_left"), _key_name("r_right"), _key_name("r_drift")]
		_center_text(Vector2(630, 865), prompt, 18, Color("fff4d9"), 1)

func _accent() -> Color:
	if compact: return PLAYERS[player_index]
	if sim.mode != "cats": return SUN
	return [SUN, Color("80deff"), Color("ff9cc5"), Color("ffb444"),
		Color("cfacff"), Color("92f18b"), Color("ffe987"), Color("a5cfff")][sim.racers[player_index].character]

func _driver_name(character: int) -> String:
	return Data.NAMES[character] if sim.mode == "cats" else Data.BLOCK_NAMES[character]

func _binding(index: int) -> String:
	if using_controller or (compact and player_index >= 2): return _pad(index)
	var prefix := "p%d_" % (player_index+1) if compact else "r_"
	return _key_name(prefix + ("item" if index==0 else ("drift" if index==3 else "boost")))

func _item_icon(center: Vector2, item: String) -> void:
	if item_art.has(item):
		draw_texture_rect(item_art[item],Rect2(center-Vector2(48,48),Vector2(96,96)),false)
	else:
		label_at(center,"?",48,MUTED)

# Small comic reactions follow the eye lines of the eight menu portraits.
func _expression(rect: Rect2, ch: int, hurt: bool) -> void:
	var eyes: Vector2 = [Vector2(25,98),Vector2(25,103),Vector2(22,103),Vector2(25,99),
		Vector2(26,103),Vector2(22,103),Vector2(23,101),Vector2(25,105)][ch]
	for side in [-1,1]:
		var p := rect.position + Vector2(96+side*eyes.x,eyes.y)*rect.size/192
		if hurt:
			var points := PackedVector2Array([p+Vector2(7*side,-5),p-Vector2(6*side,0),p+Vector2(7*side,5)])
			draw_polyline(points,NAVY,8,true)
			draw_polyline(points,CREAM,4,true)
		else:
			shine(p,8)
	if hurt:
		label_at(rect.position+Vector2(107,25),"!",30,SUN,5)
	else:
		shine(rect.position+Vector2(14,36),10)

func race_event(event: Dictionary) -> void:
	match event.kind:
		"takeoff":
			announcement_time = 0
			return
		"hit", "wall", "bump": impact_at = sim.race_time
		"lap":
			lap_at = sim.race_time
			return
		"drift":
			super_release = event.super_charge
			release_at = sim.race_time
			return
	if event.has("text") and event.kind != "finish":
		announce(event.text,1.4)

func _touch_dash(r: Dictionary, trial: bool) -> void:
	draw_set_transform(Vector2.ZERO)
	if touch.visible and not trial:
		var at: Vector2 = touch.buttons.item
		badge(at,70,NAVY)
		draw_arc(at,66,0,TAU,60,SUN,4,true)
		_item_icon(at-Vector2(0,10),r.item)
		label_at(at+Vector2(0,46),ACTIONS.get(r.item,"ITEM"),22,CREAM)
		if r.shield > 0 or r.parry > 0:
			label_at(at-Vector2(0,92),"SHIELD  %ds" % ceili(r.shield) if r.shield>0 else "PARRY!",25,AQUA,4)
	var p := Vector2(size.x/2,size.y-69)
	pill(p.x-116,p.y-30,232,60,GLASS)
	label_at(p-Vector2(36,0),"%d km/h"%roundi(r.speed*3.6),33,SUN if r.turbo>0 else PAPER)
	paw(p+Vector2(46,0),AQUA)
	label_at(p+Vector2(82,0),"×%d"%floori(r.boost/Sim.BOOST_COST),28,AQUA)

func _nameplates(r: Dictionary, order: Array[int]) -> void:
	if not race_camera or countdown > -.75 or announcement_time > 0 or sim.race_time-lap_at<2 or r.drifting and compact: return
	var view_size := Vector2(race_camera.get_viewport().size)
	if view_size.x < 1 or view_size.y < 1: return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*_scale)
	var canvas := size/_scale
	var used: Array[Rect2] = []
	# Nearest first, with no tags over the player, another tag or the instruments.
	for j in range(order.size()-1,-1,-1):
		var id := order[j]
		var other: Dictionary = sim.racers[id]
		var gap: float = other.distance-r.distance
		if gap<4 or gap>23 or other.finish_time>=0: continue
		var point: Vector3 = other.position + Vector3.UP*4.9
		if race_camera.is_position_behind(point): continue
		var at := race_camera.unproject_position(point)*(Vector2(get_viewport_rect().size)/_scale if touch else canvas)/view_size
		if touch: at.x -= offset_left/_scale
		if at.x < 300 or at.x > canvas.x-305 or at.y < 175 or at.y > canvas.y*.49: continue
		var name_text := _driver_name(other.character)
		var w := RACE_FONT.get_string_size(name_text,0,-1,21).x+45
		var tag := Rect2(at-Vector2(w/2,39),Vector2(w,29))
		if used.size()>0 and used[0].grow(16).intersects(tag): continue
		pill(tag.position.x,tag.position.y,w,29,Color("101d37dc"))
		var tint: Color = Data.COLORS[other.character].lightened(.36)
		label_at(tag.position+Vector2(16,14),str(j+1),20,tint)
		label_at(tag.get_center()+Vector2(11,0),name_text,21,CREAM)
		draw_colored_polygon(PackedVector2Array([at,at+Vector2(-6,-8),at+Vector2(6,-8)]),tint)
		used.append(tag)
		if compact or used.size()==2: break

func _mark_obstacle(r: Dictionary) -> void:
	if not race_camera or not sim.adventure or r.air_left > 0 or r.upper: return
	var d := fposmod(r.distance,sim.track_length)
	for o in sim.adventure.obstacles:
		var gap: float = o.d-d
		if o.stage > sim.stage or gap < 3 or gap > 72: continue
		var pos: Vector2 = sim.adventure.motion(o,sim.race_time)
		var point: Vector3 = _world.sample(o.d,pos.x)+Vector3.UP*(4.15+pos.y)
		if race_camera.is_position_behind(point): return
		var view_size := Vector2(race_camera.get_viewport().size)
		if view_size.x < 1 or view_size.y < 1: return
		var canvas := size/_scale
		var at := race_camera.unproject_position(point)*(get_viewport_rect().size/_scale if touch else canvas)/view_size
		if touch: at.x -= offset_left/_scale
		if at.x < 118 or at.x > canvas.x-195 or at.y < 215 or at.y > canvas.y*.62: return
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*_scale)
		var radius := lerpf(22,14,gap/72)
		draw_colored_polygon(PackedVector2Array([at+Vector2(0,radius*1.48),at+Vector2(-radius,.0),at+Vector2(radius,.0)]),NAVY)
		disk(at,radius,NAVY)
		disk(at,radius-3,RED)
		label_at(at,"!",roundi(radius*1.52),Color.WHITE,2)
		return

func _course_hint(r: Dictionary) -> String:
	if not sim.adventure or r.finish_time >= 0: return ""
	if r.air_left > 0:
		if r.ring_hit: return "RING!   +1 BOOST"
		if r.trick: return sim.adventure.TRICKS[r.character].to_upper()+"!"
		if r.air_left < .35*r.air_total: return "LAND STRAIGHT"
		var key_name := "DRIFT" if touch else _binding(3)
		return "TAP " + key_name.to_upper() + " FOR TRICK"
	var plan: RefCounted = sim.adventure
	var d := fposmod(r.distance,sim.track_length)
	for ramp in plan.ramps:
		if ramp.stage > sim.stage or ramp.d-d < 0 or ramp.d-d > 85: continue
		var word := "BIG AIR" if ramp.stage == 3 else "JUMP"
		if is_equal_approx(ramp.d,plan.ramps[plan.ring_index].d): word = "RING JUMP"
		return word + ("   LEFT" if ramp.lane < 0 else "   RIGHT")
	var entry: float = plan.bridge.d-d
	if entry > 0 and entry < 79:
		var route: String = plan.ROUTES[course].to_upper()
		return route + ("   LEFT" if plan.bridge.side < 0 else "   RIGHT")
	if r.upper: return "HOLD THE BLUE LINE"
	for o in plan.obstacles:
		if o.stage <= sim.stage and o.d-d > 0 and o.d-d < 72:
			return "DODGE   "+o.kind.to_upper()
	return ""

func _signals(r: Dictionary) -> void:
	_anchor(.5,0)
	var lap_age: float = sim.race_time-lap_at
	var hint := _course_hint(r)
	if countdown > -.75:
		var n := clampi(ceili(countdown),0,3)
		var phase := clampf(n-countdown,0,1)
		var pulse := 0.0 if reduced_motion else sin(phase*PI)
		pill(579,218,282,78,NAVY)
		for i in 3:
			var at := Vector2(640+80*i,257)
			disk(at,30,Color("080f20"))
			var lit := 3-n>=i
			disk(at,24,Color("72ef91") if n==0 else (RED if lit else Color("473040")))
			if lit: disk(at-Vector2(6,8),6,Color("ffffff88"))
		label_at(Vector2(720,370),"GO!" if n==0 else str(n),roundi(115+12*pulse),SUN,10)
	elif lap_age<1.9:
		var x:=720.0
		if not reduced_motion: x += 850*(smoothstep(1.6,1.9,lap_age)+smoothstep(0,.24,lap_age)-1)
		band(x-196,169,392,70,NAVY,15)
		_checks(Vector2(x-166,193),8,SUN)
		_checks(Vector2(x+126,193),8,SUN)
		label_at(Vector2(x,203),"FINAL LAP!" if r.lap==Sim.LAPS else "LAP %d / %d"%[r.lap,Sim.LAPS],48,SUN)
	elif not hint.is_empty():
		var w := RACE_FONT.get_string_size(hint,0,-1,28).x+54
		var color := AQUA if r.upper or r.air_left > 0 else SUN
		band(720-w*.5,138,w,43,NAVY,9)
		band(720-w*.5,138,8,43,color,9)
		label_at(Vector2(720,159),hint,28,color)
		if hint.ends_with("LEFT") or hint.ends_with("RIGHT"):
			var side := -1.0 if hint.ends_with("LEFT") else 1.0
			for j in 2:
				var tip := Vector2(720+side*(w*.5+20+j*15),159)
				var pts := PackedVector2Array([tip-Vector2(side*9,12),tip,tip-Vector2(side*9,-12)])
				draw_polyline(pts,NAVY,12,true)
				draw_polyline(pts,color,6,true)
	elif announcement_time>0:
		var width := RACE_FONT.get_string_size(announcement,0,-1,30).x+60
		pill(720-width*.5,145,width,50,GLASS)
		label_at(Vector2(720,169),announcement,30,GOLD)
	if r.draft>0 and not r.drifting:
		_anchor(.5,1)
		var y:=650 if touch else 666
		label_at(Vector2(425,y),"SLIPSTREAM",25,AQUA,5)
		band(349,y+18,152,9,NAVY,4)
		band(350,y+20,5+145*r.draft/Sim.DRAFT_TIME,5,AQUA,3)

func _draw() -> void:
	if sim==null or sim.racers.is_empty(): return
	_scale=minf(size.x/1440.,size.y/900.)*(1.13 if compact else 1.)
	var r: Dictionary=sim.racers[player_index]
	var order: Array[int]=sim.standings()
	var trial:=order.size()==1
	if trial: _trial_panel()
	else: _rank_card(r,order)
	lap_card(r)
	_route(r,order)
	if r.finish_time>=0:
		_anchor(.5,.5)
		pill(497,312,446,83,GLASS)
		label_at(Vector2(720,341),"%s   ·   %s" % [Data.ordinal(sim.player_place(player_index)).to_upper(),Data.time_string(r.finish_time)],36,GOLD)
		label_at(Vector2(720,377),"WAITING FOR THE OTHER RACERS",19,PAPER)
		return
	_course_panel(r,trial)
	if not trial: _nameplates(r,order)
	_mark_obstacle(r)
	if touch: _touch_dash(r,trial)
	else:
		if not trial: _pickup(r)
		_speed(r)
	_drift(r)
	_signals(r)
	_prompt()
