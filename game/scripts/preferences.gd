extends RefCounted

var values: Dictionary = {"master_volume": 0.7, "music_volume": 0.55, "effects_volume": 0.8, "reduced_motion": false, "auto_accelerate": false, "difficulty": 2, "graphics_quality": 0, "key_bindings": {}, "paint": 0}
## Actions whose main keyboard key can be changed in How to play.
const REBINDABLE := ["r_gas", "r_brake", "r_left", "r_right", "r_drift", "r_item", "r_boost", "r_look", "r_reset"]
var records: Dictionary = {}
const TRACKS := 15
const CUPS := 5
const Data = preload("res://scripts/rally_data.gd")
# Best final cup place per "mode_cup_difficulty" key (1 = gold trophy).
var trophies: Dictionary = {}
# Best finishing place per "mode_track_difficulty" key.
var places: Dictionary = {}
# Best time-trial time per "mode_track" key; its ghost is saved beside it.
var trial_records: Dictionary = {}
# Original times continue to count for rewards. Keep the old ghost files intact
# and start separate pace comparisons for the new courses.
var prior_trials: Dictionary = {}
var prior_races: Dictionary = {}
var skill_records: Dictionary = {}
const GHOST_RATE := 60
const GHOST_MAX_SAMPLES := 4 * 60 * 900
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
		elif key == "paint":
			if value is int: values[key] = clampi(value, 0, Data.PAINTS.size() - 1)
		elif key == "key_bindings":
			var bindings := {}
			if value is Dictionary:
				for action in value:
					if action in REBINDABLE and value[action] is int and value[action] > 0 and value[action] < 0x1000000 and value[action] != KEY_ESCAPE:
						bindings[action] = value[action]
			values[key] = bindings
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
					prior_races[key] = float(value)
					if course in [1,3,7]: records[key] = float(value)
				var current: Variant = config.get_value("adventure_records",key,-1.0)
				if (current is float or current is int) and is_finite(float(current)) and current > 0:
					records[key] = float(current)
				if difficulty == 2:
					var trial_key := "%s_%d" % [mode, course]
					var skill: Variant = config.get_value("skills", trial_key, 0)
					if skill is int and skill > 0: skill_records[trial_key] = skill
					var trial: Variant = config.get_value("trial", trial_key, -1.0)
					if (trial is float or trial is int) and is_finite(float(trial)) and float(trial) > 0: prior_trials[trial_key] = float(trial)
					trial = config.get_value("adventure_trial",trial_key,-1.0)
					if (trial is float or trial is int) and is_finite(float(trial)) and float(trial) > 0: trial_records[trial_key] = float(trial)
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
	for key in prior_races: config.set_value("records",key,prior_races[key])
	for key in records: config.set_value("adventure_records",key,records[key])
	for key in places: config.set_value("places", key, places[key])
	for key in trophies: config.set_value("trophies", key, trophies[key])
	for key in skill_records: config.set_value("skills", key, skill_records[key])
	for key in prior_trials: config.set_value("trial",key,prior_trials[key])
	for key in trial_records: config.set_value("adventure_trial",key,trial_records[key])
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

## A cup opens after a podium finish (top 3), on any difficulty, in the cup
## named by Data.CUP_UNLOCKED_BY; the first cup is always open.
func cup_unlocked(cup: int, mode: String = "cats") -> bool:
	if cup <= 0 or cup >= CUPS: return cup == 0
	var key_cup: int = Data.CUP_UNLOCKED_BY[cup]
	if key_cup < 0: return true
	for difficulty in range(2, 5):
		var place := trophy(key_cup, difficulty, mode)
		if place >= 1 and place <= 3: return true
	return false

func track_unlocked(course: int, mode: String = "cats") -> bool:
	return cup_unlocked(course / 3, mode)

func trial_best(course: int, mode: String = "cats") -> float:
	return float(trial_records.get("%s_%d" % [mode, course], -1.0))

