class_name GridEntity
extends Node2D
## Base class for everything that occupies a tile.
##
## Sim state (tile, hp, facing, cooldowns, orders) is written only by World,
## or by _sim_tick(), which World calls from inside the server-gated tick.
## Node2D.position is a render-only value derived from that state in
## _process(); nothing else may write it. See docs/design.md.
##
## On a client the entity is a mirror: tile, hp and facing arrive through the
## MultiplayerSynchronizer built in _init(), nothing here runs the sim, and
## the setters below only drive visuals and World's rebuilt occupancy.

# All three are emitted by World (on clients, relayed by the _net_* RPCs).
@warning_ignore("unused_signal")
signal damaged(amount: int)
## Shoved by a push; [param tiles] may be 0 if it was stopped at once.
signal pushed(tiles: int)
## Stopped with force left over, or hit by something that was;
## [param against] is what it hit: &"stone", &"wood", &"body", or &"".
signal impacted(amount: int, against: StringName)
## Lost [param amount] hp to [param cause] (&"attack", &"shot", &"impact", &"fire").
## On every peer (relayed to clients), for the views' sounds and bars.
signal struck(amount: int, cause: StringName)
## An attack or a swing at air went [param direction]: views lunge.
signal swung(direction: Vector2i)
## A shot (World.shoot) flew from here to [param to], the point it stopped
## at in cell units (a cell's centre at Vector2(cell); decision 583),
## stopped by [param struck]: &"body", &"wood", &"stone", or &"ground"
## (its range spent: it comes down past the point). Views draw the arrow.
## On every peer.
signal shot(to: Vector2, struck: StringName)
## Its bow lobbed an arrow (World.try_lob, decision 677; 677 amended (2),
## a volley): aimed at [param to], a circle [param radius] cells about it,
## and [param falls] (points in cell units) come down one a tick from
## [param ticks] on. On every peer.
signal lobbed(to: Vector2i, ticks: int, radius: float, falls: PackedVector2Array)
## A thing it held (Items id [param item_id]) was thrown down a line
## (World.hurl, decision 606) and came down at [param to]: views draw its
## flight with the thing's art. On every peer.
signal hurled(item_id: String, to: Vector2i)
## A blow or a shot was taken on its guard, or [param broken] it
## (World._meet_guard): views knock and stagger. On every peer.
signal guarded(broken: bool)
## A blow is wound up toward [param direction], to be struck in
## [param ticks]; 0 ticks, a wind-up given up (decision 392: a heavy
## weapon's, World.try_wind_up; a brute's, Monster's HEAVY tactic). Views
## wind up, or stop. On every peer.
signal winding(direction: Vector2i, ticks: int)
## Stunned for [param ticks], for [param cause] (379 amended): &"guarded"
## (thrown back off a raised shield, 340 amended), &"bash" (a bash's
## stagger), &"broken" (its guard broken), &"" for any other. stun_cause is
## set first. On every peer.
signal stunned(ticks: int, cause: StringName)
## Shield-bashed by the body at [param by], driven toward [param direction]
## (Vector2i.ZERO: it did not move; World._bash_lands, 379 amended). On every peer.
signal bashed(direction: Vector2i, by: NodePath)

# Not called "Material"/"material": CanvasItem already owns that name.
## FLESH is a creature (hazards hurt it). WOOD takes impact and breaks at 0 hp.
## STONE and METAL never break.
enum BodyMaterial { FLESH, WOOD, STONE, METAL }
enum Order { NONE, ATTACK, SHOVE, SWING, SIGNATURE }

## The only state sent over the network, besides World's tick.
const REPLICATED: Array[String] = ["tile", "hp", "facing", "stamina", "protected", "winded"]
## A mirror's slide that starts late (its turn came after the one before
## ended, or a burst arrived) is drawn up to this many times faster until
## it is back on time (_catch_up, decision 350).
const CATCH_UP_SPEED := 2.0
const HOP_HEIGHT := 6.0
## A body tossed overhead arcs this high instead, and for longer.
const LOFT_HEIGHT := 20.0
## Stamina shown on the body: the sprite's height at 0 stamina...
const TIRED_HEIGHT := 0.7
## ...and a slow bob once stamina is below this fraction.
const WINDED_BELOW := 0.25
const BOB_HEIGHT := 1.5
const BOB_HZ := 0.7
## A stunned body reels: sprite rotation swings this far, this fast.
const REEL_ANGLE := 0.35
const REEL_HZ := 2.5
const PIP_REACH := 4.0
## How fast the shown facing turns toward where it should point: about
## 100 ms to come round (an exponential ease at this rate per second).
const TURN_RATE := 30.0
## 655 amended (2) (the coordinator's facing ease, from Jeff's "walking
## around looks like skipping": Wren's drawn facing turned 18.9 degrees step
## to step at the median, 54.5 at p90, on 8-way paths of straight and
## diagonal steps): a body walking by its cells faces the way LOOK_AHEAD cells
## on along its slides, turning less than WALK_TURN_WIDE at WALK_TURN_RATE
## (a quarter second's ease), wider at TURN_RATE; between two slides, for
## GAP_KEEP_TICKS, it keeps the walk's facing unless its own (the server's)
## turned more than GAP_KEEP_ANGLE from it (stopped to face someone). A
## tell, a wind-up or a blow faces its line at once (face_told), for
## SWUNG_FACE_TICKS after a blow.
const LOOK_AHEAD := 1.5
const WALK_TURN_RATE := 4.0
const WALK_TURN_WIDE := PI / 6.0  # 30 degrees: a corner's look ahead outruns it within a step.
const GAP_KEEP_TICKS := 2.5
const GAP_KEEP_ANGLE := 0.87  # 50 degrees: more than an 8-way step's 45.
const SWUNG_FACE_TICKS := 3.0
## 350 amended (1) (the coordinator, from animation's host walkreel and
## companions' trace: Wren at her 2.5-tick pace, every second step due on a
## half tick, World.try_move taking it on the next whole tick and dating its
## slide back to the half; a host drew its own bodies at now, so the slide
## before ended, she stood half a tick, then jumped 0.3 to 0.47 m): a host
## draws its grid bodies on a clock this far behind now, the largest
## back-date a fractional pace gives, so the next slide is always in hand.
## Drawing only: the sim, its telegraphs and blows, and the host's own free
## body are on now as before. A joined client draws display_delay_ticks
## (1.5) behind.
const HOST_DRAW_DELAY_TICKS := 1.0
## How many slides may wait their turn on a host (a rush a cell a tick).
const HOST_NEXT_MAX := 8
## A corner rounded as the body walks (decision 655): the bend round a
## cell's centre reaches this far along the step before it and the step
## after (half a step: midpoint to midpoint), and only this far in a
## narrow way (a cell with a wall beside it, a 1-cell door edge), so the
## body keeps nearer the cell it is on.
const BEND_REACH := 0.5
const BEND_REACH_NARROW := 0.25
## The share of a mirror's last slide eased to a stop (_settling).
const SETTLE_TAIL := 0.4
## No tile known: the step before or after the one shown (655).
const UNKNOWN_TILE := Vector2i(-99999, -99999)
## A push not yet drawn this many ticks after it came is taken as over.
const PUSH_SHOWN_TICKS := 14.0
## A refused or corrected step eases to a stop over this many ticks.
const STOP_EASE_TICKS := 2.0
## 655 amended (3) (the coordinator's task 4, from Jeff's 11-17 "companion trails you still in a zig
## zag"): a body with a keeper (a companion) walking by its cells behind him is drawn on the path he was
## drawn along, not on its own cell steps: under a slant of his, her steps (a staircase of straight and
## diagonal ones) are drawn on his line, and she faces along it. The last RIDE_KEPT cells of his drawn
## path are kept, a point each RIDE_SAMPLE of a cell. She rides while she steps, her slide does not ease
## to a stop, and that path's nearest point is within RIDE_NEAR of where her own slides put her and at
## least RIDE_BEHIND behind his newest point; once riding she keeps it while that point is within
## RIDE_KEEP (her own cells can lie a cell's diagonal off his: he stepped (192,197), she (192,198) and
## (193,198)) and across a gap between her slides of up to RIDE_GAP_SECONDS (joined, 0.22 s on the slant); riding, her place along his
## path only goes on, by no more a frame than twice her own slides' move and RIDE_ON_SLACK (the nearest
## point otherwise leapt back to an earlier stretch of his, 0.7 of a cell in a frame). She is never
## drawn more than RIDE_MOST from where her own slides put her, and blends on and off over RIDE_BLEND_SECONDS. Her gait still reads her slide's pace
## (step_pace). A ride starts only once she is behind him (not ahead of his newest point along his last
## way) and her slide heads his way (within RIDE_HEADS of his path where it is nearest her): set off from in
## front of him, she was drawn onto the path he came by while her server stepped her back through him as
## he passed (the joined diagonal, 4 swings against her cells' 1). Her ends: once his path has not grown
## for RIDE_STILL_SECONDS he stands, and her ride ends as her queued slides do, so she is drawn onto her
## cell as her own slides land her there (at his stop on a slant she stood 250 to 290 ms short of it in a
## moving clip, then eased across). Her place off her own slides changes a frame by at most
## RIDE_OFFSET_PACE of her pace (RIDE_ACROSS_PACE at least), over at most RIDE_BLEND_FRAME of a frame (a
## ride's start or end popped her 0.27 to 0.38 of a cell in a frame, and a 491 ms frame slid her sideways),
## and while the RIDE_MOST hold binds her place along his way never goes back (a cell step off his line
## dragged her back with it). Drawing only, on any view that draws her (her keeper's, another player's, a host's):
## never a server's.
const RIDE_KEPT := 6.0
const RIDE_SAMPLE := 0.1
const RIDE_NEAR := 0.6
const RIDE_KEEP := 1.0
const RIDE_GAP_SECONDS := 0.3
## How much farther than twice her own slides' move a frame her place along his path may go on.
const RIDE_ON_SLACK := 0.02
const RIDE_MOST := 0.75
const RIDE_BEHIND := 0.5
## The least cosine between her slide and his path where a ride may start (60 degrees).
const RIDE_HEADS := 0.5
const RIDE_BLEND_SECONDS := 0.3
## A frame's share of the blend is taken from at most this much of it: a long frame's (a hitch, 491 ms)
## blend would leap her sideways.
const RIDE_BLEND_FRAME := 1.0 / 30.0
## He stands once his drawn path has not grown this long; her ride then ends as her slides do.
const RIDE_STILL_SECONDS := 0.1
## The least pace (cells a second) she is drawn across onto her cell at once her slides have ended.
const RIDE_ACROSS_PACE := 2.0
## How fast, against her own pace, her ride's offset from her own slides may change a frame.
const RIDE_OFFSET_PACE := 1.0
## A keeper not found is looked for again after this long (the roster is read once).
const RIDE_FIND_MSEC := 500
## His path takes this much of a jump as a new path (a link, a respawn): RIDE_KEPT's points are dropped.
const RIDE_JUMP := 2.0
## 655 amended (5) (the coordinator's TASK 101 (1), "she walks his line a little behind and to one side"): riding,
## she is drawn on a lane SIDE_WIDTH to one side of his drawn path, not on it. Her side is picked as her ride
## starts: the side her drawn place already lies on when it is SIDE_PICK or more off his path, else his left
## (SIDE_LEFT); it is kept the whole ride and never swapped while out (a swap is a sideways swing). Her side
## folds back onto his line (eased at SIDE_PACE) while it is shut where she is or anywhere SIDE_AHEAD on along
## his path (_side_shut: not floor, water, across a wall or door edge from his line, or a body or prop standing
## there: a lane, a doorway, a bridge's deck, the gap between two stalls), and comes out again once open; it
## goes out on the other side only once hers has been shut SIDE_SWAP of his walk with the other open, and only
## from his line. RIDE_MOST holds her within that of her own slides plus her side. Width from the joined
## clips: with the lens along his walk she overlapped him on screen in 52% of his walking frames, at 0.45 10%,
## at 0.6 7%; slanting (yaw 0), 14%, 17% and 7%. Drawing only, as the ride: her cells are his footsteps.
const SIDE_WIDTH := 0.6
const SIDE_PICK := 0.2
## +1: his left (the side Vector2(way.y, -way.x) of his way on the grid, y south).
const SIDE_LEFT := 1
const SIDE_AHEAD := 1.5
## Her side's shut stretch, cells of his walk, before she may go out on the other side: over what one cell shuts
## (SIDE_AHEAD, the half cell behind her and the cell itself: 3), so one body or post beside his way never swaps her.
const SIDE_SWAP := 4.0
## Cells a second her side eases out or back (SIDE_WIDTH in 0.3 s).
const SIDE_PACE := 2.0
## His path is looked along SIDE_AHEAD at this step for a shut side.
const SIDE_LOOK_STEP := 0.5
const IMPACT_FLASH := Color(4.0, 4.0, 4.0)
const HURT_TINT := Color(1.0, 0.3, 0.3)

