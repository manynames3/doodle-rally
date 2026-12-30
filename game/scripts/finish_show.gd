extends Control
## Owns its entire transition so restarting a race also cancels the animation.
const FONT := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const NAVY := Color("101d37")
const GOLD := Color("ffd442")
const PAPER := Color("fff7e3")
const COLORS := [GOLD, PAPER, Color("43e5f0"), Color("ff6854"), Color("f282b5")]

var elapsed := 0.0
var caption := ""
var reduced := false

func reveal(container: Control, title: String, reduced_motion: bool) -> void:
	caption = title
	reduced = reduced_motion
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.move_child(self, 1)
	if reduced:
		set_process(false)
		return
	var center: Control = container.get_child(2)
	center.modulate.a = 0
	var reveal_tween := center.create_tween()
	reveal_tween.tween_interval(.68)
	reveal_tween.tween_property(center, "modulate:a", 1.0, .24)

func _process(dt: float) -> void:
	elapsed += dt
	queue_redraw()
	if elapsed >= 3.4: set_process(false)

func _draw() -> void:
	# A permanent pair of checker strips frames the results, away from the buttons.
	for side in [0, 1]:
		for i in range(ceili(size.y / 23)):
			draw_rect(Rect2(side * (size.x-46) + (i%2)*23, i*23, 23, 23), Color(1,1,1,.12))
	if reduced: return
	if elapsed < .72:
		var offset := smoothstep(0,.17,elapsed) + smoothstep(.51,.72,elapsed) - 1
		var x := size.x * offset
		var y := size.y * .5
		draw_set_transform(Vector2(size.x*.5+x,y),-.045)
		draw_rect(Rect2(-size.x*.6,-82,size.x*1.2,164),NAVY)
		for i in range(-ceili(size.x/40),ceili(size.x/40)+1):
			for j in 2:
				draw_rect(Rect2(i*22,-82+j*143,22,22),GOLD if (i+j)%2 == 0 else PAPER)
		draw_string(FONT, Vector2(-size.x*.5,32),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x,91,GOLD)
	if elapsed > 3.4: return
	# Deterministic confetti along the sides. No random draws from race physics.
	for i in 92:
		var t := elapsed - .018*(i%53)
		if t<0: continue
		var dir := 1.0 if i%2==0 else -1.0
		var x := (0.0 if dir>0 else size.x) + dir*(65+i*59%310)*t
		var y := size.y*(.65+.24*sin(i*3.1)) - (490+i*83%490)*t + 420*t*t
		draw_set_transform(Vector2(x,y),t*6+i)
		draw_rect(Rect2(-5,-3,10,7+5*sin(i+t*9)),COLORS[i%COLORS.size()])
