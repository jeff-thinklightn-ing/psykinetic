class_name Ambience
extends Node
## The beds of sound under the game (decision 270): each amb.* slot a
## looping, flat bed on the Ambience bus, its loudness weighed from where
## the listener is and what the sky is doing, and eased toward it so beds
## cross-fade as you move, as the day turns and as the weather changes.
##
## weights() says how loud each bed should be (0..1), from:
## - the zone (the level's terrain "zone": outdoors, indoors, cave,
##   dungeon): outdoors the forest's dawn, day and night beds by the clock
##   (DayNight: day by the sky's light, dawn round 6 o'clock), the wind,
##   rain and storm by the weather (World.fields.weather); under stone the
##   dungeon's bed;
## - the sky over the listener (World.fields.under_sky): under a roof the
##   outdoor beds are quieter and muffled (the Ambience bus's low-pass twin),
##   and the town's bed, chatter and arrival with them (939); inside a
##   town's own building the town is heard through its walls the same way;
## - rain quietening the birds;
## - a town: its day or night bed within TOWN_NEAR cells of a building that
##   serves one, fading out by TOWN_FAR; by day its market once on arriving,
##   its chatter and its far work over the day bed (TOWN_DAY); the forest's
##   beds down under it as its weight grows (FOREST_IN_TOWN, 939), so the
##   woods sit past the houses;
## - a forest's canopy (decision 466) round the view (Client3D's eased
##   cover, the mean of Fields.canopy_at the drawn canopy uses): the deep
##   forest's day and night beds taking over from the open forest's as the
##   roof closes, rain heard on the crowns instead of falling through, and
##   the drips after it as Weather.drip_at has them (decision 477: the
##   drawn drops read the same).
## A torch is a point, not a bed: the torch loop (amb.torch_fire) plays from
## the nearest torch within hearing (Sfx.hearing, its slot's range). So
## does the barrow's hidden door's draft (amb.draft, 608 amended), from its
## edge, a clue for those who stand close, until the door is opened.
## A camp's fire (777, sound's side: a rest camp's, a raid camp's) is one
## too: amb.campfire, fuller and heard further, from the nearest heard.
## Night's own voices are calls, not beds (Jeff: "no birds at night, maybe
## owls bats"): now and then an owl (amb.owl) up in the trees round the
## listener, more often under a forest's roof, and bats (amb.bat) overhead
## by a canopy's edges and clearings and by a town wall's towers; both
## sparse, hushed by rain, at the rates calls() gives. No insects (decision
## 578 amended; Jeff: "the cricket noise is not good, it is a constant
## rattle"): the night beds keep no take with steady sound over 4 kHz, so
## the town's and the deep forest's are empty and the open forest's is its
## owls.
## A stream (decision 505's terrain "streams") is a line, not a bed: its
## loop (amb.stream) plays from the point of its course nearest the
## listener (nearest_on), sliding along the water as they move, heard
## before the trees let it be seen and muffled only by walls (Sfx.hearing).
## Where a stream falls (decision 557: Client3D.stream_falls) its fall is
## heard over it, from the fall (amb.falls), louder the further it drops.
## A bed with no takes plays nothing.

## Seconds a bed takes to ease most of the way to its new loudness.
const FADE_SECONDS := 2.0
## Weights are worked out this often (s); the loudness eases every frame.
const WEIGH_EVERY := 0.25
## Under a roof, outdoor beds at this share of their weight, muffled; so is
## the town's bed and its chatter (939), and inside a town's own building
## (an interior level naming its "town": the Mughouse, the smithy) the
## town is heard at this share through its walls, muffled, not gone.
const ROOFED := 0.35
## The woods past the houses (939): the forest's beds at 1 - FOREST_IN_TOWN
## x the town's weight (Ambience._town_nearness), so at a town's heart they
## sit 12 dB down under the town's own bed, and rise again as smoothly as
## the town's weight falls (full by TOWN_NEAR, gone by TOWN_FAR).
const FOREST_IN_TOWN := 0.75
const FOREST_BEDS: Array[String] = ["amb.forest_dawn", "amb.forest_day", "amb.forest_night",
	"amb.forest_deep_day", "amb.forest_deep_night"]
const TOWN_BEDS: Array[String] = ["amb.town_day", "amb.town_night"]
## How much rain quietens the birds (at full rain).
const RAIN_HUSH := 0.7
## Under a full roof: the share of the open forest's beds the deep forest's
## take over, and the share of the rain kept off (heard on the crowns).
const DEEP := 0.8
const CANOPY_RAIN := 0.7
## A town's bed: full within TOWN_NEAR cells of one of its buildings, gone
## by TOWN_FAR.
const TOWN_NEAR := 10.0
const TOWN_FAR := 22.0
## The hour dawn's bed peaks, and how many hours either side it fades over.
const DAWN_HOUR := 6.2
const DAWN_HOURS := 1.4
## Seconds between owl calls on average at night under a full roof (four
## times as long in the open), and between bats where they are most at home.
const OWL_SECONDS := 45.0
const BAT_SECONDS := 20.0
## Bats by a town wall's tower: always within TOWER_NEAR cells, none by
## TOWER_FAR.
const TOWER_NEAR := 4.0
const TOWER_FAR := 12.0
## A stream's fall (decision 557): dB over amb.falls' own at the least fall
## and at FALL_LOUDEST metres and over.
const FALL_DB := Vector2(-6.0, 0.0)
const FALL_LOUDEST := 1.0
## Below this weight a bed is stopped.
const SILENT := 0.01
const BEDS: Array[String] = ["amb.forest_dawn", "amb.forest_day", "amb.forest_night", "amb.field_wind",
	"amb.rain", "amb.storm", "amb.dungeon", "amb.town_day", "amb.town_night",
	"amb.forest_deep_day", "amb.forest_deep_night", "amb.rain_canopy", "amb.drips",
	"amb.mine_tunnel", "amb.mine_chamber", "amb.lair_cave", "amb.tavern_murmur"]
## A mine (769 amended (4)): a level whose decor has a mine's pieces. Under
## it no amb.dungeon (the crypt's cave bed): a near-silent tunnel's air or a
## chamber's, by how open the floor round the listener is (openness: the
## share of floor within OPEN_REACH cells, a tunnel's at TUNNEL_OPEN or
## less, a chamber's from CHAMBER_OPEN); a drop now and then (DRIP_SECONDS
## on average) from a floor cell DRIP_NEAR..DRIP_FAR off, a creak
## (CREAK_SECONDS) from the nearest arch or beam within TIMBER_NEAR, and a
## wall lamp's soft flame from the nearest lamp heard. Kept sparse: Jeff
## turned down the crypt's look as busy.
const MINE_KINDS: Array[String] = ["mine_lamp", "mine_arch", "mine_beam", "mine_track"]
const OPEN_REACH := 3
const TUNNEL_OPEN := 0.35
const CHAMBER_OPEN := 0.75
const DRIP_SECONDS := 12.0
const CREAK_SECONDS := 40.0
const DRIP_NEAR := 3
const DRIP_FAR := 10
const TIMBER_NEAR := 8
## A beast's cave (level.json "ambience": "cave_lair", 795 amended): its own
## bed, amb.lair_cave, in place of the crypt's or a mine's, and the mine's
## drops LAIR_DRIP_SLOWER times as rarely. Any level's skylights (797) let
## in the outside's faint air, amb.skylight_air, from the nearest heard.
## Its way out (terrain "lair_mouths", 795 amended (3)) breathes wind,
## amb.cave_mouth_wind, from the nearest mouth heard, fading inward.
const LAIR_DRIP_SLOWER := 2.0
## Beds of the open air: muffled under a roof.
const OUTDOOR_BEDS: Array[String] = ["amb.forest_dawn", "amb.forest_day", "amb.forest_night", "amb.field_wind",
	"amb.rain", "amb.storm", "amb.forest_deep_day", "amb.forest_deep_night", "amb.rain_canopy", "amb.drips"]