@export var start_tile := Vector2i.ZERO
@export var mass := 10.0
## Server: its mass with nothing carried; mass is this plus what its slots
## weigh (World._carried_changed). -1 until it first carries anything.
var base_mass := -1.0
## Bandaging (World.try_bandage): 0 none, 1 being bandaged, 2 mending.
## A player's and a companion's replicate, for the views.
var mending := 0
## Buffs (World.try_use, a thing with effects consumed): kind ("mass",
## "aura", "wits", "speed": Items.BUFF_KINDS) -> [amount, the tick it fades]. Only
## ever above baseline. Reassigned whole on every change, so a player's
## and a companion's replicate, for the HUD.
var buffs := {}
## The right button's off hand (World.try_stance, decision 329): "" none,
## "block" a guard raised, "draw" a bow drawn. A player's and a monster's
## replicate, for the views and the HUD (decision 455).
var raised := ""
## The tick it was raised (World.tick): how long a bow has been drawn.
var raised_tick := 0
## Its raised "draw" aimed at the sky (decision 677: the lob, the right
## button with a bow): World.try_lob looses it, not try_loose.
var lobbing := false
## Server: until this tick a broken guard cannot be raised again
## (World._meet_guard, decision 340).
var guard_broken_until := 0
## The tick its bow may be drawn again after a loose at the snap's step, 0 (decision 928: the verb's loose_recover; an aimed loose sets none); the server's alone.
var bow_ready_tick := 0
## A loose let go in the nock, held (decision 928, its verb's hold_from): the angle it was sent with,
## loosed the tick the draw counts (World._tend_held_looses); NAN for none. The server's alone.
var loose_held := NAN
## A flat draw asked while a held loose waits or the bow's loose_recover runs (928: Shift kept down, the
## client draws again at once); World._tend_held_looses sets it once the shot has flown and the bow allows.
## A let-down (stance "") clears it. The server's alone.
var draw_queued := false
## A lob let go before its first step, held (677 amended (4), the flat loose's 928 rule): the cell it
## was aimed at, lobbed the tick its first step counts (World._tend_held_looses); World.NO_CELL for
## none. The server's alone.
var lob_held := Vector2i(-99999, -99999)
## The other kind's whole tap asked while a shot is held, or a lob asked in loose_recover (677 amended
## (4)): {"lob": bool, "let": bool, "angle": float, "cell": Vector2i}, replayed once the held shot has
## gone and the string hand is back (World._tend_held_looses): drawn, and if "let" (its release in)
## held at what it was let go at. {} for none; one at a time. The server's alone.
var shot_queued := {}
## Server: a shield bash (World.try_bash, decision 379) is ready again at
## this tick, and until bash_moment_until its raised shield is down for the
## bash's moment (World.guarding finds no guard).
var next_bash_tick := 0
var bash_moment_until := 0
## Server: a heavy weapon's blow being wound up (World.try_wind_up, decision
## 392): {target, lands, direction, from}; {} for none.
var wind_up := {}
## Knocked down until this tick (World.knock_down, decision 343): lying,
## it cannot act and is easily pushed. A creature's replicates, for the
## views.
var down_until := 0
## The tick its last knock-down (or stagger) began, -1 for none (World.knock_down's
## grace, 343 amended (2)). Server only, not replicated.
var downed_at := -1
## Teetering on a rim (World, decision 783): the way the drop lies from its
## cell, ZERO standing firm. A creature's replicates, for the views' wobble.
var teeter := Vector2i.ZERO
## The tick its teeter ends and it finds its feet. Server only.
var teeter_until := 0
## Downed until this tick (World.lay_downed, decision 544): a blessed body
## beaten to 0 hp lies at 1, brought back by a channel or dead after. And a
## channeler's: the name of the body it is bringing back ("" none) and the
## tick it will be done. A player's and a companion's replicate, for the
## views.
var downed_until := 0
var channel_of := ""
var channel_until := 0
## A bandager's (World.try_bandage; the bandage kneel): the name of the body
## it is bandaging (its own for itself), "" when not. A player's and a
## companion's replicate, for the views (its kneel, sound's ruffle).
var tending := ""
## An angler's cast (World.try_fish; 805 amended (3)): {} when not fishing,
## else {"state": "cast", "wait", "bite", "landed" or "missed", "at": the
## water cell the float sits on}. A player's and a companion's replicate,
## for the views (the float, the bite's splash, the poses).
var fishing := {}
## Server: its last step's velocity in cells a tick (World.try_move), for
## the momentum it carries into a blow (World.body_velocity, decision 592).
var step_velocity := Vector2.ZERO
## Server: the tick (maybe fractional) that step ends.
var step_until := -100000.0
## Server: the tick it last took a step (World.try_move), or moved at all
## as a free body (688): a spear is braced standing still (World.braced,
## decision 344).
var last_step_tick := -100000
## Server: ticks between its last two steps into a cell (World._stepped_off;
## decision 764: a stalk's slow steps go unheeded by game), large before any.
var step_gap := 1000000
var _cell_step_tick := -1000000
## The body's centre in cell units, Vector2(tile) the cell's centre
## (decision 688): a free body's own (a player's, World._free_glide),
## anyone else's its cell's centre. Any change of tile but a free body's
## own claim puts it there (_world_set_tile): a push, a lunge snaps it.
var free_pos := Vector2.ZERO
## A free body's velocity in cells a tick (688); zero standing.
var free_way := Vector2.ZERO
## A free body takes no intent before this tick (World.halt, 688).
var free_halt_until := 0
## A free body's slide from a push (688 amended (2)): the centres its trace
## went through, decided when it was pushed (its cell taken then), shown
## from free_kick_at over free_kick_ticks, slowing; empty when none.
var free_kick_path := PackedVector2Array()
var free_kick_at := 0
var free_kick_ticks := 0
## Set while World claims a free body's cell from its centre, which keeps
## its free_pos where it is (688).
var _free_claiming := false
## Server: the tick it was last hurt (World.damage); out of combat after a while.
var hurt_tick := -100000
@export var body_material := BodyMaterial.FLESH
## Can be shoved along by something walking into it. Force pushes ignore this.
@export var pushable := false
@export var blocks_sight := false
## Whether it holds its cell (573 amended (4)): false, it is in the zone's
## entities but in nobody's way and touched by nothing (World.vacate; the
## draugr gone at rest); World.hold_cell takes one again. Each side sets it
## (the draugr from his replicated gone), so a client's occupancy skips it.
var holds_cell := true
## The zone (World.zones) this entity is in; its spawn spec says, and
## World.spawn makes sure. "" on a client, which has one.
var zone := ""
## Its synchronizer, whose visibility filter keeps it to its zone's clients.
var sync: MultiplayerSynchronizer
## Light and heat this body gives off where it stands (Fields): a carried
## lantern, a burning thing.
@export var emit_light := 0.0
## Heat it gives off; above 0 it is one of heat_carriers (178 amended).
@export var emit_heat := 0.0:
	set(value):
		emit_heat = value
		if value > 0.0:
			heat_carriers[self] = true
		else:
			heat_carriers.erase(self)
## Every body whose emit_heat is above 0, {body: true} (178 amended): what
## Fields.any_carried_heat goes through instead of every entity in the zone,
## a walk of thousands a tick for heat nothing carries. Every zone's, and on
## a host the mirrors' too: its readers check the body is in their world. A
## body leaves it when its heat goes to 0 or it is freed.
static var heat_carriers: Dictionary = {}
## Its magic aura (789): 0 to 1, to the hundredth, 0 with no charm in its
## charm slot (Items.CHARM). The final value, its multiplier folded in
## (phase 1: (1 + the worn charm's charge) / World.AURA_MOST); environment
## draws its glow from it. Replicated by Player and Companion; written only
## by World (_show_aura).
var aura := 0.0
## The aura's light at full (789): a lantern gives 0.9.
const AURA_LIGHT := 0.6


## The light this body gives off (Fields, Senses): its lantern, or its
## aura's glow (789), whichever is brighter.
func light_given() -> float:
	return maxf(emit_light, aura * AURA_LIGHT)
## Ticks one step takes, maybe fractional; also the cooldown before the
## next step.
@export var move_ticks := 2.0
## 0 means indestructible.
@export var max_hp := 0
@export var attack_damage := 0
## Drives push force (see World.push_force). 0 means it cannot push at all.
@export var strength := 0
## 0 means no stamina: never tires, never counts as exhausted.
@export var max_stamina := 0
## Cooldown shared by attack and shove.
@export var attack_ticks := 10
## Sprite colour override; alpha 0 means keep the scene's colour.
@export var tint := Color(0, 0, 0, 0)
## Name shown above the sprite; "" for none. Static, set at spawn on every peer.
@export var label := ""

## Assigned by World at spawn, ascending. Decides resolution order. Server only.
var id := 0
## Peer whose input may order this entity; 0 for none. Same on every peer.
var owner_peer := 0
## A companion: the peer whose player it belongs to; 0 for anything else.
## Set from the spawn spec, and on a rejoin (a new peer) by Main; a
## companion replicates it, so a client always knows its own.
var keeper_peer := 0
## The MultiplayerSpawner spec this entity was built from, kept so a server
## snapshot can rebuild it. Set by Main on every peer.
var spawn_spec: Dictionary = {}
var tile := Vector2i.ZERO:
	set(value):
		var old := tile
		tile = value
		if _mirroring and old != value:
			_mirror_tile_changed(old)
var hp := 0:
	set(value):
		var old := hp
		hp = value
		if _mirroring and value < old:
			_start_hurt_fade()
var stamina := 0
## Spawn grace: monsters do not target this entity. Set by World.protect();
## ends after a while or as soon as the entity moves or attacks. Replicated
## so clients can draw it faded.
var protected := false
## Winded (decision 597; World._regen_stamina): out of stamina, until back
## at World.recover_at. Slower steps, blows at half damage, no bash.
var winded := false
## Its load (decision 676, World.load_of): the kg it carries on the arms
## (what its hands hold, its armour's arm share) and on the body (the rest
## of its armour and its pack), to 0.1 kg. The server works them out as its
## slots change; a player's and a companion's replicate, so a client's walk
## and draw read what the server's do.
var load_arms := 0.0
var load_body := 0.0
## Server: whether its swings cost stamina (decision 597, World.swing_cost):
## players and companions; a monster by its kind's "swing_stamina".
var pays_swings := true
## The part of a stamina point its swings owe (923: a blow's verb "tire" under 1 pays a share of a
## swing's whole cost; the share's remainder carried to the next, so a held flurry pays it exactly),
## and what it was owed with: a swing with anything else starts afresh. The server's own; never
## replicated or saved.
var swing_owed := 0.0
var swing_owed_with := ""
## Server: stamina comes back only on every this many ticks (decision 603: a
## boss's slow breath; its kind's "stamina_regen_every").
var stamina_regen_every := 1
## Server: what each of those breaths gives back; 0, World.stamina_regen
## (603 amended: the draugr's, so a second spin comes a minute into a fight;
## its kind's "stamina_regen").
var stamina_regen_amount := 0
## Server only: the tick the grace runs out.
var protected_until_tick := 0
## Server only: an arrival's shelter (decision 661, World.shelter): while
## protected too, nothing harms it. Never saved: a 6-second state.
var sheltered := false
## Server only: a companion's player, whose shelter hers lasts with (661).
var shelter_lead: GridEntity = null
## Direction of the last step or attack.
var facing := Vector2i(0, 1)
## What it holds, a slot each: Items ids, "" for empty. None for most
## things; a player and a chest have theirs (Player.SLOTS, Chest.SLOTS),
## replicated (replicate). Written only by World (try_transfer, set_slots),
## always whole (_slots_set follows each write).
var slots := PackedStringArray():
	set(value):
		slots = value
		_slots_set()
