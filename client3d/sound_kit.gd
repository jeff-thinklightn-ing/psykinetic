class_name SoundKit
extends RefCounted
## The game's sounds, by slot: everything the game plays is a named slot in
## art/audio/slots.json (its bus, how far it carries and whether monsters
## hear it, where it is played and where its takes came from), and
## SoundKit.streams(slot) is how Sfx gets one. A slot is played from, in
## order:
##
## - its own takes: art/audio/<category>/<slot>/<slot>.ogg (more takes
##   <slot>.2.ogg, <slot>.3.ogg ...; .wav too), its "source" saying whose;
## - else its third-party takes, listed in art/audio/takes.json (written by
##   tools/sound_take.ps1): each a file cut from a source the manifest
##   names, with its original and its sha256. A source stored "external"
##   (the Sonniss bundles, whose licence forbids sharing the files) keeps
##   its takes outside the repo, in the sound library's takes/ folder,
##   copied into art/audio/external/ (git ignores it) by
##   tools/sound_sync.ps1; until they are copied there, the slot plays as
##   if it had none;
## - else its fill: files of a third-party source the manifest names (today
##   Kenney's two CC0 packs, in art/audio/sfx/);
## - else its fallback, another slot (a footstep on grass sounds as the
##   generic footstep until it has takes of its own);
## - else a placeholder: a short blip, its pitch by bus, so a gap is heard
##   and not mistaken for a sound (a bed: silence).
##
## A positional slot names the sim's noise kind it goes with ("noise", as
## World.noise makes it): what players hear and what monsters hear come
## from the one radius (NOISES). A slot whose noise is null is not heard by
## monsters; its "range" is how far players hear it.

const MANIFEST := "res://art/audio/slots.json"
const TAKES := "res://art/audio/takes.json"
const ROOT := "res://art/audio/"
const TYPES := ["oneshot", "loop", "bed"]
const BUSES := ["sfx", "ambience", "voice", "ui", "music"]
const EXTENSIONS := ["ogg", "wav"]
## The sim's noises a slot may name, cells heard (Chebyshev; half with no
## clear line): Senses' own radii, so a sound carries as far for players as
## for monsters. A footstep's is the body's (Senses.step_radius) where the
## body is known.
const NOISES := {
	"step": Senses.NOISE_STEP, "speech": Senses.NOISE_SPEECH, "shout": Senses.NOISE_SHOUT,
	"whisper": Senses.NOISE_WHISPER, "fight": Senses.NOISE_FIGHT, "door": Senses.NOISE_DOOR,
	"door_struck": Senses.NOISE_DOOR_STRUCK, "door_broken": Senses.NOISE_DOOR_BROKEN,
	"door_rattle": Senses.NOISE_RATTLE, "latch": Senses.NOISE_LATCH, "rummage": Senses.NOISE_RUMMAGE,
	"break": Senses.NOISE_BREAK, "thud_light": Senses.NOISE_THUD_LIGHT, "thud_heavy": Senses.NOISE_THUD_HEAVY,
	"call": Senses.NOISE_CALL, "rout": Senses.NOISE_ROUT, "charge": Animal.NOISE_CHARGE,
	"bow": preload("res://sim/world.gd").NOISE_BOW,
}
## A slot's noise that is one radius of a sim kind: the kind World.noise
## makes for it.
const NOISE_KINDS := {"thud_light": "thud", "thud_heavy": "thud"}
## The placeholder blip: its pitch by bus (Hz), how long (s) and how loud.
const PLACEHOLDER_PITCH := {"sfx": 660.0, "voice": 440.0, "ui": 990.0}
const PLACEHOLDER_SECONDS := 0.09
const PLACEHOLDER_DB := -14.0

static var _manifest: Dictionary = {}
static var _takes: Dictionary = {}
static var _takes_read := false
## Slot -> the files it plays (res:// paths), resolved once.
static var _files: Dictionary[String, Array] = {}
## Slot -> played_from(slot) on disk, resolved once: Music weighs its
## layers by it four times a second (perf: uncached, ResourceLoader.exists
## over every take name cost 2-4 ms a weigh).
static var _played_from: Dictionary[String, String] = {}
static var _placeholders: Dictionary[String, AudioStreamWAV] = {}


static func manifest() -> Dictionary:
	if _manifest.is_empty():
		# The server's export leaves art/audio out, and the Credits still ask (decision 406).
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST)) if FileAccess.file_exists(MANIFEST) else {}
		_manifest = parsed if parsed is Dictionary and not parsed.is_empty() else {"slots": {}}
	return _manifest


## Slot -> its third-party takes ({file, from, original, sha256, ...} each),
## from TAKES.
static func all_takes() -> Dictionary:
	if not _takes_read:
		_takes_read = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TAKES)) if FileAccess.file_exists(TAKES) else {}
		_takes = parsed.get("takes", {}) if parsed is Dictionary else {}
	return _takes


static func slots() -> Dictionary:
	return manifest().get("slots", {})


static func has(slot: String) -> bool:
	return slots().has(slot)


static func spec(slot: String) -> Dictionary:
	return slots().get(slot, {})


static func bus(slot: String) -> String:
	return str(spec(slot).get("bus", "sfx"))


static func volume_db(slot: String) -> float:
	return float(spec(slot).get("volume_db", 0.0))


static func positional(slot: String) -> bool:
	return bool(spec(slot).get("positional", true))


