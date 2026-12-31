extends RefCounted
## Distances use the same lap coordinate as the finish line, including the high road.
## Signs of the launch and bridge fractions select the left (-) or right (+) lane.
const PLANS := [
	# launch, high road, jump, finale, main obstacle, lap-two obstacle, final obstacle
	[-.18, .365, .685, -.838, "pencil", "eraser", "pencil"],
	[.224, -.389, -.586, .805, "rock", "log", "log"],
	[.206, .338, -.607, -.878, "laser", "drone", "laser"],
	[.154, -.395, .561, -.819, "eraser", "pencil", "eraser"],
	[-.24, .411, .635, -.851, "log", "rock", "log"],
	[-.185, -.345, .646, .828, "drone", "laser", "drone"],
	[.211, -.399, -.684, .89, "pencil", "pencil", "eraser"],
	[-.22, -.386, .57, .842, "rock", "log", "rock"],
	[.17, -.424, -.627, .816, "laser", "drone", "drone"],
	[-.162, .342, -.545, .81, "eraser", "eraser", "pencil"],
	[.25, .432, -.67, -.867, "log", "rock", "rock"],
	[-.177, .357, .603, -.864, "drone", "laser", "laser"],
	[.134, -.322, -.582, .807, "crab", "wave", "crab"],
	[-.215, .404, -.62, .833, "wave", "crab", "wave"],
	[.244, -.38, .665, -.856, "crab", "wave", "wave"]]
const ROUTES := ["Paper Run", "Ridge Pass", "Skyway", "Ruler Run", "Timber Top",
	"Volt Line", "Page Turn", "Falls Run", "Data Link", "Ink Express",
	"Cliff Run", "Light Rail", "Dune Run", "Palm Pier", "Beacon Run"]
const RUN_UP := 12.0
const LIP := 2.1
const WIDTH := 3.25
const TRICKS := ["Paw Spin", "Moon Roll", "Corkscrew", "Biscuit Twist",
	"Cloud Roll", "Pumpkin Flip", "Halo Spin", "Nori Twist"]

var ramps: Array[Dictionary] = []
var obstacles: Array[Dictionary] = []
var ring_index: int
var ring: Dictionary
var bridge: Dictionary
var theme: int
var course: int

func _init(track: int, length: float, surface: int) -> void:
	theme = surface
	course = track
	var plan: Array = PLANS[track]
	for slot in [0, 2, 3]:
		var fraction := float(plan[slot])
		ramps.append({"d": absf(fraction)*length, "lane": signf(fraction)*4.25,
			"stage": 3 if slot == 3 else 1, "power": 1.22 if slot == 3 else (1.08 if slot == 2 else 1.0)})
	# The ring jump rewards a more precise line. Aim slightly towards the
	# inside as the difficulty rises so a centre-of-ramp launch alone isn't enough.
	ring_index = 0 if track in [2,4,6,9,11,13] else 1
	ring = {"d":ramps[ring_index].d + 25 + (track%3)*2,
		"lane":signf(ramps[ring_index].lane)*(4.6 - (track/3)*.64), "height":6.65}
	bridge = {"d": absf(plan[1])*length, "side": signf(plan[1]),
		"span": 84.0 + (track%5)*8.0, "rise": 3.2 + (track%4)*.45}
	for i in 3:
		var kind: String = plan[4+i]
		var d: float = [ramps[1-ring_index].d + 21, bridge.d + bridge.span*.52, ramps[2].d + 23][i]
		var width := 2.25 if kind in ["log","pencil","wave","laser"] else 1.45
		obstacles.append({"d":d, "kind":kind, "stage":i+1, "half":width,
			"phase":track*1.7+i*1.2, "rate":.74+(track%4)*.09+i*.13})

func populate(world: Node3D) -> void:
	# Leave air and merge zones free. Boxes and strips follow the actual approaches.
	var a := float(ramps[0].d)
	var b := float(bridge.d)
	var c := float(ramps[1].d)
	var f := float(ramps[2].d)
	for d in [a*.52, b-62, b+bridge.span+34, (c+f)*.5+12, f+86]:
		for lane in [-5.3,0.0,5.3]:
			world.item_spots.append({"distance":d, "lane":lane})
	for pos in [Vector2(a-49, ramps[0].lane), Vector2(b-29, -bridge.side*4.2),
			Vector2(c-43, ramps[1].lane), Vector2(f-48, ramps[2].lane)]:
		world.boost_spots.append({"distance":pos.x, "lane":pos.y})

func bridge_lane(t: float) -> float:
	return bridge.side * (4.65 + .85*sin(t*TAU + course*.7))

func deck(t: float, lane: float) -> float:
	if t <= 0 or t >= 1: return 0.0
	var height: float = bridge.rise * smoothstep(0,.28,t) * smoothstep(0,.28,1-t)
	return height * smoothstep(0, 2.8, lane * bridge.side - (absf(bridge_lane(t))-4.3))

# Shared simulation clock keeps shadows, collision and AI forecasts in sync in every view.
func motion(o: Dictionary, clock: float) -> Vector2:
	var phase: float = clock*o.rate + o.phase
	var x := sin(phase)
	var lift := 0.0
	match o.kind:
		"eraser": lift = 3.8*absf(sin(phase*2.4))
		"rock": lift = .48*absf(sin(phase*3.0))
		"crab": x = tanh(x*1.9)
		"drone": lift = 2.35 + 2.25*sin(phase*1.7)
		"laser": x = tanh(x*2.4)
		"wave": x = -cos(phase)
		"log": x = sin(phase*.85)
		"pencil": x = sin(phase*1.2)
	if o.stage == 2:
		return Vector2(-bridge.side*(4.75+2.05*x), lift)
	return Vector2((8.6-o.half)*x, lift)