## Server only, never sent: the instance in each slot (ItemBook uid), 0 for
## none yet (a level's chest: made on first need, World.slot_uid). Kept
## beside slots by the same World calls.
var slot_items := PackedInt32Array()
## Each slot's thing's note as it reads: its name ("Wren's dagger
## (quiet)"; decision 365) and its condition ("bundle of arrows, 6 of 10";
## decision 375), "" for a plain thing; empty when no slot has one.
## Replicated beside slots; written only by World (_show_notes).
var slot_notes := PackedStringArray()
## How many each slot holds (decision 619): empty while none holds more
## than one, else a count per slot (a stack's units). Replicated beside
## slots; written only by World (_show_counts).
var slot_counts := PackedInt32Array()
## What ails it (decision 375): kind ("burn", "bleed") -> [the tick it
## ends, every so many ticks, the hp each time]. Reassigned whole on every
## change, so a player's, a companion's and a monster's replicate, for the
## views. Written only by World (afflict).
var ailments := {}
var spawned := false
## The tick (maybe fractional) the next step may start; see World.try_move.
var next_move_tick := 0.0
var next_attack_tick := 0
## Set by World when a collision stuns this entity. Server only.
var stunned_until_tick := 0
## Why it was last stunned (stunned; 379 amended): &"guarded", &"bash", &"broken" or &"".
var stun_cause := &""
## The tick stun_cause was set (server): a stun later that tick with no cause keeps it.
var stun_cause_tick := -1
## Where the local client points the body while it stands still (WASD:
## the cursor), in grid units from its tile; ZERO for none. Display only.
var aim := Vector2.ZERO
var action_order := Order.NONE
var action_target: GridEntity
## For a shove: the way to toss the target, or ZERO for straight away.
var action_direction := Vector2i.ZERO
## The tick action_order was given (a free body's chase gives up after
## Player.FREE_CHASE_TICKS out of reach; decision 942: a blow order given
## before a told cell on her began waits it out). Server only.
var action_tick := 0

# Render interpolation: slide from _from_tile to tile over _move_duration ticks.
## 655 amended (3): her keeper's drawn path (grid units, oldest first), how far she is drawn on it
## (0 her own slides, 1 his path), the body found as her keeper and when it was looked for, and the
## way along his path she faces this frame (ZERO when not riding).
var _ride_path: Array[Vector2] = []
var _ride := 0.0
var _ride_keeper: GridEntity = null
var _ride_found_msec := -RIDE_FIND_MSEC
var _ride_way := Vector2.ZERO
var _ride_gap := 0.0
## His path's whole length noted (_ride_note), and her place along it from its start (-INF: not riding).
var _ride_total := 0.0
var _ride_arc := -INF
var _ride_last_drawn := Vector2.ZERO
## How long his drawn path has not grown (seconds): over RIDE_STILL_SECONDS he stands.
var _ride_still := 0.0
## Her drawn place off her own slides' (grid units): eased toward the ride's each frame.
var _ride_offset := Vector2.ZERO
## Whether the last frame drew her by the ride (_process): a frame drawn some other way (told, knocked,
## set down) starts her offset again from where she was shown.
var _ride_rode := false
## Where the ride drew her last frame (grid units), and whether she was riding then.
var _ride_shown := Vector2.ZERO
var _ride_shown_on := false
## 655 amended (5): her side this ride (+1 his left, -1 his right, 0 not yet picked), how far out she is drawn
## on it (cells, eased), and where along his path (_ride_total) her side was first found shut (-INF: open).
var _side_sign := 0
var _side_out := 0.0
var _side_shut_at := -INF
## Her side as drawn last frame (grid units, with the ride's share), taken off _ride_shown for the RIDE_MOST ring.
var _side_shown := Vector2.ZERO
var _from_tile := Vector2i.ZERO
## Where the slide being shown starts, in grid space: _from_tile's cell, or
## wherever the body was drawn when a present push took it (see _present).
var _from_pos := Vector2.ZERO
var _move_tick := 0.0
var _move_duration := 0.0
## Mirrors only: the display clock as of the last frame drawn, where a
## slide hurried by the next cell's arrival goes on from (_mirror_tile_changed).
var _drawn_shown := -INF
## The slide _catch_up last hurried, as it left it (_move_tick, _move_duration; floats, not a Vector3's 32 bits), and
## its own pace as sent, cells a second: step_pace reads that pace while it is the slide shown (869 amended (4): a view's gait goes by the body's
## own pace, never the display's catch-up after a hitch).
var _hurried_tick := -INF
var _hurried_duration := -1.0
var _hurried_pace := 0.0
## The facing as shown, an angle in grid space, turning toward the wanted
## one at TURN_RATE.
var _shown_angle := NAN
## 655 amended (2): the walk's facing as last drawn and when, on its clock
## ({way, at}; {} for none), kept over a moment between slides.
var _walked := {}
## 655 amended (2): a line it faces at once till a tick ({way, until}; {}
## for none): face_told.
var _told := {}
## 350 amended (1): a host's slides waiting their turn ({from, to, tick,
## duration}), and where the one drawn ends (UNKNOWN_TILE: at its tile).
var _host_next: Array[Dictionary] = []
var _host_to := UNKNOWN_TILE
## A body drawn backing off (CreatureView sets it for a slot with a back_off: the boar king's;
## 780 amended (16), his back-off, animation's side): a step run squarely against its facing
## (BACK_STEP_DOT, a cosine) keeps the facing shown through the slide, its face on its foe, where
## any other step turns the body to its way.
var faces_back_steps := false
const BACK_STEP_DOT := -0.5
## 655: the tile the step before the one shown came from, when that step
## was drawn bending into this one (so this one starts on the bend), else
## UNKNOWN_TILE; and the tile this one bends toward at its end, settled as its
## tail began (the next slide known by then, or not), never changed under
## way, so the body never jumps onto or off a bend.
var _prev_tile := UNKNOWN_TILE
var _bend_next := UNKNOWN_TILE
var _bend_decided := false
## Mirrors only: whether the slide shown eases to a stop, settled as its tail
## began (_settling).
var _settle := false
var _settle_decided := false
## The display tick the slides a wound-up blow is struck after end at (settle_for_blow).
var _settle_by := -INF
# Mirrors only. A mirror is drawn display_delay_ticks in the past, so by the
# time a tile change arrives the slide for the one before it is still on
# screen. Changes wait here ({from, to, tick, duration}) until the display
# clock reaches them; _to_tile is where the slide being shown ends.
var _slides: Array[Dictionary] = []
var _to_tile := Vector2i.ZERO
## Mirrors only: the slide being shown is timed by the present clock, not
## the display clock: a push the local player made, or took, is drawn as
## soon as the server's word of it comes, from wherever the body is drawn,
## instead of display_delay_ticks later (decision 161).
var _present := false
## Mirrors only: a push the server has told of whose tile has not arrived
## yet: {from, to, tick, duration, present}.
var _pending_push := {}
## Mirrors only: a shove by the local player, guessed and shown before the
## server's word ({to, until}); and, once one of the server's two words
## (the push, the tile) has confirmed it, where, so the other changes
## nothing (see guess_knock).
var _guess := {}
var _guess_confirmed := Vector2i(-9999, -9999)
## The local player, on a client: the tick before which it is taken to be
## still cooling down from its last shove, for guessing (World._predict_shove).
var _guessed_ready_tick := 0
## True on a client once this mirror is registered with World.
var _mirroring := false

# Feedback visuals live on the Sprite child, never on this node's position.
var _sprite: Node2D
var _sprite_rest := Vector2.ZERO
var _sprite_rest_scale := Vector2.ONE
## How far the push hop currently lifts the sprite; tweened.
var _hop_offset := 0.0
## Whether the push being shown is an overhead toss (a higher, longer arc).
var _lofted := false
## Whether the push being shown is a toss (aimed, or overhead), not a
## plain push back: the 3D view rolls it and lands it instead of
## backpedalling.
var tossed := false
## The last push, as drawn: WAITING until its slide shows, SLIDING while
## it does (a mirror may draw it as several shorter slides, and pause
## between them), OVER once it has reached where it was pushed to, or the
## body steps off on its own. Any slide from a tile to another along the
## push's line, its way, is the push's own: the body is knocked along it,
## not walking, so its shown facing does not turn to it. For the views.
enum PushShown { NONE, WAITING, SLIDING, OVER }
var push_shown := PushShown.NONE
## The way the last push sent the body, a grid step; ZERO for none.
var push_direction := Vector2i.ZERO
## True while the body is drawn taking a step of its own (any slide that is
## not its push's).
var stepping := false
## The pace it is drawn at along that step, cells a second (0 when not stepping): a slide's own (its length
## over its time, constant along it; a late slide's as sent, not _catch_up's hurry, 869 amended (4)) or a free body's. A view's start takes its gait by it from its first
## frame (Client3D._gait), where a speed read from its frames is still catching up. Display only.
var step_pace := 0.0
var _push_from := Vector2i.ZERO
var _push_to := Vector2i.ZERO
## Tick (this peer's clock) of the last push.
var _pushed_tick := -INF
## Tick (this peer's clock) until which the sprite reels from a stun.
var _reel_until := 0.0
# Regen bookkeeping, written by World through the _world_note_* hooks.
var _exerted_tick := -1000
var _moved_tick := -1
var _moved_tiles := 0
var _pip: Node2D
var _pip_rest := Vector2.ZERO
var _name_label: Label
var _hop: Tween
var _fade: Tween
var _flash_pending := false
var _flash_showing := false
var _hurt_after_flash := false


func _init() -> void:
	# Built in code so every entity scene replicates exactly the same state.
	var config := SceneReplicationConfig.new()
	for property in REPLICATED:
		var path := NodePath(".:" + property)
		config.add_property(path)
		config.property_set_spawn(path, true)
		config.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var synchronizer := MultiplayerSynchronizer.new()
	synchronizer.name = "Sync"
	synchronizer.replication_config = config
	# Spawned on, and synchronized to, only the clients in its zone. Asked
	# when it spawns and when a player changes zone (World.update_visibility),
	# not every frame: thousands of them asking each frame took a third of
	# a big map's frame.
	synchronizer.add_visibility_filter(_visible_to)
	synchronizer.visibility_update_mode = MultiplayerSynchronizer.VISIBILITY_PROCESS_NONE
	add_child(synchronizer)
	sync = synchronizer


## Adds [param property] to what this entity replicates, on change, from
## its spawn on: for a subclass's own state (a chest's slots). Call it from
## _init, after super(), on every peer alike.
func replicate(property: String) -> void:
	var path := NodePath(".:" + property)
	sync.replication_config.add_property(path)
	sync.replication_config.property_set_spawn(path, true)
	sync.replication_config.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)


## Each time slots is written: a Monster keeps its hands from it (decision 483).
func _slots_set() -> void:
	pass


## True only inside Main.resend (705 amended (1)): sent to no peer while its
## synchronizer is asked again, so each client that has it drops it and
## spawns it afresh where it now is. Cleared in the same call: never saved.
var resending := false


## Whether the client [param peer] is sent this entity (World.peer_sees).
func _visible_to(peer: int) -> bool:
	return not resending and World.peer_sees(peer, zone) and Net.interest.sees(peer, self)


## The peers its events go to: those it can be sent to whose players are in
## its zone (a peer elsewhere has no such node, and would be sent nothing it
## could take).
func viewers() -> Array[int]:
	var peers: Array[int] = []
	for peer in Net.sendable_peers():
		if _visible_to(peer):
			peers.append(peer)
	return peers


func _ready() -> void:
	_sprite = get_node_or_null("Sprite")
	if _sprite != null:
		_sprite_rest = _sprite.position
		_sprite_rest_scale = _sprite.scale
		if tint.a > 0.0:
			_sprite.modulate = tint
	_pip = get_node_or_null("Sprite/Facing")
	if _pip != null:
		_pip_rest = _pip.position
	if not label.is_empty():
		_name_label = _make_caption(label, -34.0, Color(1, 1, 1, 0.9))
	damaged.connect(_on_damaged)
	pushed.connect(_on_pushed)
	impacted.connect(_on_impacted)
	winding.connect(_on_winding_face)
	swung.connect(_on_swung_face)
	if not Net.is_authority():
		World.mirror_add(self)
		_mirroring = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		heat_carriers.erase(self)
		if _world_listed:
			_freed_unseen()