## Saves a faster time-trial run and its ghost. Returns true when it improved.
func record_trial(course: int, seconds: float, character: int, samples: PackedFloat32Array, mode: String = "cats") -> bool:
	if course < 0 or course >= TRACKS or not is_finite(seconds) or seconds <= 0: return false
	var key := "%s_%d" % [mode, course]
	if seconds >= float(trial_records.get(key, INF)): return false
	trial_records[key] = seconds
	if not save_data() or not enabled: return true
	var saved := false
	if samples.size() >= 8 and samples.size() % 4 == 0 and samples.size() <= GHOST_MAX_SAMPLES:
		var file := FileAccess.open(_ghost_path(course, mode), FileAccess.WRITE)
		if file:
			file.store_var({"character": character, "time": seconds, "samples": samples})
			file.flush()
			saved = file.get_error() == OK
	if not saved: last_error = "Time saved, but the ghost could not be saved."
	return true

## The saved ghost run, or an empty dictionary. Every field is checked, since
## the file lives in the user's folder and could be damaged or edited.
func load_ghost(course: int, mode: String = "cats") -> Dictionary:
	if not enabled or not FileAccess.file_exists(_ghost_path(course, mode)): return {}
	var file := FileAccess.open(_ghost_path(course, mode), FileAccess.READ)
	if file == null: return {}
	var data: Variant = file.get_var(false)
	if not data is Dictionary: return {}
	# Ignore an older ghost if a faster run could not be written to disk.
	var time: Variant = data.get("time")
	if not (time is float or time is int) or not is_equal_approx(float(time), trial_best(course, mode)): return {}
	var samples: Variant = data.get("samples")
	var character: Variant = data.get("character")
	if not samples is PackedFloat32Array or not character is int: return {}
	if samples.size() < 8 or samples.size() % 4 != 0 or samples.size() > GHOST_MAX_SAMPLES or character < 0 or character > 7: return {}
	return {"character": character, "samples": samples}

func _ghost_path(course: int, mode: String) -> String:
	return file_path.get_base_dir().path_join("adventure_ghost_%s_%d.bin" % [mode, course])

func record_skill(course: int, count: int, mode: String) -> void:
	if course < 0 or course >= TRACKS or mode not in ["cats", "minecraft"]: return
	var key := "%s_%d" % [mode, course]
	if count > int(skill_records.get(key, 0)):
		skill_records[key] = count
		save_data()

# Derive two stars from existing saves, so earlier podiums and trials count.
func _award_time(course: int, mode: String) -> float:
	var time := trial_best(course,mode)
	var previous := float(prior_trials.get("%s_%d" % [mode,course], -1.0))
	return previous if previous > 0 and (time < 0 or previous < time) else time

func stars(course: int, mode: String) -> Array[bool]:
	var podium := false
	for level in range(2, 5):
		var place := best_place(course, level, mode)
		if place >= 1 and place <= 3: podium = true
	var time := _award_time(course, mode)
	var count := int(skill_records.get("%s_%d" % [mode, course], 0))
	return [podium, count >= int(Data.CHALLENGES[course][1]), time > 0 and time <= Data.TRIAL_TARGET[course]]

func star_total(mode: String) -> int:
	var total := 0
	for track in TRACKS:
		total += stars(track, mode).count(true)
	return total

## Paint unlocks follow trophies and records already saved, in any mode.
func paint_unlocked(paint: int) -> bool:
	if Data.STAR_PAINTS.has(paint):
		return maxi(star_total("cats"), star_total("minecraft")) >= int(Data.STAR_PAINTS[paint])
	match paint:
		0: return true
		1:
			for place in trophies.values():
				if int(place) == 1: return true
			return false
		2: return cup_unlocked(3, "cats") or cup_unlocked(3, "minecraft")
		3:
			for mode in ["cats", "minecraft"]:
				var all_set := true
				for course in range(TRACKS):
					if _award_time(course, mode) < 0: all_set = false
				if all_set: return true
			return false
	return false

## The chosen paint if it is still earned, otherwise the racer's own colour.
func active_paint() -> int:
	var paint := int(values.get("paint", 0))
	return paint if paint_unlocked(paint) else 0
