extends Node3D
## Opaque vertex-painted geometry. Each rigid piece is one draw, and a single
## stage mask serves every camera. The race clock drives all moving hitboxes.
const INK := Color("182744")
const WHITE := Color("fffae5")
const GOLD := Color("ffbd24")
const RED := Color("fc4352")
const MINT := Color("32ffe1")
const SURFACES := [Color("ec9949"),Color("8b5132"),Color("413570"),Color("cb7b48")]
const TRIM := [Color("1ba8bc"),Color("e63535"),Color("f441b7"),Color("137fa5")]
var road: Node3D
var plan: RefCounted
var paint := StandardMaterial3D.new()
var mesh := SurfaceTool.new()
var _parts := {}
var movers: Array[Dictionary] = []
var finale: MeshInstance3D
var anchor := Vector3.ZERO

func build(world: Node3D, sim: RefCounted) -> void:
	road = world
	plan = sim.adventure
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = .63
	for ramp in plan.ramps:
		_start(road.sample(ramp.d))
		_ramp(ramp)
		var launch := _finish("Launch")
		if ramp.stage == 3: finale = launch
	_start(road.sample(plan.ring.d))
	_ring()
	_finish("SkyRing")
	_start(road.sample(plan.bridge.d))
	_high_road()
	_finish("HighRoad")
	for o in plan.obstacles:
		_start(Vector3.ZERO)
		_model(o.kind)
		var body := _finish(o.kind.capitalize())
		_start(Vector3.ZERO)
		# A target that stays on the ground even when the object bounces.
		_oval(Vector3.ZERO, Vector3(o.half+.35,.035,1.42),INK)
		for side in [-1,1]:
			_box(Vector3(side*(o.half+.14),.06,0),Vector3(.34,.08,1.65),RED)
			_box(Vector3(side*(o.half+.14),.105,.24),Vector3(.34,.03,.32),WHITE)
		var target := _finish("Shadow")
		movers.append({"body":body, "target":target, "event":o})
	_parts.clear()
	update_course(sim)

func update_course(sim: RefCounted) -> void:
	finale.visible = sim.stage == 3
	for piece in movers:
		var o: Dictionary = piece.event
		var active: bool = sim.stage >= o.stage
		piece.body.visible = active
		piece.target.visible = active
		if not active: continue
		var pos: Vector2 = plan.motion(o,sim.race_time)
		var placement := Transform3D(road.frame(o.d),road.sample(o.d,pos.x)+Vector3.UP*.16)
		piece.target.transform = placement
		var roll := Basis.IDENTITY
		match o.kind:
			"rock": roll = Basis(Vector3.BACK,-pos.x*.94)
			"pencil","log": roll = Basis(Vector3.RIGHT,-sim.race_time*2.3)
			"drone","crab": roll = Basis(Vector3.UP,.22*sin(sim.race_time*2.8))
			"eraser": roll = Basis(Vector3.BACK,.15*sin(sim.race_time*4))
		var y: float = {"rock":1.19,"log":.72,"pencil":.62,"wave":.6,"crab":.74,
			"laser":.78,"drone":.93,"eraser":.83}[o.kind]
		piece.body.transform = placement * Transform3D(roll,Vector3.UP*(y+pos.y))

func _start(center: Vector3) -> void:
	anchor = center
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(paint)