## Decision 897: [param gone] is leaving the world (World.despawn, before it
## is freed): nothing of this one's points at it after. The base clears its
## own (shelter_lead; an order on it, dropped whole); a holder's class clears
## its own fields in an override that calls super() first. A field typed as
## an entity that no forget() clears fails monster_test's drift check
## (_test_despawn_forget).
func forget(gone: GridEntity) -> void:
	if shelter_lead == gone:
		shelter_lead = null
	if _ride_keeper == gone:
		_ride_keeper = null  # Found again by keeper_peer the next frame, if he is still drawn (655 amended (3)).
	if action_target == gone:
		action_order = Order.NONE
		action_target = null
		action_direction = Vector2i.ZERO


## Kinds already told freed without World.despawn (897): one line each.
static var _freed_told := {}


## Decision 897: spawned into the server's world (_world_add) and not yet
## removed from it (_world_remove): freed so, nobody was told to forget it.
## A flag of its own, read at delete time, where Net and World may be gone.
var _world_listed := false


## Decision 897: freed while the world still listed it, so nobody was told to
## forget it. Said once a kind in the server log, the kind only: the box's
## journal is read by grep, so never a name or an id. Reads nothing but itself
## (it runs at delete time, the tree coming down).
func _freed_unseen() -> void:
	var kind := str(spawn_spec.get("kind", "")) if spawn_spec is Dictionary else ""
	if kind == "":
		var own: Script = get_script()
		kind = str(own.get_global_name()) if own != null else "entity"
	if _freed_told.has(kind):
		return
	_freed_told[kind] = true
	print("[free] a %s freed without World.despawn: its holders were not told (897)" % kind)


func _exit_tree() -> void:
	if _mirroring:
		_mirroring = false
		World.mirror_remove(self)


## Whether it has a turn of its own (_sim_tick): false for those that only
## ever move when moved (a crate, a chest), which World's act phase then
## passes over without asking.
var acts := true
## Whether World thinks for it by tier (World.Tier): a monster.
var tiered := false


## One sim step. Called by World on the server, in ascending id order. Decide
## what to do and ask World to do it (try_move, try_attack, try_shove).
func _sim_tick() -> void:
	pass


func is_creature() -> bool:
	return body_material == BodyMaterial.FLESH


## 0..1; always 1 for an entity that has no stamina.
func stamina_fraction() -> float:
	if max_stamina <= 0:
		return 1.0
	return clampf(float(stamina) / max_stamina, 0.0, 1.0)


## Out of stamina: cannot push, and counts as half its mass when pushed.
func is_exhausted() -> bool:
	return max_stamina > 0 and stamina <= 0


## Tick on which this entity last attacked, shoved, or was moved more than
## one tile. Stamina does not regenerate for a while after it.
func last_exertion_tick() -> int:
	return _exerted_tick


func is_breakable() -> bool:
	return max_hp > 0 \
			and (body_material == BodyMaterial.FLESH or body_material == BodyMaterial.WOOD)


## Whether the 2D view is drawn on this peer (Main._draws_2d): its sprites'
## frame-by-frame touches are skipped where it is not.
static var draws_2d := true


## The view takes it up again after it was far off and not drawn
## (Client3D stops its _process meanwhile): shown where it is now, with
## none of the slides it was sent meanwhile played out.
func _display_caught_up() -> void:
	_slides.clear()
	_present = false
	_from_tile = tile
	_to_tile = tile
	_from_pos = Vector2(tile)
	_move_duration = 0.0
	position = Iso.grid_to_local(Vector2(tile))


func _process(delta: float) -> void:
	var rode := _ride_rode
	_ride_rode = false
	var wanted := Vector2(facing)
	var rate := TURN_RATE
	var by_cells := false  # Drawn by its cell slides (a grid body), not a free body's centre.
	if spawned:
		var free_at := _free_shown()
		if not free_at.is_empty():
			# A free body (decision 689): its own view (replay) or a mirror's
			# (interpolated), not cell slides.
			position = Iso.grid_to_local(free_at[0])
			_slides.clear()
			_move_duration = 0.0
			_from_tile = tile
			_to_tile = tile
			var going: Vector2 = free_at[1]
			stepping = going.length() > 0.05
			step_pace = going.length() / World.TICK_DT if stepping else _start_pace()
			if stepping:
				wanted = going
			elif aim != Vector2.ZERO:
				wanted = aim
		else:
			# Mirrors are drawn slightly in the past, so a tile change is
			# always known before its slide has to start.
			by_cells = true
			var now := World.tick + World.tick_alpha
			var to := tile
			if _mirroring:
				var shown := now - World.display_delay_ticks
				_drawn_shown = shown
				# A present push plays out before anything after it, and a
				# slide on the display clock before the next (decision 350):
				# one that came due meanwhile starts as it ends, never cutting
				# it short (a jump to its end).
				var held := _present and now < _move_tick + _move_duration
				var busy := not _present and shown < _move_tick + _move_duration
				# Where the slide on screen has the body at this frame's time:
				# a slide that takes over starts here (_catch_up), not where
				# the last frame drew it, a sample behind.
				var here := _from_pos.lerp(Vector2(_to_tile), _settled(clampf((shown - _move_tick) / _move_duration, 0.0, 1.0))) 						if _move_duration > 0.0 else Iso.local_to_grid(position)
				while not held and not _slides.is_empty() \
						and (_slides[0].get("present", false) or not busy and shown >= _slides[0]["tick"]):
					var slide: Dictionary = _slides.pop_front()
					if Net.test_smooth and _move_duration > 0.0 and shown < _move_tick + _move_duration - 0.05 and not _present:
						# --test-smooth: a slide replaced before it ended (net_smooth.sh).
						print("[slide] cut %s: %s->%s at %.2f of %.2f+%.2f, next %s->%s at %.2f for %.2f%s, %d more queued" % [
							name, _from_tile, _to_tile, shown, _move_tick, _move_duration, slide["from"], slide["to"],
							slide["tick"], slide["duration"], " (present)" if slide.get("present", false) else "", _slides.size()])
					if _present and not slide.get("present", false) and shown > slide["tick"]:
						# Back to the display clock after a present push: what
						# came due meanwhile goes on from here, one after
						# another, not all at once (a jump to the last).
						var late: float = shown - slide["tick"]
						slide["tick"] = shown
						slide["from_pos"] = Iso.local_to_grid(position)
						for later: Dictionary in _slides:
							later["tick"] = later["tick"] + late
					elif not _present and not slide.get("present", false) and not slide.has("from_pos") \
							and shown > slide["tick"] and _move_tick + _move_duration < float(slide["tick"]) - 0.01:
						# Decision 680: set off from standing, late (a hitch, a burst
						# after the stand): from the display clock's now, the
						# slides after it as much later, never hurried
						# (_catch_up drew it at twice the pace on a clock
						# itself catching up: leaps of half a tile a frame).
						var behind: float = shown - slide["tick"]
						slide["tick"] = shown
						for later: Dictionary in _slides:
							later["tick"] = later["tick"] + behind
					# 655: this slide starts on the bend the last one ended on, if it did.
					_prev_tile = _from_tile if _bend_decided and _bend_next == slide["to"] and slide["from"] == _to_tile \
							and not slide.has("from_pos") else UNKNOWN_TILE
					_bend_decided = false
					_bend_next = UNKNOWN_TILE
					_settle = false
					_settle_decided = false
					_from_tile = slide["from"]
					_to_tile = slide["to"]
					_move_tick = slide["tick"]
					_move_duration = slide["duration"]
					_present = slide.get("present", false)
					_from_pos = slide.get("from_pos", Vector2(_from_tile))
					if not _present:
						_catch_up(shown, here)
						busy = shown < _move_tick + _move_duration
					held = _present
				if not _present:
					now = shown
				if not _guess.is_empty() and World.tick + World.tick_alpha > float(_guess["until"]):
					_take_back_guess()
				to = _to_tile
			elif HOST_DRAW_DELAY_TICKS > 0.0 and Net.is_authority():
				# 350 amended (1): a host draws its bodies HOST_DRAW_DELAY_TICKS
				# behind now, so a slide dated before the tick it was taken on
				# (a fractional pace's) is in hand as the one before ends.
				now -= HOST_DRAW_DELAY_TICKS
				while not _host_next.is_empty() and now >= _move_tick + _move_duration:
					var slide: Dictionary = _host_next.pop_front()
					_start_slide(slide["from"], float(slide["tick"]), float(slide["duration"]))
					_host_to = slide["to"]
				if _host_to != UNKNOWN_TILE and (not _host_next.is_empty() or _move_duration > 0.0 and now < _move_tick + _move_duration):
					to = _host_to
			# Constant speed along the step, no easing at its ends: steps
			# that follow one another join up into one steady walk.
			var t := 1.0
			if _move_duration > 0.0:
				t = clampf((now - _move_tick) / _move_duration, 0.0, 1.0)
			if _mirroring and not _present:
				t = _settling(to, t)
			var bent := _bent_step(to, t)  # 655: the corners rounded; [] for a slide drawn straight.
			var drawn: Vector2 = bent[0] if not bent.is_empty() else _from_pos.lerp(Vector2(to), t)
			var sliding := t < 1.0 and to != _from_tile
			var knocked := sliding and _on_push_line(_from_tile, to)
			# 655 amended (3): a companion behind her keeper drawn on his path.
			var rides := sliding and not knocked and not _present and not _settle and _told.is_empty()
			var between := not sliding and not _present and not _settle and _told.is_empty()
			var at := drawn
			if keeper_peer != 0:
				# What is left of her slides on the clock she is drawn by (seconds), and this one's pace.
				var end := _move_tick + _move_duration
				for slide: Dictionary in _slides:
					end = maxf(end, float(slide["tick"]) + float(slide["duration"]))
				var left := maxf(end - now, 0.0) * World.TICK_DT
				var pace := _from_pos.distance_to(Vector2(to)) / (_move_duration * World.TICK_DT) if _move_duration > 0.0 else 0.0
				if not rode:
					_ride_offset = Iso.local_to_grid(position) - drawn
					_ride_shown_on = false
				at = _ride_drawn(drawn, delta, rides, between, Vector2(to - _from_tile), left, pace)
				_ride_rode = true
			position = Iso.grid_to_local(at)
			stepping = sliding and not knocked
			step_pace = 0.0
			if stepping and _move_duration > 0.0:
				# 869 amended (4): a slide _catch_up hurried goes at its own pace as sent, not the hurry's.
				var hurried := _hurried_tick == _move_tick and _hurried_duration == _move_duration
				step_pace = _hurried_pace if hurried else _from_pos.distance_to(Vector2(to)) / (_move_duration * World.TICK_DT)
			_note_push_shown(knocked, to, t)
			if stepping:
				wanted = bent[1] if not bent.is_empty() else Vector2(to - _from_tile)
				var backed := faces_back_steps and facing != Vector2i.ZERO
				if backed and Vector2(facing).normalized().dot(wanted.normalized()) < BACK_STEP_DOT:
					wanted = Vector2(facing)  # Backing off, its face kept on its foe.
				else:
					# 655 amended (2): the way over the next LOOK_AHEAD cells, so a
					# path of straight and diagonal steps faces its mean heading.
					# 655 amended (3): along her keeper's path while she is drawn on it.
					var ahead := _ride_way if _ride_way != Vector2.ZERO else _look_ahead(drawn, to)
					if ahead != Vector2.ZERO:
						wanted = ahead
					rate = WALK_TURN_RATE
					_walked = {"way": wanted, "at": now}
			elif not _walked.is_empty() and now - float(_walked["at"]) <= GAP_KEEP_TICKS and not knocked \
					and absf(Vector2(facing).angle_to(_walked["way"])) <= GAP_KEEP_ANGLE:
				# A moment between slides (a stop and go): the walk's facing kept,
				# unless it was stopped to face something else (its facing, set
				# by the server, turned from the walk's way).
				wanted = _walked["way"]
			elif aim != Vector2.ZERO:
				wanted = aim
			if not stepping and not wanted.is_equal_approx(_walked.get("way", Vector2.ZERO)):
				_walked = {}
	if by_cells and not _told.is_empty():
		# A tell, a wind-up or a blow: its line faced at once, walking or not.
		if Time.get_ticks_msec() < int(_told["until"]):
			wanted = _told["way"]
			rate = TURN_RATE
		else:
			_told = {}
	if rate != TURN_RATE and is_finite(_shown_angle) and wanted != Vector2.ZERO \
			and absf(angle_difference(_shown_angle, wanted.angle())) >= WALK_TURN_WIDE:
		rate = TURN_RATE  # A real turn (a corner, about face): as quick as ever.
	_turn_toward(wanted, delta, rate)
	if not draws_2d:
		return  # Its sprite is not seen: no bob, reel or flash to draw.
	if _pip != null:
		var screen_facing := Iso.project(shown_facing())
		_pip.position = _pip_rest + screen_facing.normalized() * PIP_REACH
	_update_body()
	_update_flash()