## The town by day (578 amended (4); Jeff, 11-12: "play it once on arrival
## then fade to village chatter mixed in with work sounds at slightly higher
## level but still faint"). amb.town_day is the open air under it all (the
## meadow), and over it, by this table (every time here, and the far work's
## level; the other levels are their slots' volume_db), so "louder, fainter,
## rarer" is a number changed:
## - the arrival: the market (amb.town_arrival) once, on crossing into a town
##   (its weight past "arrive_town") by day (the day's share at least
##   "arrive_day") after "arrive_outside_s" outside every town's reach (its
##   weight 0), or on joining into one (the count starts full); never twice
##   within "arrive_again_s"; full for "cue_full_s", then gone over
##   "cue_fade_s". Time indoors counts neither way, so a door is no arrival;
##   a respawn or a link is one only under the outside rule (arrival_step);
## - the chatter (amb.town_chatter): bursts of "burst_s" seconds (a stretch
##   of a take, faded in and out over "burst_fade_s") with rests of "rest_s"
##   between, the next now and then ("overlap") begun at "overlap_at" of the
##   last, under the town's day weight; none in an arrival's first
##   "chatter_after_s";
## - far work: a stroke of a resident at one of "far_words" beyond its slot's
##   range and within "far_reach" cells, heard while the listener is
##   outdoors under the sky: faint and dull, its loudest 50 ms "far_peak_db"
##   at the ear (the stroke takes are cut to "take_peak_db" there), on the
##   Ambience bus's far twin, cut off above "far_cutoff_hz" (is_far,
##   far_stroke). Only a stroke the resident's own work clip lays, so only
##   while its replicated word is live: none at rest or asleep.
## Nothing in it is heard as a loop (Jeff, 11-14: "it needs multiple
## variations so its not a loop"): the arrival draws one of its takes (five
## stretches of the market), never the one last played; the chatter's bursts
## and the floor's stretches are dealt from a deck (deal): every take cut
## into consecutive pieces ("burst_s", "floor_s") from a random start, kept
## "seam_s" clear of a take's ends (its loop seam), shuffled, never the same
## take twice running, so no piece comes again until the whole deck has been
## heard, and the next deck is cut at new points; a burst plays at a pitch
## within "burst_pitch" of its own, and the floor's stretches cross-fade over
## "floor_fade_s".
const TOWN_DAY := {
	"arrive_town": 0.5, "arrive_day": 0.5, "arrive_outside_s": 180.0, "arrive_again_s": 600.0,
	"cue_full_s": 25.0, "cue_fade_s": 10.0,
	"burst_s": Vector2(3.0, 10.0), "burst_fade_s": 0.8, "rest_s": Vector2(4.0, 15.0),
	"overlap": 0.2, "overlap_at": Vector2(0.4, 0.8), "chatter_after_s": 22.0, "burst_pitch": 0.05,
	"floor_s": Vector2(40.0, 90.0), "floor_fade_s": 4.0, "seam_s": 2.0,
	"far_words": ["chop", "saw", "hammer"], "far_reach": 40, "far_peak_db": -52.0, "take_peak_db": -16.0,
	"far_cutoff_hz": 2000.0,
}
## The tavern's sound (920; the coordinator's approval, package "Umbrage at
## night"): its hearth burning (amb.hearth, a loop from each tavern hearth
## the zone burns, Client3D.hearth_cells, 868, heard from the floor cell
## before it when the hearth's own cell is wall), and its room's talk
## (amb.tavern_murmur) in a room with a tavern's hearth, by how many goers
## the client sees there: silent with none, full at "murmur_full" or more,
## eased over "murmur_ease_s"; the taverner ("not_goers" by trade), a
## companion, and anyone asleep ("quiet") aren't counted. Dealt in
## "murmur_s" stretches as the floor is (Strand), from the town's chatter
## takes. An empty tavern is its fire; a full one hums. Economy's hungry
## town may read the same count later; nothing of it is built here.
const TAVERN := {
	"murmur_full": 4, "murmur_s": Vector2(40.0, 90.0), "murmur_fade_s": 4.0,
	"not_goers": ["taverner"], "quiet": ["sleep"],
}
## The forest by day (worst 1, the coordinator's go, 2026-11-17): its bed
## amb.forest_day dealt in "stretch_s" stretches cross-faded over "fade_s",
## never looped, as 578 amended (4)'s town floor; and now and then, one every
## "call_every_s", a bird or (a "gust_share" of them) a gust through the crowns,
## flat, at the forest's day weight (calls_open says when; else tried again
## after "retry_s"). The calls hush within "quiet_cells" of a creature the view
## draws (Client3D.creature_near), so none plays where a tell must be read.
const FOREST := "amb.forest_day"
const BIRD := "amb.forest_bird"
const GUST := "amb.forest_gust"
const FOREST_DAY := {
	"stretch_s": Vector2(30.0, 60.0), "fade_s": 4.0,
	"call_every_s": Vector2(20.0, 50.0), "retry_s": 5.0, "gust_share": 0.3,
	"call_weight": 0.5, "quiet_cells": 18,
}
const HEARTH := "amb.hearth"
## The far twin of the Ambience bus (Sfx.apply_volumes makes it).
const FAR_BUS := "Ambience_Far"

## The view this plays for (its listener, zone, torches and buildings).
var view: Client3D
## Bed -> its player (made the first time it is heard).
var players: Dictionary[String, AudioStreamPlayer] = {}
## Bed -> the weight it eases toward, and the weight it is at.
var targets: Dictionary[String, float] = {}
var levels: Dictionary[String, float] = {}
## Every bed this much quieter (dB): Music's duck under a fight.
var duck_db := 0.0
## A point loop's slot -> its player, at the source heard best (_place_point);
## a dealt one's, the player of the take begun last.
var points: Dictionary[String, AudioStreamPlayer3D] = {}
## The point beds dealt in turn, never looped (967, Turns): the square's and
## a camp's fire, whose takes differ enough that one looped reads as a loop.
const DEALT_POINTS: Array[String] = ["amb.campfire"]
## How long (s) a dealt point's next take cross-fades over the last's end.
const DEALT_FADE := 2.0
## A dealt point's slot -> its Turns.
var turns: Dictionary[String, Turns] = {}
## Each held bandit camp's murmur (974), by its fire: (its share 0..1, the
## seconds every holder has been at rest; wake_step); the camps with a woken
## holder; the camp whose murmur plays, and its gain before the share.
var camp_wake: Dictionary[Vector2i, Vector2] = {}
var _camp_woken: Dictionary[Vector2i, bool] = {}
var _murmur_at := Vector2i(-1, -1)
var _murmur_db := 0.0
## The draft through the hidden door (608 amended), while it is heard.
var _draft: AudioStreamPlayer3D
## Stream (its index in the terrain's "streams") -> its held loop, while
## the listener is within its reach; and the streams they were made for.
var _streams := {}
var _stream_paths: Array = []
## Pond (its index in the terrain's "waters", a closed one) -> its held
## still-water lap (amb.pond, 805 amended (9)), as streams'.
var _ponds := {}
var _pond_waters: Array = []
## Fall (its index in Client3D.stream_falls) -> its held loop, as streams'.
var _falls := {}
var _fall_list: Array = []
var _since_weigh := INF
## The terrain the mine's parts were read from, and those parts (mine_parts);
## from the same terrain, its floor (cell -> true) and its skylights' cells.
var _mine_terrain: Dictionary = {}
var _mine := {}
var _floor: Dictionary[Vector2i, bool] = {}
var _skylights: Array[Vector2i] = []
## The arrival's count (arrival_step), its cue's player and how far into it
## (s; below 0 none playing), and how many cues have played.
var arrival := arrival_state()
var _cue: AudioStreamPlayer
var _cue_at := -1.0
var cues := 0
## The arrival's take last played.
var _last_cue := -1
## The chatter's bursts playing ({player, at, length}), its two players, the
## seconds until the next, and its deck (deal) with the take last dealt.
var _bursts: Array[Dictionary] = []
var _chatter: Array[AudioStreamPlayer] = []
var _next_burst := 0.0
var _chatter_deck: Array[Dictionary] = []
var _chatter_dealt: Array[Dictionary] = []
var _last_chatter := -1
var _rng := RandomNumberGenerator.new()
## The beds dealt in stretches, not looped: the town's floor (578 amended
## (4)) and a tavern room's talk (920).
const FLOOR := "amb.town_day"
const MURMUR := "amb.tavern_murmur"
var _town_floor := Strand.new(FLOOR, TOWN_DAY["floor_s"], TOWN_DAY["floor_fade_s"], "town_floor", _rng)
var _murmur := Strand.new(MURMUR, TAVERN["murmur_s"], TAVERN["murmur_fade_s"], "tavern_murmur", _rng)
## Every burst begun ([take path, its length]) and every far stroke played
## ([slot, the worker's cell]), for tests and the ears tour.
var bursts_played: Array = []
var far_played: Array = []
## Every stretch of the floor, and of a tavern's talk, begun ([take path,
## start, length]).
var floor_played: Array = _town_floor.played
var murmur_played: Array = _murmur.played
## The forest's day bed dealt (FOREST_DAY), every stretch begun ([take path,
## start, length]); the seconds to its next call; every call played (its slot).
var _forest := Strand.new(FOREST, FOREST_DAY["stretch_s"], FOREST_DAY["fade_s"], "forest_day", _rng)
var forest_played: Array = _forest.played
var _next_call := 0.0
var calls_played: Array = []
## The goers last counted in the room (920), for tests and the ears tour.
var goers_seen := 0
## Whether the listener is under a roof or inside a building (939): the
## town's chatter and its arrival muffled with its bed.
var _town_muffled := false


func _ready() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	_since_weigh += delta
	if _since_weigh >= WEIGH_EVERY:
		_since_weigh = 0.0
		_weigh()
	var ease := 1.0 - exp(-delta * 3.0 / FADE_SECONDS)
	for bed: String in targets:
		var level := lerpf(float(levels.get(bed, 0.0)), targets[bed], ease)
		levels[bed] = level
		if bed == FLOOR:
			_play_floor(delta, level)
		elif bed == MURMUR:
			_murmur.step(self, delta, level, duck_db)
		elif bed == FOREST:
			_forest.bus = "Ambience" + (Sfx.MUFFLED_SUFFIX if _roofed() else "")
			_forest.step(self, delta, level, duck_db)
		else:
			_set_level(bed, level)
	for dealt: Turns in turns.values():
		dealt.step(delta)
	_step_camps(delta)
	var town_day := float(levels.get("amb.town_day", 0.0))
	_play_cue(delta, town_day)
	_play_chatter(delta, town_day)
	_forest_calls(delta)


