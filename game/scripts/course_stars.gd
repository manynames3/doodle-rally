extends HBoxContainer
## Same three objectives on the postcard and the finish screen. Draw the stars
## directly so a missing font glyph never hides a player's progress.
const Data = preload("res://scripts/rally_data.gd")
const TYPE = preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const GOLD := Color("ffdb58")

func _init(course: int, earned: Array, large := false) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 24 if large else 12)
	var names := ["Podium", Data.skill_label(course), "Trial " + Data.target_label(course)]
	for i in 3:
		var slot := HBoxContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_constant_override("separation", 6)
		add_child(slot)
		var star := Control.new()
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.custom_minimum_size = Vector2.ONE * (26 if large else 18)
		star.draw.connect(_draw_star.bind(star, earned[i]))
		slot.add_child(star)
		var label := Label.new()
		label.text = names[i].to_upper()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", TYPE)
		label.add_theme_font_size_override("font_size", 24 if large else 18)
		label.add_theme_color_override("font_color", GOLD if earned[i] else Color("edf1ff"))
		slot.add_child(label)

func _draw_star(star: Control, earned: bool) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var radius := star.size.x * (0.53 if i % 2 == 0 else 0.26)
		points.append(star.size * 0.5 + Vector2.UP.rotated(i * TAU / 10.0) * radius)
	if earned: star.draw_colored_polygon(points, GOLD)
	points.append(points[0])
	star.draw_polyline(points, GOLD if earned else Color("a5b6d4"), 1.8, true)