## Where a free body is drawn this frame and the way it goes (decision
## 689): [centre in cells, cells a tick], or [] to draw it by its cell.
func _free_shown() -> Array:
	return []


## A free body's pace, cells a second, on the frames it is drawn moving before its way is known (its own
## view's start, FreeNet.Own.open_pace); 0 for any other. Display only (step_pace).
func _start_pace() -> float:
	return 0.0


## Whether a slide from [param from] to [param to] goes along the last
## push's line, its way: the push's own.
func _on_push_line(from: Vector2i, to: Vector2i) -> bool:
	if push_shown != PushShown.WAITING and push_shown != PushShown.SLIDING:
		return false
	var a := _push_index(from)
	var b := _push_index(to)
	return a >= 0 and b > a


## How many of the push's steps [param cell] is from where it started, or
## -1 if it is not on the push's line.
func _push_index(cell: Vector2i) -> int:
	var steps := maxi(absi(_push_to.x - _push_from.x), absi(_push_to.y - _push_from.y))
	for k in steps + 1:
		if _push_from + push_direction * k == cell:
			return k
	return -1


## Moves push_shown along from what is drawn this frame: [param knocked],
## a slide of the push's on screen, [param to] where the slide drawn ends,
## [param t] how far along it.
func _note_push_shown(knocked: bool, to: Vector2i, t: float) -> void:
	match push_shown:
		PushShown.WAITING:
			if knocked:
				push_shown = PushShown.SLIDING
			elif (to == _push_to and t >= 1.0) or World.tick - _pushed_tick > PUSH_SHOWN_TICKS:
				# Drawn there already without a slide (a client that skipped it).
				push_shown = PushShown.OVER
		PushShown.SLIDING:
			if stepping or (to == _push_to and t >= 1.0) or World.tick - _pushed_tick > PUSH_SHOWN_TICKS:
				push_shown = PushShown.OVER


## A push to show: from [param from] to [param to].
func _note_pushed(from: Vector2i, to: Vector2i) -> void:
	_pushed_tick = float(World.tick)
	_push_from = from
	_push_to = to
	push_direction = Vector2i(signi(to.x - from.x), signi(to.y - from.y))
	push_shown = PushShown.WAITING if to != from else PushShown.OVER


## Eases the shown facing toward [param wanted] (grid units), the short
## way round, at [param rate] (TURN_RATE, or WALK_TURN_RATE for a walk's
## small turns).
func _turn_toward(wanted: Vector2, delta: float, rate := TURN_RATE) -> void:
	if wanted == Vector2.ZERO:
		return
	var target := wanted.angle()
	if is_nan(_shown_angle):
		_shown_angle = target
		return
	var step := angle_difference(_shown_angle, target) * (1.0 - exp(-rate * delta))
	_shown_angle = wrapf(_shown_angle + step, -PI, PI)


## 655 amended (2): the way from [param drawn] (where the body is drawn,
## in cells) to the point LOOK_AHEAD cells on along its walk: the slide on
## screen to [param to], then the slides queued after it (a mirror's), as
## far as they go; ZERO with nowhere ahead.
func _look_ahead(drawn: Vector2, to: Vector2i) -> Vector2:
	var points: Array[Vector2] = [Vector2(to)]
	for slide: Dictionary in _slides:
		if slide.get("present", false) or slide.has("from_pos"):
			break  # A push, or a slide set off from elsewhere: not the walk's.
		points.append(Vector2(slide["to"]))
	var left := LOOK_AHEAD
	var point := drawn
	for next in points:
		var leg := next - point
		var length := leg.length()
		if length >= left:
			point += leg * (left / length)
			break
		left -= length
		point = next
	return point - drawn if point.distance_to(drawn) > 0.05 else Vector2.ZERO


## 655 amended (3): where a body with a keeper is drawn this frame: [param drawn] (where its own slides
## put it), or toward the nearest point of its keeper's drawn path, by _ride; [param rides] whether this
## frame's slide may ride (stepping, not knocked, pushed, settling or told); [param between] whether it
## stands between slides, none of those (a gap a ride keeps for RIDE_GAP_SECONDS); [param slide_way] her
## slide's own way, cells (a ride starts only with one heading his way, ride_starts). Keeps the path, eases
## _ride, and sets _ride_way.
func _ride_drawn(drawn: Vector2, delta: float, rides: bool, between := false, slide_way := Vector2.ZERO, left := 0.0, pace := 0.0) -> Vector2:
	_ride_way = Vector2.ZERO
	var him := _ride_keeper_body()
	if him == null:
		_ride_path.clear()
		_ride = 0.0
		_ride_arc = -INF
		_ride_offset = Vector2.ZERO
		_ride_shown_on = false
		_side_sign = 0
		_side_out = 0.0
		_side_shut_at = -INF
		return drawn
	if _ride_offset.length() > RIDE_JUMP or _ride_last_drawn.distance_to(drawn) > RIDE_JUMP:
		_ride_offset = Vector2.ZERO
	var noted := _ride_total
	var points := _ride_path.size()
	_ride_note(Iso.local_to_grid(him.position))
	_ride_still = 0.0 if _ride_total != noted or _ride_path.size() != points else _ride_still + delta
	var stands := _ride_still >= RIDE_STILL_SECONDS
	var near := []
	if _ride > 0.0 and _ride_arc != -INF:
		# Riding: her place along his path goes on from the last frame's, never back, and by no more than
		# twice what her own slides moved (RIDE_ON_SLACK besides).
		var on := 2.0 * _ride_last_drawn.distance_to(drawn) + RIDE_ON_SLACK
		near = ride_nearest(_ride_path, drawn, _ride_total - _ride_arc - on, _ride_total - _ride_arc)
	else:
		near = ride_nearest(_ride_path, drawn)
	_ride_last_drawn = drawn
	_ride_arc = _ride_total - float(near[1]) if not near.is_empty() else -INF
	var want := 0.0
	_ride_gap = 0.0 if rides else _ride_gap + delta
	var going := not stands and (rides or between and _ride > 0.0 and _ride_gap <= RIDE_GAP_SECONDS)
	var reach := RIDE_KEEP if _ride > 0.0 else RIDE_NEAR
	if going and not near.is_empty() and float(near[1]) >= RIDE_BEHIND and (near[0] as Vector2).distance_to(drawn) <= reach 			and (_ride > 0.0 or ride_starts(_ride_path, near, drawn, slide_way)):
		want = 1.0
	var blend := minf(delta, RIDE_BLEND_FRAME) / RIDE_BLEND_SECONDS
	if want == 0.0 and stands and _ride > 0.0 and not near.is_empty():
		# He stands: off his path as her slides end, so she comes onto her own cell as she stops on it,
		# never first stood short of it on his path and eased across; with none left, across at her pace.
		var off := (near[0] as Vector2).distance_to(drawn)
		var by := _ride * minf(minf(delta, RIDE_BLEND_FRAME) / left, 1.0) if left > 0.0 else 0.0
		if left <= 0.0 and off > 0.0:
			by = maxf(pace, RIDE_ACROSS_PACE) * minf(delta, RIDE_BLEND_FRAME) / off
		blend = maxf(blend, by)
	_ride = move_toward(_ride, want, blend)
	if _ride <= 0.0:
		_ride_arc = -INF
	var aim := Vector2.ZERO
	# 655 amended (5): her side, off his path; RIDE_MOST holds her within that of her slides plus it.
	var side_way := _ride_side(near, drawn, him, delta, want == 1.0)
	if _ride > 0.0 and not near.is_empty():
		var whole := drawn.lerp(near[0] as Vector2, _ride) - drawn
		aim = whole.limit_length(RIDE_MOST)
		var ahead := ride_ahead(_ride_path, near, LOOK_AHEAD)
		if want == 1.0 and _ride_shown_on and ahead != Vector2.ZERO and whole.length() > RIDE_MOST:
			# Riding, held within RIDE_MOST of a cell step that goes off his line: kept on that ring no
			# farther back along his way than last frame (the clamp alone dragged her back with the step).
			var dir := ahead.normalized()
			var a := (_ride_shown - _side_shown).dot(dir) - drawn.dot(dir)
			if aim.dot(dir) < a:
				var side := Vector2(-dir.y, dir.x)
				var b := sqrt(maxf(RIDE_MOST * RIDE_MOST - a * a, 0.0)) * (1.0 if side.dot(aim) >= 0.0 else -1.0)
				aim = dir * clampf(a, -RIDE_MOST, RIDE_MOST) + side * b
		aim += side_way * _ride
	_side_shown = side_way * _ride if not near.is_empty() else Vector2.ZERO
	# Her place off her own slides moves by no more than her pace a frame (RIDE_OFFSET_PACE of it), so a
	# ride's start, end, or a near point that leaps along his path never pops her across in one frame.
	_ride_offset = _ride_offset.move_toward(aim, RIDE_OFFSET_PACE * maxf(pace, RIDE_ACROSS_PACE) * minf(delta, RIDE_BLEND_FRAME))
	if _ride >= 0.5 and not near.is_empty():  # His path lost at this draw (a jump, a level's change): her slide's own way.
		_ride_way = ride_ahead(_ride_path, near, LOOK_AHEAD)
	_ride_shown = drawn + _ride_offset
	_ride_shown_on = _ride > 0.0
	return _ride_shown


## 655 amended (5): her side this frame, grid units off his path at her place ([param near], ride_nearest's),
## before the ride's share: picked as she starts riding ([param riding]: this frame's ride wanted), kept,
## folded back while shut, swapped only from his line (SIDE_SWAP), eased at SIDE_PACE. As her ride ends it
## is held, the ride's own blend taking it off as her slides land her on her cell; once the ride is over,
## dropped, to be picked again at the next. [param him]: her keeper, who never shuts her side.
func _ride_side(near: Array, drawn: Vector2, him: GridEntity, delta: float, riding: bool) -> Vector2:
	if _ride <= 0.0 and not riding:
		_side_sign = 0
		_side_out = 0.0
		_side_shut_at = -INF
		return Vector2.ZERO
	var way := ride_ahead(_ride_path, near, LOOK_AHEAD)
	if way == Vector2.ZERO:
		return Vector2.ZERO
	way = way.normalized()
	var left := Vector2(way.y, -way.x)
	if _side_sign == 0:
		var off := (drawn - (near[0] as Vector2)).dot(left)
		_side_sign = (1 if off > 0.0 else -1) if absf(off) >= SIDE_PICK else SIDE_LEFT
	var want := _side_out
	if riding:
		want = SIDE_WIDTH
		if side_shut(_ride_path, near, left * float(_side_sign), self, him):
			want = 0.0
			if _side_shut_at == -INF:
				_side_shut_at = _ride_total
			if _side_out <= 0.0 and _ride_total - _side_shut_at >= SIDE_SWAP \
					and not side_shut(_ride_path, near, -left * float(_side_sign), self, him):
				_side_sign = -_side_sign
				_side_shut_at = -INF
				want = SIDE_WIDTH
		else:
			_side_shut_at = -INF
	_side_out = move_toward(_side_out, want, SIDE_PACE * minf(delta, RIDE_BLEND_FRAME))
	return left * float(_side_sign) * _side_out


## 655 amended (5): whether her side ([param side], a unit way off his path) is shut where she is
## ([param near] on [param path]) or anywhere SIDE_AHEAD on along it: the cell SIDE_WIDTH that way from his line
## is not floor, is water, is across a wall or door edge from his line's cell (both ways round a corner, for a
## diagonal), or holds a body or prop other than [param body] and [param him]; or her lane itself crosses a
## wall or door edge from one side cell to the next (a doorway in a wall across his way: the cell beside the
## door is floor, open to his line, and the wall stands between it and the one before). A side cell that is his
## line's own is open.
static func side_shut(path: Array[Vector2], near: Array, side: Vector2, body: GridEntity, him: GridEntity) -> bool:
	if near.size() < 3:
		return false
	# From SIDE_LOOK_STEP behind her place (back along his way there, straight), so she comes out only once half
	# a cell past a doorway's wall, never as she crosses its line.
	var on := -SIDE_LOOK_STEP
	var was := UNKNOWN_TILE
	while on <= SIDE_AHEAD + 0.001:
		var q: Vector2 = (near[0] as Vector2) + (ride_ahead(path, near, on) if on >= 0.0 else -ride_ahead(path, near, -on))
		var line := Vector2i(roundi(q.x), roundi(q.y))
		var s := q + side * SIDE_WIDTH
		var cell := Vector2i(roundi(s.x), roundi(s.y))
		if cell != line:
			if not World.is_walkable(cell) or World.is_water(cell) or _edge_shut(line, cell - line):
				return true
			var there := World.get_entity_at(cell)
			if there != null and there != body and there != him:
				return true
		if was != UNKNOWN_TILE and cell != was and maxi(absi(cell.x - was.x), absi(cell.y - was.y)) == 1 and _edge_shut(was, cell - was):
			return true
		was = cell
		on += SIDE_LOOK_STEP
	return false