## Every sound stopped as this goes: a stream still playing at quit is
## reported as a leak.
func _exit_tree() -> void:
	for child in get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.stop()
			child.stream = null


## Each bed's weight now, for the view's listener.
func _weigh() -> void:
	if view == null or view.sfx == null or view.sfx.listener == null:
		return
	var cell: Vector2i = view.sfx.listener
	var steps := DayNight.now()
	var under_sky := World.fields.under_sky(cell) if World.fields != null else true
	var weather: Dictionary = World.fields.weather if World.fields != null else {}
	var zone := str(view._terrain.get("zone", "outdoors" if view._outdoor else "indoors"))
	var canopy := view._canopy_cover
	var drip := Weather.drip_at(World.fields.region, steps, canopy) if World.fields != null else 0.0
	var mine := _mine_of()
	var lair := str(view._terrain.get("ambience", ""))
	var town := _town_nearness(cell)
	targets.assign(weights(zone, under_sky, DayNight.daylight(steps), DayNight.hour(steps), weather, town,
			canopy, drip, openness(mine["floor"], cell) if not mine.is_empty() else -1.0, lair,
			str(view._terrain.get("town", "")) != ""))
	_town_muffled = not under_sky
	goers_seen = goers(_room_bodies())
	targets[MURMUR] = murmur_weight(goers_seen, zone != "outdoors" and not view.hearth_cells().is_empty())
	if arrival_step(arrival, zone == "outdoors" and under_sky, town, day_share(DayNight.daylight(steps)), WEIGH_EVERY):
		_start_cue()
	if lair == "cave_lair" and randf() < WEIGH_EVERY / (DRIP_SECONDS * LAIR_DRIP_SLOWER):
		_drip(cell, _floor)
	_place_point("amb.skylight_air", _skylights, cell)
	var mouths: Array[Vector2i] = []
	mouths.assign(view._terrain.get("lair_mouths", []))
	_place_point("amb.cave_mouth_wind", mouths, cell)
	_place_torch(cell)
	var lamps: Array[Vector2i] = []
	if not mine.is_empty():
		lamps = mine["lamps"]
		if randf() < WEIGH_EVERY / DRIP_SECONDS:
			_drip(cell, mine["floor"])
		if randf() < WEIGH_EVERY / CREAK_SECONDS:
			_creak(cell, mine["timbers"])
	_place_point("amb.lamp_hiss", lamps, cell)
	_place_draft(cell)
	_place_point("amb.forge_roar", lit_forges(view._terrain.get("plates", []), _door_open), cell)
	_place_streams(cell)
	_place_ponds(cell)
	_place_falls(cell)
	var rates := calls(zone, DayNight.daylight(steps), weather, canopy, _tower_nearness(cell))
	for slot: String in rates:
		if randf() < rates[slot] * WEIGH_EVERY:
			_call(slot, cell)


## How loud each bed should be (0..1) in [param zone] ("outdoors",
## "indoors", "cave", "dungeon"), [param under_sky] or under a roof, with
## the sky's [param daylight] (DayNight: NIGHT .. 1) at [param hour],
## [param weather] (Weather's: rain, wind, ... each 0..1) and
## [param town] (0..1: how near a town's buildings), under a forest's
## [param canopy] (0..1: its cover round the view) with its [param drip]
## (0..1, Weather.drip_at); in a mine (769 amended (4)) [param mine_open]
## its openness there (0 a tunnel .. 1 a chamber), else below 0; under
## level.json's [param lair] "ambience" (795 amended) "cave_lair", its bed;
## [param in_town] inside a town's own building (an interior level naming
## its "town", 939): the town's bed through its walls.
static func weights(zone: String, under_sky: bool, daylight: float, hour: float, weather: Dictionary, town: float,
		canopy := 0.0, drip := 0.0, mine_open := -1.0, lair := "", in_town := false) -> Dictionary:
	var out := {}
	for bed in BEDS:
		out[bed] = 0.0
	var rain := float(weather.get("rain", 0.0))
	var wind := float(weather.get("wind", 0.0))
	if zone == "outdoors":
		var day := day_share(daylight)
		var dawn := clampf(1.0 - absf(hour - DAWN_HOUR) / DAWN_HOURS, 0.0, 1.0)
		var hush := 1.0 - RAIN_HUSH * rain
		var open := 1.0 - DEEP * canopy
		out["amb.forest_dawn"] = dawn * hush * open
		out["amb.forest_day"] = day * (1.0 - dawn) * hush * open
		out["amb.forest_night"] = (1.0 - day) * (1.0 - dawn) * hush * open
		out["amb.forest_deep_day"] = day * (1.0 - dawn) * hush * canopy
		out["amb.forest_deep_night"] = (1.0 - day) * (1.0 - dawn) * hush * canopy
		out["amb.field_wind"] = wind
		var storm := clampf(rain * wind * 2.0 - 0.2, 0.0, 1.0) if str(weather.get("kind", "")) == "storm" else 0.0
		out["amb.storm"] = storm
		out["amb.rain"] = rain * (1.0 - storm) * (1.0 - CANOPY_RAIN * canopy)
		out["amb.rain_canopy"] = rain * canopy
		out["amb.drips"] = drip
		out["amb.town_day"] = town * day
		out["amb.town_night"] = town * (1.0 - day)
		for bed in FOREST_BEDS:
			out[bed] = out[bed] * (1.0 - FOREST_IN_TOWN * town)
		if not under_sky:
			for bed in OUTDOOR_BEDS + TOWN_BEDS:
				out[bed] = out[bed] * ROOFED
	elif in_town and zone not in ["cave", "dungeon"] and lair == "" and mine_open < 0.0:
		var day := day_share(daylight)
		out["amb.town_day"] = ROOFED * day
		out["amb.town_night"] = ROOFED * (1.0 - day)
	elif lair == "cave_lair":
		out["amb.lair_cave"] = 1.0
	elif mine_open >= 0.0:
		out["amb.mine_tunnel"] = 1.0 - mine_open
		out["amb.mine_chamber"] = mine_open
	else:
		out["amb.dungeon"] = 1.0 if zone in ["cave", "dungeon"] else 0.0
	return out


## The day's share of the sky's [param daylight] (0 night .. 1 day).
static func day_share(daylight: float) -> float:
	return clampf((daylight - DayNight.NIGHT) / (1.0 - DayNight.NIGHT), 0.0, 1.0)


## A fresh arrival count (578 amended (4)): full, so joining into a town by
## day is an arrival; no cue yet.
static func arrival_state() -> Dictionary:
	return {"outside": float(TOWN_DAY["arrive_outside_s"]), "since_cue": INF}


## [param state] (arrival_state) moved on [param dt] seconds with the
## listener [param outdoors] (under the sky) or not, [param town] (0..1) and
## the [param day] share; whether the town's cue plays now. Outside every
## town's reach (town 0) the count grows; well into a town it starts again
## (after the cue, if one plays); between, and indoors, it holds.
static func arrival_step(state: Dictionary, outdoors: bool, town: float, day: float, dt: float) -> bool:
	state["since_cue"] = float(state["since_cue"]) + dt
	var cue := outdoors and town > float(TOWN_DAY["arrive_town"]) and day >= float(TOWN_DAY["arrive_day"]) \
			and float(state["outside"]) >= float(TOWN_DAY["arrive_outside_s"]) \
			and float(state["since_cue"]) >= float(TOWN_DAY["arrive_again_s"])
	if cue:
		state["since_cue"] = 0.0
	if outdoors and town <= 0.0:
		state["outside"] = float(state["outside"]) + dt
	elif outdoors and town > float(TOWN_DAY["arrive_town"]):
		state["outside"] = 0.0
	return cue


## The cue's share of its loudness [param seconds] into it: full, then fading
## to 0.
static func cue_envelope(seconds: float) -> float:
	var full := float(TOWN_DAY["cue_full_s"])
	return clampf(1.0 - (seconds - full) / float(TOWN_DAY["cue_fade_s"]), 0.0, 1.0)


## A chatter burst's share of its loudness [param seconds] into its
## [param length]: faded in and out.
static func burst_envelope(seconds: float, length: float) -> float:
	var fade := float(TOWN_DAY["burst_fade_s"])
	return clampf(minf(seconds, length - seconds) / fade, 0.0, 1.0)


## A burst's length (s), and the seconds from its start to the next's: the
## burst and a rest, or now and then a share of it (the next over its end).
static func burst_length(rng: RandomNumberGenerator) -> float:
	var span: Vector2 = TOWN_DAY["burst_s"]
	return rng.randf_range(span.x, span.y)


static func next_burst_in(length: float, rng: RandomNumberGenerator) -> float:
	if rng.randf() < float(TOWN_DAY["overlap"]):
		var at: Vector2 = TOWN_DAY["overlap_at"]
		return length * rng.randf_range(at.x, at.y)
	var rest: Vector2 = TOWN_DAY["rest_s"]
	return length + rng.randf_range(rest.x, rest.y)


## A take of [param count] other than [param last] (any when there is one).
static func next_take(count: int, last: int, rng: RandomNumberGenerator) -> int:
	if count <= 1:
		return 0
	if last < 0 or last >= count:
		return rng.randi() % count
	var take := rng.randi() % (count - 1)
	return take + 1 if take >= last and last >= 0 else take


