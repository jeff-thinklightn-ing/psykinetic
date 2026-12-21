extends Node
## A short clip of monsters' senses at work: a scenario in a room of its own
## (registered in memory, never saved), played as a host with a window,
## its player walked by a script, with a caption for each part. Recorded by
## Godot's movie maker (--write-movie, frames at a fixed rate, so the sim
## runs in step with them); tools/clip.sh runs it and stitches the frames
## with ffmpeg. A log line a tick: where the player is, its lantern, and
## what the monster faces, sees, hears and how alert it is.
##   godot --path . --write-movie <dir>/frame.png --fixed-fps 30 --scene res://tools/clip.tscn -- --scenario=sneak [--clip-max-seconds=60]
## Whatever happens it stops after --clip-max-seconds of game time (60 by
## default; the movie maker's frames are game time): a scenario that never
## gets to its end does not record for ever.
##
## Scenarios:
##   sneak: a dark room, an imp on guard facing north. The player, lantern
##     covered, walks behind it (out of its cone, beyond its hearing), up
##     its side and round in front of it in the dark, unseen; lights the
##     lantern and is seen at once.
##   camera_turn: outdoors (801), a clump of trees in a field; the player
##   walks behind it from the camera, waits there (the camera turns to
##   show them), then walks round it and waits again.
##   gains: in an open field (804) the player is told a fight won and a
##     town's regard with its banner, then a step; the floats over them, the
##     banners top centre, one after the other.
##   sheet: the pack and the character sheet open in a field, still (stills
##     of the inventory); --dressed: every worn slot and the pack filled.
##   target: the low camera on a field, a still monster outlined as the
##     click's target (--kind=imp|bandit; --far: 10 cells off, else 3).
##   landmark: outdoors the player stands where a landmark hides them from
##     the camera (--which=mound: behind a barrow's mound; waystone: just
##     behind a waystone; waystone_aside: a step aside, the stone across
##     part of them; house, mughouse: just off the far corner of a small
##     house or inn, 623 amended (5)); nothing outdoors fades.
##   escape: an imp on guard sees the player, who runs down a corridor and
##     round two corners; the imp hunts to where it last saw them and on,
##     looks round, gives up and walks home.
##   leash: in a long hall the player keeps just ahead of an imp; LEASH
##     tiles from where it took up the chase it gives up and walks home,
##     the player in plain sight.
##   items: a lit room, a chest with a bandaging kit and a sack of ore, an
##     imp on guard. The player takes the kit into a hand, puts it down (G),
##     picks it up (F), throws it across the room (T), then throws the sack
##     at the imp, who staggers; the pack (I) is open throughout.
##   items_icons: the pack's icons (ItemIcons): a chest of four things
##     opened, one taken into the hands, three into the pack; each box its
##     item's icon over its name.
##   items_use: using things: a locked door rattles; from a chest a
##     stamina potion, drunk, and the key, which opens the door; a sack
##     of ore put down beyond it, and the imp there hears the thud.
##   items_weapons: the seven weapons (Items.VERBS): sword and shield in
##     the hands, hammer, spear and dagger in the pack, the giant axe and
##     the bow in a chest; each caption names the verb.
##   items_controls: the right button as the off hand (decision 329): a
##     shield raised while held ("shield raised"), E opening a chest, a bow
##     from it drawn ("bow drawn"; the ring and the body say how far) and let go at the imp.
##   items_loot: loot tables (decision 330): the level names "supplies"
##     for its chest and "armoury" for its brutes; the chest opened, stocked
##     from its table; the brute, carrying what its table gave, fought and
##     beaten, drops it where it falls.
##   items_bow: the bow shoots (decision 335): at dusk, the lantern
##     covered, a rabbit shot at a full draw and killed; the deer runs from
##     the kill, comes back, and is shot (4) as it comes in range: it bolts.
##   items_blows: the weapon in the blow (decision 338): a war hammer
##     knocks a brute back a cell a blow, where a fist would not move it;
##     then a dagger, quick, in the back of an imp that faces away.
##   items_block: block (decision 340): between an imp and a brute, the
##     shield raised toward the imp takes its blows for stamina while the
##     brute behind, outside the arc, lands its own; out of stamina, the
##     guard gives way and the player staggers.
##   items_axe: the giant axe (decision 343): slow, both hands; one swing
##     at three imps in an arc strikes all three and knocks them down;
##     they lie a moment, then get up.
##   items_spear: the spear (decision 344): a boar shot from 6 cells turns
##     and charges (enemy-ai's 345); the hunter, standing still with a
##     spear (braced), stops the charge and throws it back.
##   melee_audit: today's melee as it plays (combat's audit, 2026-10-22):
##     --weapon=sword|giant_axe|fists against --foe=brute|wolf, a bout in
##     a lit room, the player's own hp and stamina, till one falls or 40 s.
##     The log line a tick: both sides' hp, stamina, stun, wind-up, raised.
##   draugr: his fight once through (decisions 602, 603), as
##     tests/draugr_fight_test plays it: the player pays 20 for the pact,
##     strikes him till he spins (the red cone), stands off for his throw
##     (the long cone), steps into his charge to the axe and disarms him,
##     and fights his fists with a sword till he yields. The log line a tick:
##     both sides, his stamina and axe, the telegraphs showing.
##   draugr_walkback: as draugr, but after the disarm the player stands off
##     till he walks back to his axe and takes it up (603 amended,
##     enemy-ai's walk), then fights him to the yield.
##   items_pickup: monsters take up weapons (decision 347): a dagger is
##     dropped by an imp; it takes it up (its AI's call, made here by
##     item_pick: World.try_pick_up_weapon), heavier by it, and fights
##     with it.
##   items_names: names from long-time holders (decision 365): the naming
##     thresholds dropped to none held and 4 deeds, and lore's draft holder
##     form let count; a dagger stabs an imp in the back until it takes its
##     holder's name and the quiet strength (the party log says so).
##   items_curse: cursed heirlooms (decision 370): a dagger named for
##     Wren (item_name) is put down; taken up by the player, not given by
##     Wren, it is kept from her: the slot rust, ill-starred, its ill
##     growing as it is held (ill full over 20 seconds here).
##   items_arrows: arrows in a bundle (decision 375): bow in one hand,
##     flame arrows in the other; drawn and loosed at an imp, it burns
##     (its name orange) and goes out; the bundle is never used up.
##   items_windup: the wind-up (decision 392): a giant axe's blow wound up
##     8 ticks at an imp behind its raised shield, then struck through it
##     (the guard breaks, the imp knocked down); wound up again, a step back
##     gives it up and nothing is struck.
##   items_bash: the shield bash (decision 379): sword and shield against
##     an imp behind its own raised shield; the player raises theirs and
##     bashes (the left button with the shield up): the imp is shoved and
##     staggered, its guard open and kept down, and the sword's blow lands.
##   items_buffs: a travel ration from a chest, eaten from the pack: the HUD
##     shows "Fed +10" and its time running down; the log, the mass.
##   sounds: the sound slots heard in play (SoundKit): the player walks
##     (footsteps), opens a chest, opens a door into the next room and
##     fights the imp there to its death; each caption names the slot it
##     plays, and the log every sound played.
##   sound_hearing: what you hear is what monsters hear (decision 269). A
##     door opens and shuts again and again while the player backs away
##     from it: loud beside it, fainter, gone past its 6 cells. Then, the
##     door shut, blows land on an imp beyond it: heard muffled close to
##     the wall (half a fight's 5 cells), not at all further off.
##   sound_ambience: the beds under it all (decision 270), outdoors: the
##     clock run from dawn through noon and dusk to midnight, then rain and
##     a storm; the player walks up to a fire to hear it crackle. The log
##     says each bed's level every second.
##   sound_music: the music (decision 377), outdoors: a phrase by day, the
##     night layer, then an imp: tension rises as it hunts and fights you (the
##     danger stinger), and falls once it is stunned; then a temple's
##     ground, the dungeon's
##     layer, and each stinger. The log says each layer's level, the tension
##     and the phrase every second.
##   sound_combat: a fight's sounds by weapon: a sword's blade, a hammer's
##     blunt blows, bare fists, the imp's blows on a raised shield, a giant
##     axe's heavier swing knocking it down, and its death and fall; grunts
##     and the imp's cries now and then.
##   sound_world: things handled and the doors' sounds: a dagger and a sack
##     of ore put down and picked up (light, heavy), a dagger thrown (the
##     throw, the landing), a chest opened and shut, a door struck and broken.
##   sound_ui: the menus' sounds (UiSounds): the options panel opened, its
##     buttons hovered and pressed, a slider let go, the panel shut; the pack
##     hidden and shown; a chat line, a party line, a shop's refusal.
##   sound_reel: a listening reel of the slots given (--slots=a,b,...; else
##     every slot with third-party takes, SoundKit.takes): each played
##     beside the player once per take, its name and source as the caption,
##     for Jeff to keep or veto by ear.
##   door_hide: an imp chases the player down a corridor; they go through
##     the door at its end, shut it and keep quiet: it comes, finds
##     nothing beyond, and goes back.
##   door_noise: the same, and a word behind the door brings it in.
##   door_brute: the same with a brute, which cannot open doors and is
##     slower: a shout behind the door and it breaks the door down.
##   pack: four imps round a camp, a coward, two cautious and a bold one.
##     The coward sees the player and calls; the rest come. Hurt, each breaks
##     at its temperament's mark, and its rout breaks the coward and the
##     hurt; the bold one fights on.
##   folk: Umbrage's people at their spots (566 amended (2), animation's side): three sat round a
##     fire, each on a seat laid under it (the plain sit, sit_talk, sit_listen), two leant on the
##     well's rim, a pair stood talking and listening, turn about, a keeper at a market stall
##     (tend: stepped up to it, now and then a ware shown or handed over). The player walks to look at
##     each group; its folk stand a moment, take their spot's word (the sat ones sit down onto
##     their seats), hold it, then lose it (they get up). The seats and the well are the client's
##     only (the sim's cells stay floor), and the folk are held where they stand (their thinking
##     stunned for good, no town records so none is despawned). --which=fire|well|talk|stall for
##     one group; all four in turn without it.

##   shieldcut: the sword-and-shield slashes (Jeff, 11-07: "the shield is just along for the ride";
##     Client3D's SHIELDED_STRIKES): the player with a sword and a shield cuts at a brute held still
##     beside him, a dozen seconds. --which=side (the default) the camera on his shield side (from the
##     north, his left as he faces east), --which=play the play camera as it rests (he faces west, his
##     left toward it); --plain the old slashes with the same shield on the arm (the reel's "before");
##     --weapon=X that weapon alone in the right hand, no shield (the sledge's reels).
const NAME := "clip"
## The folk scenario's people: [cell, face cell, word, seat slot ("" for none), group].
const FOLK := [
	[Vector2i(18, 16), Vector2i(18, 17), "sit", "prop.bench", "fire"],
	[Vector2i(17, 17), Vector2i(18, 17), "sit_talk", "prop.log_seat", "fire"],
	[Vector2i(19, 16), Vector2i(18, 17), "sit_listen", "prop.bench", "fire"],
	[Vector2i(25, 12), Vector2i(25, 13), "lean", "", "well"],
	[Vector2i(25, 14), Vector2i(25, 13), "lean", "", "well"],
	[Vector2i(12, 14), Vector2i(13, 14), "talk", "", "talk"],
	[Vector2i(13, 14), Vector2i(12, 14), "listen", "", "talk"],
	[Vector2i(26, 20), Vector2i(26, 21), "tend", "", "stall"],
	# Stood at rest (877's before and after): the player at FOLK_VIEWS' "stand", a woman, Jeff's goblin.
	[Vector2i(31, 8), Vector2i(31, 9), "", "", "stand", {"look": "body=female"}],
	[Vector2i(32, 8), Vector2i(32, 9), "", "", "stand", {"kind": "imp"}],
	# Knelt at work (877 amended (1)): the hunter dressing game, Jeff's goblin beside him, and a body laid
	# on the ground that the player kneels to bandage (GridEntity.tending), at the nearest zoom.
	[Vector2i(31, 14), Vector2i(31, 15), "dress", "", "kneel"],
	[Vector2i(33, 14), Vector2i(33, 15), "", "", "kneel", {"kind": "imp"}],
	[Vector2i(28, 15), Vector2i(29, 15), "sleep_side", "", "kneel"],
]
## The kneel group's body the player bandages (FOLK's index).
const FOLK_PATIENT := 12
## The folk room's size in cells (its border wall included): the groups well inside it, so the camera
## behind them stands on open ground, not in the trees round it.
const FOLK_ROOM := Vector2i(40, 32)
const FOLK_FIRE := Vector2i(18, 17)
const FOLK_WELL := Vector2i(25, 13)
## The market stall's two cells' left one (its keeper behind it, on the row above; its front +z, south).
const FOLK_STALL := Vector2i(26, 21)
## Where the player stands while each group is shown: off to its side, out of the frame (the camera panned
## onto the group, _process).
const FOLK_VIEWS := {"fire": Vector2i(12, 20), "well": Vector2i(25, 5), "talk": Vector2i(8, 18), "stall": Vector2i(26, 29),
	"stand": Vector2i(30, 8), "kneel": Vector2i(29, 15)}
## Each group's camera, [yaw, pitch] in degrees (Client3D's: yaw 0 looks from the south-east, 45 from
## the east): the leaners at the well's north and south and the keeper behind the stall seen side-on
## from the east, lower, so the well's roof and the stall's awning hide neither.
const FOLK_CAMERA := {"fire": [0.0, 50.0], "well": [45.0, 40.0], "talk": [0.0, 50.0], "stall": [45.0, 40.0], "stand": [0.0, 30.0], "kneel": [0.0, 30.0]}
const FOLK_CAPTIONS := {"fire": "Round the fire: sat, one talking, one listening.",
	"well": "At the well, leant on its rim.", "talk": "Two stood talking, turn about.",
	"stall": "At the stall, a keeper.", "stand": "", "kneel": ""}
## Each group's beats, in seconds from the player's arrival: words on, the pair's turn, words off, done
## (the keeper held longer, for its asides' 6 to 25 s).
const FOLK_ON_S := 2.0
const FOLK_TURN_S := 7.0
const FOLK_OFF_S := 13.0
const FOLK_DONE_S := 17.0
const FOLK_LONGER := {"stall": 30.0, "kneel": 12.0}