## 655 amended (5): whether a wall or door edge stands between [param line] and its neighbour [param by] off it
## (a diagonal: both ways round its corner shut).
static func _edge_shut(line: Vector2i, by: Vector2i) -> bool:
	var x := Vector2i(by.x, 0)
	var y := Vector2i(0, by.y)
	if x == Vector2i.ZERO or y == Vector2i.ZERO:
		return World.edge_kind(line, by) != Terrain.Edge.OPEN
	var round_x := World.edge_kind(line, x) != Terrain.Edge.OPEN or World.edge_kind(line + x, y) != Terrain.Edge.OPEN
	var round_y := World.edge_kind(line, y) != Terrain.Edge.OPEN or World.edge_kind(line + y, x) != Terrain.Edge.OPEN
	return round_x and round_y


## 655 amended (3): whether a ride may start: [param at] (her drawn place) not ahead of his newest point
## along his last RIDE_BEHIND of path, and [param way] (her slide's) within RIDE_HEADS both of that last way
## of his and of his path where it is nearest her ([param near], ride_nearest's): the path he came by can
## run against the way he walks now (he turned back through her). False with no way.
static func ride_starts(path: Array[Vector2], near: Array, at: Vector2, way: Vector2) -> bool:
	if way == Vector2.ZERO or near.is_empty():
		return false
	var next := int(near[2])
	var along := path[next] - path[next - 1]
	if along == Vector2.ZERO or way.normalized().dot(along.normalized()) < RIDE_HEADS:
		return false
	var newest: Vector2 = path.back()
	var back := newest
	var left := RIDE_BEHIND
	for k in range(path.size() - 2, -1, -1):
		left -= path[k].distance_to(path[k + 1])
		back = path[k]
		if left <= 0.0:
			break
	if newest == back:
		return true
	return (newest - at).dot(newest - back) >= 0.0 and way.normalized().dot((newest - back).normalized()) >= RIDE_HEADS


## 655 amended (3): adds [param his] (his drawn place) to the kept path, a point each RIDE_SAMPLE, the
## path cut to its last RIDE_KEPT cells; a jump over RIDE_JUMP starts a new one.
func _ride_note(his: Vector2) -> void:
	if not _ride_path.is_empty():
		var gap: float = (_ride_path.back() as Vector2).distance_to(his)
		if gap < RIDE_SAMPLE:
			return
		if gap > RIDE_JUMP:
			_ride_path.clear()
			_ride_arc = -INF
		else:
			_ride_total += gap
	_ride_path.append(his)
	var length := 0.0
	for i in range(_ride_path.size() - 1, 0, -1):
		length += _ride_path[i].distance_to(_ride_path[i - 1])
		if length > RIDE_KEPT:
			_ride_path = _ride_path.slice(i - 1)
			return


## 655 amended (3): the body this one keeps to (the player whose peer is its keeper_peer), on a view
## that draws; null on a server, or while none is found (looked for again each RIDE_FIND_MSEC).
func _ride_keeper_body() -> GridEntity:
	if keeper_peer == 0 or Net.mode == Net.Mode.SERVER:
		return null
	if is_instance_valid(_ride_keeper) and _ride_keeper.spawned and _ride_keeper.owner_peer == keeper_peer:
		return _ride_keeper
	_ride_keeper = null
	var now := Time.get_ticks_msec()
	if now - _ride_found_msec < RIDE_FIND_MSEC:
		return null
	_ride_found_msec = now
	for entity: GridEntity in World.sought():
		if is_instance_valid(entity) and entity != self and entity.spawned and entity.owner_peer == keeper_peer:
			_ride_keeper = entity
			break
	return _ride_keeper


## 655 amended (3): the nearest point of [param path] (oldest first) to [param at], and how far along
## the path it is from the path's newest point, and the index of the path's next point after it
## ([point, along, next]); [] for a path of under two points. Only points from [param least] to
## [param most] along from the newest are taken (a ride's window: never back along his path, never a
## leap on to a later stretch of it); a stretch's nearest point outside it is taken at its edge.
static func ride_nearest(path: Array[Vector2], at: Vector2, least := -INF, most := INF) -> Array:
	if path.size() < 2:
		return []
	var newer_along := 0.0  # Along from the newest point to path[i + 1].
	var best := []
	var best_d := INF
	for i in range(path.size() - 2, -1, -1):
		var leg := path[i + 1].distance_to(path[i])
		var older_along := newer_along + leg
		if older_along >= least and newer_along <= most:
			var q := Geometry2D.get_closest_point_to_segment(at, path[i], path[i + 1])
			var along := newer_along + q.distance_to(path[i + 1])
			var kept := clampf(along, maxf(least, newer_along), minf(most, older_along))
			if kept != along:
				along = kept
				q = path[i + 1].lerp(path[i], (along - newer_along) / leg) if leg > 0.0 else path[i + 1]
			var d := q.distance_squared_to(at)
			if d < best_d:
				best_d = d
				best = [q, along, i + 1]
		newer_along = older_along
	return best


## 655 amended (3): the way from [param near] (ride_nearest's) to the point [param reach] on along
## [param path] toward its newest point, or as far as it goes; ZERO with nowhere ahead, or no near (an empty one).
static func ride_ahead(path: Array[Vector2], near: Array, reach: float) -> Vector2:
	if near.size() < 3:
		return Vector2.ZERO
	var from: Vector2 = near[0]
	var left := reach
	var point := from
	for i in range(int(near[2]), path.size()):
		var leg := path[i] - point
		var length := leg.length()
		if length >= left:
			point += leg * (left / length)
			break
		left -= length
		point = path[i]
	return point - from if point.distance_to(from) > 0.05 else Vector2.ZERO


## 655 amended (2) (the coordinator's guard: combat reads facing): the
## body faces [param way] at once, walking or not, for [param ticks] of
## the sim's (counted on the wall's clock, as a view that stands the world
## still between ticks still lets it go): a blow's wind-up (winding), a blow
## (swung) and a move's tell (Main._on_telegraph) face their line, never
## eased nor the walk's look ahead. ZERO, or no ticks, lets it go.
func face_told(way: Vector2, ticks: float) -> void:
	if way == Vector2.ZERO or ticks <= 0.0:
		_told = {}
		return
	_told = {"way": way, "until": Time.get_ticks_msec() + roundi(ticks * World.TICK_DT * 1000.0)}


func _on_winding_face(direction: Vector2i, ticks: int) -> void:
	face_told(Vector2(direction), World.display_delay_ticks + ticks + 1.0 if ticks > 0 else 0.0)


func _on_swung_face(direction: Vector2i) -> void:
	face_told(Vector2(direction), World.display_delay_ticks + SWUNG_FACE_TICKS)


## Puts the shown facing at [param angle] (grid space), to turn back from
## there to the facing, smoothly: a view that turned the body its own way
## hands it back so.
func turn_shown_from(angle: float) -> void:
	_shown_angle = wrapf(angle, -PI, PI)


## The facing as shown: a unit vector in grid units, turning smoothly.
func shown_facing() -> Vector2:
	if is_nan(_shown_angle):
		return Vector2(facing).normalized()
	return Vector2.from_angle(_shown_angle)


## Stamina is read off the body: it sags toward TIRED_HEIGHT as stamina drops
## (feet stay planted) and bobs slowly when nearly spent. The push hop is
## added on top. All of it on the Sprite child, never on this node.
func _update_body() -> void:
	var body := _sprite as Sprite2D
	if body == null:
		return
	var offset := -_hop_offset
	if max_stamina > 0:
		var fraction := clampf(float(stamina) / max_stamina, 0.0, 1.0)
		var height := lerpf(TIRED_HEIGHT, 1.0, fraction)
		body.scale.y = _sprite_rest_scale.y * height
		offset += (1.0 - height) * body.get_rect().size.y * 0.5 * _sprite_rest_scale.y
		if fraction < WINDED_BELOW:
			var phase := Time.get_ticks_msec() / 1000.0 * TAU * BOB_HZ + get_instance_id() % 7
			offset += sin(phase) * BOB_HEIGHT
	body.position.y = _sprite_rest.y + offset
	# Spawn grace reads as a faded body.
	body.modulate.a = 0.5 if protected else 1.0
	# Stunned: reel from side to side until it wears off.
	if World.tick + World.tick_alpha < _reel_until:
		body.rotation = sin(Time.get_ticks_msec() / 1000.0 * TAU * REEL_HZ) * REEL_ANGLE
	else:
		body.rotation = 0.0


# --- World-only hooks. Do not call from anywhere else. ------------------------

func _world_place(new_id: int, at: Vector2i) -> void:
	id = new_id
	tile = at
	free_pos = Vector2(at)
	free_way = Vector2.ZERO
	# Nothing of its last place carried here (a respawn, a travel): no slide
	# being shown, no momentum (688 amended (6)).
	free_kick_path = PackedVector2Array()
	step_velocity = Vector2.ZERO
	step_until = -100000.0
	_from_tile = at
	_move_duration = 0
	_host_next.clear()  # 350 amended (1): nothing waits to be drawn from its last place.
	_host_to = UNKNOWN_TILE
	hp = max_hp
	stamina = max_stamina
	stunned_until_tick = 0
	next_move_tick = 0
	next_attack_tick = 0
	action_order = Order.NONE
	action_target = null
	spawned = true
	_world_listed = true


func _world_set_tile(to: Vector2i) -> void:
	tile = to
	if not _free_claiming:
		free_pos = Vector2(to)
		free_kick_path = PackedVector2Array()  # A slide being shown ends there (688 amended (2)).


func _world_set_facing(direction: Vector2i) -> void:
	facing = direction


## Render hint: the entity just went from [param from] to its current tile.
## On a host (350 amended (1)) a slide that comes while the one before is
## still being drawn, on the host's clock HOST_DRAW_DELAY_TICKS behind,
## waits its turn (_host_next); one of no length (a teleport) is shown at
## once and drops what waits.
func _world_slide_from(from: Vector2i, at_tick: float, duration: float) -> void:
	if duration > 0.0 and HOST_DRAW_DELAY_TICKS > 0.0 and not _mirroring and Net.is_authority() and _free_shown().is_empty() \
			and (not _host_next.is_empty() or _move_duration > 0.0 and World.tick + World.tick_alpha - HOST_DRAW_DELAY_TICKS < _move_tick + _move_duration):
		_host_next.append({"from": from, "to": tile, "tick": at_tick, "duration": duration})
		if _host_next.size() > HOST_NEXT_MAX:
			_host_next.pop_front()
		return
	_host_next.clear()
	_host_to = tile if duration > 0.0 else UNKNOWN_TILE
	_start_slide(from, at_tick, duration)


func _start_slide(from: Vector2i, at_tick: float, duration: float) -> void:
	_from_tile = from
	_from_pos = Vector2(from)
	_move_tick = at_tick
	_move_duration = duration
	# 655: a slide given straight (the host's own body, whose next step is
	# not known) is drawn straight.
	_prev_tile = UNKNOWN_TILE
	_bend_next = UNKNOWN_TILE
	_bend_decided = false


## Mirrors only: the body is about to strike from where its slides end (a
## wind-up's news, Client3D._on_winding): its last slide eases to a stop
## (_settling). Only then: a slide's next is often not known as its tail
## begins, and a walk eased on that guess stopped between its steps.
func settle_for_blow() -> void:
	var end := _slides_end()
	_settle_by = end if _mirroring and end > World.tick + World.tick_alpha - World.display_delay_ticks else -INF


