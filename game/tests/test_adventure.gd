extends SceneTree
## Exercise the real road and physics without needing a window or a player save.
const World = preload("res://scripts/track_world.gd")
const Sim = preload("res://scripts/race_sim.gd")
const DT := 1.0/60
var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)

func place(sim: RefCounted, d: float, lane: float, speed := 38.0) -> Dictionary:
	sim.setup(sim.world,0,2,"cats",-1,0)
	var r: Dictionary = sim.racers[0]
	r.distance = d
	r.lane = lane
	r.speed = speed
	return r

func _initialize() -> void:
	var paths := {}
	for course in 15:
		var w := World.new()
		w._track = course
		w._course = w.Data.THEME[course]
		w._reverse = w.Data.REVERSED[course]
		w._make_curve()
		w.adventure = w.CourseEvents.new(course,w.length,w._course)
		var plan: RefCounted = w.adventure
		plan.populate(w)
		var key := str(World.outline(course))
		check(not paths.has(key),"Unique route %d"%course)
		paths[key] = true
		var sim := Sim.new()
		sim.setup(w,0,2,"cats",-1,0)
		var jump: Dictionary = plan.ramps[plan.ring_index]
		var r := place(sim,jump.d-.1,plan.ring.lane)
		r.boost = 0.0
		sim.tick(DT,{"throttle":1.0})
		check(r.air_left > 0 and r.hop >= 2,"Launch %d"%course)
		var duration: float = r.air_total
		for tick in 115:
			var steer := clampf(.35*(plan.ring.lane-r.lane)-3.5*r.angle,-1,1)
			sim.tick(DT,{"throttle":1.0,"steer":steer,"drift":tick==5})
			if tick == 6: check(r.trick and not r.drifting,"Trick %d"%course)
			if r.air_left == 0: break
		check(r.ring_hit and r.boost >= 30,"Reachable ring %d"%course)
		check(r.land > 0 and r.hop == 0 and r.turbo > 0,"Landing boost %d"%course)
		r = place(sim,jump.d-.1,jump.lane,18.0)
		sim.tick(DT,{"throttle":1.0})
		check(r.air_total > 0 and r.air_total < duration,"Speed-dependent air %d"%course)
		sim.tick(DT,{"reset":true})
		check(r.air_left == 0 and r.hop == 0,"Recover on road %d"%course)
		var b: Dictionary = plan.bridge
		r = place(sim,b.d-.1,plan.bridge_lane(0))
		for tick in 260:
			var t: float = clampf((r.distance-b.d)/b.span,0,1)
			var steer := clampf(.32*(plan.bridge_lane(t+.12)-r.lane)-3.3*r.angle,-1,1)
			sim.tick(DT,{"throttle":1.0,"steer":steer})
			if t >= 1: break
		check(r.rise == 0 and r.turbo > .5,"High route reward %d"%course)
		r = place(sim,b.d+b.span*.45,-b.side*4)
		sim.tick(DT,{"throttle":1.0})
		check(r.rise == 0 and not r.upper and r.turbo == 0,"Low road stays open %d"%course)
		var last: Dictionary = plan.ramps[2]
		r = place(sim,last.d-.1,last.lane)
		sim.tick(DT,{"throttle":1.0})
		check(r.air_left == 0,"Finale dormant %d"%course)
		for lap in [2,3]:
			r.lap = lap
			r.distance = (lap-1)*w.length+2
			sim.tick(DT,{"throttle":1.0})
			check(sim.stage == lap,"Course phase %d/%d"%[course,lap])
		r.distance = w.length*2+last.d-.1
		sim.tick(DT,{"throttle":1.0})
		check(r.air_left > 0,"Finale launch %d"%course)
		for o in plan.obstacles:
			for shield in [false,true]:
				var clock: float = (TAU*4-o.phase)/o.rate
				var pos: Vector2 = plan.motion(o,clock)
				r = place(sim,o.d-.1,pos.x)
				sim.race_time = clock-DT
				sim.stage = o.stage
				r.shield = 1.0 if shield else 0.0
				sim.tick(DT,{"throttle":1.0})
				check(r.shield == 0 and (r.stun == 0) == shield,"Collision %d %s shield=%s"%[course,o.kind,shield])
		w.free()
	print("COURSE QA ",checks," checks, ",failed," failed")
	quit(1 if failed else 0)