var scenario := "sneak"
## --which: the folk scenario's one group ("" for all four).
var _which := ""
## The folk scenario's bodies, in FOLK's order, and its groups still to show.
var _folk: Array[Resident] = []
var _folk_groups: Array[String] = []
## The tick the player reached the group being shown (-1 while walking there).
var _folk_from := -1
var max_seconds := 60.0
var _elapsed := 0.0
var _main: Node
var _player: Player
var _monster: Monster
## [kind, value, caption]: "say" (a caption, held value ticks), "lantern"
## (true lit), "walk" (to a tile), "lure" ([tile, n]: toward it, a step
## only while the monster is within n, till the monster gives up), "wait"
## (ticks), "work_door" (a door's edge: the player works it, as a click does),
## "speak" (words the player says, as typed), "brawl" (ticks: the player
## fights the nearest monster that is not running), "raid" ([group, arrival,
## town cell]: a raid group comes into the room, Raids.enter).
var _script: Array = []
var _at := 0
var _wait_until := -1
var _caption: Label
var _end_tick := -1
## The lure has the monster after the player.
var _lured := false
## Sounds already logged (the sounds scenario).
var _sounds_logged := 0
## Unheard sounds already logged (the sound_hearing scenario).
var _unheard_logged := 0
## The tick a sound_slam or sound_blows step ends (its own: _wait_until
## would hold the script still meanwhile).
var _repeat_until := -1
## Ticks between two plays of the sound reel.
const REEL_TICKS := 12
## How often sound_slam swings the door and sound_blows strikes.
const SLAM_TICKS := 20
## The tick a "sound_fight" step gives up by.
var _fight_until := -1
## melee_audit's weapon (an item id, or "fists") and foe (a monster kind).
var _weapon := "sword"
var _foe := "brute"
## drawbacks --beside=<kind>: one of that kind stands by, still (Jeff's goblin beside the foe shown).
var _beside := ""
var _beside_at := Vector2i(-1, -1)
## drawbacks --room=open: a wide floor in place of the small walled one.
var _drawbacks_room := ""
## drawbacks --lunge-windup=<ticks>: the foe's told lunge that long (a tell ruled but not yet on the branch).
var _lunge_windup := 0
## --target=none: no body outlined as the target. Otherwise the film marks its own target every
## frame, never the cursor's (the coordinator, 11-12: Main takes the target from whatever the
## laptop's resting cursor is over, so one laptop's film had the foe's red rim and the other's not):
## the foe fought (_monster, what a fighting player has under the cursor) while it stands, else
## none; the target scenario's after its first half second. Logged as "CLIP target: <name|none>".
var _target_mode := ""
var _target_said := "-"
## draugr's part of the fight (_draugr_step), and the telegraphs seen
## ([id, kind]) and landed (ids).
var _part := 0
var _shown: Array = []
var _landed: Array[int] = []
## The tick a steady reel's body began its turn (-1: none under way).
var _turn_from := -1
## Where the player steps out of his throw's line (-1, -1 till it shows).
var _aside := Vector2i(-1, -1)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		if pair.size() == 2 and pair[0] == "scenario":
			scenario = pair[1]
		elif pair.size() == 2 and pair[0] == "clip-max-seconds":
			max_seconds = pair[1].to_float()
		elif pair.size() == 2 and pair[0] == "weapon":
			_weapon = pair[1]
		elif pair.size() == 2 and pair[0] == "foe":
			_foe = pair[1]
		elif pair.size() == 2 and pair[0] == "cam":
			_walk_cam = pair[1]
		elif pair.size() == 2 and pair[0] == "jog":
			_walk_jog = pair[1]
		elif pair.size() == 2 and pair[0] == "yaw":
			_walk_yaw = pair[1].to_float()
		elif pair.size() == 2 and pair[0] == "pitch":
			_walk_pitch = pair[1].to_float()
		elif pair.size() == 2 and pair[0] == "which":
			_which = pair[1]
		elif pair.size() == 2 and pair[0] == "map":
			_walk_map = pair[1]
		elif pair.size() == 2 and pair[0] == "start":
			var xy := pair[1].split(",")
			_walk_start = Vector2i(int(xy[0]), int(xy[1]))
		elif pair.size() == 2 and pair[0] == "route":
			for leg: String in pair[1].split(";", false):
				var part := leg.split(",")
				_walk_route.append([Vector2i(int(part[0]), int(part[1])), part[2].to_float() if part.size() > 2 else 0.0])
		elif pair.size() == 2 and pair[0] == "hour":
			_walk_hour = pair[1].to_float()
		elif pair.size() == 2 and pair[0] == "imp":
			var imp_xy := pair[1].split(",")
			_walk_imp = Vector2i(int(imp_xy[0]), int(imp_xy[1]))
		elif pair.size() == 2 and pair[0] == "beside":
			_beside = pair[1]
		elif pair.size() == 2 and pair[0] == "lunge-windup":
			_lunge_windup = int(pair[1])
		elif pair.size() == 2 and pair[0] == "room":
			_drawbacks_room = pair[1]
		elif pair.size() == 2 and pair[0] == "target":
			_target_mode = pair[1]
	process_priority = 100  # After Main, whose cursor would set the target (_mark_target).
	match scenario:
		"sneak":
			_sneak()
		"camera_turn":
			_camera_turn()
		"gains":
			_gains()
		"sheet":
			_sheet()
		"target":
			_target()
		"landmark":
			_landmark()
		"escape":
			_escape()
		"leash":
			_leash()
		"items":
			_items()
		"items_icons":
			_items_icons()
		"items_use":
			_items_use()
		"items_buffs":
			_items_buffs()
		"items_weapons":
			_items_weapons()
		"items_controls":
			_items_controls()
		"items_loot":
			_items_loot()
		"items_bow":
			_items_bow()
		"items_blows":
			_items_blows()
		"items_block":
			_items_block()
		"items_axe":
			_items_axe()
		"items_spear":
			_items_spear()
		"items_pickup":
			_items_pickup()
		"items_names":
			_items_names()
		"items_curse":
			_items_curse()
		"items_arrows":
			_items_arrows()
		"items_bash":
			_items_bash()
		"items_windup":
			_items_windup()
		"sounds":
			_sounds()
		"sound_hearing":
			_sound_hearing()
		"sound_reel":
			_sound_reel()
		"sound_ambience":
			_sound_ambience()
		"sound_music":
			_sound_music()
		"sound_combat":
			_sound_combat()
		"sound_world":
			_sound_world()
		"sound_ui":
			_sound_ui()
		"door_hide", "door_noise", "door_brute":
			_door(scenario)
		"pack":
			_pack()
		"raid":
			_raid()
		"wild":
			_wild()
		"boar":
			_boar()
		"melee_audit":
			_melee_audit()
		"drawbacks":
			_drawbacks()
		"boarking", "boarback", "boarcircle":
			_boarking()
		"steady":
			_steady_reel()
		"hillcat":
			_hillcat()
		"oldgrey":
			_oldgrey()
		"draugr", "draugr_walkback":
			_draugr()
		"folk":
			_folk_room()
		"shieldcut":
			_shieldcut()
		"walkreel":
			_walkreel()
		_:
			push_error("unknown scenario %s" % scenario)
			get_tree().quit(1)
			return
	Net.port = preload("res://tests/test_ports.gd").of(17960)
	Net.companions = scenario == "walkreel" and "--wren" in OS.get_cmdline_user_args()  # walkreel --wren: she follows.
	Net.state_path = ""
	Net.map_name = _walk_map if scenario == "walkreel" and not _walk_map.is_empty() else NAME
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	# One game view, one sun, one environment in the town's world before a frame is saved (the
	# coordinator, 11-11: scratch shot scenes that added a second view doubled the light). Headless
	# there's no view and no frames: the counts are logged only.
	var guard := preload("res://tools/shot_guard.gd")
	var counts: Dictionary = guard.count(_main._client3d if _main._client3d != null else _main)
	for line: String in counts["lines"]:
		print("CLIP view " + line)
	print("CLIP " + guard.summary(counts))
	if DisplayServer.get_name() != "headless" and not guard.ok(counts):
		push_error("clip: not one rig, sun and environment in the town's world: no frames")
		get_tree().quit(3)
		return
	_player = _main._local_player()
	for entity in World.monsters():
		if _beside != "" and scenario == "drawbacks" and entity.tile == _beside_at:
			entity.acts = false  # The one stood by (--beside): still, unhurt, never the foe shown.
			entity.max_hp = 1000000
			entity.hp = entity.max_hp
			World._roster_current = false  # Its actors are listed once: it is taken off them.
			continue
		_monster = entity
	if scenario == "drawbacks" and _drawbacks_room == "open" and _player.tile != _beside_at - Vector2i(3, 0):
		World._relocate(_player, _beside_at - Vector2i(3, 0))  # Spawn safety put it 6 cells off in the open room.
	if scenario in ["sneak", "sounds", "pack", "sound_hearing", "sound_reel", "raid", "sound_ambience", "sound_music", "sound_combat", "sound_world", "wild", "boar", "drawbacks", "boarking", "boarback", "boarcircle", "hillcat"]:
		_player.max_hp = 1000000
		_player.hp = _player.max_hp
	if scenario in ["steady", "shieldcut"]:
		# Still and unhurt: they stand to be shown.
		_monster.max_hp = 1000000 if scenario == "shieldcut" else _monster.max_hp
		_monster.hp = _monster.max_hp
		_player.max_hp = 1000000
		_player.hp = _player.max_hp
		for entity in World.monsters():
			entity.acts = false
		World._roster_current = false  # Its actors are listed once: they are taken off them.
		_main.pack_panel.shown = false
	if scenario == "walkreel":
		# Jeff, 11-11: "walking around looks like skipping". The player walked straight, stopped, turned
		# and walked on; each frame its body logged ([gait] lines) for the gait's numbers.
		if _walk_start != NO_CELL:
			# The real map (--map, --start): the host's player (and its companion) put on the route's
			# first cell as an admin's move puts one (Main.travel), then taken again, new bodies.
			for peer: int in _main._players:
				if _main._players[peer] == _player:
					_main.travel(peer, World.zone.name, "", {}, _walk_start)
			_player = _main._local_player()
		if not is_nan(_walk_hour):
			DayNight.set_hour(_walk_hour)
		_player.max_hp = 1000000
		_player.hp = _player.max_hp
		for entity in World.monsters():
			entity.acts = false
		World._roster_current = false
		_main.pack_panel.shown = false
		if _main._client3d == null and DisplayServer.get_name() == "headless":
			_main._show_3d()  # Measured headless: the view built as a window would (view_test does the same).
		Net.set_camera_low(true, false)  # The play camera (623).
		if _main._client3d != null:
			_main._client3d._zoom_to = _main._client3d.LOW_ZOOM_MIN if _walk_cam == "near" else 1.0
	if scenario in ["sound_hearing", "sound_reel", "sound_ambience"]:
		# The imp only stands there to be struck: it neither dies nor moves.
		_monster.max_hp = 1000000
		_monster.hp = _monster.max_hp
		_monster.stunned_until_tick = 1 << 30
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	if _main.hint_panel != null:
		_main.hint_panel.visible = false  # The controls list would cover the caption.
	if scenario.begins_with("items"):
		_main.pack_panel.shown = true
	if scenario in ["camera_turn", "gains"]:
		_main.pack_panel.shown = false
	if scenario == "sheet":
		_main.pack_panel.shown = true
	if scenario in ["target", "landmark"]:
		_main.pack_panel.shown = false
		Net.camera_low = true  # Jeff's view in the wilds (623): the low camera.
		if _main._client3d != null:
			_main._client3d._apply_camera_mode()
	if scenario == "items_use":
		World.get_doors()[0].lock = "cellar"
	_caption = Label.new()
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.offset_top = -96
	_caption.offset_bottom = -48
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 44)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 8)
	layer.add_child(_caption)
	if _main._client3d != null:
		_main._client3d._zoom_to = _main._client3d.ZOOM_MIN if scenario == "steady" else _main._client3d.ZOOM_MAX
	if scenario == "folk":
		# The raised camera at its nearest, panned onto the group shown (_process), the player off to its side.
		_main.pack_panel.shown = false
		# --low: the play camera (the low one, 623) instead, at its nearest.
		Net.set_camera_low("--low" in OS.get_cmdline_user_args(), false)
		if _main._client3d != null:
			_main._client3d._zoom_to = _main._client3d.LOW_ZOOM_MIN if Net.camera_low else _main._client3d.ZOOM_MIN
	if scenario in ["drawbacks", "boarking", "boarback", "boarcircle", "hillcat", "shieldcut"] or scenario == "boar" and _walk_cam == "near":
		# The near low camera, so a blow's gather reads (the coordinator's ask for the reels).
		if scenario == "drawbacks" and _lunge_windup > 0 and _monster is Monster and not (_monster as Monster).lunge.is_empty():
			(_monster as Monster).lunge["windup"] = _lunge_windup  # --lunge-windup=<ticks>: a tell not yet on the branch.
		if scenario == "drawbacks" and _monster is Animal:
			(_monster as Animal).raid = "drawbacks"  # A beast closes and bites, as a raider does.
		Net.set_camera_low(true, false)
		_main.pack_panel.shown = false
		if _main._client3d != null:
			_main._client3d._zoom_to = _main._client3d.LOW_ZOOM_MIN
	World.ticked.connect(_on_tick)


## The film's own target, each frame after Main's (see _target_mode): the foe fought while it
## stands, or none; said in the log when it changes.
func _mark_target() -> void:
	if _main == null or _main._client3d == null:
		return
	var foe: GridEntity = null
	if _target_mode != "none" and is_instance_valid(_monster) and _monster.hp > 0 and (scenario != "target" or _elapsed > 0.5):
		foe = _monster
	_main._client3d.target(foe)
	var said := "none" if foe == null else str(foe.name)
	if said != _target_said:
		_target_said = said
		print("CLIP target: %s (at %.2f s)" % [said, _elapsed])


## The camera on the middle of the player and the monster, so both are seen.
func _process(delta: float) -> void:
	_mark_target()
	_elapsed += delta
	if _elapsed > max_seconds:
		push_warning("clip: %s ran past %d s; stopped" % [scenario, max_seconds])
		get_tree().quit(1)
		return
	var view: Node = _main._client3d if _main != null else null
	if scenario == "folk" and view != null and _player != null and not _folk_groups.is_empty():
		var standing: Node3D = view._puppets.get(_player.get_instance_id())
		if standing != null:
			var group := _folk_groups[0]
			var centre: Vector3 = view._tile_position(_folk_centre(group)) + (Vector3(0.5, 0.0, 0.0) if group == "stall" else Vector3.ZERO)
			view.pan = view.pan.lerp((centre - standing.position).limit_length(view.PAN_MAX), 1.0 - exp(-2.0 * delta))
			var turn: Array = FOLK_CAMERA[group]
			view.yaw = rad_to_deg(lerp_angle(deg_to_rad(view.yaw), deg_to_rad(float(turn[0])), 1.0 - exp(-2.0 * delta)))
			if not Net.camera_low:
				view.pitch = lerpf(view.pitch, float(turn[1]), 1.0 - exp(-2.0 * delta))
			if group == "kneel" or "--near" in OS.get_cmdline_user_args():  # --near: any group at the nearest zoom.
				view._zoom_to = view.LOW_ZOOM_MIN if Net.camera_low else view.ZOOM_MIN  # The nearest zoom.
		return
	if scenario == "drawbacks" and view != null:
		# --yaw / --pitch hold the camera there here too (a side-on pass of a foe's blow). Not yet held: the
		# near low camera turns back to straight-on every second or so (C:/dev/review/lunge10_side, 11-11),
		# so a side-on pass here is void; the play camera's crop has the foe in profile instead.
		if not is_nan(_walk_yaw):
			view.yaw = _walk_yaw
		if not is_nan(_walk_pitch):
			view.pitch = _walk_pitch
	if scenario == "walkreel" and view != null and _player != null:
		if not is_nan(_walk_yaw):
			view.yaw = _walk_yaw
		if not is_nan(_walk_pitch):
			view.pitch = _walk_pitch
		if _walk_cam == "near":
			view._zoom_to = view.LOW_ZOOM_MIN  # Held: the camera's own settings would ease it back.
		_walk_log(view, _player, "gait")
		for id: int in view._puppets:
			var other := instance_from_id(id)
			if other is Companion:
				_walk_log(view, other as GridEntity, "wren")
		return
	if scenario == "boar" and view != null and _walk_cam == "near":
		# boar --cam=near (the coordinator, 12-20, on playtest's t105 boar): the low camera held at its nearest and,
		# with --yaw, at that bearing (side on to the boar's run), so its gait reads.
		if not is_nan(_walk_yaw):
			view.yaw = _walk_yaw
		view._zoom_to = view.LOW_ZOOM_MIN
	if view == null or _player == null or not is_instance_valid(_monster):
		return
	var at: Node3D = view._puppets.get(_player.get_instance_id())
	var monster: Node3D = view._puppets.get(_monster.get_instance_id())
	# No bar to take off the player who can't die (max_hp 1,000,000): since 865 amended (3) a bar is drawn
	# in its name's row, at most the theme's HpBar most long, and never the local player's own.
	if at != null and monster != null and not scenario in ["camera_turn", "gains", "sheet", "target", "landmark"]:  # 801: on the player alone.
		var middle: Vector3 = (monster.position - at.position) * 0.5
		if scenario == "steady":
			# The body in its turn in the middle (843's reel), however far it stands.
			view.pan = view.pan.lerp(monster.position - at.position, 1.0 - exp(-4.0 * delta))
		else:
			view.pan = view.pan.lerp(middle, 1.0 - exp(-3.0 * delta)).limit_length(view.PAN_MAX)


## Registers the scenario's room: [param rows] of cells, a start, one
## monster of [param kind] at [param at] on guard facing [param facing];
## [param doors]: cells whose east edge is a door.
func _room(rows: Array[String], start: Vector2i, at: Vector2i, facing: Vector2i, ambient := 1.0, kind := "imp",
		doors: Array[Vector2i] = []) -> void:
	var markers := {start: "start", at: "monster_" + kind}
	var config := {"name": "Clip", "ambient": ambient,
		"entities": [{"at": [at.x, at.y], "facing": [facing.x, facing.y], "idle": {"mode": "guard"}}]}
	var expanded := Terrain.expand(rows)
	for cell in doors:
		var row := expanded[cell.y * 2]
		expanded[cell.y * 2] = row.substr(0, cell.x * 2 + 1) + "+" + row.substr(cell.x * 2 + 2)
	Level.register(NAME, Level.image_from_rows(expanded, markers, config), null, config)


func _sneak() -> void:
	var rows: Array[String] = [
		"#################",
		"#...............#",
		"#...............#",
		"#...............#",
		"#...............#",
		"#...............#",
		"#...............#",
		"#...............#",
		"#...............#",
		"#...............#",
		"#################",
	]
	_room(rows, Vector2i(1, 8), Vector2i(8, 4), Vector2i(0, -1), 0.12)
	_script = [
		["say", 25, "A dark room. An imp on guard, facing north."],
		["lantern", false, "Lantern covered (L)."],
		["wait", 10, ""],
		["walk", Vector2i(15, 8), "Behind it, beyond its hearing: unseen."],
		["walk", Vector2i(15, 1), "Up its side, in the dark."],
		["walk", Vector2i(12, 1), "In front of it, lantern covered: still unseen."],
		["wait", 15, ""],
		["lantern", true, "Lantern lit: seen."],
		["wait", 50, ""],
	]