## The cut group [param slot] plays in ("" none; 395 amended (1)): played flat,
## it fades the group's last sound still playing (Sfx.CUT_SECONDS), so cues
## clicked fast (the store's buys) are one each, never stacked louder.
static func cut(slot: String) -> String:
	return str(spec(slot).get("cut", ""))


## The noise [param slot] names (a key of NOISES), or "" when monsters do
## not hear it.
static func noise(slot: String) -> String:
	var kind: Variant = spec(slot).get("noise")
	return str(kind) if kind != null else ""


## The sim noise kind [param slot] goes with (World.noise's), or "".
static func noise_kind(slot: String) -> String:
	return str(NOISE_KINDS.get(noise(slot), noise(slot)))


## How far [param slot] is heard, in cells: its noise's radius, else its
## range; 0 for one that is not positional.
static func reach(slot: String) -> int:
	if not positional(slot):
		return 0
	var kind := noise(slot)
	return int(NOISES.get(kind, 0)) if kind != "" else int(spec(slot).get("range", 0))


## Where [param slot]'s own takes go.
static func folder(slot: String) -> String:
	return ROOT + str(spec(slot).get("category", "")) + "/" + slot + "/"


## [param slot]'s own takes on disk: <slot>.ogg, <slot>.2.ogg ... while
## each next one is there.
static func own_files(slot: String) -> Array[String]:
	var out: Array[String] = []
	for i in range(1, 100):
		var found := ""
		for extension: String in EXTENSIONS:
			var path := folder(slot) + (slot if i == 1 else "%s.%d" % [slot, i]) + "." + extension
			if ResourceLoader.exists(path):
				found = path
				break
		if found == "":
			break
		out.append(found)
	return out


## [param slot]'s fill files (res:// paths), whether or not they are there.
static func fill_files(slot: String) -> Array[String]:
	var out: Array[String] = []
	var fill: Dictionary = spec(slot).get("fill", {})
	var source: Dictionary = manifest().get("sources", {}).get(str(fill.get("from", "")), {})
	for file: String in fill.get("files", []):
		out.append(str(source.get("path", ROOT)) + file)
	return out


## [param slot]'s third-party takes, as TAKES lists them.
static func takes(slot: String) -> Array:
	return all_takes().get(slot, [])


## The source the manifest names [param key].
static func source(key: String) -> Dictionary:
	return manifest().get("sources", {}).get(key, {})


## Where [param take] of [param slot] is (a res:// path), there or not.
static func take_path(slot: String, take: Dictionary) -> String:
	return str(source(str(take.get("from", ""))).get("path", ROOT)) + slot + "/" + str(take.get("file", ""))


## [param slot]'s third-party take files (res:// paths), whether or not
## they are there (an external one is there once synced).
static func take_files(slot: String) -> Array[String]:
	var out: Array[String] = []
	for take: Dictionary in takes(slot):
		out.append(take_path(slot, take))
	return out


## What [param slot] is filled from, by the manifest and the takes list
## (the same on every machine, synced or not): "own", "fill" (a third
## party's: takes or a fill) or "placeholder" (its fallback's sound or the
## blip).
static func filled_by(slot: String) -> String:
	if not own_files(slot).is_empty():
		return "own"
	if not takes(slot).is_empty():
		return "fill"
	return "fill" if not _existing(fill_files(slot)).is_empty() else "placeholder"


## The slot whose takes [param slot] plays: itself, or the first along its
## fallbacks that has some; "" for none (the placeholder). On disk (the
## default) a slot whose takes are listed but not synced has none; by the
## lists alone (on_disk false: the status) it has them.
static func played_from(slot: String, on_disk := true) -> String:
	if on_disk and _played_from.has(slot):
		return _played_from[slot]
	var found := _resolve_played_from(slot, on_disk)
	if on_disk:
		_played_from[slot] = found
	return found


static func _resolve_played_from(slot: String, on_disk: bool) -> String:
	var seen: Array[String] = []
	var at := slot
	while has(at) and at not in seen:
		var filled := not _playing(at).is_empty() if on_disk else filled_by(at) != "placeholder"
		if filled:
			return at
		seen.append(at)
		at = str(spec(at).get("fallback", ""))
	return ""


## The files [param slot] plays (res:// paths); empty for the placeholder.
static func files(slot: String) -> Array:
	if not _files.has(slot):
		var from := played_from(slot)
		_files[slot] = _playing(from) if from != "" else []
	return _files[slot]


## [param slot]'s own takes there, else its third-party takes there, else
## its fill there.
static func _playing(slot: String) -> Array[String]:
	var found := own_files(slot)
	if found.is_empty():
		found = _existing(take_files(slot))
	if found.is_empty():
		found = _existing(fill_files(slot))
	return found


## Grounds a footstep has its own slots for (others sound as stone).
const STEP_GROUNDS := ["grass", "dirt", "stone", "sand", "water"]
## A body's size for its footsteps, by mass (kg): small under the first,
## large from the second (a sneak is small, a player or a brute medium).
const STEP_MASS := [50.0, 100.0]


## An animal's feet (enemy-ai's kinds), for its footsteps.
const FEET := {"deer": "hooves", "stag": "hooves", "boar": "hooves", "rabbit": "paws", "wolf": "claws",
		"boar_king": "hooves_heavy", "hill_cat": "paws", "old_wolf": "claws"}