func ai_lane(r: Dictionary, id: int, d: float, clock: float, stage: int, target: float) -> float:
	var t: float = (d-bridge.d)/bridge.span
	if t >= -.68 and t < 1.0:
		return bridge_lane(clampf(t,0,1)) if (id+course+int(r.lap))%3 != 0 else -bridge.side*3.9
	for jump in ramps:
		if jump.stage <= stage and jump.d-d > -8 and jump.d-d < 78 and (id+int(r.lap))%3 != 0:
			if jump == ramps[ring_index]: return lerpf(jump.lane,ring.lane,.68)
			return jump.lane
	for o in obstacles:
		if o.stage > stage: continue
		var ahead: float = o.d-d
		if ahead > 0 and ahead < 62 and r.air_left <= 0:
			var pos := motion(o, clock + ahead/maxf(14,r.speed))
			if pos.y < 3 and absf(target-pos.x) < o.half + 2:
				return -5.4 if pos.x >= 0 else 5.4
	return target

func _launch(r: Dictionary, jump: Dictionary, speed: float) -> void:
	r.air_total = clampf(.55 + speed*.0125,.66,1.29)*jump.power
	r.air_left = r.air_total
	r.trick = false
	r.ring_hit = false
	r.hop_timer = 0.0
	r.drifting = false
	r.drift = 0.0
	r.drift_direction = 0.0
	r.hop = LIP

func _flight(sim: RefCounted, id: int, r: Dictionary, dt: float, pressed: bool) -> void:
	r.air_left = maxf(0,r.air_left-dt)
	var t: float = 1.0-r.air_left/r.air_total
	# Ballistic arc relative to the local road. Meet the downhill surface at t = 1.
	r.hop = (1-t)*(LIP + .5*26.0*r.air_total*r.air_total*t)
	if not r.trick and t < .65 and (pressed or (id >= sim.humans and t > .18 and id%3 != 0)):
		r.trick = true
		r.trick_at = t
		if id < sim.humans:
			sim.events.append({"kind":"info", "text":TRICKS[r.character].to_upper()+"!", "player":id})
	if r.air_left > 0: return
	var clean: bool = absf(r.angle) < .26 and r.stun <= 0 and r.bump_cooldown <= 0
	r.land = .32
	if clean:
		r.turbo = maxf(r.turbo, 2.25 if r.ring_hit else (1.55 if r.trick else .65))
		r.boost = minf(100,r.boost + (12 if r.trick else 4))
	if id < sim.humans:
		var message := "RING BOOST!" if r.ring_hit else ("TRICK BOOST!" if r.trick else "CLEAN LANDING!")
		sim.events.append({"kind":"boost" if clean else "info", "text":message if clean else "LAND STRAIGHT FOR TURBO", "player":id})
	r.trick = false

func step(sim: RefCounted, id: int, old: float, dt: float, pressed: bool) -> void:
	var r: Dictionary = sim.racers[id]
	var d := fposmod(r.distance, sim.track_length)
	var from := fposmod(old, sim.track_length)
	var t: float = (d-bridge.d)/bridge.span
	r.land = maxf(0,r.land-dt)
	r.rise = 0.0
	r.on_ramp = false
	if r.air_left > 0:
		_flight(sim,id,r,dt,pressed)
		if from < ring.d and d >= ring.d and r.air_left > 0:
			var delta := Vector2(r.lane-ring.lane, r.hop+1.45-ring.height)
			if delta.length() < 2.65:
				r.ring_hit = true
				r.boost = minf(100,r.boost+sim.BOOST_COST)
	elif t > 0 and t < 1:
		r.rise = deck(t,r.lane)
		var aligned := absf(r.lane-bridge_lane(t)) < 2.6
		if t < .12: r.upper = aligned
		elif not aligned: r.upper = false
		if r.upper:
			r.turbo = maxf(r.turbo,.16)
			if t >= .90 and from < bridge.d + bridge.span*.90:
				r.turbo = maxf(r.turbo,1.5)
				if id < sim.humans:
					sim.events.append({"kind":"boost","text":ROUTES[course].to_upper()+"!", "player":id})
	else:
		r.upper = false
		for jump in ramps:
			if jump.stage > sim.stage: continue
			var offset := absf(r.lane-jump.lane)
			if offset > WIDTH: continue
			var u: float = 1.0 + (d-jump.d)/RUN_UP
			if u >= 0 and u < 1:
				r.on_ramp = true
				r.rise = LIP*u*u*(1.0-smoothstep(WIDTH-.6,WIDTH,offset))
			if from < jump.d and d >= jump.d and offset <= WIDTH-.35:
				_launch(r,jump,r.speed)
				if id < sim.humans:
					sim.events.append({"kind":"takeoff","player":id})
				break
	for o in obstacles:
		if sim.stage < o.stage or from >= o.d or d < o.d: continue
		var pos := motion(o, sim.race_time)
		if absf(r.lane-pos.x) >= o.half + 1.45: continue
		var height: float = r.hop + r.rise - pos.y
		var clearance := 1.85 if o.kind in ["rock","drone","eraser"] else 1.05
		if height > clearance or height < -3.1: continue
		if r.shield <= 0:
			r.lap_clean = false
			r.turbo = 0.0
		sim._hit(id,.39,"WATCH THE "+str(o.kind).to_upper()+"!",.64)