func _gains() -> void:
	var rows: Array[String] = []
	for y in 16:
		rows.append(".".repeat(30))
	var start := Vector2i(15, 8)
	var markers := {start: "start", Vector2i(1, 15): "monster_imp"}
	var config := {"name": "Clip", "outdoor": true,
		"entities": [{"at": [1, 15], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["wait", 20, ""],
		["reward", {"track": "deed", "amount": 1, "of": "a fight won", "words": "a fight won"}, ""],
		["reward", {"track": "regard", "amount": 1, "of": "Umbrage", "big": true, "banner": "Umbrage knows you"}, ""],
		["wait", 100, ""],
		["reward", {"track": "explore", "amount": 1, "of": "Hollowfell", "big": true, "banner": "Hollowfell"}, ""],
		["wait", 80, ""],
	]


func _sheet() -> void:
	var rows: Array[String] = []
	for y in 16:
		rows.append(".".repeat(30))
	var markers := {Vector2i(15, 8): "start", Vector2i(1, 15): "monster_imp"}
	var config := {"name": "Clip", "outdoor": true,
		"entities": [{"at": [1, 15], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [["wait", 10, ""]]
	if "--dressed" in OS.get_cmdline_user_args():
		for each: Array in [["sword", Items.RIGHT_HAND], ["shield", Items.LEFT_HAND], ["leather_armour", Items.ARMOUR],
				["felt_hat", Items.HEAD], ["encolpion_amulet", Items.NECK], ["cloak", Items.BACK], ["soft_boots", Items.FEET],
				["signet_ring", Items.RING_1], ["signet_ring", Items.RING_2], ["bear_claw_charm", Items.CHARM],
				["bow", 0], ["pick", 1], ["ore_sack", 2], ["ration", 3]]:
			_script.append(["item_give", each, ""])
	_script.append(["wait", 40, ""])


func _target() -> void:
	var kind := "imp"
	var far := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--kind="):
			kind = arg.trim_prefix("--kind=")
		far = far or arg == "--far"
	Monster.idling = false
	Monster.noticing = false
	var rows: Array[String] = []
	for y in 16:
		rows.append(".".repeat(30))
	var start := Vector2i(8, 10)
	var at := start + (Vector2i(8, -6) if far else Vector2i(2, -2))
	var markers := {start: "start", at: "monster_" + kind}
	var config := {"name": "Clip", "outdoor": true, "legend": {"monster_bandit": "#806040"},
		"entities": [{"at": [at.x, at.y], "facing": [-1, 1], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [["wait", 50, ""]]


func _landmark() -> void:
	var args := OS.get_cmdline_user_args()
	var aside := "--which=waystone_aside" in args
	var built := "house" if "--which=house" in args else "inn" if "--which=mughouse" in args else ""  # 623 amended (5): a house, the Mughouse's kind.
	var mound := not "--which=waystone" in args and not aside
	Monster.idling = false
	Monster.noticing = false
	var rows: Array[String] = []
	for y in 26:
		rows.append(".".repeat(34))
	# The camera looks from +x +y: the player just off the mound's far corner (its 12 x 12 from [10, 8]).
	var start := Vector2i(9, 7) if mound else Vector2i(16, 11) if aside else Vector2i(15, 11)  # Aside: the stone across part of them.
	var piece := {"slot": "building.mound", "at": [10, 8], "facing": [0, 1]} if mound \
		else {"slot": "building.waystone", "at": [16, 12], "facing": [0, 1], "carved": "Umbrage", "arrow": "left"}
	if not built.is_empty():
		piece = {"kind": built, "size": "small", "at": [10, 8], "facing": [1, 0] if built == "inn" else [0, 1]}
	var markers := {start: "start", Vector2i(1, 24): "monster_imp"}
	var config := {"name": "Clip", "outdoor": true, "buildings": [piece],
		"entities": [{"at": [1, 24], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	var wide := Terrain.expand(rows)
	if not built.is_empty():
		# A kind's walls are the level's edges round its blocks (Level's outline check), its own open ones left.
		var open := Level.kind_open(piece)
		for key in Level.blocks_outline(Level._union(Level.building_blocks(piece))):
			if key in open:
				continue
			var sides := Terrain.edge_cells(key)
			var at: Vector2i = sides[0] + sides[1]
			var line := wide[at.y].rpad(at.x + 1)
			wide[at.y] = line.substr(0, at.x) + "#" + line.substr(at.x + 1)
	Level.register(NAME, Level.image_from_rows(wide, markers, config), null, config)
	_script = [["wait", 60, ""]]


func _camera_turn() -> void:
	var rows: Array[String] = [
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"............####..............",
		"............####..............",
		"............####..............",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
	]
	var start := Vector2i(20, 12)
	var markers := {start: "start", Vector2i(1, 15): "monster_imp"}
	var config := {"name": "Clip", "outdoor": true,
		"entities": [{"at": [1, 15], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["wait", 20, ""],
		["walk", Vector2i(10, 5), ""],
		["wait", 60, ""],
		["walk", Vector2i(17, 4), ""],
		["wait", 40, ""],
		["walk", Vector2i(11, 10), ""],
		["wait", 60, ""],
	]


func _escape() -> void:
	var rows: Array[String] = [
		"##################################",
		"#..........#######################",
		"#..........#######################",
		"#..........#######################",
		"#..........#######################",
		"#.............................####",
		"#..........##################.####",
		"#..........##################.####",
		"#..........##################.####",
		"#..........##################.####",
		"#..........#..................####",
		"##################################",
	]
	_room(rows, Vector2i(4, 8), Vector2i(3, 3), Vector2i(0, 1))
	_script = [
		["say", 15, "An imp on guard sees you."],
		["walk", Vector2i(10, 5), "Run, and break its line of sight."],
		["walk", Vector2i(29, 5), ""],
		["walk", Vector2i(29, 10), "Round the corner..."],
		["walk", Vector2i(12, 10), "...and round another."],
		["say", 60, "It hunts where it last saw you, and looks round."],
		["say", 200, "It gives up, and goes back to its post."],
	]


func _leash() -> void:
	var rows: Array[String] = [
		"################################",
		"#..............................#",
		"#..............................#",
		"#..............................#",
		"################################",
	]
	_room(rows, Vector2i(6, 2), Vector2i(2, 2), Vector2i(1, 0))
	_script = [
		["say", 15, "An imp sees you."],
		["lure", [Vector2i(30, 2), 3], "You keep just ahead of it..."],
		["say", 80, "...too far from its post: it gives up, you in plain sight."],
	]


func _items() -> void:
	var rows: Array[String] = [
		"#############",
		"#...........#",
		"#...........#",
		"#...........#",
		"#...........#",
		"#...........#",
		"#############",
	]
	var markers := {Vector2i(2, 3): "start", Vector2i(3, 1): "chest", Vector2i(10, 3): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [3, 1], "props": {"slots": ["bandaging_kit", "ore_sack", "", ""]}},
			{"at": [10, 3], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["say", 30, "A chest: a bandaging kit and a sack of ore."],
		["walk", Vector2i(3, 2), "To the chest."],
		["item_open", true, "Opened: the chest above, the pack and two hands (R, L) below."],
		["wait", 25, ""],
		["item_take", [0, Player.RIGHT_HAND], "The kit into the right hand (drag, in the pack below)."],
		["wait", 25, ""],
		["item_key", ["drop", null], "G: put it down."],
		["wait", 30, ""],
		["item_key", ["pick_up", null], "F: picked up again."],
		["wait", 30, ""],
		["item_key", ["throw", Vector2i(8, 2)], "T: thrown at the cursor (a kit flies far)."],
		["wait", 40, ""],
		["item_take", [1, Player.RIGHT_HAND], "The sack of ore: 10 kg. Carried, it weighs on you."],
		["item_open", false, ""],
		["walk", "beside the monster", "Up to the imp."],
		["item_key", ["throw", "the monster"], "T: thrown at the imp: it staggers."],
		["wait", 60, ""],
	]


func _items_icons() -> void:
	var rows: Array[String] = [
		"#########",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(3, 1): "chest", Vector2i(7, 3): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [3, 1], "props": {"slots": ["bandaging_kit", "ore_sack", "wood_bundle", "ration"]}},
			{"at": [7, 3], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["walk", Vector2i(3, 2), "To the chest."],
		["item_open", true, "Opened: each thing's icon, drawn from its art."],
		["wait", 30, ""],
		["item_take", [2, Player.RIGHT_HAND], "The wood into the hands: two-handed."],
		["wait", 20, ""],
		["item_take", [0, 0], "The bandages into the pack."],
		["wait", 15, ""],
		["item_take", [3, 1], "A ration."],
		["wait", 15, ""],
		["item_take", [1, 2], "The ore."],
		["wait", 30, "The chest empty, the pack full."],
		["item_open", false, ""],
		["wait", 30, ""],
	]


func _items_weapons() -> void:
	var rows: Array[String] = [
		"#########",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(3, 1): "chest", Vector2i(7, 3): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [3, 1], "props": {"slots": ["giant_axe", "bow", "", ""]}},
			{"at": [7, 3], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["walk", Vector2i(3, 2), "Weapons are verbs, not damage tiers."],
		["item_give", ["sword", Player.RIGHT_HAND], "Sword: a light guard ahead (block, half a blow)."],
		["wait", 15, ""],
		["item_give", ["shield", Player.LEFT_HAND], "Shield: a guard three cells wide (block, a whole blow)."],
		["wait", 15, ""],
		["item_give", ["hammer", 0], "Hammer: knockback (three times the push)."],
		["wait", 15, ""],
		["item_give", ["spear", 1], "Spear: reach, two cells; braced, it stops a charge."],
		["wait", 15, ""],
		["item_give", ["dagger", 2], "Dagger: quick, light; twice from behind (backstab)."],
		["wait", 15, ""],
		["item_open", true, "Giant axe: slow, both hands, knocks down. Bow: both hands, ranged; the longer the draw, the stronger."],
		["wait", 40, ""],
	]


func _items_controls() -> void:
	var rows: Array[String] = [
		"#########",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(3, 1): "chest", Vector2i(7, 3): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [3, 1], "props": {"slots": ["bow", "", "", ""]}},
			{"at": [7, 3], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["walk", Vector2i(3, 2), "The right button is the off hand."],
		["item_give", ["shield", Player.LEFT_HAND], "A shield in the left hand."],
		["wait", 10, ""],
		["item_raise", null, "Right button held: the shield is raised."],
		["wait", 25, ""],
		["item_lower", null, "Let go: lowered."],
		["wait", 10, ""],
		["item_clear", Player.LEFT_HAND, "Opening is E now: a tap with the cursor on the chest."],
		["item_e", null, ""],
		["wait", 15, ""],
		["item_take", [0, Player.RIGHT_HAND], "A bow from it, in both hands."],
		["item_open", false, ""],
		["wait", 10, ""],
		["item_raise", null, "Right button held: the bow draws."],
		["wait", 25, ""],
		["item_lower", Vector2i(7, 3), "Let go: loosed at the imp (what it does in a fight comes with combat)."],
		["wait", 25, ""],
	]


func _items_loot() -> void:
	var rows: Array[String] = [
		"#########",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(3, 1): "chest", Vector2i(6, 2): "monster_brute"}
	var config := {"name": "Clip", "ambient": 0.9, "loot": {"chest": "supplies", "brute": "armoury"},
		"entities": [{"at": [6, 2], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["walk", Vector2i(3, 2), "Loot tables: this level names \"supplies\" for chests, \"armoury\" for brutes."],
		["item_open", true, "The chest, stocked from its table as the level was built."],
		["wait", 30, ""],
		["item_open", false, "The brute carries what its table gave it."],
		["walk", "beside the monster", ""],
		["brawl", 260, ""],
		["wait", 40, "Beaten, it drops what it carried where it fell."],
	]


func _items_bow() -> void:
	var rows: Array[String] = ["##########################"]
	for y in 9:
		rows.append("#........................#")
	rows.append("##########################")
	var markers := {Vector2i(1, 5): "start", Vector2i(13, 4): "monster_rabbit", Vector2i(15, 6): "monster_deer"}
	var config := {"name": "Clip", "zone": "outdoors", "ambient": 0.35,
		"entities": [{"at": [13, 4], "facing": [1, 0]}, {"at": [15, 6], "facing": [1, 0]}],
		"legend": {"monster_rabbit": "#b0a080", "monster_deer": "#c08040"}}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["lantern", false, "Dusk, the lantern covered, the game facing away."],
		["item_give", ["bow", Player.RIGHT_HAND], "A hunting bow, and its arrows in the other hand. The right button draws it."],
		["item_give", ["arrows", Player.LEFT_HAND], ""],
		["walk", Vector2i(7, 5), "Up on them, quietly, from behind."],
		["item_raise", null, "Drawn: the longer, the stronger (full at 2 s)."],
		["wait", 22, ""],
		["item_lower", "rabbit", "Let go at the rabbit: a full draw, 4. It falls."],
		["wait", 25, ""],
		["say", 1, "The deer heard the kill and ran. Wait, still."],
		["item_raise", null, "Draw and hold it, standing still (a step would spoil it)."],
		["item_wait_near", ["deer", 8], ""],
		["item_lower", "deer", "At 8 cells, the bow's reach: loosed. Hit for 4; it bolts, wounded."],
		["wait", 50, ""],
	]


func _melee_audit() -> void:
	var rows: Array[String] = [
		"#############",
		"#...........#",
		"#...........#",
		"#...........#",
		"#...........#",
		"#############",
	]
	var markers := {Vector2i(3, 2): "start", Vector2i(8, 2): "monster_" + _foe}
	var config := {"name": "Clip", "zone": "outdoors", "ambient": 0.9,
		"entities": [{"at": [8, 2], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	if _foe == "wolf":
		config["legend"] = {"monster_wolf": "#606870"}  # A wild kind has no colour of its own (as items_spear's boar).
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	var held := "fists" if _weapon == "fists" else _weapon.replace("_", " ")
	_script = []
	if _weapon != "fists":
		_script.append(["item_give", [_weapon, Player.RIGHT_HAND], ""])
	_script.append(["say", 10, "Today's melee: %s against a %s." % [held, _foe]])
	_script.append(["bout", 400, "Left click on it: walk up and attack."])
	_script.append(["wait", 20, ""])


## The monsters' draw-backs (338 amended (6)): the player stands still, unhurt
## for good, while one hostile --foe (imp, robber, skeleton, wolf, ...) comes up and strikes, so
## each led blow's gather, contact and recovery can be seen again and again.
func _drawbacks() -> void:
	var rows: Array[String] = [
		"###########",
		"#.........#",
		"#.........#",
		"#.........#",
		"###########",
	]
	var at := Vector2i(3, 2)
	if _drawbacks_room == "open":
		# --room=open: a wide floor, its edge's trees far off (a side-on camera in the small one sat in them).
		rows = ["#".repeat(25)]
		for y in 13:
			rows.append("#" + ".".repeat(23) + "#")
		rows.append("#".repeat(25))
		at = Vector2i(12, 7)
	_beside_at = at + Vector2i(3, 0)
	var markers := {at: "start", at + Vector2i(1, 0): "monster_" + _foe}
	var config := {"name": "Clip", "zone": "outdoors", "ambient": 0.9, "entities": [{"at": [at.x + 1, at.y], "temperament": "bold"}]}
	if _foe != "imp":
		config["legend"] = {"monster_" + _foe: "#6a5f70"}  # A kind with no colour of its own.
	if _beside != "":
		# --beside=<kind> (CLAUDE.md: animation shown beside Jeff's goblin): one stands by, still and unhurt.
		markers[_beside_at] = "monster_" + _beside
		# Facing the camera, which looks west here (the coordinator, 11-12: from behind it read as a rock).
		(config["entities"] as Array).append({"at": [_beside_at.x, _beside_at.y], "facing": [1, 0]})
		if _beside != "imp":
			config["legend"] = (config.get("legend", {}) as Dictionary).merged({"monster_" + _beside: "#5a6a50"})
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [["say", 10, "A %s's blows." % _foe], ["brawl", 12, ""], ["wait", 230, ""]]


## The boar king's clips (780 amended (16), animation's side): in a walled 30 x 11 hall (indoors,
## so its walls are stone, not trees round the camera) the player, unhurt for good, steps off his
## told charge into the open (the tell, the run, the skid), then stands before the east wall and
## steps off again (the run into the wall, dazed), then stands at his tusks (the hook). The near low
## camera.
func _boarking() -> void:
	var rows: Array[String] = ["#".repeat(30)]
	for y in 9:
		rows.append("#" + ".".repeat(28) + "#")
	rows.append("#".repeat(30))
	var markers := {Vector2i(20, 5): "start", Vector2i(12, 5): "monster_boar_king"}
	var config := {"name": "Clip", "ambient": 0.9, "legend": {"monster_boar_king": "#5b4636"},
		"entities": [{"at": [12, 5], "facing": [1, 0], "temperament": "bold"}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	max_seconds = maxf(max_seconds, 90.0)
	_script = [["say", 10, "The boar king."], ["boar_fight", 0, ""], ["wait", 30, ""]]


## His back-off up close (780 amended (16), his back-off, animation's side; the coordinator's two
## reels): the player walks in under his charge's "from", 2 off (a start there is moved off by the
## spawn's safe distance), then "boarback" holds there, and "boarcircle" keeps 2 off, going round
## him a cell at a time, where a face held on a foe could look like a moonwalk. Till the clip ends.
func _boar_close(king: Monster) -> bool:
	var ring: Array[Vector2i] = [Vector2i(2, 0), Vector2i(2, 2), Vector2i(0, 2), Vector2i(-2, 2), Vector2i(-2, 0),
		Vector2i(-2, -2), Vector2i(0, -2), Vector2i(2, -2)]
	if scenario == "boarback":
		_caption.text = "Close: he snorts, paws, backs off facing me, then comes."
		if _aside == Vector2i(-1, -1) or World.distance(_player.tile, king.tile) > 4:
			_aside = king.tile + Vector2i(2, 0)
		_walk(_aside)
		return false
	_caption.text = "Circling him as he backs off."
	var rel := Vector2(_player.tile - king.tile)
	var at := 0
	for i in ring.size():
		if absf(angle_difference(rel.angle(), Vector2(ring[i]).angle())) < absf(angle_difference(rel.angle(), Vector2(ring[at]).angle())):
			at = i
	var next := king.tile + ring[(at + 1) % ring.size()]
	if World.distance(_player.tile, king.tile) > 3:
		next = king.tile + ring[at]
	_walk(next)
	return false


## The hill cat's reel (814 amended, the coordinator's staging): open ground, the near low camera;
## the cat lying up, spotted (its snarl), then a walker it has not seen (the reel keeps it unseen):
## its crouch, leap and recover, then its swipes and bites.
## Steadied (843, animation's side): the bosses that take it round the player, still, each in turn
## told "steady" (as the server cries it), struck twice braced, then "steady_over"; the camera on
## each. The view's side only: no sim stagger.
const STEADY_KINDS := {"great_bear": Vector2i(2, 3), "old_wolf": Vector2i(6, 2), "boar_king": Vector2i(10, 3),
	"draugr": Vector2i(11, 7), "robber_brute": Vector2i(10, 11), "brute": Vector2i(6, 12), "sneak": Vector2i(2, 11)}
## Each one's tick in its turn: told "steady" (the camera there first), the blows, steady_over, the
## turn's end.
const STEADY_TOLD := 10
const STEADY_BLOWS: Array[int] = [20, 28]
const STEADY_OVER_AT := 38
const STEADY_TURN := 48


func _steady_reel() -> void:
	var rows: Array[String] = ["##############"]
	for y in 13:
		rows.append("#............#")
	rows.append("##############")
	var markers := {Vector2i(6, 7): "start"}
	var config := {"name": "Clip", "ambient": 0.9, "entities": [], "legend": {}}
	for kind: String in STEADY_KINDS:
		var at: Vector2i = STEADY_KINDS[kind]
		markers[at] = "monster_" + kind
		var toward := Vector2i(signi(6 - at.x), signi(7 - at.y))
		config["entities"].append({"at": [at.x, at.y], "facing": [toward.x, toward.y], "idle": {"mode": "guard"}})
		if not kind in ["brute", "sneak"]:
			config["legend"]["monster_" + kind] = "#%02x%02x48" % [0x40 + at.x * 8, 0x40 + at.y * 8]  # A colour of its own.
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [["wait", 20, ""]]
	for kind: String in STEADY_KINDS:
		_script.append(["steady", kind, kind.replace("_", " ") + ": steadied, struck twice, steady_over"])
	_script.append(["wait", 20, ""])


## The folk scenario's ground: open floor, a fire cell (FOLK_FIRE), the player south of it.
func _folk_room() -> void:
	var rows: Array[String] = ["#".repeat(FOLK_ROOM.x)]
	for y in FOLK_ROOM.y - 2:
		var row := "#" + ".".repeat(FOLK_ROOM.x - 2) + "#"
		if y + 1 == FOLK_FIRE.y:
			row = row.substr(0, FOLK_FIRE.x) + "~" + row.substr(FOLK_FIRE.x + 1)
		rows.append(row)
	rows.append("#".repeat(FOLK_ROOM.x))
	var config := {"name": "Clip", "zone": "outdoors", "ambient": 0.9}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), {FOLK_VIEWS["fire"]: "start"}, config), null, config)
	_folk_groups.assign(["fire", "well", "talk", "stall"] if _which.is_empty() else [_which])
	max_seconds = maxf(max_seconds, 40.0 + FOLK_DONE_S * _folk_groups.size() + float(FOLK_LONGER.get("stall", 0.0)))
	_script = [["folk", 0, ""], ["wait", 10, ""]]


## One tick of the folk scenario; true once every group has been shown.
func _folk_step(tick: int) -> bool:
	if _folk.is_empty():
		_folk_set_up()
	for i in _folk.size():
		var body := _folk[i]
		if is_instance_valid(body):
			body.stunned_until_tick = 1 << 30  # Held: its own thinking never moves it (World skips a stunned turn).
			World.face(body, FOLK[i][1] - FOLK[i][0])
	if _folk_groups.is_empty():
		return true
	var group := _folk_groups[0]
	if _folk_from < 0:
		_caption.text = ""
		if _walk(FOLK_VIEWS[group]):
			World.face(_player, Vector2i(0, 1) if group == "stand" else Senses.way_toward(_player.tile, _folk_centre(group)))
			_folk_from = tick
		return false
	var longer := float(FOLK_LONGER.get(group, 0.0))
	var seconds := float(tick - _folk_from) / World.TICK_RATE
	var on := seconds >= FOLK_ON_S and seconds < FOLK_OFF_S + longer
	var turned := seconds >= FOLK_TURN_S
	_caption.text = FOLK_CAPTIONS[group] if on else ""
	for i in _folk.size():
		if FOLK[i][4] != group or not is_instance_valid(_folk[i]):
			continue
		var word: String = FOLK[i][2]
		if turned and word in ["talk", "listen", "sit_talk", "sit_listen"]:
			word = {"talk": "listen", "listen": "talk", "sit_talk": "sit_listen", "sit_listen": "sit_talk"}[word]
		var now := word if on else ""
		if _folk[i].activity != now:
			_folk[i].activity = now
			print("[clip] tick %d: %s %s" % [tick, _folk[i].name, now if not now.is_empty() else "(none)"])
	if group == "kneel" and is_instance_valid(_folk[FOLK_PATIENT]):
		var tending := String(_folk[FOLK_PATIENT].name) if on else ""
		if _player.tending != tending:
			_player.tending = tending
			print("[clip] tick %d: the player tending %s" % [tick, tending if not tending.is_empty() else "(none)"])
	if seconds >= FOLK_DONE_S + longer:
		_folk_groups.remove_at(0)
		_folk_from = -1
	return false


## The middle a group's folk face: the fire, the well, or between the pair.
func _folk_centre(group: String) -> Vector2i:
	match group:
		"fire":
			return FOLK_FIRE
		"well":
			return FOLK_WELL
		"stall":
			return FOLK_STALL
		"stand":
			return FOLK_VIEWS["stand"] + Vector2i(1, 0)  # The woman's, between the player and the goblin.
		"kneel":
			return Vector2i(30, 14)  # Between the player at his patient and the hunter.
	return FOLK[5][0]  # The talking pair's first.


## The folk, their seats and the well: the bodies spawned held, the rest the client's only.
func _folk_set_up() -> void:
	World.towns = null  # No town records: Main's resident sync (which despawns a body no town wants) stays out.
	for i in FOLK.size():
		var spot: Array = FOLK[i]
		var spec := {"script": Main.RESIDENT, "shape": "capsule", "name": "Resident_folk_%d" % i,
			"label": "Folk %d" % i, "tile": spot[0]}
		spec.merge(spot[5] if spot.size() > 5 else {})
		var body := _main._spawn(spec) as Resident
		body.stunned_until_tick = 1 << 30
		World.face(body, spot[1] - spot[0])
		_folk.append(body)
	var view: Node3D = _main._client3d
	if view == null:
		return
	var props: Array = [["building.well", FOLK_WELL, Vector2i(0, 1)]]
	for spot: Array in FOLK:
		if not str(spot[3]).is_empty():
			props.append([spot[3], spot[0], spot[1] - spot[0]])
	for prop: Array in props:
		var piece := ArtKit.instance(prop[0])
		var way := Vector2(prop[2])
		piece.position = view._tile_position(prop[1])
		piece.rotation.y = atan2(way.x, way.y)  # Its depth (z) along the facing; a seat's long side across it.
		view.add_child(piece)
	var stall := ArtKit.instance("prop.market_stall")
	stall.position = view._tile_position(FOLK_STALL) + Vector3(0.5, 0.0, 0.0)  # Its middle between its two cells.
	view.add_child(stall)


## walkreel's camera: "play" (the low camera at its usual zoom) or "near" (at its nearest).
var _walk_cam := "play"
## walkreel --jog=<clip>:<pace>: that clip in place of each person's jog, at its pace (a
## trial of another jog before it goes into the gaits).
var _walk_jog := ""
## The cell walkreel last clicked (NO_CELL: none yet for this walk).
var _walk_clicked := NO_CELL
const NO_CELL := Vector2i(-9999, -9999)
## walkreel --yaw=<deg> --pitch=<deg>: the camera held there (side-on, for the legs), else the game's.
var _walk_yaw := NAN
var _walk_pitch := NAN
## walkreel on a real map: --map=<level> (wilds: Umbrage), --start=x,y (the player put there, its
## companion beside), --route="x,y,pause_s;..." (each leg one click, then that pause), --hour=h.
var _walk_map := ""
var _walk_start := NO_CELL
var _walk_route: Array = []
var _walk_hour := NAN
## walkreel on its open floor: --imp=x,y puts the floor's imp (Jeff's goblin) there, standing by (TASK 100: the run shown
## beside his goblin), else at (38, 1); --route there walks the open floor's legs in place of its own walk.
var _walk_imp := Vector2i(38, 1)


func _walkreel() -> void:
	if not _walk_map.is_empty():
		# The real map (the coordinator, 11-11: every walk, follow and townsfolk reel on Umbrage's streets):
		# --map=wilds --start=x,y --route="x,y,pause_s;..." --hour=h. Each leg one click, then its pause.
		_script = [["wait", 15, "Standing."]]
		for leg: Array in _walk_route:
			_script.append(["walk", leg[0], ""])
			if float(leg[1]) > 0.0:
				_script.append(["wait", int(roundf(float(leg[1]) * World.TICK_RATE)), ""])
		_script.append(["wait", 15, "Stopped."])
		return
	var rows: Array[String] = []
	for y in 30:  # Open floor well past the walk on its south: a side-on camera (--yaw=-45) sees over it.
		rows.append(".".repeat(40))
	var markers := {Vector2i(4, 7): "start", _walk_imp: "monster_imp"}
	var config := {"name": "Clip", "outdoor": true,
		"entities": [{"at": [_walk_imp.x, _walk_imp.y], "facing": [0, 1] if _walk_imp != Vector2i(38, 1) else [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	if not _walk_route.is_empty():
		_script = [["wait", 15, "Standing."]]
		for leg: Array in _walk_route:
			_script.append(["walk", leg[0], ""])
			if float(leg[1]) > 0.0:
				_script.append(["wait", int(roundf(float(leg[1]) * World.TICK_RATE)), ""])
		_script.append(["wait", 15, "Stopped."])
		return
	_script = [
		["wait", 15, "Standing."],
		["walk", Vector2i(24, 7), "Walking straight."],
		["wait", 12, "Stopped."],
		["walk", Vector2i(24, 2), "Turned, walking on."],
		["wait", 3, ""],
		["walk", Vector2i(14, 12), "Back on a slant."],
		["wait", 15, "Stopped."],
	]


## One [gait] line a frame: game seconds, the drawn body's x and z, its gait speed (tiles a second,
## Client3D's "speed"), the base clip, its rate and place in it, the hips' height and both toes'
## (x, y, z), all in metres in the world; then the tick and the entity's own drawn place (cells).
func _walk_log(view: Node, entity: GridEntity, tag: String) -> void:
	var puppet: Node3D = view._puppets.get(entity.get_instance_id())
	if puppet == null:
		return
	if _walk_jog != "" and not puppet.has_meta("walk_jog"):
		puppet.set_meta("walk_jog", true)
		var swap := _walk_jog.split(":")
		var gaits: Array = (puppet.get_meta("gaits", Client3D.GAITS) as Array).duplicate(true)
		if gaits.size() == 3:  # A person's: walk, jog, sprint.
			gaits[1][0] = swap[0]
			gaits[1][1] = swap[1].to_float() if swap.size() > 1 else gaits[1][1]
		puppet.set_meta("gaits", gaits)
	var rig := puppet.get_meta("rig") as AnimRig
	var skeleton: Skeleton3D = null
	for found: Node in puppet.find_children("*", "Skeleton3D", true, false):
		skeleton = found
		break
	if rig == null or skeleton == null:
		return
	var bone := func(name: String) -> Vector3:
		var i := skeleton.find_bone(name)
		return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin if i >= 0 else Vector3.ZERO
	var hips: Vector3 = bone.call("Hips")
	var l: Vector3 = bone.call("LeftToes")
	var r: Vector3 = bone.call("RightToes")
	var sim := Iso.local_to_grid(entity.position)  # The entity's own drawn place (cells), under the puppet's.
	print("[%s] %.4f %.4f %.4f %.3f %s %.3f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %d %.4f %.4f" % [tag, _elapsed,
			puppet.global_position.x, puppet.global_position.z, float(puppet.get_meta("speed", 0.0)), rig.base_clip(),
			rig.speed(), rig.base_position(), hips.y, l.x, l.y, l.z, r.x, r.y, r.z, World.tick, sim.x, sim.y])


func _shieldcut() -> void:
	var rows: Array[String] = ["#".repeat(40)]
	for y in 22:
		rows.append("#" + ".".repeat(38) + "#")
	rows.append("#".repeat(40))
	_shield_side = not "--which=play" in OS.get_cmdline_user_args()
	_shield_plain = "--plain" in OS.get_cmdline_user_args()
	# Side: he faces east, seen from the north (his left); play: he faces west, his left toward the
	# play camera (from the south-east), so the brute never stands between.
	var east := 1 if _shield_side else -1
	var brute := Vector2i(20 + east, 12)
	var markers := {Vector2i(20, 12): "start", brute: "monster_brute"}
	var config := {"name": "Clip", "zone": "outdoors", "ambient": 0.9,
		"entities": [{"at": [brute.x, brute.y], "facing": [-east, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	max_seconds = maxf(max_seconds, 30.0)
	# --weapon=X: X alone in the right hand, no shield (the sledge's reels, 451 amended (5)).
	_script = [["item_give", [_weapon, Items.RIGHT_HAND], ""]]
	if _weapon == "sword":
		_script.append(["item_give", ["shield", Items.LEFT_HAND], ""])
	_script.append_array([["wait", 10, ""], ["shield_cuts", 0, ""], ["wait", 10, ""]])


var _shield_side := true
var _shield_plain := false
var _shield_from := -1
const SHIELD_CUT_TICKS := 300


## One tick of the shieldcut reel: the player cutting at the brute, the camera set once; true after
## SHIELD_CUT_TICKS.
func _shield_step(tick: int) -> bool:
	var view: Client3D = _main._client3d
	if _shield_from < 0 and is_instance_valid(_monster) and World.distance(_player.tile, _monster.tile) > 1:
		_walk(_monster.tile + Vector2i(-1 if _shield_side else 1, 0))  # Up beside him first.
		return false
	if _shield_from < 0:
		_shield_from = tick
		_main.pack_panel.shown = false
		if view != null:
			if _shield_side:  # Yaw 0 looks from the south-east, 45 from the east: 135 from the north.
				view.yaw = 135.0
				view._yaw_step = 135.0
				view._hand_yaw = 135.0
			var puppet: Node3D = view._puppets.get(_player.get_instance_id())
			if _shield_plain and puppet != null and puppet.has_meta("moves"):
				var moves: Dictionary = (puppet.get_meta("moves") as Dictionary).duplicate(true)
				moves["strikes"]["sword_shield"] = moves["strikes"]["sword"]
				puppet.set_meta("moves", moves)
		_caption.text = ("Before: the plain slash, the shield along for the ride." if _shield_plain else "Sword and shield: the shield worked through the cut.") if _weapon == "sword" else ""
	_player.hp = _player.max_hp
	_player.stamina = _player.max_stamina
	if is_instance_valid(_monster):
		_monster.hp = _monster.max_hp
		# A heavy blow knocks him back (the sledge's): followed in; near the wall he is put back at the
		# middle while the player walks, out of the blows.
		var east := 1 if _shield_side else -1
		if World.distance(_player.tile, _monster.tile) > 1:
			if absi(_monster.tile.x - 20) > 10 and World.winding(_player).is_empty():
				World._relocate(_monster, Vector2i(20 + east, 12))
			_walk(_monster.tile - Vector2i(east, 0))
		else:
			World.face(_player, Senses.way_toward(_player.tile, _monster.tile))
			World.order_attack(_player, _monster)
	return tick - _shield_from >= SHIELD_CUT_TICKS


func _hillcat() -> void:
	var rows: Array[String] = ["#".repeat(40)]
	for y in 22:
		rows.append("#" + ".".repeat(38) + "#")
	rows.append("#".repeat(40))
	var markers := {Vector2i(20, 15): "start", Vector2i(20, 10): "monster_hill_cat"}
	var config := {"name": "Clip", "zone": "outdoors", "ambient": 0.9, "legend": {"monster_hill_cat": "#b08a50"},
		"entities": [{"at": [20, 10], "facing": [0, 1]}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	max_seconds = maxf(max_seconds, 60.0)
	_script = [["say", 10, "A hill cat lies up."], ["cat_fight", 0, ""], ["wait", 20, ""]]


## The old grey's lunge as a made leap (780 amended (24), animation's side; the coordinator's two
## reels): open ground, the play camera, the old grey alone (no pack: he lunges at a foe 2-3 off
## every SPRING "every" ticks). The player walks up to 3 off him along grid x (his told line 3
## cells straight, 2 on a slant) and holds, stepping back to it through his pant after each bite
## (on the side nearer the field's middle), he kept in his place meanwhile, so each spring is from
## 3 off: --which=side (the default) the camera turned 45 degrees (yaw -45, so grid x runs across
## its look), the crouch, the leap and the pant seen side-on; --which=play the play camera as it
## rests (yaw 0), the leap coming slantwise down the screen as play shows it. The player's hp kept
## full by the reel. Till it ends.
func _oldgrey() -> void:
	var rows: Array[String] = ["#".repeat(40)]
	for y in 22:
		rows.append("#" + ".".repeat(38) + "#")
	rows.append("#".repeat(40))
	_grey_side = not "--which=play" in OS.get_cmdline_user_args()
	var at := Vector2i(16, 11)
	var markers := {at + _grey_way * 7: "start", at: "monster_old_wolf"}
	var config := {"name": "Clip", "zone": "outdoors", "ambient": 0.9, "legend": {"monster_old_wolf": "#9a9a92"},
		"entities": [{"at": [at.x, at.y], "facing": [_grey_way.x, _grey_way.y]}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	max_seconds = maxf(max_seconds, 45.0)
	_script = [["say", 10, "The old grey, alone."], ["grey_fight", 0, ""]]


var _grey_way := Vector2i(1, 0)
var _grey_side := true
var _grey_turned := false


## One tick of the old grey's reel: the player 3 off him along _grey_way, held while his lunge
## (its crouch, the leap, the pant) runs; true once he is gone.
func _grey_step() -> bool:
	var grey := _monster
	if not is_instance_valid(grey) or not grey.spawned:
		return true
	_player.hp = _player.max_hp
	var view: Client3D = _main._client3d
	if not _grey_turned and view != null:
		_grey_turned = true
		_main.pack_panel.shown = false  # The pack would cover him.
		view._zoom_to = view.ZOOM_MIN  # Close in, so his crouch and leap read.
		if _grey_side:  # Held, as a turn the player made rests (Client3D's own, not saved).
			view.yaw = -45.0
			view._yaw_step = -45.0
			view._hand_yaw = -45.0
	var move := str(grey.get("_move").get("move", "")) if grey.get("_move") is Dictionary else ""
	match move:
		"lunge":
			_caption.text = "He crouches, head down: the lunge told."
		"rush":
			_caption.text = "The leap."
		_:
			# 3 off him along the line, on whichever side is nearer the field's middle (a bite's drag
			# toward the edge is walked back from), so every lunge runs across the camera's look.
			var hold := grey.tile + _grey_way * 3
			var other := grey.tile - _grey_way * 3
			if not World.is_walkable(hold) or (World.is_walkable(other)
					and Vector2(other).distance_to(Vector2(20, 11)) < Vector2(hold).distance_to(Vector2(20, 11))):
				hold = other
			if World.is_walkable(hold):
				_walk(hold)
			# Staging: he keeps his place (alone, he would dart back in and spring from 2 off), so
			# each spring is from 3 off, its rush the told line's whole length.
			grey.next_move_tick = maxi(grey.next_move_tick, World.tick + 2)
			_caption.text = "He stands panting: the opening." if move == "pant" else "Three off him, along his line."
	World.face(_player, Senses.way_toward(_player.tile, grey.tile))
	return false


## One tick of the hill cat's reel; true once it is over (each part runs out after its limit).
func _cat_step(tick: int) -> bool:
	var cat := _monster
	if not is_instance_valid(cat) or not cat is HillCat:
		return true
	if (cat as HillCat).watch.is_empty():
		(cat as HillCat).perch_cell = cat.tile
		for x in range(-4, 5):
			for y in range(-4, 5):
				(cat as HillCat).watch[cat.tile + Vector2i(x, y)] = true
	if _fight_until >= 0 and tick > _fight_until:
		print("[clip] hillcat: part %d ran out at tick %d" % [_part, tick])
		_next_part(tick, 300)
		if _part > 2:
			return true
	match _part:
		0:
			_caption.text = "Lying up. Looked at a while, it is seen: it snarls."
			if _walk(cat.tile + Vector2i(0, 3)):  # Within its spotting reach by day and night.
				World.face(_player, Senses.way_toward(_player.tile, cat.tile))
			if not (cat as HillCat)._spotted.is_empty():
				_aside = Vector2i(14, 12)
				_next_part(tick, 300)
		1:
			# Unseen for the leap's sake: the reel forgets the look (a spotted player is never pounced on).
			(cat as HillCat)._spotted.clear()
			(cat as HillCat)._looking.clear()
			var crouch: Dictionary = (cat as HillCat)._move
			if not crouch.is_empty():
				_walk(crouch["aim"])  # Onto the cell it leaps for: its leap lands, and the fight follows.
			elif _aside == Vector2i(14, 12) and _walk(_aside):
				_aside = Vector2i(30, 12)
				_caption.text = "Walking on below it, eyes ahead: it crouches, leaps, recovers."
			elif _aside == Vector2i(30, 12):
				_walk(_aside)
			if not (cat as HillCat).lying() and cat.target == _player:
				_caption.text = "Its leap landed: it recovers, then swipes and bites."
				_next_part(tick, 90)
		2:
			_walk(_beside_monster())  # Up to it: it gives ground between blows, and stands off a while.
	return false


## One tick of the boar king's reel; true once it is over (each part runs out after its limit).
func _boar_step(tick: int) -> bool:
	var king := _monster
	if not is_instance_valid(king):
		return true
	king.sight_range = 12
	if scenario in ["boarback", "boarcircle"]:
		return _boar_close(king)
	var move := str(king.get("_move").get("move", "")) if king.get("_move") is Dictionary else ""
	if _fight_until >= 0 and tick > _fight_until:
		print("[clip] boarking: part %d ran out at tick %d" % [_part, tick])
		_next_part(tick, 400)
		if _part > 3:
			return true
	match _part:
		0:
			_caption.text = "His charge told: head down, pawing."
			if move == "charge":
				_aside = _player.tile + Vector2i(0, 2)
				_next_part(tick, 300)
		1:
			_walk(_aside)
			if move == "skid":
				_caption.text = "Stepped aside: he runs past and skids."
			if move == "" and _player.tile == _aside and king.alert != Monster.Alert.IDLE and _caption.text.begins_with("Stepped"):
				_next_part(tick, 500)
		2:
			if _walk(Vector2i(27, 5)) and move == "charge":
				_aside = Vector2i(27, 8)
				_part = 3
				_fight_until = tick + 300
			else:
				_caption.text = "A wall at my back."
		3:
			_walk(_aside)
			if king.stun_cause == &"crash" and king.stunned_until_tick > World.tick:
				_caption.text = "Into the wall: dazed, wide open."
				_next_part(tick, 600)
		4:
			_walk(_beside_monster())
			if king.stunned_until_tick <= World.tick:
				_caption.text = "Beside his tusks: the hook."
			if tick > _fight_until - 400:
				return true
	return false


func _draugr() -> void:
	var rows: Array[String] = [
		"####################",
		"#..................#",
		"#..................#",
		"#..................#",
		"#..................#",
		"#..................#",
		"####################",
	]
	var markers := {Vector2i(11, 3): "start", Vector2i(9, 3): "monster_draugr"}
	var config := {"name": "Clip", "ambient": 0.8, "legend": {"monster_draugr": "#5a6b5e"},
		"entities": [{"at": [9, 3], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	max_seconds = maxf(max_seconds, 120.0)
	_script = [
		["item_give", ["sword", Player.RIGHT_HAND], ""],
		["say", 20, "The draugr in his hall."],
		["draugr_fight", 0, ""],
		["wait", 30, ""],
	]


## One tick of the draugr's fight; true once it is over (he yields, the
## player falls, or a part runs out of time).
func _draugr_step(tick: int) -> bool:
	var draugr := _monster as Draugr
	if draugr == null or not _player.spawned or _player.hp <= 0 or World.is_downed(_player):
		_caption.text = "You fell."
		print("[clip] draugr: player down at tick %d (part %d)" % [tick, _part])
		return true
	if _fight_until >= 0 and tick > _fight_until:
		print("[clip] draugr: part %d ran out of time at tick %d" % [_part, tick])
		return true
	match _part:
		0:
			# The pact: 20 gold, the easy deal.
			World.telegraph_started.connect(func(id: int, data: Dictionary) -> void: _shown.append([id, str(data["kind"])]))
			World.telegraph_ended.connect(func(id: int, landed: bool) -> void:
				if landed:
					_landed.append(id))
			World.add_gold(_player.player_id, 200, "clip")
			_player.max_hp = 40  # As the play-through's player: his spin leaves her some.
			_player.hp = 40
			var taken := draugr.accept_offer(_player, draugr.offers_for(_player.player_id)[0], 20)
			print("[clip] draugr: pact %s" % taken)
			draugr.target = _player
			_caption.text = "20 gold: the pact, at the easy deal."
			_next_part(tick, 300)
		1:
			# Struck twice beside him, he spins.
			if _telegraph("spin", false) and not _telegraph("spin", true):
				_caption.text = "Struck twice, he winds up the spin: the red cone."
			if _telegraph("spin", true):
				_caption.text = "The spin lands. He is spent, and backs off."
				_player.action_order = GridEntity.Order.NONE
				_player.action_target = null
				_next_part(tick, 600)
			elif _player.action_target != draugr:
				World.command_attack(_player, draugr)
		2:
			# Six off on a clear line, he gets his breath and throws down the
			# long cone; the player steps out of its line.
			draugr.target = _player
			if _aside == Vector2i(-1, -1) and _telegraph("throw", false):
				_aside = _player.tile + (Vector2i(0, 1) if _player.tile.y < 4 else Vector2i(0, -1))
			if _telegraph("throw", false):
				_caption.text = "He winds up a throw: the long cone shows its line. Step aside."
				_walk(_aside)
			else:
				var off := _stand_off(draugr, 6)
				_walk(off)
				if _player.tile == off:
					_caption.text = "Stand off while he gets his breath."
			if str(World.axe_state(draugr)["where"]) == "ground":
				_caption.text = "The axe flies past and lies on the floor."
				_next_part(tick, 200)
		3:
			# Into his way to the axe: the charge stops on the player.
			_walk(_charge_way(draugr))
			if _telegraph("charge", false):
				_caption.text = "He roars and charges for his axe: stand in his way."
			if World.is_disarmed(draugr):
				_caption.text = "The charge stopped on you: he is disarmed, fists only."
				if scenario == "draugr_walkback":
					_part = 4  # The walk back first (part 5), then the fight (part 4).
				_next_part(tick, 1500 if scenario == "draugr" else 300)
			elif str(World.axe_state(draugr)["where"]) == "hand":
				_caption.text = "He got his axe back."
				print("[clip] draugr: he reached his axe at tick %d" % tick)
				return true
		5:
			# Stand off: disarmed, he walks back for his axe and takes it up.
			_player.action_order = GridEntity.Order.NONE
			_player.action_target = null
			_walk(_stand_off(draugr, 4))
			if World.is_disarmed(draugr):
				_caption.text = "Stand off: disarmed, he walks back for his axe."
			else:
				_caption.text = "He has his axe again."
				print("[clip] draugr: armed again at tick %d" % tick)
				_part = 3
				_next_part(tick, 1500)
		4:
			# His fists against the sword, till he yields.
			draugr.target = _player
			if draugr.state != Draugr.State.PACT:
				_caption.text = "He yields: \"...you have honored the pact.\""
				print("[clip] draugr: yielded at tick %d, blessed %s" % [tick, draugr.blessed_last])
				return true
			if _player.action_target != draugr:
				World.command_attack(_player, draugr)
	return false


## The cell on his way from where he stands to his axe nearest the
## player (the one the player can reach first), not his own.
func _charge_way(draugr: Draugr) -> Vector2i:
	var to: Vector2i = World.axe_state(draugr)["cell"]
	var best := draugr.tile + (to - draugr.tile).clamp(Vector2i(-1, -1), Vector2i(1, 1))
	var along := Vector2(to - draugr.tile)
	for k in range(1, ceili(along.length())):
		var cell := draugr.tile + Vector2i((along.normalized() * k).round())
		if cell != draugr.tile and cell != to and (World.is_free(cell) or cell == _player.tile) 				and World.distance(cell, _player.tile) < World.distance(best, _player.tile):
			best = cell
	return best


func _next_part(tick: int, limit: int) -> void:
	_part += 1
	_fight_until = tick + limit
	print("[clip] draugr: part %d at tick %d" % [_part, tick])


## Whether a telegraph of [param kind] has been shown (or, [param landed],
## has landed).
func _telegraph(kind: String, landed: bool) -> bool:
	for each: Array in _shown:
		if each[1] == kind and (not landed or int(each[0]) in _landed):
			return true
	return false


## A free cell [param cells] off [param from] on a clear line, inside the
## room.
func _stand_off(from: GridEntity, cells: int) -> Vector2i:
	for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var at := from.tile + way * cells
		if at.x >= 1 and at.x <= 18 and at.y >= 1 and at.y <= 5 and (World.is_free(at) or at == _player.tile):
			return at
	return from.tile + Vector2i(cells, 0)


func _items_blows() -> void:
	var rows: Array[String] = [
		"###############",
		"#.............#",
		"#.............#",
		"#.............#",
		"#.............#",
		"###############",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(5, 2): "monster_brute", Vector2i(12, 3): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [5, 2], "facing": [-1, 0], "idle": {"mode": "guard"}},
			{"at": [12, 3], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["item_give", ["hammer", Player.RIGHT_HAND], "A war hammer: no more damage than a fist, three times the push."],
		["walk", Vector2i(4, 2), "A brute, 70 kg: a fist would not move it."],
		["brawl", 90, "Each blow knocks it back."],
		["item_clear", Player.RIGHT_HAND, "A dagger: quick, light."],
		["item_give", ["dagger", Player.RIGHT_HAND], ""],
		["walk", Vector2i(11, 3), "Up behind the imp, which faces away."],
		["brawl", 40, "Quick blows; in the back, twice the damage (2, not 1)."],
		["wait", 20, ""],
	]


func _items_block() -> void:
	var rows: Array[String] = [
		"#############",
		"#...........#",
		"#...........#",
		"#...........#",
		"#############",
	]
	var markers := {Vector2i(3, 2): "start", Vector2i(6, 2): "monster_imp", Vector2i(11, 2): "monster_brute"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [6, 2], "facing": [-1, 0]}, {"at": [11, 2], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["item_bold", "imp", "A round shield in the left hand."],
		["item_give", ["shield", Player.LEFT_HAND], ""],
		["walk", "beside the monster", "Up between an imp and a brute."],
		["item_face", "imp", ""],
		["item_raise", null, "Shield up, toward the imp: its blows are taken on it, for stamina."],
		["wait", 70, ""],
		["say", 80, "The brute is behind, outside the shield's arc: its blows land."],
		["say", 40, "Out of stamina, the guard gives way: a stagger."],
	]


func _items_axe() -> void:
	var rows: Array[String] = [
		"###########",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"###########",
	]
	var markers := {Vector2i(2, 3): "start", Vector2i(5, 2): "monster_imp", Vector2i(5, 3): "monster_imp", Vector2i(5, 4): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [5, 2], "facing": [-1, 0], "idle": {"mode": "guard"}}, {"at": [5, 3], "facing": [-1, 0], "idle": {"mode": "guard"}},
			{"at": [5, 4], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["item_give", ["giant_axe", Player.RIGHT_HAND], "A giant axe: both hands, slow."],
		["walk", Vector2i(4, 3), "Three imps in a row."],
		["item_strike", Vector2i(5, 3), "One swing takes the cell ahead and the two beside it."],
		["wait", 12, "All three knocked down: lying, they cannot act."],
		["wait", 25, "1.5 s later they are up."],
		["item_strike", Vector2i(5, 3), "And again."],
		["wait", 30, ""],
	]


func _items_spear() -> void:
	var rows: Array[String] = ["################"]
	for y in 7:
		rows.append("#..............#")
	rows.append("################")
	var markers := {Vector2i(3, 4): "start", Vector2i(7, 4): "monster_boar"}
	var config := {"name": "Clip", "zone": "outdoors", "ambient": 0.9,
		"entities": [{"at": [7, 4], "facing": [1, 0]}], "legend": {"monster_boar": "#705040"}}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["item_give", ["bow", Player.RIGHT_HAND], "A boar runs from you, into a corner."],
		["item_give", ["arrows", Player.LEFT_HAND], ""],
		["walk", Vector2i(8, 4), ""],
		["item_raise", null, "Draw, standing still..."],
		["wait", 22, ""],
		["item_lower", "boar", "...and shoot: struck, it turns and charges."],
		["item_clear", Player.RIGHT_HAND, ""],
		["item_give", ["spear", Player.RIGHT_HAND], "The spear, still standing: braced."],
		["item_face", "boar", ""],
		["say", 100, "The charge breaks on the spear, and the boar is thrown back."],
	]


func _items_pickup() -> void:
	var rows: Array[String] = [
		"#########",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(6, 2): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9, "entities": [{"at": [6, 2], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["item_give", ["dagger", Player.RIGHT_HAND], "A dagger in hand; an imp, facing away."],
		["walk", Vector2i(4, 2), ""],
		["item_key", ["drop", null], "G: the dagger put down beside it."],
		["walk", Vector2i(2, 2), ""],
		["item_pick", null, "The imp takes it up: it has a hand for it."],
		["wait", 60, "Armed, and heavier by it."],
	]


func _items_names() -> void:
	var rows: Array[String] = [
		"#########",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(6, 2): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9, "entities": [{"at": [6, 2], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	# A clip has minutes, not days: held no time, four deeds; lore's holder
	# form is a draft until Jeff agrees it.
	Items.set_naming_for_test({"held_days": 0.0, "deeds": 4})
	World.name_least = "draft"
	_script = [
		["item_give", ["dagger", Player.RIGHT_HAND], "A plain dagger, and an imp facing away."],
		["walk", Vector2i(5, 2), "Up behind it."],
		["brawl", 40, "Stabs in the back: each a deed the dagger remembers."],
		["wait", 30, "Carried long, used well: it takes its holder's name, and quiet from how it was used."],
		["item_open", true, "A named thing's slot is gilded; its name and strength show on hover: Player's dagger (quiet)."],
		["wait", 30, ""],
	]


func _items_curse() -> void:
	var rows: Array[String] = [
		"#########",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########",
	]
	var markers := {Vector2i(2, 2): "start"}
	var config := {"name": "Clip", "ambient": 0.9}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	Items.set_curse_for_test({"full_days": 200.0 / DayNight.day_steps})
	_script = [
		["item_give", ["dagger", Player.RIGHT_HAND], ""],
		["item_name", ["Wren", "companion:clip:Wren", "quiet"], "Wren's dagger: hers, named by long use."],
		["item_open", true, "Named: gilded."],
		["wait", 20, ""],
		["item_key", ["drop", null], "Put down, as if she had lost it."],
		["walk", Vector2i(5, 2), ""],
		["walk", Vector2i(2, 2), ""],
		["item_key", ["pick_up", null], "Taken up by another, not given: kept from Wren."],
		["wait", 30, "Ill-starred: the slot rusts, and ill gathers while it is held."],
		["wait", 30, ""],
	]


func _items_arrows() -> void:
	var rows: Array[String] = [
		"#############",
		"#...........#",
		"#...........#",
		"#...........#",
		"#############",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(9, 2): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.6, "entities": [{"at": [9, 2], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["item_give", ["bow", Player.RIGHT_HAND], "A bow in one hand, a bundle of flame arrows in the other."],
		["item_give", ["flame_arrows", Player.LEFT_HAND], ""],
		["item_open", true, ""],
		["item_raise", null, "Drawn: only with arrows in the other hand."],
		["wait", 22, ""],
		["item_lower", "imp", "Loosed: the imp burns (its name orange), 2 every second for 3 seconds."],
		["wait", 40, "Out again. The bundle is never used up: 10 of 10."],
		["wait", 20, ""],
	]


func _items_bash() -> void:
	var rows: Array[String] = [
		"###########",
		"#.........#",
		"#.........#",
		"#.........#",
		"###########",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(5, 2): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [5, 2], "facing": [-1, 0], "idle": {"mode": "guard"}, "wields": {"left": "shield"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["item_give", ["shield", Player.LEFT_HAND], "Sword and shield, against an imp behind its own shield."],
		["item_give", ["sword", Player.RIGHT_HAND], ""],
		["item_foe_raise", "imp", "The imp stands behind its raised shield."],
		["walk", Vector2i(4, 2), ""],
		["item_face", "imp", ""],
		["item_raise", null, "Shield up (right button held)."],
		["wait", 15, ""],
		["item_bash", "imp", "Ctrl and a click: the shield's bash. Shoved, staggered, its guard knocked open."],
		["wait", 12, ""],
		["item_lower", null, ""],
		["item_close", "imp", "Its shield stays down a while: in close..."],
		["item_strike", "imp", "...and the sword's blow lands."],
		["wait", 30, ""],
	]


func _items_windup() -> void:
	var rows: Array[String] = [
		"###########",
		"#.........#",
		"#.........#",
		"#.........#",
		"###########",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(5, 2): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [5, 2], "facing": [-1, 0], "idle": {"mode": "guard"}, "wields": {"left": "shield"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["item_give", ["giant_axe", Player.RIGHT_HAND], "A giant axe, against an imp behind its raised shield."],
		["item_foe_raise", "imp", ""],
		["walk", Vector2i(4, 2), ""],
		["item_face", "imp", ""],
		["item_attack", "imp", "The attack winds up first: 8 ticks..."],
		["wait", 7, ""],
		["wait", 30, "...then it falls, through the shield: the guard breaks, the imp knocked down."],
		["item_foe_raise", "imp", "Up again, shield raised."],
		["wait", 10, ""],
		["item_attack", "imp", "Wound up again..."],
		["wait", 3, ""],
		["walk", Vector2i(3, 2), "...and a step back gives it up: nothing is struck."],
		["wait", 25, ""],
	]


func _items_buffs() -> void:
	var rows: Array[String] = [
		"#########",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(3, 1): "chest", Vector2i(7, 3): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [3, 1], "props": {"slots": ["ration", "", "", ""]}},
			{"at": [7, 3], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["walk", Vector2i(3, 2), "A chest: a travel ration."],
		["item_open", true, ""],
		["item_take", [0, 0], "Into the pack."],
		["item_open", false, ""],
		["wait", 20, ""],
		["item_use", 0, "Right click it: eaten. Fed: 10 kg heavier, harder to shove (top left)."],
		["wait", 60, "It wears off in three minutes; buffs never take you below what you were."],
	]


## Two rooms with a locked door between (the cellar's), a chest in the
## first with a stamina potion, the key (a catalog entry of the clip's own) and a
## sack of ore, an imp on guard in the second.
func _items_use() -> void:
	Items.add_for_test({"id": "items_clip_key", "name": "cellar key", "short": "Key", "color": "c8a050",
		"size": [0.04, 0.1, 0.01], "weight": 0.1, "opens": "cellar"})
	var cells: Array[String] = [
		"#############",
		"#...........#",
		"#...........#",
		"#...........#",
		"#...........#",
		"#...........#",
		"#############",
	]
	var rows := Terrain.expand(cells)
	for y in range(1, rows.size() - 1):
		rows[y] = rows[y].substr(0, 11) + ("+" if y == 6 else "#") + rows[y].substr(12)
	var markers := {Vector2i(1, 3): "start", Vector2i(3, 1): "chest", Vector2i(10, 2): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [3, 1], "props": {"slots": ["stamina_potion", "items_clip_key", "ore_sack", ""]}},
			{"at": [10, 2], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(rows, markers, config), null, config)
	_script = [
		["walk", Vector2i(5, 3), "A door to the cellar."],
		["sound_door", true, "Locked: it rattles."],
		["wait", 25, ""],
		["walk", Vector2i(3, 2), "A chest."],
		["item_open", true, "A stamina potion, the cellar key, a sack of ore."],
		["wait", 20, ""],
		["item_take", [0, 0], "The potion into the pack."],
		["wait", 15, ""],
		["item_use", 0, "Right click it in the pack: drunk, quick."],
		["wait", 30, ""],
		["item_take", [1, 1], "The key: carried, it opens the cellar."],
		["item_take", [2, Player.RIGHT_HAND], "The ore in hand."],
		["item_open", false, ""],
		["walk", Vector2i(5, 3), ""],
		["sound_door", true, "The key in the pack: the door opens."],
		["wait", 20, ""],
		["walk", Vector2i(7, 4), "Into the cellar, the imp looking away."],
		["item_key", ["drop", null], "G: the ore put down. A heavy thud: the imp hears it."],
		["wait", 50, ""],
	]


## Two rooms with a door between, a chest in the first, an imp on guard in
## the second.
func _sounds() -> void:
	var cells: Array[String] = [
		"#############",
		"#...........#",
		"#...........#",
		"#...........#",
		"#...........#",
		"#...........#",
		"#############",
	]
	var rows := Terrain.expand(cells)
	# The wall between cells x 5 and 6 (pixel 11), a door in it on row 3.
	for y in range(1, rows.size() - 1):
		rows[y] = rows[y].substr(0, 11) + ("+" if y == 6 else "#") + rows[y].substr(12)
	var markers := {Vector2i(1, 3): "start", Vector2i(3, 1): "chest", Vector2i(10, 3): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [3, 1], "props": {"slots": ["bandaging_kit", "", "", ""]}},
			{"at": [10, 3], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(rows, markers, config), null, config)
	_script = [
		["say", 30, "Every sound is a named slot: today's take, or a placeholder."],
		["walk", Vector2i(3, 2), "Footsteps: sfx.footstep, heard 3 cells (a monster's hearing)."],
		["open", true, "A chest: sfx.chest_open."],
		["wait", 30, ""],
		["open", false, ""],
		["walk", Vector2i(5, 3), "To the door."],
		["sound_door", true, "A door: sfx.door_wood_open, heard 6 cells."],
		["wait", 25, ""],
		["walk", "beside the monster", "Into the next room."],
		["sound_fight", 400, "A fight: sfx.swing, sfx.hit_flesh, heard 5 cells."],
		["say", 60, "Its death: sfx.goblin_death."],
	]
func _pack() -> void:
	var rows: Array[String] = [
		"####################",
		"#..................#",
		"#..................#",
		"#..................#",
		"#..................#",
		"#..................#",
		"#..................#",
		"####################",
	]
	var camp := Vector2i(13, 4)
	var at: Array[Vector2i] = [Vector2i(11, 4), Vector2i(13, 2), Vector2i(15, 4), Vector2i(13, 6)]
	var tempers := ["cautious", "cautious", "cowardly", "bold"]  # The coward faces the way you come.
	var markers := {Vector2i(2, 4): "start"}
	var entities: Array = []
	for i in at.size():
		markers[at[i]] = "monster_imp"
		entities.append({"at": [at[i].x, at[i].y], "temperament": tempers[i], "idle": {"mode": "gather", "point": [camp.x, camp.y]}})
	var config := {"name": "Clip", "ambient": 1.0, "entities": entities}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["say", 20, "Four imps round a camp: a coward, two cautious, a bold one."],
		["walk", Vector2i(8, 4), "The coward sees you, and calls the others."],
		["say", 25, ""],
		["brawl", 220, "Hurt, each breaks as its temper says (~); a rout takes the rest. The bold one fights on."],
		["say", 60, ""],
	]


func _wild() -> void:
	var rows: Array[String] = ["########################################"]
	for y in 12:
		rows.append("#......................................#")
	rows.append("########################################")
	var markers := {Vector2i(3, 6): "start"}
	var entities: Array = []
	for at: Vector2i in [Vector2i(16, 5), Vector2i(17, 7), Vector2i(15, 7)]:
		markers[at] = "monster_deer"
		entities.append({"at": [at.x, at.y], "facing": [1, 0]})
	markers[Vector2i(18, 6)] = "monster_stag"
	entities.append({"at": [18, 6], "facing": [1, 0]})
	markers[Vector2i(36, 6)] = "monster_wolf"
	entities.append({"at": [36, 6], "facing": [-1, 0]})
	# Animals are placed by herds, not markers: the clip's own legend has them.
	var config := {"name": "Clip", "zone": "outdoors", "entities": entities,
		"legend": {"monster_deer": "#c08040", "monster_stag": "#a06030", "monster_wolf": "#808890"}}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["say", 60, "A herd grazes, heads down between strolls. Far off, a wolf."],
		["walk", Vector2i(10, 6), "Walk up on them: a step heard, a head comes up (?)..."],
		["walk", Vector2i(12, 6), "...seen, one bolts (~), and the herd with it."],
		["say", 200, "Running from you, toward the wolf: it goes for a doe."],
	]


## A boar in its art (creature.boar, decision 359): grazing, shot from
## afar, it turns and charges the hunter, then runs.
## --cam=near (--yaw=315: side on): the low camera at its nearest, so its gait reads.
func _boar() -> void:
	var rows: Array[String] = ["##############################"]
	for y in 11:
		rows.append("#............................#")
	rows.append("##############################")
	var markers := {Vector2i(3, 6): "start", Vector2i(16, 6): "monster_boar"}
	# Animals are placed by herds, not markers: the clip's own legend has it.
	var config := {"name": "Clip", "zone": "outdoors", "entities": [{"at": [16, 6], "facing": [1, 0]}],
		"legend": {"monster_boar": "#6a5040"}}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), markers, config), null, config)
	_script = [
		["say", 90, "A boar roots about, head down between strolls."],
		["item_give", ["bow", Player.RIGHT_HAND], "A hunting bow."],
		["item_give", ["arrows", Player.LEFT_HAND], ""],
		["walk", Vector2i(9, 6), "Up on it from behind, quietly."],
		["item_face", "boar", ""],
		["item_raise", null, "Drawn..."],
		["wait", 22, ""],
		["item_lower", "boar", "...and loosed. A boar struck does not run: it charges."],
		["wait", 160, ""],
	]


func _raid() -> void:
	var rows: Array[String] = [
		"################################",
		"#..............................#",
		"#..............................#",
		"#..............................#",
		"#..............................#",
		"#..............................#",
		"################################",
	]
	var config := {"name": "Clip", "ambient": 1.0, "entities": []}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(rows), {Vector2i(22, 3): "start"}, config), null, config)
	_script = [
		["say", 20, "A raiding party comes in from the west, for the town's store in the east."],
		["raid", [{"id": "clip_raid", "faction": "goblins", "strength": 6.0, "town": "clip_town"}, Vector2i(2, 3), Vector2i(29, 3)],
			"Real goblins, as many as the party is strong."],
		["say", 120, "They march on the town."],
		["brawl", 400, "Stand in their way: they fight like any goblin; all down or running, the raid is beaten."],
		["say", 60, ""],
	]


func _door(which: String) -> void:
	var rows: Array[String] = [
		"###########################",
		"#......##############.....#",
		"#......##############.....#",
		"#.........................#",
		"#......##############.....#",
		"#......##############.....#",
		"###########################",
	]
	var brute := which == "door_brute"
	_room(rows, Vector2i(5, 3), Vector2i(2, 3), Vector2i(1, 0), 1.0, "brute" if brute else "imp", [Vector2i(20, 3)])
	var door := [20, 3, Terrain.EAST]
	_script = [
		["say", 15, "A %s sees you." % ("brute" if brute else "imp")],
		["walk", Vector2i(21, 3), "Run for the door, out of its sight."],
		["work_door", door, "Shut it behind you..."],
		["walk", Vector2i(23, 2), "...and keep quiet."],
	]
	if which == "door_hide":
		_script.append(["say", 220, "It comes to the door. Nothing beyond it: it goes back."])
	else:
		_script.append_array([
			["say", 50, "It comes to the door." if not brute else "It loses you."],
			["speak", "OVER HERE!" if brute else "Over here!", "A shout behind the door..." if brute else "A word behind the door..."],
			["say", 120, "...and it %s." % ("breaks the door down" if brute else "opens it and comes in")],
		])


## A long room, a door at its east end into a small one with an imp in it
## (held there and made too tough to die of the blows: _ready).
func _sound_hearing() -> void:
	var cells: Array[String] = [
		"###################",
		"#.................#",
		"#.................#",
		"#.................#",
		"#.................#",
		"#.................#",
		"###################",
	]
	var rows := Terrain.expand(cells)
	# The wall between cells x 13 and 14 (pixel 27), its door on row 3.
	for y in range(1, rows.size() - 1):
		rows[y] = rows[y].substr(0, 27) + ("+" if y == 6 else "#") + rows[y].substr(28)
	var markers := {Vector2i(13, 3): "start", Vector2i(15, 3): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9,
		"entities": [{"at": [15, 3], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(rows, markers, config), null, config)
	_script = [
		["say", 20, "What you hear is what monsters hear: a door carries 6 cells."],
		["sound_slam", 60, "Beside the door: loud."],
		["walk", Vector2i(10, 3), ""],
		["sound_slam", 60, "3 cells off: fainter."],
		["walk", Vector2i(8, 3), ""],
		["sound_slam", 60, "5 cells: nearly gone."],
		["walk", Vector2i(5, 3), ""],
		["sound_slam", 60, "8 cells: past its 6. Not heard, by you or a monster here."],
		["sound_shut", true, "The door shut, blows on the imp beyond it (a fight carries 5)."],
		["walk", Vector2i(13, 3), ""],
		["sound_blows", 80, "2 cells, through the wall: muffled (half as far: 2.5 cells)."],
		["walk", Vector2i(10, 3), ""],
		["sound_blows", 80, "5 cells, through the wall: not heard."],
		["walk", Vector2i(13, 3), ""],
		["sound_slam", 20, "The door open again, 2 cells: clear."],
		["sound_blows", 80, ""],
	]


## A plain room and the player; the script plays the reel's slots.
func _sound_reel() -> void:
	var cells: Array[String] = ["#######", "#.....#", "#.....#", "#.....#", "#######"]
	var markers := {Vector2i(3, 2): "start", Vector2i(5, 3): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9, "entities": [{"at": [5, 3], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(cells), markers, config), null, config)
	var slots: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--slots="):
			slots = Array(arg.trim_prefix("--slots=").split(",", false))
	if slots.is_empty():
		slots = SoundKit.all_takes().keys()
		slots.sort()
	_script = [["say", 20, "Sound reel: %d slots, each take once." % slots.size()]]
	for slot: String in slots:
		var takes := SoundKit.takes(slot)
		var from: String = str(takes[0].get("original", "")) if not takes.is_empty() else "no takes"
		_script.append(["sound_reel_play", slot, "%s (%d)\n%s" % [slot, takes.size(), str(from).get_file().left(70)]])


## An open field, outdoors, a fire at its east end, an imp held at the far
## side; the script runs the clock and the weather.
func _sound_ui() -> void:
	var cells: Array[String] = ["#######", "#.....#", "#.....#", "#######"]
	var markers := {Vector2i(2, 1): "start", Vector2i(4, 2): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9, "entities": [{"at": [4, 2], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(cells), markers, config), null, config)
	_script = [
		["wait", 25, ""],
		["sound_ui", "options", "O: the options panel opens."],
		["wait", 10, ""],
		["sound_ui", "hover", "The pointer over its buttons..."],
		["wait", 10, ""],
		["sound_ui", "hover", ""],
		["wait", 10, ""],
		["sound_ui", "press", "...one pressed."],
		["wait", 15, ""],
		["sound_ui", "slider", "A volume slider let go."],
		["wait", 15, ""],
		["sound_ui", "options", "O again: shut."],
		["wait", 15, ""],
		["sound_ui", "pack", "The pack hidden..."],
		["wait", 15, ""],
		["sound_ui", "pack", "...and shown."],
		["wait", 15, ""],
		["sound_ui", "chat", "Someone else's chat: a ping."],
		["wait", 15, ""],
		["sound_ui", "party", "A party line: a chime."],
		["wait", 15, ""],
		["sound_ui", "refused", "A shop refusing: an error."],
		["wait", 20, ""],
	]


func _sound_world() -> void:
	var cells: Array[String] = [
		"#############",
		"#...........#",
		"#...........#",
		"#...........#",
		"#############",
	]
	var rows := Terrain.expand(cells)
	# The wall between cells x 8 and 9 (pixel 17), its door on row 2.
	for y in range(1, rows.size() - 1):
		rows[y] = rows[y].substr(0, 17) + ("+" if y == 4 else "#") + rows[y].substr(18)
	var markers := {Vector2i(3, 2): "start", Vector2i(3, 1): "chest", Vector2i(11, 3): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9, "entities": [{"at": [3, 1], "props": {"slots": ["", "", "", ""]}},
		{"at": [11, 3], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(rows, markers, config), null, config)
	_script = [
		["item_give", ["dagger", Player.RIGHT_HAND], ""],
		["item_give", ["ore_sack", Player.LEFT_HAND], ""],
		["sound_world", ["drop", Player.RIGHT_HAND], "A dagger put down: a light clink."],
		["wait", 25, ""],
		["sound_world", ["pick", null], "Picked up again."],
		["wait", 25, ""],
		["sound_world", ["drop", Player.LEFT_HAND], "A sack of ore put down: a heavy thud (from 5 kg)."],
		["wait", 25, ""],
		["sound_world", ["pick", null], "Lifted again."],
		["wait", 25, ""],
		["sound_world", ["throw", Vector2i(5, 2)], "The dagger thrown: the throw, and its landing."],
		["wait", 30, ""],
		["item_open", true, "The chest opened..."],
		["wait", 25, ""],
		["item_open", false, "...and shut."],
		["wait", 25, ""],
		["walk", Vector2i(8, 2), "Blows on a door..."],
		["sound_world", ["bash", 6], ""],
		["wait", 15, ""],
		["sound_world", ["bash", 6], ""],
		["wait", 15, ""],
		["sound_world", ["bash", 100], "...and it breaks."],
		["wait", 30, ""],
	]


func _sound_combat() -> void:
	var cells: Array[String] = [
		"###########",
		"#.........#",
		"#.........#",
		"#.........#",
		"###########",
	]
	var markers := {Vector2i(3, 2): "start", Vector2i(5, 2): "monster_imp"}
	var config := {"name": "Clip", "ambient": 0.9, "entities": [{"at": [5, 2], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(cells), markers, config), null, config)
	_script = [
		["sound_imp_hp", 100000, ""],
		["item_give", ["sword", Player.RIGHT_HAND], "A sword: blade blows. The imp cries out now and then."],
		["sound_fight", 60, ""],
		["item_clear", Player.RIGHT_HAND, ""],
		["item_give", ["hammer", Player.RIGHT_HAND], "A hammer: blunt blows."],
		["sound_fight", 60, ""],
		["item_clear", Player.RIGHT_HAND, "Bare hands: fists."],
		["sound_fight", 50, ""],
		["item_give", ["shield", Player.LEFT_HAND], "A shield raised: the imp's blows land on it."],
		["item_raise", null, ""],
		["wait", 80, ""],
		["item_lower", null, ""],
		["item_clear", Player.LEFT_HAND, ""],
		["item_give", ["giant_axe", Player.RIGHT_HAND], "A giant axe: a heavier swing, and it knocks the imp down."],
		["sound_fight", 80, ""],
		["sound_imp_hp", 1, "The imp falls: its death, and the body landing."],
		["sound_fight", 40, ""],
		["wait", 30, ""],
	]


func _sound_music() -> void:
	var cells: Array[String] = [
		"################################",
		"#..............................#",
		"#..............................#",
		"#..............................#",
		"################################",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(22, 2): "monster_imp"}
	var config := {"name": "Clip", "zone": "outdoors", "ambient": 0.9,
		"entities": [{"at": [22, 2], "facing": [-1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(cells), markers, config), null, config)
	_script = [
		["sound_hour", 12.0, ""],
		["sound_music", "phrase", "A calm day in the wilds: the music comes in phrases, its ground and a melody."],
		["wait", 100, ""],
		["sound_hour", 0.0, "Night: the night layer."],
		["wait", 80, ""],
		["sound_hour", 12.0, ""],
		["walk", "monster", "An imp ahead: it hunts, then fights. Tension rises; a stinger marks the danger."],
		["wait", 120, ""],
		["sound_music", "calm", "The imp stunned: tension holds a moment, then falls slowly."],
		["wait", 170, ""],
		["sound_music", "temple", "Beside a temple: its own ground."],
		["sound_music", "phrase", ""],
		["wait", 100, ""],
		["sound_music", "dungeon", "Under stone: the dungeon's layer."],
		["wait", 100, ""],
		["sound_music", "discovery", "Stingers: a level's first visit..."],
		["wait", 50, ""],
		["sound_music", "victory", "...a hostile routing near you..."],
		["wait", 50, ""],
		["sound_music", "death", "...and your death."],
		["wait", 40, ""],
	]


func _sound_ambience() -> void:
	var cells: Array[String] = [
		"#################",
		"#...............#",
		"#.............~.#",
		"#...............#",
		"#################",
	]
	var markers := {Vector2i(2, 2): "start", Vector2i(2, 1): "monster_imp"}
	var config := {"name": "Clip", "zone": "outdoors", "ambient": 0.9,
		"entities": [{"at": [2, 1], "facing": [1, 0], "idle": {"mode": "guard"}}]}
	Level.register(NAME, Level.image_from_rows(Terrain.expand(cells), markers, config), null, config)
	_script = [
		["sound_hour", 6.2, "Dawn, outdoors: the dawn chorus."],
		["wait", 50, ""],
		["sound_hour", 12.0, "Noon: the forest by day."],
		["wait", 50, ""],
		["sound_hour", 19.5, "Dusk: day giving way to night."],
		["wait", 40, ""],
		["sound_hour", 0.0, "Midnight: crickets and owls."],
		["wait", 50, ""],
		["sound_hour", 12.0, ""],
		["sound_weather", "rain", "Rain (hurried for the clip): the birds go quiet."],
		["wait", 60, ""],
		["sound_weather", "storm", "A storm."],
		["wait", 60, ""],
		["sound_weather", "clear", "Clear again."],
		["walk", Vector2i(13, 2), "To the fire: it crackles within 4 cells."],
		["wait", 40, ""],
	]


func _on_tick(tick: int) -> void:
	if _end_tick >= 0:
		if tick >= _end_tick:
			get_tree().quit()
		return
	_log(tick)
	if tick < _wait_until:
		return
	if _at >= _script.size():
		_end_tick = tick + 5
		return
	var step: Array = _script[_at]
	if str(step[2]) != "":
		_caption.text = str(step[2])
	match str(step[0]):
		"say", "wait":
			if _wait_until < 0:
				_wait_until = tick + int(step[1])
				return
		"reward":  # A gain told as the server tells it, over the player.
			var told: Dictionary = step[1].duplicate()
			told["at"] = [_player.tile.x, _player.tile.y]
			_main._on_message("reward", told)
		"lantern":
			if (_player.emit_light > 0.0) != bool(step[1]):
				_player.toggle_lantern()
		"item_take":
			World.try_transfer(_player, _chest(), int(step[1][0]), _player, int(step[1][1]))
		"item_use":
			_main.use_slot(int(step[1]))
		"item_give":
			World.put_item(_player, _player, int(step[1][1]), World.items.mint(str(step[1][0]), "built", "clip"))
		"item_raise":
			# Raised by command, not through Main, which would turn the body to
			# wherever the clip's cursor happens to be.
			World.command(_player, "stance", {"kind": World.off_hand(_player)})
		"item_lower":
			var aim: Variant = step[1]
			if aim is String:
				aim = null
				for entity in World.monsters():
					if str(entity.spawn_spec.get("kind", "")) == step[1]:
						aim = entity.tile
			if aim is Vector2i and _player.raised == "draw":
				World.command(_player, "loose", {"at": [aim.x, aim.y]})
			else:
				World.command(_player, "stance", {"kind": ""})
		"item_wait_near":
			# Waits until a monster of kind step[1][0] is within step[1][1] cells.
			var near := false
			for entity in World.monsters():
				if str(entity.spawn_spec.get("kind", "")) == step[1][0] and World.distance(_player.tile, entity.tile) <= int(step[1][1]):
					near = true
			if not near:
				return
		"item_face":
			# The player turns to the first monster of kind step[1].
			for entity in World.monsters():
				if str(entity.spawn_spec.get("kind", "")) == step[1]:
					World.face(_player, Vector2i(signi(entity.tile.x - _player.tile.x), signi(entity.tile.y - _player.tile.y)))
					break
		"item_strike":
			# A blow at whoever stands on cell step[1] (or the first monster of
			# kind step[1]), once the player can strike.
			var struck: GridEntity = World.get_entity_at(step[1]) if step[1] is Vector2i else null
			for entity in World.monsters():
				if step[1] is String and str(entity.spawn_spec.get("kind", "")) == step[1]:
					struck = entity
			if struck != null and not World.try_attack(_player, struck):
				return
		"item_foe_raise":
			# The first monster of kind step[1] stands still (its AI off) with its
			# shield raised toward the player.
			for entity in World.monsters():
				if str(entity.spawn_spec.get("kind", "")) == step[1]:
					entity.acts = false
					entity.raised = "block"
					entity._world_set_facing(Vector2i(signi(_player.tile.x - entity.tile.x), signi(_player.tile.y - entity.tile.y)))
					World._roster_changed()  # Who acts is kept a tick at a time.
		"item_bash":
			# Ctrl and a click on the first monster of kind step[1] (the
			# shield's bash, decision 593: Player._pursue_action), once it can.
			for entity in World.monsters():
				if str(entity.spawn_spec.get("kind", "")) == step[1]:
					if not World.bash_ready(_player):
						return
					World.order_signature(_player, entity)
		"item_attack":
			# The left button on the first monster of kind step[1], once the
			# player can strike (a heavy weapon winds up: World.try_wind_up).
			if World.tick < _player.next_attack_tick or not World.winding(_player).is_empty():
				return
			for entity in World.monsters():
				if str(entity.spawn_spec.get("kind", "")) == step[1]:
					World.command_attack(_player, entity)
		"item_close":
			# The player steps up beside the first monster of kind step[1].
			for entity in World.monsters():
				if str(entity.spawn_spec.get("kind", "")) == step[1]:
					if World.distance(_player.tile, entity.tile) > 1:
						_main._move_click(_player, entity.tile - Vector2i(signi(entity.tile.x - _player.tile.x), 0), false)  # Its free body's route (703).
						return
		"item_pick":
			# The first monster takes up a weapon beside it, when there is one.
			if not World.try_pick_up_weapon(_monster):
				return
		"item_name":
			# The thing in the player's right hand named for someone else.
			var named: Array = step[1]
			var uid := _player.slot_items[Player.RIGHT_HAND]
			World.items.set_name(uid, {"form": "holder_possessive", "holder": named[0], "who": named[1], "made_step": World.steps,
				"text": "%s's %s" % [named[0], Items.name_of(World.items.id_of(uid))]}, named[2])
			World._slots_changed(_player)
		"item_bold":
			# The clip's monsters of kind step[1] made bold, so they close in.
			for entity in World.monsters():
				if str(entity.spawn_spec.get("kind", "")) == step[1]:
					(entity as Monster).temper = Monster.Temper.BOLD
		"item_clear":
			World.items.end(World.take_item(_player, _player, int(step[1])), "gone")
		"item_e":
			_main._e_target = _chest()
			_main._e_held = true
			_main._e_since = Time.get_ticks_msec()
			_main._release_e()
		"item_open":
			if bool(step[1]):
				_main._open_pack(_player, _chest())
			else:
				_main.close_other()
		"item_key":
			var args := {}
			var cell: Variant = _monster.tile if step[1][1] is String else step[1][1]
			if cell != null:
				args["cell"] = [cell.x, cell.y]
			World.command(_player, str(step[1][0]), args)
		"sound_door":
			var door: Door = World.get_doors()[0]
			if door.open != bool(step[1]):
				World.try_toggle_door(_player, door.key)
		"sound_slam":
			# The door swings every SLAM_TICKS ticks for step[1] ticks, as if by the
			# imp (World makes its noise where the mover stands).
			if _repeat_until < 0:
				_repeat_until = tick + int(step[1])
			if tick < _repeat_until:
				if tick % SLAM_TICKS == 0:
					var slammed: Door = World.get_doors()[0]
					World._set_door(slammed, not slammed.open, _monster)
				return
			_repeat_until = -1
		"sound_shut":
			var shut: Door = World.get_doors()[0]
			World._set_door(shut, false, _monster)
		"sound_reel_play":
			# Each take of the slot once, REEL_TICKS apart.
			var count := maxi(SoundKit.takes(step[1]).size(), 1)
			if _repeat_until < 0:
				_repeat_until = tick + REEL_TICKS * (count + 1)
			if tick < _repeat_until:
				var played := count + 1 - ceili(float(_repeat_until - tick) / REEL_TICKS)
				if (_repeat_until - tick) % REEL_TICKS == 0 and played < count:
					var view: Client3D = _main._client3d
					view.sfx.hear_everything = true
					view.sfx.next_take[str(step[1])] = played
					view.play_at(str(step[1]), _player)
				return
			_repeat_until = -1
		"sound_hour":
			DayNight.set_hour(float(step[1]))
		"sound_ui":
			var buttons: Array = _main.options_panel.find_children("*", "BaseButton", true, false)
			match str(step[1]):
				"options":
					_main.options_panel.toggle()
				"hover":
					if not buttons.is_empty():
						(buttons[_at % buttons.size()] as BaseButton).mouse_entered.emit()
				"press":
					if not buttons.is_empty():
						(buttons[0] as BaseButton).pressed.emit()
				"slider":
					var sliders: Array = _main.options_panel.find_children("*", "Slider", true, false)
					if not sliders.is_empty():
						(sliders[0] as Slider).drag_ended.emit(false)
				"pack":
					_main.pack_panel.visible = not _main.pack_panel.visible
				"chat":
					_main.talk.add_line("Wren's player", "over here!", true)
				"party":
					_main.talk.add_line("Wren's player", "meet at the gate", true, true)
				"refused":
					_main.shop_panel.refused.emit("not enough gold")
		"sound_world":
			var what: Array = step[1]
			match str(what[0]):
				"drop":
					World.try_drop(_player, int(what[1]))
				"pick":
					World.try_pick_up(_player, _player.tile)
				"throw":
					var hand := Player.RIGHT_HAND if not _player.slots[Player.RIGHT_HAND].is_empty() else Player.LEFT_HAND
					World.try_throw(_player, hand, what[1])
				"bash":
					if not World.try_bash_door(_player, World.get_doors()[0].key, int(what[1])):
						return
		"sound_imp_hp":
			_monster.max_hp = maxi(_monster.max_hp, int(step[1]))
			_monster.hp = int(step[1])
			_fight_until = -1
		"sound_music":
			var music: Music = _main._client3d.music
			match str(step[1]):
				"phrase":
					music.phrase_on = true
					music._phrase_left = 60.0
				"calm":
					_monster.stunned_until_tick = 1 << 30
					_monster.alert = Monster.Alert.IDLE
				"dungeon":
					_main._client3d._terrain["buildings"] = []
					_main._client3d._terrain["zone"] = "dungeon"
				"temple":
					# A temple's walls round where the player stands (the clip's map has none).
					_main._client3d._terrain["buildings"] = [{"slot": "building.temple", "rect": Rect2i(_player.tile - Vector2i(1, 1), Vector2i(3, 3))}]
				_:
					music._last_sting = -INF  # The clip shows each, whatever played last.
					music.sting(str(step[1]))
		"sound_weather":
			# Hurried for the clip: the override backdated, so it is in full
			# at once (in play a turn takes minutes).
			Weather.set_override("all", str(step[1]), 30.0)
			for region: String in Weather.overrides:
				Weather.overrides[region]["from"] = World.steps - 1000000
		"sound_blows":
			# A blow on the imp every SLAM_TICKS ticks for step[1] ticks, from no one.
			if _repeat_until < 0:
				_repeat_until = tick + int(step[1])
			if tick < _repeat_until:
				if tick % SLAM_TICKS == 0 and is_instance_valid(_monster):
					World.damage(_monster, 1, null, &"attack")
				return
			_repeat_until = -1
		"sound_fight":
			if is_instance_valid(_monster) and _monster.hp > 0:
				if _fight_until < 0:
					_fight_until = tick + int(step[1])
				if tick < _fight_until:
					if World.distance(_player.tile, _monster.tile) > 1:
						_walk(_beside_monster())
					else:
						World.order_attack(_player, _monster)
					return
			_fight_until = -1  # The next fight step times itself.
		"work_door":
			if tick < _player.next_move_tick:
				return
			World.command(_player, "door", {"edge": step[1]})
		"speak":
			World.command(_player, "say", {"text": str(step[1])})
		"raid":
			var town: Vector2i = step[1][2]
			World.raids.town_cell = func(_town: String, _area: String) -> Vector2i: return town
			World.raids.on_town = func(_town: String, cell: Vector2i) -> bool: return World.distance(cell, town) <= 1
			World.raids.arrive = func(at: String, group: Dictionary) -> Dictionary:
				print("[clip] tick %d: the raid reaches %s with %.1f" % [World.tick, at, group["strength"]])
				return {"repelled": false, "took": {"items": []}, "captives": []}
			World.raids.raid_beaten.connect(func(id: String, _area: String, cell: Vector2i) -> void:
				print("[clip] tick %d: %s beaten at %s" % [World.tick, id, cell]))
			World.raids.enter(step[1][0], World.zone.name, step[1][1])
		"brawl":
			if _fight_until < 0:
				_fight_until = tick + int(step[1])
			if tick < _fight_until:
				var foe := _nearest_standing()
				if foe != null:
					if World.distance(_player.tile, foe.tile) > 1:
						_walk(foe.tile)
					else:
						World.order_attack(_player, foe)
				return
			_fight_until = -1
		"steady":
			# One body's turn (_steady_reel): told "steady" as the server cries it, struck, let up.
			var body: Monster = null
			for entity in World.monsters():
				if str(entity.spawn_spec.get("kind", "")) == step[1]:
					body = entity
			if body == null:
				push_warning("clip: no %s" % step[1])
			else:
				_monster = body  # The camera on it.
				var turn := tick - _turn_from if _turn_from >= 0 else 0
				if _turn_from < 0:
					_turn_from = tick
				var view: Node = _main._client3d
				var puppet: Node3D = view._puppets.get(body.get_instance_id())
				if turn == STEADY_TOLD:
					view._on_cried(&"steady", body.get_instance_id())
				elif turn in STEADY_BLOWS and puppet != null:
					view._flinch(puppet)
				elif turn == STEADY_OVER_AT:
					view._on_cried(&"steady_over", body.get_instance_id())
				if turn < STEADY_TURN:
					return
			_turn_from = -1
		"bout":
			# As "brawl", through the player's own attack order (a left click
			# on the foe), but over when either side is down.
			if _fight_until < 0:
				_fight_until = tick + int(step[1])
			var foe := _nearest_standing()
			if tick < _fight_until and foe != null and _player.spawned and _player.hp > 0 and not World.is_downed(_player):
				if _player.action_target != foe:
					World.command_attack(_player, foe)
				return
			_caption.text = "%s fell at %.1f s." % ["The " + _foe if foe == null else "You", float(tick) / World.TICK_RATE]
			print("[clip] bout over at tick %d: %s" % [tick, "foe fell" if foe == null else "player down or time"])
			_fight_until = -1
		"draugr_fight":
			if not _draugr_step(tick):
				return
		"boar_fight":
			if not _boar_step(tick):
				return
		"cat_fight":
			if not _cat_step(tick):
				return
		"grey_fight":
			if not _grey_step():
				return
		"shield_cuts":
			if not _shield_step(tick):
				return
		"folk":
			if not _folk_step(tick):
				return
		"walk":
			if not _walk(_beside_monster() if step[1] is String else step[1]):
				return
		"lure":
			var after := _monster.alert == Monster.Alert.FIGHTING or _monster.alert == Monster.Alert.HUNTING
			_lured = _lured or after
			if not (_lured and not after):
				if World.distance(_player.tile, _monster.tile) <= int(step[1][1]):
					_walk(step[1][0])
				return
	_at += 1
	_wait_until = -1


## A step toward [param to] when the player may move; true once there.
func _walk(to: Vector2i) -> bool:
	if scenario == "walkreel":
		# As a player walks (physics, 11-11: World.free_input queued on the server past FreeNet.Own
		# drew a per-tick surge no player sees): one click on the cell, Main's own route and drive.
		if _player.tile == to and _player.free_pos.distance_to(Vector2(to)) < 0.08:
			_walk_clicked = NO_CELL
			return true
		if _walk_clicked != to:
			_walk_clicked = to
			_main._move_click(_player, to, false)
		return false
	if _player.tile == to:
		return true
	if World.tick >= _player.next_move_tick:
		var path := World.find_path(_player.tile, to, false, null, 400)
		if not path.is_empty():
			World.try_move(_player, path[0] - _player.tile)
	return false


## A free cell beside the monster, on the player's side.
func _beside_monster() -> Vector2i:
	var best := _monster.tile
	for direction: Vector2i in World.DIRECTIONS:
		var cell := _monster.tile + direction
		if (World.is_free(cell) or cell == _player.tile) and World.can_melee(cell, _monster.tile) \
				and (best == _monster.tile or World.distance(cell, _player.tile) < World.distance(best, _player.tile)):
			best = cell
	return best


func _chest() -> Chest:
	for entity in World.get_entities():
		if entity is Chest:
			return entity
	return null


## The nearest monster not running, or null.
func _nearest_standing() -> Monster:
	var best: Monster = null
	for entity in World.monsters():
		var monster := entity as Monster
		if monster.alert != Monster.Alert.FLEEING and (best == null
				or World.distance(_player.tile, monster.tile) < World.distance(_player.tile, best.tile)):
			best = monster
	return best


func _log(tick: int) -> void:
	if scenario == "folk":
		if tick % 30 == 0:
			print("[clip] tick %d: player %s; folk %s" % [tick, _player.tile, _folk.map(func(b: Resident) -> String:
				return "%s at %s %s" % [b.tile, b.facing, b.activity] if is_instance_valid(b) else "gone")])
		return
	if scenario in ["pack", "raid", "wild", "boar"]:
		var each: Array[String] = []
		for entity in World.monsters():
			var monster := entity as Monster
			each.append("%s %s at %s hp %d %s" % [monster.name, Monster.Temper.keys()[monster.temper], monster.tile, monster.hp,
				Monster.Alert.keys()[monster.alert]])
		print("[clip] tick %d: player %s; %s" % [tick, _player.tile, "; ".join(each)])
		return
	if scenario == "sound_music" and tick % 10 == 0 and _main._client3d != null:
		var music: Music = _main._client3d.music
		var layers: Array[String] = []
		for layer: String in music.levels:
			if music.levels[layer] >= 0.05:
				layers.append("%s %.2f" % [layer, music.levels[layer]])
		print("[clip] tick %d: hour %.1f, tension %.2f, phrase %s; layers %s; ambience duck %.1f dB; imp %s" % [tick,
			DayNight.hour(DayNight.now()), music.tension, music.phrase_on, ", ".join(layers), _main._client3d.ambience.duck_db,
			Monster.Alert.keys()[_monster.alert] if is_instance_valid(_monster) else "gone"])
	if scenario in ["sounds", "sound_hearing", "sound_reel", "sound_ambience", "sound_combat", "sound_world"]:
		var sfx: Sfx = _main._client3d.sfx if _main._client3d != null else null
		if sfx != null:
			for entry: Array in sfx.played.slice(_sounds_logged):
				print("[clip] tick %d: played %s (%s) on %s, heard from %s" % [tick, entry[0], str(entry[1]).get_file() if entry[1] != "" else "placeholder", entry[2], sfx.listener])
			_sounds_logged = sfx.played.size()
			if scenario == "sound_ambience" and tick % 10 == 0:
				var beds: Array[String] = []
				for bed: String in _main._client3d.ambience.levels:
					if _main._client3d.ambience.levels[bed] >= 0.05:
						beds.append("%s %.2f" % [bed, _main._client3d.ambience.levels[bed]])
				var torch: AudioStreamPlayer3D = _main._client3d.ambience._torch
				print("[clip] tick %d: hour %.1f, weather %s; beds %s; torch %s" % [tick, DayNight.hour(DayNight.now()),
					World.fields.weather.get("kind", "?"), ", ".join(beds),
					"%.1f dB" % torch.volume_db if torch != null and torch.playing else "off"])
			for slot: String in sfx.unheard.slice(_unheard_logged):
				print("[clip] tick %d: not heard %s (from %s)" % [tick, slot, sfx.listener])
			_unheard_logged = sfx.unheard.size()
		if tick % 30 == 0:
			print("[clip] tick %d: player %s hp %d; %s" % [tick, _player.tile, _player.hp,
				"%s at %s hp %d %s" % [_monster.name, _monster.tile, _monster.hp, Monster.Alert.keys()[_monster.alert]] if is_instance_valid(_monster) else "monster gone"])
		return
	if scenario == "items_use":
		var door: Door = World.get_doors()[0]
		print("[clip] tick %d: player %s slots %s gold %d key %s; door %s; %s at %s %s, heard %s" % [tick, _player.tile, _player.slots,
			World.gold_of(_player.get("player_id")), World.has_key(_player, door.lock), "open" if door.open else "shut",
			_monster.name, _monster.tile, Monster.Alert.keys()[_monster.alert],
			_monster.senses.heard.back()["kind"] if not _monster.senses.heard.is_empty() else "-"])
		return
	if scenario == "items_buffs":
		print("[clip] tick %d: player slots %s mass %.1f buffs %s" % [tick, _player.slots, _player.mass, _player.buffs])
		return
	if scenario == "items_icons":
		var shown: Array[String] = []
		for i in _player.slots.size():
			shown.append("%s%s" % [_main.pack_panel.shown_in(true, i), "*" if _main.pack_panel.icon_in(true, i) != null else ""])
		print("[clip] tick %d: pack %s (* an icon)" % [tick, shown])
		return
	if scenario in ["items_axe", "items_spear"]:
		var them := []
		for entity in World.monsters():
			them.append("%s at %s hp %d %s%s" % [entity.name, entity.tile, entity.hp, Monster.Alert.keys()[entity.alert], " DOWN" if World.is_down(entity) else ""])
		print("[clip] tick %d: player %s hp %d; %s" % [tick, _player.tile, _player.hp, ", ".join(them)])
		return
	if scenario == "items_arrows":
		print("[clip] tick %d: player %s raised %s; notes %s; imp %s" % [tick, _player.tile, _player.raised, _player.slot_notes,
			"%s hp %d %s" % [_monster.tile, _monster.hp, _monster.ailments] if is_instance_valid(_monster) else "gone"])
		return
	if scenario == "items_curse":
		var uid := _player.slot_items[Player.RIGHT_HAND] if _player.slot_items.size() > Player.RIGHT_HAND else 0
		print("[clip] tick %d: player %s; names %s; kept from %s; ill %.2f" % [tick, _player.tile, _player.slot_notes,
			World.items.kept_from(uid), World.ill_of(_player)])
		return
	if scenario == "items_names":
		var uid := _player.slot_items[Player.RIGHT_HAND] if _player.slot_items.size() > Player.RIGHT_HAND else 0
		var rows: Array = World.items.history(uid).get("carriers", [])
		print("[clip] tick %d: player %s; deeds %s; names %s; imp %s" % [tick, _player.tile, rows[0]["deeds"] if not rows.is_empty() else {},
			_player.slot_notes, "%s hp %d" % [_monster.tile, _monster.hp] if is_instance_valid(_monster) else "gone"])
		return
	if scenario == "items_pickup":
		var hands := "gone"
		if is_instance_valid(_monster):
			hands = "%s at %s mass %.1f hands %s" % [_monster.name, _monster.tile, _monster.mass, _monster.slots]
		print("[clip] tick %d: player %s hands %s; ground %s; %s" % [tick, _player.tile, [_player.slots[Player.RIGHT_HAND], _player.slots[Player.LEFT_HAND]],
			World.zone.ground.keys(), hands])
		return
	if scenario in ["items_block", "items_bash", "items_windup"]:
		var them := []
		for entity in World.monsters():
			them.append("%s at %s hp %d raised %s%s%s" % [entity.name, entity.tile, entity.hp, entity.raised,
				" stunned" if World.is_stunned(entity) else "", " guarding" if not World.guarding(entity, _player).is_empty() else ""])
		print("[clip] tick %d: player %s hp %d stamina %d raised %s%s%s; %s" % [tick, _player.tile, _player.hp, _player.stamina,
			_player.raised, " stunned" if World.is_stunned(_player) else "", " winding" if not World.winding(_player).is_empty() else "",
			", ".join(them)])
		return
	if scenario in ["melee_audit", "drawbacks", "boarking", "boarback", "boarcircle", "hillcat", "oldgrey"]:
		var side := func(entity: GridEntity) -> String:
			return "%s at %s hp %d/%d st %d/%d%s%s%s%s" % [entity.name, entity.tile, entity.hp, entity.max_hp, entity.stamina,
				entity.max_stamina, " stunned" if World.is_stunned(entity) else "", " down" if World.is_down(entity) else "",
				" winding" if not World.winding(entity).is_empty() else "", " raised " + entity.raised if entity.raised != "" else ""]
		var them := []
		for entity in World.monsters():
			them.append(side.call(entity))
		var drawn := ""
		var puppet: Node3D = _main._client3d._puppets.get(_monster.get_instance_id()) if _main._client3d != null and is_instance_valid(_monster) else null
		if puppet != null and puppet.has_meta("creature_view"):
			var view := puppet.get_meta("creature_view") as CreatureView
			drawn = " drawn %s/%s" % [view.rig.base_clip(), view.rig.playing()] if view.rig != null else ""
		print("[clip] tick %d: %s; %s%s" % [tick, side.call(_player), ", ".join(them), drawn])
		return
	if scenario.begins_with("draugr") and _monster is Draugr:
		var draugr := _monster as Draugr
		var showing: Array = World.telegraphs().values().map(func(data: Dictionary) -> String: return str(data["kind"]))
		print("[clip] tick %d: part %d; player %s hp %d/%d st %d; draugr %s hp %d/%d st %d%s%s axe %s %s; telegraphs %s" % [tick, _part,
			_player.tile, _player.hp, _player.max_hp, _player.stamina, draugr.tile, draugr.hp, draugr.max_hp, draugr.stamina,
			" winded" if World.is_winded(draugr) else "", " backing off" if draugr.backing_off else "",
			World.axe_state(draugr)["where"], World.axe_state(draugr)["cell"], showing])
		return
	if scenario in ["items_bow", "items_blows"]:
		var game := []
		for entity in World.monsters():
			game.append("%s at %s hp %d %s" % [entity.name, entity.tile, entity.hp, Monster.Alert.keys()[entity.alert]])
		print("[clip] tick %d: player %s %s %.2f; %s" % [tick, _player.tile, _player.raised, World.draw_of(_player), ", ".join(game)])
		return
	if scenario == "items_loot":
		var lying := []
		for cell: Vector2i in World.zone.ground:
			lying.append([cell, World.ground_at(cell)])
		print("[clip] tick %d: player %s; %s; ground %s" % [tick, _player.tile,
			"%s at %s carries %s" % [_monster.name, _monster.tile, _monster.slots] if is_instance_valid(_monster) else "the brute fallen", lying])
		return
	if scenario == "items":
		print("[clip] tick %d: player %s mass %.1f hands %s; ground %s (%d piles, %d drawn); %s hp %d%s" % [tick, _player.tile, _player.mass,
			[_player.slots[Player.RIGHT_HAND], _player.slots[Player.LEFT_HAND]], World.zone.ground.keys(), World.zone.piles.size(),
			_main._client3d._pile_nodes.size() if _main._client3d != null else -1, _monster.name + " at %s" % _monster.tile,
			_monster.hp, " stunned" if World.is_stunned(_monster) else ""])
		return
	var heard := "" if _monster.senses.heard.is_empty() else "%s at %s (tick %d)" % [
		_monster.senses.heard.back()["kind"], _monster.senses.heard.back()["at"], _monster.senses.heard.back()["tick"]]
	print("[clip] tick %d: player %s lantern %s; %s at %s facing %s, %s, target %s, heard %s" % [tick, _player.tile,
		"lit" if _player.emit_light > 0.0 else "covered", _monster.name, _monster.tile, _monster.facing,
		Monster.Alert.keys()[_monster.alert], _monster.target.name if _monster.target != null else "none", heard])