## The footstep slot for a body of [param mass] on [param ground] (a floor
## kind, or "water"); an animal of [param creature] kind (FEET) steps on its
## own feet on any dry ground, and splashes by its mass in water or a ford,
## as any other body does (505 amended (3)).
static func footstep(ground: String, mass: float, creature := "") -> String:
	if FEET.has(creature) and ground != "water":
		return "sfx.footstep_%s" % FEET[creature]
	var size := "small" if mass < STEP_MASS[0] else "medium" if mass < STEP_MASS[1] else "large"
	return "sfx.footstep_%s_%s" % [ground if ground in STEP_GROUNDS else "stone", size]


## The monster kinds that are goblins (and one of no kind), whose cries
## are the goblin's slots, pitched by size: an imp high, a brute low.
const GOBLINS := ["", "imp", "brute", "sneak"]
const CREATURE_PITCH := {"imp": 1.15, "brute": 0.8, "sneak": 1.05, "great_bear": 0.85, "boar_king": 0.85, "old_wolf": 0.8}


## The kind [param creature] (a monster's kind) is heard as: the kind it is
## drawn as (Monster.drawn_kind, 952: the digger as the kobold, the sneak), so
## its cries, pitch, steps and death are that kind's. Every kind-keyed lookup
## here reads it.
static func heard_kind(creature: String) -> String:
	return Monster.drawn_kind(creature) if creature != "" else ""


## [param creature]'s pitch (CREATURE_PITCH, by heard_kind), 1 for most.
static func pitch(creature: String) -> float:
	return float(CREATURE_PITCH.get(heard_kind(creature), 1.0))


## Whether [param creature] cries as a goblin (GOBLINS, by heard_kind).
static func goblin(creature: String) -> bool:
	return heard_kind(creature) in GOBLINS


## The digger's pick (952, package "a first fight"): one chink at a time
## while Monster.at_work (Client3D._dig_beat). Its range is
## Monster.DIG_REACH, which a companion's ear reads too (sound_kit_test holds
## the two equal).
const DIG := "sfx.digger_pick"
## The slot a blow lands with, by the weapon [param id] it was struck with
## (World.wielded): bare hands a fist's, a blunt weapon (Items' blunt) a
## blunt one's, any other weapon a blade's; on flesh, or on metal where the
## one struck wears [param armour] (its armour's look, Items.armour_of) of
## ARMOUR_STRUCK, where bare hands knock as a blunt weapon does.
static func hit(id: String, armour := "") -> String:
	var bare := id == "" or Items.verb_of(id).is_empty()
	if armour in ARMOUR_STRUCK:
		return "sfx.hit_blunt_armor" if bare or bool(Items.def(id).get("blunt", false)) else "sfx.hit_blade_armor"
	if bare:
		return "sfx.hit_fist_flesh"
	return "sfx.hit_blunt_flesh" if bool(Items.def(id).get("blunt", false)) else "sfx.hit_blade_flesh"


## The armour looks a blow is heard on as metal (hit); leather and robes
## are heard as flesh.
const ARMOUR_STRUCK: Array[String] = ["plate", "mail"]


## The look of the armour [param entity] wears (its worn, a player's or
## companion's; Items.armour_of), "" for none or anyone else.
static func armour_look(entity: Object) -> String:
	var worn: Variant = entity.get("worn") if entity != null else null
	return str(Items.armour_of(worn).get("look", "")) if worn is String else ""