## A deck of pieces from takes [param lengths] (s): each take cut into
## consecutive pieces of [param span] seconds from a random start, kept
## TOWN_DAY "seam_s" clear of its ends; shuffled, and never the same take
## twice running (nor the first the same as [param last]); a take's pieces
## beyond what can alternate with the others are left for the next deck. A
## piece over any of the second half of [param before] (the last deck) comes
## last of its take's, so what was heard lately comes round last. Not
## [param alternate] (the floor, whose stretches cross-fade, so one take's
## two parts in a row have no seam), the whole deck is laid in the order its
## parts were heard in [param before]. Each {take, start, length}.
static func deal(lengths: Array, span: Vector2, last: int, rng: RandomNumberGenerator,
		before: Array[Dictionary] = [], alternate := true) -> Array[Dictionary]:
	var seam := float(TOWN_DAY["seam_s"])
	var pieces: Array[Dictionary] = []
	for take in lengths.size():
		var end := float(lengths[take]) - seam
		var at := seam + rng.randf_range(0.0, span.x)
		while true:
			var length := minf(rng.randf_range(span.x, span.y), end - at)
			if length < span.x:
				break
			pieces.append({"take": take, "start": at, "length": length})
			at += length
	# Each take's pieces shuffled (Fisher-Yates on the deck's own rng), those
	# over the last deck's second half put last.
	var lately := before.slice(before.size() / 2)
	var by_take: Array[Array] = []
	for take in lengths.size():
		by_take.append([])
	for i in range(pieces.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var swap := pieces[i]
		pieces[i] = pieces[j]
		pieces[j] = swap
	if not alternate:
		# Each piece laid in the order its part was heard in the last deck
		# (unheard first, a little at random), so a part comes again about a
		# deck after it was heard.
		var keyed: Array = []
		for piece: Dictionary in pieces:
			var heard_at := -1.0
			for j in before.size():
				if overlaps(before[j], piece):
					heard_at = float(j)
			keyed.append([heard_at + rng.randf() * 1.5, piece])
		keyed.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		var dealt: Array[Dictionary] = []
		for row: Array in keyed:
			dealt.append(row[1])
		return dealt
	for stale in [false, true]:
		for piece: Dictionary in pieces:
			var over := false
			for heard: Dictionary in lately:
				over = over or overlaps(heard, piece)
			if over == stale:
				by_take[int(piece["take"])].append(piece)
	# No take may hold more pieces than can alternate with the rest (one more
	# than all the others, none more when it is [param last]): its last
	# pieces wait for the next deck, which is cut at new points.
	var total := pieces.size()
	for take in (by_take.size() if by_take.size() > 1 else 0):
		var others := total - by_take[take].size()
		var most := others + (0 if take == last and lengths.size() > 1 else 1)
		while by_take[take].size() > most:
			by_take[take].pop_back()
			total -= 1
	# Laid a take at a time, drawn at random by how many it has left, never the
	# one just laid; a take with more left than all the others goes now.
	var laid: Array[Dictionary] = []
	var prev := last
	while total > 0:
		var pick := -1
		var weight := 0
		for take in by_take.size():
			if take != prev or lengths.size() == 1:
				weight += by_take[take].size()
			if take != prev and by_take[take].size() > total - by_take[take].size():
				pick = take
		if pick < 0:
			var at := rng.randi() % maxi(weight, 1)
			for take in by_take.size():
				if take == prev and lengths.size() > 1:
					continue
				at -= by_take[take].size()
				if at < 0:
					pick = take
					break
		if pick < 0:
			break
		laid.append(by_take[pick].pop_front())
		total -= 1
		prev = pick
	return laid


## Whether pieces [param a] and [param b] ({take, start, length}) share any
## of one take.
static func overlaps(a: Dictionary, b: Dictionary) -> bool:
	return int(a["take"]) == int(b["take"]) and float(a["start"]) < float(b["start"]) + float(b["length"]) and float(b["start"]) < float(a["start"]) + float(a["length"])


## The lengths (s) of [param slot]'s takes.
static func take_lengths(slot: String) -> Array:
	return SoundKit.files(slot).map(func(path: String) -> float: return (load(path) as AudioStream).get_length())


## Whether a stroke of a resident at [param word], [param cells] off (its
## slot heard within [param reach]), is far work heard by a listener
## [param outdoors] (under the sky).
static func is_far(word: String, reach: int, cells: int, outdoors: bool) -> bool:
	return outdoors and word in TOWN_DAY["far_words"] and cells > reach and cells <= int(TOWN_DAY["far_reach"])


## [param slot]'s stroke of a resident at [param word] in [param cell], at
## [param at]: played as far work and true when is_far, else false (Sfx's
## to play, or nobody's).
func far_stroke(slot: String, word: String, cell: Vector2i, at: Vector3) -> bool:
	if view == null or view.sfx == null or view.sfx.listener == null or not SoundKit.has(slot):
		return false
	var listener: Vector2i = view.sfx.listener
	var cells := maxi(absi(cell.x - listener.x), absi(cell.y - listener.y))
	var zone := str(view._terrain.get("zone", "outdoors" if view._outdoor else "indoors"))
	var outdoors := zone == "outdoors" and (World.fields == null or World.fields.under_sky(listener))
	if not is_far(word, SoundKit.reach(slot), cells, outdoors):
		return false
	far_played.append([slot, cell])
	var stream := view.sfx._pick(slot)
	if stream == null:
		return true
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = FAR_BUS
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.volume_db = float(TOWN_DAY["far_peak_db"]) - float(TOWN_DAY["take_peak_db"]) + duck_db
	player.position = at
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return true


## The arrival's cue begun (the market once, from its start).
func _start_cue() -> void:
	var files := SoundKit.files("amb.town_arrival")
	if files.is_empty():
		return
	_last_cue = next_take(files.size(), _last_cue, _rng)
	var stream := _once_of(files[_last_cue])
	if _cue == null:
		_cue = AudioStreamPlayer.new()
		_cue.name = "town_arrival"
		_cue.bus = "Ambience"
		add_child(_cue)
	_cue.stream = stream
	_cue_at = 0.0
	cues += 1
	_cue.volume_db = SoundKit.volume_db("amb.town_arrival") + duck_db + linear_to_db(SILENT)
	_cue.play()


## The cue [param delta] on, at its envelope under the town's day weight
## [param town_day] (walking out of town takes it with the bed), stopped once
## faded.
func _play_cue(delta: float, town_day: float) -> void:
	if _cue_at < 0.0 or _cue == null:
		return
	_cue_at += delta
	var share := cue_envelope(_cue_at) * town_day
	if cue_envelope(_cue_at) <= 0.0 or not _cue.playing:
		_cue.stop()
		_cue_at = -1.0
		return
	_cue.bus = _town_bus()
	_cue.volume_db = SoundKit.volume_db("amb.town_arrival") + linear_to_db(maxf(share, 0.0001)) + duck_db


## The town's chatter and arrival's bus: the Ambience bus's muffled twin
## under a roof or inside a building, as the town's bed (939).
func _town_bus() -> String:
	return "Ambience" + (Sfx.MUFFLED_SUFFIX if _town_muffled else "")


## The chatter [param delta] on under the town's day weight [param town_day]:
## each burst at its envelope, and the next begun when due.
func _play_chatter(delta: float, town_day: float) -> void:
	for burst: Dictionary in _bursts.duplicate():
		var player: AudioStreamPlayer = burst["player"]
		burst["at"] = float(burst["at"]) + delta
		if float(burst["at"]) >= float(burst["length"]) or not player.playing:
			player.stop()
			_bursts.erase(burst)
			continue
		var share := burst_envelope(float(burst["at"]), float(burst["length"])) * town_day
		player.bus = _town_bus()
		player.volume_db = SoundKit.volume_db("amb.town_chatter") + linear_to_db(maxf(share, 0.0001)) + duck_db
	if town_day < SILENT or (_cue_at >= 0.0 and _cue_at < float(TOWN_DAY["chatter_after_s"])):
		return
	_next_burst -= delta
	if _next_burst > 0.0:
		return
	var files := SoundKit.files("amb.town_chatter")
	if files.is_empty():
		_next_burst = next_burst_in(burst_length(_rng), _rng)
		return
	if _chatter_deck.is_empty():
		_chatter_dealt = deal(take_lengths("amb.town_chatter"), TOWN_DAY["burst_s"], _last_chatter, _rng, _chatter_dealt)
		_chatter_deck = _chatter_dealt.duplicate()
	if _chatter_deck.is_empty() or _bursts.size() >= 2:
		_next_burst = next_burst_in(burst_length(_rng), _rng)
		return
	var piece: Dictionary = _chatter_deck.pop_front()
	var take := int(piece["take"])
	_last_chatter = take
	# At a pitch a little off its own, so a piece heard again is not the same.
	var pitch := 1.0 + _rng.randf_range(-1.0, 1.0) * float(TOWN_DAY["burst_pitch"])
	var length := float(piece["length"]) / pitch
	_next_burst = next_burst_in(length, _rng)
	var stream := _once_of(files[take])
	var player: AudioStreamPlayer = null
	for free: AudioStreamPlayer in _chatter:
		if not _bursts.any(func(burst: Dictionary) -> bool: return burst["player"] == free):
			player = free
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = "town_chatter_%d" % _chatter.size()
		player.bus = _town_bus()
		add_child(player)
		_chatter.append(player)
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = SoundKit.volume_db("amb.town_chatter") + linear_to_db(0.0001) + duck_db
	player.play(float(piece["start"]))
	_bursts.append({"player": player, "at": 0.0, "length": length})
	bursts_played.append([files[take], length, float(piece["start"]), float(piece["length"]), pitch])


## The floor [param delta] on at [param level] (its eased weight): one
## stretch of the deck at a time, the next begun "floor_fade_s" before the
## last ends and cross-faded over it; nothing when silent.
func _play_floor(delta: float, level: float) -> void:
	_town_floor.bus = _town_bus()
	_town_floor.step(self, delta, level, duck_db)


## A bed dealt in stretches and never looped (578 amended (4)'s floor; 920's
## tavern talk): [member slot]'s takes (its fallback's when it has none)
## dealt by Ambience.deal, alternate off, in [member span] stretches, the
## next begun [member fade] s before the last ends and cross-faded over it,
## at the slot's volume; nothing when silent. Its two players, the stretch
## each plays ({take, start, length, at}, empty for none), the one in front,
## its deck and the take last dealt; every stretch begun in [member played]
## ([take path, start, length]); its players on [member bus] (the town's
## floor under a roof on the Ambience bus's muffled twin, 939).
class Strand:
	var slot: String
	var bus := "Ambience"
	var span: Vector2
	var fade: float
	var label: String
	var rng: RandomNumberGenerator
	var players: Array[AudioStreamPlayer] = []
	var pieces: Array[Dictionary] = [{}, {}]
	var front := 0
	var deck: Array[Dictionary] = []
	var dealt: Array[Dictionary] = []
	var last := -1
	var played: Array = []

	func _init(of: String, stretch: Vector2, fade_s: float, name: String, random: RandomNumberGenerator) -> void:
		slot = of
		span = stretch
		fade = fade_s
		label = name
		rng = random

	## [param delta] on at [param level], under [param duck] dB, its players
	## children of [param owner].
	func step(owner: Node, delta: float, level: float, duck: float) -> void:
		var files := SoundKit.files(slot)
		if level < Ambience.SILENT or files.is_empty():
			for player: AudioStreamPlayer in players:
				player.stop()
			pieces = [{}, {}]
			return
		var ahead: Dictionary = pieces[front]
		if ahead.is_empty() or float(ahead["at"]) >= float(ahead["length"]) - fade and pieces[1 - front].is_empty():
			if not ahead.is_empty():
				front = 1 - front
			if deck.is_empty():
				dealt = Ambience.deal(Ambience.take_lengths(slot), span, last, rng, dealt, false)
				deck = dealt.duplicate()
			if deck.is_empty():
				return
			var piece: Dictionary = deck.pop_front()
			last = int(piece["take"])
			piece["at"] = 0.0
			pieces[front] = piece
			while players.size() < 2:
				var made := AudioStreamPlayer.new()
				made.name = "%s_%d" % [label, players.size()]
				made.bus = bus
				owner.add_child(made)
				players.append(made)
			var player := players[front]
			player.stream = Ambience._once_of(files[last])
			player.play(float(piece["start"]))
			played.append([files[last], float(piece["start"]), float(piece["length"])])
		for side in 2:
			var piece: Dictionary = pieces[side]
			if piece.is_empty():
				continue
			piece["at"] = float(piece["at"]) + delta
			var player := players[side]
			var at := float(piece["at"])
			if at >= float(piece["length"]):
				player.stop()
				pieces[side] = {}
				continue
			var share := clampf(minf(at, float(piece["length"]) - at) / fade, 0.0, 1.0)
			player.bus = bus
			player.volume_db = SoundKit.volume_db(slot) + linear_to_db(maxf(share * level, 0.0001)) + duck


## A point bed dealt in turn, never looped (967: the square's fire): its
## slot's takes played whole, one at a time, the next (never the same take
## twice running, next_take) begun [member fade] s before the last ends and
## cross-faded over it; the first begun somewhere along its take, so two
## visits don't begin alike. Two players, placed and levelled together by
## place() (the source heard best, at the slot's volume plus its hearing),
## stepped each frame by step(); stop() stills both. Every take begun in
## [member played] (its path).
class Turns:
	var slot: String
	var fade: float
	var rng: RandomNumberGenerator
	var players: Array[AudioStreamPlayer3D] = []
	## Each player's take: {take, at, length}, empty for none.
	var plays: Array[Dictionary] = [{}, {}]
	var front := 0
	var last := -1
	var db := 0.0
	var played: Array = []

	func _init(of: String, fade_s: float, random: RandomNumberGenerator) -> void:
		slot = of
		fade = fade_s
		rng = random

	## The player in front (the take begun last), null before the first.
	func player() -> AudioStreamPlayer3D:
		return players[front] if not players.is_empty() else null

	## Heard from [param position] on [param bus] at [param volume_db]
	## (before its fades), its players children of [param owner]; the
	## first take begun when none plays.
	func place(owner: Node, position: Vector3, bus: String, volume_db: float) -> void:
		while players.size() < 2:
			var made := AudioStreamPlayer3D.new()
			made.name = "%s_%d" % [slot.replace(".", "_"), players.size()]
			made.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
			owner.add_child(made)
			players.append(made)
		db = volume_db
		for made: AudioStreamPlayer3D in players:
			made.position = position
			made.bus = bus
		if plays[0].is_empty() and plays[1].is_empty():
			_begin(true)
		_level()

	## [param delta] s on: the next take begun as the one in front nears its end.
	func step(delta: float) -> void:
		if plays[0].is_empty() and plays[1].is_empty():
			return
		for side in 2:
			var play: Dictionary = plays[side]
			if play.is_empty():
				continue
			play["at"] = float(play["at"]) + delta
			if float(play["at"]) >= float(play["length"]):
				players[side].stop()
				plays[side] = {}
		var ahead: Dictionary = plays[front]
		if ahead.is_empty() or float(ahead["at"]) >= float(ahead["length"]) - fade and plays[1 - front].is_empty():
			front = 1 - front if not ahead.is_empty() else front
			_begin(false)
		_level()

	func stop() -> void:
		for made: AudioStreamPlayer3D in players:
			made.stop()
		plays = [{}, {}]

	## The next take on the player in front: [param first] from somewhere along it.
	func _begin(first: bool) -> void:
		var files := SoundKit.files(slot)
		if files.is_empty():
			return
		last = Ambience.next_take(files.size(), last, rng)
		var made := players[front]
		made.stream = Ambience._once_of(files[last])
		var length := made.stream.get_length()
		var from := rng.randf_range(0.0, maxf(length - 2.0 * fade, 0.0)) if first else 0.0
		plays[front] = {"take": last, "at": from, "length": length}
		made.play(from)
		played.append(files[last])

	## Each player at the slot's level under its fade in and out.
	func _level() -> void:
		for side in 2:
			var play: Dictionary = plays[side]
			if play.is_empty():
				continue
			var at := float(play["at"])
			var share := clampf(minf(at, float(play["length"]) - at) / fade, 0.0, 1.0)
			players[side].volume_db = db + linear_to_db(maxf(share, 0.0001))


## The take at [param path], played once (not looped).
static func _once_of(path: String) -> AudioStream:
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	return stream


## The mine's parts of [param terrain] (769 amended (4)): {floor (cell ->
## true), lamps (each mine_lamp's cell), timbers (each arch's and beam's
## middle cell)}; empty for a level with no mine piece.
static func mine_parts(terrain: Dictionary) -> Dictionary:
	var lamps: Array[Vector2i] = []
	var timbers: Array[Vector2i] = []
	var any := false
	for entry: Dictionary in terrain.get("decor", []):
		var kind := str(entry.get("kind", ""))
		if kind not in MINE_KINDS:
			continue
		any = true
		if kind == "mine_lamp":
			lamps.append(entry["cell"])
		elif kind != "mine_track":
			timbers.append((entry["cell"] as Vector2i) + (entry["out"] as Vector2i) * (int(entry.get("width", 1)) / 2))
	if not any:
		return {}
	var floor_cells: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in terrain.get("floor", []):
		floor_cells[cell] = true
	return {"floor": floor_cells, "lamps": lamps, "timbers": timbers}


## How open [param floor_cells] is round [param cell] (769 amended (4)): 0 a
## tunnel's (TUNNEL_OPEN of the cells within OPEN_REACH floor, or fewer)
## .. 1 a chamber's (CHAMBER_OPEN or more).
static func openness(floor_cells: Dictionary, cell: Vector2i) -> float:
	var open := 0
	var all := 0
	for dx in range(-OPEN_REACH, OPEN_REACH + 1):
		for dy in range(-OPEN_REACH, OPEN_REACH + 1):
			if dx == 0 and dy == 0:
				continue
			all += 1
			if floor_cells.has(cell + Vector2i(dx, dy)):
				open += 1
	return clampf((float(open) / all - TUNNEL_OPEN) / (CHAMBER_OPEN - TUNNEL_OPEN), 0.0, 1.0)


## The view's mine parts, read again only when its terrain is another.
func _mine_of() -> Dictionary:
	if not is_same(_mine_terrain, view._terrain):
		_mine_terrain = view._terrain
		_mine = mine_parts(view._terrain)
		_floor.clear()
		for at: Vector2i in view._terrain.get("floor", []):
			_floor[at] = true
		_skylights.clear()
		for skylight: Dictionary in view._terrain.get("skylights", []):
			_skylights.append(skylight["at"])
	return _mine


## A drop falling from a floor cell DRIP_NEAR..DRIP_FAR off [param cell]
## (none if a few tries find no floor), high up, heard through the rock.
func _drip(cell: Vector2i, floor_cells: Dictionary) -> void:
	for _try in 8:
		var away := Vector2.from_angle(randf() * TAU) * randf_range(DRIP_NEAR, DRIP_FAR)
		var at := cell + Vector2i(roundi(away.x), roundi(away.y))
		if floor_cells.has(at):
			view.sfx.play("amb.mine_drip", view._tile_position(at) + Vector3.UP * 2.5)
			return


## A creak from the nearest of [param timbers] within TIMBER_NEAR of
## [param cell], up at the beam; none with none near.
func _creak(cell: Vector2i, timbers: Array) -> void:
	var best := Vector2i(-1, -1)
	var nearest := TIMBER_NEAR + 1
	for at: Vector2i in timbers:
		var apart := maxi(absi(at.x - cell.x), absi(at.y - cell.y))
		if apart < nearest:
			nearest = apart
			best = at
	if nearest <= TIMBER_NEAR:
		view.sfx.play("amb.timber_creak", view._tile_position(best) + Vector3.UP * 2.7)


## How often each night call comes (calls a second) in [param zone] with
## the sky's [param daylight], [param weather], a forest's [param canopy]
## round the view (0..1) and [param tower] (0..1: how near a town wall's
## tower): an owl more under the roof, bats by its edges and clearings (a
## cover half way) and by towers; none by day or away from the open air.
static func calls(zone: String, daylight: float, weather: Dictionary, canopy: float, tower: float) -> Dictionary:
	var out := {"amb.owl": 0.0, "amb.bat": 0.0}
	if zone != "outdoors":
		return out
	var night := 1.0 - clampf((daylight - DayNight.NIGHT) / (1.0 - DayNight.NIGHT), 0.0, 1.0)
	var hush := 1.0 - RAIN_HUSH * float(weather.get("rain", 0.0))
	var edge := clampf(4.0 * canopy * (1.0 - canopy), 0.0, 1.0)
	out["amb.owl"] = night * hush * (0.25 + 0.75 * canopy) / OWL_SECONDS
	out["amb.bat"] = night * hush * maxf(edge, tower) / BAT_SECONDS
	return out


## One night call of [param slot] from somewhere round [param cell]: an owl
## up in the trees a way off, bats overhead near by.
func _call(slot: String, cell: Vector2i) -> void:
	var reach := float(SoundKit.reach(slot))
	var away := Vector2.from_angle(randf() * TAU) * randf_range(reach * 0.3, reach * 0.7)
	var at := view._tile_position(cell + Vector2i(roundi(away.x), roundi(away.y)))
	at.y += 6.0 if slot == "amb.owl" else 3.5
	view.sfx.play(slot, at)


## 0..1: how near [param cell] is to a town wall's drawn tower.
func _tower_nearness(cell: Vector2i) -> float:
	var nearest := INF
	for ring: Dictionary in view._town_walls:
		for vertex: Vector2i in (ring["towers"] as Dictionary):
			nearest = minf(nearest, maxf(absi(vertex.x - cell.x), absi(vertex.y - cell.y)))
	return clampf((TOWER_FAR - nearest) / (TOWER_FAR - TOWER_NEAR), 0.0, 1.0)


## 0..1: how near [param cell] is to a building that serves a town.
func _town_nearness(cell: Vector2i) -> float:
	var nearest := INF
	for building: Dictionary in view._terrain.get("buildings", []):
		if str(building.get("town", "")) == "" or not building.get("rect") is Rect2i:
			continue
		var rect: Rect2i = building["rect"]
		var dx := maxi(0, maxi(rect.position.x - cell.x, cell.x - rect.end.x + 1))
		var dy := maxi(0, maxi(rect.position.y - cell.y, cell.y - rect.end.y + 1))
		nearest = minf(nearest, maxf(dx, dy))
	return clampf((TOWN_FAR - nearest) / (TOWN_FAR - TOWN_NEAR), 0.0, 1.0)


## Each stream's loop at the point of its course nearest [param cell],
## held while it is within the stream's reach (and a little over, so it
## isn't made and freed at the edge).
func _place_streams(cell: Vector2i) -> void:
	var streams: Array = view._terrain.get("streams", [])
	if not is_same(streams, _stream_paths):
		for player: Variant in _streams.values():
			if is_instance_valid(player):
				player.queue_free()
		_streams.clear()
		_stream_paths = streams
	var reach := float(SoundKit.reach("amb.stream"))
	for i in streams.size():
		var path: Array = (streams[i] as Dictionary).get("path", [])
		var player: Variant = _streams.get(i)
		if player != null and not is_instance_valid(player):
			player = null
		var near := nearest_on(path, Vector2(cell))
		if near.is_empty() or float(near.distance) > reach + 2.0:
			if player != null:
				player.queue_free()
			_streams.erase(i)
			continue
		var at := view._tile_position(path[near.at])
		if int(near.at) + 1 < path.size():
			at = at.lerp(view._tile_position(path[int(near.at) + 1]), float(near.t))
		if player == null:
			player = view.sfx.hold("amb.stream", at)
			if player == null:
				continue
			_streams[i] = player
		view.sfx.steer(player, at, 1.0, duck_db)


## Each pond (a closed water of the terrain's "waters", 559) within its reach
## of [param cell] held at the point of its shore nearest the listener
## (pond_shore), sliding round it as they walk the bank (805 amended (9)).
func _place_ponds(cell: Vector2i) -> void:
	var waters: Array = view._terrain.get("waters", [])
	if not is_same(waters, _pond_waters):
		for player: Variant in _ponds.values():
			if is_instance_valid(player):
				player.queue_free()
		_ponds.clear()
		_pond_waters = waters
	var reach := float(SoundKit.reach("amb.pond"))
	for i in waters.size():
		var player: Variant = _ponds.get(i)
		if player != null and not is_instance_valid(player):
			player = null
		var near := pond_shore(waters[i], Vector2(cell))
		if near.is_empty() or float(near.distance) > reach + 2.0:
			if player != null:
				player.queue_free()
			_ponds.erase(i)
			continue
		var on: Vector2 = near.at
		var at := Vector3(on.x, view._tile_position(Vector2i(on.round())).y, on.y)
		if player == null:
			player = view.sfx.hold("amb.pond", at)
			if player == null:
				continue
			_ponds[i] = player
		view.sfx.steer(player, at, 1.0, duck_db)


## The point of [param water]'s shore nearest [param to] (cells), and how far:
## {at: Vector2, distance}; {} for a water that isn't a pond (not closed, or
## under three points). The closed curve is its shore (Client3D._curve_near).
static func pond_shore(water: Dictionary, to: Vector2) -> Dictionary:
	if not bool(water.get("closed", false)):
		return {}
	var points: PackedVector2Array = (water.get("curve", {}) as Dictionary).get("points", PackedVector2Array())
	if points.size() < 3:
		return {}
	var ring: Array = Array(points)
	ring.append(points[0])
	var near := nearest_on(ring, to)
	var a: Vector2 = ring[near.at]
	var b: Vector2 = ring[mini(int(near.at) + 1, ring.size() - 1)]
	return {"at": a.lerp(b, float(near.t)), "distance": float(near.distance)}


## Each stream's fall within its reach of [param cell] held, at the fall
## (the cell below its step), as loud as fall_db has its drop.
func _place_falls(cell: Vector2i) -> void:
	var falls: Array = view.stream_falls
	if not is_same(falls, _fall_list):
		for player: Variant in _falls.values():
			if is_instance_valid(player):
				player.queue_free()
		_falls.clear()
		_fall_list = falls
	var reach := SoundKit.reach("amb.falls")
	for i in falls.size():
		var fall: Dictionary = falls[i]
		var player: Variant = _falls.get(i)
		if player != null and not is_instance_valid(player):
			player = null
		var at_cell: Vector2i = fall["cell"]
		if maxi(absi(at_cell.x - cell.x), absi(at_cell.y - cell.y)) > reach + 2:
			if player != null:
				player.queue_free()
			_falls.erase(i)
			continue
		var at := view._tile_position(at_cell)
		if player == null:
			player = view.sfx.hold("amb.falls", at)
			if player == null:
				continue
			_falls[i] = player
		view.sfx.steer(player, at, 1.0, fall_db(float(fall["drop"])) + duck_db)


## How much louder or quieter (dB) a fall of [param drop] metres is heard
## than its slot: FALL_DB.x at Client3D.FALL_LEAST, up to FALL_DB.y at
## FALL_LOUDEST and over.
static func fall_db(drop: float) -> float:
	return lerpf(FALL_DB.x, FALL_DB.y, clampf(inverse_lerp(Client3D.FALL_LEAST, FALL_LOUDEST, drop), 0.0, 1.0))


## The point of [param path] (cells in order, each beside the one before)
## nearest [param to], as the cells' line runs: {at: the index of the
## segment's first cell, t: 0..1 along it, distance: in cells}; {} for
## an empty path.
static func nearest_on(path: Array, to: Vector2) -> Dictionary:
	var best := {}
	for i in maxi(1, path.size() - 1) if not path.is_empty() else 0:
		var a := Vector2(path[i])
		var along := Vector2(path[mini(i + 1, path.size() - 1)]) - a
		var t := 0.0 if along.is_zero_approx() else clampf((to - a).dot(along) / along.length_squared(), 0.0, 1.0)
		var distance := to.distance_to(a + along * t)
		if best.is_empty() or distance < float(best.distance):
			best = {"at": i, "t": t, "distance": distance}
	return best


## The draft (amb.draft, 608 amended's clue): a cool breath through the
## hidden door, from the middle of its edge (terrain "niches", the entry of
## kind "hidden"), heard from whichever cell beside the edge hears it best,
## while that edge's Door is shut; off once it opens, or with no such niche.
func _place_draft(cell: Vector2i) -> void:
	var best := {}
	var edge := Vector3i.ZERO
	for niche: Variant in view._terrain.get("niches", []):
		if not (niche is Dictionary and str(niche.get("kind", "")) == "hidden"):
			continue
		# As the niche's draw reads it (Client3D, 608): its edge, else the one
		# behind its cell.
		edge = niche.get("edge", Terrain.edge_key(niche["cell"], -(niche["out"] as Vector2i)))
		var door := World.door_on(edge)
		if door != null and door.is_open():
			break
		for side: Vector2i in Terrain.edge_cells(edge):
			if maxi(absi(side.x - cell.x), absi(side.y - cell.y)) > SoundKit.reach("amb.draft"):
				continue
			var heard := Sfx.hearing("amb.draft", side, cell)
			if heard.heard and (best.is_empty() or float(heard.db) > float(best.db)):
				best = heard
		break
	if best.is_empty():
		if _draft != null and _draft.playing:
			_draft.stop()
		return
	if _draft == null:
		var stream := _stream("amb.draft")
		if stream == null:
			return
		_draft = AudioStreamPlayer3D.new()
		_draft.stream = stream
		_draft.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		add_child(_draft)
	var cells := Terrain.edge_cells(edge)
	_draft.bus = "Ambience" + (Sfx.MUFFLED_SUFFIX if best.muffled else "")
	_draft.position = (view._tile_position(cells[0]) + view._tile_position(cells[1])) / 2.0 + Vector3.UP
	_draft.volume_db = SoundKit.volume_db("amb.draft") + float(best.db)
	if not _draft.playing:
		_draft.play()


## The cold forge lit (813 amended (6)): the forge cells of [param plates]
## (terrain "plates") whose set is of kind "forge" and whose door, on its
## "edge", [param is_open] says is open (dungeon's 813 amended (4): it opens
## as the forge catches and stays open the generation), where Ambience holds
## amb.forge_roar.
static func lit_forges(plates: Array, is_open: Callable) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for plate: Variant in plates:
		if plate is Dictionary and str(plate.get("kind", "")) == "forge" and plate.get("forge") is Vector2i \
				and plate.has("edge") and bool(is_open.call(plate["edge"])):
			out.append(plate["forge"])
	return out


## Whether the Door on [param edge] stands open (none: shut).
func _door_open(edge: Variant) -> bool:
	if not edge is Vector3i:
		return false
	var door := World.door_on(edge)
	return door != null and door.is_open()


## The torch loop at the nearest torch heard from [param cell], and the
## campfire's at the nearest camp's fire (777, sound's side) or place fire
## (the square's: Client3D.place_fires, heard as a camp's, not a torch), else off.
func _place_torch(cell: Vector2i) -> void:
	_place_point("amb.torch_fire", view.torch_fires(), cell)
	var camp_fires := {}
	for at: Vector2i in view.camp_fires():
		camp_fires[at] = CAMP_FIRE_DB
	_place_point("amb.campfire", view.campfire_cells(), cell, [], camp_fires)
	_place_point(HEARTH, hearth_sources(view.hearth_cells(), World.is_walkable), cell, view.hearth_rooms())
	var camps: Array = view._terrain.get("camps", [])
	var people := _camp_people()
	var held := held_camps(camps, people)
	var woken := woken_camps(camps, people.get("woken", []))
	for at: Vector2i in held[BANDIT_TALK]:
		if not camp_wake.has(at):
			camp_wake[at] = Vector2(0.0 if at in woken else 1.0, 0.0 if at in woken else float(CAMP_WAKE["rest_s"]))
	_camp_woken.clear()
	for at: Vector2i in woken:
		_camp_woken[at] = true
	var night := float(CAMP_NIGHT_DB) * (1.0 - day_share(DayNight.daylight(DayNight.now())))
	for slot: String in CAMP_TALK:
		if slot != BANDIT_TALK:
			_place_point(slot, held[slot], cell)
			continue
		# The bandits' murmur: a camp gone silent (camp_wake's share 0) is not placed.
		var talking: Array[Vector2i] = []
		var lifts := {}
		for at: Vector2i in held[slot]:
			if camp_wake[at].x > 0.0:
				talking.append(at)
				lifts[at] = night
		var best := _place_point(slot, talking, cell, [], lifts)
		_murmur_at = best.get("cell", Vector2i(-1, -1))
		_murmur_db = float(best.get("db", 0.0))


## The camps' murmur (795 amended (2), reading 793, maps' side's "mix"): each
## loop, the mixes it is heard at and who must be by the fire for it: the
## bandits' talk while a bandit holds a "bandit" or "mixed" camp, the
## traders' while its trader is there, so an emptied camp falls silent but
## for its fire, and a mixed one cleared of bandits keeps only its trader's.
const CAMP_TALK := {"amb.camp_bandit": {"mixes": ["bandit", "mixed"], "who": "bandits"},
		"amb.camp_trader": {"mixes": ["trader", "mixed"], "who": "traders"}}
## The bandits, by monster kind (enemy-ai's 793 rows); a captive never counts.
const CAMP_HOLDERS: Array[String] = ["bandit", "bandit_brute"]
## A camp trader (799, npc's side), by the start of his node's name
## ("Resident_" + Offers.CAMP): he has no kind on a client.
const CAMP_TRADER_PREFIX := "Resident_camp_"
const CAMP_HELD_CELLS := 4
## The camps heard from the road (974). The bandits' murmur is the warning a
## camp gives: heard 12 cells off by day in the open (its slot's gain and
## range 14, the bandits' leash), CAMP_NIGHT_DB more by night. It falls silent
## as the first of its bandits (CAMP_HOLDERS within CAMP_WAKE_CELLS of its
## fire, the leash: one gone off hunting still counts) leaves IDLE, over
## CAMP_WAKE "out_s", so no tell or blow is played over
## it, and comes back over "in_s" once every one has been IDLE "rest_s"
## (enemy-ai: SUSPICIOUS counts, a noise or a glimpse, the step a player may
## still turn back at). A camp's own fire (Client3D.camp_fires) is heard
## CAMP_FIRE_DB over the square's, which keeps 967's level: under the murmur,
## under every blow.
const BANDIT_TALK := "amb.camp_bandit"
const CAMP_NIGHT_DB := 2.0
const CAMP_FIRE_DB := 14.0
const CAMP_WAKE := {"out_s": 1.5, "in_s": 4.0, "rest_s": 10.0}
const CAMP_WAKE_CELLS := 14


## The camps of [param camps] (Level.camps_of) with a woken bandit (a cell of
## [param woken]) within CAMP_WAKE_CELLS of their fire.
static func woken_camps(camps: Array, woken: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for camp: Dictionary in camps:
		var at: Vector2i = camp["at"]
		if woken.any(func(h: Vector2i) -> bool: return maxi(absi(h.x - at.x), absi(h.y - at.y)) <= CAMP_WAKE_CELLS):
			out.append(at)
	return out


## A bandit camp's murmur, [param state] (its share 0..1, the seconds every
## holder has been at rest) [param delta] seconds on: falling to silence over
## CAMP_WAKE "out_s" while [param woken], never rising then; back over "in_s"
## once at rest "rest_s".
static func wake_step(state: Vector2, woken: bool, delta: float) -> Vector2:
	if woken:
		return Vector2(maxf(state.x - delta / float(CAMP_WAKE["out_s"]), 0.0), 0.0)
	var rest := state.y + delta
	var share := state.x
	if rest >= float(CAMP_WAKE["rest_s"]):
		share = minf(share + delta / float(CAMP_WAKE["in_s"]), 1.0)
	return Vector2(share, rest)


## Each bandit camp's murmur stepped (wake_step), and the one playing set to
## its share.
func _step_camps(delta: float) -> void:
	for at: Vector2i in camp_wake.keys():
		camp_wake[at] = wake_step(camp_wake[at], _camp_woken.has(at), delta)
	var player: AudioStreamPlayer3D = points.get(BANDIT_TALK)
	if player != null and player.playing and camp_wake.has(_murmur_at):
		player.volume_db = _murmur_db + linear_to_db(maxf(camp_wake[_murmur_at].x, 0.0001))


## Each CAMP_TALK loop's fires of [param camps] (Level.camps_of) with one of
## its people within CAMP_HELD_CELLS: [param people] is {"bandits": cells,
## "traders": cells}.
static func held_camps(camps: Array, people: Dictionary) -> Dictionary:
	var out := {}
	for slot: String in CAMP_TALK:
		out[slot] = [] as Array[Vector2i]
	for camp: Dictionary in camps:
		var at: Vector2i = camp["at"]
		for slot: String in CAMP_TALK:
			var talk: Dictionary = CAMP_TALK[slot]
			var near: Array = people.get(talk["who"], [])
			if str(camp["mix"]) in talk["mixes"] and near.any(func(h: Vector2i) -> bool:
					return maxi(absi(h.x - at.x), absi(h.y - at.y)) <= CAMP_HELD_CELLS):
				(out[slot] as Array[Vector2i]).append(at)
	return out


## The cells of the living bandits and camp traders the view draws, and of
## the bandits not IDLE ("woken", 974).
func _camp_people() -> Dictionary:
	var bandits: Array[Vector2i] = []
	var woken: Array[Vector2i] = []
	var traders: Array[Vector2i] = []
	for id: int in view._puppets:
		var body := instance_from_id(id) as GridEntity
		if body == null or (body is Monster and body.hp <= 0):
			continue
		if body is Monster and str((body as Monster).spawn_spec.get("kind", "")) in CAMP_HOLDERS:
			bandits.append(body.tile)
			if (body as Monster).alert != Monster.Alert.IDLE:
				woken.append(body.tile)
		elif body is Resident and str(body.name).begins_with(CAMP_TRADER_PREFIX):
			traders.append(body.tile)
	return {"bandits": bandits, "traders": traders, "woken": woken}


## The goers among [param bodies] (920): residents but the taverner
## (TAVERN "not_goers", by trade), none asleep (TAVERN "quiet"); a companion
## or a player never counts.
static func goers(bodies: Array) -> int:
	var count := 0
	for body: Variant in bodies:
		if body is Resident and not body is Companion and str(body.trade) not in TAVERN["not_goers"] 				and str(body.activity) not in TAVERN["quiet"]:
			count += 1
	return count


## A tavern room's talk (0..1) with [param count] goers, in [param tavern]
## (a room with a tavern's hearth) or not: silent with none, full at
## TAVERN "murmur_full".
static func murmur_weight(count: int, tavern: bool) -> float:
	return clampf(float(count) / float(TAVERN["murmur_full"]), 0.0, 1.0) if tavern else 0.0


## The bodies the view draws in its zone (its puppets), as the player sees them.
func _room_bodies() -> Array:
	var out := []
	for id: int in view._puppets:
		var body := instance_from_id(id) as GridEntity
		if body != null:
			out.append(body)
	return out


## Whether [param at] and [param cell] are both in [param room] (920
## amended (1)): false for an empty room.
static func in_room(room: Rect2i, at: Vector2i, cell: Vector2i) -> bool:
	return room.has_area() and room.has_point(at) and room.has_point(cell)


## Where each hearth of [param cells] is heard from (920): its own cell if
## [param walkable] says so, else the first walkable cell beside it (a wall
## hearth's room side), else its own.
static func hearth_sources(cells: Array[Vector2i], walkable: Callable) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Vector2i in cells:
		var at := cell
		if not bool(walkable.call(cell)):
			for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if bool(walkable.call(cell + way)):
					at = cell + way
					break
		out.append(at)
	return out


## [param slot]'s loop at whichever of [param cells] is heard best from
## [param cell] within its reach (Sfx.hearing), else off. [param rooms], in
## [param cells]' order: a source and a listener both inside its room hear
## each other clear of what stands between (920 amended (1): a tavern's
## hearth over its tables); a missing or empty room changes nothing.
## [param lifts]: a source's cell -> dB it is heard over the slot's gain (974:
## a camp's fire, the bandits' night). Returns {cell, db: heard gain} of the
## source placed, {} for none.
func _place_point(slot: String, cells: Array[Vector2i], cell: Vector2i, rooms: Array[Rect2i] = [], lifts: Dictionary = {}) -> Dictionary:
	var best := {}
	var best_cell := Vector2i.ZERO
	var reach := SoundKit.reach(slot)
	for i in cells.size():
		var at := cells[i]
		if maxi(absi(at.x - cell.x), absi(at.y - cell.y)) > reach:
			continue
		var heard := Sfx.hearing(slot, at, cell, -1, in_room(rooms[i] if i < rooms.size() else Rect2i(), at, cell))
		if heard.heard:
			heard["db"] = float(heard["db"]) + float(lifts.get(at, 0.0))
			if best.is_empty() or float(heard.db) > float(best.db):
				best = heard
				best_cell = at
	var placed := {} if best.is_empty() else {"cell": best_cell, "db": SoundKit.volume_db(slot) + float(best.db)}
	if slot in DEALT_POINTS:
		_deal_point(slot, best, best_cell)
		return placed
	var player: AudioStreamPlayer3D = points.get(slot)
	if best.is_empty():
		if player != null and player.playing:
			player.stop()
		return placed
	if player == null:
		var stream := _stream(slot)
		if stream == null:
			return {}
		player = AudioStreamPlayer3D.new()
		player.name = slot.replace(".", "_")
		player.stream = stream
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		add_child(player)
		points[slot] = player
	player.bus = "Ambience" + (Sfx.MUFFLED_SUFFIX if best.muffled else "")
	player.position = view._tile_position(best_cell) + Vector3.UP
	player.volume_db = SoundKit.volume_db(slot) + float(best.db)
	if not player.playing:
		player.play()
	return placed


## A dealt point's (DEALT_POINTS) takes from [param best_cell] as [param best]
## hears it (_place_point's best), else stilled.
func _deal_point(slot: String, best: Dictionary, best_cell: Vector2i) -> void:
	var dealt: Turns = turns.get(slot)
	if best.is_empty():
		if dealt != null:
			dealt.stop()
		return
	if dealt == null:
		if SoundKit.files(slot).is_empty():
			return
		dealt = Turns.new(slot, DEALT_FADE, _rng)
		turns[slot] = dealt
	dealt.place(self, view._tile_position(best_cell) + Vector3.UP, "Ambience" + (Sfx.MUFFLED_SUFFIX if best.muffled else ""),
			SoundKit.volume_db(slot) + float(best.db))
	points[slot] = dealt.player()


func _set_level(bed: String, level: float) -> void:
	var player: AudioStreamPlayer = players.get(bed)
	if level < SILENT:
		if player != null and player.playing:
			player.stop()
		return
	if player == null:
		var stream := _stream(bed)
		if stream == null:
			return
		player = AudioStreamPlayer.new()
		player.stream = stream
		add_child(player)
		players[bed] = player
	var roofed := (bed in OUTDOOR_BEDS or bed in TOWN_BEDS) and view != null and view.sfx.listener != null and World.fields != null \
			and not World.fields.under_sky(view.sfx.listener)
	player.bus = "Ambience" + (Sfx.MUFFLED_SUFFIX if roofed else "")
	player.volume_db = SoundKit.volume_db(bed) + linear_to_db(level) + duck_db
	if not player.playing:
		# Start somewhere along it, so two visits don't begin alike.
		player.play(randf() * maxf(player.stream.get_length() - 1.0, 0.0))


## Whether the listener is under a roof (an outdoor bed heard on its muffled twin).
func _roofed() -> bool:
	return view != null and view.sfx != null and view.sfx.listener != null and World.fields != null and not World.fields.under_sky(view.sfx.listener)


## The forest's calls (FOREST_DAY): when one is due and calls_open lets it,
## a bird or a gust, flat, at the forest's day weight; else tried again soon.
func _forest_calls(delta: float) -> void:
	_next_call -= delta
	if _next_call > 0.0:
		return
	_next_call = float(FOREST_DAY["retry_s"])
	if view == null or view.sfx == null or view.sfx.listener == null:
		return
	var cell: Vector2i = view.sfx.listener
	var weight := forest_day_weight(levels)
	var tension := view.music.tension if view.music != null else 0.0
	var sky := World.fields == null or World.fields.under_sky(cell)
	if not calls_open(weight, _town_nearness(cell), sky, tension, view.creature_near(cell, int(FOREST_DAY["quiet_cells"]))):
		return
	var slot := GUST if _rng.randf() < float(FOREST_DAY["gust_share"]) else BIRD
	if SoundKit.files(slot).is_empty():
		slot = BIRD if slot == GUST else GUST
	if not SoundKit.files(slot).is_empty():
		view.sfx.play_flat(slot, 1.0, linear_to_db(minf(weight, 1.0)) + duck_db)
		calls_played.append(slot)
	var every: Vector2 = FOREST_DAY["call_every_s"]
	_next_call = _rng.randf_range(every.x, every.y)


## The forest's day weight in [param at] (bed -> weight): its open bed's and
## its canopy's (amb.forest_deep_day) together.
static func forest_day_weight(at: Dictionary) -> float:
	return float(at.get(FOREST, 0.0)) + float(at.get("amb.forest_deep_day", 0.0))


## Whether the forest's calls may play: its day weight at FOREST_DAY
## "call_weight" or over, out of every town ([param town] 0), under the sky,
## no fight's tension, and no creature drawn within "quiet_cells".
static func calls_open(weight: float, town: float, under_sky: bool, tension: float, creature_near: bool) -> bool:
	return weight >= float(FOREST_DAY["call_weight"]) and town <= 0.0 and under_sky and tension <= 0.0 and not creature_near


## A take of [param slot], set to loop; null when it has none.
static func _stream(slot: String) -> AudioStream:
	return Sfx.looping(slot)
