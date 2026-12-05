extends RefCounted

const NAMES := ["Zizi", "Luna", "Milo", "Biscuit", "Mochi", "Pumpkin", "Mak-Doong", "Nori"]
const STYLES := ["All-rounder", "Balanced", "Speedster", "Power", "Drifter", "Trickster", "Technical", "Technical"]
const COLORS := [Color("ed4b45"), Color("38b9ef"), Color("f16dab"), Color("ffa52c"), Color("a065ed"), Color("6ddd72"), Color("f8d74e"), Color("efbf3c")]
# Fifteen tracks: four scenery themes (0 desk, 1 alpine quarry, 2 neon city,
# 3 seaside), each on three road layouts, plus reversed runs. Track id = index.
const COURSES := ["Desktop Dojo", "Block Quarry", "Glitch Core",
	"Eraser Esses", "Pinecone Pass", "Neon Switchback",
	"Sticky Note Sprint", "Lakeside Sweep", "Packet Drift",
	"Eraser Rewind", "Lakeside Rewind", "Neon Rewind",
	"Sandcastle Shore", "Palm Bay Loop", "Lighthouse Sprint"]
const TAGLINES := ["Draw. Race. Repeat.", "Climb higher. Go further.", "Warp. Drift. Survive.",
	"Zig, zag, no smudges.", "Tight turns, tall pines.", "Every corner a light show.",
	"Long sweeps, quick notes.", "Big bends by the water.", "Fast lines, low latency.",
	"The esses, backwards.", "The sweep, the other way.", "The switchback, flipped.",
	"Sun, sand, full throttle.", "Palms on every bend.", "Race the tide home."]
const THEME := [0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2, 3, 3, 3]
const LAYOUT := [0, 0, 0, 1, 1, 1, 2, 2, 2, 1, 2, 1, 0, 1, 2]
const REVERSED := [false, false, false, false, false, false, false, false, false, true, true, true, false, false, false]
const CUPS := ["Paw Cup", "Whisker Cup", "Tail Cup", "Zoomies Cup", "Seaside Cup"]
# The cup whose podium opens each cup (-1: open from the start). The Seaside
# Cup was added last but opens early, alongside the Whisker Cup.
const CUP_UNLOCKED_BY := [-1, 0, 1, 2, 0]
const TRACK_COUNT := 15
# Earnable kart paints. Index 0 is each racer's own colour.
const PAINTS := ["Factory", "Trophy Gold", "Neon Night", "Ghost White"]
const PAINT_COLORS := [Color(0, 0, 0, 0), Color("e3b12a"), Color("1fd0dc"), Color("e8edf2")]
const PAINT_HINTS := ["Your racer's own colour", "Win any cup", "Unlock the Zoomies Cup", "Set a time trial on all 15 tracks"]

static func cup_tracks(cup: int) -> Array[int]:
	return [cup * 3, cup * 3 + 1, cup * 3 + 2]
const TOP_SPEED := [38.0, 37.2, 40.0, 38.8, 37.6, 38.2, 37.8, 38.4]
const ACCEL := [15.0, 15.5, 17.2, 13.0, 15.0, 17.0, 16.0, 15.4]
const HANDLING := [1.0, 1.08, 0.94, 0.88, 1.22, 1.0, 1.18, 1.15]
# Points for finishing 1st to 8th in each race of a three-track cup.
const CUP_POINTS: Array[int] = [10, 8, 6, 5, 4, 3, 2, 1]
const BLOCK_NAMES := ["Cubby", "Pixel", "Mossy", "Shade", "Grumble", "Rattle", "Oink", "Barter"]

static func time_string(seconds: float) -> String:
	if seconds < 0: return "—:—.—"
	var cents := int(seconds * 100.0)
	return "%02d:%02d.%02d" % [cents / 6000, (cents / 100) % 60, cents % 100]

static func ordinal(value: int) -> String:
	return str(value) + (["st", "nd", "rd"][value - 1] if value <= 3 else "th")