## The cells of [param now] not in [param before] (a zone's burning hearths,
## World.lit_hearths, as last heard and now): the hearths just lit (825).
static func newly_lit(before: Array, now: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Vector2i in now:
		if not before.has(cell):
			out.append(cell)
	return out


## The slot a blow taken on a guard makes: a shield's (Items tag shield)
## knock, else a weapon's parry.
static func block(guard_id: String) -> String:
	return "sfx.block_shield" if guard_id != "" and Items.has_tag(guard_id, "shield") else "sfx.block_weapon"


## How far a block's knock goes down in a frame a recoil booms (340 amended).
const RECOIL_DUCK_DB := 3.0


## The slot a stun of [param cause] makes at the stunned (GridEntity.stunned):
## a blow thrown back off a raised shield (&"guarded", 340 amended) its
## recoil's boom; any other stun, none ("").
static func recoil(cause: StringName) -> String:
	return "sfx.shield_recoil" if cause == &"guarded" else ""


## The slot a [param creature] (a monster's kind, "" for anyone else) makes
## stunned by its own charge into a tree, rock or wall (GridEntity.stunned,
## cause &"crash", 780 amended (16)): its own crash, else none.
static func crash(cause: StringName, creature: String) -> String:
	var slot := "sfx.%s_crash" % creature
	return slot if cause == &"crash" and creature != "" and has(slot) else ""


## A steadied body's set by its kind (843, sound's side): the apexes' and the
## draugr's own, the named chiefs' (by their base kinds) one humanoid stamp.
const STEADY_SLOTS := {"great_bear": "sfx.great_bear_steady", "old_wolf": "sfx.wolf_steady",
		"boar_king": "sfx.boar_king_steady", "draugr": "sfx.draugr_steady",
		"robber_brute": "sfx.chief_steady", "brute": "sfx.chief_steady", "sneak": "sfx.chief_steady"}
## A blow landing on a steadied body (843): a dull heavy thud in place of the hit.
const HIT_STEADIED := "sfx.hit_steadied"


## The slot a body of [param kind] makes as it steadies itself coming out of
## a stagger (843; combat calls it only for a steadied body): "" for none.
static func steady_slot(kind: String) -> String:
	return str(STEADY_SLOTS.get(heard_kind(kind), ""))


## A swing's slot: a two-handed weapon's heavier whoosh.
static func swing(id: String) -> String:
	return "sfx.swing_heavy" if id != "" and int(Items.def(id).get("hands", 1)) >= 2 and not Items.verb_of(id).is_empty() 			and str(Items.verb_of(id).get("kind", "")) != "ranged" else "sfx.swing"


## Items whose rest is a scabbard: their drawing and sheathing are a blade's.
const BLADES: Array[String] = ["knife", "dagger", "sword"]


## The slot for item [param id] going to its rest or, [param drawing], taken up
## from it (662, pc-character's rest poses): a blade's draw or sheathe, else
## gear's (a shield, spear, axe ...) draw or stow.
static func stow_slot(id: String, drawing: bool) -> String:
	if id in BLADES:
		return "sfx.blade_draw" if drawing else "sfx.blade_sheathe"
	return "sfx.gear_draw" if drawing else "sfx.gear_stow"


## Worn armour's slot by its noise kind (676 1b, World.armour_noise): plate's
## clank, mail's jingle; "" for none (leather, robes, nothing worn).
const ARMOUR_SLOTS: Dictionary[String, String] = {"plate": "sfx.armour_plate", "mail": "sfx.armour_mail"}
## Each kind's radius at a walk with physics' first knobs (plate 20 kg x 0.25,
## mail 10 kg x 0.2): its slot's own loudness. A step carrying twice as far
## is ARMOUR_DB_PER_DOUBLING louder, within ARMOUR_DB_RANGE.
const ARMOUR_WALK_RADIUS: Dictionary[String, float] = {"plate": 5.0, "mail": 2.0}
const ARMOUR_DB_PER_DOUBLING := 6.0
const ARMOUR_DB_RANGE := Vector2(-12.0, 6.0)
## A step this long after the last (s) or more starts from standing: heard
## at a walk.
const ARMOUR_STANDING := 1.0


static func armour_slot(kind: String) -> String:
	return ARMOUR_SLOTS.get(kind, "")


## dB over [param kind]'s slot for a step whose clank carries [param radius]
## cells (World.armour_noise): 0 at its walk's radius, louder as it carries
## further (a run, a heavier piece, physics' clank knobs turned up).
static func armour_db(kind: String, radius: int) -> float:
	var walk: float = ARMOUR_WALK_RADIUS.get(kind, 0.0)
	if walk <= 0.0 or radius <= 0:
		return ARMOUR_DB_RANGE.x
	return clampf(ARMOUR_DB_PER_DOUBLING * log(radius / walk) / log(2.0), ARMOUR_DB_RANGE.x, ARMOUR_DB_RANGE.y)


## A step's pace as the server reckons it (World.armour_noise: a walk 1, to
## 2) from [param seconds] since the body's last step as the client saw it;
## a first step, or one after standing, a walk.
static func step_pace(seconds: float) -> float:
	if seconds <= 0.0 or seconds >= ARMOUR_STANDING:
		return 1.0
	return clampf(World.CLANK_WALK_TICKS / (seconds * World.TICK_RATE), 0.0, 2.0)


## A person's voice slot for [param what] (effort_swing, effort_hurt,
## effort_lift, death), by its body (Player.body, Companion.body: male or
## female; decision 388), or [param body] for a monster drawn as a person
## (its look's, Client3D.person_words: a grave robber); "" for anyone else.
## Such a foe dies with a short grunt of its own (FOE_VOICES), not a
## player's scream (Jeff, the crypt's robbers: "too exaggerated").
static func voice(entity: Object, what: String, body := &"") -> String:
	if entity is Player or entity is Companion:
		return "voice.%s_%s" % [what, "female" if entity.get("body") == &"female" else "male"]
	if body in [&"male", &"female"]:
		return "voice.%s_%s" % [FOE_VOICES.get(what, what), body]
	return ""


## A monster drawn as a person: its own voice for these, else a player's.
const FOE_VOICES := {"death": "foe_death"}


## The slot a line of speech (the "speech" message) sounds as it is shown, ""
## for none: the draugr laughs as he turns on a refusal (735; Jeff: he "laughs
## as he attacks you"). The line is his own constant, so the server and this
## build agree; an older server's reworded line just goes unlaughed.
static func speech(entity: Object, text: String) -> String:
	return "voice.draugr_laugh" if entity is Draugr and text == Draugr.REFUSED else ""


## A cry (Monster.cried) -> the part of its slot's name after the creature;
## a creature's own name for one first (a wolf's call is its howl).
const CRIES := {"call": "alert", "rout": "rout"}
const OWN_CRIES := {"wolf": {"call": "howl"}, "deer": {"suspicious": "snort"},
		"great_bear": {"swipe": "growl", "slam": "growl", "charge": "growl"}, "boar_king": {"call": "roar", "bellow": "roar"},
		"hill_cat": {"call": "snarl"}}
## A kind that sounds as another (a stag as a deer).
const SOUNDS_AS := {"stag": "deer", "old_wolf": "wolf"}
## The biters (955), by the name they go by in slots (creature_slot_name: the old grey a
## wolf): a blow of theirs is a bite, heard as jaws, not as a weapon. SNAP as the jaws shut
## (Client3D._on_swung, in place of the whoosh, so alone when the bite meets air), BITE on a
## body (Client3D._struck_with, in place of the thud; plate and mail stay metal).
const BITERS: Array[String] = ["wolf"]
const SNAP := "sfx.wolf_snap"
const BITE := "sfx.wolf_bite"
## A told move's own cry as its red is laid (955; Client3D.creature_tell), by slot name, then
## the telegraph's kind: only for a tell the server cries nothing at. The lunge, the howl and
## the pant are cried by the server (Monster.cried: sfx.wolf_lunge, sfx.wolf_howl,
## sfx.wolf_pant), so they have no row here and never sound as the bite does. A goblin's told
## stab (the digger's, the only kind that tells one) gives a short effort, as the bite its snarl.
const TELL_CRIES := {"wolf": {"bite": "sfx.wolf_snarl"}, "goblin": {"stab": "sfx.goblin_stab_tell"}}


## The slot [param creature]'s (a monster's kind) jaws shut with as it bites (955), "" for a
## kind that is no biter (its swing whooshes as a weapon's).
static func snap(creature: String) -> String:
	return SNAP if creature_slot_name(creature) in BITERS else ""


## The slot [param creature]'s (a monster's kind) bite lands with on a body wearing
## [param armour] (armour_look) (955): "" for a kind that is no biter, or on plate or mail,
## heard as metal as any blow there is (hit).
static func bite(creature: String, armour := "") -> String:
	return BITE if creature_slot_name(creature) in BITERS and not armour in ARMOUR_STRUCK else ""


## The slot [param creature] (a monster's kind) cries as its told move of telegraph kind
## [param tell] is laid (955): "" for none, or a tree without the takes (no fallback: a
## warning is never blipped with another sound).
static func tell_cry(creature: String, tell: String) -> String:
	var slot := str((TELL_CRIES.get(creature_slot_name(creature), {}) as Dictionary).get(tell, ""))
	return slot if slot != "" and has(slot) and not files(slot).is_empty() else ""
## A creature's sounds while it is at peace (795): slot -> its average
## seconds between, each body on its own; a kind in IDLE_AS has another's
## (the boar king a boar's, pitched his own; Client3D._idle_voices).
const IDLE := {"boar": {"sfx.boar_grunt": 20.0, "sfx.boar_root": 30.0},
		"wolf": {"sfx.wolf_growl": 25.0}}
## An idle slot never sounds again, from any body, within its ms here (795
## amended (3): a pack of four growls in turn, never two at once).
const IDLE_APART_MS := {"sfx.wolf_growl": 5000}
const IDLE_AS := {"boar_king": "boar", "old_wolf": "wolf"}
## A town's people at rest (940, Client3D._idle_people): the activity words
## a person may make a small sound at (standing about, watching, leaning,
## listening, tending a stall: never at a work with a stroke, asleep,
## sitting or at a talk, where the murmur and the chatter speak), and each
## kind's share: a cleared throat in the person's own body's voice, a sniff,
## a shifted foot (SCUFF: the cell's own footstep, under the step). A person
## of no known body sniffs or shifts its feet. No cough: a cough from a well
## person would tell a player they are sick when they aren't (the shakes are
## a thing in this world, and the town's troubles are seen and felt), so the
## cough slots (voice.idle_cough_male, _female) are the sick's alone
## (sick_cough, 940 amended).
const IDLE_PEOPLE_WORDS: Array[String] = ["", "watch", "lean", "listen", "tend"]
const IDLE_PEOPLE := {"throat": 0.40, "sniff": 0.25, "scuff": 0.35}
const SCUFF := "scuff"


## A sick person's cough (940 amended; Client3D._idle_people, a resident
## whose ailing is set): in its body's voice, the male take with no body known.
static func sick_cough(body: StringName) -> String:
	return "voice.idle_cough_%s" % ("female" if body == &"female" else "male")


## The small sound a person at [param word] makes, drawn by [param pick]
## (0..1) from IDLE_PEOPLE's shares: a voice slot, SCUFF, or "" at a word
## not in IDLE_PEOPLE_WORDS. [param body] (&"male", &"female") voices a
## cleared throat; without one, it falls to the sniff.
static func idle_person(word: String, body: StringName, pick: float) -> String:
	if not word in IDLE_PEOPLE_WORDS:
		return ""
	var kind := "scuff"
	var upto := 0.0
	for each: String in IDLE_PEOPLE:
		upto += float(IDLE_PEOPLE[each])
		if pick < upto:
			kind = each
			break
	if kind == "scuff":
		return SCUFF
	if kind == "sniff" or not body in [&"male", &"female"]:
		return "voice.idle_sniff"
	return "voice.idle_%s_%s" % [kind, body]


## The sounds [param creature] (a monster's kind) makes at peace, slot ->
## its average seconds between (IDLE); empty for a kind with none.
static func idle(creature: String) -> Dictionary:
	var kind := heard_kind(creature)
	return IDLE.get(str(IDLE_AS.get(kind, kind)), {})


## The name a [param creature] (a monster's kind) goes by in slot names:
## "goblin" for the goblins, else its own or SOUNDS_AS's.
static func creature_slot_name(creature: String) -> String:
	var kind := heard_kind(creature)
	return "goblin" if kind in GOBLINS else str(SOUNDS_AS.get(kind, kind))


## The slot for a [param creature] (a monster's kind) crying
## [param cry_kind] (Monster.cried's kind): "" when there is none.
static func cry(creature: String, cry_kind: String) -> String:
	var own: Dictionary = OWN_CRIES.get(creature_slot_name(creature), {})
	var slot := "sfx.%s_%s" % [creature_slot_name(creature), own.get(cry_kind, CRIES.get(cry_kind, cry_kind))]
	if not has(slot) and CRIES_AS.has(creature):
		return cry(CRIES_AS[creature], cry_kind)  # His own first, else his kin's (780 amended (16)).
	return slot if has(slot) else ""


## A kind whose cries it has no slot of its own for are another's: the boar
## king's rout, struck squeal or grunt a boar's, at his pitch (780 amended (16)).
const CRIES_AS := {"boar_king": "boar"}


## The slot a night watch's wave announces itself with (771; the "wave"
## message's kind: "wolves", "dead", "raiders"), "" for a kind this build
## doesn't know (a newer server's): it comes on unannounced.
static func wave(kind: String) -> String:
	return "sfx.wave_%s" % kind if kind != "" and has("sfx.wave_%s" % kind) else ""


## The slot [param creature] (a monster's kind) cries with, struck and not
## killed (764): a doe's bleat, a stag's own bellow, a rabbit's squeal; ""
## for a kind with none (a boar charges instead, a wolf fights).
static func struck(creature: String) -> String:
	for kind: String in [creature, creature_slot_name(creature)]:
		if has("sfx.%s_struck" % kind):
			return "sfx.%s_struck" % kind
	return ""


## The slot for a [param creature] (a monster's kind) dying: its own, else
## the goblin's.
static func death(creature: String) -> String:
	var slot := "sfx.%s_death" % creature_slot_name(creature)
	return slot if has(slot) else "sfx.goblin_death"


## The slot for [param entity], a breakable thing, broken: a crate's or
## cart's smash, else wood breaking.
static func breaking(entity: GridEntity) -> String:
	return "sfx.crate_break" if str(entity.spawn_spec.get("art", "")) in ["prop.crate", "prop.cart"] else "sfx.break_wood"


## The slot for opening [param entity]'s slots: a shop counter's store window,
## goods set down on its wooden top (TASK 80: a counter is not a chest); a
## temple's offering table, a coin laid in its bronze bowl (TASK 86); a cache
## by what it is drawn as (CACHE_OPENING: a pack's leather, a floorboard
## prised up, a stone shifted; 988 and its amendment (1)); a chest's lid, a
## crate's or cart's (Cargo), else a pack's leather.
static func opening(entity: GridEntity) -> String:
	if entity is Chest and (entity as Chest).shop:
		return "sfx.counter_open"
	if entity is Chest and (entity as Chest).temple:
		return "sfx.offering_open"
	if entity is Chest and CACHE_OPENING.has(str(entity.spawn_spec.get("art", ""))):
		return str(CACHE_OPENING[str(entity.spawn_spec.get("art", ""))])
	if entity is Chest:
		return "sfx.chest_open"
	return "sfx.crate_open" if entity is Cargo else "sfx.pack_open"


## A cache drawn as a pack left on the ground (heard as a pack, not a chest).
const CACHE_PACK_ART := "prop.cache_pack"
## The caches not drawn as a chest, by art, and the slot each opens with: a
## pack (its leather, heard as far as a chest), a loose floorboard, a heap of
## stones. None has a lid, so none shuts with a chest's (closing). A cache with
## no art of its own is drawn as a chest and heard as one.
const CACHE_OPENING := {
	CACHE_PACK_ART: "sfx.cache_pack_open",
	"prop.cache_floorboard": "sfx.floorboard_open",
	"prop.cache_stones": "sfx.stones_open",
}


## The slot [param entity]'s row shuts with as the pack panel lets it go:
## a chest's lid; "" for a counter, a shop's or a temple's (no lid: the
## window's own close is heard, TASK 80, TASK 86), for a cache drawn as a
## pack, a floorboard or stones (no lid either: 988 amended (1)), and for
## anything else.
static func closing(entity: GridEntity) -> String:
	if entity is Chest and ((entity as Chest).shop or (entity as Chest).temple):
		return ""
	if entity is Chest and CACHE_OPENING.has(str(entity.spawn_spec.get("art", ""))):
		return ""
	return "sfx.chest_close" if entity is Chest else ""


## A thing of [param id] put down, picked up, or thrown and landing
## ([param what]: "drop", "pickup", "land"): light under World.THUD_HEAVY_KG,
## heavy from it (the sim's thud noises split there too).
static func handled(id: String, what: String) -> String:
	var weight := "heavy" if Items.weight_of(id) >= World.THUD_HEAVY_KG else "light"
	match what:
		"pickup":
			return "sfx.item_pickup_" + weight
		"land":
			return "sfx.thrown_land_" + weight
	return "sfx.item_drop_" + weight


## The sounds' credits for the game's Credits (decision 406):
## {summary: "Sounds: <each source a slot plays from now, by name>",
##  entries: [{title, by, license, url}] each sound a take was cut from that
##  has a maker (Freesound's: CC BY asks it, CC0 has it too), once however
##  many takes it gave}.
static func credits() -> Dictionary:
	var sources: Dictionary = manifest().get("sources", {})
	var all := slots().keys()
	all.sort()
	var used: Array[String] = []
	for name: String in sources:
		for slot: String in all:
			if filled_by(slot) != "placeholder" and name in _sources_of(slot):
				# "Impact Sounds 1.0, Kenney" -> Kenney; "Freesound" as it is.
				var full := str(sources[name].get("name", name))
				var short := full.get_slice(", ", 1) if ", " in full else full
				if short not in used:
					used.append(short)
				break
	used.sort()
	var seen := {}
	var entries: Array[Dictionary] = []
	for slot: String in all:
		for take: Dictionary in takes(slot):
			var url := str(take.get("url", ""))
			if str(take.get("by", "")) == "" or seen.has(url):
				continue
			seen[url] = true
			var original := str(take.get("original", ""))
			var title := original.get_slice(": ", 1) if ": " in original else original
			title = title.get_slice(" (from ", 0)
			# Freesound titles are often file names: "Sword Impact.wav" -> "Sword Impact".
			if title.get_extension().to_lower() in ["wav", "mp3", "ogg", "flac", "aif", "aiff"]:
				title = title.get_basename()
			entries.append({"title": title, "by": str(take["by"]),
				"license": str(take.get("license", source(str(take.get("from", ""))).get("license", "?"))), "url": url})
	return {"summary": "Sounds: " + ", ".join(used), "entries": entries}


## Forget what was resolved (after takes land, for tools and tests).
static func reload() -> void:
	_manifest = {}
	_takes = {}
	_takes_read = false
	forget_files()


## Forget which files each slot plays (after its takes' lists change).
static func forget_files() -> void:
	_files.clear()
	_played_from.clear()


## The blip a slot with no takes plays on [param bus_name] (null for a bed's
## buses: silence).
static func placeholder(bus_name: String) -> AudioStreamWAV:
	if not PLACEHOLDER_PITCH.has(bus_name):
		return null
	if not _placeholders.has(bus_name):
		var rate := 22050
		var count := int(rate * PLACEHOLDER_SECONDS)
		var data := PackedByteArray()
		data.resize(count * 2)
		var gain := db_to_linear(PLACEHOLDER_DB)
		for i in count:
			var t := float(i) / rate
			var sample := sin(TAU * float(PLACEHOLDER_PITCH[bus_name]) * t) * exp(-t * 40.0) * gain
			data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = rate
		stream.stereo = false
		stream.data = data
		_placeholders[bus_name] = stream
	return _placeholders[bus_name]


static func _existing(paths: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for path in paths:
		if ResourceLoader.exists(path):
			out.append(path)
	return out


## Problems with the slot folders: a file under art/audio/<category>/ in
## no slot's folder, or named for no take of its slot.
static func check_folders() -> Array[String]:
	var problems: Array[String] = []
	var categories := {}
	for slot: String in slots():
		categories[str(spec(slot).get("category", ""))] = true
	for category: String in categories:
		var base := ROOT + category + "/"
		if not DirAccess.dir_exists_absolute(base):
			continue
		for name in DirAccess.get_directories_at(base):
			if not has(name) or str(spec(name).get("category")) != category:
				problems.append("%s%s/: no slot %s in %s" % [base, name, name, category])
				continue
			var takes := own_files(name)
			for file in DirAccess.get_files_at(base + name):
				if file.get_extension() in ["import", "uid", "txt", "md"]:
					continue
				if base + name + "/" + file not in takes:
					problems.append("%s%s/%s: not a take of %s (%s.ogg, %s.2.ogg ...)" % [base, name, file, name, name, name])
	return problems


# --- docs/sound_status.md and THIRD_PARTY.md ----------------------------------

const THIRD_PARTY_BEGIN := "<!-- sound slots: written by tools/sound_status.gd from art/audio/slots.json; edit there -->"
const THIRD_PARTY_END := "<!-- end of sound slots -->"


## docs/sound_status.md as it should read now: every slot by what it plays
## from, the placeholders first (tools/sound_status.gd writes it;
## sound_kit_test fails while it is out of date).
static func status_markdown() -> String:
	var groups := {"placeholder": [], "fill": [], "own": []}
	var names := slots().keys()
	names.sort()
	for slot: String in names:
		groups[filled_by(slot)].append(slot)
	var unheard: Array[String] = []
	for slot: String in names:
		if positional(slot) and noise(slot) == "":
			unheard.append(slot)
	var lines: Array[String] = [
		"# Sound slots: what each plays from",
		"",
		"Generated by `tools/sound_status.gd` from `art/audio/slots.json` and the slot folders; run",
		"it after sounds land. %d slots: %d with takes of their own, %d from a third-party fill," % [
			names.size(), groups.own.size(), groups.fill.size()],
		"%d placeholders. How slots are played is in `client3d/sound_kit.gd`." % groups.placeholder.size(),
		"",
		"## Placeholders remaining",
		"",
		"No takes: played as its fallback's sound where it has one, else as a blip (a bed: silence).",
		"",
		"| Slot | Type | Bus | Heard | Meanwhile | Used for |",
		"|------|------|-----|-------|-----------|----------|",
	]
	for slot: String in groups.placeholder:
		var from := played_from(slot, false)
		var meanwhile := ("`%s`" % from) if from != "" else ("silence" if placeholder(bus(slot)) == null else "blip")
		lines.append(_row(slot, [_type(slot), bus(slot), _heard(slot), meanwhile, _uses(slot)]))
	lines.append_array(["", "## Third-party fills to replace", "",
		"| Slot | Takes | Heard | From | Licence |", "|------|-------|-------|------|---------|"])
	for slot: String in groups.fill:
		var from_names: Array[String] = []
		var licenses: Array[String] = []
		for key in _sources_of(slot):
			if str(source(key).get("name", key)) not in from_names:
				from_names.append(str(source(key).get("name", key)))
			if str(source(key).get("license", "?")) not in licenses:
				licenses.append(str(source(key).get("license", "?")))
		var count := takes(slot).size() if not takes(slot).is_empty() else fill_files(slot).size()
		lines.append(_row(slot, [str(count), _heard(slot), ", ".join(from_names), ", ".join(licenses)]))
	lines.append_array(["", "## Own takes", "", "| Slot | Takes | By | Licence | Date |", "|------|-------|----|---------|------|"])
	for slot: String in groups.own:
		var source: Dictionary = spec(slot).get("source", {})
		lines.append(_row(slot, [str(own_files(slot).size()), str(source.get("by", "?")), str(source.get("license", "?")), str(source.get("date", ""))]))
	lines.append_array(["", "## Not heard by monsters", "",
		"Positional slots with no sim noise: players hear them (range in cells), monsters do not.", "",
		", ".join(unheard.map(func(slot: String) -> String: return "`%s` (%d)" % [slot, reach(slot)]))])
	return "\n".join(lines) + "\n"


## THIRD_PARTY.md's sound slot block as it should read now: each
## third-party source the manifest names, and the slots played from it.
## [param url] fit for a Markdown link (795, release's ask): a space or a
## bracket in it (a Freesound maker named "jnr hacksaw") percent-encoded, so
## the link renders; the name shown keeps its space.
static func link_url(url: String) -> String:
	return url.replace(" ", "%20").replace("(", "%28").replace(")", "%29")


static func third_party_block() -> String:
	var lines: Array[String] = [THIRD_PARTY_BEGIN, "", "| Source | Licence | Where | Slots played from it |", "|--------|---------|-------|----------------------|"]
	var sources: Dictionary = manifest().get("sources", {})
	var names := sources.keys()
	names.sort()
	var all := slots().keys()
	all.sort()
	for name: String in names:
		var from: Dictionary = sources[name]
		var played: Array[String] = []
		for slot: String in all:
			if filled_by(slot) == "fill" and name in _sources_of(slot):
				played.append(slot)
		var path := str(from.get("path", "")).trim_prefix("res://")
		var where := ("outside the repo (the sound library's `takes/`), copied to `%s` by `tools/sound_sync.ps1`" % path) if str(from.get("store", "")) == "external" else "`%s`" % path
		lines.append("| [%s](%s) | %s (`%s`) | %s | %s |" % [from.get("name", name), from.get("url", ""), from.get("license", "?"),
			from.get("license_file", ""), where, ", ".join(played) if not played.is_empty() else "none now"])
	var own: Array[String] = []
	for slot: String in all:
		var by := str(spec(slot).get("source", {}).get("by", ""))
		if filled_by(slot) == "own" and by != "" and not by.to_lower().begins_with("jeff"):
			own.append("%s (%s, %s)" % [slot, by, spec(slot)["source"].get("license", "?")])
	lines.append("")
	lines.append("Slots whose own takes came from someone else: %s." % (", ".join(own) if not own.is_empty() else "none"))
	var credits: Array[String] = []
	for slot: String in all:
		for take: Dictionary in takes(slot):
			if str(take.get("by", "")) != "":
				credits.append("- `%s` (%s): cut from [%s](%s) by %s, %s" % [slot, take.get("file", ""), str(take.get("original", "")).replace("[", "(").replace("]", ")"),
					link_url(str(take.get("url", ""))), take.get("by", ""), take.get("license", source(str(take.get("from", ""))).get("license", "?"))])
	if not credits.is_empty():
		lines.append("")
		lines.append("Takes credited to their makers:")
		lines.append("")
		lines.append_array(credits)
	lines.append("")
	lines.append(THIRD_PARTY_END)
	return "\n".join(lines)


## The sources [param slot] is filled from: its takes', else its fill's.
static func _sources_of(slot: String) -> Array[String]:
	var out: Array[String] = []
	for take: Dictionary in takes(slot):
		if str(take.get("from", "")) not in out:
			out.append(str(take.get("from", "")))
	if out.is_empty() and spec(slot).has("fill"):
		out.append(str(spec(slot)["fill"].get("from", "")))
	return out


static func _row(slot: String, cells: Array) -> String:
	return "| `%s` | %s |" % [slot, " | ".join(cells.map(func(cell: Variant) -> String: return str(cell).replace("|", "/")))]


static func _type(slot: String) -> String:
	return str(spec(slot).get("type", "")) + ("" if positional(slot) else ", flat")


static func _heard(slot: String) -> String:
	if not positional(slot):
		return ""
	return "%s %d" % [noise(slot), reach(slot)] if noise(slot) != "" else "players %d" % reach(slot)


static func _uses(slot: String) -> String:
	var uses := str(spec(slot).get("uses", ""))
	return uses if uses.length() <= 90 else uses.left(87) + "..."