## A mirror's last slide eased to a stop ("blows you can see" 2iii: a body
## stopping in the cell it strikes from slowed into it, not halted at full
## pace): as its last SETTLE_TAIL begins it is settled whether it eases out
## (a blow is wound up, settle_for_blow, and no slide waits to join on) or
## goes on at its pace; then never changed under way. [param t] of its time
## to where along it is drawn. Cosmetic: the slide's time and end are as
## before.
func _settling(to: Vector2i, t: float) -> float:
	if t > 1.0 - SETTLE_TAIL and not _settle_decided:
		_settle_decided = true
		_settle = absf(_move_tick + _move_duration - _settle_by) < 0.05 and _slides.is_empty() and to != _from_tile \
				and not _on_push_line(_from_tile, to) and _from_pos == Vector2(_from_tile)
	return _settled(t)


## [param t] along the slide shown, eased if it is settling (_settling): over
## its tail a cubic from its own pace to rest, at the same end and time (so,
## averaging its pace, it peaks at 4/3 of it a third in; never past the end).
func _settled(t: float) -> float:
	if not _settle or t <= 1.0 - SETTLE_TAIL:
		return t
	var u := (t - (1.0 - SETTLE_TAIL)) / SETTLE_TAIL
	return 1.0 - SETTLE_TAIL + SETTLE_TAIL * (u + u * u - u * u * u)


## 655: where the slide to [param to] at [param t] of its time is drawn
## with its corners rounded, and the way it points there: [position,
## tangent] in grid units; [] for a slide drawn straight: a push, one from
## off its cell's centre (a catch-up), a jump of more than a cell, or one
## with no corner known at either end. The bend at the end is settled as
## the tail begins (the next slide queued by then, joining straight on, or
## not) and never changes under way.
func _bent_step(to: Vector2i, t: float) -> Array:
	var delta := to - _from_tile
	if _present or _from_pos != Vector2(_from_tile) or maxi(absi(delta.x), absi(delta.y)) != 1:
		_bend_decided = false
		_bend_next = UNKNOWN_TILE
		return []
	var reach_out := bend_reach(to)
	if t > 1.0 - reach_out and not _bend_decided:
		_bend_decided = true
		_bend_next = _next_slide_to(to)
	if _prev_tile == UNKNOWN_TILE and _bend_next == UNKNOWN_TILE:
		return []
	var reach_in := bend_reach(_from_tile) if _prev_tile != UNKNOWN_TILE else 0.0
	return [bent_position(_prev_tile, _from_tile, to, _bend_next, t, reach_in, reach_out),
			bent_tangent(_prev_tile, _from_tile, to, _bend_next, t, reach_in, reach_out)]


## 655: the tile the next queued slide leads to, when it joins straight on
## from [param to] (a step of one cell, on the display clock, starting as
## the slide shown ends), else UNKNOWN_TILE.
func _next_slide_to(to: Vector2i) -> Vector2i:
	if _slides.is_empty():
		return UNKNOWN_TILE
	var slide: Dictionary = _slides[0]
	if slide.get("present", false) or slide.has("from_pos") or slide["from"] != to:
		return UNKNOWN_TILE
	if absf(float(slide["tick"]) - (_move_tick + _move_duration)) > 0.05:
		return UNKNOWN_TILE
	var delta: Vector2i = slide["to"] - to
	if maxi(absi(delta.x), absi(delta.y)) != 1:
		return UNKNOWN_TILE
	return slide["to"]


## 655: how far the bend round [param corner] reaches along the steps
## either side of it: half a step, or a quarter in a narrow way (a cell
## with a wall on any side: a 1-cell door edge), so the body keeps nearer
## the cell it is on.
static func bend_reach(corner: Vector2i) -> float:
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if not World.is_walkable(corner + side):
			return BEND_REACH_NARROW
	return BEND_REACH


## 655: where a body is on its step [param from] -> [param to] at
## [param t] of the step's time, its corners rounded: the first
## [param reach_in] of the step runs the bend round from (coming from the
## step before, [param prev]), the last [param reach_out] the bend round
## to (going on toward [param next]). Each bend is a quadratic with the
## cell's centre as its control point, from the reach point on one step
## to the reach point on the other, timed on each step's own time, so
## every reach point is crossed when the straight line would cross it:
## arrival times stay the server's, and a straight run is the straight
## line at the straight pace. UNKNOWN_TILE at either end, or a reach of 0,
## leaves that end straight. In grid units.
static func bent_position(prev: Vector2i, from: Vector2i, to: Vector2i, next: Vector2i, t: float,
		reach_in := BEND_REACH, reach_out := BEND_REACH) -> Vector2:
	var a := Vector2(from)
	var b := Vector2(to)
	reach_in = capped_reach(Vector2(prev), a, b, reach_in) if prev != UNKNOWN_TILE else 0.0
	reach_out = capped_reach(a, b, Vector2(next), reach_out) if next != UNKNOWN_TILE else 0.0
	if prev != UNKNOWN_TILE and reach_in > 0.0 and t < reach_in:
		return _bend_point(Vector2(prev), a, b, reach_in, 0.5 + t / (2.0 * reach_in))
	if next != UNKNOWN_TILE and reach_out > 0.0 and t > 1.0 - reach_out:
		return _bend_point(a, b, Vector2(next), reach_out, (t - 1.0 + reach_out) / (2.0 * reach_out))
	return a.lerp(b, t)


## 655: the way the body points on that step at [param t]: a unit vector
## in grid units along the bend's tangent, else along the step.
static func bent_tangent(prev: Vector2i, from: Vector2i, to: Vector2i, next: Vector2i, t: float,
		reach_in := BEND_REACH, reach_out := BEND_REACH) -> Vector2:
	var a := Vector2(from)
	var b := Vector2(to)
	var tangent := b - a
	reach_in = capped_reach(Vector2(prev), a, b, reach_in) if prev != UNKNOWN_TILE else 0.0
	reach_out = capped_reach(a, b, Vector2(next), reach_out) if next != UNKNOWN_TILE else 0.0
	if prev != UNKNOWN_TILE and reach_in > 0.0 and t < reach_in:
		tangent = _bend_slope(Vector2(prev), a, b, reach_in, 0.5 + t / (2.0 * reach_in))
	elif next != UNKNOWN_TILE and reach_out > 0.0 and t > 1.0 - reach_out:
		tangent = _bend_slope(a, b, Vector2(next), reach_out, (t - 1.0 + reach_out) / (2.0 * reach_out))
	return tangent.normalized() if not tangent.is_zero_approx() else (b - a).normalized()


## 655 amended: [param reach] round [param centre], coming from
## [param before] and going on to [param after], cut so the corner is never
## cut by more than a quarter cell. The bend's apex lies reach / 4 of the
## turn (the step out less the step in) from the centre: 0.18 cells at a
## right angle and 0.25 at a reversal with the half-step reach, but 0.35
## at a diagonal reversal, where the body left its cell.
static func capped_reach(before: Vector2, centre: Vector2, after: Vector2, reach: float) -> float:
	var turn := (after - centre) - (centre - before)
	if turn.length_squared() < 0.0001:
		return reach
	return minf(reach, 1.0 / turn.length())


## The quadratic round [param centre], from [param reach] of the way back
## toward [param before] to [param reach] of the way on toward
## [param after], at [param u] (0..1); and its slope there.
static func _bend_point(before: Vector2, centre: Vector2, after: Vector2, reach: float, u: float) -> Vector2:
	var p0 := centre.lerp(before, reach)
	var p2 := centre.lerp(after, reach)
	var v := 1.0 - u
	return p0 * (v * v) + centre * (2.0 * u * v) + p2 * (u * u)


static func _bend_slope(before: Vector2, centre: Vector2, after: Vector2, reach: float, u: float) -> Vector2:
	var p0 := centre.lerp(before, reach)
	var p2 := centre.lerp(after, reach)
	return (centre - p0) * (2.0 * (1.0 - u)) + (p2 - centre) * (2.0 * u)


func _world_note_exertion(on_tick: int) -> void:
	_exerted_tick = on_tick


func _world_note_moved(on_tick: int) -> void:
	if _moved_tick != on_tick:
		_moved_tick = on_tick
		_moved_tiles = 0
	_moved_tiles += 1
	# One tile is a step. More than one in a tick is being thrown.
	if _moved_tiles > 1:
		_exerted_tick = on_tick


## Pushed from [param from] to here, drawn sliding from [param at_tick] for
## [param duration] ticks; [param by_peer] is the shover's player's peer
## (0 for anything else). The clients get all of it, so each draws the same
## slide, and the shover's draws it at once.
func _world_pushed(tiles: int, lofted: bool, toss: bool, from: Vector2i, at_tick: float,
		duration: float, by_peer: int) -> void:
	_lofted = lofted
	tossed = toss
	_note_pushed(from, tile)
	pushed.emit(tiles)
	for peer in viewers():
		_net_pushed.rpc_id(peer, tiles, lofted, toss, from, tile, at_tick, duration, by_peer)


func _world_impacted(amount: int, against: StringName) -> void:
	impacted.emit(amount, against)
	for peer in viewers():
		_net_impacted.rpc_id(peer, amount, against)


func _world_damaged(amount: int, cause: StringName) -> void:
	damaged.emit(amount)
	struck.emit(amount, cause)
	for peer in viewers():
		_net_struck.rpc_id(peer, amount, cause)


func _world_swung(direction: Vector2i) -> void:
	swung.emit(direction)
	for peer in viewers():
		_net_swung.rpc_id(peer, direction)


func _world_shot(to: Vector2, struck: StringName) -> void:
	shot.emit(to, struck)
	for peer in viewers():
		_net_shot.rpc_id(peer, to, struck)


func _world_lobbed(to: Vector2i, ticks: int, radius: float, falls: PackedVector2Array) -> void:
	lobbed.emit(to, ticks, radius, falls)
	for peer in viewers():
		_net_lobbed.rpc_id(peer, to, ticks, radius, falls)


func _world_hurled(item_id: String, to: Vector2i) -> void:
	hurled.emit(item_id, to)
	for peer in viewers():
		_net_hurled.rpc_id(peer, item_id, to)


func _world_guarded(broken: bool) -> void:
	guarded.emit(broken)
	for peer in viewers():
		_net_guarded.rpc_id(peer, broken)


func _world_stunned(until_tick: int, ticks: int, cause: StringName = &"") -> void:
	stunned_until_tick = until_tick
	stun_cause = cause
	stun_cause_tick = World.tick
	_reel_until = until_tick
	stunned.emit(ticks, cause)
	for peer in viewers():
		_net_stunned.rpc_id(peer, ticks, cause)


func _world_bashed(direction: Vector2i, by: NodePath) -> void:
	bashed.emit(direction, by)
	for peer in viewers():
		_net_bashed.rpc_id(peer, direction, by)


func _world_remove() -> void:
	spawned = false
	_world_listed = false


# --- Client mirror ------------------------------------------------------------

## Called by World.mirror_add on a client.
func _mirror_attach() -> void:
	_mirror_rest()
	spawned = true


## Draw the mirror standing on its tile, with no slide shown or waiting.
func _mirror_rest() -> void:
	_from_tile = tile
	_from_pos = Vector2(tile)
	_to_tile = tile
	_move_duration = 0.0
	_present = false
	_slides.clear()


## The slide just taken from the queue (_from_pos.._to_tile from
## _move_tick for _move_duration), on the display clock at [param shown]:
## late (it waited for the one before, or a burst of changes came at once
## after a delay on the way), it starts now from where the body is drawn,
## and is drawn faster to end when it would have, but at no more than
## CATCH_UP_SPEED times its pace; the lag left is made up by the slides
## after it. On time, it is drawn as it is. [param here]: where the body
## is at [param shown] by the slide before.
func _catch_up(shown: float, here: Vector2) -> void:
	var late := shown - _move_tick
	if late <= 0.0:
		return
	var own := _from_pos.distance_to(Vector2(_to_tile)) / (_move_duration * World.TICK_DT) if _move_duration > 0.0 else 0.0
	_from_pos = here
	_move_duration = maxf(_move_duration - late, _move_duration / CATCH_UP_SPEED)
	_move_tick = shown
	_hurried_tick = _move_tick
	_hurried_duration = _move_duration
	_hurried_pace = own