func _finish(label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	mesh.index()
	node.mesh = mesh.commit()
	mesh.clear()
	node.position = anchor
	node.visibility_range_end = 300
	node.visibility_range_end_margin = 20
	add_child(node)
	return node

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.y < 0: n = -n
	mesh.set_normal(n)
	mesh.set_color(color.srgb_to_linear())
	# Godot uses clockwise triangles on front faces.
	var order := [a,c,b,a,d,c] if (b-a).cross(c-a).y > 0 else [a,b,c,a,c,d]
	for v: Vector3 in order: mesh.add_vertex(v-anchor)

func _solid(shape: PrimitiveMesh, at: Vector3, color: Color, basis: Basis) -> void:
	var arrays := shape.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis := basis.inverse().transposed()
	mesh.set_color(color.srgb_to_linear())
	for i in indices:
		mesh.set_normal((normal_basis * normals[i]).normalized())
		mesh.add_vertex(at + basis*vertices[i] - anchor)

func _box(at: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	if not _parts.has("box"): _parts.box = BoxMesh.new()
	_solid(_parts.box,at,color,basis*Basis.from_scale(size))

func _oval(at: Vector3, radii: Vector3, color: Color) -> void:
	if not _parts.has("ball"):
		var shape := SphereMesh.new()
		shape.rings = 6
		shape.radial_segments = 12
		_parts.ball = shape
	_solid(_parts.ball,at,color,Basis.from_scale(radii*2))

func _beam(a: Vector3,b: Vector3,radius: float,color: Color, end_radius := -1.) -> void:
	var ratio := 1.0 if end_radius < 0 else end_radius/radius
	if not _parts.has(ratio):
		var shape := CylinderMesh.new()
		shape.radial_segments = 10
		shape.rings = 0
		shape.height = 1
		shape.top_radius = ratio
		shape.bottom_radius = 1
		_parts[ratio] = shape
	var basis := Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	_solid(_parts[ratio],(a+b)*.5,color,basis*Basis.from_scale(Vector3(radius,a.distance_to(b),radius)))

func _ring() -> void:
	var goal: Dictionary = plan.ring
	var center: Vector3 = road.sample(goal.d,goal.lane)+Vector3.UP*goal.height
	var frame: Basis = road.frame(goal.d)
	for i in 32:
		var a := Vector3(cos(TAU*i/32.),sin(TAU*i/32.),0)
		var b := Vector3(cos(TAU*(i+1)/32.),sin(TAU*(i+1)/32.),0)
		_beam(center+frame*(a*4.18),center+frame*(b*4.18),.29,GOLD if i%8 < 6 else WHITE)
		_beam(center+frame*(a*4.47),center+frame*(b*4.47),.13,INK)
		if i%8 == 0:
			_oval(center+frame*(a*4.18),Vector3.ONE*.4,WHITE)
	# Two triangular tips silhouette the ring against the sky.
	for side in [-1.,1.]:
		var tip: Vector3 = center + frame*Vector3(side*3.32,5.18,0)
		for x in [1.38,3.7]:
			_beam(center+frame*Vector3(x*side,sqrt(4.18*4.18-x*x),0),tip,.24,GOLD)

func _ramp(r: Dictionary) -> void:
	var gold := GOLD if r.stage == 1 else Color("ff5068")
	var face: Color = SURFACES[plan.theme]
	# Painted run-in marks stay visible beside the kart on a blind approach.
	for i in 6:
		var d: float = r.d-plan.RUN_UP-2.6-i*3.9
		for side in [-1.,1.]:
			var p: Vector3 = road.sample(d,r.lane+side*2.68)+Vector3.UP*.11
			_box(p,Vector3(.58,.04,2.63),INK,road.frame(d))
			_box(p+Vector3.UP*.03,Vector3(.35,.04,2.44),gold,road.frame(d))
	var cuts := [-3.25,-2.94,-2.62,2.62,2.94,3.25]
	for i in 12:
		var a: float = r.d-plan.RUN_UP+i
		var b := a+1
		var low: float = .12 + plan.LIP*pow(i/12.,2)
		var high: float = .12 + plan.LIP*pow((i+1)/12.,2)
		for j in 5:
			var x: float = r.lane+cuts[j]
			var y: float = r.lane+cuts[j+1]
			var col: Color = [INK, gold if i%2 else WHITE, face if i%2 else face.lightened(.12), gold if i%2 else WHITE, INK][j]
			_quad(road.sample(a,x)+Vector3.UP*low,road.sample(a,y)+Vector3.UP*low,
				road.sample(b,y)+Vector3.UP*high,road.sample(b,x)+Vector3.UP*high,col)
		for side in [-1,1]:
			var x: float = r.lane+side*3.25
			var p: Vector3 = road.sample(a,x)
			var q: Vector3 = road.sample(b,x)
			_quad(p,p+Vector3.UP*low,q+Vector3.UP*high,q,INK)
		if i in [3,6,9]:
			var frame: Basis = road.frame(a)*Basis(Vector3.RIGHT,atan(.03*i))
			var pos: Vector3 = road.sample(a,r.lane)+Vector3.UP*(low+.085)
			_arrows(pos,frame,gold)
	var lip: Vector3 = road.sample(r.d,r.lane)
	var basis: Basis = road.frame(r.d)
	_box(lip+Vector3.UP*1.08,Vector3(6.52,2.2,.21),INK,basis)
	_box(lip+Vector3.UP*2.23,Vector3(6.6,.16,.36),gold,basis)
	for side in [-1,1]:
		var post: Vector3 = lip+basis.x*side*3.21
		_beam(post,post+Vector3.UP*3.24,.13,INK)
		_oval(post+Vector3.UP*3.24,Vector3.ONE*.24,gold)
		_box(post+Vector3.UP*2.87,Vector3(.28,.38,.28),WHITE,basis)
		_beam(post+Vector3.UP*3.2,post+Vector3.UP*5.15,.075,INK)
		for j in 2:
			for k in 3:
				var flag: Vector3 = post + Vector3.UP*(4.9-j*.42)-basis.x*side*(.21+.42*k)
				_box(flag,Vector3(.425,.425,.1),gold if (j+k)%2 else INK,basis)

func _arrows(p: Vector3, frame: Basis, color: Color) -> void:
	for side in [-1,1]:
		var angle := Basis(Vector3.UP,-side*.48)
		var center: Vector3 = p+frame.x*side*1.02
		_box(center,Vector3(2.62,.08,1.18),INK,frame*angle)
		_box(center+frame.y*.06,Vector3(2.41,.07,.78),color,frame*angle)

func _deck_point(t: float, lane: float) -> Vector3:
	var b: Dictionary = plan.bridge
	return road.sample(b.d+t*b.span,lane)+Vector3.UP*(.12+plan.deck(t,lane))

func _high_road() -> void:
	var b: Dictionary = plan.bridge
	var trim: Color = TRIM[plan.theme]
	var wood: Color = SURFACES[plan.theme]
	var side: float = b.side
	var prev := Vector3.ZERO
	var divisions := 56
	var lanes := [0.,1.,2.,3.,3.42,7.65,8.,8.42]
	for i in divisions+1:
		var t := float(i)/divisions
		var d: float = b.d+b.span*t
		var frame: Basis = road.frame(d)
		var edge := _deck_point(t,8.42*side)
		if i > 0:
			var before := float(i-1)/divisions
			for k in lanes.size()-1:
				var a: float = lanes[k]*side
				var c: float = lanes[k+1]*side
				var col: Color = [INK,trim,INK,MINT,wood if i%2 else wood.lightened(.12),MINT,INK][k]
				_quad(_deck_point(before,a),_deck_point(before,c),_deck_point(t,c),_deck_point(t,a),col)
			_quad(prev,edge,road.sample(d,8.42*side),road.sample(d-b.span/divisions,8.42*side),INK)
			_beam(prev+Vector3.UP*.6,edge+Vector3.UP*.6,.13,WHITE if i%4<2 else trim)
		prev = edge
		if i%4 == 0: _beam(edge,edge+Vector3.UP*.8,.16,INK)
		if i in [4,10,20,30,40,50]:
			var lane: float = plan.bridge_lane(t)
			var path := (_deck_point(t+.01,lane)-_deck_point(t-.01,lane)).normalized()
			_arrows(_deck_point(t,lane)+Vector3.UP*.17,Basis.looking_at(path,Vector3.UP),MINT)
		if i in [12,44]:
			# Open portals have full clearance even above an eight-kart pack.
			for sign_side in [-1,1]:
				var foot: Vector3 = road.sample(d,9.6*sign_side)
				_box(foot+Vector3.UP*6.8,Vector3(.84,14.6,.84),trim,frame)
				for h in [5,10,13]:
					_box(foot+Vector3.UP*h,Vector3(1.0,.48,1.0),WHITE,frame)
				_oval(foot+Vector3.UP*14.3,Vector3.ONE*.55,GOLD)
			var cap: Vector3 = road.sample(d)+Vector3.UP*12
			_box(cap,Vector3(20,.94,.92),INK,frame)
			_box(cap+frame.z*.5,Vector3(18,.27,.15),MINT,frame)
		if i >= 12 and i <= 44:
			var cable: Vector3 = road.sample(d,9.6*side)+Vector3.UP*(7.3+6.2*pow((i-28)/16.,2))
			if i > 12:
				var last: Vector3 = road.sample(d-b.span/divisions,9.6*side)+Vector3.UP*(7.3+6.2*pow((i-29)/16.,2))
				_beam(last,cable,.18,trim)
			if i%4 == 0: _beam(edge,cable,.065,WHITE)

func _model(kind: String) -> void:
	var x := Vector3.RIGHT
	match kind:
		"pencil":
			_beam(-x*1.6,x*1.26,.6,GOLD)
			_beam(-x*2.3,-x*1.73,.61,RED)
			_beam(-x*1.79,-x*1.46,.63,WHITE)
			_beam(x*1.25,x*2.07,.6,Color("ffcd9b"),.16)
			_beam(x*2.05,x*2.38,.18,INK,.01)
			for i in 6:
				var stripe := Basis(Vector3.RIGHT,i*PI/3)
				_box(stripe.z*.574,Vector3(2.72,.078,.055),Color("ef732a"),stripe)
		"eraser":
			_box(Vector3.ZERO,Vector3(2.92,1.64,1.32),RED)
			_box(Vector3(.4,0,0),Vector3(1.98,1.69,1.4),WHITE)
			_box(Vector3(.4,0,0),Vector3(1.62,1.72,1.43),Color("2874ef"))
			_eyes(.38,.04,.74)
		"log":
			_beam(-x*2.25,x*2.25,.72,Color("803927"))
			for side in [-1,1]:
				_beam(x*side*2.25,x*side*2.29,.59,Color("ffa459"))
				_beam(x*side*1.34,x*side*1.67,.755,GOLD)
				_beam(x*side*1.08,x*side*1.25,.752,WHITE)
		"rock":
			_oval(Vector3.ZERO,Vector3(1.3,1.24,1.18),Color("675367"))
			for i in 6:
				_oval(Basis(Vector3.BACK,i*PI/3).x*.83, Vector3(.52,.43,.78),Color("947884"))
			_eyes(0,.16,1.14)
		"drone":
			_oval(Vector3.ZERO,Vector3(1.32,.88,.93),Color("bf49ef"))
			_oval(Vector3(0,.11,.58),Vector3(1.09,.55,.53),INK)
			for side in [-1,1]:
				_box(Vector3(.43*side,.11,1.08),Vector3(.27,.42,.1),MINT)
				_beam(x*side*1.16+Vector3.UP*.24,x*side*1.16+Vector3.DOWN*.6,.35,WHITE)
		"laser":
			_box(Vector3.ZERO,Vector3(4.54,.72,.6),INK)
			_box(Vector3(0,0,.31),Vector3(4.35,.36,.1),RED)
			_box(Vector3(0,0,.37),Vector3(4.35,.12,.1),WHITE)
			for side in [-1,1]: _box(x*2.05*side,Vector3(.43,1.45,.86),RED)
		"crab":
			_oval(Vector3.ZERO,Vector3(1.08,.69,.88),RED)
			for side in [-1,1]:
				for z in [-.48,0,.48]:
					_beam(Vector3(side*.48,-.18,z),Vector3(side*1.22,-.74,z),.14,Color("ee6137"))
				_oval(Vector3(side*1.22,.53,0),Vector3(.4,.47,.4),RED)
			_eyes(0,.55,.57)
		"wave":
			for i in 7:
				var at := Vector3((i-3)*.62,.16*cos(i*1.9),0)
				_oval(at,Vector3(.68,.8,.72),Color("1eace9"))
				_oval(at+Vector3(0,.57,.24),Vector3(.54,.36,.6),WHITE)

func _eyes(x: float,y: float,z: float) -> void:
	for side in [-1,1]:
		var p := Vector3(x+side*.36,y,z)
		_oval(p,Vector3(.26,.32,.22),WHITE)
		_oval(p+Vector3(0,0,.13),Vector3(.15,.22,.15),INK)
		_oval(p+Vector3(-.04,.09,.26),Vector3.ONE*.055,WHITE)
