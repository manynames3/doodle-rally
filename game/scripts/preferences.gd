extends RefCounted

var values: Dictionary = {"master_volume": 0.7, "music_volume": 0.55, "effects_volume": 0.8, "reduced_motion": false, "auto_accelerate": false, "difficulty": 2, "graphics_quality": 0}
var records: Dictionary = {}
const TRACKS := 12
const CUPS := 4
# Best final cup place per "mode_cup_difficulty" key (1 = gold trophy).
var trophies: Dictionary = {}
# Best finishing place per "mode_track_difficulty" key.
var places: Dictionary = {}
var selected_character := 0
var selected_course := 1
var selected_mode := "cats"
var file_path := "user://rally_3d.cfg"
var enabled := true
var last_error := ""

func load_data() -> void:
	if not enabled: return
	var config := ConfigFile.new()
	if config.load(file_path) != OK: return
	for key in values:
		var value: Variant = config.get_value("settings", key, values[key])
		if key in ["master_volume", "music_volume", "effects_volume"]:
			if (value is float or value is int) and is_finite(float(value)): values[key] = clampf(float(value), 0, 1)
		elif key == "difficulty":
			# Older saves used 0/1/2 for Cozy/Club/Fast. Fast is the new Easy;
			# keep its saved records and make retired slower choices Easy too.
			if value is int: values[key] = clampi(value, 2, 4)
		elif key == "graphics_quality":
			if value is int: values[key] = clampi(value, 0, 2)
		elif value is bool: values[key] = value
	selected_character = clampi(int(config.get_value("racer", "character", 0)), 0, 7)
	selected_course = clampi(int(config.get_value("racer", "course", 1)), 0, TRACKS - 1)
	selected_mode = "minecraft" if str(config.get_value("racer", "mode", "cats")) == "minecraft" else "cats"
	for difficulty in range(2, 5):
		for mode in ["cats", "minecraft"]:
			for course in range(TRACKS):
				var key := "%s_%d_%d" % [mode, course, difficulty]
				var value: Variant = config.get_value("records", key, -1.0)
				if (value is float or value is int) and is_finite(float(value)) and float(value) > 0:
					records[key] = float(value)
				var place: Variant = config.get_value("places", key, 0)
				if place is int and place >= 1 and place <= 8: places[key] = place
			for cup in range(CUPS):
				var cup_key := "%s_%d_%d" % [mode, cup, difficulty]
				var trophy: Variant = config.get_value("trophies", cup_key, 0)
				if trophy is int and trophy >= 1 and trophy <= 8: trophies[cup_key] = trophy

func save_data() -> bool:
	if not enabled: return true
	var config := ConfigFile.new()
	for key in values: config.set_value("settings", key, values[key])
	for key in records: config.set_value("records", key, records[key])
	for key in places: config.set_value("places", key, places[key])
	for key in trophies: config.set_value("trophies", key, trophies[key])
	config.set_value("racer", "character", selected_character)
	config.set_value("racer", "course", selected_course)
	config.set_value("racer", "mode", selected_mode)
	var temporary := file_path + ".tmp"
	var result := config.save(temporary)
	if result == OK: result = DirAccess.rename_absolute(temporary, file_path)
	last_error = "" if result == OK else "Could not save preferences on this Mac."
	return result == OK

func best(course: int, difficulty: int, mode: String = "cats") -> float:
	return float(records.get("%s_%d_%d" % [mode, course, difficulty], -1.0))

func record(course: int, difficulty: int, seconds: float, mode: String = "cats") -> bool:
	if course < 0 or course >= TRACKS or difficulty < 2 or difficulty > 4 or mode not in ["cats", "minecraft"] or not is_finite(seconds) or seconds <= 0:
		return false
	var key := "%s_%d_%d" % [mode, course, difficulty]
	var previous := float(records.get(key, INF))
	if seconds >= previous: return false
	records[key] = seconds
	save_data()
	return true

## Saves a better finishing place. Returns true when it improved.
func record_place(course: int, difficulty: int, place: int, mode: String = "cats") -> bool:
	var key := "%s_%d_%d" % [mode, course, difficulty]
	if course < 0 or course >= TRACKS or place < 1 or place > 8: return false
	if place >= int(places.get(key, 9)): return false
	places[key] = place
	save_data()
	return true

func best_place(course: int, difficulty: int, mode: String = "cats") -> int:
	return int(places.get("%s_%d_%d" % [mode, course, difficulty], 0))

func record_trophy(cup: int, difficulty: int, place: int, mode: String = "cats") -> bool:
	var key := "%s_%d_%d" % [mode, cup, difficulty]
	if cup < 0 or cup >= CUPS or place < 1 or place > 8: return false
	if place >= int(trophies.get(key, 9)): return false
	trophies[key] = place
	save_data()
	return true

func trophy(cup: int, difficulty: int, mode: String = "cats") -> int:
	return int(trophies.get("%s_%d_%d" % [mode, cup, difficulty], 0))

## Cup 0 is always open; each later cup opens after a podium finish (top 3)
## in the cup before it, on any difficulty.
func cup_unlocked(cup: int, mode: String = "cats") -> bool:
	if cup <= 0: return true
	for difficulty in range(2, 5):
		var place := trophy(cup - 1, difficulty, mode)
		if place >= 1 and place <= 3: return true
	return false

func track_unlocked(course: int, mode: String = "cats") -> bool:
	return cup_unlocked(course / 3, mode)