## A replicated tile arrived.
func _mirror_tile_changed(old: Vector2i) -> void:
	World.mirror_changed()
	if tile == _guess_confirmed:
		# The push's word came first and confirmed the guess being shown.
		_guess_confirmed = Vector2i(-9999, -9999)
		return
	if not _guess.is_empty():
		var guessed: Vector2i = _guess["to"]
		_guess = {}
		if tile == guessed:
			# Right: the guess being shown is the push; its word changes nothing.
			_guess_confirmed = tile
			return
	if not _pending_push.is_empty() and _pending_push["to"] == tile:
		# Thrown: the server said so before the tile came, with its timing.
		var push := _pending_push
		_pending_push = {}
		push["from"] = old
		_show_push(push)
		return
	# Interpolate: slide from the old tile, starting when the display clock
	# reaches the tick this arrived in. Until then the slide before it plays
	# out; replacing it here would cut every step short and jump to its end.
	# The client is not told why the entity moved, so the slide length comes
	# from the size of the jump (one step, or a push).
	var delta := tile - old
	var steps := maxi(absi(delta.x), absi(delta.y))
	# A step that follows straight on from the one before starts where it
	# ends, not on the tick it arrived in: the server takes a 2.5-tick step
	# on a whole tick, and the walk would otherwise stutter by the fraction.
	var start := float(World.tick)
	var previous_end := _move_tick + _move_duration
	if not _slides.is_empty():
		previous_end = _slides.back()["tick"] + _slides.back()["duration"]
	var duration := World.step_ticks(self, delta, old) if steps == 1 else float(clampi(steps, 1, 3))
	var previous_present: bool = _slides.back().get("present", false) if not _slides.is_empty() else _present
	if steps == 1 and previous_end > start - 1.0 and previous_end < start + 1.0:
		start = previous_end
	elif steps == 1 and previous_end > start + 1.0 and not previous_present:
		# The server moved it a cell faster than its own step takes to draw
		# (a rush or a charge: a cell a tick, decision 604), so the slide
		# before this would still be playing when this one is due, and
		# every cell after would wait its turn, the whole run drawn at half
		# the body's step at best (_catch_up): a draugr's rush arrived on
		# screen a second after its blow. Paced by arrival instead
		# (decision 646): the slide before ends at this arrival's tick
		# (hurried on from where it is drawn, never a jump), and this one
		# takes the gap since the last arrival, a tick at least.
		var previous_tick: float = _slides.back()["tick"] if not _slides.is_empty() else _move_tick
		var gap := maxf(start - previous_tick, 1.0)
		if not _slides.is_empty():
			_slides.back()["duration"] = gap
			start = previous_tick + gap
		elif _move_duration > 0.0:
			var shown := _drawn_shown if is_finite(_drawn_shown) else World.tick + World.tick_alpha - World.display_delay_ticks
			_from_pos = Iso.local_to_grid(position)
			_move_duration = maxf(previous_tick + gap - shown, 0.5)
			_move_tick = shown
			start = _move_tick + _move_duration
		duration = minf(duration, gap)
	_slides.append({"from": old, "to": tile, "tick": start, "duration": duration})


## Seconds till the drawn body reaches the end of its slides (the one on
## screen and those waiting), on the display clock: a mirror's, or a host's
## HOST_DRAW_DELAY_TICKS behind (350 amended (1)); 0 when it is drawn
## standing, and for a free body. Cosmetic: a blow's wind-up waits for it
## (Client3D._strike).
func arriving_in() -> float:
	if _mirroring:
		return maxf(_slides_end() - (World.tick + World.tick_alpha - World.display_delay_ticks), 0.0) * World.TICK_DT
	if HOST_DRAW_DELAY_TICKS <= 0.0 or not Net.is_authority() or not _free_shown().is_empty():
		return 0.0
	var end := _move_tick + _move_duration
	for slide: Dictionary in _host_next:
		end = maxf(end, float(slide["tick"]) + float(slide["duration"]))
	return maxf(end - (World.tick + World.tick_alpha - HOST_DRAW_DELAY_TICKS), 0.0) * World.TICK_DT


## Mirrors only: the display tick the slide shown and those waiting end at.
func _slides_end() -> float:
	var end := _move_tick + _move_duration
	for slide: Dictionary in _slides:
		end = maxf(end, float(slide["tick"]) + float(slide["duration"]))
	return end


## Tile the sprite is drawn on, which for a free body may be ahead of
## [member tile].
func shown_tile() -> Vector2i:
	return Iso.local_to_tile(position)


## Whether this is the body this client plays (703: what the own-body
## prediction once marked).
func _own_body() -> bool:
	return owner_peer != 0 and owner_peer == Net.local_id


# Cosmetic only: they replay feedback, they carry no sim state.
@rpc("authority", "call_remote", "reliable")
func _net_pushed(tiles: int, lofted: bool, toss: bool, from: Vector2i, to: Vector2i, at_tick: float,
		duration: float, by_peer: int) -> void:
	_lofted = lofted
	tossed = toss
	var guessed: Vector2i = Vector2i(-9999, -9999) if _guess.is_empty() else _guess["to"]
	_guess = {}
	if to == _guess_confirmed or to == guessed:
		# The guess being shown was right: on with it, the knock already
		# under way. Its tile, if still to come, changes nothing either.
		_note_pushed(from, to)
		_guess_confirmed = to if tile != to else Vector2i(-9999, -9999)
		return
	if guessed != Vector2i(-9999, -9999):
		print("[net] shove guess: %s guessed %s, server has %s" % [name, guessed, to])
	_note_pushed(from, to)
	pushed.emit(tiles)
	if not _mirroring or tiles <= 0:
		if guessed != Vector2i(-9999, -9999):
			_take_back_guess()
		return
	var push := {"from": from, "to": to, "tick": at_tick, "duration": duration,
		"present": by_peer == multiplayer.get_unique_id() or _own_body()}
	if tile != to:
		# The tile comes after: the slide waits for it (_mirror_tile_changed).
		_pending_push = push
		return
	# The tile came first and its slide was guessed from the jump: the
	# server's timing goes on it.
	if not push["present"]:
		for slide: Dictionary in _slides:
			if slide["to"] == to:
				slide["tick"] = at_tick
				slide["duration"] = duration
				return
	if push["present"] or (_to_tile == to and _from_tile == from):
		push["from"] = _from_tile if _to_tile == to else from
		_show_push(push)


## Client: the local player's shove will throw this body to [param to]:
## shown now, over [param duration] ticks, as if the server had said so.
## Its word (the push, the tile) confirms it, or puts it where the server
## did; none by Net.rtt_ticks() and two ticks more, and it slides back.
func guess_knock(to: Vector2i, duration: float) -> void:
	if not _mirroring or _own_body() or to == tile:
		return
	tossed = false
	_lofted = false
	_note_pushed(tile, to)
	pushed.emit(World.distance(tile, to))
	var now := World.tick + World.tick_alpha
	_guess = {"to": to, "until": now + Net.rtt_ticks() + 2.0}
	_slides.clear()
	_slides.append({"from": tile, "to": to, "tick": now, "duration": duration, "present": true,
		"from_pos": Iso.local_to_grid(position)})
	_present = false


## A guessed knock nobody confirmed: back to the tile, from wherever it is.
func _take_back_guess() -> void:
	if not _guess.is_empty():
		print("[net] shove guess: %s guessed %s, no push came: taken back" % [name, _guess["to"]])
	_guess = {}
	push_shown = PushShown.OVER
	_slides.clear()
	_slides.append({"from": _to_tile, "to": tile, "tick": World.tick + World.tick_alpha, "duration": 2.0,
		"present": true, "from_pos": Iso.local_to_grid(position)})
	_present = false


## Shows [param push] ({from, to, tick, duration, present}): a present one
## at once, from wherever the body is drawn, dropping what was waiting (the
## steps before it, already past for the server); any other in its turn on
## the display clock, as the server timed it.
func _show_push(push: Dictionary) -> void:
	var slide := {"from": push["from"], "to": push["to"], "tick": push["tick"], "duration": push["duration"]}
	if push["present"]:
		slide["present"] = true
		slide["tick"] = World.tick + World.tick_alpha
		slide["from_pos"] = Iso.local_to_grid(position)
		_slides.clear()
		_present = false
	elif _to_tile == push["to"] and _from_tile == push["from"]:
		# Already being shown, guessed: retimed in place.
		_move_tick = push["tick"]
		_move_duration = push["duration"]
		return
	_slides.append(slide)


@rpc("authority", "call_remote", "reliable")
func _net_impacted(amount: int, against: StringName) -> void:
	impacted.emit(amount, against)


@rpc("authority", "call_remote", "reliable")
func _net_struck(amount: int, cause: StringName) -> void:
	struck.emit(amount, cause)


@rpc("authority", "call_remote", "reliable")
func _net_stunned(ticks: int, cause: StringName) -> void:
	_reel_until = World.tick + ticks
	stun_cause = cause  # Before stunned fires (379 amended): a view reads it there.
	stunned.emit(ticks, cause)


@rpc("authority", "call_remote", "reliable")
func _net_bashed(direction: Vector2i, by: NodePath) -> void:
	bashed.emit(direction, by)


@rpc("authority", "call_remote", "reliable")
func _net_swung(direction: Vector2i) -> void:
	swung.emit(direction)


@rpc("authority", "call_remote", "reliable")
func _net_shot(to: Vector2, struck: StringName) -> void:
	shot.emit(to, struck)


@rpc("authority", "call_remote", "reliable")
func _net_lobbed(to: Vector2i, ticks: int, radius: float, falls: PackedVector2Array) -> void:
	lobbed.emit(to, ticks, radius, falls)


@rpc("authority", "call_remote", "reliable")
func _net_hurled(item_id: String, to: Vector2i) -> void:
	hurled.emit(item_id, to)


@rpc("authority", "call_remote", "reliable")
func _net_guarded(broken: bool) -> void:
	guarded.emit(broken)


func _world_winding(direction: Vector2i, ticks: int) -> void:
	winding.emit(direction, ticks)
	for peer in viewers():
		_net_winding.rpc_id(peer, direction, ticks)


@rpc("authority", "call_remote", "reliable")
func _net_winding(direction: Vector2i, ticks: int) -> void:
	winding.emit(direction, ticks)


## A caption 8 world px tall. Fonts are rasterised at the viewport's
## scale, not the camera's, so the label is set in a font the camera zoom
## times larger and scaled back down, to come out sharp on screen.
func _make_caption(text: String, y: float, color: Color) -> Label:
	var caption := Label.new()
	var camera := get_viewport().get_camera_2d() if is_inside_tree() else null
	var zoom := camera.zoom.x if camera != null else 1.0
	caption.text = text
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", roundi(8 * zoom))
	caption.add_theme_color_override("font_color", color)
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	caption.add_theme_constant_override("outline_size", roundi(2 * zoom))
	caption.size = Vector2(120, 12) * zoom
	caption.scale = Vector2.ONE / zoom
	caption.position = Vector2(-60, y)
	caption.z_index = 5
	add_child(caption)
	return caption


# --- Feedback visuals ---------------------------------------------------------

func _on_pushed(_tiles: int) -> void:
	if _sprite == null:
		return
	if _hop != null:
		_hop.kill()
	_hop_offset = 0.0
	_hop = create_tween()
	var height := LOFT_HEIGHT if _lofted else HOP_HEIGHT
	var stretch := 1.8 if _lofted else 1.0
	_hop.tween_property(self, "_hop_offset", height, 0.08 * stretch) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_hop.tween_property(self, "_hop_offset", 0.0, 0.12 * stretch) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _on_impacted(_amount: int, _against: StringName) -> void:
	_flash_pending = true


func _on_damaged(_amount: int) -> void:
	_start_hurt_fade()


## Impact flash: overbright for exactly one rendered frame, then the hurt fade.
func _update_flash() -> void:
	if _sprite == null:
		return
	if _flash_pending:
		_flash_pending = false
		_flash_showing = true
		if _fade != null:
			_fade.kill()
		_sprite.self_modulate = IMPACT_FLASH
	elif _flash_showing:
		_flash_showing = false
		_sprite.self_modulate = Color.WHITE
		if _hurt_after_flash:
			_hurt_after_flash = false
			_start_hurt_fade()


func _start_hurt_fade() -> void:
	if _sprite == null:
		return
	# Never cut the one-frame impact flash short; fade once it has shown.
	if _flash_pending or _flash_showing:
		_hurt_after_flash = true
		return
	if _fade != null:
		_fade.kill()
	_sprite.self_modulate = HURT_TINT
	_fade = create_tween()
	_fade.tween_property(_sprite, "self_modulate", Color.WHITE, 0.25)
