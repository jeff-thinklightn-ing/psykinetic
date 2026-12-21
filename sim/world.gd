extends Node
## Authoritative grid simulation (autoload "World").
##
## Owns terrain and tile occupancy, runs the fixed 10 Hz tick, and is the only
## code allowed to move entities. Every mutation is gated behind
## Net.is_authority(), which is multiplayer.is_server() for anything that was
## not launched as a client. See docs/design.md.
##
## On a client nothing here simulates. World is then a read-only mirror: the
## tick arrives by RPC, entities arrive through MultiplayerSpawner /
## MultiplayerSynchronizer, and occupancy is rebuilt from their tiles. The
## mirror_* functions are the only writers and refuse to run on the server.
##
## Zones: the server holds every loaded map as a Zone (zones), and World
## works on one at a time (zone, switched by enter): terrain, doors,
## entities, occupancy, fields and the tick are the zone's. step() runs each
## awake zone in turn; an order from a client is carried out in the zone of
## the entity it is for. Outside those, the zone is the one the local
## player is in (home), so a host's view and input see their own zone. A
## client has the one zone its player is in, and never switches.

signal ticked(tick: int)
signal entity_moved(entity: GridEntity, from: Vector2i, to: Vector2i)
## [param cause] is &"attack", &"shot", &"impact" or &"fire".
signal entity_damaged(entity: GridEntity, amount: int, source: GridEntity, cause: StringName)
signal entity_pushed(entity: GridEntity, by: GridEntity, direction: Vector2i, tiles: int, impact: int, stopped_by: String)
## A blow's push resolved (apply_blow, decision 592): [param result]'s
## moved, distance, cells, stopped_by, impact_damage, struck, knocked_down
## and speed, for combat's hit-stop, sound and stagger. Server only.
signal blow_resolved(source: GridEntity, target: GridEntity, result: Dictionary)
## A seam struck with a tool (decision 769): [param uid] the sack
## it gave, 0 for a blow that only wore it. Server only.
signal seam_mined(seam: Seam, by: GridEntity, uid: int)
## A seam struck with no tool, or spent: the blow rang off it. Server only.
signal seam_rang(seam: Seam, by: GridEntity)
## A lunge resolved (lunge, decision 596): [param result]'s cells, stopped_by,
## struck and impact_damage. Server only.
signal lunge_resolved(entity: GridEntity, result: Dictionary)
## A rush ended (rush, decision 604) for [param reason] ("arrived", "blow",
## "knocked", "brace", "body", "wall", "stunned") at [param at]; [param
## result] as lunge_resolved's. Every reason but "arrived" is an
## interruption. Server only.
signal rush_ended(entity: GridEntity, reason: String, at: Vector2i, result: Dictionary)
## A sweep resolved (sweep, decision 605): each struck body's {body, result}.
## Server only.
signal swept(source: GridEntity, struck: Array)
## A thing thrown down a line (hurl, decision 606) by [param by], landed at
## [param to], [param hit] the body it struck or null. Server only (the
## views hear it through GridEntity.hurled).
signal hurled(by: GridEntity, item_id: String, to: Vector2i, hit: GridEntity)
## A body launched (launch, decision 598): [param result] as
## blow_resolved's. Server only.
signal launched(by: GridEntity, body: GridEntity, result: Dictionary)
signal entity_despawned(entity: GridEntity)
## Reduced to 0 hp by [param cause] (&"attack", &"shot", &"impact", &"fire"), just
## before it is removed.
signal entity_died(entity: GridEntity, cause: StringName)
## [param player] won a fight (804, combat's side; ui's visible rewards):
## the last foe it was fighting fell or broke and ran, none other still on
## it. [param at] the cell it ended at; [param beaten] each foe beaten, as
## {name, fled, hard} (_fight_beaten). Main makes it a "deed" reward.
signal fight_won(player: Player, at: Vector2i, beaten: Array)
## A named enemy's moment for npc's memory of it (decision 716): [param kind]
## met, fought, killed_by, killed, fled_from (with [param player_id], a
## player's id) or rose ("" for nobody).
signal named_event(named_id: String, kind: String, player_id: String)
## Beaten down and spared (spared): left at 1 hp, taken by [param by] (a
## raid group's id), not killed. Whoever keeps it (Main, a companion's
## record) takes it off the map.
signal entity_taken(entity: GridEntity, by: String)
## Beaten down and downed (downed, decision 544): a blessed body left at 1
## hp, lying for [param ticks] in which a blessed hand may bring it back
## (try_channel); then it dies as ever (cause &"bled").
signal entity_downed(entity: GridEntity, source: GridEntity, ticks: int)
## A channel (try_channel, decision 544): [param by] began bringing back the
## downed [param body] (&"started"), did (&"done"), or was broken off
## (&"broken"). Server only.
signal channel_changed(by: GridEntity, body: GridEntity, state: StringName)
## [param each] fell asleep: nobody is in it now (World.step).
signal zone_slept(each: Zone)
## [param each] woke: someone came into it (World.step).
signal zone_woke(each: Zone)
## A door opened, closed, was damaged or broke; [param by] did it.
signal door_changed(door: Door, by: GridEntity)
## A door came, or its open or hp changed, on this peer (the server's
## change or a replicated one): views redraw that door.
signal door_shown(door: Door)
## Something went into or out of [param entity]'s slots (try_transfer,
## set_slots). Server only.
signal slots_changed(entity: GridEntity)
## The things on [param cell] of zone [param zone_name] (the one World is
## in) changed: something put down, spilt or thrown there (from
## [param thrown_from], else NO_CELL), or taken away. Main keeps its
## GroundPile; economy banks what lands on stockpile ground. Server only.
signal ground_changed(zone_name: String, cell: Vector2i, thrown_from: Vector2i)
## A player's gold changed (add_gold, a sale, a purchase): Main tells their
## client. Server only.
signal gold_changed(player_id: String, gold: int)
## [param by] traded at [param shop] (or was refused, [param why] said):
## Main sends them the shop again. Server only.
## A player put a thing into a resident's hands (try_transfer): a gift (decision 443).
signal handed(by: GridEntity, to: GridEntity, item: String, uid: int)
signal traded(by: GridEntity, shop: GridEntity, why: String)
## A player (or their companion) handed [param count] of [param what] in at
## stockpile [param place] (804, economy's side): a raw good as its resource
## ([param raw]), gear as its item id with [param short], how short the town
## was of it before (Economy.short_of); [param paid] the gold paid for it,
## [param owed] what the town came to owe them for it, [param depot] true at
## a depot. Main thanks them once a hand-in (Main._thank_hand_ins).
signal handed_in(place: String, player_id: String, what: String, count: int, raw: bool, short: float, paid: int, depot: bool)
## A move of things between slots refused for the armour slot's rule
## (decision 622): [param why] is said to whoever moved them (Main).
signal slot_refused(by: GridEntity, why: String)
## Player [param by] collected at temple counter [param counter] a thing held
## for them because the chests it lay in were taken away (734 amended (7)):
## the priest says where it came from (Main, economy.json "kept").
signal collected_returned(by: GridEntity, counter: GridEntity)
## A GroundPile came, changed or went, for the views (any peer).
signal pile_shown(pile: GroundPile)
## Bandaging (try_bandage): [param by] began on [param patient] (state
## &"started"), finished (&"done": it mends from now), was broken off
## (&"interrupted"), or the mending ended (&"mended", by null). Server only.
signal bandage_changed(by: GridEntity, patient: GridEntity, state: StringName)
## A buff ([param kind], Items.BUFF_KINDS) on [param entity] began
## (&"started"), was topped up (&"renewed") or wore off (&"faded"): for
## companions to mention, and the views.
signal buff_changed(entity: GridEntity, kind: String, state: StringName)
## [param by] let a drawn bow go at [param at], drawn [param strength] (0
## to 1, World.draw_of): for combat to shoot (decision 329).
## [param by] let its drawn bow go at [param angle] (radians on the grid)
## with its draw at [param step] (the verb's steps; decision 583).
signal loosed(by: GridEntity, angle: float, step: int)
## A bow held at full draw till the holder's stamina ran out (decision 669):
## let down, nothing loosed.
signal draw_given_up(by: GridEntity)
## [param by]'s lob (decision 677) came down on [param cell], striking
## [param hit] (null for none).
signal lob_landed(by: GridEntity, cell: Vector2i, hit: GridEntity)
signal pile_gone(pile: GroundPile)
## [param target]'s guard met a blow or a shot from [param source]
## (decision 340): taken on it, or [param broken] by it.
signal guard_met(target: GridEntity, source: GridEntity, broken: bool)
## [param by] bashed [param target] with its shield (decision 379):
## [param opened], the target's guard was up and is open now.
signal shield_bashed(by: GridEntity, target: GridEntity, opened: bool)
## [param target], winding a move marked to be flanked (its telegraph's
## flank), was struck from behind by [param source] and staggered, the move
## lost (780, combat's side): for the mover's AI, its sound, companions.
## Server only.
signal flanked(target: GridEntity, source: GridEntity, telegraph_id: int)
## [param target] was knocked down by [param source]'s blow (decision 343).
signal knocked_down(target: GridEntity, source: GridEntity)
## [param holder]'s braced spear stopped [param charger]'s charge (decision
## 344).
signal braced_against(holder: GridEntity, charger: GridEntity)
## A thing in [param entity]'s slot took its name for life (decision 365):
## [param text] as it reads ("Wren's dagger").
signal item_named(entity: GridEntity, uid: int, text: String)
## A named thing is kept from its namer (decision 370) by [param entity],
## or is back with its namer ([param kept] false).
signal item_kept(entity: GridEntity, uid: int, kept: bool)
## [param uid] went from [param from]'s hands to [param to]'s (a player, a
## companion: "given" in its history); a companion's card takes a gift
## between her and her player as a fact (293 amended).
signal item_given(from: GridEntity, to: GridEntity, uid: int)
## [param uid], in [param entity]'s hands, grew (decision 417): [param mark]
## "bane", "grudge" or "avenged", against [param kind].
signal item_grew(entity: GridEntity, uid: int, mark: String, kind: String)
## [param by] took up the bundle [param taken] and put down the one it held,
## [param left], in its place (decision 375).
signal bundle_swapped(by: GridEntity, taken: int, left: int)
## The fixed heat and light changed (the map, a door): views that draw
## them redraw.
signal fields_changed_signal
## A player's command that is not a move, attack or shove: (name, args), for
## Main to act on. "say" {text} is chat.
signal command_received(entity: GridEntity, command: String, args: Dictionary)
## A walking step into [param occupant] was refused: it would not be pushed.
signal entity_bumped(mover: GridEntity, occupant: GridEntity, direction: Vector2i)
## Server: a move by [param entity] that failed because the cell ahead is
## no floor (a wall's far side, void, off the map): an edge link's trigger.
signal walked_off(entity: GridEntity, direction: Vector2i)
## A player's step onto a level link's cell refused (someone stood on it):
## Main takes the link all the same (decision 571).
signal link_bumped(entity: GridEntity, at: Vector2i)
## A step into a burial niche's edge (niche_edges) refused by it: a press
## on the niche (608: the hidden door is found so; Main says what gives).
signal niche_pressed(entity: GridEntity, key: Vector3i)
## A step refused by a shut door [param entity] may not open (locked, no
## key): a press on it (the Umbrage crypt follow-up: the Hall's door, held
## by the dead, says why to a player walking into it; Main says what).
signal door_pressed(entity: GridEntity, door: Door)
## An attack or a swing at air: [param direction] is where it went.
signal entity_swung(entity: GridEntity, direction: Vector2i)

const TICK_RATE := 10
const TICK_DT := 1.0 / TICK_RATE
## Ticks run per frame at most; beyond this the sim slows down instead of spiralling.
const MAX_CATCHUP_TICKS := 5
## How often a monster thinks, by how far it is from the nearest player or
## companion in its zone (Chebyshev tiles): NEAR (within the view's widest
## reach, Client3D.ZOOM_MAX) every tick, MID every MID_EVERY_TICKS (staggered by id), FAR not
## at all: the world tick moves it on instead (_world_tick). A monster with
## a target (a fight) is always NEAR, wherever it is. Each monster's tier is looked at again every TIER_EVERY_TICKS.
## With nobody standing in the zone (a player dead, waiting to respawn) it
## is measured from where they last stood; a zone that has never had anyone
## (a test room) thinks at the full rate everywhere.
enum Tier { NEAR, MID, FAR }
const NEAR_TILES := 22
const MID_TILES := 60
const MID_EVERY_TICKS := 4
const TIER_EVERY_TICKS := 5
const WAKE_SPREAD_TICKS := 20
## Beyond this many tiles of every player and companion a monster is on
## nobody's screen (the view's widest reach is 24 to 28): idling there it
## walks only straight (Monster._idle_step), with no search for a way.
const VIEW_TILES := 30
## The world tick: every so many steps, every zone, awake or asleep, moves
## its far monsters (all of them, asleep) on by that much time in one go
## (Monster._world_tick: real walks at their pace, no hits). It runs with
## nobody connected too. Its work is cut in WORLD_TICK_SLICES, a monster
## in each by id, one slice every WORLD_TICK_STEPS / WORLD_TICK_SLICES
## steps; a slice's monsters are queued, and each step goes through the
## queue for WORLD_TICK_BUDGET_USEC at most, each monster moved on by the
## time since its own last world tick: many walks owed at once (a fight's
## worth of monsters walking back) wait their turn rather than hold up a
## step.
const WORLD_TICK_STEPS := 300
const WORLD_TICK_SLICES := 10
const WORLD_TICK_BUDGET_USEC := 2000
## How many plans that take several searches (a patrol's own loop) are
## worked out in one step, all zones together (take_plan): a crowd that
## comes near at once (players arriving) plans over a few steps, not in
## one.
const PLANS_PER_STEP := 8
## A world tick's walk looks at most this many tiles for each tile it
## could walk in its time (World.walk).
const WALK_SEARCH_PER_STEP := 8
## Orthogonals first so ties in pathfinding prefer straight steps.
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1),
]
const FIRE_DAMAGE := 2
## A creature burns where the heat (Fields) is at least this: in fire, or
## hemmed in by it. A fire cell alone gives Fields.FIRE.heat.
const HEAT_BURN := 9.0
## The eight compass points, clockwise from north.
const COMPASS: Array[String] = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
## A body pushed off a ledge takes this much impact per level it falls:
## fall_hp_per_level's default (decision 783; levels/physics.json's).
const FALL_IMPACT_PER_LEVEL := 3
## Clamp on mover_mass / target_mass when scaling push travel and impact.
const MASS_RATIO_MIN := 0.5
const MASS_RATIO_MAX := 1.5
## A pushed body is drawn sliding this many ticks a tile, at most
## MAX_PUSH_SLIDE_TICKS: slow enough to read as being thrown. The sim moves
## it at once; only the drawing and the stun after it wait.
const PUSH_SLIDE_TICKS_PER_TILE := 2
const MAX_PUSH_SLIDE_TICKS := 6
## NET_DISPLAY_DELAY_TICKS: how far in the past a client draws everything it
## does not predict, so a replicated tile change is in hand before its slide
## has to begin: 150 ms, room for a link's latency and jitter (decision 161).
const NET_DISPLAY_DELAY_TICKS := 1.5
## The live value: settings.cfg's display_delay_ms overrides the default.
var display_delay_ticks := NET_DISPLAY_DELAY_TICKS
## A client's display clock (ticks) runs at the tick rate on its own, and
## each server tick as it arrives says how far off it is: half of that is
## made up by running up to CLOCK_SLEW faster or slower, so a late or
## bunched packet neither freezes nor jumps what is drawn. More than a tick
## off (behind after a stall or a burst of lost ticks), it runs up to
## CLOCK_SLEW_FAR fast to catch up: what came due meanwhile is drawn
## faster in turn (GridEntity._catch_up), where setting the clock would
## jump every slide under way to its end. More than CLOCK_SNAP_TICKS off (a
## reconnect), it is set outright (decision 350).
const CLOCK_PULL := 0.5
const CLOCK_SLEW := 0.1
const CLOCK_SLEW_FAR := 0.5
const CLOCK_SNAP_TICKS := 10.0
## The display clock never runs more than this ahead of the last tick that
## came: with none coming (the server stalled, the link held them up) it
## waits, and what is drawn rests on what is known instead of running on
## to be set back, every slide under way jumping back with it, when the
## next tick comes (decision 350). Late ticks of up to 150 ms are inside it.
const CLOCK_LEAD_MAX := 2.5
## A diagonal step takes this many times the ticks of an orthogonal one, so
## world speed is roughly constant in every direction (a diagonal cell is
## sqrt(2) as long). Steps may take a fraction of a tick: the movement
## timer carries the fraction (see try_move), so a 2.5-tick step is
## taken on ticks 0, 3, 5, 8, 10... and drawn at its exact times.
const DIAGONAL_TICK_SCALE := 1.5
## A step into a ford (decision 505) takes this many times as long: wading.
const FORD_TICK_SCALE := 2.0
## Tall grass (decision 508): the cover of a cell of it standing (0..1;
## Senses reads cover_at), a step into it so many times as long, and a body
## of TRAMPLE_MASS or more stepping off it flattens it for TRAMPLE_DAYS
## (no cover, no slowing), standing again on the world tick after.
const TALL_GRASS_COVER := 0.7
const TALL_GRASS_TICK_SCALE := 1.25
const TRAMPLE_MASS := 40.0
const TRAMPLE_DAYS := 2.0
# Path costs are integers proportional to ticks. The +1 only breaks ties in
# favour of straight lines; fire is a detour worth five steps.
## What the terrain lets a walker who opens doors do across one step (see
## _path_step): not go, go, go through a door edge (open or not: its state
## is asked each time, a closed one costing PATH_DOOR_EXTRA), or, a
## diagonal past a door edge, whatever that door's state allows now (a
## closed one stops it), asked of the terrain each time.
enum { PATH_STEP_BLOCKED, PATH_STEP_OPEN, PATH_STEP_DOOR, PATH_STEP_ASK }
## find_path's heap keys: the order a tile was first opened in, in the low
## bits, under its f.
const PATH_ORDER_BITS := 24
const PATH_STEP_COST := 1000
const PATH_DIAGONAL_COST := int(PATH_STEP_COST * DIAGONAL_TICK_SCALE)
const PATH_DIAGONAL_EXTRA := 1
const PATH_FIRE_EXTRA := 5000
## The most cells a player's click route closes (decision 935): a click's
## cell is at most World.NEAR_TILES + Client3D.PAN_MAX (32) tiles off, and
## the worst way there that exists in any zone closes under half of this
## (click_route_test and click_route_far_test: the hills' 5,098); a cell
## walkable but walled off (a body in a doorway) stops here, not after the
## whole zone (the wilds' 49,777 cells, half a second a click on a laptop).
const CLICK_SEARCH_TILES := 12000
## The cost of a burning cell to those that keep off fire (decision 707,
## find_path's fire_extra: her heel, errands and Guide, a resident's walk
## by a Heel): forty steps, so she goes the long way round, yet not a
## wall: with no other way she crosses.
const PATH_FIRE_AVOID := 40000
## A closed door on the way costs a step: it is opened by walking into it.
const PATH_DOOR_EXTRA := PATH_STEP_COST

## Share of the shove force that a melee attack carries.
const ATTACK_FORCE_FACTOR := 0.5
## How far off a player can still get at their companion's pack (cells).
const COMPANION_REACH := 2
## Things on one cell of ground at most; more spill to the nearest cell with
## room, at most GROUND_SPILL away (put_on_ground).
const GROUND_PER_CELL := 4
const GROUND_SPILL := 3
## No cell: what put_on_ground gives when there is nowhere to put a thing.
const NO_CELL := Vector2i(-99999, -99999)
## The step a bow's lob reads (lob_radius, lob_circle_at, lob_aim) when none is named: the one drawn now.
const DRAWN_NOW := -2
## Throwing (try_throw): reach is THROW_PER_STRENGTH x strength / the square
## root of the weight, 1 to THROW_MAX cells; the thing flies as a hurl at
## throw_speed (606 amended).
const THROW_MAX := 6
## Bandaging (try_bandage): BANDAGE_TICKS to bandage, out of combat (no
## hostile within BANDAGE_SAFE cells, not hurt for BANDAGE_CALM_TICKS);
## then BANDAGE_HEAL hp come back, one every BANDAGE_REGEN_TICKS.
const BANDAGE_TICKS := 20
const BANDAGE_SAFE := 6
const BANDAGE_CALM_TICKS := 30
const BANDAGE_HEAL := 10
const BANDAGE_REGEN_TICKS := 10
const THROW_PER_STRENGTH := 0.5
## A thing put down or landing makes a thud monsters hear (Senses), a heavy
## one from THUD_HEAVY_KG.
const THUD_HEAVY_KG := 5.0
## A bow loosed is heard this far (World.shoot): a soft twang, the shooter's
## own cell its source.
const NOISE_BOW := 3
## A guard broken (decision 340): its holder stunned this long, and no
## raising a guard again until GUARD_BROKEN_TICKS have passed.
const GUARD_BREAK_STUN := 8
## 340 amended: a blow a raised shield takes whole throws its attacker back,
## stunned this long (cause &"guarded"): the shield-bearer's opening.
const SHIELD_RECOIL_STUN := 4
## Jeff's lost clicks (after v0.1.208): a free body stands this many ticks
## for a blow it lands, not its whole attack cycle; the cycle still gates
## its next blow.
const BLOW_STAND_TICKS := 2
## 340 amended: a lowered shield guards its arm's side (the holder's left)
## at this share of its raised absorb, over LOWERED_ARC 45-degree steps
## either side of it.
const LOWERED_ABSORB_SHARE := 0.5
const LOWERED_ARC := 1
const GUARD_BROKEN_TICKS := 20
## The shortest lead (338 amended) that tells a blow (340 amended (4), the
## coordinator's ruling): 6 ticks, 0.6 s, twice a person's 0.3 s from a tell
## to its answer. A wound-up blow is told whatever its ticks.
const TOLD_LEAD_TICKS := 6
## A body knocked down (decision 343) is pushed as if it weighed this much
## of its mass: lying, it cannot brace.
const DOWN_MASS_FACTOR := 0.5
## A spear is braced (decision 344) once its holder has stood this
## many ticks without a step; a creature charging into its reach is then
## stopped, struck for BRACE_DAMAGE_FACTOR times the blow and pushed back
## by the blow and its own momentum, turned (brace_restitution, decision 592).
const BRACE_TICKS := 5
## The least status of lore's name forms that names things (decision 365;
## Lore.name_forms): "agreed" in play; tests and clips use "draft".
var name_least := "agreed"
## How a thing kept from its namer is marked where it is shown (decision
## 370; the pack panel tints a slot that says it).
const KEPT_MARK := "ill-starred"
const BRACE_DAMAGE_FACTOR := 2.0
## Mass multiplier for being pushed while at 0 stamina.
const EXHAUSTED_MASS_FACTOR := 0.5

# Exported vars, not consts: GDScript cannot export constants.
## The knockback model (decision 592): every value from PHYSICS_RULES,
## read at start (load_physics_rules), so combat and Jeff tune them there.
## A "force" is the speed a push gives its body, in cells a tick over
## slide_per_speed: a shove's is strength x the shover's mass x
## shove_scale / the body's pushed mass (push_force).
const PHYSICS_RULES := "res://levels/physics.json"
## What a swing costs and what being winded does (decision 597): every value
## from COMBAT_RULES, read at start (load_combat_rules), drafts for Jeff.
const COMBAT_RULES := "res://levels/combat.json"
## A swing costs ceil(swing_base + swing_per_kg x the weapon's weight x
## ref_mass / the wielder's own mass) stamina (swing_cost); one that
## strikes nobody whiff_scale times that.
## The server's own salt for the arrow's roll in its cone (decision 620;
## scatter): drawn at boot and never sent, so a client can't foresee where
## a shot goes. Tests set it.
var shot_salt := randi()
var swing_base := 3.0
var swing_per_kg := 2.0
var ref_mass := 70.0
var whiff_scale := 1.25
## Winded from 0 stamina until it is back at recover_at: steps take
## winded_move_scale times the ticks, blows winded_blow_scale of their
## damage (the push fades by stamina in push_force alone, physics'), regen
## waits winded_regen_delay ticks.
var recover_at := 25
var winded_move_scale := 1.5
var winded_blow_scale := 0.5
## Melee reach where a free body is in it (decision 699): a plain blow
## lands while the two centres are at most this past both bodies' edges
## (2 x FREE_RADIUS), 1.5 at 0.9; a reach verb's is its cells less 0.1.
var melee_reach := 0.9
## A sword's lead (338 amended): its blow, begun in reach, lands at
## contact on a target that has got at most this past reach meanwhile, so
## no sidestep slips a slash, and only a step straight back from its edge
## does (2.0 at 0.9 and 0.5).
var lead_slack := 0.5
## A wound-up blow's slack (874, the whiff mend): a player's or a
## companion's wind-up, begun in reach, still lands on a target that has
## got at most this past reach as it lands, as a lead does (lead_slack), so
## a foe who shifts half a cell during it is struck, not the air. Not a
## monster's (theirs is lead_slack), nor a knockback verb's (the Tomb
## Sledge: its push would keep a foe off for ever; its own look first).
var windup_slack := 0.5
## 874 amended (1): a wound-up blow that takes windup_slack also reaches a
## foe no more than WINDUP_STEP_GAIN further apart than as it began (his one
## step back, straight or diagonal, whoever moved), capped at WINDUP_STEP
## past reach, nothing between (_wind_up_reaches). Two steps, a wall or a
## body between still dodge.
const WINDUP_STEP := 1.0
## One cell's step any way, a diagonal's (about sqrt 2), as a gain in distance.
const WINDUP_STEP_GAIN := 1.42
## The landing wind-up's centres apart at its start (874 amended (1)), held
## by _tend_wind_ups for the one _try_hit it makes, -1.0 otherwise.
var _landing_apart := -1.0
## The knock-down grace (343 amended (2)): a body knocked down (or the
## draugr staggered) can't be again until this many ticks after that one
## began; a blow inside it lands with its harm and push, no down. So a
## knock-down buys one follow-up, never a lock. A fall is exempt.
var down_grace := 40
var winded_regen_delay := 20
## Flanking (780, combat's side): a body struck from behind while it winds a
## flank-marked move is staggered this many ticks (its mover gives the move
## up, stunned), and can't be flanked again for flank_guard ticks after, so
## two players can't chain it into never acting (the coordinator).
var flank_stagger := 4
var flank_guard := 50
## Steadied (843): a boss or apex coming out of a stagger isn't staggered
## again until a told move of his resolves (landed, missed or broken), or
## steady_ticks pass with none under way (one begun inside them seen
## through), so no weapon's stagger can hold him for the fight. A flank
## still staggers him (its own guard keeps it to one); his own crash still
## stuns him. Server only: the views hear it as his cries "steady" and
## "steady_over".
var steady_ticks := 30
var _steady: Dictionary = {}  # Monster -> {"from": tick, "until": tick}.
var _steady_after: Dictionary = {}  # Monster -> true: staggered, steadied as it ends.
## A boss's moves (decision 603), by name: "spin", "throw", "charge", each a
## Dictionary of its numbers (levels/combat.json's "moves"; drafts for Jeff).
var moves := {
	"spin": {"windup": 15, "length": 2.0, "half_angle": 180.0, "fists_length": 1.0, "damage_scale": 2.5,
		"down_ticks": 15, "needs": 50, "leaves": 10, "weight_impulse": 20.0, "impulse_scale": 0.84},
	"throw": {"windup": 12, "length": 8.0, "width": 1, "damage_scale": 2.0, "cost": 40, "speed": 14.0},
	"charge": {"roar": 6, "cells": 12},
}
@export var shove_scale := 0.1
## A pushed body slides this many cells per unit of speed, at most
## max_travel (a sanity limit: bodies under about 16 kg are all flattened
## by it, the one place mass is), speed lost as it goes.
@export var slide_per_speed := 1.5
@export var max_travel := 10
## Moving into a blow adds momentum_scale (the share of a body's momentum
## a swing carries) x the attacker's mass x its
## step's velocity (cells a tick; body_velocity) over the target's mass,
## for momentum_ticks after its step ends; only forward along the blow
## (moving across it angles the push, backing away takes nothing off).
@export var momentum_scale := 0.25
@export var momentum_ticks := 3
## A sliding body meeting another: the one met goes on at
## (1 + restitution) m1 u / (m1 + m2), the mover stops behind it, and the
## energy lost is shared between them as impact.
@export var restitution := 0.2
## Impact hp per unit of energy (1/2 m u^2, u the speed left) when a body
## is stopped by a wall, a door, a step up or a body.
@export var impact_per_energy := 0.075
## A braced spear is a stiff stop: a charger's whole momentum (not a
## blow's share of it) comes back at it (1 + this) times, 1 at most, an
## elastic stop (_meets_brace).
@export var brace_restitution := 1.0
## A lunge (decision 596): ticks a cell (a run's step is about 2), and the
## least speed a charge going through bodies keeps going at.
@export var lunge_ticks_per_cell := 1.0
@export var lunge_min_speed := 0.5
## A rush (decision 604) ends when the hits on it leave its speed this or
## less: a charge this slow is no charge.
@export var rush_stop_speed := 0.1
## Falls (decision 783). A creature pushed to a rim with less speed left
## than teeter_speed as it goes over stops on the rim teetering for
## teeter_ticks (stunned), any hit toward the drop then sending it over; a
## harder knock goes straight over. A fall hurts fall_hp_per_level a
## level, kills from fall_lethal_levels, and lays a creature that lives
## down for fall_down_ticks.
@export var teeter_speed := 1.0
@export var teeter_ticks := 12
@export var fall_hp_per_level := FALL_IMPACT_PER_LEVEL
@export var fall_lethal_levels := 8
@export var fall_down_ticks := 20
## Mine carts (decision 794): a Cargo pushed along its rails ("mine_track"
## decor) rolls on, losing track_drag of a ground cell's slide speed each
## cell, gaining on a slope down by roll_gravity (v^2 += 2 g x the metres
## dropped), at most cart_top_speed cells a second, stopping under
## cart_stop_speed.
@export var track_drag := 0.12
@export var roll_gravity := 3.0
@export var cart_top_speed := 6.0
@export var cart_stop_speed := 0.5
## A swing's own weight in its impulse (swing_impulse, decision 605): the
## thing's kilos times this.
@export var swing_speed := 20.0
## The pack's throw (try_throw, 606 amended): the thing's speed, cells a
## tick, its weight times this the impulse on a body it strikes.
@export var throw_speed := 2.0
## The load (decision 676; Jeff: items are physical, the effect falls out
## of the physics): a load's share of what carries it (load_capacity) over
## load_free slows what that part does by load_k a share over (load_scale):
## the body's the walk, the arms' the draw, the whole the breath. The bands
## the pack sheet names, as the whole load's share: light under load_free,
## burdened under load_heavy, heavy under load_overloaded, overloaded past.
@export var load_k := 0.5
@export var load_free := 0.15
@export var load_heavy := 0.3
@export var load_overloaded := 0.5
## What the arms carry against, as a share of the body's own mass: an 80 kg
## body's arms 16 kg, so a bow and its arrows (1.6 kg) sit under load_free.
const ARMS_SHARE := 0.2
## How much of the body's load a held draw's drain feels beside the arms'.
const DRAIN_BODY_SHARE := 0.25
## A worn piece's clank (decision 676 step 1b; Jeff: "armor should add a
## clank sound that scares prey"): cells of noise a kg of its material makes
## a step at a walk (armour_noise): plate clanks, mail jingles, leather and
## cloth make none. Its own noise, &"clank", beside the step's.
@export var clank_plate := 0.25
@export var clank_mail := 0.2
## The pace a clank is measured at: a player's walk, ticks a cell.
const CLANK_WALK_TICKS := 2.5
## Under a shout (Senses.NOISE_SHOUT): a monster goes to look, not to hunt.
const CLANK_MAX := 19
## Free movement (decision 688; Jeff's pick 3 of free-movement.md): a
## player's body has a centre of its own (GridEntity.free_pos) and moves any
## way at once, the world staying on cells; since 703 the only way a player
## walks (free_body). Monsters, animals, residents and companions keep the
## grid.
## A free body is a circle of this radius, in cells, against cell edges
## and others' cells (688).
const FREE_RADIUS := 0.3
## How far a free body stands off a foe's cell (699 amended): 0.5, so the
## centres are at least 1.0 apart, not FREE_RADIUS's 0.8.
const FOE_GAP := 0.5
## How strong a free body's walk must be to give up its wind-up (392
## amended): half a full intent, not within WIND_UP_KEEP_ANGLE of its target.
const WIND_UP_LEAVE_INTENT := 0.5
## Degrees off its target a free body's walk may press and keep its
## wind-up, strictly within (392 amended (2): at 45 every WASD key at the
## default yaw, a diagonal, kept it against a foe on an axis). The client
## holds its own view by the same two (ui's).
const WIND_UP_KEEP_ANGLE := 30.0
## How far past its cell's edge a free body's centre goes before it holds
## the next cell (688): a body on a border does not flicker between two.
const FREE_HYSTERESIS := 0.1
## The most a free body moves between collision checks, in cells (688),
## under its radius, so it never passes through an edge.
const FREE_SUBSTEP := 0.2
## The most real time a free body may bank, in ticks (688).
const FREE_BANK_TICKS := 3.0
## The most input commands waiting on one free body (688).
const FREE_INPUTS_MAX := 64
## A free body pressing into its own companion bumps her at most this
## often, in ticks (688): her yield hears it.
const FREE_BUMP_TICKS := 5
## A free body pushed into a wall nearer head on than this (the cosine of
## its way off the wall's normal; 30 degrees) is stopped by it; at more of a
## slant it slides along it (688 amended (2)).
const FREE_GLANCE_COS := 0.87
## A free body held pressing against an edge it cannot cross this many
## ticks (0.2 s) is a step refused there (688 amended (4)): the hidden
## niche's press, the map's edge walked off. Its intent must lean at least
## FREE_PRESS_LEAN into the edge (60 degrees off along it), so brushing
## past a wall presses nothing.
const FREE_PRESS_TICKS := 2
const FREE_PRESS_LEAN := 0.5
## Free movement's wire (decision 689).
const FreeNet := preload("res://net/free_net.gd")
## SHOVE_COST_BASE and SHOVE_COST_SCALE: a shove costs
## base + force x target_mass x scale stamina.
@export var shove_cost_base := 5.0
@export var shove_cost_scale := 0.15
## STAMINA_REGEN: stamina regained on a tick spent resting or walking.
@export var stamina_regen := 2
## A creature that is thrown into a wall or another entity, or is the one run
## into, is stunned for base + round(remaining speed x per_force) ticks.
@export var stun_ticks_base := 4
@export var stun_ticks_per_force := 3.0
## A creature knocked back (it moved) is stunned at least this many ticks
## past the end of its slide, wall or no wall: a beat to double over before
## it can act again.
@export var knockback_stun_ticks := 7
## 989 (TASK 96; Jeff, 12-20, at the kobold digger: "as a concept, the knockback was proven, in play it
## doesn't add anything to the experience"): whether a blow struck from where its striker stands moves
## what it strikes. 0 (physics.json's "blow_knockback"): it hurts where it stands, no slide, no stagger
## past its harm, nothing over a rim; anyone's (a player's, a companion's, a creature's), fists or
## weapon, standing or stepping in (_blow_pushes), and a creature's sweep (the bear's swipe and slam, the
## cat's pounce: sweep). Still moving a body: a shove and a shield's bash, the Tomb Sledge's knockback
## verb, a raised shield's throw-back, a body in motion meeting one (a rush, a charge, a lunge, the boar
## king's knock aside, the old wolf's drag), a throw (the draugr's spin and thrown weapon, a hurl, the
## staff's), and a fall. 1: as decision 592 had it.
@export var blow_knockback := 0
## An attack's blow (after ATTACK_FORCE_FACTOR and momentum) pushes only
## from this speed up; a lighter one only hurts. Shoves, tosses, throws and falls are not
## held to it (decision 305).
@export var knockback_min_force := 1.5
## Ticks after attacking, shoving or being thrown before regen resumes.
## 0 means only the tick of the exertion itself is lost.
@export var stamina_regen_delay := 10

var tick := 0
## Fraction of the way from the last tick to the next one, in [0, 1). Read by
## rendering, as tick + tick_alpha. On a client it is the display clock's
## lead on the last tick received, which may run a little past 1 or below 0.
var tick_alpha := 0.0
## A client's display clock, in ticks, and what it has yet to make up: see
## CLOCK_PULL.
var _clock := 0.0
var _clock_drift := 0.0
## Server: the tick whose half was last sent (Net.tick_send_hz 20).
var _half_sent := -1

var _floor: Dictionary[Vector2i, bool] = {}
## find_path's grid, this zone's (Zone.grid_rect, grid_steps): the floor's
## bounds and a pace beyond (Rect2i(): not worked out yet), each cell in it
## an index; and its memo, for a cell's index * 8 + one of DIRECTIONS,
## PATH_STEP_* + 1 by the terrain alone (0: not yet). Let go whenever the
## terrain is set or cleared.
var _grid_rect := Rect2i()
var _grid_steps := PackedByteArray()
## find_path's own, by cell index, for any zone: whether a cell was opened
## or closed in search number _search (the search it holds the number of),
## and its cost, the cell it came from and the order it was opened in, so
## nothing is emptied between searches.
## The cells find_path has closed, every search summed (a test counts what
## one search looked at; never read by the sim).
var path_closed := 0
var _search := 0
var _search_opened := PackedInt32Array()
var _search_closed := PackedInt32Array()
var _search_cost := PackedInt32Array()
var _search_from := PackedInt32Array()
var _search_order := PackedInt32Array()
## _carried_heat's memo: for which (tick, entity count), and its answer.
var _carried_heat_key := Vector2i(-1, -1)
var _carried_heat_now := false
## Whether an entity holds the key to a lock (entity, lock id) -> bool: set
## by the items; till then nobody does (has_key).
var key_check: Callable = func(_entity: GridEntity, _lock: String) -> bool: return false
## Whether an entity has something to shoot (entity) -> bool: always for now,
## a bow needing no arrows (gear is not used up). The hook for arrows kept
## and picked up again, if they come (decision 335).
var quiver_check: Callable = func(entity: GridEntity) -> bool: return World.bundle_slot(entity) >= 0
## Whether a blow that would kill spares its target instead (target,
## source, cause) -> who takes it ("" to kill as ever): set by Raids, so a
## raider takes a companion captive (decision 314). Unset, nobody is.
var spared: Callable
## Whether a blow that would kill leaves its target downed instead (target,
## source, cause) -> the ticks it lies downed (0 to die as ever): set by
## Main for the draugr's blessed (decision 544). Asked after spared. Unset,
## nobody is.
var downed: Callable
## The draugr beaten in a pact (decision 548): (player ids, difficulty) ->
## how many blessed; Main's bless (544). Unset, nobody is blessed.
var bless: Callable
## The charges the players in a zone hold, summed: (zone name) -> int;
## Main's charges_in_zone (573). Unset, none.
var charges_in: Callable
## The draugr's deal [param player_id] paid for in [param zone] and has not
## won (548 amended): (player id, zone name) -> {level, paid_step}, {} for
## none; Main's paid_deal_of, from the player's record. Unset, none.
var paid_deal: Callable
## The draugr's deal paid for, or won (548 amended): (player id, zone name,
## level) -> void, the level "" erasing it; Main's set_deal_paid, on the
## player's record. Unset, nothing is kept.
var deal_paid: Callable
## The fallen knight's quest (747, AstralKnight's): (player id) -> where
## they stand, "" (done), "ask", "open" or "ready"; Main's barrow_quest_of.
## Unset, "".
var barrow_quest: Callable
## (player id, step "take" | "turn_in") -> bool, the step taken; Main's
## barrow_quest_step. Unset, false.
var barrow_quest_step: Callable
## (player id) -> whether Main keeps a record for them, so barrow_quest's
## "" reads as done, not unknown (747 amended (5)); Main's
## barrow_quest_known. Unset, false.
var barrow_quest_known: Callable
## Puts an entity of a spec ({kind, name, tile, props, idle...}) into the
## zone World is in, as a level's are (Main's _spawn); null if it cannot.
## Unset (a test that builds its own), nothing is spawned.
var spawn_spec: Callable
## A taken companion freed where she is (player id, town place or "" for
## beside her player): Main's companion_freed. Raids calls it for those a
## beaten group carried (decision 314).
var companion_freed: Callable
## A band robber says [param words] aloud (806, the band's barks): (monster,
## words) -> void; Main's _band_told. Unset (a test of its own), nobody hears.
var band_said: Callable
## The band's barks said at each fight (Monster._band_bark): "<fight>:<pool>"
## -> {tick, lines}, the tick one was last said and the pool's lines said
## there. Not saved.
var band_barks: Dictionary = {}
## carried_lights' memo: for which (tick, entity count), and the list.
var _carried_lights_key := Vector2i(-1, -1)
var _carried_lights: Array[GridEntity] = []
var _fire: Dictionary[Vector2i, bool] = {}
## Decision 740 (Jeff: "animals should keep distance from noise and fire ...
## deer should hear the towns noise radius and not cluster around the
## town"): the din wildlife keeps out of, each source's radius in cells (a
## town's its farthest standing building and town_margin past it, at least
## town_base, 740 amended (1); F7's "din.*"). Fights are heard for
## fight_seconds.
var din_rules := {"town_base": 8.0, "town_margin": 10.0, "fire": 6.0, "fight": 10.0,
	"fight_seconds": 30.0, "player": 4.0}
var _fights: Array[Array] = []  # [zone name, cell, tick]
## Who is fighting whom (804, combat's side), server only: each player's foes
## to the tick it last struck or was struck by each (a companion's for its
## keeper), and the foes it has beaten in that fight. A foe is a Monster
## that isn't harmless to it (Companion.harmless: no prey, no peaceable
## talker).
var _fight_foes: Dictionary = {}  # Player -> {Monster: tick}
var _fight_beaten: Dictionary = {}  # Player -> Array of {name, fled, hard}
## A foe not touched for so long (ticks) is no longer in the fight: walked
## away from, or lost (804, combat's side; 10 s).
const FIGHT_FORGET_TICKS := 100
## Players who struck or were struck themselves in their fight (804 amended
## (5)): a companion's fight alone is never the player's deed.
var _fight_own: Dictionary = {}  # Player -> true
## The tick each player's last foe left its fight; foes that come within
## FIGHT_MERGE_TICKS of it are the same fight (804 amended (5): a pack that
## comes on one by one is one fight won).
var _fight_ended: Dictionary = {}  # Player -> tick
const FIGHT_MERGE_TICKS := 50
## The tick each player was last told a fight won. Another within
## FIGHT_WON_GAP_TICKS is held, its foes counted in, until the gap is past
## (804 amended (5): playtest's 9 in 83 s were noise); a hard foe's never
## waits.
var _fight_last_won: Dictionary = {}  # Player -> tick
const FIGHT_WON_GAP_TICKS := 600
var _din: Array[Dictionary] = []
var _din_tick := -1000000
## Each zone's din and the tick it was made, so zones stepped in turn keep theirs.
var _din_made: Dictionary[String, Array] = {}
## Heights (cell -> 1..6 levels; 0 is absent), stairs (cell -> the way it
## climbs: to the orthogonal neighbour one level up) and water (not walkable,
## not a wall). See Level.
var _height: Dictionary[Vector2i, int] = {}
var _stairs: Dictionary[Vector2i, Vector2i] = {}
## The ground's elevation in metres (decision 525), row by row over
## _relief_size cells: relief.png's, or the whole levels' (Relief). Steps,
## falls and pace read it; _relief_given (the level gave relief.png) has
## sight read it in metres too.
var _relief := PackedFloat32Array()
var _relief_size := Vector2i.ZERO
var _relief_given := false
var _water: Dictionary[Vector2i, bool] = {}
## Fords (decision 505): shallow water walked through at FORD_TICK_SCALE;
## floor.
var _fords: Dictionary[Vector2i, bool] = {}
## Each zone's fishable water (805 amended (8)): zone name -> {water cell ->
## its body's key}, fish_waters_of its terrain, set each time it is laid.
var _fish_waters: Dictionary[String, Dictionary] = {}
## Each zone's bodies of water by key -> their cells' count (805 amended
## (11), fish_body_size), set with _fish_waters.
var _fish_body_cells: Dictionary[String, Dictionary] = {}
## A body's stock (pond_at), "<zone>/<key>" -> the fishing place over it or
## the body's own id; built as asked, cleared when a zone is laid.
var _fish_stock_of: Dictionary[String, String] = {}
## A solid building's cells (terrain "solid", decision 550): no floor, and
## they stop sight and light as a wall does.
var _solid: Dictionary[Vector2i, bool] = {}
## The solid cells hearing passes over (terrain "heard_over", 925:
## Level.HEARD_OVER's footprints): has_hearing_line alone reads them.
var _heard_over: Dictionary[Vector2i, bool] = {}
## Each cell's cover (decision 508), row by row over _cover_rect (0 off
## it): TALL_GRASS_COVER on tall grass, 0 elsewhere; a trampled cell
## (_trampled_here) has none while it is flat.
var _cover := PackedFloat32Array()
var _cover_rect := Rect2i()
## Trampled tall grass (decision 508): level -> {cell: the world step it
## stands again}. Saved in the snapshot; the server's, told to the clients
## in its zone ("grass"). _trampled_here is this zone's level's.
var trampled: Dictionary[String, Dictionary] = {}
var _trampled_here: Dictionary = {}
## Blood on the ground (decision 764): level -> {cell: the world step it
## fades}, left by wounded game (Animal), outdoors only, BLOOD_DAYS each.
## Saved in the snapshot; the server's, told to the clients in its zone
## ("blood": terrain draws it).
var blood: Dictionary[String, Dictionary] = {}
const BLOOD_DAYS := 1.0 / 24.0
## Blood of [param level] marked ([param add]: [x, y, seconds left, ...]) or
## faded ([param gone]: [x, y, ...]).
signal blood_changed(level: String, add: PackedInt32Array, gone: PackedInt32Array)
## Tracks on the ground (decision 780 amended (2)): level -> {cell:
## [the world step it fades, facing 0..7]}, left by an apex creature as it
## walks (GreatBear), outdoors only, TRACK_DAYS each, the newest TRACKS_MOST
## a level. Saved in the snapshot; the server's, told to the clients in its
## zone ("tracks": terrain draws the prints).
var tracks: Dictionary[String, Dictionary] = {}
const TRACK_DAYS := 1.0 / 24.0
const TRACKS_MOST := 300
## Tracks of [param level] marked ([param add]: [x, y, seconds left,
## facing, ...], facing 0..7 clockwise from north) or faded ([param gone]:
## [x, y, ...]). On a client, from the "tracks" message, [param full] when
## [param add] is every live print (on joining); terrain draws them.
signal tracks_changed(level: String, add: PackedInt32Array, gone: PackedInt32Array, full: bool)
## A cry heard past sight (decision 780 amended (2)): the server's,
## from [param source] (GreatBear's roar), [param reach] cells. Main tells
## the players in its zone within reach who don't see it ("far_cry").
signal far_cry(source: GridEntity, cry: StringName, reach: int)
## An apex beaten back (780 amended (15)): [param kind] its row's id
## ("great_bear", "old_wolf"), fought down to its fall_back_hp or its escort
## cleared, at [param at], its cell then; once a fall-back (Apex). Server
## only; companions' "apex_beaten" bond.
signal apex_beaten(kind: String, body: GridEntity, at: Vector2i)
## Player [param player_id] spotted a hill cat lying up (decision 814,
## HillCat.mark_spotted), once a cat a player: Main floats them a gain.
signal cat_spotted(cat: GridEntity, player_id: String)
## Tall grass of [param level] was trampled ([param flat]) or stood again
## ([param stood]), flat [x, y, ...]; on a client, also after a full
## "grass" message (both empty): terrain redraws the trodden path.
signal grass_changed(level: String, flat: PackedInt32Array, stood: PackedInt32Array)
## Torches on their posts (cells), for what a companion sees around her.
var _torches: Dictionary[Vector2i, bool] = {}
## Edge key -> the kind of the burial niche cut into it (terrain "niches",
## 608): "a" to "d" art-kit's pieces, "hidden" the first hall's hidden door.
var niche_edges: Dictionary[Vector3i, String] = {}
## Edge key -> that niche's floor cell (608 amended: the clues' marker, hidden_niche).
var niche_cells: Dictionary[Vector3i, Vector2i] = {}
## Heat and light per cell (Fields).
var fields := Fields.new()
## The level's north, as a cell offset (level.json "north"; up in the
## layout by default). Every direction told to a companion is a compass
## point worked out from it (compass).
var north := Vector2i(0, -1)
## Under the sky (level.json "outdoor"): its outline is a forest's edge,
## not a wall. Only words and looks change; the edge blocks as a wall does.
var outdoor := false
## Light a body through on a line (has_clear_line): bodies do not stop it.
var _through_bodies := false
## A line heard over the low solids (has_hearing_line, 925): their cells don't stop it.
var _over_low := false
## The eye height of the line of sight being walked (has_line_of_sight), -1
## when none: a wall lower than the eye does not stop it.
var _eye := -1.0
## Walls and doors are edges between cells, keyed as Terrain.edge_key says;
## open edges are absent. Blocking is a property of the edge you cross.
var _edges: Dictionary[Vector3i, int] = {}
## The Door node for each door edge, on every peer (doors register
## themselves). A door edge with no node yet counts as a closed door.
var _doors: Dictionary[Vector3i, Door] = {}
var _occupancy: Dictionary[Vector2i, GridEntity] = {}
## Always in ascending id order: ids are handed out in spawn order.
var _entities: Array[GridEntity] = []
## _entities' players and companions, and its monsters, in its order;
## made again when _entities changes (_roster_changed).
var _sought: Array[GridEntity] = []
## Those sought that hear by Senses (companions): noise tells them too.
var _hearers: Array[GridEntity] = []
var _monsters: Array[GridEntity] = []
var _townsfolk: Array[GridEntity] = []
## The zone's entities that have a turn (GridEntity.acts), in id order.
var _actors: Array[GridEntity] = []
var _roster_current := false
var _hits: Array[Hit] = []
var _next_id := 1
var _accumulator := 0.0
## Feel tuning's frame step (decision 673): a tick to stop at, time held
## again once it is played (Engine.time_scale 0); -1 for none.
var pause_at_tick := -1

## Server: every loaded zone by name, and the one World is working on.
var zones: Dictionary[String, Zone] = {}
## Level -> {edge key: what it was}: the wall edges of town buildings whose
## walls are not up yet (decision 566, maps' side), taken out of the level's
## edges until they are.
var _walls_down: Dictionary[String, Dictionary] = {}
## The damaged roofs (decision 383): "<level>/<x>,<y>" (the roof's rect's
## top-left, so an edit to the level's list moves none) -> true. Saved in
## the snapshot; the server's (environment's storms damage, economy's
## repairs mend: damage_roof, repair_roof).
var roofs_damaged: Dictionary[String, bool] = {}
## The draugr laid to rest (decisions 548, 580): zone name -> {"until":
## World.steps, "side": a faction}; that side's monsters in that zone lie
## still till then (Monster._mind_the_rest), asleep or awake, his own zone or
## one his level "stills". Kept through a room reset (Main._start_level),
## never saved: a restart ends every rest (573 amended (4), Jeff's).
var dead_rest: Dictionary[String, Dictionary] = {}
## The named enemies' records by id (decision 716; NamedEnemy.new_record's,
## npc's card, memories and track on them). Kept through a room reset
## (Main's) and saved.
var named: Dictionary[String, Dictionary] = {}
## The apex creatures' records by kind (Apex.record's; 780 amended (13)):
## lair, out or dead, saved.
var apexes: Dictionary = {}
## Main's (714): whether a named one's trophy is due,
## (player_id, named_id, trophy) -> bool, player_id "" for "is it out to be
## won"; and its record of one won, (player_id, named_id, trophy). Unset,
## World's own: once ever (_trophy_due).
var trophy_due: Callable
var trophy_taken: Callable
## A roof of [param level] was damaged or mended (Main tells the peers).
signal roof_changed(level: String)
## A client's: each town's buildings as the server told ("town"), for
## open_roofs, which has no Towns there.
var towns_seen := {}
var zone := Zone.new()
## Server: which zone each peer's player is in: what that client is sent
## (peer_sees) and which zone's tick it gets.
var peer_zone: Dictionary[int, String] = {}
## World switched from one zone to another (Main swaps its per-zone state).
signal zone_switched(from: Zone, to: Zone)
## Every awake zone has stepped once (Main's snapshot timer).
## A danger area shown on the ground before its blow (decision 602; every
## boss's): telegraph() starts one, end_telegraph() ends it. Main tells the
## zone ("telegraph").
signal telegraph_started(id: int, data: Dictionary)
signal telegraph_ended(id: int, landed: bool)
## As telegraph_ended, with the zone it showed in (Main tells that zone).
signal telegraph_ended_in(zone_name: String, id: int, landed: bool)
signal stepped
## [param player]'s arts' marks changed (766 amended; World.art_marks): Main
## tells that player alone ("arts" message), for ui's practice bar. Server only.
signal arts_marked(player: Player, marks: Dictionary)
## So many steps, all zones together.
var steps := 0
## Server: who holds which place (Holdings), the world tick's to change;
## made by Main at boot, from the levels and the snapshot. Null on a client.
var holdings: Holdings = null
## Server: the town's stores (Stockpile), which depots bank into; made by
## Main at boot, from the snapshot. Null on a client.
var stockpile: Stockpile = null
## Server: the town's work (Production), moved on by the world tick's first
## slice; made by Main at boot, from the snapshot. Null on a client.
var production: Production = null
## Server: how each town grows (Towns), choosing its buildings on the same
## slice; made by Main at boot, from the snapshot. Null on a client.
var towns: Towns = null
## (counter) -> the town a temple counter is in (decision 434; Main: the
## temple building whose rect holds it, its "town"); unset, the stockpile
## place over its tile.
var counter_town := Callable()
## The last refusal at a counter, for counter_order.
var _counter_why := ""
## Server: the wildlife's herds (Herds, decision 367), moved on by the
## world tick's first slice; made by Main at boot. Null on a client.
var herds: Herds = null
## Server: keep the balance (Balance, decision 761): the deer, the wolves,
## the folds and the meat lying in the areas that keep it, moved on after
## the herds; made by Main at boot. Null on a client.
var balance: Balance = null
## Server: what grows wild to be gathered (Forage, decision 502: herbs),
## laid by the world tick's first slice; made by Main at boot. Null on a
## client.
var forage: Forage = null
## The forest felled and growing back (decision 591; Main makes it).
var clearing: Clearing = null
## Raid groups on the world map (decision 328), server only; null on a client.
var raid_groups: WorldRaids = null
## Trade routes and their caravans (decision 504), server only; null on a
## client.
var trade: TradeRoutes = null
## How rich in game each cell of the world is (decision 368), for Herds;
## server only, null on a client.
var richness: WorldRichness = null
## Server: prices, players' gold and trade with the town (Economy); made by
## Main at boot, from the snapshot. Null on a client. Its every purse
## change is gold_changed (Economy.purse_changed).
## Entities despawned this frame, still in the tree till its end (queue_free):
## a peer leaving their zone is shown these gone at once (update_visibility;
## a revival from the barrow: the client's ERR_UNAUTHORIZED for its old body's
## despawn, which came after the new zone's map had cleared it).
var _freeing: Array[GridEntity] = []
var economy: Economy = null:
	set(value):
		economy = value
		if value != null and not value.purse_changed.is_connected(_on_purse_changed):
			value.purse_changed.connect(_on_purse_changed)
## Server: raid groups in played zones as real monsters (Raids, decision
## 313); maps hands them over (enter) and takes them back.
var raids := Raids.new()
## Server: beasts drawn to someone fishing (Wanderers, decision 805,
## enemy-ai's side), never saved.
var wanderers := Wanderers.new()
## Server: every thing in the world, with its history (ItemBook). Main
## replaces it at boot with the snapshot's.
var items := ItemBook.new(steps_now)
## Uids that level entities held when the room was reset: ended as lost
## unless the rebuild puts them back (end_unclaimed_items).
var _unclaimed: Array[int] = []
## Server: bandaging under way, bandager -> {patient, until, from, tile,
## exerted}; and the mending, patient -> {left, next, from} (_tend_wounds).
var _bandaging: Dictionary[GridEntity, Dictionary] = {}
## Server: the downed (decision 544), lying till their downed_until; and
## channels under way, channeler -> {body, until, from, tile, exerted}.
var _downed: Dictionary[GridEntity, bool] = {}
var _channels: Dictionary[GridEntity, Dictionary] = {}
## Server: whoever has a buff on (GridEntity.buffs), so only they are
## looked at for fading.
var _buffed: Dictionary[GridEntity, bool] = {}
var _mending: Dictionary[GridEntity, Dictionary] = {}
## The longest a thing's story line runs in its slot's note (story_line).
const STORY_LONGEST := 80
## Whoever is rushing (rush, decision 604): its state, for _tend_rushes.
var _rushers: Dictionary[GridEntity, Dictionary] = {}
## Whoever teeters on a rim (decision 783) -> the rim's cell, for
## _tend_teeters. Untyped: one freed some other way is dropped there.
var _teetering := {}
## Mine track (decision 794): cell -> its "mine_track" decor variant (3 a
## buffer), from the terrain's decor; and each rolling cart's state (by, the
## last to push it; v, cells a second; way; next, the tick its next cell is
## due), for _tend_rolls.
var _track: Dictionary[Vector2i, int] = {}
var _rolling: Dictionary[GridEntity, Dictionary] = {}
## Free bodies whose push's slide is being shown (688 amended (2)), for
## _tend_free_kicks.
var _free_kicked: Dictionary[GridEntity, bool] = {}
## Whoever is winding up a blow (try_wind_up), for _tend_wind_ups.
var _winders: Dictionary[GridEntity, bool] = {}


## An attack or shove accepted this tick, waiting for the resolve phase.
class Hit:
	var source: GridEntity
	## A shove's hit (no guard meets it), else a blow.
	var shove := false
	## The blow's push before knockback_min_force: what a guard pays for
	## and what breaks it (decision 340).
	var raw_force := 0.0
	## Landed, it knocks the target down this long (a giant axe's;
	## decision 343). 0 for none.
	var down_ticks := 0
	## Landed on a creature, the deed it counts as for the thing in the
	## source's right hand (decision 365: struck, behind, downed, braced;
	## felled if it kills); "" for none (a shove).
	var deed := ""
	## A shield bash's (decision 379): the ticks it staggers; 0 for any
	## other hit.
	var bash := 0
	## A wound-up blow's (decision 392): it breaks any guard it meets.
	var crushing := false
	## A told blow's (340 amended (4)): a wound-up one, or one whose lead ran
	## TOLD_LEAD_TICKS or more, never a beast's (strikes_told); a player's
	## raised shield takes it whole.
	var told := false
	## A piercing blow's (a backstab or a reach verb's): worn armour's
	## deflect_pierce turns some of it (armour, combat's side).
	var pierce := false
	var target: GridEntity
	var source_id := 0
	var source_name := ""
	var target_name := ""
	## Where the target stood relative to the source when the hit was accepted.
	var direction := Vector2i.ZERO
	## Which way the target is pushed. The same as direction unless tossed.
	var push_direction := Vector2i.ZERO
	## The line it is pushed along (decision 592): push_direction, angled
	## by the source's momentum; ZERO, push_direction's own.
	var push_way := Vector2.ZERO
	var damage := 0
	var force := 0.0


## A slow tick's breakdown (decision 469): microseconds by part of the tick
## going now, each part timed where it runs (part()). A tick over
## SLOW_TICK_USEC, or a frame over SLOW_FRAME_USEC whose ticks were quick (a
## mind's answer, a save: work outside the sim), is told in one line, at
## most one every SLOW_SAY_MSEC with how many it stands for, so journald
## names the cause of a bad minute on the box.
const SLOW_TICK_USEC := 50000
const SLOW_FRAME_USEC := 100000
const SLOW_SAY_MSEC := 10000
var tick_parts: Dictionary[String, int] = {}
## Within the tick's companion turns (decision 785): microseconds by piece of
## a turn (turn_part()), summed over the companions; told after the parts in
## a slow tick's line.
var turn_parts: Dictionary[String, int] = {}
var _slow_worst_turn: Dictionary[String, int] = {}
## Within the tick's "residents" part (785 amended (1), perf's, on the coordinator's ruling of 2026-11-16 while
## npc's session is stopped): microseconds by piece (resident_part()), the path searches made in it
## (paths_watch()), and its costliest body (body_begin()/body_end()); told after the parts in a slow tick's
## line only when residents took RESIDENTS_SAY_USEC or more. Two laptop runs on 11-16 (stallnc_5abf18ba5,
## hops_953_5f15c3aa7) had residents 0.9 to 3.5 s at ticks 210 to 420 while every other part stayed flat; 180
## other joined runs that day kept it under 130 ms past tick 30; nothing said which step. Trades and cells
## only: never a resident's or a player's name or id ("with a player" when the body walks with one).
const RESIDENTS_SAY_USEC := 500000
var resident_parts: Dictionary[String, int] = {}
var _slow_worst_res: Dictionary[String, int] = {}
var _slow_worst_body: Dictionary = {}
var _slow_worst_paths: Dictionary = {}
var _res_body: Dictionary = {}
var _paths_on := false
var _paths: Dictionary = {"count": 0, "usec": 0, "longest": 0, "to": Vector2i(-1, -1)}
var _body_paths: Dictionary = {}
## Within the tick's "towns, production, economy" part (785 amended (2), economy's; TASK 56): microseconds by
## piece (town_part()): the world tick's calls in that part, the towns' turn by its pieces ("towns: ..."), and a
## wanderer's coming (its path searches, Wanderers.come, made in economy's turn) as its own, taken out of
## "economy"; told after the parts in a slow tick's line only when the part took TOWNS_SAY_USEC or more. The
## box's journal, 11-29 to 12-13: 282 slow lines named the part the worst, the worst 1234.5 ms in a 1444.5 ms
## tick with nobody on, and nothing said which piece. Piece names only: never a town's, resident's or player's.
const TOWNS_PART := "towns, production, economy"
const TOWNS_SAY_USEC := 25000
const WANDERER_COMES := "a wanderer comes"
var town_parts: Dictionary[String, int] = {}
var _slow_worst_town: Dictionary[String, int] = {}
var _slow_count := 0
var _slow_frames := 0
var _slow_worst := 0
var _slow_worst_tick := 0
var _slow_worst_parts: Dictionary[String, int] = {}
var _slow_worst_frame := 0
var _slow_said := -SLOW_SAY_MSEC
var _frame_at := 0
var _last_ticks_usec := 0
## The tick watchdog (decision 817, sim/tick_watch.gd): a dedicated server's
## only, made on its first frame; null elsewhere.
var _watch: RefCounted
## The last-step marker (817 amended (3), sim/step_mark.gd): made with the watch when the server
## has a state path; null elsewhere. Written once a step, as it begins.
var _mark: RefCounted


## Adds the time since [param since] (Time.get_ticks_usec) to this tick's
## [param name] part; the time now, to time the next part from.
## Time a tick's monsters spent looking (decision 784: Monster's look and
## notice), taken out of "act: monsters" into its own part, "senses".
var senses_usec := 0


func part(name: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	tick_parts[name] = tick_parts.get(name, 0) + now - since
	if _watch != null:
		_watch.note_part(name)
	return now


## Adds the time since [param since] to this tick's companion-turn piece
## [param name] (785); the time now.
func turn_part(name: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	turn_parts[name] = turn_parts.get(name, 0) + now - since
	return now


## Adds the time since [param since] to this tick's residents piece [param name]; the time now.
func resident_part(name: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	resident_parts[name] = resident_parts.get(name, 0) + now - since
	return now


## Adds the time since [param since] to this tick's towns-turn piece [param name] (785 amended (2)); the time now.
func town_part(name: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	town_parts[name] = town_parts.get(name, 0) + now - since
	return now


## Counts the path searches (find_path) made from now while [param on], with their time and the longest
## one's goal; off again at the residents part's end.
func paths_watch(on: bool) -> void:
	_paths_on = on


## One resident body's handling begins: its own path searches counted from here.
func body_begin() -> void:
	_body_paths = {"count": 0, "longest": 0, "to": Vector2i(-1, -1)}


## One body's handling ended, since [param since]: kept as the tick's costliest if it was. [param trade] and
## [param cell] say which (a trade, never a name); [param step] what was done ("places": its goals taken,
## a route among them; "spawn": made); [param with_player] when it walks with a player.
func body_end(trade: String, cell: Vector2i, step: String, since: int, with_player: bool) -> void:
	var took := Time.get_ticks_usec() - since
	if took <= int(_res_body.get("usec", -1)):
		return
	_res_body = {"usec": took, "trade": trade if not trade.is_empty() else "resident", "cell": cell, "step": step,
		"paths": int(_body_paths.get("count", 0)), "longest": int(_body_paths.get("longest", 0)),
		"to": _body_paths.get("to", Vector2i(-1, -1)), "player": with_player}


## A slow tick's residents breakdown (RESIDENTS_SAY_USEC): its pieces, its path searches, its costliest body.
func _residents_said() -> String:
	var pieces := _slow_worst_res.keys()
	pieces.sort_custom(func(a: String, b: String) -> bool: return _slow_worst_res[a] > _slow_worst_res[b])
	var named: Array[String] = []
	for piece: String in pieces.slice(0, 5):
		named.append("%s %.1f" % [piece, _slow_worst_res[piece] / 1000.0])
	var text := ", ".join(named) if not named.is_empty() else "no pieces timed"
	var to: Vector2i = _slow_worst_paths.get("to", Vector2i(-1, -1))
	text += "; %d path searches, %.1f ms" % [int(_slow_worst_paths.get("count", 0)), int(_slow_worst_paths.get("usec", 0)) / 1000.0]
	if int(_slow_worst_paths.get("count", 0)) > 0:
		text += ", the longest %.1f ms to (%d, %d)" % [int(_slow_worst_paths.get("longest", 0)) / 1000.0, to.x, to.y]
	if not _slow_worst_body.is_empty():
		var cell: Vector2i = _slow_worst_body["cell"]
		var body_to: Vector2i = _slow_worst_body["to"]
		text += "; the costliest body: a %s at (%d, %d)%s, %s %.1f ms, %d path searches" % [_slow_worst_body["trade"], cell.x, cell.y,
			" with a player" if _slow_worst_body["player"] else "", _slow_worst_body["step"], int(_slow_worst_body["usec"]) / 1000.0,
			int(_slow_worst_body["paths"])]
		if int(_slow_worst_body["paths"]) > 0:
			text += ", the longest %.1f ms to (%d, %d)" % [int(_slow_worst_body["longest"]) / 1000.0, body_to.x, body_to.y]
	return " (residents: %s)" % text


func _parts_total() -> int:
	var total := 0
	for name: String in tick_parts:
		total += tick_parts[name]
	return total


## Counts a tick of [param usec] or a frame of [param frame_usec] outside
## the sim; the line told now, or "" (none slow, or one told within
## SLOW_SAY_MSEC).
func _note_slow(usec: int, frame_usec: int) -> String:
	if usec > SLOW_TICK_USEC:
		_slow_count += 1
		if usec > _slow_worst:
			_slow_worst = usec
			_slow_worst_tick = tick
			_slow_worst_parts = tick_parts.duplicate()
			_slow_worst_turn = turn_parts.duplicate()
			_slow_worst_res = resident_parts.duplicate()
			_slow_worst_town = town_parts.duplicate()
			_slow_worst_body = _res_body.duplicate()
			_slow_worst_paths = _paths.duplicate()
	elif frame_usec > SLOW_FRAME_USEC:
		_slow_frames += 1
		_slow_worst_frame = maxi(_slow_worst_frame, frame_usec)
	if _slow_count + _slow_frames == 0 or Time.get_ticks_msec() - _slow_said < SLOW_SAY_MSEC:
		return ""
	_slow_said = Time.get_ticks_msec()
	var line := "[net] slow:"
	if _slow_count > 0:
		var order := _slow_worst_parts.keys()
		order.sort_custom(func(a: String, b: String) -> bool: return _slow_worst_parts[a] > _slow_worst_parts[b])
		var top: Array[String] = []
		for name: String in order.slice(0, 6):
			top.append("%s %.1f" % [name, _slow_worst_parts[name] / 1000.0])
		line += " %d tick%s over %d ms, the worst %.1f ms (tick %d): %s" % [_slow_count, "" if _slow_count == 1 else "s",
			SLOW_TICK_USEC / 1000, _slow_worst / 1000.0, _slow_worst_tick, ", ".join(top)]
		if int(_slow_worst_parts.get("act: companions", 0)) >= SLOW_TICK_USEC / 2 and not _slow_worst_turn.is_empty():
			# Which piece of the companions' turns (785).
			var pieces := _slow_worst_turn.keys()
			pieces.sort_custom(func(a: String, b: String) -> bool: return _slow_worst_turn[a] > _slow_worst_turn[b])
			var named: Array[String] = []
			for piece: String in pieces.slice(0, 4):
				named.append("%s %.1f" % [piece, _slow_worst_turn[piece] / 1000.0])
			line += " (companion turns: %s)" % ", ".join(named)
		if int(_slow_worst_parts.get("residents", 0)) >= RESIDENTS_SAY_USEC:
			line += _residents_said()  # Which piece of the residents part, and which body (785 amended (1)).
		if int(_slow_worst_parts.get(TOWNS_PART, 0)) >= TOWNS_SAY_USEC and not _slow_worst_town.is_empty():
			# Which piece of the towns' turn (785 amended (2)).
			var pieces := _slow_worst_town.keys()
			pieces.sort_custom(func(a: String, b: String) -> bool: return _slow_worst_town[a] > _slow_worst_town[b])
			var named: Array[String] = []
			for piece: String in pieces.slice(0, 5):
				named.append("%s %.1f" % [piece, _slow_worst_town[piece] / 1000.0])
			line += " (towns turn: %s)" % ", ".join(named)
	if _slow_frames > 0:
		line += "%s %d frame%s over %d ms outside the sim, the worst %.1f ms" % ["" if _slow_count == 0 else ";",
			_slow_frames, "" if _slow_frames == 1 else "s", SLOW_FRAME_USEC / 1000, _slow_worst_frame / 1000.0]
	print(line)
	_slow_count = 0
	_slow_frames = 0
	_slow_worst = 0
	_slow_worst_frame = 0
	return line


func _process(delta: float) -> void:
	if not Net.is_authority():
		# Mirror: no sim, only the display clock, running on smoothly.
		var advance := delta * TICK_RATE
		var most := advance * (CLOCK_SLEW if absf(_clock_drift) <= 1.0 else CLOCK_SLEW_FAR)
		var slew := clampf(_clock_drift, -most, most)
		_clock = minf(_clock + advance + slew, tick + CLOCK_LEAD_MAX)
		_clock_drift -= slew
		tick_alpha = _clock - tick
		return
	if Net.mode == Net.Mode.SERVER:
		if _watch == null:
			_watch = preload("res://sim/tick_watch.gd").new()
			_watch.start()
			start_mark(Net.state_path)
		_watch.alive(tick)  # A frame: the main loop goes on, ticks due or held.
	if Net.test_holds(tick):
		_accumulator = 0.0
		return
	_accumulator += delta
	var steps := 0
	var frame_start := Time.get_ticks_usec()
	var frame_usec := frame_start - _frame_at if _frame_at > 0 else 0
	_frame_at = frame_start
	var ticks_usec := 0
	while _accumulator >= TICK_DT:
		_accumulator -= TICK_DT
		if steps < MAX_CATCHUP_TICKS:
			# 350 amended (2): a step happens on its tick, so what it does
			# reads now as the whole tick, not the frame before's fraction
			# (a host's slide judged a tick later than it was taken).
			tick_alpha = 0.0
			var started := Time.get_ticks_usec()
			tick_parts.clear()
			turn_parts.clear()
			resident_parts.clear()
			town_parts.clear()
			_res_body = {}
			_paths = {"count": 0, "usec": 0, "longest": 0, "to": Vector2i(-1, -1)}
			step()
			var took := Time.get_ticks_usec() - started
			ticks_usec += took
			Net.stats.record_tick(took, tick)
			if _watch != null:
				_watch.beat(tick, took)
			_note_slow(took, 0)
			steps += 1
			if pause_at_tick >= 0 and tick >= pause_at_tick:
				pause_at_tick = -1  # 673: the step played; held again.
				Engine.time_scale = 0.0
				_accumulator = 0.0
				break
	# The frame before this one, less its ticks (timed above): slow for
	# something outside the sim.
	if frame_usec - _last_ticks_usec > SLOW_FRAME_USEC:
		_note_slow(0, frame_usec - _last_ticks_usec)
	_last_ticks_usec = ticks_usec
	tick_alpha = _accumulator / TICK_DT
	if Net.tick_send_hz >= 20 and steps == 0 and tick_alpha >= 0.5 and _half_sent != tick:
		# Net.tick_send_hz 20: the clock's half ticks go out too.
		_half_sent = tick
		for peer in Net.sendable_peers():
			_net_half_tick.rpc_id(peer, tick)


## Advances the sim one tick: every awake zone (one with a player in it)
## steps once, in turn; a zone with nobody sleeps, moved on only by the
## world tick, every WORLD_TICK_STEPS. Driven by _process; tests call it
## directly.
func step() -> void:
	if not Net.is_authority():
		return
	_stepping = true
	if _mark != null:
		_mark.began(steps)
	var was := zone
	var t := Time.get_ticks_usec()
	if zones.is_empty():
		fields.update_weather(steps)
		_step_zone()
	for each: Zone in zones.values():
		var awake := _is_awake(each)
		if awake and not each.awake:
			_woke(each, (Time.get_ticks_msec() - each.asleep_since) / 1000.0)
			each.asleep_since = -1
		elif not awake and each.awake:
			each.asleep_since = Time.get_ticks_msec()
			each.awake = false
			zone_slept.emit(each)
		each.awake = awake
		if awake:
			enter(each)
			# This zone's weather on the clock (Weather; Fields keeps it).
			fields.update_weather(steps)
			_step_zone()
	enter(was)
	t = Time.get_ticks_usec()
	raids.step()
	wanderers.step()
	if steps % HillCat.PERCH_CHECK_STEPS == 0:
		HillCat.step_perches()  # A hill cat on each empty perch (814).
	Apex.step()  # The apexes in their lairs and lands (780 amended (13)).
	t = part("raids", t)
	steps += 1
	# The sky's light on the new hour (DayNight; the light field reads it).
	DayNight.update()
	t = part("sky", t)
	var every := WORLD_TICK_STEPS / WORLD_TICK_SLICES
	if steps % every == 0:
		world_tick(steps / every % WORLD_TICK_SLICES)
	if production != null:
		production.returns_due(production.now())  # The fallen back on time (396 amended).
	t = Time.get_ticks_usec()
	_world_tick_due(WORLD_TICK_BUDGET_USEC)
	t = part("far and sleeping monsters", t)
	enter(was)
	_stepping = false
	_tell_gone()  # The step's despawns, told to their holders (897).
	stepped.emit()
	part("after the tick (snapshot, sky)", t)


## The world tick, every zone in turn (the one World is in if there are no
## zones): its far monsters, or all of them in a zone asleep, moved on by
## the time since each one's last; only those of [param slice] (id modulo
## WORLD_TICK_SLICES), queued for _world_tick_due, or all of them at once
## for -1. Called by step, a slice at a time; tests call it directly.
func world_tick(slice := -1) -> void:
	var t := Time.get_ticks_usec()
	if production != null and slice <= 0:
		# The towns choose what to build first, so its build job is taken
		# on the same tick.
		# Each call a piece of the part (785 amended (2)); the towns' turn times its own pieces.
		if towns != null:
			towns.tick()
		var piece := Time.get_ticks_usec()
		production.tick()
		piece = town_part("production", piece)
		if towns != null:
			towns.tell_stages()  # A build taken up this tick told this tick (566 amended (11)).
		piece = town_part("towns: stages told", piece)
		# Then its residents buy what they need (decision 353).
		if economy != null:
			var came := int(town_parts.get(WANDERER_COMES, 0))
			economy.tick()
			# A wanderer's coming in it is its own piece (economy._wanderer_turn), not economy's.
			town_parts["economy"] = town_parts.get("economy", 0) + Time.get_ticks_usec() - piece \
				- (int(town_parts.get(WANDERER_COMES, 0)) - came)
			piece = Time.get_ticks_usec()
		# Then what they do on the side (decision 393: the thief's lift) and
		# what they tell each other (decision 422: gossip).
		Townsfolk.tick(production, stockpile, economy)
		piece = town_part("townsfolk", piece)
		Townsfolk.gossip(production)
		piece = town_part("gossip", piece)
		Offers.tick()  # Promises to them that lapse (decision 435).
		piece = town_part("offers", piece)
		if raid_groups != null:
			raid_groups.world_tick()
		piece = town_part("raid groups", piece)
		if trade != null:
			trade.world_tick()
		town_part("trade", piece)
		t = part(TOWNS_PART, t)
	if herds != null and slice <= 0:
		herds.tick()
		t = part("herds", t)
	if balance != null and slice <= 0:
		balance.tick()
		t = part("balance", t)
	if forage != null and slice <= 0:
		forage.tick()
		t = part("forage", t)
	if clearing != null and slice <= 0:
		clearing.tick()
		t = part("clearing", t)
	if slice <= 0:
		_regrow()  # Trampled tall grass stands again (decision 508).
		_fade_blood()  # Blood on the ground fades (764).
		_fade_tracks()  # So do tracks (780).
	var was := zone
	var each_zone: Array[Zone] = []
	each_zone.assign(zones.values())
	if each_zone.is_empty():
		each_zone.append(zone)
	for each in each_zone:
		enter(each)
		if slice <= 0:
			for entity in _entities.duplicate():
				if _names_things(entity):
					_consider_names(entity)  # Time held counts up quietly (decision 365).
		var near := _tier_origins()
		for entity in monsters().duplicate():
			if slice >= 0 and entity.id % WORLD_TICK_SLICES != slice:
				continue
			if _alive(entity) and (not each.awake or _tier(entity, near) == Tier.FAR):
				if slice < 0:
					_world_tick_one(entity)
				elif not entity.world_queued:
					entity.world_queued = true
					_world_due.append([each, entity])
	enter(was)


## The monsters a world tick slice queued, [zone, monster], in order, and
## how far through them it is.
var _world_due: Array = []
var _world_due_at := 0


## Goes through the queued world tick for [param budget_usec] at most.
func _world_tick_due(budget_usec: int) -> void:
	var started := Time.get_ticks_usec()
	while _world_due_at < _world_due.size() and Time.get_ticks_usec() - started < budget_usec:
		var due: Array = _world_due[_world_due_at]
		_world_due_at += 1
		var monster: GridEntity = due[1]
		if not is_instance_valid(monster):
			continue
		monster.world_queued = false
		var each: Zone = due[0]
		if zones.get(each.name) != each and not (zones.is_empty() and each == zone):
			continue  # Its zone is gone.
		enter(each)
		# Near someone since it was queued: the full tick has it.
		if _alive(monster) and (not each.awake or _tier(monster, _tier_origins()) == Tier.FAR):
			_world_tick_one(monster)
	if _world_due_at >= _world_due.size():
		_world_due.clear()
		_world_due_at = 0


## [param monster]'s world tick: the time since its last (WORLD_TICK_STEPS
## for its first), WORLD_TICK_STEPS twice at most.
func _world_tick_one(monster: GridEntity) -> void:
	var since: int = WORLD_TICK_STEPS if monster.world_step < 0 else steps - monster.world_step
	monster.world_step = steps
	monster._world_tick(mini(since, WORLD_TICK_STEPS * 2) * TICK_DT)


## Whether [param each] is awake, or will be at the next step: someone has
## just come in (each.awake follows at the step). Regen asks this before
## laying a level again (decision 465).
func zone_awake(each: Zone) -> bool:
	return each.awake or _is_awake(each)


## Whether [param each] has a player in it: one standing there, or a
## connected peer whose player belongs there (dead, waiting to respawn).
func _is_awake(each: Zone) -> bool:
	if each.name in peer_zone.values():
		return true
	var entities: Array[GridEntity] = each.entities if each != zone else _entities
	for entity in entities:
		if entity is Player and entity.spawned:
			return true
	return false


## [param each] wakes after [param seconds] asleep, as the world tick left
## it (it ran while the zone slept); from here it runs at the full tick,
## each monster as near as it is to whoever came.
func _woke(each: Zone, seconds: float) -> void:
	print("[zone] %s wakes after %.0f s asleep" % [each.name, seconds])
	zone_woke.emit(each)
	# Every monster's tier looked at afresh, so those near whoever came wake
	# in turn (_tier).
	for entity in each.entities if each != zone else _entities:
		if entity is Monster:
			entity.tier_tick = -1


## One tick of the zone World is in.
func _step_zone() -> void:
	var t := Time.get_ticks_usec()
	tick += 1
	for entity in _entities:
		if entity.protected and tick >= entity.protected_until_tick:
			entity.protected = false
		if entity.sheltered and not is_sheltered(entity):
			# Its grace ended by an act, or a companion's player's shelter
			# over: hers goes with it (decision 661).
			entity.sheltered = false
			if entity.shelter_lead != null:
				entity.protected = false
			entity.shelter_lead = null
	# 1. Act, in ascending id: those that have a turn (a crate has none). The
	# roster is made anew when the entities change, so one despawned
	# mid-tick leaves this one as it was.
	var near := _tier_origins()
	_take_roster()
	_clear_links()
	_tend_rushes()  # Each rush's next cell when due (decision 604).
	_tend_rolls()  # Each rolling cart's next cell when due (decision 794).
	_tend_free_kicks()  # Pushed free bodies' slides shown, stunned or not (688 amended (2)).
	_tend_steady()  # Out of a stagger, steadied; steadied no more (843).
	t = part("tiers, roster", t)
	for entity in _actors:
		# Not its turn by the tier it has, and that tier not due to be
		# looked at again: passed over here, without a call (most of a
		# crowded map's monsters, most ticks). The same answer as _thinks.
		if entity.tiered and entity.tier_tick >= 0 and tick - entity.tier_tick < TIER_EVERY_TICKS \
				and (tick + entity.id) % TIER_EVERY_TICKS != 0 and entity.target == null \
				and (entity.tier == Tier.FAR or entity.tier == Tier.MID and (tick + entity.id) % MID_EVERY_TICKS != 0):
			continue
		# A stunned entity skips its turn; its orders wait for it.
		if _alive(entity) and not is_stunned(entity) and _thinks(entity, near):
			var looked := senses_usec
			entity._sim_tick()
			if senses_usec != looked:
				# Its look (784) is "senses", not its act.
				tick_parts["senses"] = tick_parts.get("senses", 0) + senses_usec - looked
				t += senses_usec - looked
			# Its turn's time, by what it is (decision 469).
			t = part("act: monsters" if entity is Monster else "act: companions" if entity is Companion 					else "act: players" if entity is Player else "act: others", t)
		elif entity is Player and _alive(entity) and is_stunned(entity) and free_body(entity):
			# Its turn skipped, not its free moves (688 amended (10)): spent
			# standing and acknowledged as any held body's are (free_held), and
			# its state sent; skipped, they waited out the stun and were walked
			# after it, which its client, held as long, never drew.
			tend_free_body(entity as Player)
			(entity as Player).pack_free()
	t = Time.get_ticks_usec()
	# 2. Hits (attacks and shoves) queued during the act phase.
	_tend_wind_ups()  # Wound-up blows struck when due (decision 392).
	_tend_boss_moves()  # A boss's spin, throw and charge (decision 603).
	_tend_held_looses()  # A loose let go in the nock flies as the draw counts (decision 928).
	_tend_draws()  # A bow held at full draw tires the arms (decision 669).
	_tend_lobs()  # Lobbed arrows come down when due (decision 677).
	_resolve_hits()
	t = part("hits", t)
	# 3. Hazard tiles; what ails (burning, bleeding; decision 375).
	_flush_hurts()  # 544 amended (2): a second's fire or bleeding told as one line.
	_apply_hazards()
	_tend_ailments()
	t = part("hazards, ailments", t)
	# 4. Stamina comes back for whoever did not exert themselves this tick.
	_regen_stamina()
	# 5. Bandaging and mending; buffs wearing off.
	_tend_wounds()
	_tend_fishing()  # Casts and cooking (805 amended (3)).
	_tend_rods()  # A rod taken up to cast, back after the first step (805 amended (11)).
	_tend_picks()  # A pick taken up to dig, back after the first step off or a blow (769 amended (13)).
	_tend_downed()
	_tend_teeters()  # Found its feet on a rim (783).
	_fade_buffs()
	_tend_charms()  # A worn charm charges (789).
	_tend_arts()  # Weapon memory's quiet time and fade (decision 766).
	_tend_fights()  # A fight won (804, combat's side).
	t = part("stamina, wounds, buffs", t)
	var timed := _parts_total()
	ticked.emit(tick)
	# Its listeners' own parts (Main's respawns, residents...) are their
	# own; this part is what they did not time.
	var listeners := Time.get_ticks_usec() - t - (_parts_total() - timed)
	tick_parts["on each tick, the rest"] = tick_parts.get("on each tick, the rest", 0) + listeners
	t = Time.get_ticks_usec()
	# 6. The tick counter goes once per tick to the clients in this zone.
	for peer in Net.sendable_peers():
		if peer_sees(peer, zone.name):
			_net_tick.rpc_id(peer, tick)
	part("net", t)


## Where the zone's players and companions stand, that a monster's tier
## is measured from, or where they last stood; empty if nobody ever has
## (every monster NEAR).
func _tier_origins() -> Array[Vector2i]:
	var near: Array[Vector2i] = []
	for entity in sought():
		if entity.spawned:
			near.append(entity.tile)
	if near.is_empty():
		return zone.tier_origins
	zone.tier_origins = near
	return near


## Whether [param entity] thinks this tick (see Tier).
func _thinks(entity: GridEntity, near: Array[Vector2i]) -> bool:
	if not entity is Monster:
		return true
	match _tier(entity, near):
		Tier.NEAR:
			return true
		Tier.MID:
			return (tick + entity.id) % MID_EVERY_TICKS == 0
	return false


## [param entity]'s tier (a monster's), looked at again every
## TIER_EVERY_TICKS, staggered by id; NEAR in a fight or with nobody to
## measure from. One that comes out of FAR (or is looked at the first time)
## is woken (Monster._woke_up), so a crowd that someone's arrival brings
## near starts idling over WAKE_SPREAD_TICKS, not all on one tick.
func _tier(entity: GridEntity, near: Array[Vector2i]) -> Tier:
	var monster := entity as Monster
	# One fleeing keeps every tick as one with a target does (enemy-ai, Jeff's
	# hunting: "the stag started to run and phase glitch while at a distance"):
	# on MID past NEAR_TILES it stepped every MID_EVERY_TICKS, twice its pace.
	if near.is_empty() or monster.target != null or monster.alert == Monster.Alert.FLEEING:
		monster.tier = Tier.NEAR
		monster.tier_tick = tick
		monster.beyond_view = false
		monster.nearest_sought = -1
		return Tier.NEAR
	if monster.tier_tick >= 0 and tick - monster.tier_tick < TIER_EVERY_TICKS \
			and (tick + entity.id) % TIER_EVERY_TICKS != 0:
		return monster.tier as Tier
	var nearest := MID_TILES + 1
	for at in near:
		nearest = mini(nearest, distance(entity.tile, at))
	var was: int = monster.tier if monster.tier_tick >= 0 else Tier.FAR
	# One walking where a player can still see it (VIEW_TILES) keeps every tick
	# too: on MID its step waited for a think, ceil(pace / MID_EVERY_TICKS) of
	# them, and the client's tween at its pace ran, stopped and ran again.
	var walking := entity.next_move_tick + MID_EVERY_TICKS >= tick
	monster.tier = Tier.NEAR if nearest <= NEAR_TILES or nearest <= VIEW_TILES and walking \
			else Tier.MID if nearest <= MID_TILES else Tier.FAR
	if monster.tier != Tier.FAR:
		monster.far_since = -1
	elif monster.far_since < 0:
		monster.far_since = tick
	monster.tier_tick = tick
	monster.beyond_view = nearest > VIEW_TILES
	monster.nearest_sought = nearest
	monster.tier_comings = zone.comings
	if was == Tier.FAR and monster.tier != Tier.FAR:
		monster._woke_up()  # Thinking again: its idling starts in turn.
	return monster.tier as Tier


## The cells of this zone [param entity] may not walk: held by a faction
## not its own (Holdings.blocked_cells; a monster's faction is its kind's,
## Factions.of_kind), each with the place holding it. None with no holdings.
func held_against(entity: GridEntity) -> Dictionary:
	if holdings == null:
		return {}
	var kind := str(entity.spawn_spec.get("kind", ""))
	return holdings.blocked_cells(zone.name, holdings.factions.of_kind(kind) if holdings.factions != null else Factions.NOBODY)


## Whether a creature may step from [param from] the way [param direction]
## points by the terrain (walls, corners, ledges; doors it opens) and not
## into fire: what find_path would let it, but for who stands there.
func terrain_step_open(from: Vector2i, direction: Vector2i) -> bool:
	return not _step_blocked(from, direction, true) and not is_burning(from + direction)


var _plans_step := -1
var _plans_left := 0


## Whether one more plan of PLANS_PER_STEP may be worked out this step;
## counts it if so.
func take_plan() -> bool:
	if _plans_step != steps:
		_plans_step = steps
		_plans_left = PLANS_PER_STEP
	if _plans_left <= 0:
		return false
	_plans_left -= 1
	return true


## A walk for the world tick: [param entity] along a real way toward
## [param to], as far as [param ticks] of its own steps take it (diagonals
## as World.step_ticks costs them), done at once:
## nobody is near to see it go. It goes through doors as a creature does,
## and shuts them behind it: they are left as they were (no light and heat
## to work out again for a walk nobody sees). It stops where its time runs
## out; with no way there (the tile taken, or
## farther than it could look in that time) it gets as near as it can. The
## search looks at WALK_SEARCH_PER_STEP tiles for each step it could take.
## Nobody walks over ground another faction holds (held_against): it goes
## round, or as near as it can get, the edge; one standing in such ground
## already has met its holders there and does not walk (what comes of
## meeting them is the world tick's, later). True if it got there.
func walk(entity: GridEntity, to: Vector2i, ticks: float) -> bool:
	if not entity.spawned:
		return false
	if entity.tile == to:
		return true
	var reach := floori(ticks / step_ticks(entity, Vector2i(1, 0)))
	if reach <= 0:
		return false
	var walls := held_against(entity)
	if walls.has(entity.tile):
		return false
	var path := find_path(entity.tile, to, false, entity, reach * WALK_SEARCH_PER_STEP, true, walls, opens_doors_now(entity))
	var at := entity.tile
	var spent := 0.0
	for next in path:
		var direction := next - at
		var cost := step_ticks(entity, direction, at)
		if spent + cost > ticks:
			break
		spent += cost
		at = next
	if at != entity.tile:
		_relocate(entity, at)
		entity._world_slide_from(at, tick, 0.0)
	return at == to


# --- Zones (server) -----------------------------------------------------------

## Forgets every zone (a server restart, in a test): World back to one
## empty zone of no name.
func clear_zones() -> void:
	enter(Zone.new())
	reset()
	zones.clear()
	peer_zone.clear()


## A new, empty zone called [param zone_name] (Main fills it).
func add_zone(zone_name: String) -> Zone:
	var made := Zone.new(zone_name)
	zones[zone_name] = made
	return made


## Damages roof [param index] of level [param level] (its "roofs" in
## level.json): a third of it broken open to the sky (Level.broken_cells).
## Whether it was standing.
func damage_roof(level: String, index: int) -> bool:
	return _set_roof(level, index, true)


## Mends roof [param index] of [param level]. Whether it was damaged.
func repair_roof(level: String, index: int) -> bool:
	return _set_roof(level, index, false)


func roof_damaged(level: String, index: int) -> bool:
	var rects := _roof_rects(level)
	return index >= 0 and index < rects.size() and roofs_damaged.has(_roof_key(level, rects[index]))


## A client's: [param level]'s damaged roofs are [param damaged] (their
## indices, the "roofs" message); the sky opened over them as the server's.
func roofs_told(level: String, damaged: Array) -> void:
	var told: Dictionary[int, bool] = {}
	for index: Variant in damaged:
		told[int(index)] = true
	var rects := _roof_rects(level)
	for index in rects.size():
		var key := _roof_key(level, rects[index])
		if told.has(index):
			roofs_damaged[key] = true
		else:
			roofs_damaged.erase(key)
	open_roofs(level)


## The indices of [param level]'s damaged roofs, for the "roofs" message.
func damaged_roofs(level: String) -> Array[int]:
	var out: Array[int] = []
	var rects := _roof_rects(level)
	for index in rects.size():
		if roofs_damaged.has(_roof_key(level, rects[index])):
			out.append(index)
	return out


func _set_roof(level: String, index: int, damaged: bool) -> bool:
	var rects := _roof_rects(level)
	if index < 0 or index >= rects.size():
		return false
	var key := _roof_key(level, rects[index])
	if roofs_damaged.has(key) == damaged:
		return false
	if damaged:
		roofs_damaged[key] = true
	else:
		roofs_damaged.erase(key)
	open_roofs(level)
	roof_changed.emit(level)
	return true


static func _roof_key(level: String, rect: Rect2i) -> String:
	return "%s/%d,%d" % [level, rect.position.x, rect.position.y]


## Level [param level]'s roofs' rects, in order: its zone's if loaded, else
## WorldMap's (the level alone read, its parse kept by its digest).
func _roof_rects(level: String) -> Array:
	var fields_of := _fields_of(level)
	if fields_of != null and fields_of.level == level:
		return fields_of.roofs
	var read: Array[Rect2i] = []
	var names: Array[String] = [level]
	for roof: Dictionary in WorldMap.build(names).areas.get(level, {}).get("roofs", []):
		read.append(roof["rect"])
	return read


func _fields_of(level: String) -> Fields:
	if fields.level == level:
		return fields
	return zones[level].fields if zones.has(level) else null


## Opens to the sky what is broken over [param level]'s cells: its damaged
## roofs', and its damaged town buildings' (Towns, decision 297), a third
## of each (Level.broken_cells). On a damage or mend, a town's change, and
## its terrain read. The heat and light are worked out again only if what
## is open or which walls are down changed: a town's change is most often a
## house's lamp (Towns.set_awake, a resident going in or out), and the whole
## map's floor shaded again for nothing was the wilds' 100-150 ms frame every
## 20 s (383 amended).
func open_roofs(level: String) -> void:
	var fields_of := _fields_of(level)
	if fields_of == null or fields_of.level != level:
		return
	var open: Dictionary[Vector2i, bool] = {}
	for rect: Rect2i in fields_of.roofs:
		if roofs_damaged.has(_roof_key(level, rect)):
			for cell in Level.broken_cells(rect):
				open[cell] = true
	for building: Dictionary in fields_of.town_buildings:
		var told: Dictionary = towns.buildings_of(building["town_id"]) if towns != null else towns_seen.get(building["town_id"], {})
		if str(told.get(building["use"], {}).get("state", "")) == Towns.DAMAGED:
			for cell in Level.broken_cells(building["rect"]):
				open[cell] = true
	var opened := fields_of.set_open(open)
	var walls := _open_walls(level, fields_of)
	if (opened or walls) and fields_of == fields:
		fields_changed()


## A town's plot laid on loaded [param level] (591 step 2): its kind's
## [param building] (Level.plot_building) one of its town buildings, its
## [param edges] (Level.plot_edges) laid where none stand, then open until
## its walls are up (_open_walls), as a zone load would lay it.
func add_plot(level: String, building: Dictionary, edges: Dictionary) -> void:
	var fields_of := _fields_of(level)
	var zone_of: Zone = zones.get(level)
	if fields_of == null or fields_of.level != level:
		return
	var at: Dictionary = _edges if fields_of == fields else (zone_of.edges if zone_of != null else {})
	var laid: Array[Vector3i] = []
	for key: Vector3i in edges:
		if not at.has(key):
			at[key] = edges[key]
			laid.append(key)
	fields_of.town_buildings.append({"rect": building["rect"], "use": building["use"], "town_id": building["town_id"],
		"outline": Level.building_outline(building), "plot": true, "laid": laid, "edges": edges})
	if fields_of == fields:
		_grid_rect = Rect2i()
		_grid_steps = PackedByteArray()
	elif zone_of != null:
		zone_of.grid_rect = Rect2i()
		zone_of.grid_steps = PackedByteArray()
	_open_walls(level, fields_of)


## A town's plot on [param rect] dropped from loaded [param level] (649,
## maps' side; add_plot's reverse): its building no longer one of the
## town buildings, the edges it laid taken out (any changed since kept),
## whether standing or held down while its walls were not up.
func unplot(level: String, rect: Rect2i) -> void:
	var fields_of := _fields_of(level)
	var zone_of: Zone = zones.get(level)
	if fields_of == null or fields_of.level != level:
		return
	var at: Dictionary = _edges if fields_of == fields else (zone_of.edges if zone_of != null else {})
	var down: Dictionary = _walls_down.get_or_add(level, {})
	for i in range(fields_of.town_buildings.size() - 1, -1, -1):
		var building: Dictionary = fields_of.town_buildings[i]
		if not building.get("plot", false) or not rect.encloses(building["rect"]):
			continue
		fields_of.town_buildings.remove_at(i)
		var edges: Dictionary = building["edges"]
		for key: Vector3i in building["laid"]:
			down.erase(key)
			if at.get(key) == edges[key]:
				at.erase(key)
	if fields_of == fields:
		_grid_rect = Rect2i()
		_grid_steps = PackedByteArray()
	elif zone_of != null:
		zone_of.grid_rect = Rect2i()
		zone_of.grid_steps = PackedByteArray()
	_open_walls(level, fields_of)


## [param level]'s town buildings whose walls are not up (Towns.walls_up,
## decision 566: below the walls stage, or only planned) with their outline
## open both ways: their wall edges taken out of the level's edges (kept in
## _walls_down), and put back once the walls are up. The server reads its
## Towns, a client the "town" message's "walls" (World.towns_seen), so its
## prediction walks the same; with no word, the walls stand. On a town's
## change and its terrain read, beside open_roofs.
func _open_walls(level: String, fields_of: Fields) -> bool:
	var zone_of: Zone = zones.get(level)
	var edges: Dictionary = _edges if fields_of == fields else (zone_of.edges if zone_of != null else {})
	var down: Dictionary = _walls_down.get_or_add(level, {})
	var want: Dictionary[Vector3i, bool] = {}
	for building: Dictionary in fields_of.town_buildings:
		var told: Dictionary = towns.buildings_of(building["town_id"]) if towns != null else towns_seen.get(building["town_id"], {})
		if bool(told.get(building["use"], {}).get("walls", true)):
			continue
		for key: Vector3i in building.get("outline", []):
			want[key] = true
	var changed := false
	for key: Vector3i in down.keys():
		if not want.has(key):
			edges[key] = down[key]
			down.erase(key)
			changed = true
	for key: Vector3i in want:
		if edges.get(key, Terrain.Edge.OPEN) == Terrain.Edge.WALL:
			down[key] = Terrain.Edge.WALL
			edges.erase(key)
			changed = true
	if not changed:
		return false
	# The paths' step cache read the old edges.
	if fields_of == fields:
		_grid_rect = Rect2i()
		_grid_steps = PackedByteArray()
	elif zone_of != null:
		zone_of.grid_rect = Rect2i()
		zone_of.grid_steps = PackedByteArray()
	return true


## Works on [param to] from now on: its state swapped into World's fields,
## the zone left keeping its own. Returns the zone World was in, to go back
## to (enter(was)).
func enter(to: Zone) -> Zone:
	var from := zone
	if to == null or to == from:
		return from
	from.tick = tick
	from.floor = _floor
	from.fire = _fire
	from.height = _height
	from.stairs = _stairs
	from.relief = _relief
	from.relief_size = _relief_size
	from.relief_given = _relief_given
	from.water = _water
	from.fords = _fords
	from.solid = _solid
	from.heard_over = _heard_over
	from.cover = _cover
	from.cover_rect = _cover_rect
	from.torches = _torches
	from.niche_edges = niche_edges
	from.niche_cells = niche_cells
	from.fields = fields
	from.north = north
	from.outdoor = outdoor
	from.edges = _edges
	from.doors = _doors
	from.occupancy = _occupancy
	from.entities = _entities
	from.hits = _hits.duplicate()
	from.grid_rect = _grid_rect
	from.grid_steps = _grid_steps
	zone = to
	tick = to.tick
	_floor = to.floor
	_fire = to.fire
	_height = to.height
	_stairs = to.stairs
	_relief = to.relief
	_relief_size = to.relief_size
	_relief_given = to.relief_given
	_water = to.water
	_fords = to.fords
	_solid = to.solid
	_heard_over = to.heard_over
	_cover = to.cover
	_cover_rect = to.cover_rect
	_torches = to.torches
	niche_edges = to.niche_edges
	niche_cells = to.niche_cells
	fields = to.fields
	_trampled_here = _trampled_of(fields.level)
	north = to.north
	outdoor = to.outdoor
	_edges = to.edges
	_doors = to.doors
	_occupancy = to.occupancy
	_entities = to.entities
	_roster_changed()
	_hits.assign(to.hits)
	_grid_rect = to.grid_rect
	_grid_steps = to.grid_steps
	_carried_heat_key = Vector2i(-1, -1)
	_carried_lights_key = Vector2i(-1, -1)
	zone_switched.emit(from, to)
	return from


## enter() by name; null and no change for a zone that is not loaded.
func enter_named(zone_name: String) -> Zone:
	return enter(zones[zone_name]) if zones.has(zone_name) else zone


## The zone the local player is in (a host's own view), else the one World
## is in.
func home() -> Zone:
	var mine: String = peer_zone.get(Net.local_id, "")
	return zones.get(mine, zone)


## Whether [param peer] is sent what is in zone [param zone_name]: its
## player is there. Something in no zone (a client's, or before zones) is
## everyone's.
func peer_sees(peer: int, zone_name: String) -> bool:
	return zone_name.is_empty() or peer_zone.get(peer, "") == zone_name


## The peers whose players are in zone [param zone_name].
func peers_in(zone_name: String) -> Array[int]:
	var peers: Array[int] = []
	for peer: int in peer_zone:
		if peer_zone[peer] == zone_name:
			peers.append(peer)
	return peers


## Asks every entity and door of zone [param zone_name] whether
## [param peer] may see it now (after peer_zone changed): the spawner then
## spawns or despawns them on that client.
func update_visibility(peer: int, zone_name: String) -> void:
	var each: Zone = zones.get(zone_name)
	if each == null or peer not in multiplayer.get_peers():
		return
	var entities: Array[GridEntity] = _entities if each == zone else each.entities
	var doors: Dictionary[Vector3i, Door] = _doors if each == zone else each.doors
	for entity in entities:
		if is_instance_valid(entity) and entity.sync != null:
			entity.sync.update_visibility(peer)
	# Despawned this frame and not yet freed: hidden now, so a peer leaving
	# the zone has its despawn before the new zone's map, not after it.
	for entity in _freeing:
		if is_instance_valid(entity) and entity.zone == zone_name and entity.sync != null and entity.is_inside_tree():
			entity.sync.update_visibility(peer)
	for door: Door in doors.values():
		if is_instance_valid(door) and door.sync != null:
			door.sync.update_visibility(peer)
	for pile: GroundPile in each.piles.values():
		if is_instance_valid(pile) and pile.sync != null:
			pile.sync.update_visibility(peer)


# --- Mutations (server only) --------------------------------------------------

func reset() -> void:
	if not Net.is_authority():
		return
	_stepping = false
	_gone_this_step.clear()  # 897: no room's gone told in the next.
	for id: int in _telegraphs.keys():
		end_telegraph(id, false)  # Decision 602: none outlives the room.
	_fights.clear()  # Decision 740: its din goes with it.
	_hurt_folds.clear()  # 544 amended (2): no room's fire told in the next.
	_fight_foes.clear()
	_steady.clear()  # 843.
	free_last.clear()  # 689 amended (14): a rebuilt room's (Main._start_level) are carried over it, as dead_rest is.
	_steady_after.clear()
	_fight_beaten.clear()
	_fight_own.clear()
	_fight_ended.clear()
	_fight_last_won.clear()
	_din_made.clear()
	_din_tick = -1000000
	raids.hand_back(zone.name)  # Its raiders go with the room: back to maps.
	for entity in _entities:
		if is_instance_valid(entity) and entity.owner_peer == 0 and entity.keeper_peer == 0:
			# A level's chest goes with the room; a snapshot may bring it back.
			for uid in entity.slot_items:
				if uid != 0:
					items.place(uid, "")
					_unclaimed.append(uid)
	for cell: Vector2i in zone.ground:
		for uid in zone.ground[cell]:
			items.place(uid, "")
			_unclaimed.append(uid)
	zone.ground.clear()
	zone.ground_gold.clear()  # 601 amended: a snapshot may bring it back.
	zone.piles.clear()
	# Its monsters kept as records go with the room too, their things as a
	# level entity's do.
	for record: Dictionary in record_list():
		for uid: Variant in record["entry"].get("items", []):
			if (uid is int or uid is float) and int(uid) != 0:
				items.place(int(uid), "")
				_unclaimed.append(int(uid))
	zone.records = {}
	zone.recalls_due.clear()
	for entity in _entities:
		if is_instance_valid(entity):
			_forget_jobs(entity)  # As despawn does (decision 572 amended (2)).
			entity._world_remove()
	_entities.clear()
	_roster_changed()
	zone.comings += 1
	_occupancy.clear()
	_hits.clear()
	_rushers.clear()
	_free_kicked.clear()
	_grid_rect = Rect2i()
	_grid_steps = PackedByteArray()
	_floor.clear()
	_fire.clear()
	_edges.clear()
	_height.clear()
	_stairs.clear()
	_relief = PackedFloat32Array()
	_relief_size = Vector2i.ZERO
	_relief_given = false
	_water.clear()
	_fords.clear()
	_solid.clear()
	_heard_over.clear()
	_cover = PackedFloat32Array()
	_cover_rect = Rect2i()
	_next_id = 1
	dead_rest.clear()
	named.clear()
	zone.tier_origins = []
	tick = 0
	tick_alpha = 0.0
	_accumulator = 0.0


# --- Far monsters kept as records (decision 352) -------------------------------

## Records are kept by square of this many cells (Zone.records), so those
## within a reach of someone are found without going through them all.
const RECORD_CHUNK := 16
## The kinds with a world-tick store of their own: objects with
## takes(monster) -> bool, retire(monster) and recall_near(at, reach). A
## monster Main retires that one takes goes to it instead of a record; and
## when someone is near a cell, each is asked to make what it keeps there
## (docs/design.md, Zones: keepers; wildlife's herds, W4).
var keepers: Array[Object] = []


## [param record] kept in the zone World is in (Main._retire).
func add_record(record: Dictionary) -> void:
	var chunk := _record_chunk(record)
	if not zone.records.has(chunk):
		zone.records[chunk] = []
	zone.records[chunk].append(record)


## The zone's records within [param reach] of [param at], taken out of it
## (Main._recall_near recalls them).
func take_records_near(at: Vector2i, reach: int) -> Array[Dictionary]:
	var taken: Array[Dictionary] = []
	var low := Vector2i(floori(float(at.x - reach) / RECORD_CHUNK), floori(float(at.y - reach) / RECORD_CHUNK))
	var high := Vector2i(floori(float(at.x + reach) / RECORD_CHUNK), floori(float(at.y + reach) / RECORD_CHUNK))
	for cy in range(low.y, high.y + 1):
		for cx in range(low.x, high.x + 1):
			var chunk := Vector2i(cx, cy)
			if not zone.records.has(chunk):
				continue
			var kept: Array = []
			for record: Dictionary in zone.records[chunk]:
				if distance(record_tile(record), at) <= reach:
					taken.append(record)
				else:
					kept.append(record)
			if kept.is_empty():
				zone.records.erase(chunk)
			else:
				zone.records[chunk] = kept
	return taken


## Every record of the zone World is in, in no particular order (saving),
## those waiting to be made again (Zone.recalls_due) too.
func record_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = zone.recalls_due.duplicate()
	for chunk: Vector2i in zone.records:
		for record: Dictionary in zone.records[chunk]:
			list.append(record)
	return list


## The zone's records, as a snapshot had them (Main._start_level): the
## things they hold are theirs again, so a rebuild does not end them as lost.
func set_records(list: Array) -> void:
	zone.records = {}
	zone.recalls_due.clear()
	for record: Dictionary in list:
		add_record(record)
		var holder := "%s/%s" % [zone.name, record["entry"].get("name", "")]
		var label := str(record["entry"].get("label", "")) if str(record["entry"].get("label", "")) != "" else str(record["entry"].get("name", ""))
		for uid: Variant in record["entry"].get("items", []):
			if (uid is int or uid is float) and int(uid) != 0 and items.has(int(uid)):
				items.place(int(uid), holder, holder, label)


## Where [param record] stands.
static func record_tile(record: Dictionary) -> Vector2i:
	var tile: Variant = Snapshot.vector(record["entry"].get("tile"))
	return tile if tile is Vector2i else Vector2i.ZERO


static func _record_chunk(record: Dictionary) -> Vector2i:
	var tile := record_tile(record)
	return Vector2i(floori(float(tile.x) / RECORD_CHUNK), floori(float(tile.y) / RECORD_CHUNK))


## A cell of the zone World is in felled to floor or grown back to a trunk
## (Clearing, decision 591): [param on] floor or not, the walk's caches
## dropped and the fields round it marked to be worked out again.
func set_floor(cell: Vector2i, on: bool) -> void:
	if on:
		_floor[cell] = true
	else:
		_floor.erase(cell)
	_grid_rect = Rect2i()
	_grid_steps = PackedByteArray()
	fields_changed([cell])


## Edges [param changes] (key -> Terrain.Edge, OPEN taking one away) set in
## the walk (591 amended: Level.relay_outline's, a felled cell's walls gone).
func set_edges(changes: Dictionary) -> void:
	if changes.is_empty():
		return
	var near: Array[Vector2i] = []
	for key: Vector3i in changes:
		if int(changes[key]) == Terrain.Edge.OPEN:
			_edges.erase(key)
		else:
			_edges[key] = int(changes[key])
		near.append(Vector2i(key.x, key.y))
	_grid_rect = Rect2i()
	_grid_steps = PackedByteArray()
	fields_changed(near)


## [param terrain] is what Terrain.parse returns.
func load_terrain(terrain: Dictionary) -> void:
	if not Net.is_authority():
		return
	_set_terrain(terrain)


func _set_terrain(terrain: Dictionary) -> void:
	zone.terrain_loads += 1
	_track.clear()
	_rolling.clear()
	for piece: Dictionary in terrain.get("decor", []):
		if str(piece.get("kind", "")) == "mine_track":
			_track[piece["cell"]] = int(piece.get("variant", 1))
	_grid_rect = Rect2i()
	_grid_steps = PackedByteArray()
	_floor.clear()
	_fire.clear()
	_edges.clear()
	_height.clear()
	_stairs.clear()
	_relief = PackedFloat32Array()
	_relief_size = Vector2i.ZERO
	_relief_given = false
	_water.clear()
	_fords.clear()
	_solid.clear()
	_heard_over.clear()
	_torches.clear()
	for cell: Vector2i in terrain.get("torches", []):
		_torches[cell] = true
	niche_edges.clear()
	niche_cells.clear()
	zone.plates = terrain.get("plates", [])
	for niche: Dictionary in terrain.get("niches", []):
		niche_edges[niche["edge"]] = str(niche["kind"])
		niche_cells[niche["edge"]] = niche["cell"]
	north = terrain.get("north", Vector2i(0, -1))
	outdoor = bool(terrain.get("outdoor", false))
	fields.load(terrain)
	fields.update_weather(DayNight.now())
	open_roofs(fields.level)
	fields_changed()
	var heights: Dictionary = terrain.get("heights", {})
	for cell: Vector2i in heights:
		_height[cell] = int(heights[cell])
	var stairs: Dictionary = terrain.get("stairs", {})
	for cell: Vector2i in stairs:
		_stairs[cell] = stairs[cell]
	for cell: Vector2i in terrain.get("water", []):
		_water[cell] = true
	for cell: Vector2i in terrain.get("solid", []):
		_solid[cell] = true
	for cell: Vector2i in terrain.get("heard_over", []):
		_heard_over[cell] = true
	for cell: Vector2i in terrain.get("fords", []):
		_fords[cell] = true
	_fish_waters[zone.name] = fish_waters_of(terrain)
	_fish_body_cells[zone.name] = fish_body_counts(_fish_waters[zone.name])
	var hearths := {}
	for cell: Variant in terrain.get("fire_rings", []):
		if cell is Vector2i:
			hearths[cell] = true
	_hearth_cells[zone.name] = hearths  # 825: the zone's hearths, lit or cold.
	_fish_stock_of.clear()
	_load_cover(terrain)
	for t: Vector2i in terrain["floor"]:
		_floor[t] = true
	_load_relief(terrain)
	for t: Vector2i in terrain["fire"]:
		_fire[t] = true
	var edges: Dictionary = terrain["edges"]
	for key: Vector3i in edges:
		_edges[key] = edges[key]
	# The edges are the level's again: its unbuilt walls opened anew (566).
	_walls_down.erase(fields.level)
	_open_walls(fields.level, fields)


## Doors register on every peer: the server reads and changes them, a client
## reads them for prediction and drawing.
## A GroundPile entered the tree (server and client): the zone it is in
## knows it by cell, and the views are told.
func register_pile(pile: GroundPile) -> void:
	var each: Zone = zones.get(pile.zone, zone) if Net.is_authority() else zone
	each.piles[pile.tile] = pile
	pile_shown.emit(pile)


func unregister_pile(pile: GroundPile) -> void:
	for each: Zone in ([zone] if not Net.is_authority() else zones.values()):
		if each.piles.get(pile.tile) == pile:
			each.piles.erase(pile.tile)
	pile_gone.emit(pile)


## A door come (into the zone, or to a client as its chunk arrives) or gone:
## only the light and heat that reach its two cells are worked out again, as
## when it opens (351 amended (2)). A door not there counts as shut, and the
## lines know its edge from the terrain, so this is all it changes; on a
## client, a door's whole-map pass was a stall each time one came or went by
## interest, about six a minute walking Umbrage.
func register_door(door: Door) -> void:
	_doors[door.key] = door
	fields_changed(Terrain.edge_cells(door.key), door.key)
	door_shown.emit(door)


func unregister_door(door: Door) -> void:
	if _doors.get(door.key) == door:
		_doors.erase(door.key)
		fields_changed(Terrain.edge_cells(door.key), door.key)


## The fixed heat and light must be worked out again (a door, the map):
## all of it, or ([param near]) only what reaches those cells; a door's
## ([param door], its key) through the lines kept, anything else's with
## the near sources' lines made again (Fields.mark_dirty_near).
func fields_changed(near: Array[Vector2i] = [], door := Vector3i.MAX) -> void:
	if near.is_empty():
		fields.mark_dirty()
	else:
		fields.mark_dirty_near(near, door)
	fields_changed_signal.emit()


## Heat at [param at] (Fields): at least HEAT_BURN burns.
func heat_at(at: Vector2i) -> float:
	return fields.heat_at(self, at)


## Light at [param at], 0 dark to 1; [param carried]: with carried
## lanterns; [param sky]: with the sky's light outdoors (Fields.light_at).
func light_at(at: Vector2i, carried := true, sky := true) -> float:
	return fields.light_at(self, at, carried, sky)


## How far one sees from [param cell] under the weather, a share of one's
## sight range: 1 indoors or under a roof (Fields.update_weather).
func weather_sight_at(cell: Vector2i) -> float:
	return fields.weather_sight if fields.under_sky(cell) else 1.0


## How far a noise at [param cell] carries under the weather, a share of
## its radius: 1 indoors or under a roof.
func weather_hearing_at(cell: Vector2i) -> float:
	return fields.weather_hearing if fields.under_sky(cell) else 1.0


## How far a sound of [param reach] cells made at [param at] carries (952):
## rain and wind under the sky shorten it (weather_hearing_at), never under
## a cell; [param weather] false keeps it whole (a voice, Sfx.hearing's
## speech).
func carried_reach(reach: int, at: Vector2i, weather := true) -> int:
	if reach > 0 and weather:
		var cover := weather_hearing_at(at)
		if cover < 1.0:
			return maxi(1, roundi(reach * cover))
	return reach


## Whether a sound of [param reach] cells made at [param at] is heard at
## [param from] (952: the one hearing rule both sides call): within its
## carried_reach (Chebyshev), half that where [param line] is false. The
## caller gives the line, from the sound to the ear: the client
## has_hearing_line (Sfx.hearing), the server has_clear_line (a companion's
## ear, a digger's pick); the hearing line is clear wherever the clear line
## is, so what the server calls heard the client hears. Holds no flags.
func heard(reach: int, at: Vector2i, from: Vector2i, line: bool, weather := true) -> bool:
	var carries := carried_reach(reach, at, weather)
	var d := distance(at, from)
	return carries > 0 and d <= carries and (line or d == 0 or d * 2 <= carries)


## Whether a creature standing at [param at] burns. Asked of every cell a
## path or a flood looks at: with nobody carrying heat (as now, always) it
## is the map's heat alone, a lookup, where heat_at goes through every
## entity each time.
func is_burning(at: Vector2i) -> bool:
	if not _carried_heat():
		return fields.map_heat_at(self, at) >= HEAT_BURN
	return heat_at(at) >= HEAT_BURN


## Whether anything carries heat (Fields.any_carried_heat), worked out once
## a tick (and again if the entities change in number).
func _carried_heat() -> bool:
	var key := Vector2i(tick, _entities.size())
	if key != _carried_heat_key:
		_carried_heat_key = key
		_carried_heat_now = fields.any_carried_heat(self)
	return _carried_heat_now


## The players and companions carrying a lit lantern (Senses.is_lit),
## worked out once a tick (and again if the entities change in number).
## Not a copy: read it, do not change it.
func carried_lights() -> Array[GridEntity]:
	var key := Vector2i(tick, _entities.size())
	if key != _carried_lights_key:
		_carried_lights_key = key
		_carried_lights = []
		for entity in sought():
			if entity.light_given() > 0.0 and entity.spawned:
				_carried_lights.append(entity)
	return _carried_lights


## A noise of [param kind] at [param at], heard [param radius] cells off
## (half that with no clear line to it: through a wall or a closed door):
## told now to every monster and companion that hears it (Senses.hear), not
## one listening every tick. A small one looks only at the cells in reach;
## a big one goes through the monsters. [param source] does not hear itself.
func noise(at: Vector2i, radius: int, kind: StringName, source: GridEntity = null) -> void:
	if not Net.is_authority() or radius <= 0:
		return
	if kind == &"fight" and zone != null:
		_fights.append([zone.name, at, tick])  # Decision 740: wildlife keeps off it a while.
		if _fights.size() > 64:
			_fights.pop_front()
	if kind != &"speech":
		# Rain and wind cover it (Weather); speech is chat between players
		# too, and keeps its reach.
		var cover := weather_hearing_at(at)
		if cover < 1.0:
			radius = maxi(1, roundi(radius * cover))
	# Companions are few: each one in reach hears.
	_take_roster()
	for entity in _hearers:
		if maxi(absi(entity.tile.x - at.x), absi(entity.tile.y - at.y)) <= radius:
			_hear(entity, at, radius, kind, source)
	# A keen ear hears farther (784, its kind's "hearing"): look as far as the
	# keenest, and each listener's own ear decides (_hear).
	var listen := ceili(radius * Monster.hearing_most())
	if (2 * listen + 1) * (2 * listen + 1) <= monsters().size():
		for dy in range(-listen, listen + 1):
			for dx in range(-listen, listen + 1):
				var listener := _occupancy.get(at + Vector2i(dx, dy)) as Monster
				if listener != null:
					_hear(listener, at, radius, kind, source)
	else:
		for entity in monsters():
			var d := maxi(absi(entity.tile.x - at.x), absi(entity.tile.y - at.y))
			if d <= listen:
				_hear(entity as Monster, at, radius, kind, source)
	# A bane's bearer (decision 420) is heard bane_notice times farther by the
	# kind it is the bane of.
	var banes := banes_held(source)
	if not banes.is_empty():
		var far := ceili(radius * float(Items.growth()["bane_notice"]))
		for entity in monsters():
			var d := maxi(absi(entity.tile.x - at.x), absi(entity.tile.y - at.y))
			if d > radius and d <= far and kind_of(entity) in banes:
				_hear(entity as Monster, at, far, kind, source)


func _hear(listener: GridEntity, at: Vector2i, radius: int, kind: StringName, source: GridEntity) -> void:
	var senses: Senses = listener.get("senses")
	if listener == source or senses == null or not listener.spawned:
		return
	var d := maxi(absi(listener.tile.x - at.x), absi(listener.tile.y - at.y))
	# Its own ear (784): a kind's "hearing" times the noise's reach.
	var reach := radius * ((listener as Monster).hearing if listener is Monster else 1.0)
	if d > reach:
		return
	var muffled := d > 0 and not has_clear_line(at, listener.tile)
	if muffled and d * 2 > reach:
		return  # Through a wall or a closed door: only half as far.
	senses.hear(at, radius, kind, source, muffled)


## Which way the heat at [param at] comes from, as a compass point ("" for none).
func heat_from(at: Vector2i) -> String:
	var toward := fields.heat_from(self, at)
	return compass(toward) if toward.length() > 0.01 else ""


## The compass point [param offset] (a cell offset) lies toward, by the
## level's north: "north-east".
func compass(offset: Vector2) -> String:
	return COMPASS[bearing_index(offset)]


## 0 north .. 7 north-west, clockwise, for [param offset].
func bearing_index(offset: Vector2) -> int:
	var up := Vector2(north)
	var east := Vector2(-up.y, up.x)  # A quarter turn clockwise on the map.
	var degrees := rad_to_deg(atan2(offset.dot(east), offset.dot(up)))
	return posmod(roundi(degrees / 45.0), 8)


## The door on edge [param key], or null.
func door_on(key: Vector3i) -> Door:
	return _doors.get(key)


## Zone [param zone_name]'s plate set [param id] (terrain "plates", the
## co-op family tomb) held: every plate of it ([param index] -1), or the
## plate [param index] alone, held by anything standing on its cell (a
## player, a companion, a monster, a boulder), or, on a plate with a need
## (813 amended (3)), by what plate_weighs says. False for none.
func plate_held(zone_name: String, id: String, index := -1) -> bool:
	var each: Zone = zones.get(zone_name)
	if each == null:
		return false
	for plate: Dictionary in each.plates:
		if plate["id"] != id:
			continue
		var cells: Array = plate["cells"]
		if index >= 0:
			return index < cells.size() and plate_holder(each, plate, index) != null
		for k in cells.size():
			if plate_holder(each, plate, k) == null:
				return false
		return true
	return false


## What holds plate [param index] of set [param plate] in [param each] (a
## zone): the body on its cell if it weighs enough (plate_weighs), or null.
func plate_holder(each: Zone, plate: Dictionary, index: int) -> GridEntity:
	var body := plate_body(each, plate["cells"][index])
	return body if plate_weighs(body, plate_need(plate, index)) else null


## Plate [param index]'s need in kg (813 amended (3)): 0 for none.
static func plate_need(plate: Dictionary, index: int) -> float:
	var need: Array = plate.get("need", [])
	return float(need[index]) if index < need.size() else 0.0


## Whether [param body] holds a plate that needs [param need] kg (813
## amended (3), the co-op forge's treadle): anything where none is needed;
## else a player or a companion whatever they weigh (the coordinator: the
## weight keeps imps and empty crates off, never a person), or a body of
## at least [param need] (its mass, what it carries in: a cart's load).
static func plate_weighs(body: GridEntity, need: float) -> bool:
	if body == null:
		return false
	return need <= 0.0 or body is Player or body is Companion or body.mass >= need


## What stands on plate cell [param cell] of [param each] (a zone), or null.
func plate_body(each: Zone, cell: Vector2i) -> GridEntity:
	var body: GridEntity = each.occupancy.get(cell)
	return body if body != null and is_instance_valid(body) and body.spawned else null


## The zone's hidden niche (608 amended: the marker every clue to the hidden
## door points at): {cell (its floor cell, the one stepped from), edge (its
## door's edge key), open (the door found: open)}; {} in a zone with none.
func hidden_niche() -> Dictionary:
	for key: Vector3i in niche_edges:
		if niche_edges[key] == "hidden":
			var door := door_on(key)
			return {"cell": niche_cells.get(key, Terrain.edge_cells(key)[0]), "edge": key, "open": door != null and door.open}
	return {}


func get_doors() -> Array[Door]:
	var doors: Array[Door] = []
	doors.assign(_doors.values())
	return doors


## A creature standing on either side of a door opens or closes it. Takes
## the entity's step time, like a move. False if it cannot.
func try_toggle_door(entity: GridEntity, key: Vector3i) -> bool:
	if not Net.is_authority():
		return false
	if not entity.spawned or not entity.is_creature() or is_stunned(entity) \
			or tick < entity.next_move_tick:
		return false
	var door: Door = _doors.get(key)
	if door == null or door.is_broken() or entity.tile not in Terrain.edge_cells(key):
		return false
	if not door.open and door.lock != "" and not has_key(entity, door.lock):
		noise(entity.tile, Senses.NOISE_RATTLE, &"door_rattle", entity)
		return false  # Locked, and no key: it rattles.
	_set_door(door, not door.open, entity)
	entity.next_move_tick = tick + entity.move_ticks
	return true


## Whether [param entity] may open [param door] by walking into it: a
## creature, with the key to its lock if it has one, and a monster only if
## it opens doors and will now (Monster.opens_doors_now).
func may_open(entity: GridEntity, door: Door) -> bool:
	if not entity.is_creature():
		return false
	if door.lock != "" and not has_key(entity, door.lock):
		return false
	return opens_doors_now(entity)


## Whether [param entity]'s walks go through closed doors now (a monster's
## own say; any other creature does).
func opens_doors_now(entity: GridEntity) -> bool:
	return (entity as Monster).opens_doors_now() if entity is Monster else entity.is_creature()


## Whether [param entity] holds the key to [param lock]: key_check, which
## the items say (none of anyone's till they do).
func has_key(entity: GridEntity, lock: String) -> bool:
	return bool(key_check.call(entity, lock))


## A blow at a closed door from beside it (a monster that cannot open it,
## breaking through): [param amount] of damage, wood only (_hit_door), at
## the cost of an attack's cooldown, as a swing that way. False if it
## cannot now.
func try_bash_door(entity: GridEntity, key: Vector3i, amount: int) -> bool:
	if not Net.is_authority():
		return false
	if not entity.spawned or not entity.is_creature() or is_stunned(entity) \
			or tick < entity.next_attack_tick or tick < entity.next_move_tick:
		return false
	var door: Door = _doors.get(key)
	var sides := Terrain.edge_cells(key)
	if door == null or door.is_open() or entity.tile not in sides:
		return false
	var direction: Vector2i = (sides[1] if entity.tile == sides[0] else sides[0]) - entity.tile
	entity.next_attack_tick = tick + entity.attack_ticks
	_halt_for_blow(entity, entity.next_attack_tick)
	entity._world_set_facing(direction)
	entity._world_swung(direction)
	_hit_door(door, amount, entity)
	return true


## A door held shut (573 amended: the Hall of Fallen Souls' door behind the
## first player in): closed and locked with [param lock], a key nobody
## holds, so it rattles and no walk opens it; stone while held, so no blow
## breaks it. Let go, the lock is lifted and it stays closed till someone
## opens it.
func hold_door(door: Door, held: bool, lock: String) -> void:
	if door == null:
		return
	if held:
		door.open = false
		door.lock = lock
		door.body_material = GridEntity.BodyMaterial.STONE
	elif door.lock == lock:
		door.lock = ""


func _set_door(door: Door, open: bool, by: GridEntity) -> void:
	if door.open == open:
		return
	door.open = open
	if _logs_for(by):
		_log("door: %s %s %s" % [by.name, "opened" if open else "closed", door.name])
	noise(by.tile, Senses.NOISE_DOOR, &"door", by)
	door_changed.emit(door, by)
	var partner := door_partner(door)
	if partner != null and partner.open != open and not partner.is_broken():
		partner.open = open
		door_changed.emit(partner, by)


## The other leaf of [param door]'s double door (725): in a generated
## level's halls each pair of door edges side by side (Level.door_pairs,
## as the client draws them) swings as one; null elsewhere, for a locked
## door or a niche's (608), or for one with no partner.
func door_partner(door: Door) -> Door:
	if door == null or door.lock != "" or not Level.regenerates(door.zone):
		return null
	var each: Zone = zones.get(door.zone, zone) if Net.is_authority() else zone
	var doors: Dictionary[Vector3i, Door] = _doors if each == zone else each.doors
	var free := func(key: Vector3i) -> bool: return doors.has(key) and doors[key].lock == "" and not niche_edges.has(key)
	var pairs := Level.door_pairs(doors.keys(), free)
	for first: Vector3i in pairs:
		if first == door.key:
			return doors.get(pairs[first])
		if pairs[first] == door.key:
			return doors.get(first)
	return null


## Impact on a door, from a push against it: wood breaks once its hp is
## spent; anything else takes nothing.
func _hit_door(door: Door, amount: int, by: GridEntity) -> void:
	if door.is_broken() or door.body_material != GridEntity.BodyMaterial.WOOD or amount <= 0:
		return
	door.hp = maxi(door.hp - amount, 0)
	_log("door: %s takes %d from %s (%d left)" % [door.name, amount, by.name, door.hp])
	var at: Vector2i = Terrain.edge_cells(door.key)[0]
	if door.is_broken():
		_log("door: %s broke" % door.name)
		door.open = true
		noise(at, Senses.NOISE_DOOR_BROKEN, &"door_broken", by)
	else:
		noise(at, Senses.NOISE_DOOR_STRUCK, &"door_struck", by)
	door_changed.emit(door, by)


## [param by] moves what is in [param from]'s slot [param from_slot] into
## [param to]'s slot [param to_slot], swapping with whatever is there. Each
## side is [param by] itself or something it can reach (reaches); the slot
## taken from must hold something. [param by] is a player or a companion,
## alike. Each instance moves with its id and its history is written: a
## new carrier, "found" the first time anyone carries it, "given" from one
## carrier to another. False, and nothing moves, otherwise.
## A stack (decision 619) moves whole, or [param count] of its units (0:
## all): onto an empty slot that many split off, onto a stack they join (as
## many as it has room for), onto anything else the stacks swap whole. A
## depot or a shop takes that many, one by one; the priest one.
func try_transfer(by: GridEntity, from: GridEntity, from_slot: int, to: GridEntity, to_slot: int, count := 0) -> bool:
	if not Net.is_authority():
		return false
	if not _can_handle(by) or not reaches(by, from) or not reaches(by, to):
		return false
	if from_slot < 0 or from_slot >= from.slots.size() or to_slot < 0 or to_slot >= to.slots.size():
		return false
	if from == to and from_slot == to_slot:
		return false
	var item := from.slots[from_slot]
	if item.is_empty():
		return false
	if from is Chest and (from as Chest).temple and from != to and not _collects(by, from, from_slot):
		traded.emit(by, from, "that waits for someone else")
		return false
	if from != to and soulbound(slot_uid(from, from_slot)):
		return false  # Never given to the priest, banked or sold (decision 573 amended).
	if from != to and satchel_held(from, from_slot):
		slot_refused.emit(by, SATCHEL_FULL)  # Off only once its row is empty (819 amended).
		return false
	if to is Chest and (to as Chest).temple:
		return _hand_to_priest(by, from, from_slot, to)
	if to is Chest and (to as Chest).depot:
		return _each_unit(from, from_slot, count, func() -> bool: return _bank(by, from, from_slot, to))
	if to is Chest and (to as Chest).shop:
		return _each_unit(from, from_slot, count, func() -> bool: return _sell(by, from, from_slot, to))
	var uid := slot_uid(from, from_slot)
	var other_uid := slot_uid(to, to_slot)
	if from != to and (soulbound(uid) or soulbound(other_uid)):
		return false  # It stays with its player (decision 573 amended).
	# A companion may turn a thing down (decision 555: grave goods, or her
	# bond gone sullen); she says why.
	if from != to and to.has_method("turns_down") and not str(to.call("turns_down", by, uid, other_uid)).is_empty():
		return false
	# Both sides' uids as long as their slots before anything moves: a
	# container that never held anything has none yet (playtest's cart).
	_fit_uids(from)
	_fit_uids(to)
	# A split onto an empty slot, or units joining a stack (decision 619).
	var all := slot_count(from, from_slot)
	var some := all if count <= 0 else mini(count, all)
	if other_uid != 0 and stacks_onto(other_uid, uid, 1, false) or other_uid == 0 and some < all:
		return _move_units(by, from, from_slot, to, to_slot, some) > 0
	# New arrays, so each synchronizer sees a change.
	var taken := from.slots.duplicate()
	var taken_uids := from.slot_items.duplicate()
	var other := to.slots[to_slot]
	taken[from_slot] = other
	taken_uids[from_slot] = other_uid
	if from == to:
		taken[to_slot] = item
		taken_uids[to_slot] = uid
		if not hands_allow(from, taken):
			return _refused(by, from, taken)
		from.slots = taken
		from.slot_items = taken_uids
	else:
		var given := to.slots.duplicate()
		var given_uids := to.slot_items.duplicate()
		given[to_slot] = item
		given_uids[to_slot] = uid
		if not hands_allow(from, taken):
			return _refused(by, from, taken)
		if not hands_allow(to, given):
			return _refused(by, to, given)
		from.slots = taken
		from.slot_items = taken_uids
		to.slots = given
		to.slot_items = given_uids
		# Each unit of a stack goes with its first (decision 619).
		for each in [uid] + Array(items.stack_of(uid)):
			_moved_item(each, from, to)
			if to is Resident and by is Player and from != to:
				handed.emit(by, to, item, each)  # A gift to one of the town's people (decision 443).
		for each in ([other_uid] + Array(items.stack_of(other_uid))) if other_uid != 0 else []:
			_moved_item(each, to, from)
		if from is Chest and (from as Chest).temple and towns != null:
			towns.release_held(temple_town(from), owner_of(by), uid)
	_log("slots: %s moved %s from %s %d to %s %d%s" % [by.name, item, from.name, from_slot, to.name, to_slot,
		"" if other.is_empty() else " (swapping %s)" % other])
	_slots_changed(from)
	if to != from:
		_slots_changed(to)
	for side in [from, to]:
		if side is Chest:
			noise(side.tile, Senses.NOISE_RUMMAGE, &"rummage", by)
			break
	return true


## [param by] takes the thing in [param from]'s slot [param slot] out of the
## slots altogether (to the stockpile, to be eaten...): its uid, and the
## slot is empty; 0, and nothing moves, if it cannot (try_transfer's
## rules). Whoever has it now says where it is (items.place) or ends it.
func take_item(by: GridEntity, from: GridEntity, slot: int) -> int:
	if not Net.is_authority() or not _can_handle(by) or not reaches(by, from):
		return 0
	if slot < 0 or slot >= from.slots.size() or from.slots[slot].is_empty():
		return 0
	_log("slots: %s took %s out of %s %d" % [by.name, from.slots[slot], from.name, slot])
	return _take_out(from, slot)


## The thing in [param from]'s slot [param slot] out of its slots, no
## questions asked (take_item's after its rules; hurl's): its uid, the slot
## empty, nowhere till its new holder says (items.place). Of a stack
## (decision 619), one unit, the rest staying.
func _take_out(from: GridEntity, slot: int) -> int:
	if slot < 0 or slot >= from.slots.size() or from.slots[slot].is_empty():
		return 0
	if soulbound(slot_uid(from, slot)):
		return 0  # Not dropped, thrown, eaten or banked (decision 573 amended).
	if satchel_held(from, slot):
		return 0  # A satchel holding things stays worn (819 amended).
	var uid := _unit_out(from, slot)
	items.place(uid, "")
	_slots_changed(from)
	return uid


## [param by] puts the instance [param uid] (from the stockpile...) into
## [param to]'s empty slot [param slot], or onto the stack there it joins
## (decision 619). False, and nothing moves, if it cannot (try_transfer's
## rules; an unknown uid; a full slot).
func put_item(by: GridEntity, to: GridEntity, slot: int, uid: int) -> bool:
	if not Net.is_authority() or not _can_handle(by) or not reaches(by, to):
		return false
	var id := items.id_of(uid)
	if id.is_empty() or not Items.exists(id) or slot < 0 or slot >= to.slots.size():
		return false
	if not to.slots[slot].is_empty():
		if not stacks_onto(slot_uid(to, slot), uid):
			return false
		_join(to, slot, uid)
		var holder := _carrier_of(to)
		items.place(uid, holder_key(to), holder[0], holder[1])
		_taken(uid, to, "")
		_log("slots: %s put %s onto %s %d (%d)" % [by.name, id, to.name, slot, slot_count(to, slot)])
		_slots_changed(to)
		return true
	_fit_uids(to)
	var given := to.slots.duplicate()
	var given_uids := to.slot_items.duplicate()
	given[slot] = id
	given_uids[slot] = uid
	if not hands_allow(to, given):
		return false
	to.slots = given
	to.slot_items = given_uids
	var carrier := _carrier_of(to)
	items.place(uid, holder_key(to), carrier[0], carrier[1])
	_taken(uid, to, "")
	_log("slots: %s put %s into %s %d" % [by.name, id, to.name, slot])
	_slots_changed(to)
	return true


## Whether [param slots] (what [param entity]'s would be) keep to the
## hands: in a carrier's hands (Items.RIGHT_HAND, LEFT_HAND) only things
## that can be held; a two-handed one only in the right hand, the left
## then empty; and to the armour slot (worn_refusal). Anything else (a
## chest) has no hands.
func hands_allow(entity: GridEntity, slots: PackedStringArray) -> bool:
	if not has_hands(entity) or slots.size() < Items.HANDED:
		return true
	if not worn_refusal(entity, slots).is_empty():
		return false
	var right := slots[Items.RIGHT_HAND]
	var left := slots[Items.LEFT_HAND]
	for held in [right, left]:
		if not held.is_empty() and int(Items.def(held).get("hands", 0)) == 0:
			return false
	if not left.is_empty() and int(Items.def(left)["hands"]) == 2:
		return false
	return right.is_empty() or int(Items.def(right)["hands"]) < 2 or left.is_empty()


## Why [param slots] (what [param entity]'s would be) break the worn
## slots' rule (decisions 622, 788): only armour in the armour slot ("only
## armour is worn there"), only a thing of a worn slot's kind in it, and a
## worn thing never in a hand ("armour is worn, not held"; its catalog
## hands 0 says so too); "" if they keep to it, or for anything without
## hands.
func worn_refusal(entity: GridEntity, slots: PackedStringArray) -> String:
	if not has_hands(entity) or slots.size() <= Items.ARMOUR:
		return ""  # No armour slot: nothing worn to keep to.
	for slot: int in Items.WORN:
		if slot < slots.size() and not slots[slot].is_empty() and Items.worn_kind(slots[slot]) != Items.WORN[slot]:
			return "only armour is worn there" if slot == Items.ARMOUR else WORN_REFUSALS[Items.WORN[slot]]
	var satchel := satchel_refusal(entity, slots)
	if not satchel.is_empty():
		return satchel
	for hand in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		var kind := Items.worn_kind(slots[hand])
		if kind == "body":
			return "armour is worn, not held"
		if not kind.is_empty():
			return "the %s is worn, not held" % Items.name_of(slots[hand])
	return ""


## What a worn slot of each kind says to a thing that isn't of it (788):
## voice's words.
const WORN_REFUSALS := {"head": "only a hat or a helm is worn there", "neck": "only an amulet is worn there",
	"back": "only a cloak is worn there", "feet": "only boots are worn there", "ring": "only a ring is worn there",
	"charm": "only a charm is worn there", "bag": "only a satchel is worn there"}
## The satchel's refusals (819 amended; voice's words): taking off a
## satchel whose row holds things, and putting a thing in the row with none
## worn.
const SATCHEL_FULL := "empty the satchel first"
const SATCHEL_NONE := "wear a satchel first"


## The satchel's rule for [param entity]'s [param slots] (819 amended): its
## row holds things only while a satchel is worn, so a worn one won't come
## off holding things (SATCHEL_FULL) and nothing goes in with none worn
## (SATCHEL_NONE); "" if they keep to it. A row left holding things without
## one (a level's or an admin's slots) may still be emptied, so nothing in
## it is ever stuck.
func satchel_refusal(entity: GridEntity, slots: PackedStringArray) -> String:
	if Items.wears_satchel(slots) or not Items.satchel_holds(slots):
		return ""
	if Items.wears_satchel(entity.slots):
		return SATCHEL_FULL
	for i in Items.SATCHEL_SLOTS:
		if i < slots.size() and not slots[i].is_empty() and (i >= entity.slots.size() or slots[i] != entity.slots[i]):
			return SATCHEL_NONE
	return ""


## Whether [param entity]'s [param slot] is a worn satchel whose row holds
## things (819 amended): it doesn't leave its slot by any way (sold, given,
## banked, traded, thrown) till the row is empty, so nothing in the row is
## ever lost with it.
func satchel_held(entity: GridEntity, slot: int) -> bool:
	return slot == Items.BAG and has_hands(entity) and Items.wears_satchel(entity.slots) and Items.satchel_holds(entity.slots)


## False, a move refused: [param by] is told why if it broke the armour
## slot's rule for [param entity]'s [param slots] (slot_refused).
## [param by] equips what is in [param carrier]'s pack slot [param slot]
## (decision 722; Jeff: "double click equips item, for weapons that swaps
## weapon into the correct hand, for armor that swaps armor into armor slot.
## if you have an no inventory room it doesn't work"): armour to the armour
## slot, a shield to the left hand, a held thing to the right (a two-handed
## one empties the left too); what was there goes to the pack, into the
## slot it left and then the first free ones. A hand or the armour slot
## given: it is taken off into the pack. [param carrier] is [param by] or a
## companion it reaches. "" when done, else why (said through slot_refused);
## nothing moves then. Server only.
func try_equip(by: GridEntity, carrier: GridEntity, slot: int) -> String:
	if not Net.is_authority() or not _can_handle(by) or not reaches(by, carrier) or not has_hands(carrier):
		return "not yours to change"
	if slot < 0 or slot >= carrier.slots.size() or carrier.slots[slot].is_empty():
		return "nothing there"
	var id := carrier.slots[slot]
	var slots := carrier.slots.duplicate()
	var uids := slot_uids(carrier)
	var why := ""
	if not Items.is_pack(slot):
		var off := slots.duplicate()
		off[slot] = ""  # The pack it leaves (World.pack_slots, 819).
		var free := -1
		for each: int in Items.pack_slots_of(off):
			if each < off.size() and off[each].is_empty():
				free = each
				break
		if free < 0:
			why = "no room in your pack for the %s" % Items.name_of(id)
		else:
			slots[free] = id
			uids[free] = uids[slot]
			slots[slot] = ""
			uids[slot] = 0
	else:
		var targets: Array[int] = []  # Where it goes first, then what else must be emptied.
		var kind := Items.worn_kind(id)
		if not kind.is_empty():
			var places := Items.worn_slots(kind)  # A ring: the first free of its two.
			targets = [places[0]]
			for place in places:
				if place < slots.size() and slots[place].is_empty():
					targets = [place]
					break
		elif Items.has_tag(id, "shield"):
			targets = [Items.LEFT_HAND]
			if not slots[Items.RIGHT_HAND].is_empty() and int(Items.def(slots[Items.RIGHT_HAND]).get("hands", 1)) == 2:
				targets.append(Items.RIGHT_HAND)
		elif int(Items.def(id).get("hands", 0)) == 2:
			targets = [Items.RIGHT_HAND, Items.LEFT_HAND]
		elif int(Items.def(id).get("hands", 0)) == 1:
			targets = [Items.RIGHT_HAND]
			# 619 amended (6): arrows never unseat a bow; they go to the
			# bow's other hand, joining arrows they stack onto there.
			var nock := _nocking_hand(carrier) if not Items.ammo_of(id).is_empty() else -1
			if nock >= 0:
				if stacks_onto(uids[nock], uids[slot], 1, false):
					_move_units(by, carrier, slot, carrier, nock, slot_count(carrier, slot))
					return ""  # What doesn't fit stays on its square.
				targets = [nock]
		else:
			why = "the %s can't be held or worn" % Items.name_of(id)
		if why.is_empty():
			var out_ids: Array[String] = []
			var out_uids: Array[int] = []
			for target in targets:
				if not slots[target].is_empty():
					out_ids.append(slots[target])
					out_uids.append(uids[target])
					slots[target] = ""
					uids[target] = 0
			slots[targets[0]] = id
			uids[targets[0]] = uids[slot]
			slots[slot] = ""
			uids[slot] = 0
			for i in out_ids.size():
				var into := slot if i == 0 else -1
				if into < 0:
					for each: int in Items.pack_slots_of(slots):
						if each < slots.size() and slots[each].is_empty():
							into = each
							break
				if into < 0:
					why = "no room in your pack for the %s" % Items.name_of(out_ids[i])
					break
				slots[into] = out_ids[i]
				uids[into] = out_uids[i]
	if why.is_empty() and not hands_allow(carrier, slots):
		why = worn_refusal(carrier, slots)
		if why.is_empty():
			why = "the %s can't be held so" % Items.name_of(id)
	if not why.is_empty():
		slot_refused.emit(by, why)
		return why
	carrier.slots = slots
	carrier.slot_items = uids
	_log("slots: %s equipped %s on %s from %d" % [by.name, id, carrier.name, slot])
	_slots_changed(carrier)
	return ""


## The hand arrows equipped from [param entity]'s pack go to (619 amended
## (6), the coordinator's rule): the other of a hand holding a bow (the left
## first, as drawn_slot reads), so equipping arrows never moves a bow out of
## a hand; -1 with no bow held.
func _nocking_hand(entity: GridEntity) -> int:
	for hand in [Items.LEFT_HAND, Items.RIGHT_HAND]:
		var held := entity.slots[hand]
		if not held.is_empty() and Items.verb_of(held).get("kind") == "ranged":
			return Items.RIGHT_HAND if hand == Items.LEFT_HAND else Items.LEFT_HAND
	return -1


func _refused(by: GridEntity, entity: GridEntity, slots: PackedStringArray) -> bool:
	var why := worn_refusal(entity, slots)
	if not why.is_empty():
		slot_refused.emit(by, why)
	return false


## The armour [param entity] wears (decision 622): Items.armour_of its
## armour slot's thing, {look, stats}; {} for none. What reads a stat
## (combat's deflections, the bow's draw) reads this.
func worn_armour(entity: GridEntity) -> Dictionary:
	if not is_instance_valid(entity) or entity.slots.size() <= Items.ARMOUR:
		return {}
	return Items.armour_of(entity.slots[Items.ARMOUR])


## [param amount] of a blow on [param target] after its worn armour's
## [param stat] (decision 622, combat's side: "deflect_shot" for a shot,
## after a shield; "deflect_pierce" for a backstab or a reach verb's blow,
## after the guard): that share turned, rounded, at least 1 through. 0
## stays 0; no armour, the amount.
func armour_turns(target: GridEntity, amount: int, stat: String) -> int:
	var share := clampf(float(worn_armour(target).get(stat, 0.0)), 0.0, 1.0)
	if amount <= 0 or share <= 0.0:
		return amount
	return maxi(1, amount - roundi(amount * share))


## The share of its breath [param entity]'s whole load leaves it (decision
## 676, in place of 622's armour kg / 100): 1 over load_scale of the arms'
## and the body's together against its own mass; 1 under load_free.
func load_breath(entity: GridEntity) -> float:
	return 1.0 / load_scale(entity.load_arms + entity.load_body, load_capacity(entity))


## A weapon (a thing with a verb) lying on [param monster]'s cell or a
## cell beside it in reach, that it has a free hand for (decision 347):
## that cell, else NO_CELL. Cheap: at most nine ground lookups. For the
## monster's AI to ask before try_pick_up_weapon.
func weapon_near(monster: GridEntity) -> Vector2i:
	if not monster is Monster or not monster.spawned:
		return NO_CELL
	for cell: Vector2i in [monster.tile] + Array(DIRECTIONS).map(func(d: Vector2i) -> Vector2i: return monster.tile + d):
		if not zone.ground.has(cell) or cell != monster.tile and not can_melee(monster.tile, cell):
			continue
		if _weapon_index(monster, cell) >= 0:
			return cell
	return NO_CELL


## The first weapon in the pile on [param cell] that [param monster] has a
## free hand for and lifts (its kind's "lifts"), by its index there; -1 for none.
func _weapon_index(monster: GridEntity, cell: Vector2i) -> int:
	var ids := ground_at(cell)
	var uids := ground_uids(cell)
	var lifts: float = (monster as Monster).lifts if monster is Monster else INF
	for i in ids.size():
		if not Items.verb_of(ids[i]).is_empty() and _free_hand(monster, ids[i]) >= 0 and not axe_bound(uids[i]) \
				and Items.weight_of(ids[i]) <= lifts:
			return i
	return -1


## The hand [param entity] could hold [param id] in (Items.RIGHT_HAND,
## LEFT_HAND), -1 for none: a two-handed thing only with both hands empty,
## in the right; a monster with no hands yet has both free.
func _free_hand(entity: GridEntity, id: String) -> int:
	var hands := int(Items.def(id).get("hands", 0))
	if hands == 0:
		return -1
	var right := entity.slots[Items.RIGHT_HAND] if entity.slots.size() >= Items.HANDED else ""
	var left := entity.slots[Items.LEFT_HAND] if entity.slots.size() >= Items.HANDED else ""
	if not right.is_empty() and int(Items.def(right).get("hands", 1)) == 2:
		return -1
	if hands == 2:
		return Items.RIGHT_HAND if right.is_empty() and left.is_empty() else -1
	if right.is_empty():
		return Items.RIGHT_HAND
	return Items.LEFT_HAND if left.is_empty() else -1


## [param monster] takes up a weapon lying beside it (weapon_near) into a
## free hand (decision 347): its slots become a carrier's if they were
## not (the pack, then the hands; decision 338), the thing's history says
## who took it up, and it weighs on the monster's mass. The monster's AI
## decides when (a monster kind's "picks_up"). False, cheaply, with none
## near or no free hand.
func try_pick_up_weapon(monster: GridEntity) -> bool:
	if not Net.is_authority() or not monster is Monster or not monster.spawned or monster.hp <= 0 or is_stunned(monster):
		return false
	var cell := weapon_near(monster)
	if cell == NO_CELL:
		return false
	var index := _weapon_index(monster, cell)
	var id := ground_at(cell)[index]
	var hand := _free_hand(monster, id)
	var uid := take_from_ground(cell, index)
	if uid == 0:
		return false
	if monster.slots.size() != Items.CARRIED:
		var kept := Items.tidy(monster.slots, Items.CARRIED)
		_fit_uids(monster)
		var uids := monster.slot_items.duplicate()
		uids.resize(Items.CARRIED)
		monster.slots = kept
		monster.slot_items = uids
	var given := monster.slots.duplicate()
	var given_uids := monster.slot_items.duplicate()
	given[hand] = id
	given_uids[hand] = uid
	monster.slots = given
	monster.slot_items = given_uids
	items.place(uid, holder_key(monster), holder_key(monster), _label_of(monster))
	items.note(uid, "taken up", "by %s" % _label_of(monster), zone.name, monster.tile)
	_taken(uid, monster, "")
	_log("pick up: %s takes up %s from %s" % [monster.name, id, cell])
	_slots_changed(monster)
	return true


## A player or a companion: something with hands (Items.HANDED slots or more).
func has_hands(entity: GridEntity) -> bool:
	return (entity is Player or entity.keeper_peer != 0) and entity.slots.size() >= Items.HANDED


## Whether [param entity] fights with what is in its hands: one with hands
## (has_hands), or a monster given them (its kind's or its entry's
## "wields", Level; decision 338). Only for fighting: a monster's hands are
## not a carrier's (nobody hands it things or bandages it).
func holds_in_hands(entity: GridEntity) -> bool:
	return has_hands(entity) or (entity is Monster or entity is Resident) and entity.slots.size() >= Items.HANDED  # A guard's spear (791).


## The verb [param attacker]'s blow is struck with (decision 338): its
## wielded weapon's (Items.verb_of), or its kind's own with it (a monster's
## row's "blows", 603 amended: the draugr's axe), but for a bow, which is
## no club (its numbers are the shot's); {} for bare hands.
func blow_verb(attacker: GridEntity) -> Dictionary:
	var id := wielded(attacker)
	var own: Variant = (attacker as Monster).blows.get(id) if attacker is Monster and not id.is_empty() else null
	var verb: Dictionary = own if own is Dictionary else Items.verb_of(id)
	return {} if verb.get("kind") == "ranged" else verb


## Weapon memory (decision 766; Jeff's words in the advancement page's
## "Weapon memory"): each weapon art a player practises fills with use and
## cools as they take up another, felt in the weapon's handling, never in
## its damage. Swordplay fills from sword blows landed on monsters and
## blows parried on the sword; the bow from full draws let go and arrows
## that hit a monster (the arena's dummy, never_dies, at half). A deed adds
## ART_RATE times its worth times what is left to the art's cap, three times
## that below the art's peak (it comes back faster than it first grew).
## Using one art never takes from another (766 amended (4); Jeff's "more of
## a bonus than a penalty"): only an art quiet past its grace (20 minutes
## online) fades, by ART_IDLE a minute of play (a player crafting all
## evening barely loses any), and comes back three times as fast. Offline
## nothing moves.
const ARTS := {"sword": "swordplay", "bow": "bow"}
const ART_RATE := 0.01
const ART_REGROW := 3.0
const ART_IDLE := 0.001
const ART_GRACE_MIN := 20.0
const ART_DEED_BLOW := 1.0
const ART_DEED_PARRY := 1.5
const ART_DEED_LOOSE := 0.5
const ART_DEED_HIT := 1.0
## Their full effects, at a memory of 1: the sword's time between blows
## 15% shorter and its parry arc 15 degrees wider either side; the bow drawn
## 15% quicker and its cone 25% narrower at every hold.
const ART_SWORD_RECOVER := 0.15
const ART_SWORD_ARC := PI / 12.0
const ART_BOW_DRAW := 0.15
const ART_BOW_STEADY := 0.25


## The shape of [param entity]'s [param art] (766): {cap: the most it fills
## to, fade: the multiple of its cooling and fading, grace_min: the minutes
## online it stays warm unused}. The same for everyone until ways exist;
## a way (a ranger's bow) raises its cap and slows its fade here.
func art_shape(_entity: GridEntity, _art: String) -> Dictionary:
	return {"cap": 1.0, "fade": 1.0, "grace_min": ART_GRACE_MIN}


## What [param entity]'s [param art] feels like now, 0..1 (766): a player's
## replicated art_feel; 0 for anyone else.
## A crouched player's pace, times a walk's speed (decision 784 amended (2)):
## CROUCH_PACE until combat's Stealth curve lifts it (to about 0.6).
func crouch_pace(_entity: GridEntity) -> float:
	return CROUCH_PACE


const CROUCH_PACE := 0.25
## A crouched player's steps are heard CROUCH_NOISE as far (never under one
## cell), and it is seen from CROUCH_SEEN as far (Senses.sees; never under
## Senses.SEEN_LEAST).
const CROUCH_NOISE := 0.5
const CROUCH_SEEN := 0.8


## How far [param entity]'s footstep carries (Senses.step_radius, by its
## mass); creeping, CROUCH_NOISE of that, never under one cell (784 amended (2)).
func step_noise(entity: GridEntity) -> int:
	var step := Senses.step_radius(entity)
	return maxi(1, roundi(step * CROUCH_NOISE)) if crouching(entity) else step


## Whether [param entity] creeps (a crouched player; 784 amended (2)).
func crouching(entity: GridEntity) -> bool:
	return entity is Player and (entity as Player).crouched


func art_feel(entity: GridEntity, art: String) -> float:
	return clampf(float((entity as Player).art_feel.get(art, 0.0)), 0.0, 1.0) if entity is Player else 0.0


## A deed's worth against [param target] (766): the arena's dummy, which
## never dies, half.
func _art_worth(target: GridEntity) -> float:
	return 0.5 if target is Monster and (target as Monster).never_dies else 1.0


## [param entity] did a deed worth [param deed] in [param art] (766): the
## art fills toward its cap (three times as fast below its peak), its quiet
## time starts again; no other art is touched. Players only; server only.
func practise(entity: GridEntity, art: String, deed: float) -> void:
	if not Net.is_authority() or entity is not Player or deed <= 0.0:
		return
	var player := entity as Player
	var own: Dictionary = player.arts.get(art, {"m": 0.0, "peak": 0.0, "quiet": 0})
	var shape := art_shape(player, art)
	var m := float(own["m"])
	var gain := ART_RATE * deed * maxf(0.0, float(shape["cap"]) - m) * (ART_REGROW if m < float(own["peak"]) else 1.0)
	own["m"] = minf(float(shape["cap"]), m + gain)
	own["peak"] = maxf(float(own["peak"]), float(own["m"]))
	own["quiet"] = 0
	player.arts[art] = own
	_art_moved(player, art, m)
	_mark_arts(player)  # Told if its peak or fading changed (766 amended).


## The ticks an art stays warm unused, by its [param shape] (art_shape).
func art_grace_ticks(shape: Dictionary) -> int:
	return roundi(float(shape["grace_min"]) * 60.0 * TICK_RATE)


## Each tick, each player's arts grow quieter, and those quiet past their
## grace fade by ART_IDLE a minute (766). Server only.
func _tend_arts() -> void:
	if not Net.is_authority():
		return
	for entity in _entities:
		if entity is not Player or not entity.spawned or (entity as Player).arts.is_empty():
			continue
		var player := entity as Player
		for art: String in player.arts:
			var own: Dictionary = player.arts[art]
			own["quiet"] = int(own["quiet"]) + 1
			var shape := art_shape(player, art)
			if int(own["quiet"]) == art_grace_ticks(shape) + 1:
				_mark_arts(player)  # Fading from now (766 amended).
			if int(own["quiet"]) > art_grace_ticks(shape) and float(own["m"]) > 0.0:
				var was := float(own["m"])
				own["m"] = maxf(0.0, was - was * ART_IDLE * float(shape["fade"]) / (60.0 * TICK_RATE))
				_art_moved(player, art, was)


## [param saved] arts as a record keeps them (766): {art: {m, peak, quiet}},
## known arts only, each value in range; anything else (an older record's
## nothing) is {}.
func tidy_arts(saved: Variant) -> Dictionary:
	var out := {}
	if saved is Dictionary:
		for art: Variant in saved:
			var own: Variant = saved[art]
			if str(art) in ARTS.values() and own is Dictionary:
				var m := clampf(float(own.get("m", 0.0)), 0.0, 1.0)
				out[str(art)] = {"m": m, "peak": clampf(maxf(m, float(own.get("peak", m))), 0.0, 1.0),
					"quiet": maxi(0, int(own.get("quiet", 0)))}
	return out


## [param player]'s arts set whole (766), from their record or a test:
## {art: {m, peak, quiet}}, anything else dropped; art_feel follows.
func set_arts(player: Player, saved: Variant) -> void:
	player.arts = tidy_arts(saved)
	var feel := {}
	for art: String in player.arts:
		feel[art] = snappedf(float(player.arts[art]["m"]), 0.01)
	player.art_feel = feel
	_mark_arts(player, true)


## [param player]'s arts' marks (766 amended), for ui's practice bar:
## {art: [its peak to the hundredth, fading: quiet past its grace, so its
## memory is falling]}. The fill is art_feel.
func art_marks(player: Player) -> Dictionary:
	var marks := {}
	for art: String in player.arts:
		var own: Dictionary = player.arts[art]
		marks[art] = [snappedf(float(own["peak"]), 0.01), int(own["quiet"]) > art_grace_ticks(art_shape(player, art))]
	return marks


## arts_marked for [param player] when its marks differ from those last told
## (or always, [param force]: a spawn, set_arts). Server only.
func _mark_arts(player: Player, force := false) -> void:
	if not Net.is_authority():
		return
	var marks := art_marks(player)
	if not force and marks == player.arts_told:
		return
	player.arts_told = marks
	arts_marked.emit(player, marks)


## [param player]'s [param art] moved from [param was] (766): its felt
## value replicated when it shows to the hundredth, a log line when it
## crosses a tenth.
func _art_moved(player: Player, art: String, was: float) -> void:
	var m := float(player.arts[art]["m"])
	var feel := snappedf(m, 0.01)
	if not is_equal_approx(float(player.art_feel.get(art, -1.0)), feel):
		var shown := player.art_feel.duplicate()
		shown[art] = feel
		player.art_feel = shown  # A new dictionary, so it replicates.
	if floori(m * 10.0 + 0.0001) != floori(was * 10.0 + 0.0001):
		print("[arts] %s %s %.3f (peak %.3f)" % [player.name, art, m, float(player.arts[art]["peak"])])


## [param attacker]'s time between blows: its attack_ticks times its
## weapon's speed (blow_verb; a dagger quicker, a giant axe slower).
func attack_ticks_of(attacker: GridEntity) -> int:
	var quick := 1.0 - ART_SWORD_RECOVER * art_feel(attacker, "swordplay") if wielded(attacker) == "sword" else 1.0  # 766.
	return maxi(1, roundi(attacker.attack_ticks * float(blow_verb(attacker).get("speed", 1.0)) * quick))


## Whether [param attacker] stands behind [param target]: on the side
## away from where it faces (as a flanker's backstab reads it).
func is_behind(attacker: GridEntity, target: GridEntity) -> bool:
	return (body_centre(attacker) - body_centre(target)).dot(Vector2(target.facing)) < 0.0  # Centres (699).


## [param entity]'s slots changed: its mass follows what it carries (its
## base_mass and the things' weights), a stance whose thing left the hand
## ends, and slots_changed is emitted.
func _slots_changed(entity: GridEntity) -> void:
	_show_counts(entity)
	var worn: Variant = entity.get("worn")
	if worn is String:
		var now := entity.slots[Items.ARMOUR] if entity.slots.size() > Items.ARMOUR else ""
		if now != worn:
			entity.set("worn", now)  # The armour worn, replicated for the views (decision 622).
	_weigh(entity)
	_wear_charm(entity)
	if not entity.raised.is_empty() and off_hand(entity) != entity.raised:
		entity.raised = ""  # What it needed left the hand.
	_show_notes(entity)
	slots_changed.emit(entity)


## [param entity]'s mass: its base_mass (taken the first time) and what its
## slots hold (a chest, fixed in place, stays as it is).
func _weigh(entity: GridEntity) -> void:
	if entity.base_mass < 0.0:
		entity.base_mass = entity.mass
	var carried := 0.0
	if not entity is Chest:
		for slot in entity.slots.size():
			carried += Items.weight_of(entity.slots[slot]) * slot_count(entity, slot)  # Each unit (decision 619).
	entity.mass = entity.base_mass + carried + buff(entity, "mass")
	var load := load_of(entity)
	entity.load_arms = load["arms"]
	entity.load_body = load["body"]


## What [param entity] carries where (decision 676), kg to 0.1: {arms: its
## hands' things and its armour's arm share ("on": {arms, body} in the
## armour's row; none given, all on the body), body: the rest of its armour
## and its pack}. A chest carries nothing: it stands.
func load_of(entity: GridEntity) -> Dictionary:
	var arms := 0.0
	var body := 0.0
	if not entity is Chest:
		for slot in entity.slots.size():
			var kg := Items.weight_of(entity.slots[slot]) * slot_count(entity, slot)
			if slot == Items.LEFT_HAND or slot == Items.RIGHT_HAND:
				arms += kg
			elif slot == Items.ARMOUR:
				var share := clampf(float(Items.armour_of(entity.slots[slot]).get("on", {}).get("arms", 0.0)), 0.0, 1.0)
				arms += kg * share
				body += kg * (1.0 - share)
			else:
				body += kg
	return {"arms": snappedf(arms, 0.1), "body": snappedf(body, 0.1)}


## What [param entity]'s load is measured against (decision 676): its own
## mass, without what it carries or has eaten (the base mass the server
## takes; a client, which never weighs, has the spawned mass, the same).
func load_capacity(entity: GridEntity) -> float:
	return maxf(entity.base_mass if entity.base_mass > 0.0 else entity.mass, 1.0)


## The multiple a load of [param kg] against [param capacity] kg slows what
## it carries by (decision 676): 1 + load_k x its share past load_free; 1
## under it.
func load_scale(kg: float, capacity: float) -> float:
	return 1.0 + load_k * maxf(0.0, kg / maxf(capacity, 0.001) - load_free)


## [param entity]'s walk's multiple from its body's load (decision 676).
func walk_load(entity: GridEntity) -> float:
	return load_scale(entity.load_body, load_capacity(entity))


## [param entity]'s draw's multiple from its arms' load (decision 676):
## plate's arm share on top of a bow and arrows draws slower.
func arms_load(entity: GridEntity) -> float:
	return load_scale(entity.load_arms, load_capacity(entity) * ARMS_SHARE)


## The band [param entity]'s whole load is in (decision 676), for the pack
## sheet: "light", "burdened", "heavy" or "overloaded".
func load_band(entity: GridEntity) -> String:
	var share := (entity.load_arms + entity.load_body) / load_capacity(entity)
	if share < load_free:
		return "light"
	if share < load_heavy:
		return "burdened"
	return "heavy" if share < load_overloaded else "overloaded"


## Takes everything out of [param container] at once (economy banking a
## cart that reached the stockpile; a crate breaking): their uids, the
## slots empty. Whoever has them now says where they are (or ends them).
func empty_container(container: GridEntity) -> Array[int]:
	var uids: Array[int] = []
	if not Net.is_authority() or not is_instance_valid(container):
		return uids
	for slot in container.slots.size():
		var uid := slot_uid(container, slot)
		if uid != 0:
			var more := items.stack_of(uid)
			items.set_stack(uid, PackedInt32Array())
			for each in [uid] + Array(more):
				items.place(each, "")
				uids.append(each)
	if uids.is_empty():
		return uids
	var empty := PackedStringArray()
	empty.resize(container.slots.size())
	var none := PackedInt32Array()
	none.resize(container.slots.size())
	container.slots = empty
	container.slot_items = none
	_log("slots: %s emptied of %d things" % [container.name, uids.size()])
	_slots_changed(container)
	return uids


## The instance in [param entity]'s slot [param slot]: 0 for an empty slot;
## made now (ItemBook.mint, "stocked" there) for a thing that has none yet,
## as a level's chest has until someone first needs it.
func slot_uid(entity: GridEntity, slot: int) -> int:
	if slot < 0 or slot >= entity.slots.size() or entity.slots[slot].is_empty():
		return 0
	_fit_uids(entity)
	var uid := entity.slot_items[slot]
	if uid != 0 and items.id_of(uid) == entity.slots[slot]:
		return uid
	uid = items.mint(entity.slots[slot], "stocked", _label_of(entity), entity.zone, entity.tile, style_from(entity))
	items.mark_grave(uid, grave_from(entity), entity.zone, entity.tile)  # Decision 555.
	var carrier := _carrier_of(entity)
	items.place(uid, holder_key(entity), carrier[0], carrier[1])
	entity.slot_items[slot] = uid
	return uid


## The make of what [param entity] holds or keeps (decision 474): its
## props' "style" (a level's item_style, or its marker's own, put there by
## Level); "" for none.
static func style_from(entity: GridEntity) -> String:
	var props: Variant = entity.spawn_spec.get("props", {}) if is_instance_valid(entity) else {}
	return str(props.get("style", "")) if props is Dictionary else ""


## The grave goods source [param entity] is (decision 555): its label when
## its props say "grave" (a level's grave_goods, or its marker's own, put
## there by Level), else "".
func grave_from(entity: GridEntity) -> String:
	var props: Variant = entity.spawn_spec.get("props", {}) if is_instance_valid(entity) else {}
	return _label_of(entity) if props is Dictionary and props.get("grave") == true else ""


## Every slot's instance (slot_uid), made where missing: what a save keeps.
func slot_uids(entity: GridEntity) -> PackedInt32Array:
	for slot in entity.slots.size():
		slot_uid(entity, slot)
	return entity.slot_items.duplicate()


# --- Stacks (decision 619) ------------------------------------------------------

## Every unit in [param entity]'s [param slot] (decision 619): its first
## (slot_uid) and those stacked with it; none for an empty slot.
func slot_units(entity: GridEntity, slot: int) -> Array[int]:
	var units: Array[int] = []
	var first := slot_uid(entity, slot)
	if first != 0:
		units.append(first)
		units.append_array(Array(items.stack_of(first)))
	return units


## How many things [param entity]'s [param slot] holds: 0 empty, 1 alone,
## more for a stack (decision 619). Any peer: a client reads slot_counts.
func slot_count(entity: GridEntity, slot: int) -> int:
	if slot < 0 or slot >= entity.slots.size() or entity.slots[slot].is_empty():
		return 0
	if not Net.is_authority() or items == null:
		return entity.slot_counts[slot] if slot < entity.slot_counts.size() else 1
	var first := entity.slot_items[slot] if slot < entity.slot_items.size() else 0
	return 1 + (items.stack_of(first).size() if first != 0 else 0)


## [param entity]'s units of [param id] (decision 619), slot by slot:
## what a price in things (the healer's 5 herbs) is paid from.
func units(entity: GridEntity, id: String) -> Array[int]:
	var found: Array[int] = []
	for slot in entity.slots.size():
		if entity.slots[slot] == id:
			var here := slot_units(entity, slot)
			if not Items.ammo_of(id).is_empty():
				here.reverse()  # Bundles of arrows last first: the one in use is paid last (619 amended (4)).
			found.append_array(here)
	return found


## How many [param id] [param entity] carries, stacks counted unit by unit.
func count_of(entity: GridEntity, id: String) -> int:
	var count := 0
	for slot in entity.slots.size():
		if entity.slots[slot] == id:
			count += slot_count(entity, slot)
	return count


## The slot of [param entity]'s that unit [param uid] is in, first or
## stacked; -1 for none.
func slot_of_unit(entity: GridEntity, uid: int) -> int:
	if uid == 0:
		return -1
	for slot in entity.slots.size():
		if uid in slot_units(entity, slot):
			return slot
	return -1


## Takes [param uids], each one of [param entity]'s units (units), out of
## its slots: those taken, nowhere till their new holder says.
func take_units(entity: GridEntity, uids: Array[int]) -> Array[int]:
	var taken: Array[int] = []
	for uid in uids:
		var slot := slot_of_unit(entity, uid)
		if slot >= 0 and not soulbound(uid) and not satchel_held(entity, slot) and _unit_out(entity, slot, uid) == uid:
			items.place(uid, "")
			taken.append(uid)
	if not taken.is_empty():
		_slots_changed(entity)
	return taken


## Whether the instance [param uid] may join the stack [param first] heads
## (decision 619): the same kind, one that stacks, both clean alike (no
## name, binding, curse, blessing or mark, the same style and grave), and,
## if [param room], [param more] more fit.
func stacks_onto(first: int, uid: int, more := 1, room := true) -> bool:
	if first == 0 or uid == 0 or first == uid or not items.has(first) or not items.has(uid):
		return false
	var id := items.id_of(first)
	if id != items.id_of(uid) or Items.stack_of(id) <= 1:
		return false
	if not _plain(first) or not _plain(uid) or items.style_of(first) != items.style_of(uid) \
			or items.grave_of(first) != items.grave_of(uid) or items.is_starter(first) != items.is_starter(uid):
		return false  # Starter gear (736) stacks only with its own kind, so a stack is all one or the other.
	return not room or 1 + items.stack_of(first).size() + more <= Items.stack_of(id)


## Whether [param uid] has nothing of its own a stack would hide. A bundle
## of arrows (an "ammo" kind) stacks worn (619 amended (4)): its stack is
## kept in wear order (_order_ammo), so no bundle's wear is hidden.
func _plain(uid: int) -> bool:
	return items.name_of(uid).is_empty() and items.bound_to(uid).is_empty() and items.kept_from(uid).is_empty() \
		and items.blessed_for(uid).is_empty() and items.bane_of(uid).is_empty() and items.grudge_of(uid).is_empty() \
		and items.short_of(uid) >= 1.0 and (items.condition_of(uid) < 0 or not Items.ammo_of(items.id_of(uid)).is_empty())


## [param uid] joins the stack in [param entity]'s [param slot] (stacks_onto
## said it may); the caller places it and says the slots changed.
func _join(entity: GridEntity, slot: int, uid: int) -> void:
	var first := slot_uid(entity, slot)
	var more := items.stack_of(first)
	more.append(uid)
	items.set_stack(first, more)
	_order_ammo(entity, slot)


## A stack of bundles of arrows in [param entity]'s [param slot] put in wear
## order (619 amended (4), the coordinator's rule): the most worn with shots
## left first, then the less worn, the spent (condition 0) last. A shot
## wears the first (_wear_bundle), the slot's note shows the first's
## condition, and a unit leaving without a choice is the last (_unit_out),
## so the bundle in use stays and a stack never holds five half-worn ones.
## Called on every join and every wear; a unit going out keeps the order.
## Anything else, or one alone, is left as it is.
func _order_ammo(entity: GridEntity, slot: int) -> void:
	if slot < 0 or slot >= entity.slot_items.size() or Items.ammo_of(entity.slots[slot]).is_empty():
		return
	var first := entity.slot_items[slot]
	if first == 0 or items.stack_of(first).is_empty():
		return
	var units: Array[int] = [first]
	units.append_array(Array(items.stack_of(first)))
	var worn := func(uid: int) -> int:
		var left := items.condition_of(uid)
		return left if left > 0 else 1 << 20  # Spent last.
	var ordered := units.duplicate()
	ordered.sort_custom(func(a: int, b: int) -> bool:
		return worn.call(a) < worn.call(b) or worn.call(a) == worn.call(b) and units.find(a) < units.find(b))
	if ordered == units:
		return
	items.set_stack(first, PackedInt32Array())
	items.set_stack(ordered[0], PackedInt32Array(ordered.slice(1)))
	var uids := entity.slot_items.duplicate()
	uids[slot] = ordered[0]
	entity.slot_items = uids
	# 619 amended (5): the slot's first changed, so its holder's record must
	# hear of it (Main._on_slots_changed, through slots_changed). Without it the
	# record kept the spent bundle as the first, and a death, a relog or a trip
	# rebuilt the hand as that one alone, the rest lost (playtest's
	# look_arrows619b, step 4).
	_slots_changed(entity)


## The unit of [param entity]'s [param slot] that goes when [param uid] is
## asked for by a sale, a barter or a donation (619 amended (4)): a bundle
## of arrows in use (the stack's first) is never handed over while the
## stack holds another, the last going in its place, and one asked for
## that has already gone (a list naming the whole stack) is the last left.
## Anything else: [param uid] itself.
func _leaving(entity: GridEntity, slot: int, uid: int) -> int:
	if slot < 0 or slot >= entity.slots.size() or Items.ammo_of(entity.slots[slot]).is_empty():
		return uid
	var units := slot_units(entity, slot)
	if units.size() <= 1:
		return units[0] if not units.is_empty() and uid not in units else uid
	if uid == units[0] or uid not in units:
		return units[units.size() - 1]
	return uid


## One unit out of [param entity]'s [param slot] (decision 619): [param uid]
## if given, else the stack's last; the slot empty once its last unit goes,
## its next the first when the first goes. Its uid (0: nothing there); the
## caller places it and says the slots changed.
func _unit_out(entity: GridEntity, slot: int, uid := 0) -> int:
	var first := slot_uid(entity, slot)
	if first == 0:
		return 0
	var more := items.stack_of(first)
	if uid == 0:
		uid = more[more.size() - 1] if not more.is_empty() else first
	if uid != first:
		var at := more.find(uid)
		if at < 0:
			return 0
		more.remove_at(at)
		items.set_stack(first, more)
		return uid
	var left := entity.slots.duplicate()
	var left_uids := entity.slot_items.duplicate()
	items.set_stack(first, PackedInt32Array())
	if more.is_empty():
		left[slot] = ""
		left_uids[slot] = 0
	else:
		left_uids[slot] = more[0]
		items.set_stack(more[0], more.slice(1))
	entity.slots = left
	entity.slot_items = left_uids
	return first


## [param some] units from [param from]'s [param from_slot] into [param to]'s
## [param to_slot], empty or a stack they join, while there is room: how
## many moved (try_transfer's split and join).
func _move_units(by: GridEntity, from: GridEntity, from_slot: int, to: GridEntity, to_slot: int, some: int) -> int:
	var id := from.slots[from_slot]
	if to.slots[to_slot].is_empty():
		var trial := to.slots.duplicate()
		trial[to_slot] = id
		if not hands_allow(to, trial):
			return 0
	var moved := 0
	while moved < some and slot_count(from, from_slot) > 0:
		var uid := slot_uid(from, from_slot)
		var more := items.stack_of(uid)
		uid = more[more.size() - 1] if not more.is_empty() else uid
		if not to.slots[to_slot].is_empty() and not stacks_onto(slot_uid(to, to_slot), uid):
			break
		_unit_out(from, from_slot, uid)
		if to.slots[to_slot].is_empty():
			var given := to.slots.duplicate()
			var given_uids := to.slot_items.duplicate()
			given[to_slot] = id
			given_uids[to_slot] = uid
			to.slots = given
			to.slot_items = given_uids
		else:
			_join(to, to_slot, uid)
		if from != to:
			_moved_item(uid, from, to)
			if to is Resident and by is Player:
				handed.emit(by, to, id, uid)  # Decision 443, a unit at a time.
		moved += 1
	if moved == 0:
		return 0
	_log("slots: %s moved %d %s from %s %d to %s %d" % [by.name, moved, id, from.name, from_slot, to.name, to_slot])
	_slots_changed(from)
	if to != from:
		_slots_changed(to)
	return moved


## Does [param one] (a counter's take of one unit) up to [param count] times
## (0: the whole stack) while [param from]'s [param from_slot] holds some:
## whether any was done.
func _each_unit(from: GridEntity, from_slot: int, count: int, one: Callable) -> bool:
	var some := slot_count(from, from_slot) if count <= 0 else mini(count, slot_count(from, from_slot))
	var done := 0
	while done < some and slot_count(from, from_slot) > 0 and bool(one.call()):
		done += 1
	return done > 0


## [param entity]'s slot_counts (replicated) follow its stacks: empty while
## no slot holds more than one (decision 619).
func _show_counts(entity: GridEntity) -> void:
	var counts := PackedInt32Array()
	counts.resize(entity.slots.size())
	var any := false
	for slot in entity.slots.size():
		counts[slot] = slot_count(entity, slot)
		any = any or counts[slot] > 1
	if not any:
		counts = PackedInt32Array()
	if counts != entity.slot_counts:
		entity.slot_counts = counts


## A new [param id] bound for life to [param owner] (a holder_key; decision
## 544), minted for [param entity] (who it is made for, the companion's
## token's bearer or the player) at [param at_zone] [param tile]. Its uid,
## not yet in any slot: put_item places it.
func mint_bound(id: String, owner: String, entity: GridEntity, at_zone := "", tile := Vector2i(-1, -1)) -> int:
	var uid := items.mint(id, "bound", _label_of(entity) if is_instance_valid(entity) else "", at_zone, tile)
	items.bind(uid, owner, at_zone, tile)
	return uid


## The Encolpion Amulet (decision 573 amended; 714: Jeff, "amulet replaces
## the draugr deal but works the same way"; it was the Draugr's Totem, and
## a saved totem reads as one, Items.RENAMED): the one item that holds a
## player's resurrection charges.
const TOTEM := "encolpion_amulet"
## A holy knight's remains (decision 714): won in the barrow's sepulcher,
## bound to its finder, given to Aldous to charge the amulet.
const RELIC := "holy_remains"


## A relic of [param knight], won at deal [param tier], minted bound to
## [param finder] (decision 714; dungeon's sepulcher puts it in its slots).
## Its uid, not yet in any slot; 0 for no finder. Server only.
func mint_relic(knight: String, tier: int, finder: GridEntity) -> int:
	if not Net.is_authority() or not is_instance_valid(finder):
		return 0
	var uid := mint_bound(RELIC, holder_key(finder), finder, finder.zone, finder.tile)
	items.mark_relic(uid, knight, tier)
	return uid


## The knight and tier [param uid] carries, if it is a relic: {knight,
## tier}, else {} (decision 714). Read it before consume ends the uid.
func relic_of(uid: int) -> Dictionary:
	return items.relic_of(uid) if items.id_of(uid) == RELIC else {}


## [param uid] taken out of [param entity]'s slots and ended, [param why]
## its last event (decision 714: a relic laid on the altar), past the
## soulbound rule that keeps it from any other taking. False, nothing done,
## when [param entity] does not hold it. Server only.
func consume(entity: GridEntity, uid: int, why: String) -> bool:
	if not Net.is_authority() or uid == 0 or not is_instance_valid(entity):
		return false
	for slot in entity.slots.size():
		if slot_uid(entity, slot) == uid or uid in items.stack_of(slot_uid(entity, slot)):
			if satchel_held(entity, slot) or _unit_out(entity, slot, uid) != uid:
				return false
			_slots_changed(entity)
			items.end(uid, why)
			return true
	return false


## [param player_id]'s amulet gone, wherever it is (ui's quest reset; 672
## amended, items' side): ended "reset", out of the slots that hold it. What
## was cleared, a line each; [] for none. Won again, it is minted again.
func reset_totem(player_id: String) -> Array[String]:
	var cleared: Array[String] = []
	if not Net.is_authority() or player_id.is_empty():
		return cleared
	var uid := totem_of(player_id)
	while uid != 0:
		var line := "%s (uid %d, %d charges)" % [Items.name_of(TOTEM), uid, items.charges_of(uid)]
		var held := false
		for entity: GridEntity in get_entities():
			if consume(entity, uid, "reset"):
				held = true
				break
		if not held:
			items.end(uid, "reset")
		cleared.append(line + " taken")
		uid = totem_of(player_id)
	return cleared


## Whether [param uid] never leaves its bound carrier (tag "soulbound",
## bound: the Draugr's Totem): never traded, given, sold, dropped, thrown
## or taken out of their slots (try_transfer, take_item), and kept through
## a death, as everything a player carries is.
func soulbound(uid: int) -> bool:
	return uid != 0 and Items.has_tag(items.id_of(uid), "soulbound") and not items.bound_to(uid).is_empty()


## [param player_id]'s Draugr's Totem, wherever it is: its uid, 0 for
## none.
func totem_of(player_id: String) -> int:
	var owner := "player:" + player_id
	for uid: int in items._book:
		if items.id_of(uid) == TOTEM and items.bound_to(uid) == owner:
			return uid
	return 0


## The charges [param uid] (a totem) holds.
func totem_charges(uid: int) -> int:
	return items.charges_of(uid)


## One of [param uid]'s charges spent: false, and nothing spent, at none.
func totem_spend(uid: int) -> bool:
	if items.charges_of(uid) <= 0:
		return false
	items.set_charges(uid, items.charges_of(uid) - 1)
	_totem_shown(uid)
	return true


## [param amount] charges put on [param uid] up to [param capacity]: how
## many it took (the rest spill, decision 573).
func totem_add(uid: int, amount: int, capacity: int) -> int:
	if not items.has(uid) or amount <= 0:
		return 0
	var took := clampi(capacity - items.charges_of(uid), 0, amount)
	items.set_charges(uid, items.charges_of(uid) + took)
	_totem_shown(uid)
	return took


## [param player]'s Draugr's Totem: theirs if they have one, else a new
## one, bound to them for life and put in their pack (with no room, the
## pack's last thing goes to the ground at their feet; the totem never
## does). Its uid; 0 for no player.
func mint_totem(player: GridEntity) -> int:
	var player_id: Variant = player.get("player_id") if is_instance_valid(player) else null
	if not Net.is_authority() or player_id is not String or str(player_id).is_empty():
		return 0
	var have := totem_of(player_id)
	if have != 0:
		return have
	var uid := mint_bound(TOTEM, holder_key(player), player, player.zone, player.tile)
	items.set_charges(uid, 0)
	var slot := into_pack(player, uid)
	_log("totem: %s's Draugr's Totem in slot %d" % [player.name, slot])
	return uid


## [param uid] put in [param player]'s pack: its first free slot, else the
## last pack slot holding nothing soulbound, what was there put down at
## their feet; never a bound thing moved. A pack all bound: [param uid] put
## down at their feet itself (still bound, theirs alone to take), -1. The
## slot it went in. Server only: the amulet's (573 amended) and the
## sepulcher's relic (714, dungeon's side (2)).
func into_pack(player: GridEntity, uid: int) -> int:
	var slot := free_pack_slot(player)
	if slot < 0:
		var pack := pack_slots(player).filter(func(i: int) -> bool: return i < player.slots.size())
		pack.reverse()
		var plain := pack.filter(func(i: int) -> bool: return not soulbound(slot_uid(player, i)))
		if plain.is_empty():
			put_on_ground(uid, player.tile)
			return -1
		slot = plain[0]
		var out := slot_uid(player, slot)
		var slots := player.slots.duplicate()
		var uids := slot_uids(player)
		slots[slot] = ""
		uids[slot] = 0
		set_slots(player, slots, uids)
		put_on_ground(out, player.tile)
	put_item(player, player, slot, uid)
	return slot


## The slot notes of whoever carries [param uid] said again: its charges
## changed.
func _totem_shown(uid: int) -> void:
	for entity in _entities:
		if is_instance_valid(entity) and uid in entity.slot_items:
			_show_notes(entity)
			return


## Whether [param entity] carries, in any slot, an [param id] bound to
## [param owner] (decision 544): a half bound to anyone else does nothing.
func carries_bound(entity: GridEntity, id: String, owner: String) -> bool:
	if not is_instance_valid(entity) or owner.is_empty():
		return false
	for slot in entity.slots.size():
		if entity.slots[slot] == id and items.bound_to(slot_uid(entity, slot)) == owner:
			return true
	return false


## Where [param entity]'s things are, in an item's history: "player:<id>",
## "companion:<keeper id>:<name>", or "<zone>/<name>".
func holder_key(entity: GridEntity) -> String:
	var player_id: Variant = entity.get("player_id")
	if player_id is String and not player_id.is_empty():
		return "player:" + player_id
	var keeper_id: Variant = entity.get("keeper_id")
	if keeper_id is String and not keeper_id.is_empty():
		return "companion:%s:%s" % [keeper_id, entity.name]
	if entity is Monster and not (entity as Monster).named_id.is_empty():
		return "named:" + (entity as Monster).named_id  # Decision 716: the same holder every life.
	return "%s/%s" % [entity.zone, entity.name]


## Whether [param entity] is a named holder, who can name what it carries
## (decision 365): a player or a companion, or a named enemy (716). Any
## other monster is known by its kind.
func _names_things(entity: GridEntity) -> bool:
	var who := _carrier_of(entity)[0]
	return who.begins_with("player:") or who.begins_with("companion:") or who.begins_with("named:")


# --- Named enemies (decision 716) -------------------------------------------------

## [param id]'s record, made (NamedEnemy.new_record, of [param kind]) at
## its first spawn.
func named_enter(id: String, kind: String) -> Dictionary:
	if not named.has(id):
		named[id] = NamedEnemy.new_record(id, kind)
		print("[named] %s is %s, strength %s" % [id, named[id]["name"], named[id]["strength"]])
	return named[id]


## [param id]'s record (npc reads its card, memories and track); {} for none.
func named_record(id: String) -> Dictionary:
	return named.get(id, {})


## [param id]'s record set (npc writes its card, memories and track). Its
## strength stays what it was: it never grows.
func set_named_record(id: String, record: Dictionary) -> void:
	if not named.has(id):
		return
	var strength: Variant = named[id].get("strength")
	named[id] = record.duplicate(true)
	named[id]["strength"] = strength


## Whether a level slot's spawn [param spec] may spawn now: a named one
## alive, or its days dead past (NamedEnemy.rise_steps from its death). Any
## other spawn may. A record saved under a longer rise (an older rise_days,
## an F7 change, a box restart restoring it: 758) waits no longer than its
## rise is now.
func named_may_rise(spec: Dictionary) -> bool:
	var id := str(spec.get("named", ""))
	if id.is_empty() or not named.has(id) or bool(named[id].get("alive", true)):
		return true
	var returns_at := int(named[id].get("returns_at", 0))
	return steps >= returns_at or returns_at - steps > NamedEnemy.rise_steps(id)


## The player on [param entity]'s side of a fight (804, combat's side): a
## player itself, a companion's keeper; null for anyone else.
static func _fighter(entity: GridEntity) -> Player:
	if entity is Player:
		return entity as Player
	if entity is Companion and (entity as Companion).keeper is Player:
		return (entity as Companion).keeper as Player
	return null


## [param a] struck [param b] (World.damage): if one is a player's side
## and the other a foe to it, both are in a fight now (804, combat's side).
## A blocked or parried blow is still a fight: _meet_guard marks it too.
func _mark_fight(a: GridEntity, b: GridEntity) -> void:
	if not is_instance_valid(a) or not is_instance_valid(b):
		return
	for pair: Array in [[a, b], [b, a]]:
		var player := _fighter(pair[0])
		var foe := pair[1] as Monster
		if player == null or foe == null or Companion.harmless(foe):
			continue
		if not _fight_foes.has(player):
			_fight_foes[player] = {}
		_fight_foes[player][foe] = tick
		if pair[0] is Player:
			_fight_own[player] = true  # Its own blow, or one on it (804 amended (5)).


## The "deed" reward for a fight won (804, combat's side) with
## [param beaten] (fight_won's), for Main.reward; voice's words. A hard foe
## (apex, boss, named) gets a banner, "<name>, brought down" or "driven
## off", its float bare; three or more beaten, "against many"; else "a fight
## won". [param at] the cell it ended at.
static func fight_reward(beaten: Array, at: Vector2i) -> Dictionary:
	var out := {"track": "deed", "amount": 1, "at": at}
	for each: Dictionary in beaten:
		if bool(each.get("hard", false)):
			var line := "%s, %s" % [str(each["name"]), "driven off" if bool(each.get("fled", false)) else "brought down"]
			out.merge({"big": true, "banner": line, "words": line, "of": ""})
			return out
	var clause := "against many" if beaten.size() >= 3 else "a fight won"
	out.merge({"of": clause, "words": clause})
	return out


## A creature's label as its win line names it: "The imp"; a label that
## already starts with "The " ("The old grey") as it is, never "The the old
## grey" (voice, 11-13). Main.monster_name lower-cases it mid-line.
static func the_label(label: String) -> String:
	return "The " + label.to_lower().trim_prefix("the ")


## [param foe] beaten (804, combat's side): fallen, or [param fled] broken
## and running (a rout; a foe that gives up the chase is no win). Each
## player fighting it has it beaten; _tend_fights tells the win when none is
## left on them.
func _foe_beaten(foe: Monster, fled: bool) -> void:
	var kind := kind_of(foe)
	var hard := Monster.is_apex(kind) or foe.boss or not foe.given_name.is_empty() or not foe.named_id.is_empty()
	var label := str(Monster.kinds().get(kind, {}).get("label", kind))
	var name := foe.given_name if not foe.given_name.is_empty() else the_label(label)
	var id := foe.get_instance_id()
	if not fled:
		# Routed, then brought down before the win is told (804 amended (9):
		# playtest's bear, run off at 18 hp and felled on the way to its den,
		# bannered "driven off"): it fell.
		for player: Variant in _fight_beaten.keys():  # Untyped: one freed since is let be till _tend_fights drops it.
			for each: Dictionary in _fight_beaten[player]:
				if int(each.get("id", 0)) == id and bool(each["fled"]):
					each["fled"] = false
					each["at"] = foe.tile
	for player: Variant in _fight_foes.keys():
		var foes: Dictionary = _fight_foes[player]
		if not foes.has(foe) or not is_instance_valid(player):
			continue
		foes.erase(foe)
		if not _fight_beaten.has(player):
			_fight_beaten[player] = []
		# A routed foe struck again as it runs comes back into the fight and
		# breaks again: it is still the one foe beaten (804 amended (11): one boar
		# run off and struck twice more read "against many").
		var known := false
		for each: Dictionary in _fight_beaten[player]:
			known = known or int(each.get("id", 0)) == id
		if not known:
			(_fight_beaten[player] as Array).append({"name": name, "fled": fled, "hard": hard, "at": foe.tile, "id": id})
	_tend_fights()


## A fight won (804, combat's side), each tick: a foe on a player that broke
## and runs is beaten; a dead or forgotten one (FIGHT_FORGET_TICKS) leaves
## the fight. A player with foes beaten and none left gets fight_won.
func _tend_fights() -> void:
	# Keys untyped till checked: a player freed since (gone from the zone)
	# threw on a typed loop every tick, and the zone's tick stopped with it.
	for key: Variant in _fight_last_won.keys():
		if not is_instance_valid(key):
			_fight_last_won.erase(key)
	for key: Variant in _fight_foes.keys():
		if not is_instance_valid(key) or not (key as Player).spawned:
			_forget_fight(key)
			continue
		var player := key as Player
		var foes: Dictionary = _fight_foes[player]
		for foe: Variant in foes.keys():
			if not is_instance_valid(foe) or not (foe as Monster).spawned:
				foes.erase(foe)
			elif (foe as Monster).alert == Monster.Alert.FLEEING:
				_foe_beaten(foe as Monster, true)
				return  # _foe_beaten tended again.
			elif tick - int(foes[foe]) > FIGHT_FORGET_TICKS:
				foes.erase(foe)
		if foes.is_empty():
			_fight_foes.erase(player)
			if not _fight_beaten.has(player):
				_forget_fight(player)  # Nothing beaten: walked away from, no deed.
	# 804 amended (5): a fight with none left is told once its window is
	# past (a foe that comes in it is the same fight), only if the player
	# was in it itself, and no sooner than FIGHT_WON_GAP_TICKS after its
	# last, unless a hard foe is among the beaten; held, never dropped.
	for key: Variant in _fight_beaten.keys():
		if not is_instance_valid(key) or not (key as Player).spawned:
			_forget_fight(key)
			continue
		var player := key as Player
		if _fight_foes.has(player):
			_fight_ended.erase(player)  # Still at it.
			continue
		if not _fight_ended.has(player):
			_fight_ended[player] = tick
		if tick - int(_fight_ended[player]) < FIGHT_MERGE_TICKS:
			continue
		if not _fight_own.has(player):
			_forget_fight(player)  # A companion's fight alone.
			continue
		var beaten: Array = _fight_beaten[player]
		var hard := false
		for each: Dictionary in beaten:
			hard = hard or bool(each.get("hard", false))
		if not hard and _fight_last_won.has(player) and tick - int(_fight_last_won[player]) < FIGHT_WON_GAP_TICKS:
			continue
		_forget_fight(player)
		_fight_last_won[player] = tick
		fight_won.emit(player, beaten[-1]["at"], beaten)


## [param player]'s fight let go (804 amended (5)): its foes, the beaten,
## whether it was in it, its window. When it was last told stays. Untyped:
## it may be a player freed since.
func _forget_fight(player: Variant) -> void:
	_fight_foes.erase(player)
	_fight_beaten.erase(player)
	_fight_own.erase(player)
	_fight_ended.erase(player)


## [param monster] (a named one) has [param kind] (named_event's) with
## [param other]: told when other is a player; met and fought once a life.
func named_note(monster: Monster, kind: String, other: GridEntity) -> void:
	if not is_instance_valid(other) or not other is Player or monster.named_id.is_empty():
		return
	var player_id := str(other.get("player_id"))
	if kind in ["met", "fought"]:
		if monster.named_noted.has(kind + "/" + player_id):
			return
		monster.named_noted[kind + "/" + player_id] = true
	named_event.emit(monster.named_id, kind, player_id)


## A blow between a named one and a player: fought, each way, and killed
## when the named one's blow brought the player to 0.
func _named_fight(target: GridEntity, source: GridEntity) -> void:
	if target is Monster and not (target as Monster).named_id.is_empty():
		named_note(target as Monster, "fought", source)
	elif source is Monster and not (source as Monster).named_id.is_empty():
		named_note(source as Monster, "fought", target)
		if target.hp == 0:
			named_note(source as Monster, "killed", target)


## [param monster] (a named one) dies: its weapon kept for its next life,
## its record dead till NamedEnemy.rise_steps on, killed_by told. Its
## trophy (its row's "trophy", 714), struck down by a player for
## whom it is due (trophy_due), is not kept: it falls with the rest of it.
func _named_fell(monster: Monster, by: GridEntity) -> void:
	var trophy := str(NamedEnemy.def(monster.named_id).get("trophy", ""))
	var player_id := _trophy_winner(by)
	if not trophy.is_empty() and monster.slots.size() > Items.RIGHT_HAND and monster.slots[Items.RIGHT_HAND] == trophy \
			and not player_id.is_empty() and _trophy_due(player_id, monster.named_id, trophy):
		_trophy_taken(player_id, monster.named_id, trophy)
		print("[named] %s's %s falls for a player %s" % [monster.named_id, trophy, Companion.tag(player_id)])  # 284 amended (2): never the id.
	else:
		_keep_named_weapon(monster)
	var record := named_enter(monster.named_id, str(monster.spawn_spec.get("kind", "")))
	record["alive"] = false
	record["returns_at"] = steps + NamedEnemy.rise_steps(monster.named_id)
	print("[named] %s fell, rises at step %d" % [record["name"], record["returns_at"]])
	named_note(monster, "killed_by", by)


## [param monster]'s right hand's thing out of its hands and kept for it
## (NamedEnemy.KEPT): never dropped, its time held stopped till it rises.
func _keep_named_weapon(monster: Monster) -> void:
	var uid := slot_uid(monster, Items.RIGHT_HAND)
	if uid == 0:
		return
	var slots := monster.slots.duplicate()
	var uids := monster.slot_items.duplicate()
	slots[Items.RIGHT_HAND] = ""
	uids[Items.RIGHT_HAND] = 0
	monster.slots = slots
	monster.slot_items = uids
	_slots_changed(monster)
	items.place(uid, NamedEnemy.KEPT % monster.named_id)
	named_enter(monster.named_id, str(monster.spawn_spec.get("kind", "")))["weapon_uid"] = uid


## [param monster] (a named one) in the world: up again if it was dead (rose
## told), its kept weapon back in its right hand in place of what its spawn
## gave it. Its trophy (its row's "trophy", 714), when due to be
## won (trophy_due with no player), is made for its hand instead, unless
## the one it kept is the trophy; else it has its kept one, or its kind's.
func _named_arrived(monster: Monster) -> void:
	var record := named_enter(monster.named_id, str(monster.spawn_spec.get("kind", "")))
	record["level"] = zone.name
	if not bool(record.get("alive", true)):
		record["alive"] = true
		record["lives"] = int(record.get("lives", 1)) + 1
		print("[named] %s rose, life %d" % [record["name"], record["lives"]])
		named_event.emit(monster.named_id, "rose", "")
	if monster.slots.size() <= Items.RIGHT_HAND:
		return
	var uid := int(record.get("weapon_uid", 0))
	var kept := uid != 0 and items.has(uid) and items.at_of(uid) == NamedEnemy.KEPT % monster.named_id
	var trophy := str(NamedEnemy.def(monster.named_id).get("trophy", ""))
	if not trophy.is_empty() and not (kept and items.id_of(uid) == trophy) and _trophy_due("", monster.named_id, trophy):
		_named_hand(monster, items.mint(trophy, "stocked", _label_of(monster), zone.name, monster.tile), "its trophy in its hand")
	elif kept:
		_named_hand(monster, uid, "its named holder's own came back")


## [param uid] in [param monster]'s right hand, what its spawn gave it there
## ended ([param why]).
func _named_hand(monster: Monster, uid: int, why: String) -> void:
	_fit_uids(monster)
	var given := monster.slot_items[Items.RIGHT_HAND]
	if given != 0 and given != uid and items.has(given):
		items.end(given, "lost", why, zone.name, monster.tile)
	var slots := monster.slots.duplicate()
	var uids := monster.slot_items.duplicate()
	slots[Items.RIGHT_HAND] = items.id_of(uid)
	uids[Items.RIGHT_HAND] = uid
	monster.slots = slots
	monster.slot_items = uids
	var carrier := _carrier_of(monster)
	items.place(uid, holder_key(monster), carrier[0], carrier[1])
	_slots_changed(monster)


## The player a named one's trophy falls for when [param by] strikes it
## down: a player, or a companion's keeper; "" for anyone else.
func _trophy_winner(by: GridEntity) -> String:
	if not is_instance_valid(by):
		return ""
	if by is Player:
		return str((by as Player).player_id)
	if by is Companion and is_instance_valid((by as Companion).keeper) and (by as Companion).keeper is Player:
		return str(((by as Companion).keeper as Player).player_id)
	return ""


## Whether [param named_id]'s [param trophy] is due to [param player_id]
## ("" for anyone: is it out to be won), by Main.trophy_due (714:
## once per barrow generation; Jeff's pick may make it once a day per
## player there, nowhere else). Without Main, once ever.
func _trophy_due(player_id: String, named_id: String, trophy: String) -> bool:
	if trophy_due.is_valid():
		return bool(trophy_due.call(player_id, named_id, trophy))
	return not named_record(named_id).has("trophy_won")


## [param named_id]'s [param trophy] won by [param player_id]: Main's
## trophy_taken keeps it; without Main, its record does.
func _trophy_taken(player_id: String, named_id: String, trophy: String) -> void:
	if trophy_taken.is_valid():
		trophy_taken.call(player_id, named_id, trophy)
	elif named.has(named_id):
		named[named_id]["trophy_won"] = 0


## [param entity] did a deed of [param kind] (Items.DEEDS) with the thing
## in its slot [param slot] (decision 365): its carrier row counts it, and
## the thing may take its name now.
func _credit(entity: GridEntity, slot: int, kind: String) -> void:
	if not Net.is_authority() or not is_instance_valid(entity) or not _names_things(entity) \
			or slot < 0 or slot >= entity.slot_items.size() or entity.slot_items[slot] == 0:
		return
	items.deed(entity.slot_items[slot], _carrier_of(entity)[0], kind)
	_consider_name(entity, slot)


## Every slot of [param entity]'s that may take a name (_consider_name).
func _consider_names(entity: GridEntity) -> void:
	for slot in mini(entity.slots.size(), entity.slot_items.size()):
		if entity.slot_items[slot] != 0:
			_consider_name(entity, slot)


## The gear in [param entity]'s slot [param slot] takes its name for life
## (decision 365) when its carrier has held it Items.naming()'s held_days
## of the world clock and done its deeds with it (ItemBook.name_due): lore's
## first holder form at name_least (Lore.name_forms), filled with the
## carrier's name, and the strength of its most-done deed
## (Items.strength_from). No form counting yet (none agreed): no name.
func _consider_name(entity: GridEntity, slot: int) -> void:
	var uid := entity.slot_items[slot]
	var id := items.id_of(uid)
	if not Items.is_gear(id) or not items.name_of(uid).is_empty():
		return
	var naming := Items.naming()
	var due := items.name_due(uid, roundi(float(naming["held_days"]) * DayNight.day_steps), int(naming["deeds"]),
			int(naming.get("deeds_alone", 0)))
	if due.is_empty() or str(due["name"]).is_empty():
		return
	var earned := not items.grows(uid)
	if earned:
		# Its character comes with the threshold, named or not yet (decision 472).
		items.give_character(uid, "named", entity.zone, entity.tile)
	var forms := Lore.name_forms("holder", name_least)
	var name := {"form": str(forms[0]["id"]), "holder": str(due["name"]), "who": str(due["who"]), "made_step": steps} if not forms.is_empty() else {}
	var text := Lore.render_name(name, id, PackedStringArray(Items.def(id)["tags"]), Items.name_of(id), name_least) if not name.is_empty() else ""
	if text.is_empty():
		if earned:
			item_grew.emit(entity, uid, "character", "")  # No name to tell it by yet.
		return
	name["text"] = text
	var strength := Items.strength_from(due["deeds"])
	items.set_name(uid, name, strength, entity.zone, entity.tile)
	# The thing's kind and its row alone (284 amended (2), 472 amended (1)): the name is "{holder}'s
	# {thing}", a player's or a companion's name, and the holder's node names a player.
	_log("named: a %s (item %d) took its name%s" % [id, uid, " (%s)" % strength if not strength.is_empty() else ""])
	_show_notes(entity)
	item_named.emit(entity, uid, text)


## How [param uid] reads where it is shown (decision 365): its name,
## rendered for what it is now (a reforged thing keeps its name), and its
## strength ("Wren's dagger (quiet)"); "" for a thing with no name.
func item_title(uid: int) -> String:
	if not relic_of(uid).is_empty():
		return "the holy remains of %s" % relic_of(uid)["knight"]  # Decision 714.
	var name := items.name_of(uid)
	if name.is_empty():
		return ""
	var id := items.id_of(uid)
	var text := Lore.render_name(name, id, PackedStringArray(Items.def(id)["tags"]), Items.name_of(id), name_least)
	if text.is_empty():
		text = str(name.get("text", ""))
	var marks: Array[String] = []
	if not items.strength_of(uid).is_empty():
		marks.append(items.strength_of(uid))
	if not items.kept_from(uid).is_empty():
		marks.append(KEPT_MARK)  # Kept from its namer (decision 370).
	return text + (" (%s)" % ", ".join(marks) if not marks.is_empty() else "")


## [param uid] came into [param to]'s slots, from [param from_key]'s hand
## ("" for none: the ground, a chest, the stockpile; decision 370): a
## named thing taken by anyone but its namer, not from its namer's hand,
## is kept from its namer; one that reaches its namer's hands is back.
func _taken(uid: int, to: GridEntity, from_key: String) -> void:
	var namer := str(items.name_of(uid).get("who", ""))
	var taker := _carrier_of(to)[0]
	if taker.is_empty() or taker == from_key:
		return
	# A blessed thing (decision 424): given by its owner, the blessing goes
	# with it; taken by anyone else, it is lost, and it may be kept again.
	var owner := items.blessed_for(uid)
	if not owner.is_empty() and taker != owner:
		if from_key == owner:
			items.pass_blessing(uid, taker)
			return
		items.unbless(uid, to.zone, to.tile)
		_log("blessing: %s's %s is no longer blessed" % [to.name, items.id_of(uid)])
	elif not owner.is_empty():
		return  # Back with whom it is blessed for.
	if namer.is_empty():
		return
	if taker == namer:
		if not items.kept_from(uid).is_empty():
			items.lift(uid, to.zone, to.tile)
			_log("kept: %s is back with %s" % [items.id_of(uid), to.name])
			item_kept.emit(to, uid, false)
		return
	if not items.kept_from(uid).is_empty() or from_key == namer:
		return  # Kept already; or a gift.
	items.keep(uid, taker, _label_of(to), to.zone, to.tile)
	_log("kept: %s keeps %s from its namer" % [to.name, items.id_of(uid)])
	item_kept.emit(to, uid, true)


## The most ill (decision 370; ItemBook.ill_of) [param entity] has from
## the things it carries now, 0..1. What it does waits on Jeff (Items.curse()'s
## below_baseline); nothing reads it yet.
func ill_of(entity: GridEntity) -> float:
	var who := _carrier_of(entity)[0]
	var most := 0.0
	if who.is_empty():
		return most
	for uid in entity.slot_items:
		if uid != 0:
			most = maxf(most, items.ill_of(uid, who))
	return most


## [param entity]'s slot_notes (replicated) follow its things' names
## (decision 365) and conditions (decision 375): "bundle of arrows, 6 of
## 10", "Wren's bow (quick)".
func _show_notes(entity: GridEntity) -> void:
	var names := PackedStringArray()
	names.resize(entity.slots.size())
	var any := false
	for slot in mini(entity.slots.size(), entity.slot_items.size()):
		if entity.slot_items[slot] != 0:
			names[slot] = item_note(entity.slot_items[slot])
			# A stack's count is drawn on its slot from slot_counts (619, ui's
			# side), not said in the note. The tally (decision 415) and the
			# story (decision 421), each on a line of its own under the
			# thing's name, found by its first word.
			for line in [kills_line(entity.slot_items[slot]), story_line(entity.slot_items[slot]), starter_line(entity.slot_items[slot])]:
				if not line.is_empty():
					names[slot] = "%s\n%s" % [names[slot] if not names[slot].is_empty() else Items.name_of(entity.slots[slot]), line]
			any = any or not names[slot].is_empty()
	if not any:
		names = PackedStringArray()
	if names != entity.slot_notes:
		entity.slot_notes = names


## How [param uid] reads in a slot's note: its title (item_title) and its
## condition ("bundle of arrows, 6 of 10"; decision 375); "" for a plain
## thing.
func item_note(uid: int) -> String:
	var note := item_title(uid)
	var more := PackedStringArray()
	if not items.style_of(uid).is_empty():
		if note.is_empty():
			note = "%s %s" % [items.style_of(uid), Items.name_of(items.id_of(uid))]  # "dwarven dagger" (decision 474).
		else:
			more.append(items.style_of(uid))
	if items.condition_of(uid) >= 0:
		more.append("%d of %d" % [items.condition_of(uid), Items.condition_max(items.id_of(uid))])
	if items.short_of(uid) < 1.0:
		more.append("short measure")  # Decision 493.
	if not items.bound_to(uid).is_empty():
		more.append("bound")  # Decision 544.
	if items.is_grave(uid):
		more.append("grave goods")  # Decision 555.
	if items.id_of(uid) == TOTEM:
		more.append("%d charge%s" % [items.charges_of(uid), "" if items.charges_of(uid) == 1 else "s"])  # Decision 573 amended.
	if not items.bane_of(uid).is_empty():
		more.append(bane_mark(items.bane_of(uid)))  # Decision 417.
	if not items.grudge_of(uid).is_empty():
		more.append("vengeance on %s" % kind_plural(str(items.grudge_of(uid)["kind"])))
	if not items.blessed_for(uid).is_empty():
		more.append("blessed")  # Decision 424.
	if not more.is_empty():
		note = "%s, %s" % [note if not note.is_empty() else Items.name_of(items.id_of(uid)), ", ".join(more)]
	return note  # A kind's "about" is the tip's (ui's ItemTip), not the note's.


## What [param uid] has felled, as its slot's note shows it (decision 415):
## "felled 14: 9 imps, 4 wolves, 1 brute", the most first; "" for nothing.
func kills_line(uid: int) -> String:
	var felled := items.felled_of(uid)
	if felled.is_empty():
		return ""
	var kinds: Array = felled.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return felled[a] > felled[b] or felled[a] == felled[b] and a < b)
	var parts := PackedStringArray()
	var total := 0
	for kind: String in kinds:
		total += int(felled[kind])
		parts.append(kind_count(kind, int(felled[kind])))
	return "felled %d: %s" % [total, ", ".join(parts)]


## [param uid]'s starter line, as its slot's note shows it on a line of its
## own (decision 736): "starter gear: no one will buy it"; "" for anything else.
func starter_line(uid: int) -> String:
	return "starter gear: no one will buy it" if items.is_starter(uid) else ""


## [param uid]'s story, as its slot's note shows it (decision 421, for
## ui's tooltip): "story: carried by Wren for 3 days; named for Wren; kept
## from Wren", from its history: its longest carrier (a day or more, in the
## world clock's days), its naming or else how it came to be (made, hunted),
## a keeping, its vengeances. Parts dropped from the end until it is at most
## STORY_LONGEST; "" for nothing to tell.
func story_line(uid: int) -> String:
	var history := items.history(uid)
	if history.is_empty():
		return ""
	var parts := PackedStringArray()
	var rows: Array = history["carriers"].filter(func(row: Dictionary) -> bool: return not str(row.get("name", "")).is_empty())
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["held"]) > int(b["held"]))
	var days := int(rows[0]["held"]) / maxi(DayNight.day_steps, 1) if not rows.is_empty() else 0
	if days >= 1:
		parts.append("carried by %s for %d day%s" % [rows[0]["name"], days, "" if days == 1 else "s"])
	var name := items.name_of(uid)
	if not name.is_empty():
		parts.append("named for %s" % name["holder"])
	else:
		var origin := ""
		for event: Dictionary in history["events"]:
			if origin.is_empty() and event["kind"] == "made" and not str(event["what"]).is_empty():
				origin = "made by %s" % event["what"]
			elif origin.is_empty() and event["kind"] == "cached" and not str(event["what"]).is_empty():
				origin = "found in %s" % event["what"]  # A cache's find (decision 599).
			elif origin.is_empty() and event["kind"] == "hunted":
				origin = "from %s's hunt" % event["what"] if not str(event["what"]).is_empty() else "from a hunt"
		if not origin.is_empty():
			parts.append(origin)
	if not items.style_of(uid).is_empty():
		parts.append("%s work" % items.style_of(uid))  # Decision 474.
	if items.short_of(uid) < 1.0:
		parts.append("short measure")  # Decision 493.
	if items.is_grave(uid):
		parts.append("taken from the grave")  # Decision 555.
	if not items.kept_from(uid).is_empty() and not name.is_empty():
		parts.append("kept from %s" % name["holder"])
	if not items.blessed_for(uid).is_empty():
		parts.append("blessed at the temple")  # Decision 424.
	for event: Dictionary in history["events"]:
		if event["kind"] == "reforged":
			parts.append("reforged from a %s" % Items.name_of(str(event["what"]).get_slice(" into ", 0)))  # Decision 432.
			break
	for event: Dictionary in history["events"]:
		if event["kind"] == "avenged":
			parts.append("avenged on %s" % kind_plural(str(event["what"])))
	while not parts.is_empty() and ("story: " + "; ".join(parts)).length() > STORY_LONGEST:
		parts.remove_at(parts.size() - 1)
	return "" if parts.is_empty() else "story: " + "; ".join(parts)


## The kind a body felled counts as (decision 415): a monster's or an
## animal's own (its spawn kind), "person" for a player or a companion; ""
## for anything else.
func kind_of(entity: GridEntity) -> String:
	if entity is Player or entity is Companion:
		return "person"
	if entity is Monster:
		return str(entity.spawn_spec.get("kind", ""))
	return ""


## A creature kind as a player reads it (voice, 11-13: the label wherever a
## player reads a kind, never its id): its label lower-cased ("orc", "crypt
## guard", "the old grey"); a kind with no label, its id's words ("person").
static func kind_word(kind: String) -> String:
	var label := str(Monster.kinds().get(kind, {}).get("label", ""))
	return (label if not label.is_empty() else kind.replace("_", " ")).to_lower()


## More than one of [param kind] (voice, 11-13): its "plural" lower-cased
## where monsters.json gives one ("wolves", "draugr"), else its word by the
## rule ("orcs", "crypt guards"); a "the" label is one of a kind and stays as
## it is ("the old grey").
static func kind_plural(kind: String) -> String:
	var word := kind_word(kind)
	if word.begins_with("the "):
		return word
	var own := str(Monster.kinds().get(kind, {}).get("plural", ""))
	return own.to_lower() if not own.is_empty() else _plural(word)


## [param count] of [param kind] as a tally reads it (voice, 11-13): "1 orc",
## "2 crypt guards"; one of a kind uncounted, "the old grey", "the old grey
## twice", "the old grey 3 times".
static func kind_count(kind: String, count: int) -> String:
	var word := kind_word(kind)
	if word.begins_with("the "):
		if count == 1:
			return word
		return "%s twice" % word if count == 2 else "%s %d times" % [word, count]
	return "%d %s" % [count, word if count == 1 else kind_plural(kind)]


## A thing's bane mark on [param kind] (decision 417; voice, 11-13): a
## one-word kind hyphenates ("orc-bane"), a longer one is "the bane of crypt
## guards", one of a kind "the old grey's bane" (ItemTip knows all three).
static func bane_mark(kind: String) -> String:
	var word := kind_word(kind)
	if word.begins_with("the "):
		return "%s's bane" % word
	if word.contains(" "):
		return "the bane of %s" % kind_plural(kind)
	return "%s-bane" % word


static func _plural(kind: String) -> String:
	match kind:
		"person":
			return "people"
		"wolf":
			return "wolves"
		"deer", "sheep":
			return kind
	return kind + "s"


## The thing in [param entity]'s slot [param slot] felled [param victim]
## (decision 415): its tally counts it, whoever holds it, and its note shows it.
func _felled_with(entity: GridEntity, slot: int, victim: GridEntity) -> void:
	if not is_instance_valid(entity) or slot < 0 or slot >= entity.slot_items.size() or entity.slot_items[slot] == 0:
		return
	var uid := entity.slot_items[slot]
	var kind := kind_of(victim)
	items.fell(uid, kind)
	# Growth (decision 417): enough of one kind and it is their bane; one of
	# its grudge's kind pays the grudge down.
	var growth := Items.growth()
	if not kind.is_empty() and items.bane_of(uid).is_empty() and int(items.felled_of(uid).get(kind, 0)) >= int(growth["bane_after"]):
		items.set_bane(uid, kind, zone.name, entity.tile)
		_log("growth: %s's %s is %s-bane" % [entity.name, items.id_of(uid), kind])
		item_grew.emit(entity, uid, "bane", kind)
		items.drop_grudge(uid, zone.name, entity.tile)  # One growth per thing (decision 473).
	if not kind.is_empty() and str(items.grudge_of(uid).get("kind", "")) == kind \
			and items.pay_grudge(uid, int(growth["grudge_paid"]), zone.name, entity.tile):
		_log("growth: %s's %s has its vengeance on %s" % [entity.name, items.id_of(uid), _plural(kind)])
		item_grew.emit(entity, uid, "avenged", kind)
	_show_notes(entity)


## Whether a thing in [param entity]'s hands is the bane of [param kind]
## (decision 417): that kind dreads its bearer and notices it further
## (Items.growth's bane_notice); enemy-ai reads it, as holder_dread.
func holder_bane(entity: GridEntity, kind: String) -> bool:
	if kind.is_empty():
		return false  # No kind (a monster without one): nothing is its bane or grudge.
	return _in_hands_any(entity, func(uid: int) -> bool: return items.bane_of(uid) == kind)


## The kinds the things in [param entity]'s hands are the bane of (decision
## 417); none for a monster.
func banes_held(entity: GridEntity) -> Array[String]:
	var out: Array[String] = []
	if not is_instance_valid(entity) or entity is Monster or not holds_in_hands(entity):
		return out
	for slot in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		if slot < entity.slot_items.size() and entity.slot_items[slot] != 0:
			var kind := items.bane_of(entity.slot_items[slot])
			if not kind.is_empty() and kind not in out:
				out.append(kind)
	return out


## Whether a thing in [param entity]'s hands holds a grudge against
## [param kind] (decision 417): that kind seeks its bearer first (enemy-ai
## reads it), and its blows stagger them.
func holder_grudge(entity: GridEntity, kind: String) -> bool:
	if kind.is_empty():
		return false  # No kind (a monster without one): nothing is its bane or grudge.
	return _in_hands_any(entity, func(uid: int) -> bool: return str(items.grudge_of(uid).get("kind", "")) == kind)


## Whether [param test] holds for a thing in [param entity]'s hands.
func _in_hands_any(entity: GridEntity, test: Callable) -> bool:
	if not is_instance_valid(entity) or not holds_in_hands(entity):
		return false
	for slot in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		if slot < entity.slot_items.size() and entity.slot_items[slot] != 0 and test.call(entity.slot_items[slot]):
			return true
	return false


## [param who] (a player or a companion) lost [param amount] hp to
## [param by] (decisions 417, 473): each thing with character in its hands
## counts the harm by [param by]'s kind (ItemBook.hurt), and takes a grudge
## against it once that kind has done it Items.growth's grudge_after, more
## than any other kind has. One growth per thing: a bane takes no grudge.
func _take_grudges(who: GridEntity, by: GridEntity, amount: int) -> void:
	if not (who is Player or who is Companion) or not by is Monster or not holds_in_hands(who):
		return
	var kind := kind_of(by)
	if kind.is_empty() or amount <= 0:
		return
	var after := int(Items.growth()["grudge_after"])
	var took := false
	for slot in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		var uid := who.slot_items[slot] if slot < who.slot_items.size() else 0
		if uid == 0 or not items.grows(uid):
			continue
		items.hurt(uid, kind, amount)
		if not items.grudge_of(uid).is_empty() or not items.bane_of(uid).is_empty():
			continue
		var tally := items.hurt_of(uid)
		var most := int(tally.get(kind, 0))
		if most < after or tally.values().any(func(hp: Variant) -> bool: return int(hp) > most):
			continue
		items.set_grudge(uid, kind, zone.name, who.tile)
		_log("growth: %s's %s takes a grudge against %s" % [who.name, items.id_of(uid), _plural(kind)])
		item_grew.emit(who, uid, "grudge", kind)
		took = true
	if took:
		_show_notes(who)


## The strength (decision 365) of the thing in [param entity]'s slot
## [param slot]; "" for none. Whoever holds it, a monster too.
func slot_strength(entity: GridEntity, slot: int) -> String:
	if not is_instance_valid(entity) or slot < 0 or slot >= entity.slot_items.size() or entity.slot_items[slot] == 0:
		return ""
	return items.strength_of(entity.slot_items[slot])


## Whether [param entity] holds a thing with the dread strength (decision
## 365; a namer's felled most): for enemy-ai, which decides how a cautious
## or cowardly monster takes it.
func holder_dread(entity: GridEntity) -> bool:
	if not holds_in_hands(entity):
		return false
	for slot in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		if bool(Items.strength_value(slot_strength(entity, slot), "dread", false)):
			return true
	return false


## [param entity] leaves the world (despawn): a named holder's things stop
## counting its time held until it is back (set_slots places them again),
## so time away names nothing (decision 365).
func _let_go_things(entity: GridEntity) -> void:
	if not _names_things(entity):
		return
	for uid in entity.slot_items:
		if uid != 0:
			items.place(uid, items.at_of(uid))


## Ends, as lost, what the room's level entities held when it was reset
## (reset) and the rebuild did not put back (set_slots). Main calls it
## once the room is rebuilt.
func end_unclaimed_items() -> void:
	for uid in _unclaimed:
		if items.has(uid) and items.at_of(uid).is_empty():
			items.end(uid, "lost", "", zone.name)
	_unclaimed.clear()


func steps_now() -> int:
	return steps


## A player, or a companion (keeper_peer: not named, companion.gd uses
## World), alive: who may move things.
func _can_handle(by: GridEntity) -> bool:
	return is_instance_valid(by) and by.spawned and by.hp > 0 and (by is Player or by.keeper_peer != 0)


## [carrier key, name] for an item's history: "" for a chest (a place, not
## a carrier).
func _carrier_of(entity: GridEntity) -> Array[String]:
	if entity is Chest or entity is Cargo:
		return ["", ""]
	return [holder_key(entity), _label_of(entity)]


func _label_of(entity: GridEntity) -> String:
	var label := str(entity.spawn_spec.get("label", ""))
	return label if not label.is_empty() else String(entity.name)


## The name [param entity]'s plate shows (548 amended (2): Client3D's
## caption, its replicated label, else its node name): a player's own name,
## never the node's "Player<n>", in any line said or told of them.
func shown_name(entity: GridEntity) -> String:
	return entity.label if not entity.label.is_empty() else String(entity.name)


## slot_items as long as slots (0 for none yet).
func _fit_uids(entity: GridEntity) -> void:
	if entity.slot_items.size() != entity.slots.size():
		entity.slot_items.resize(entity.slots.size())


## [param uid] went from [param from]'s slots to [param to]'s: where it is
## now, and the history: "found" the first time anyone carries it, "given"
## from one carrier to another.
func _moved_item(uid: int, from: GridEntity, to: GridEntity) -> void:
	var giver := _carrier_of(from)
	var taker := _carrier_of(to)
	var carried_before: bool = not items.history(uid).get("carriers", []).is_empty()
	items.place(uid, holder_key(to), taker[0], taker[1])
	_taken(uid, to, giver[0])
	if taker[0].is_empty() or giver[0] == taker[0]:
		return
	if not giver[0].is_empty():
		items.note(uid, "given", "%s to %s" % [giver[1], taker[1]], to.zone, to.tile)
		item_given.emit(from, to, uid)
	elif not carried_before:
		items.note(uid, "found", "%s by %s" % [_label_of(from), taker[1]], from.zone, from.tile)


## Whether [param by] can get at [param entity]'s slots: its own; a chest
## in its zone next to it with no wall or closed door between; or, within
## COMPANION_REACH and in sight, a player's own companion's pack or a
## companion's own player's.
func reaches(by: GridEntity, entity: GridEntity) -> bool:
	if entity == by:
		return true
	if not is_instance_valid(entity) or not entity.spawned or entity.zone != by.zone:
		return false
	if entity is Chest or entity is Cargo:
		return can_melee(by.tile, entity.tile)
	var near := entity.hp > 0 and distance(by.tile, entity.tile) <= COMPANION_REACH and has_line_of_sight(by.tile, entity.tile)
	if entity.keeper_peer != 0:  # A companion (not named: companion.gd uses World).
		return by.owner_peer != 0 and entity.keeper_peer == by.owner_peer and near
	if entity is Player and by.keeper_peer != 0:
		return entity.owner_peer == by.keeper_peer and near
	return false


## [param by] puts [param from]'s [param from_slot] into [param depot]: banked
## in the stockpile its tile is in, the slot emptied, if the town holds that
## stockpile; refused (false, nothing moves) if not. A resource item
## (Items.yield_of) is banked as its yield and its instance ended; gear is
## banked as itself, its instance kept at the store.
func _bank(by: GridEntity, from: GridEntity, from_slot: int, depot: GridEntity) -> bool:
	if from == depot:
		return false
	var area := depot.zone if not depot.zone.is_empty() else zone.name
	var place := Stockpile.place_at(holdings, area, depot.tile)
	var item := from.slots[from_slot]
	var yields := Items.yield_of(item)
	if stockpile == null or place.is_empty() \
			or yields.keys().any(func(what: Variant) -> bool: return str(what) not in Stockpile.RESOURCES):
		_log("slots: %s refused %s: no stockpile the town holds there" % [depot.name, item])
		return false
	if by is Player and depot_pointer.is_valid():
		# Hand-ins go to people (802 amended (3); Jeff: not a chest): a player's thing is
		# refused at a town's store chest, told who takes it (Main.depot_pointer, voice's).
		slot_refused.emit(by, str(depot_pointer.call(place, item)))
		_log("slots: %s refused %s from %s: hand-ins go to people" % [depot.name, item, by.name])
		return false
	var uid := slot_uid(from, from_slot)
	if not yields.is_empty() and items.is_grave(uid) and owner_of(by).begins_with("player:"):
		_log("slots: %s refused %s: grave goods, only the fence takes them" % [depot.name, item])  # 586.
		return false
	uid = _unit_out(from, from_slot)  # One of a stack (decision 619).
	_at_depot = true
	_bank_thing(place, uid, _label_of(by), _label_of(from), depot.zone, depot.tile, owner_of(by))
	_at_depot = false
	_log("slots: %s banked %s from %s %d at %s" % [by.name, item, from.name, from_slot, place])
	_slots_changed(from)
	return true


## Player [param by] gives the thing [param uid] from their pack to
## stockpile [param place] (768, the town window's Donate): banked as the
## depot banks it (_bank_thing: raw goods a sale, gear a gift), one unit of
## a stack. False, nothing moved, for a uid not in their pack or grave goods.
func donate(by: GridEntity, uid: int, place: String) -> bool:
	var slot := slot_of_unit(by, uid)
	if slot < 0 or stockpile == null or place.is_empty():
		return false
	if not items.yields_of(uid).is_empty() and items.is_grave(uid):
		return false  # Only the fence takes them (586).
	if satchel_held(by, slot):
		return false  # A satchel holding things stays worn (819 amended).
	var item := by.slots[slot]
	if items.yields_of(uid).keys().any(func(what: Variant) -> bool: return str(what) not in Stockpile.RESOURCES):
		return false
	uid = _unit_out(by, slot, _leaving(by, slot, uid))  # Never the bundle of arrows in use while its stack holds another (619 amended (4)).
	if uid == 0:
		return false
	_bank_thing(place, uid, _label_of(by), _label_of(by), by.zone, by.tile, owner_of(by))
	_log("slots: %s donated %s from %d at %s" % [by.name, item, slot, place])
	_slots_changed(by)
	return true


## Main's words for a player's thing refused at a town's store chest (802
## amended (3)): (place, item id) -> String. Unset, players bank there as
## gatherers do (a world with no Main: tests).
var depot_pointer := Callable()


## True while a depot banks (World._bank), for handed_in's words.
var _at_depot := false


## Banks the instance [param uid] (held by nothing now) at stockpile
## [param place], brought [param who] someone from [param from]: a resource
## item as its yield (its instance ended, "banked"), gear as itself.
func _bank_thing(place: String, uid: int, who: String, from: String, at_zone: String, tile: Vector2i, by_id := "",
		brought_by := "") -> void:
	var yields := items.yields_of(uid)  # A short one's share (decision 493).
	var player_id := by_id.trim_prefix("player:") if by_id.begins_with("player:") else ""
	if yields.is_empty():
		var id := items.id_of(uid)
		var short := economy.short_of(place, id) if economy != null and not player_id.is_empty() else -1.0
		stockpile.bank(place, uid, who, from, at_zone, tile, "banked", by_id)
		if towns != null:
			towns.note_recent(place, player_id, "donated", id, 1)  # 768: gear given is a gift.
		if not player_id.is_empty():
			handed_in.emit(place, player_id, id, 1, false, short, 0, _at_depot)
		return
	var paid := 0
	# A player's raw goods (or their companion's) are a sale at the delivery
	# price (decision 498; Jeff: "players bank goods for gold"). A counter
	# sale has no by_id: it was paid there.
	if economy != null and not player_id.is_empty():
		paid = economy.bank_sale(place, player_id, yields)
		if paid > 0:
			add_gold(player_id, paid, "banked %s" % [yields])
		if towns != null:
			# 768: paid, a sale (826: always in full); unpaid (a maker's herbs), a gift.
			var sold := paid > 0
			for what: String in yields:
				towns.note_recent(place, player_id, "sold" if sold else "donated", what, int(yields[what]))
	for what: String in yields:
		stockpile.deposit(place, what, int(yields[what]), who, from, by_id)
	if economy != null and not player_id.is_empty():
		var first := true
		for what: String in yields:  # The pay with the first: one sack, one sale.
			handed_in.emit(place, player_id, what, int(yields[what]), true, 0.0, paid if first else 0, _at_depot)
			first = false
	if balance != null:
		# Meat brought home (761), by its bringer's label: the depot's who, or
		# a counter sale's seller (761 amended (5)), never "sold:<id>".
		balance.banked(uid, brought_by if not brought_by.is_empty() else who)
	items.end(uid, "banked", "%s by %s" % [place, who], at_zone, tile)


## Gives player [param player_id] [param amount] gold (taken, under 0) for
## [param why]: gold picked up ("picked up"), a sale... Their gold now; 0
## with no economy (a client). The one way players' gold changes.
func add_gold(player_id: String, amount: int, why := "") -> int:
	if economy == null or player_id.is_empty():
		return 0
	return economy.add_gold(player_id, amount, why)  # gold_changed by Economy.purse_changed.


func _on_purse_changed(player_id: String, gold: int) -> void:
	gold_changed.emit(player_id, gold)


## [param from_id] gives [param to_id] [param amount] gold (614,
## Economy.give_gold): gold_changed for both. The amount given, 0 if none.
func give_gold(from_id: String, to_id: String, amount: int, from_name := "", to_name := "") -> int:
	if economy == null:
		return 0
	return economy.give_gold(from_id, to_id, amount, from_name, to_name)  # gold_changed for both by Economy.purse_changed.


## Player [param player_id]'s gold (0 on a client).
func gold_of(player_id: String) -> int:
	return economy.gold(player_id) if economy != null else 0


## Shop counter [param shop]'s fence state (decision 586): the counter
## in the fence's town nearest his home (residents.json settled) is his,
## Economy.FENCE_NIGHT by night, FENCE_DAY by day; "" for any other, or with
## the fence away.
func fence_state(shop: GridEntity) -> String:
	var place := shop_place(shop)
	var by := economy.fence_by() if economy != null and not place.is_empty() else ""
	var entry: Dictionary = Townsfolk.settled().get(by, {}) if not by.is_empty() else {}
	var home: Variant = entry.get("home", [])
	if str(entry.get("town", "")) != place or not home is Array or (home as Array).size() < 2:
		return ""
	var at := Vector2i(int(home[0]), int(home[1]))
	var nearest: GridEntity = null
	for each in get_entities():
		if each is Chest and (each as Chest).shop and each.zone == shop.zone and shop_place(each) == place \
				and (nearest == null or distance(each.tile, at) < distance(nearest.tile, at)
					or distance(each.tile, at) == distance(nearest.tile, at) and str(each.name) < str(nearest.name)):
			nearest = each
	if nearest != shop:
		return ""
	return Economy.FENCE_NIGHT if economy.is_night() else Economy.FENCE_DAY


## The town's place a shop counter [param shop] stands in, if the town
## holds it: "" if not.
func shop_place(shop: GridEntity) -> String:
	if not shop is Chest or not (shop as Chest).shop or stockpile == null:
		return ""
	return Stockpile.place_at(holdings, shop.zone if not shop.zone.is_empty() else zone.name, shop.tile)


# --- The temple counter (decision 434) ----------------------------------------------

## The town temple counter [param counter] is in ("" if none).
func temple_town(counter: GridEntity) -> String:
	if counter_town.is_valid():
		return str(counter_town.call(counter))
	return Stockpile.place_at(holdings, counter.zone if not counter.zone.is_empty() else zone.name, counter.tile)


## Whose a thing [param by] hands in is, as a carrier key: a player's own;
## a companion's, her player's (it goes back to them).
func owner_of(by: GridEntity) -> String:
	var keeper_id: Variant = by.get("keeper_id")
	if not by is Player and keeper_id is String and not keeper_id.is_empty():
		return "player:" + keeper_id
	return holder_key(by)


## Whether [param by] may take what is in temple counter [param counter]'s
## [param slot]: it is held for them.
func _collects(by: GridEntity, counter: GridEntity, slot: int) -> bool:
	return towns != null and slot_uid(counter, slot) in towns.held(temple_town(counter), owner_of(by))


## What kind of counter [param counter] is: "temple", "shop" or "".
func counter_kind(counter: GridEntity) -> String:
	if counter is Chest and (counter as Chest).temple:
		return "temple"
	if counter is Chest and (counter as Chest).shop:
		return "shop"
	return ""


## The town of counter [param counter] ("" for none).
func counter_place(counter: GridEntity) -> String:
	match counter_kind(counter):
		"temple":
			return temple_town(counter)
		"shop":
			return shop_place(counter)
	return ""


## The offering for blessing a thing of [param id] (rules' bless).
func bless_offering(id: String) -> int:
	var rule: Dictionary = production.rules.get("bless", {})
	return maxi(ceili(float(economy.value_of(id)) * float(rule.get("offering", 0.5))), int(rule.get("least", 1)))


## The fee for reforging into [param to_id] (rules' reforge, decision 438).
func reforge_fee(to_id: String) -> int:
	var rule: Dictionary = production.rules.get("reforge", {})
	return maxi(ceili(float(economy.value_of(to_id)) * float(rule.get("fee", 0.5))), int(rule.get("least", 1)))


## The workshop a counter's work is done at: a temple's priest, a shop
## counter's smith (his building's, Towns.kind_for).
func _counter_workshop(counter: GridEntity, town: String) -> String:
	if counter_kind(counter) == "temple":
		return "%s:temple" % town
	var trade := str(production.rules.get("reforge", {}).get("trade", "smith"))
	var kind := towns.kind_for(trade) if towns != null else ""
	return "%s:%s" % [town, kind if not kind.is_empty() else trade]


## Player [param by] at counter [param counter] (decision 438, ui's
## counter screen): what can be done to each thing they carry, priced,
## {counter, kind, town, gold, jobs: [{slot, uid, id, effect, to_id, price,
## materials, steps, ok, why}], working: [{uid, id, effect, to_id, left,
## left_seconds}], waiting: [{uid, id, effect}], why}.
func counter_view(by: GridEntity, counter: GridEntity, why := "") -> Dictionary:
	var town := counter_place(counter)
	var owner := owner_of(by)
	var who := owner.trim_prefix("player:")
	var out := {"counter": str(counter.get_path()), "kind": counter_kind(counter), "town": town,
		"gold": economy.gold(who) if economy != null else 0, "jobs": [], "working": [], "waiting": [], "why": why}
	if town.is_empty() or production == null or economy == null or why == UNATTENDED:
		return out  # 560 amended (2): nobody fronts a shop's counter, so no rows.
	var workshop := _counter_workshop(counter, town)
	var manned := production.manned(workshop)
	var short_ore := 0
	for slot in by.slots.size():
		var id := str(by.slots[slot])
		if id.is_empty():
			continue
		var uid := slot_uid(by, slot)
		if out["kind"] == "temple":
			var price := bless_offering(id)
			var whyn := "" if manned else "there is no priest at the temple now"
			if whyn.is_empty() and economy.gold(who) < price:
				whyn = "the offering is %d gold" % price
			out["jobs"].append({"slot": slot, "uid": uid, "id": id, "effect": "bless", "to_id": id, "price": price,
				"materials": {}, "steps": int(production.rules.get("bless", {}).get("steps", 600)), "ok": whyn.is_empty(), "why": whyn})
			continue
		if items.name_of(uid).is_empty():
			continue  # TASK 66: a remaking is listed only for a named thing; counter_order keeps _reforge_refusal's guard.
		for to_id in Items.reforge_targets(id):
			var cost := Items.reforge_cost(id, to_id)
			var price := reforge_fee(to_id)
			out["jobs"].append({"slot": slot, "uid": uid, "id": id, "effect": "reforge", "to_id": to_id, "price": price,
				"materials": cost["from"], "steps": int(cost["steps"]), "ok": true, "why": ""})
			var entry: Dictionary = out["jobs"].back()
			entry["why"] = _reforge_refusal(by, uid, town, workshop, cost, price)
			entry["ok"] = str(entry["why"]).is_empty()
			var short := int(cost.get("from", {}).get("ore", 0)) - stockpile.count(town, "ore")
			if short > 0 and entry["why"] == ore_refusal(short):
				short_ore = maxi(short_ore, short)
	# 835 amended (7): a greyed row is never ordered (BarterPanel), so the want is noted as the list goes to him:
	# his largest ore short, once a sending, one entry a player a town (note_wanted's).
	if short_ore > 0:
		economy.note_wanted(town, who, short_ore)
	var held: Array[int] = towns.held(town, owner) if towns != null else ([] as Array[int])
	for id in production.jobs():
		var job := production.job(id)
		if job.get("kind") == "work" and str(job.get("for", "")) == owner and job.get("town") == town:
			var left := maxi(int(job["needed"]) - int(job["worked"]), 0)
			var worked_on: int = job["uids"][0] if not (job["uids"] as Array).is_empty() else 0
			if worked_on in held:
				continue  # Done and held: it waits, it isn't worked on (ui's note).
			out["working"].append({"uid": worked_on, "id": items.id_of(worked_on), "effect": job["effect"], "to_id": job["to_id"],
				"left": left, "left_seconds": roundi(left * TICK_DT)})
	if towns != null:
		for uid in towns.held(town, owner):
			if not items.returned_from(uid).is_empty():
				# Taken from the old chests (734 amended (7)): its row says so, in voice's words.
				var words := str(production.rules.get("kept", {}).get("caption", "%s"))
				out["waiting"].append({"uid": uid, "id": items.id_of(uid), "effect": "kept",
					"words": words % Items.name_of(items.id_of(uid)).capitalize() if "%s" in words else words})
				continue
			out["waiting"].append({"uid": uid, "id": items.id_of(uid), "effect": "bless" if items.blessed_for(uid) == owner else "reforge"})
	return out


## Why [param by] can't have [param uid] reforged at [param town] now
## ("" if they can).
func _reforge_refusal(by: GridEntity, uid: int, town: String, workshop: String, cost: Dictionary, fee: int) -> String:
	if items.name_of(uid).is_empty():
		return "only a named thing can be reforged"
	if not production.manned(workshop):
		return "there is no smith at the forge now"
	for what: String in cost.get("from", {}):
		var short := int(cost["from"][what]) - stockpile.count(town, what)
		if short > 0:
			return ore_refusal(short) if what == "ore" else "the town lacks %d %s" % [short, what]
	if economy.gold(owner_of(by).trim_prefix("player:")) < fee:
		return "the fee is %d gold" % fee
	return ""


## The refusal for a remaking [param short] ore short (835 amended (7)): voice's lacks_ore, pointing at the
## workings, while they are on and the words are set; else the plain line.
func ore_refusal(short: int) -> String:
	var pointed := str(economy.workings_rule().get("lacks_ore", "")) if economy != null and economy.workings_on() else ""
	return pointed % short if "%d" in pointed else "the town lacks %d ore" % short


## Player [param by] orders [param effect] ("bless", "reforge" into
## [param to_id]) on what is in their [param slot] at [param counter]: ""
## if it was taken, else why not.
func counter_order(by: GridEntity, counter: GridEntity, slot: int, effect: String, to_id := "") -> String:
	if not Net.is_authority() or not counter_reach(by, counter) or slot < 0 or slot >= by.slots.size() or str(by.slots[slot]).is_empty():
		return "nothing to hand over"
	var kind := counter_kind(counter)
	if effect == "bless" and kind == "temple":
		_counter_why = ""
		return "" if _hand_to_priest(by, by, slot, counter) else _counter_why
	if effect != "reforge" or kind != "shop":
		return "that is not done here"
	var town := counter_place(counter)
	var owner := owner_of(by)
	var id := str(by.slots[slot])
	var uid := slot_uid(by, slot)
	if to_id not in Items.reforge_targets(id):
		return "a %s can't become that" % Items.name_of(id)
	var cost := Items.reforge_cost(id, to_id)
	var fee := reforge_fee(to_id)
	var workshop := _counter_workshop(counter, town)
	var why := _reforge_refusal(by, uid, town, workshop, cost, fee)
	var who := owner.trim_prefix("player:")
	var short_ore := int(cost.get("from", {}).get("ore", 0)) - stockpile.count(town, "ore")
	if not why.is_empty():
		if short_ore > 0 and why == ore_refusal(short_ore) and economy != null:
			economy.note_wanted(town, who, short_ore)  # 835: their ore wanted, for the workings' yield.
		return why
	var taken := by.slots.duplicate()
	var taken_uids := by.slot_items.duplicate()
	taken[slot] = ""
	taken_uids[slot] = 0
	if production.open_work(workshop, uid, "reforge", owner, to_id, cost["from"], int(cost["steps"]), fee, who) == 0:
		return "there is no smith at the forge now"
	by.slots = taken
	by.slot_items = taken_uids
	economy.add_gold(who, -fee, "a reforge at %s" % town)
	economy.wanted_met(town, who)  # 835.
	stockpile.deposit(town, "gold", fee, "reforge:%s" % who, "a fee for a reforge")
	items.note(uid, "handed in", "at %s's forge by %s, to be a %s, %d gold paid" % [town, _label_of(by), Items.name_of(to_id), fee],
		counter.zone, counter.tile)
	_log("forge: %s handed in %s at %s to become %s for %d gold" % [by.name, id, town, to_id, fee])
	_slots_changed(by)
	return ""


## Player [param by] collects [param uid], held for them at
## [param counter]'s town, into a free hand that may hold it (the left for
## a shield; 438 amended), else their first free slot: "" if they did,
## else why not.
func counter_collect(by: GridEntity, counter: GridEntity, uid: int) -> String:
	if not Net.is_authority() or not counter_reach(by, counter) or towns == null:
		return "nothing to collect here"
	var town := counter_place(counter)
	var owner := owner_of(by)
	if uid not in towns.held(town, owner):
		return "that waits for someone else"
	var slots := by.slots.duplicate()
	# A free hand first, as the thing was most likely handed in from one
	# (a blessed sword back in the hand; a shield the left), then the pack.
	var order: Array[int] = []
	var id := items.id_of(uid)
	if has_hands(by) and slots.size() >= Items.HANDED:
		if Items.has_tag(id, "shield"):
			order.append(Items.LEFT_HAND)
		else:
			var hand := _free_hand(by, id)
			if hand >= 0:
				order.append(hand)
	for i in slots.size():
		if i not in order:
			order.append(i)
	var free := -1
	for i in order:
		if str(slots[i]).is_empty():
			slots[i] = id
			if hands_allow(by, slots):
				free = i
				break
			slots[i] = ""
	if free < 0:
		return "no room to carry it"
	# If the counter shows it (a temple's slots), it leaves there first.
	_fit_uids(counter)
	var shown := Array(counter.slot_items).find(uid)
	if shown >= 0:
		var counter_slots := counter.slots.duplicate()
		var counter_uids := counter.slot_items.duplicate()
		counter_slots[shown] = ""
		counter_uids[shown] = 0
		counter.slots = counter_slots
		counter.slot_items = counter_uids
		_slots_changed(counter)
	_fit_uids(by)
	var uids := by.slot_items.duplicate()
	uids[free] = uid
	by.slots = slots
	by.slot_items = uids
	towns.release_held(town, owner, uid)
	var returned := not items.returned_from(uid).is_empty()
	items.clear_returned(uid)
	_moved_item(uid, counter, by)
	_log("counter: %s collected %s at %s" % [by.name, items.id_of(uid), town])
	if returned:
		collected_returned.emit(by, counter)  # The priest says where it came from (Main).
	_slots_changed(by)
	return ""


## [param by] hands [param from]'s [param from_slot] to the priest at
## temple counter [param counter], with an offering (rules' bless.offering
## of its value, at least bless.least) from their player's gold into the
## treasury: a bless job (Production.open_work), the thing held for them
## when done (Towns). Refused, nothing moves, and they are told why: no
## priest there, or not enough gold.
func _hand_to_priest(by: GridEntity, from: GridEntity, from_slot: int, counter: GridEntity) -> bool:
	var town := temple_town(counter)
	var owner := owner_of(by)
	var who := owner.trim_prefix("player:")
	var workshop := "%s:temple" % town
	var item := from.slots[from_slot]
	if from == counter or not owner.begins_with("player:") or town.is_empty() or production == null or economy == null:
		_counter_why = "nobody takes things here"
		traded.emit(by, counter, _counter_why)
		return false
	if not production.manned(workshop):
		_counter_why = "there is no priest at the temple now"
		traded.emit(by, counter, _counter_why)
		return false
	var offering := bless_offering(item)
	if economy.gold(who) < offering:
		_counter_why = "the offering is %d gold" % offering
		traded.emit(by, counter, _counter_why)
		return false
	var uid := _unit_out(from, from_slot)  # One of a stack (decision 619).
	economy.add_gold(who, -offering, "an offering at %s's temple" % town)
	stockpile.deposit(town, "gold", offering, "offering:%s" % who, "an offering for a blessing")
	production.open_work(workshop, uid, "bless", owner)
	items.note(uid, "handed in", "at %s's temple by %s, %d gold offered" % [town, _label_of(by), offering], counter.zone, counter.tile)
	_log("temple: %s handed in %s at %s for %d gold" % [by.name, item, town, offering])
	_slots_changed(from)
	traded.emit(by, counter, "")
	return true


## Temple counter [param counter] shows what its town holds for
## [param by] (Main, while they are within reach; null when nobody is): the
## slots not theirs put back to the town's keeping, empty ones filled with
## theirs. Only they can take them (try_transfer); what else is in it
## stays.
func show_held(counter: GridEntity, by: GridEntity) -> void:
	if towns == null or not (counter is Chest and (counter as Chest).temple):
		return
	var town := temple_town(counter)
	var mine: Array[int] = []
	if by != null:
		mine = towns.held(town, owner_of(by))
	_fit_uids(counter)
	var slots := counter.slots.duplicate()
	var uids := counter.slot_items.duplicate()
	var changed := false
	var anyone: Array[int] = []
	for each in towns.held_owners(town):
		anyone.append_array(towns.held(town, each))
	for i in slots.size():
		var uid := int(uids[i])
		# Only what the town holds for someone else goes back; anything
		# else in the counter stays as it is.
		if uid != 0 and uid in anyone and uid not in mine:
			items.place(uid, "temple:%s" % town)
			slots[i] = ""
			uids[i] = 0
			changed = true
	for uid in mine:
		if uid in uids:
			continue
		var free := slots.find("")
		if free < 0:
			break
		slots[free] = items.id_of(uid)
		uids[free] = uid
		items.place(uid, holder_key(counter))
		changed = true
	if changed:
		counter.slots = slots
		counter.slot_items = uids
		_slots_changed(counter)


## Why a shop or a maker won't take starter gear (736).
const STARTER_REFUSED := "starter gear: no one will buy it"


## A player [param by] puts [param from]'s [param from_slot] into shop
## counter [param shop]: the town buys it (Economy.sell) if it will, a raw
## banked as its yield, gear into the shop to sell on; refused (false,
## nothing moves) if it won't, and [param by] told why (traded).
func _sell(by: GridEntity, from: GridEntity, from_slot: int, shop: GridEntity) -> bool:
	var place := shop_place(shop)
	if not by is Player or (by as Player).player_id.is_empty() or place.is_empty() or economy == null:
		traded.emit(by, shop, "no shop the town holds here")
		return false
	if counter_fronted(shop) == null:
		traded.emit(by, shop, UNATTENDED)  # 560 amended (2): put on a counter nobody fronts, it stays in hand.
		return false
	var who := (by as Player).player_id
	var item := from.slots[from_slot]
	var uid := slot_uid(from, from_slot)
	if is_starter(uid):  # The starter vendor's (736): no one buys it back.
		traded.emit(by, shop, STARTER_REFUSED)
		return false
	var deal := economy.sell(who, place, item, items.is_grave(uid), -1, fence_state(shop))  # Grave goods: the fence's, by night (586).
	if not deal["ok"]:
		_log("shop: %s refused %s at %s: %s" % [by.name, item, place, deal["why"]])
		traded.emit(by, shop, str(deal["why"]))
		return false
	_sold(by, from, from_slot, uid, place, who, int(deal["paid"]), shop)
	traded.emit(by, shop, "")
	return true


## [param from]'s [param from_slot], thing [param uid], sold by player
## [param who] for [param paid] gold to [param place]'s shop counter
## [param shop]: out of the slot, gear onto the shelf, a raw banked as
## its yield.
func _sold(by: GridEntity, from: GridEntity, from_slot: int, uid: int, place: String, who: String, paid: int,
		shop: GridEntity) -> void:
	var item := from.slots[from_slot]
	uid = _leaving(from, from_slot, uid)  # Never the bundle of arrows in use while its stack holds another (619 amended (4)).
	_unit_out(from, from_slot, uid)  # That unit, of a stack (decision 619).
	if Items.yield_of(item).is_empty():
		items.place(uid, "")
		items.note(uid, "sold", "to %s by %s for %d gold" % [place, who, paid])
		stockpile.stock_shop(place, uid, "sold:%s" % who)
	else:
		_bank_thing(place, uid, "sold:%s" % who, _label_of(from), shop.zone, shop.tile, "", _label_of(by))
	_log("shop: %s sold %s at %s for %d gold" % [by.name, item, place, paid])
	_slots_changed(from)


## Player [param by], within reach of shop counter [param shop], buys
## [param uid] from the town's shop there: into the first of their slots
## it fits (the pack, then the hands), paid from their gold. False, and
## nothing changes, if it isn't for sale, they can't pay or have no room;
## they are told why (traded).
func try_buy(by: GridEntity, shop: GridEntity, uid: int) -> bool:
	if not Net.is_authority():
		return false
	var place := shop_place(shop)
	var why := barter_refusal(by, shop) if not place.is_empty() else ""  # 560 amended (2): a person fronts it.
	if not by is Player or (by as Player).player_id.is_empty() or place.is_empty() or economy == null \
			or not why.is_empty():
		traded.emit(by, shop, why if why == UNATTENDED else "no shop the town holds here")
		return false
	var id := items.id_of(uid)
	var slot := -1
	_fit_uids(by)
	for i in by.slots.size():
		if by.slots[i].is_empty():
			var given := by.slots.duplicate()
			given[i] = id
			if hands_allow(by, given):
				slot = i
				break
	if slot < 0 or id.is_empty():
		traded.emit(by, shop, "no room to carry it" if not id.is_empty() else "that is no longer for sale")
		return false
	var who := (by as Player).player_id
	var deal := economy.buy(who, place, uid, -1, fence_state(shop))
	if not deal["ok"]:
		traded.emit(by, shop, str(deal["why"]))
		return false
	put_item(by, by, slot, uid)
	_log("shop: %s bought %s at %s for %d gold" % [by.name, id, place, deal["price"]])
	traded.emit(by, shop, "")
	return true


## How near a player stands to deal with a townsperson in person (762
## amended (3)): a step past the talk reach, as the body may move once the
## window is up.
const PERSON_REACH := 3

## Whether [param by] can deal in person with townsperson [param body]
## (562, 562 amended (5)): both spawned in one zone, the body alive, within
## PERSON_REACH and in sight. Not reaches(): that is for slots, never a
## resident's.
func in_person(by: GridEntity, body: GridEntity) -> bool:
	return is_instance_valid(body) and is_instance_valid(by) and body.spawned and by.spawned and body.zone == by.zone \
		and body.hp > 0 and distance(by.tile, body.tile) <= PERSON_REACH and has_line_of_sight(by.tile, body.tile)


## Whether [param by] can barter at shop counter [param shop] (decision
## 560): within reach of the counter while its merchant fronts it
## (counter_fronted), or in person (in_person) with an awake merchant of its
## town (560 amended (2), TASK 74; Jeff's rule of 11-05: things go to a
## person, never a chest). A counter with nobody fronting it trades nothing,
## by day or night; a town with no merchant, never.
func barter_reach(by: GridEntity, shop: GridEntity) -> bool:
	if reaches(by, shop) and counter_fronted(shop) != null:
		return true
	for body: Resident in shop_merchants(shop):
		if not body.sleeping() and in_person(by, body):
			return true
	return false


## Why [param by] may not barter at shop counter [param shop] (barter_reach): ""
## when they may; UNATTENDED within reach of a counter nobody fronts (a key,
## no words: ui shuts the window on it); else "too far from the counter".
func barter_refusal(by: GridEntity, shop: GridEntity) -> String:
	if barter_reach(by, shop):
		return ""
	return UNATTENDED if reaches(by, shop) else "too far from the counter"


## barter_refusal's key for a shop counter in reach with no merchant fronting it (560 amended (2)).
const UNATTENDED := "unattended"


## Whether [param by] can work counter [param counter]'s work: a shop's by barter_reach (TASK 66: from its merchant's window; the chest is undrawn,
## reached through its keeper), the temple's by reaches.
func counter_reach(by: GridEntity, counter: GridEntity) -> bool:
	return barter_reach(by, counter) if counter_kind(counter) == "shop" else reaches(by, counter)


## The merchant fronting shop counter [param shop] (560 amended (2), TASK 74):
## one of shop_merchants awake, in the counter's zone, within PERSON_REACH of
## it and in sight of it (a wall between stops it; a body passing does not:
## has_clear_line). Not the cell behind it (853 amended (22) keeps him there,
## but a step aside or the taken cell's fallback would shut it) and not "at
## work": in reach and awake, as a player sees. Null for none.
func counter_fronted(shop: GridEntity) -> Resident:
	for body: Resident in shop_merchants(shop):
		if not body.sleeping() and body.zone == shop.zone and distance(body.tile, shop.tile) <= PERSON_REACH \
				and has_clear_line(body.tile, shop.tile):
			return body
	return null


## The merchants of shop counter [param shop]'s town (residents of the
## merchant trade or type, as decision 560 reads them): spawned, alive and
## not away, asleep or awake.
func shop_merchants(shop: GridEntity) -> Array[Resident]:
	var out: Array[Resident] = []
	var place := shop_place(shop)
	if place.is_empty() or production == null:
		return out
	for entity: GridEntity in townsfolk():
		var body := entity as Resident
		if body == null or body.town != place or not body.spawned or body.hp <= 0:
			continue
		var who := production.worker(body.worker_id)
		if bool(who.get("away", false)):
			continue
		if "merchant" in who.get("trades", []) or str(who.get("type", "")) == "merchant":
			out.append(body)
	return out


## What the last try_barter moved (856 amended (1), M3: nothing a keeper does is
## silent): {sold: [{id, gold}], bought: [{id, gold}]}, a unit a row, at
## what was paid; Main tells the player. Server only.
var last_trade: Dictionary = {"sold": [], "bought": []}


## Player [param by], within reach of shop counter [param shop], barters
## (decision 560): their things [param give] (uids in their slots) to the
## town, [param take] (uids off its shelf) from it, each at the price the
## barter message showed, all or nothing. [param balance] is the gold they
## saw (what they get, less what they pay): refused, "the prices have
## moved", when Economy.barter_quote's differs. Grave goods fenced. The
## gives go first, then each take into the first slot it fits once the
## gives are out. "" when done, else why nothing moved. With [param maker]
## (a worker id; decision 562, [param shop] their body) the barter is with
## that maker: their own make off their town's shelf, the gives bought from
## their purse (Economy.maker_quote) into their store.
func try_barter(by: GridEntity, shop: GridEntity, give: Array, take: Array, balance: int, maker := "") -> String:
	last_trade = {"sold": [], "bought": []}
	if not Net.is_authority():
		return "not here"
	var place := shop_place(shop) if maker.is_empty() 			else str(production.worker(maker).get("town", "")) if production != null else ""
	if not by is Player or (by as Player).player_id.is_empty() or place.is_empty() or economy == null 			or not (barter_reach(by, shop) if maker.is_empty() else in_person(by, shop)):
		return "no shop the town holds here" if maker.is_empty() else "nobody to trade with here"
	if give.is_empty() and take.is_empty():
		return "nothing to trade"
	give = give.map(func(uid: Variant) -> int: return int(uid))
	take = take.map(func(uid: Variant) -> int: return int(uid))
	var who := (by as Player).player_id
	var uids := slot_uids(by)
	var gives: Array = []
	var from_slots: Array[int] = []
	var handing: Array[int] = []
	for uid: int in give:
		var slot := slot_of_unit(by, uid)  # A unit of a stack too (decision 619).
		if uid == 0 or slot < 0 or uid in handing:
			return "that is no longer in your pack"
		if is_starter(uid):  # The starter vendor's (736), to a shop or a maker alike.
			return STARTER_REFUSED
		handing.append(uid)
		from_slots.append(slot)
		gives.append({"id": by.slots[slot], "fenced": items.is_grave(uid)})
	var quote := economy.barter_quote(place, who, gives, take, fence_state(shop)) if maker.is_empty() else economy.maker_quote(maker, who, gives, take)
	if not quote["ok"]:
		return str(quote["why"])
	if int(quote["balance"]) != balance:
		return "the prices have moved"
	# Room for the takes once the gives are out: a stack of the kind with
	# room first (decision 619), else an empty slot.
	var after := by.slots.duplicate()
	var counts: Array[int] = []
	for i in after.size():
		counts.append(slot_count(by, i))
	for slot in from_slots:
		counts[slot] -= 1
		if counts[slot] <= 0:
			after[slot] = ""
	var to_slots: Array[int] = []
	for uid: int in take:
		var id := items.id_of(uid)
		var slot := -1
		for i in after.size():
			if after[i] == id and counts[i] < Items.stack_of(id) and stacks_onto(slot_uid(by, i), uid, 1, false):
				slot = i
				break
		for i in (after.size() if slot < 0 else 0):
			if after[i].is_empty():
				var given := after.duplicate()
				given[i] = id
				if hands_allow(by, given):
					slot = i
					break
		if slot < 0:
			return "no room to carry it"
		after[slot] = id
		counts[slot] = maxi(counts[slot], 0) + 1
		to_slots.append(slot)
	if not maker.is_empty():
		# A maker's swap settles as one (562 amended (9)): only the difference in coin.
		if not economy.maker_swap(maker, who, gives.map(func(each: Dictionary) -> String: return str(each["id"])), quote["gives"], take, quote["takes"]):
			return "%s has no coin for that today." % production.worker(maker).get("name", "they")
		for i in from_slots.size():
			last_trade["sold"].append({"id": str(gives[i]["id"]), "gold": int(quote["gives"][i])})
			_sold(by, by, from_slots[i], int(give[i]), place, who, int(quote["gives"][i]), shop)
		for i in take.size():
			var into := to_slots[i]
			if not by.slots[into].is_empty() and not stacks_onto(slot_uid(by, into), int(take[i])):
				into = room_for(by, int(take[i]))
			put_item(by, by, into, int(take[i]))
			_log("shop: %s bought %s from %s for %d gold" % [by.name, items.id_of(int(take[i])), place, int(quote["takes"][i])])
			last_trade["bought"].append({"id": items.id_of(int(take[i])), "gold": int(quote["takes"][i])})
		return ""
	for i in from_slots.size():
		var deal := economy.sell(who, place, str(gives[i]["id"]), bool(gives[i]["fenced"]), int(quote["gives"][i]))
		if deal["ok"]:
			_sold(by, by, from_slots[i], int(give[i]), place, who, int(deal["paid"]), shop)
			last_trade["sold"].append({"id": str(gives[i]["id"]), "gold": int(deal["paid"])})
	for i in take.size():
		var deal := economy.buy(who, place, int(take[i]), int(quote["takes"][i]))
		if deal["ok"]:
			var into := to_slots[i]
			if not by.slots[into].is_empty() and not stacks_onto(slot_uid(by, into), int(take[i])):
				into = room_for(by, int(take[i]))  # The stack it was to join was given away whole.
			put_item(by, by, into, int(take[i]))
			_log("shop: %s bought %s at %s for %d gold" % [by.name, deal["id"], place, deal["price"]])
			last_trade["bought"].append({"id": str(deal["id"]), "gold": int(deal["price"])})
	return ""


## Who last put each thing on the ground (a drop or a throw), by uid, for
## the stockpile's ledger; gone when it is taken off again.
var _put_down_by: Dictionary[int, String] = {}


## The tick watchdog's thread ended (decision 817): as the server begins to
## quit (Main._exit_tree, whose saves and waits run no frames) and with the
## world.
func stop_watch() -> void:
	if _watch != null:
		_watch.stop()
		_watch = null
	if _mark != null:
		_mark.stopped()
		_mark = null


## The last-step marker for the world saved at [param state_path] (817 amended (3)): the last
## run's line printed when it did not stop cleanly, then this run's file opened. None with no
## state path. Returns the line printed, or "" (tests).
func start_mark(state_path: String) -> String:
	const StepMark := preload("res://sim/step_mark.gd")
	var path: String = StepMark.path_for(state_path)
	if path.is_empty():
		return ""
	var line: String = StepMark.last_run_line(path)
	if not line.is_empty():
		print(line)
	_mark = StepMark.new()
	if not _mark.open(path):
		_mark = null
	return line


func _exit_tree() -> void:
	stop_watch()


func _ready() -> void:
	key_check = holds_key
	ground_changed.connect(_on_ground_for_stockpile)
	ground_changed.connect(_on_ground_for_balance)
	entity_moved.connect(_on_moved_for_stockpile)
	entity_pushed.connect(_on_pushed_for_stockpile)
	entity_despawned.connect(func(entity: GridEntity) -> void: _pushed_by.erase(entity))
	load_physics_rules(FileAccess.get_file_as_string(PHYSICS_RULES))
	load_combat_rules(FileAccess.get_file_as_string(COMBAT_RULES))


## The knockback model's numbers (decision 592) from [param text], the
## rules file's JSON: each key it gives sets its value; one missing, or not
## a number at least 0, keeps the default (and is warned about).
func load_physics_rules(text: String) -> void:
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if data is not Dictionary:
		push_warning("World: %s unreadable; the physics defaults hold" % PHYSICS_RULES)
		return
	# The file's names where they differ from the vars'.
	var names := {"knockback_min_speed": "knockback_min_force", "stun_ticks_per_speed": "stun_ticks_per_force"}
	for key: String in data:
		var field: String = names.get(key, key)
		var given: Variant = data[key]
		if not field in ["shove_scale", "knockback_min_force", "slide_per_speed", "max_travel", "momentum_scale",
				"momentum_ticks", "restitution", "impact_per_energy", "brace_restitution", "stun_ticks_base",
				"stun_ticks_per_force", "knockback_stun_ticks", "blow_knockback", "lunge_ticks_per_cell", "lunge_min_speed", "rush_stop_speed", "swing_speed", "throw_speed",
				"load_k", "load_free", "load_heavy", "load_overloaded", "clank_plate", "clank_mail",
				"teeter_speed", "teeter_ticks", "fall_hp_per_level", "fall_lethal_levels", "fall_down_ticks",
				"track_drag", "roll_gravity", "cart_top_speed", "cart_stop_speed"]:
			push_warning("World: %s's %s is not a physics rule" % [PHYSICS_RULES, key])
		elif (given is int or given is float) and float(given) >= 0.0:
			set(field, int(given) if get(field) is int else float(given))
		else:
			push_warning("World: %s's %s is %s; %s kept" % [PHYSICS_RULES, key, given, get(field)])


## The swing's cost and being winded (decision 597) from [param text], the
## rules file's JSON, as load_physics_rules: a key it gives sets its value;
## one unknown, or not a number at least 0, keeps the default (warned).
func load_combat_rules(text: String) -> void:
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if data is not Dictionary:
		push_warning("World: %s unreadable; the combat defaults hold" % COMBAT_RULES)
		return
	for key: String in data:
		var given: Variant = data[key]
		if key == "moves" and given is Dictionary:
			for move: String in given:
				if given[move] is Dictionary and moves.has(move):
					moves[move].merge(given[move], true)  # Decision 603.
				else:
					push_warning("World: %s's moves.%s is not a move" % [COMBAT_RULES, move])
			continue
		if not key in ["swing_base", "swing_per_kg", "ref_mass", "whiff_scale", "recover_at", "winded_move_scale",
				"winded_blow_scale", "winded_regen_delay", "melee_reach", "lead_slack", "windup_slack", "down_grace",
				"flank_stagger", "flank_guard", "steady_ticks"]:
			push_warning("World: %s's %s is not a combat rule" % [COMBAT_RULES, key])
		elif (given is int or given is float) and float(given) >= 0.0:
			set(key, int(given) if get(key) is int else float(given))
		else:
			push_warning("World: %s's %s is %s; %s kept" % [COMBAT_RULES, key, given, get(key)])


## The stamina a swing by [param entity] costs (decision 597): by the weight
## of what it strikes with (wielded; fists 0) against its own mass (without
## what it carries); [param whiff], striking nobody, whiff_scale times it.
func swing_cost(entity: GridEntity, whiff := false) -> int:
	var id := wielded(entity)
	var weight := Items.weight_of(id) if not id.is_empty() else 0.0
	var own := entity.base_mass if entity.base_mass > 0.0 else entity.mass
	var cost := swing_base + swing_per_kg * weight * ref_mass / maxf(own, 1.0)
	return ceili(cost * (whiff_scale if whiff else 1.0))


## [param entity] pays for a swing (decision 597), if it pays for swings at
## all (pays_swings: players and companions; a monster by its row's
## "swing_stamina"); never below 0.
func _pay_swing(entity: GridEntity, whiff: bool) -> void:
	if entity.max_stamina > 0 and entity.pays_swings:
		# 923: its verb's tire, the share of the swing's cost a blow pays, the remainder carried
		# while it swings the same thing (a dagger's owed part never makes a sword blow dearer).
		var with := wielded(entity)
		if with != entity.swing_owed_with:
			entity.swing_owed = 0.0
			entity.swing_owed_with = with
		var owed := swing_cost(entity, whiff) * float(blow_verb(entity).get("tire", 1.0)) + entity.swing_owed
		var whole := floori(owed + 0.0001)
		entity.swing_owed = maxf(0.0, owed - whole)
		entity.stamina = maxi(0, entity.stamina - whole)


## Whether [param entity] is winded (decision 597): out of stamina, and not
## yet back to recover_at.
func is_winded(entity: GridEntity) -> bool:
	return is_instance_valid(entity) and entity.winded


## The telegraphs showing now (decision 602): id -> {source, kind, shape,
## from_tick, lands_tick}.
var _telegraphs: Dictionary[int, Dictionary] = {}
var _next_telegraph := 1
## The tick each body flanked can be flanked again from (780).
var _flank_guard_until: Dictionary = {}


## [param source] shows [param shape] (Telegraph's) on the ground, a
## [param kind] ("spin", "throw", "charge": the views' and sounds' word) for
## [param ticks] till it lands (decision 602): its id, 0 if the shape does
## not read, or (898) its cells hold a standing mate of a monster's
## (Monster.tell_cuts_mate). The blow that follows strikes telegraph_cells(shape), the cells
## drawn. A [param flank] move may be broken from behind while it shows
## (780, combat's side: _try_flank); kept here, not sent. Server only.
func telegraph(source: GridEntity, kind: String, shape: Dictionary, ticks: int, flank := false) -> int:
	if not Net.is_authority() or not Telegraph.valid(shape) or not is_instance_valid(source):
		return 0
	if source is Monster and (source as Monster).tell_cuts_mate(telegraph_cells(shape)):
		# Decision 898: never begun through a standing mate (its caller strikes plainly or goes round).
		_log("tell: %s holds its %s, a mate in its line" % [source.name, kind])
		return 0
	var id := _next_telegraph
	_next_telegraph += 1
	var cells := []
	for cell in telegraph_cells(shape):
		cells.append([cell.x, cell.y])  # Sent as struck, so a view draws exactly what will hit.
	var data := {"id": id, "source": str(source.get_path()), "kind": kind, "shape": shape, "cells": cells,
		"from_tick": tick, "lands_tick": tick + maxi(0, ticks), "zone": source.zone}
	_telegraphs[id] = {"source": source, "data": data, "flank": flank}
	telegraph_started.emit(id, data)
	return id


## Decision 898's other half (the pair rows on 7b7119cc6: every robber
## struck by his partner had walked into a line already told): whether
## [param cell] lies in the cells of a told strike not yet landed whose
## source spares [param mover] (Monster.spares: its mate), [param mover] not
## already in them. A player who stands so that one line crosses the other
## still has it; she can no longer count on him walking in.
func _into_mates_tell(mover: GridEntity, cell: Vector2i) -> bool:
	for id: int in _telegraphs:
		var each: Dictionary = _telegraphs[id]
		var source: Variant = each["source"]
		# Live through the tick it lands (the landing resolves after the steps of that tick: the
		# pair rows' every remaining case was a step on it).
		if source == mover or not is_instance_valid(source) or not source is Monster or tick > int(each["data"]["lands_tick"]):
			continue
		var cells: Array = each["data"]["cells"]
		if [cell.x, cell.y] in cells and not [mover.tile.x, mover.tile.y] in cells and (source as Monster).spares(mover):
			return true
	return false


## Decision 942 (the coordinator's yes, 11-15, on combat's rows: 7 of 11 robber lunges landed on a player
## whose own ordered wind-up had begun under his live red), narrowed the same day (the coordinator, on
## enemy-ai's grey rows: held as first built, a player who never steps out lost the blows that had beaten
## the grey's slow lunge, chaser fists 12 to 0 of 32): whether [param entity]'s ready blow order, a
## player's, firing as [param fires] (blow_of), waits this tick. Only a wind-up waits (a blow, a swing at
## the air or a shove cannot pin her: never held), and only while a told blow not yet landed (a telegraph
## live through the tick it lands, any source but her own) lies on the cell it would strike her on
## (tell_spares' rule: her centre once her waiting commands are walked), that red began at or after the
## tick the order was given (action_tick: an order clicked once the red showed is her own and begins),
## and it lands at or before her wind-up's strike, begun now (blow_stand_ticks): a wind-up whose strike
## lands first begins as before 942, even with no tick left to step after it. The order is kept, not
## dropped: it begins the tick none holds it. Server only; false off authority.
func red_holds_order(entity: GridEntity, fires: StringName) -> bool:
	if not Net.is_authority() or not entity is Player or entity.action_order == GridEntity.Order.NONE or fires != &"wind_up":
		return false
	var strikes := tick + blow_stand_ticks(entity, &"wind_up")
	var at := Vector2i(free_projected(entity).round())
	for id: int in _telegraphs:
		var each: Dictionary = _telegraphs[id]
		var data: Dictionary = each["data"]
		var source: Variant = each["source"]
		if source == entity or not is_instance_valid(source) or tick > int(data["lands_tick"]) or int(data["lands_tick"]) > strikes:
			continue
		if int(data["from_tick"]) < entity.action_tick or str(data.get("zone", "")) != entity.zone:
			continue
		if [at.x, at.y] in (data["cells"] as Array):
			return true
	return false

## The flank-marked telegraph [param target] shows now, not yet landed and
## past its flank guard: its id, 0 for none (780, combat's rule, read here by
## _try_flank and by companions taking the flank: 780 amended (5)). Server
## only: 0 off authority.
func flankable(target: GridEntity) -> int:
	if not Net.is_authority() or not _alive(target) or tick < int(_flank_guard_until.get(target, -1)):
		return 0
	for id: int in _telegraphs:
		var each: Dictionary = _telegraphs[id]
		if each["source"] == target and bool(each.get("flank", false)) and tick < int(each["data"]["lands_tick"]):
			return id
	return 0


## Flanking (780, combat's side; enemy-ai's apex bear, a general rule): a
## melee blow from [param source] landing from behind (is_behind) on
## [param target] while it shows a flank-marked telegraph not yet landed
## (telegraph's flank: the bear's swipe, slam and charge's roar; the
## draugr's only where his move's row says "flank") staggers it
## flank_stagger ticks; its mover gives the move up as stunned. Not again
## for flank_guard ticks after. Shots and shoves never flank. Server only.
func _try_flank(source: GridEntity, target: GridEntity) -> bool:
	var found := flankable(target)  # Alive, marked, unlanded, past its guard.
	if found == 0 or not is_instance_valid(source) or not is_behind(source, target):
		return false
	_stun_for(target, flank_stagger, &"", true)  # Steadied or not (843): its guard keeps it to one.
	_flank_guard_until[target] = tick + flank_guard_for(target)
	_log("flank: %s staggers %s, its %s lost" % [source.name, target.name, _telegraphs[found]["data"]["kind"]])
	flanked.emit(target, source, found)
	return true


## The ticks [param target] can't be flanked again after a flank (780
## amended (9), the coordinator's party scaling): flank_guard, plus its
## row's party "flank_guard_per_player" for each player past the first in
## the fight it counts (GreatBear.party_size, 780 amended (8): who struck it,
## was struck by it or was a tell's target; at most its party "most"). So
## three players can't take turns staggering every tell. A body with no
## party_size or no party block: flank_guard.
func flank_guard_for(target: GridEntity) -> int:
	if not is_instance_valid(target) or not ("party_size" in target) or not ("party" in target):
		return flank_guard
	var party: Variant = target.get("party")
	if not party is Dictionary:
		return flank_guard
	var n := clampi(int(target.get("party_size")), 1, maxi(1, int(party.get("most", 3))))
	return flank_guard + roundi(float(party.get("flank_guard_per_player", 0.0)) * (n - 1))


## Telegraph [param id] over: [param landed], its blow struck; false, given
## up (a wind-up broken, its source gone). Unknown ids are let be.
func end_telegraph(id: int, landed: bool) -> void:
	if not _telegraphs.has(id):
		return
	var zone_name := str(_telegraphs[id]["data"]["zone"])
	var source: Variant = _telegraphs[id]["source"]
	var from := int(_telegraphs[id]["data"]["from_tick"])
	var kind := str(_telegraphs[id]["data"]["kind"])
	_telegraphs.erase(id)
	telegraph_ended.emit(id, landed)
	telegraph_ended_in.emit(zone_name, id, landed)
	if is_instance_valid(source) and _steady.has(source) and from >= int(_steady[source]["from"]):
		_steady_end(source, "his %s %s" % [kind, "landed" if landed else "given up"])  # 843.


## The cells telegraph [param id] shows, as sent (decision 602); none
## once it has ended.
func told_cells(id: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if _telegraphs.has(id):
		for cell: Array in _telegraphs[id]["data"]["cells"]:
			out.append(Vector2i(int(cell[0]), int(cell[1])))
	return out


## The telegraphs showing now, by id: their data as sent (decision 602).
func telegraphs() -> Dictionary:
	var out := {}
	for id: int in _telegraphs:
		out[id] = _telegraphs[id]["data"]
	return out


## [param shape]'s cells on this ground (decision 602): Telegraph.cells, less
## any cell that is not floor (walkable or water) or that a wall or a closed
## door stands between it and the shape's origin (as sight is stopped:
## _sight_crosses_edge); a line ends at the first such cell. Both the drawing
## and the blow read it.
func telegraph_cells(shape: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var origin := Telegraph.origin_of(shape) if Telegraph.valid(shape) else Vector2i.ZERO
	for cell in Telegraph.cells(shape):
		if cell == origin or (is_walkable(cell) or is_water(cell)) and _clear_between(origin, cell):
			out.append(cell)
		elif str(shape["kind"]) == "line":
			break
	return out


## Whether nothing stops sight cell by cell from [param from] to
## [param to] (a straight line, Bresenham's), every cell between floor.
func _clear_between(from: Vector2i, to: Vector2i) -> bool:
	var span: Vector2i = (to - from).abs()
	var s := Vector2i(1 if from.x < to.x else -1, 1 if from.y < to.y else -1)
	var err: int = span.x - span.y
	var at := from
	while at != to:
		var e2: int = 2 * err
		var step := Vector2i.ZERO
		if e2 > -span.y:
			err -= span.y
			step.x = s.x
		if e2 < span.x:
			err += span.x
			step.y = s.y
		if _sight_crosses_edge(at, step):
			return false
		at += step
		if at != to and not (is_walkable(at) or is_water(at)):
			return false
	return true


## A boss's move under way (decision 603): entity -> {move: "spin" | "throw"
## | "charge", telegraph: id, lands: tick, ...}.
var _boss_moves: Dictionary[GridEntity, Dictionary] = {}
## A boss's thrown weapon (decision 603): entity -> {uid, cell, disarmed}.
var _axes: Dictionary[GridEntity, Dictionary] = {}


## [param by] winds up its spin (decision 603; the draugr's, Jeff's
## "telegraphed wind up spin that he stands still, winds up for 1.5
## seconds"): it stands, a cone telegraph round it (moves.spin: length,
## half_angle either side of its facing: 180, a whole disc, 603 amended
## (7)), and windup ticks on
## every body in the cone's cells takes damage_scale times its blow, its
## guard broken, pushed outward by its weapon (apply_blow at
## swing_impulse) and knocked down; then it is spent: its stamina at
## leaves (a percentage), winded. A stun or a knockdown before then gives it
## up. Needs stamina at least needs, not winded; disarmed, the sweep is its
## fists' (fists_length). False, nothing begun, if it cannot.
func try_spin(by: GridEntity) -> bool:
	var move: Dictionary = moves["spin"]
	if not _boss_can_begin(by) or by.stamina < int(move["needs"]):
		return false
	var shape := _spin_shape(by)
	var id := telegraph(by, "spin", shape, int(move["windup"]), bool(move.get("flank", false)))
	_boss_moves[by] = {"move": "spin", "telegraph": id, "lands": tick + int(move["windup"]), "shape": shape, "from": by.tile}
	by._world_winding(by.facing, int(move["windup"]))
	by._world_note_exertion(tick)
	_log("spin: %s winds up, %d ticks" % [by.name, int(move["windup"])])
	return true


## The bodies [param by]'s spin would strike now (decision 603): any body in
## its cone's cells, whoever it is.
func spin_targets(by: GridEntity) -> Array[GridEntity]:
	return _bodies_in(by, telegraph_cells(_spin_shape(by)))


func _spin_shape(by: GridEntity) -> Dictionary:
	var move: Dictionary = moves["spin"]
	var facing := Vector2(by.facing) if by.facing != Vector2i.ZERO else Vector2(1, 0)
	var length := float(move["fists_length"]) if _axe_slot(by) < 0 else float(move["length"])
	return Telegraph.cone(by.tile, facing, length, float(move["half_angle"]))


## [param by] winds up the overhead throw of its two-handed weapon at
## [param at] (decision 603; Jeff's "he winds up and throws it, you can tell
## the direction ... by a longer narrow cone"): a line telegraph from it
## toward [param at], fixed now (moves.throw: length, width); windup ticks
## on, the weapon flies down it: the first body on the line takes
## damage_scale times its blow and is launched; the weapon lies in the cell
## before that body, else at the line's end. Costs cost. False, nothing
## begun, if it cannot (winded, short of stamina, nothing two-handed in
## hand, no line).
func try_axe_throw(by: GridEntity, at: Vector2i) -> bool:
	var move: Dictionary = moves["throw"]
	if not _boss_can_begin(by) or by.stamina < int(move["cost"]) or _axe_slot(by) < 0 or at == by.tile:
		return false
	var shape := _throw_shape(by, at)
	if telegraph_cells(shape).is_empty():
		return false
	by.stamina = maxi(0, by.stamina - int(move["cost"]))
	by._world_set_facing(Vector2i(signi(at.x - by.tile.x), signi(at.y - by.tile.y)))
	var id := telegraph(by, "throw", shape, int(move["windup"]), bool(move.get("flank", false)))
	_boss_moves[by] = {"move": "throw", "telegraph": id, "lands": tick + int(move["windup"]), "shape": shape, "from": by.tile}
	by._world_winding(by.facing, int(move["windup"]))
	by._world_note_exertion(tick)
	_log("throw: %s winds up at %s" % [by.name, at])
	return true


func _throw_shape(by: GridEntity, at: Vector2i) -> Dictionary:
	var move: Dictionary = moves["throw"]
	return Telegraph.line(by.tile, Vector2(at - by.tile).normalized(), float(move["length"]), int(move["width"]))


## The first body on [param by]'s throw toward [param at] (decision 603),
## or null.
func axe_line_hit(by: GridEntity, at: Vector2i) -> GridEntity:
	if at == by.tile:
		return null
	for cell in telegraph_cells(_throw_shape(by, at)):
		for body in bodies_struck_at(cell):
			if body != by and body.spawned:
				return body
	return null


## [param by] charges to its thrown weapon to take it up (decision 603;
## Jeff's "after he throws the axe he uses charges to the axe to pick it
## up, if you are able to interrupt the charge he is disarmed"): a line
## telegraph to the weapon's cell for moves.charge's roar ticks, then a rush
## along it (physics' rush, decision 604, when it is in; else a cell a tick
## here). Reaching the cell with the weapon there, it takes it up; stopped
## short (a blow, a body, a brace, a wall, a stun) or the weapon gone from
## its cell, it is disarmed (is_disarmed). False, nothing begun, if it
## cannot (no weapon lying, disarmed).
func try_axe_charge(by: GridEntity) -> bool:
	var axe: Dictionary = _axes.get(by, {})
	if axe.is_empty() or bool(axe.get("disarmed", false)) or not _boss_can_begin(by, true):
		return false
	var cell: Vector2i = axe["cell"]
	_steady_end(by, "his charge to his axe")  # 843 (dungeon's): the charge itself ends it.
	if cell == by.tile:
		_take_axe(by)
		return true
	var move: Dictionary = moves["charge"]
	var shape := Telegraph.line(by.tile, Vector2(cell - by.tile).normalized(), Vector2(cell - by.tile).length())
	var id := telegraph(by, "charge", shape, int(move["roar"]), bool(move.get("flank", false)))
	_boss_moves[by] = {"move": "charge", "telegraph": id, "lands": tick + int(move["roar"]), "to": cell, "steps": 0,
		"rushing": false}
	by._world_note_exertion(tick)
	_log("charge: %s roars, toward its weapon at %s" % [by.name, cell])
	return true


## Where [param by]'s weapon is (decision 603): {where: "hand" (two-handed,
## in its hands), "ground" (thrown, lying at cell), "gone" (taken from where
## it lay, or never had), cell, uid}.
func axe_state(by: GridEntity) -> Dictionary:
	var slot := _axe_slot(by)
	if slot >= 0:
		return {"where": "hand", "cell": by.tile, "uid": slot_uid(by, slot)}
	var axe: Dictionary = _axes.get(by, {})
	if axe.is_empty():
		return {"where": "gone", "cell": NO_CELL, "uid": 0}
	var cell: Vector2i = axe["cell"]
	var there := ground_uids(cell).has(int(axe["uid"]))
	return {"where": "ground" if there else "gone", "cell": cell, "uid": int(axe["uid"])}


## Whether [param by]'s charge to its weapon was stopped (decision 603): it
## fights without it till it walks back to it (603 amended:
## _tend_disarmed).
func is_disarmed(by: GridEntity) -> bool:
	return bool(_axes.get(by, {}).get("disarmed", false))


## Whether [param uid] is a boss's thrown weapon, bound to it while it lies
## (603 amended; Jeff: "player can't pick up the axe mid fight, its
## magically bound to him, only fulfilling the pact lets you take the
## axe"): only he takes it up (_take_axe); nobody picks it up, arms with
## it or banks it. Free once he is gone (_forget_jobs: killed, it lies as
## loot); taken back to his hands when his fight ends (recall_axe).
func axe_bound(uid: int) -> bool:
	for by: GridEntity in _axes:
		if int(_axes[by]["uid"]) == uid:
			return true
	return false


## [param by]'s thrown weapon back in its hands from wherever it lies (603
## amended: his fight over, won or lost, the bound axe goes home with him;
## the pact's prize is his row's "yields"). Nothing when none lies.
func recall_axe(by: GridEntity) -> void:
	if not _axes.has(by):
		return
	_boss_moves.erase(by)
	var axe: Dictionary = _axes[by]
	var cell: Vector2i = axe["cell"]
	var index := ground_uids(cell).find(int(axe["uid"]))
	if index < 0 or _axe_slot(by) >= 0:
		_axes.erase(by)
		return
	var uid := take_from_ground(cell, index)
	if uid != 0:
		_hand_set(by, Items.RIGHT_HAND, uid)
	_axes.erase(by)
	_log("axe: %s's weapon comes back to it" % by.name)


## [param by]'s move under way given up at once, nothing of it landing
## (603 amended (3); Jeff's fight: the draugr's spin swept after he yielded):
## a spin's or a throw's telegraph ended unlanded and its wind-up shown over;
## a charge stopped as a body in its way stops it (its rush ended,
## _charge_over "stopped"); any other telegraph of his ended unlanded too.
## His mind calls it as he yields or goes to rest. Nothing when none is under way.
func drop_boss_move(by: GridEntity) -> void:
	if not Net.is_authority():
		return
	if _boss_moves.has(by):
		var job: Dictionary = _boss_moves[by]
		if str(job["move"]) == "charge":
			_end_rush(by, "stopped")  # Under way: _on_rush_ended ends the charge.
			if _boss_moves.has(by):
				_charge_over(by, job, "stopped")  # Still roaring: no rush yet.
		else:
			_boss_moves.erase(by)
			end_telegraph(int(job["telegraph"]), false)
			if is_instance_valid(by):
				by._world_winding(by.facing, 0)
			_log("%s: %s gives it up (dropped)" % [job["move"], by.name])
	for id: int in _telegraphs.keys():
		if _telegraphs.has(id) and _telegraphs[id]["source"] == by:
			end_telegraph(id, false)


## Each tick, each bow held at or past full draw (decision 669; Jeff:
## "holding at max nock .. starts draining stamina"): its verb's drain off
## the holder's stamina, an exertion (so none comes back while held); at 0
## the arms give out: the bow is let down, the arrow kept, nothing loosed
## (draw_given_up; winded, 597, follows from the 0). Only for those who pay
## for their swings; another zone's on its own tick.
## Each loose let go in the nock and held (decision 928, hold_from): loosed the tick
## its draw counts, at that tick's step and cone, with the angle it was sent with;
## dropped if the draw ended first (struck, the bow gone; a let-down no longer: the
## shot was let go). A flat draw asked meanwhile or in loose_recover (draw_queued:
## Shift kept down) begins once the shot has flown and the wait is past.
## A lob let go before its first step is held the same way (677 amended (4), lob_held), and
## the other kind's tap asked inside a held shot waits whole (shot_queued): drawn once the
## held shot has gone and the string hand is back, held at the angle or cell it was let go
## at if its release is in; dropped with nothing loosed if the draw ends first (struck,
## _stun_for; the bow or the arrows gone, death).
func _tend_held_looses() -> void:
	for entity in _entities:
		if not entity.shot_queued.is_empty():
			if not _alive(entity) or off_hand(entity) != "draw":
				entity.shot_queued = {}
			elif is_nan(entity.loose_held) and entity.lob_held == NO_CELL and entity.raised == "" and tick >= entity.bow_ready_tick:
				var queued: Dictionary = entity.shot_queued
				entity.shot_queued = {}
				var lob := bool(queued["lob"])
				if try_stance(entity, "draw", lob) and bool(queued["let"]):
					if lob:
						entity.lob_held = queued["cell"]
					else:
						entity.loose_held = float(queued["angle"])
		if entity.draw_queued and is_nan(entity.loose_held) and entity.lob_held == NO_CELL and entity.shot_queued.is_empty():
			if not _alive(entity) or entity.raised != "":
				entity.draw_queued = false
			elif tick >= entity.bow_ready_tick:
				entity.draw_queued = false
				try_stance(entity, "draw")  # 928: Shift kept down through the shot, the next draw begins.
		if entity.lob_held != NO_CELL:
			if entity.raised != "draw" or not entity.lobbing or not _alive(entity) or off_hand(entity) != "draw":
				entity.lob_held = NO_CELL
				entity.draw_queued = false
			elif draw_step(entity) >= 0:
				var cell := entity.lob_held
				entity.lob_held = NO_CELL
				try_lob(entity, cell)
			continue
		if is_nan(entity.loose_held):
			continue
		if entity.raised != "draw" or entity.lobbing or not _alive(entity):
			entity.loose_held = NAN
			entity.draw_queued = false
			continue
		if draw_step(entity) >= 0:
			var angle := entity.loose_held
			entity.loose_held = NAN
			try_loose(entity, angle)


## A release of [param lob]'s kind given to the tap waiting for it (677 amended (4)): its
## angle or cell kept, the tap committed, true; false when no tap of that kind waits unreleased.
func _let_queued(by: GridEntity, lob: bool, angle: float, cell: Vector2i) -> bool:
	if by.shot_queued.is_empty() or bool(by.shot_queued["lob"]) != lob or bool(by.shot_queued["let"]):
		return false
	by.shot_queued["let"] = true
	by.shot_queued["angle"] = angle
	by.shot_queued["cell"] = cell
	return true


func _tend_draws() -> void:
	for entity in _entities:
		if entity.raised != "draw" or entity.max_stamina <= 0 or not entity.pays_swings or not _alive(entity):
			continue
		var verb := Items.verb_of(drawn_with(entity))
		if verb.is_empty() or int(verb.get("drain", 0)) <= 0 or draw_step(entity) < int(verb.get("drain_from", verb.get("full", 0))):  # 928: from the aimed step.
			continue
		entity.stamina = maxi(0, entity.stamina - _carried(int(verb["drain"]) * draw_drain_load(entity), tick))  # The load drains it faster (676).
		entity._world_note_exertion(tick)
		if entity.stamina == 0:
			entity.raised = ""
			_log("draw: %s's arms give out; the bow let down" % entity.name)
			draw_given_up.emit(entity)


## The multiple a held draw's drain runs at from the load (decision 676;
## Jeff: "mass that drains stamina from archery a little faster"): the
## arms' share past load_free, and DRAIN_BODY_SHARE of the body's, by
## load_k; 1 for a bow and arrows alone.
func draw_drain_load(entity: GridEntity) -> float:
	var capacity := load_capacity(entity)
	var arms := maxf(0.0, entity.load_arms / (capacity * ARMS_SHARE) - load_free)
	var body := maxf(0.0, entity.load_body / capacity - load_free)
	return 1.0 + load_k * (arms + DRAIN_BODY_SHARE * body)


## [param rate] (a fraction a tick, or more) as whole units on [param n]'s
## count: a rate of 1.6 gives 1, 2, 2, 1, 2..., summing to the rate over
## the ticks, with no state kept.
static func _carried(rate: float, n: int) -> int:
	return floori(rate * (n + 1)) - floori(rate * n)


## Whether [param by] is in the middle of something (decision 603): a move
## winding up, a charge under way, a heavy wind-up (392), stunned or lying.
func boss_busy(by: GridEntity) -> bool:
	return _boss_moves.has(by) or not by.wind_up.is_empty() or is_stunned(by) or is_down(by)


## Whether [param by] may begin a move now: alive, not mid-move, stunned,
## lying, or winded ([param winded_ok]: the charge, which costs nothing).
func _boss_can_begin(by: GridEntity, winded_ok := false) -> bool:
	if not Net.is_authority() or not _alive(by) or _boss_moves.has(by) or not by.wind_up.is_empty():
		return false
	if is_stunned(by) or is_down(by) or (by.winded and not winded_ok):
		return false
	return tick >= by.next_move_tick


## The hand [param by]'s two-handed weapon is in, -1 for none.
func _axe_slot(by: GridEntity) -> int:
	if not holds_in_hands(by):
		return -1
	for slot in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		var id := by.slots[slot]
		if not id.is_empty() and int(Items.def(id).get("hands", 1)) == 2:
			return slot
	return -1


## The bodies standing on [param cells], [param by] not among them.
func _bodies_in(by: GridEntity, cells: Array[Vector2i]) -> Array[GridEntity]:
	var out: Array[GridEntity] = []
	for cell in cells:
		for body in bodies_struck_at(cell):
			if body != by and _alive(body) and body not in out:
				out.append(body)
	return out


## Who a tell's landing on [param cells] strikes (decision 810): every body
## whose centre's cell is in them (_bodies_in; 699's struck_cell), save one
## tell_spares: the cells drawn are the cells read, and lag is judged in the
## player's favour.
func tell_struck(by: GridEntity, cells: Array[Vector2i]) -> Array[GridEntity]:
	var out: Array[GridEntity] = []
	for body in _bodies_in(by, cells):
		if not tell_spares(body, cells):
			out.append(body)
	return out


## Whether a tell landing on [param cells] spares [param body] (decision
## 810): a free body whose commands the server holds and has not yet walked
## (its own screen already shows them walked) end, walked, with its centre's
## cell out of them. Where they end, not where they pass: a step out and one
## back in is struck.
func tell_spares(body: GridEntity, cells: Array[Vector2i]) -> bool:
	return Vector2i(free_projected(body).round()) not in cells


## Where [param body]'s centre will be once its waiting commands are walked
## (decision 810): at most FREE_BANK_TICKS of them, in order, projected
## without effects (_free_glide); its centre now if it holds none, is held
## (free_held), or is no free body.
func free_projected(body: GridEntity) -> Vector2:
	var at := body_centre(body)
	if not Net.is_authority() or not body is Player or not free_body(body) or free_held(body):
		return at
	var player := body as Player
	var pos := player.free_pos
	var held := player.tile
	var left := FREE_BANK_TICKS
	for command: Dictionary in player.free_inputs:
		if left <= 0.001:
			break
		var ticks := minf(float(command["ticks"]), left)
		var glided: Array = _free_glide(player, pos, command["intent"], ticks, false, held)
		pos = glided[0]
		held = glided[2]
		left -= ticks
	return at + (pos - player.free_pos)


## The cell a blow finds [param body] in (enemy-ai's free-walk audit): a
## body on the grid's own; a free body's the cell under its centre, held or
## not (699, combat's side: a telegraph by the centre's cell, so a body seen
## out of the red is spared and one seen in it struck).
func struck_cell(body: GridEntity) -> Vector2i:
	if not free_body(body):
		return body.tile
	return struck_cell_at(body_centre(body))


## struck_cell's rule for a free body whose centre stands at [param at]: the
## cell under it, no hysteresis (699 amended (5): the chase's hold judges
## "outside the red" by this, the strike's own rule, not free_cell's).
static func struck_cell_at(at: Vector2) -> Vector2i:
	return Vector2i(at.round())


## Who a blow at [param cell] strikes (struck_cell): its holder unless that
## is a free body gone from it, and any free body whose centre has strayed
## into it; [] for nobody.
func bodies_struck_at(cell: Vector2i) -> Array[GridEntity]:
	var out: Array[GridEntity] = []
	var holder: GridEntity = _occupancy.get(cell)
	if holder != null and struck_cell(holder) == cell:
		out.append(holder)
	for each in sought():
		if each != holder and each.tile != cell and free_body(each) and struck_cell(each) == cell:
			out.append(each)
	return out


## Each tick, each move under way (decision 603): given up if its maker was
## stunned, knocked down or moved off its cell while winding up; struck when
## due; a charge tended.
func _tend_boss_moves() -> void:
	for by: GridEntity in _boss_moves.keys():
		if not _alive(by):
			_boss_moves.erase(by)
			continue
		if by.zone != zone.name:
			continue  # Another zone's: its own step tends it, on its own tick.
		var job: Dictionary = _boss_moves[by]
		if str(job["move"]) == "charge":
			_tend_charge(by, job)
			continue
		if is_stunned(by) or is_down(by) or by.tile != job["from"]:
			_boss_moves.erase(by)
			end_telegraph(int(job["telegraph"]), false)
			by._world_winding(by.facing, 0)
			_log("%s: %s gives it up" % [job["move"], by.name])
			continue
		if tick < int(job["lands"]):
			continue
		_boss_moves.erase(by)
		end_telegraph(int(job["telegraph"]), true)
		if str(job["move"]) == "spin":
			_spin_lands(by, job["shape"])
		else:
			_throw_lands(by, job["shape"])
	_tend_disarmed()


## A disarmed boss come back to its weapon (603 amended: "fists until he
## reaches the axe"): standing on its cell or beside it (in reach), not mid
## anything, it takes it up and is armed again. Its mind walks it there.
func _tend_disarmed() -> void:
	for by: GridEntity in _axes.keys():
		if not bool(_axes[by].get("disarmed", false)) or not _alive(by) or boss_busy(by) or by.zone != zone.name:
			continue  # (Another zone's: its own step, its own ground.)
		var cell: Vector2i = _axes[by]["cell"]
		if by.tile == cell or distance(by.tile, cell) == 1 and can_melee(by.tile, cell):
			_take_axe(by)


## The push [param by]'s spin throws with, as it stands (decision 603; 603
## amended (4)): its blow's push and its two-handed weapon's weight swung
## (swing_impulse, physics' 605), times impulse_scale. Disarmed, its blow's
## push alone.
func _spin_impulse(by: GridEntity) -> float:
	var move: Dictionary = moves["spin"]
	var slot := _axe_slot(by)
	var id := by.slots[slot] if slot >= 0 else ""
	var impulse := blow_impulse(by, blow_verb(by)) + (Items.weight_of(id) if not id.is_empty() else 0.0) * float(move["weight_impulse"])
	if has_method("swing_impulse") and not id.is_empty():
		impulse = float(call("swing_impulse", by, id))  # Physics' (605), when it is in.
	return impulse * float(move.get("impulse_scale", 1.0))  # Jeff's knob: 0.84, his B (603 amended (9)); a wall's impact grows faster than it.


## The mass a wall's cost is judged on (decision 906): a rested, unarmoured
## player's.
const WALL_COST_MASS := 80.0
## The wall's extra harm at which a foe throws into walls (906).
const WALL_COST_AT := 5


## Whether [param body]'s told moves throw a player into a wall hard enough
## that the wall costs more than a scratch (decision 906; companions' 891
## amended (1) reads it, so her flank lines never send her player's back to
## a wall against such a foe): any of its told_impulses whose wall_cost is
## WALL_COST_AT or more. Today the draugr (his spin, told 10; 9 at a rested
## bare player's back since Jeff's B, 603 amended (9)),
## the great bear (swipe and charge 9, slam 5) and the boar king (charge 9);
## not the hill cat (pounce 2), the old wolf (drag 2), nor any plain blow
## (under knockback_min_force: no push, so a wall costs nothing). Read from
## the moves' numbers, never names: a new beast's decide. As it stands: a
## disarmed draugr's spin is his fists' and throws no one, till he has his
## axe again. Server only, no state.
func throws_into_walls(body: GridEntity) -> bool:
	for impulse in told_impulses(body):
		if wall_cost(impulse) >= WALL_COST_AT:
			return true
	return false


## The pushes [param body]'s told moves throw with (decision 906): every
## move constant of its class and those above it holding an "impulse" or a
## "drag" (the beasts' SWIPE, SLAM, CHARGE, POUNCE, SPRING), and the moves
## World tells for it (its world_moves: the spin's _spin_impulse, the axe
## throw's weight x speed).
func told_impulses(body: GridEntity) -> Array[float]:
	var out: Array[float] = []
	if not is_instance_valid(body):
		return out
	var script: Script = body.get_script()
	while script != null:
		var consts := script.get_script_constant_map()
		for key: String in consts:
			var move: Variant = consts[key]
			if not move is Dictionary:
				continue
			for field: String in ["impulse", "drag"]:
				var value: Variant = (move as Dictionary).get(field)
				if value is float or value is int:
					out.append(float(value))
		script = script.get_base_script()
	if body.has_method("world_moves"):
		var named: Array = body.call("world_moves")
		var slot := _axe_slot(body)
		if "spin" in named and slot >= 0:
			out.append(_spin_impulse(body))
		if "throw" in named and slot >= 0:
			out.append(Items.weight_of(body.slots[slot]) * float(moves["throw"]["speed"]))
	return out


## The extra harm a wall at the back of a WALL_COST_MASS body takes from a
## push of [param impulse] met at once (decision 906): its speed's energy at
## impact_per_energy, as _push's wall meets it.
func wall_cost(impulse: float) -> int:
	var speed := impulse / WALL_COST_MASS
	return roundi(impact_per_energy * 0.5 * WALL_COST_MASS * speed * speed)


## The spin's sweep (decision 603): every body in its cells struck (a
## raised shield facing him takes it whole: told_guard, 340 amended (3), (4)),
## pushed outward and knocked down; then its maker spent.
func _spin_lands(by: GridEntity, shape: Dictionary) -> void:
	var move: Dictionary = moves["spin"]
	var impulse := _spin_impulse(by)
	var struck := 0
	for body in tell_struck(by, telegraph_cells(shape)):  # Decision 810.
		if not can_target(by, body):
			continue
		var amount := told_guard(body, by, maxi(1, roundi(by.attack_damage * float(move["damage_scale"]))))  # 340 amended (3).
		if amount > 0:
			damage(body, amount, by, &"attack")
		if _alive(body):
			apply_blow(by, body, {"impulse": impulse, "direction": Vector2(body.tile - by.tile), "no_floor": true})  # It throws (603 amended (4)).
		if _alive(body):
			knock_down(body, by, int(move["down_ticks"]))
		struck += 1
	by.stamina = mini(by.stamina, roundi(by.max_stamina * float(move["leaves"]) / 100.0))
	by.winded = by.max_stamina > 0
	by._world_note_exertion(tick)
	by._world_swung(by.facing)
	entity_swung.emit(by, by.facing)
	noise(by.tile, Senses.NOISE_FIGHT, &"fight", by)
	_log("spin: %s sweeps, %d struck; spent at %d" % [by.name, struck, by.stamina])


## The throw's flight (decision 603): down the line's cells, the first body
## struck and launched (physics' launch, 598, when it is in), the weapon
## lying in the cell before it or at the line's end.
func _throw_lands(by: GridEntity, shape: Dictionary) -> void:
	var move: Dictionary = moves["throw"]
	var slot := _axe_slot(by)
	if slot < 0:
		return
	if has_method("hurl"):
		_hurl_lands(by, slot, shape)  # Physics' (606), when it is in.
		return
	var hit: GridEntity = null
	var rest := by.tile
	var cells := telegraph_cells(shape)
	for cell in cells:
		for body in bodies_struck_at(cell):
			if body != by and _alive(body) and not tell_spares(body, cells):  # Decision 810.
				hit = body
				break
		if hit != null:
			break
		rest = cell
	var weight := Items.weight_of(by.slots[slot])
	var uid := slot_uid(by, slot)
	if uid == 0:
		return
	_hand_set(by, slot, 0)
	var lay := put_on_ground(uid, rest, by.tile)
	_axes[by] = {"uid": uid, "cell": lay if lay != NO_CELL else rest, "disarmed": false}
	by._world_shot(Vector2(rest if hit == null else hit.tile), &"ground" if hit == null else &"body")  # 583's shot: a point and what stopped it.
	noise(by.tile, Senses.NOISE_FIGHT, &"fight", by)
	if hit != null and can_target(by, hit):
		var harm := told_guard(hit, by, maxi(1, roundi(by.attack_damage * float(move["damage_scale"]))), Vector2(Telegraph.facing_of(shape)))  # 340 amended (3).
		if harm > 0:
			damage(hit, harm, by, &"attack")
		if _alive(hit):
			var impulse := weight * float(move["speed"])
			if has_method("launch"):
				call("launch", by, hit, Vector2(hit.tile - by.tile), impulse)
			else:
				apply_blow(by, hit, {"impulse": impulse, "direction": Vector2(hit.tile - by.tile)})
	_log("throw: %s throws, %s; it lies at %s" % [by.name, hit.name if hit != null else "nothing hit", _axes[by]["cell"]])


## The throw by physics' hurl (606): it flies the weapon down the line and
## launches the first body; the damage is this side's, the weapon lies where
## hurl says.
func _hurl_lands(by: GridEntity, slot: int, shape: Dictionary) -> void:
	var move: Dictionary = moves["throw"]
	var uid := slot_uid(by, slot)
	var result: Dictionary = call("hurl", by, slot, Telegraph.facing_of(shape), int(float(move["length"])), float(move["speed"]))
	var hit: Variant = result.get("hit")
	if hit is GridEntity and _alive(hit) and can_target(by, hit):
		# 340 amended (3): the guard as it stood before hurl's launch staggered it.
		var harm := told_guard(hit, by, maxi(1, roundi(by.attack_damage * float(move["damage_scale"]))), Vector2(Telegraph.facing_of(shape)),
				int(result.get("stunned_until", -1)))
		if harm > 0:
			damage(hit, harm, by, &"attack")
	var landed: Variant = result.get("landed")
	if landed is Vector2i and uid != 0:
		_axes[by] = {"uid": uid, "cell": landed, "disarmed": false}
	noise(by.tile, Senses.NOISE_FIGHT, &"fight", by)
	_log("throw: %s hurls, %s; it lies at %s" % [by.name, (hit as GridEntity).name if hit is GridEntity else "nothing hit", landed])


## A charge under way (decision 603): the roar, then the rush; physics'
## (604) tells its end by rush_ended, else a cell a tick here: a refused
## step ends it ("body", "wall"), as a stun does.
func _tend_charge(by: GridEntity, job: Dictionary) -> void:
	if bool(job["rushing"]):
		return  # Physics' rush is under way; _on_rush_ended ends it.
	if is_stunned(by) or is_down(by):
		_charge_over(by, job, "stunned")
		return
	if tick < int(job["lands"]):
		return
	job["ran"] = true  # Its told line stays down till the charge is over (810 amended (2)): _charge_over ends it, landed.
	var to: Vector2i = job["to"]
	if axe_state(by)["where"] != "ground":
		_charge_over(by, job, "gone")
		return
	if by.tile == to:
		_charge_over(by, job, "arrived")
		return
	if has_method("rush"):
		if not has_signal("rush_ended") or not is_connected("rush_ended", _on_rush_ended):
			connect("rush_ended", _on_rush_ended)
		job["rushing"] = bool(call("rush", by, Vector2(to - by.tile), distance(by.tile, to), {"through": true, "to": to, "told": true}))
		if not job["rushing"]:
			_charge_over(by, job, "wall")
		return
	var step := (to - by.tile).clamp(Vector2i(-1, -1), Vector2i(1, 1))
	by.next_move_tick = 0
	if int(job["steps"]) >= int(moves["charge"]["cells"]) or not try_move(by, step):
		_charge_over(by, job, "body" if _occupancy.has(by.tile + step) else "wall")
		return
	job["steps"] = int(job["steps"]) + 1
	if by.tile == to:
		_charge_over(by, job, "arrived")


## Physics' rush over (604): a charge's end, by its reason.
func _on_rush_ended(entity: GridEntity, reason: String, _at: Variant = null, _result: Variant = null) -> void:
	if _boss_moves.has(entity) and str(_boss_moves[entity]["move"]) == "charge":
		_charge_over(entity, _boss_moves[entity], reason)


## A charge over (decision 603): [param reason] "arrived", it takes its
## weapon up if it still lies there; anything else, disarmed.
func _charge_over(by: GridEntity, job: Dictionary, reason: String) -> void:
	_boss_moves.erase(by)
	if _telegraphs.has(int(job["telegraph"])):
		end_telegraph(int(job["telegraph"]), bool(job.get("ran", false)))
	if reason == "arrived" and by.tile == job["to"] and axe_state(by)["where"] == "ground":
		_take_axe(by)
		return
	if _axes.has(by):
		_axes[by]["disarmed"] = true
	_log("charge: %s stopped (%s): disarmed" % [by.name, reason])


## [param by] takes its weapon up from its cell into its hands.
func _take_axe(by: GridEntity) -> void:
	var axe: Dictionary = _axes.get(by, {})
	if axe.is_empty():
		return
	var cell: Vector2i = axe["cell"]
	var index := ground_uids(cell).find(int(axe["uid"]))
	if index < 0:
		return
	var uid := take_from_ground(cell, index)
	if uid != 0:
		_hand_set(by, Items.RIGHT_HAND, uid)
		_axes.erase(by)
		_log("charge: %s takes its weapon up" % by.name)


## [param by]'s hand [param slot] holds [param uid] (0: emptied), by
## set_slots, as a monster's hands are filled (a monster takes nothing
## through try_transfer's rules).
func _hand_set(by: GridEntity, slot: int, uid: int) -> void:
	var contents := by.slots.duplicate()
	var uids := Array(by.slot_items)
	uids.resize(contents.size())
	contents[slot] = items.id_of(uid) if uid != 0 else ""
	uids[slot] = uid
	set_slots(by, contents, uids)


## Who last pushed each crate or cart, by entity, for the stockpile's
## ledger when it is unloaded there.
var _pushed_by: Dictionary[GridEntity, String] = {}


func _on_pushed_for_stockpile(entity: GridEntity, by: GridEntity, _direction: Vector2i, _tiles: int, _impact: int,
		_stopped_by: String) -> void:
	if entity is Cargo and is_instance_valid(by):
		_pushed_by[entity] = _label_of(by)


## A crate or cart (Cargo) moved onto [param to]: if that is stockpile
## ground the town holds, what it carries is banked once the move is done.
func _on_moved_for_stockpile(entity: GridEntity, _from: Vector2i, to: Vector2i) -> void:
	if not Net.is_authority() or stockpile == null or not entity is Cargo:
		return
	var area := entity.zone if not entity.zone.is_empty() else zone.name
	if not Stockpile.place_at(holdings, area, to).is_empty():
		_bank_cargo.call_deferred(entity)


## Banks everything [param cargo] carries, if it still stands on stockpile
## ground the town holds; the crate or cart stays, empty, for the town to
## send out again. A thing whose yield the stockpile has no count for is
## put down beside it instead.
func _bank_cargo(cargo: GridEntity) -> void:
	if not is_instance_valid(cargo) or not cargo.spawned or stockpile == null:
		return
	var area := cargo.zone if not cargo.zone.is_empty() else zone.name
	var place := Stockpile.place_at(holdings, area, cargo.tile)
	var there: Zone = zones.get(area, zone if zone.name == area else null)
	if place.is_empty() or there == null:
		return
	var was := enter(there)
	var label := _label_of(cargo)
	var who: String = _pushed_by.get(cargo, "")
	_pushed_by.erase(cargo)
	for uid in empty_container(cargo):
		var yields := Items.yield_of(items.id_of(uid))
		if yields.keys().any(func(what: Variant) -> bool: return str(what) not in Stockpile.RESOURCES):
			put_on_ground(uid, cargo.tile)
			continue
		_bank_thing(place, uid, who, label, area, cargo.tile)
	_log("cargo: %s unloaded into %s at %s" % [cargo.name, place, cargo.tile])
	enter(was)


## Something landed on (or left) [param cell] of [param zone_name]: if it
## lies on stockpile ground the town holds, it is banked once the change is
## done (deferred: taking it off now would change the ground again while
## the others handling this change are still at it).
func _on_ground_for_stockpile(zone_name: String, cell: Vector2i, _thrown_from: Vector2i) -> void:
	if not Net.is_authority() or stockpile == null or Stockpile.place_at(holdings, zone_name, cell).is_empty():
		return
	_bank_ground.call_deferred(zone_name, cell)


## What lies on [param cell] of [param zone_name] changed: the meat lying
## there, for keep the balance (decision 761), with who put each down.
func _on_ground_for_balance(zone_name: String, cell: Vector2i, _thrown_from: Vector2i) -> void:
	if balance == null or not Net.is_authority() or not balance.governs(zone_name):
		return
	var there: Zone = zones.get(zone_name, zone if zone.name == zone_name else null)
	if there == null:
		return
	var uids: PackedInt32Array = there.ground.get(cell, PackedInt32Array())
	var by := {}
	for uid in uids:
		by[uid] = _put_down_by.get(uid, "")
	balance.cell_changed(zone_name, cell, uids, by)


## Banks everything on [param cell] of [param zone_name], if it still lies
## on stockpile ground the town holds; a resource item as its yield, gear
## as itself, taken off the ground as it goes in.
func _bank_ground(zone_name: String, cell: Vector2i) -> void:
	var there: Zone = zones.get(zone_name, zone if zone.name == zone_name else null)
	if there == null or stockpile == null:
		return
	var place := Stockpile.place_at(holdings, zone_name, cell)
	if place.is_empty():
		return
	var was := enter(there)
	var uids := ground_uids(cell)
	for index in range(uids.size() - 1, -1, -1):
		var uid := uids[index]
		if axe_bound(uid):
			continue  # A boss's, while it lies (603 amended).
		var yields := Items.yield_of(items.id_of(uid))
		if yields.keys().any(func(what: Variant) -> bool: return str(what) not in Stockpile.RESOURCES):
			continue  # A yield the stockpile has no count for: it stays where it is.
		var who: String = _put_down_by.get(uid, "")
		take_from_ground(cell, index)
		_bank_thing(place, uid, who, "the ground at %d,%d" % [cell.x, cell.y], zone_name, cell)
		_log("ground: %s banked at %s from %s" % [items.id_of(uid) if items.has(uid) else "a resource", place, cell])
	enter(was)


## The things lying on [param cell] of the zone World is in: their ids,
## the top (the last put down) last. A client has no Zone.ground (the
## server keeps the things): it reads the cell's replicated GroundPile, so
## its hover says "F  pick up" over a deer's remains as over anything.
func ground_at(cell: Vector2i) -> PackedStringArray:
	if not Net.is_authority():
		var pile: GroundPile = zone.piles.get(cell)
		return pile.ids if is_instance_valid(pile) else PackedStringArray()
	var ids := PackedStringArray()
	for uid in zone.ground.get(cell, PackedInt32Array()):
		ids.append(items.id_of(uid))
	return ids


## Their instances (ItemBook uids), as ground_at.
func ground_uids(cell: Vector2i) -> PackedInt32Array:
	return zone.ground.get(cell, PackedInt32Array()).duplicate()


## Whether [param by] can reach [param cell] to pick up or put down: its own
## cell, or one beside it with no wall or closed door between.
func reaches_cell(by: GridEntity, cell: Vector2i) -> bool:
	return cell == by.tile or can_melee(by.tile, cell)


## [param by] puts what is in its slot [param slot] down on [param at] (its
## own cell if null; one it reaches): a stack whole, or [param count] of its
## units (decision 619). A full cell (GROUND_PER_CELL) spills to the nearest
## with room. False, and nothing moves, if it cannot.
func try_drop(by: GridEntity, slot: int, at: Variant = null, count := 0) -> bool:
	if not Net.is_authority() or not _can_handle(by):
		return false
	var cell: Vector2i = by.tile if at == null else at
	if not reaches_cell(by, cell) or slot < 0 or slot >= by.slots.size() or by.slots[slot].is_empty():
		return false
	var id := by.slots[slot]
	var some := slot_count(by, slot) if count <= 0 else mini(count, slot_count(by, slot))
	var landed := NO_CELL
	for i in some:
		if _ground_room(cell, slot_uid(by, slot)) == NO_CELL:
			break
		var uid := take_item(by, by, slot)
		if uid == 0:
			break
		_put_down_by[uid] = _label_of(by)
		landed = put_on_ground(uid, cell)
	if landed == NO_CELL:
		return false
	_log("ground: %s put %s down at %s" % [by.name, id, landed])
	_thud(landed, id, by)
	return true


## [param by] picks up the thing at [param index] (-1: the top one) on
## [param cell], one it reaches, into a free hand that can hold it, else
## its pack. False, and nothing moves, if it cannot (nothing there, no room).
func try_pick_up(by: GridEntity, cell: Vector2i, index := -1) -> bool:
	if not Net.is_authority() or not _can_handle(by) or not reaches_cell(by, cell):
		return false
	var there: PackedInt32Array = zone.ground.get(cell, PackedInt32Array())
	if there.is_empty():
		return false
	if index < 0:
		# The top thing not bound to a boss (603 amended): his axe lying on a
		# pile keeps nobody from the rest of it.
		index = there.size() - 1
		while index >= 0 and axe_bound(there[index]):
			index -= 1
		if index < 0:
			return false
	if index >= there.size():
		return false
	var uid := there[index]
	if axe_bound(uid):
		return false  # Bound to its boss while it lies (603 amended).
	if _swap_bundle(by, cell, index):
		return true
	if not _pick_unit(by, cell, index):
		return false
	# The rest of its kind lying there, as many as there is room for
	# (decision 619): a bunch of herbs is picked up all at once.
	var id := items.id_of(uid)
	var i := ground_uids(cell).size() - 1
	while Items.stack_of(id) > 1 and i >= 0:
		var each := ground_uids(cell)[i]
		if items.id_of(each) == id and not axe_bound(each):
			_pick_unit(by, cell, i)
		i -= 1
	return true


## How far F's sweep reaches (decision 773): cells this many steps off,
## diagonals too.
const NEAR_REACH := 2


## [param by] sweeps up what lies near it (decision 773; Jeff: "F just picks
## up any near items, somewhat of a local vacuum effect"): every cell within
## [param radius] of its own (Chebyshev) it can see (has_line_of_sight),
## nearest first; each cell's gold, then its things top down, into the pack
## first and the hands last (a sweep never puts a stray knife in an empty
## hand), stacks joining as a single pick-up's do. A boss's bound axe stays
## (603 amended); a held bundle is never swapped (375). It stops at the
## first thing with no room. {taken: [{uid, id, cell}], gold, full (a thing
## left for want of room), bound (a bound axe left)}. Server only.
func try_pick_up_near(by: GridEntity, radius := NEAR_REACH) -> Dictionary:
	var out := {"taken": [], "gold": 0, "full": false, "bound": false}
	if not Net.is_authority() or not _can_handle(by) or zone == null:
		return out
	var cells: Array[Vector2i] = []
	for cell: Vector2i in zone.ground.keys() + zone.ground_gold.keys():
		var off := cell - by.tile
		if maxi(absi(off.x), absi(off.y)) <= radius and not cell in cells \
				and (cell == by.tile or has_line_of_sight(by.tile, cell)):
			cells.append(cell)
	var from := by.tile
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := maxi(absi(a.x - from.x), absi(a.y - from.y))
		var db := maxi(absi(b.x - from.x), absi(b.y - from.y))
		if da != db:
			return da < db
		if (a - from).length_squared() != (b - from).length_squared():
			return (a - from).length_squared() < (b - from).length_squared()
		return a.y < b.y or a.y == b.y and a.x < b.x)
	for cell in cells:
		out["gold"] += _take_gold(by, cell)
		var index := ground_uids(cell).size() - 1
		while index >= 0:
			var uid := ground_uids(cell)[index]
			if axe_bound(uid):
				out["bound"] = true
			elif _near_slot(by, uid) < 0:
				out["full"] = true
				return out
			else:
				var id := items.id_of(uid)
				if _pick_unit(by, cell, index, _near_slot(by, uid)):
					out["taken"].append({"uid": uid, "id": id, "cell": cell})
			index = mini(index - 1, ground_uids(cell).size() - 1)
	return out


## Where a sweep (773) puts [param uid]: onto a stack of its kind, else the
## first free pack slot, else a free hand that can hold it; -1 for none.
func _near_slot(by: GridEntity, uid: int) -> int:
	for slot: int in ([Items.RIGHT_HAND, Items.LEFT_HAND] + pack_slots(by)) if has_hands(by) else range(by.slots.size()):
		if slot < by.slots.size() and stacks_onto(slot_uid(by, slot), uid):
			return slot
	var free := free_pack_slot(by) if has_hands(by) else -1
	return free if free >= 0 else free_slot_for(by, items.id_of(uid))


## [param by] picks up the thing at [param index] on [param cell] into
## [param slot] if given, else the slot it has room for (room_for): false,
## nothing moved, if none.
func _pick_unit(by: GridEntity, cell: Vector2i, index: int, slot := -1) -> bool:
	var uid := ground_uids(cell)[index]
	if slot < 0:
		slot = arrival_slot(by, uid)  # A weapon over a tool (857 amended (1)).
	if slot < 0:
		return false
	take_from_ground(cell, index)
	var carried_before: bool = not items.history(uid).get("carriers", []).is_empty()
	put_item(by, by, slot, uid)
	if not carried_before:
		items.note(uid, "found", "on the ground by %s" % _label_of(by), zone.name, cell)
	_log("ground: %s picked up %s at %s" % [by.name, items.id_of(uid), cell])
	return true


## A bundle of arrows taken up by [param by] holding a bow and a bundle
## (decision 375; Jeff: "player can swap it out for a fresh one, or decide
## to keep their better one"): the held bundle is put down where the new
## one lay, and the new one goes into its hand. False, nothing done, for
## anything else.
func _swap_bundle(by: GridEntity, cell: Vector2i, index: int) -> bool:
	var uid := ground_uids(cell)[index]
	if Items.ammo_of(items.id_of(uid)).is_empty() or drawn_slot(by) < 0:
		return false
	var hand := Items.LEFT_HAND if drawn_slot(by) == Items.RIGHT_HAND else Items.RIGHT_HAND
	if Items.ammo_of(by.slots[hand]).is_empty():
		return false
	if stacks_onto(slot_uid(by, hand), uid):
		# 619 amended (4): a bundle the hand's stack has room for joins it (in
		# wear order), nothing put down.
		take_from_ground(cell, index)
		put_item(by, by, hand, uid)
		_log("ground: %s adds %s to the hand's %d at %s" % [by.name, items.id_of(uid), slot_count(by, hand), cell])
		return true
	if by.slots[hand] == items.id_of(uid) and slot_count(by, hand) > 1:
		return false  # The same kind, the hand's stack full: picked up into the pack as anything is.
	take_from_ground(cell, index)
	# The hand's whole stack put down where the new one lay (the coordinator's
	# rule, 619 amended (4)): the swap stays whole.
	var left: Array[int] = []
	while not by.slots[hand].is_empty():
		var one := take_item(by, by, hand)
		if one == 0:
			break
		left.append(one)
	put_item(by, by, hand, uid)
	for one in left:
		put_on_ground(one, cell)
	if left.is_empty():
		return true
	_log("ground: %s swaps %d %s for %s at %s" % [by.name, left.size(), items.id_of(left[0]), items.id_of(uid), cell])
	bundle_swapped.emit(by, uid, left[left.size() - 1])  # The one that was in use.
	return true


## The slot [param entity] would take the instance [param uid] into: a
## stack it joins (decision 619; the hands, then the pack), else
## free_slot_for's; -1 for none.
func room_for(entity: GridEntity, uid: int) -> int:
	var hands: Array = [Items.RIGHT_HAND, Items.LEFT_HAND]
	var order: Array = range(entity.slots.size())
	if has_hands(entity):
		order = hands + pack_slots(entity) if Items.wielded(items.id_of(uid)) else pack_slots(entity) + hands
	for slot: int in order:
		if slot < entity.slots.size() and stacks_onto(slot_uid(entity, slot), uid):
			return slot
	return free_slot_for(entity, items.id_of(uid))


## A tool that comes to a player's hand on its own when used, and is no
## weapon to fight with (857 amended (1)): the rod (use "fish", 805 amended
## (11)) and a digging tool (Seam.bites, 769 amended (13)).
func hand_tool(id: String) -> bool:
	return not id.is_empty() and (str(Items.def(id).get("use", "")) == "fish" or Seam.bites(id))


## room_for, for a thing arriving in [param entity]'s slots (bought at a
## stall, given, a find, picked up), and room made for it (857 amended (1),
## playtest's second run: a bought sword went to his free left hand and he
## fought with the rod in his right): a player's weapon (not a shield, not a
## hand_tool), while his right hand holds a hand_tool, sends the tool to a
## free pack square and takes the right hand, if its hands allow it. Not
## while the tool was taken up to fish or dig (_fishing, _rod_put, _pick_put:
## their own hand-backs); not onto a stack it joins. Else room_for's slot.
func arrival_slot(entity: GridEntity, uid: int) -> int:
	var slot := room_for(entity, uid)
	var id := items.id_of(uid)
	if not entity is Player or not has_hands(entity) or entity.slots.size() <= Items.LEFT_HAND \
			or not Items.wielded(id) or Items.has_tag(id, "shield") or hand_tool(id) \
			or not hand_tool(entity.slots[Items.RIGHT_HAND]) \
			or (slot >= 0 and not entity.slots[slot].is_empty()) \
			or _fishing.has(entity) or _rod_put.has(entity) or _pick_put.has(entity):
		return slot
	var free := free_pack_slot(entity)
	if free < 0:
		return slot
	var trial := entity.slots.duplicate()
	trial[free] = trial[Items.RIGHT_HAND]
	trial[Items.RIGHT_HAND] = id
	if not hands_allow(entity, trial) or not try_transfer(entity, entity, Items.RIGHT_HAND, entity, free):
		return slot
	return Items.RIGHT_HAND


## The slot [param entity] would take [param id] into, pack first (the
## coordinator's rule for the store, 857): a wielded thing (Items.wielded:
## a weapon, a shield, the rod) to a free hand that can hold it (the right
## first; a two-handed thing both hands free), else the first free pack
## slot; anything else (a pelt, a fish, herbs, a kit) to the first free pack
## slot, a hand only when the pack is full; -1 for none. A player's tool
## (hand_tool: the rod, the pick) to the pack as a pelt is (857 amended (1)):
## it comes to hand itself at the water (805 amended (11)) and the seam (769
## amended (13)).
func free_slot_for(entity: GridEntity, id: String) -> int:
	if has_hands(entity):
		var packed := free_pack_slot(entity)
		if packed >= 0 and (not Items.wielded(id) or (entity is Player and hand_tool(id))):
			return packed
		for hand in [Items.RIGHT_HAND, Items.LEFT_HAND]:
			if entity.slots[hand].is_empty():
				var trial := entity.slots.duplicate()
				trial[hand] = id
				if hands_allow(entity, trial):
					return hand
		return packed
	for slot in entity.slots.size():
		if entity.slots[slot].is_empty():
			return slot
	return -1


## [param uid] and every unit of its stack marked starter gear (decision
## 736: what a town's starter vendor sells). Server only.
func mark_starter(uid: int) -> void:
	if not Net.is_authority() or not items.has(uid):
		return
	items.mark_starter(uid)
	for unit in items.stack_of(uid):
		items.mark_starter(unit)


## Whether [param uid] (a slot's, its whole stack alike) is starter gear
## (decision 736): sell, barter, buy-backs and the fence refuse it.
func is_starter(uid: int) -> bool:
	return items.is_starter(uid)


## [param player_id]'s own chest (Locker, decision 722) where it stands
## open now; null for none.
func locker_of(player_id: String) -> Locker:
	for entity: GridEntity in _entities:
		if entity is Locker and (entity as Locker).player_id == player_id:
			return entity as Locker
	return null


## [param entity]'s pack slots now (decision 819, Items.pack_slots_of): the
## pack's twelve. Every reader of the pack goes through this (items_test
## fails a PACK_SLOTS read elsewhere), so what may open more (a satchel) is
## seen by every caller.
func pack_slots(entity: GridEntity) -> Array[int]:
	return Items.pack_slots_of(entity.slots)


## [param entity]'s first empty pack slot (pack_slots, decision 722);
## -1 for none.
func free_pack_slot(entity: GridEntity) -> int:
	for slot: int in pack_slots(entity):
		if slot < entity.slots.size() and entity.slots[slot].is_empty():
			return slot
	return -1


## Puts the instance [param uid] on [param cell], or the nearest cell with
## room (on the floor, dry, fewer than GROUND_PER_CELL there) within
## GROUND_SPILL: where it went, NO_CELL if nowhere (it stays where it was).
## For whatever lays things down: a drop, a throw, later loot.
func put_on_ground(uid: int, cell: Vector2i, thrown_from := NO_CELL) -> Vector2i:
	var landed := _ground_room(cell, uid)
	if landed == NO_CELL or not items.has(uid):
		return NO_CELL
	var there: PackedInt32Array = zone.ground.get(landed, PackedInt32Array()).duplicate()
	there.append(uid)
	# A stack laid down whole (a body's, decision 619) lies as its units.
	for more in items.stack_of(uid):
		there.append(more)
		items.place(more, "%s@%d,%d" % [zone.name, landed.x, landed.y])
	items.set_stack(uid, PackedInt32Array())
	zone.ground[landed] = there
	items.place(uid, "%s@%d,%d" % [zone.name, landed.x, landed.y])
	ground_changed.emit(zone.name, landed, thrown_from)
	return landed


## Takes the thing at [param index] off [param cell]: its uid (0 if none).
## Whoever has it now says where it is.
func take_from_ground(cell: Vector2i, index: int) -> int:
	var there: PackedInt32Array = zone.ground.get(cell, PackedInt32Array()).duplicate()
	if index < 0 or index >= there.size():
		return 0
	var uid := there[index]
	there.remove_at(index)
	_put_down_by.erase(uid)
	if there.is_empty():
		zone.ground.erase(cell)
	else:
		zone.ground[cell] = there
	items.place(uid, "")
	ground_changed.emit(zone.name, cell, NO_CELL)
	return uid


## The whole gold lying on [param cell] of the zone World is in (601
## amended: a count on the cell's pile, never a thing). Any peer: a client
## reads the cell's replicated GroundPile, as ground_at.
func ground_gold(cell: Vector2i) -> int:
	if not Net.is_authority():
		var pile: GroundPile = zone.piles.get(cell)
		return pile.gold if is_instance_valid(pile) else 0
	return int(zone.ground_gold.get(cell, 0))


## Lays [param gold] whole gold on [param cell] of zone [param zone_name]
## (601 amended; Jeff: "consolidate gold coins to being stackable ... not
## taking up a pack slot"): added to what lies there, taking no place
## among its things; the cell itself if it is ground, else the nearest
## that is (_ground_room's search). The cell it went to, NO_CELL (and the
## gold gone) for none, 0 or less, or a zone not loaded. Server only.
func drop_gold(zone_name: String, cell: Vector2i, gold: int) -> Vector2i:
	var into: Zone = zone if zone_name.is_empty() or zone_name == zone.name else zones.get(zone_name)
	if not Net.is_authority() or gold <= 0 or into == null:
		return NO_CELL
	var was := zone
	enter(into)
	var landed := cell if is_walkable(cell) and not is_water(cell) and not is_link_cell(cell) else _ground_room(cell)
	if landed != NO_CELL:
		zone.ground_gold[landed] = int(zone.ground_gold.get(landed, 0)) + gold
		_log("ground: %d gold laid at %s" % [gold, landed])
		ground_changed.emit(zone.name, landed, NO_CELL)
	enter(was)
	return landed


## [param by] (a player) picks up all the gold on [param cell], one it
## reaches, into its record's gold (add_gold, "picked up"; 601 amended:
## no slot). The gold taken, 0 (nothing moves) if it cannot.
func try_pick_up_gold(by: GridEntity, cell: Vector2i) -> int:
	if not Net.is_authority() or not _can_handle(by) or not reaches_cell(by, cell):
		return 0
	return _take_gold(by, cell)


## The gold on [param cell] into [param by]'s purse, wherever it is (a
## sweep's reach, 773, is its caller's to judge): how much; 0 for none, or
## for anyone but a player.
func _take_gold(by: GridEntity, cell: Vector2i) -> int:
	if not by is Player or (by as Player).player_id.is_empty() or economy == null:
		return 0
	var gold := int(zone.ground_gold.get(cell, 0))
	if gold <= 0:
		return 0
	zone.ground_gold.erase(cell)
	add_gold((by as Player).player_id, gold, "picked up")
	_log("ground: %s picked up %d gold at %s" % [by.name, gold, cell])
	ground_changed.emit(zone.name, cell, NO_CELL)
	return gold


## The gold an old coin purse [param uid] held (601 amended: gold is a
## count now, never a thing): its own roll (decision 601), else the old
## catalog's 10; 0 for anything else. For the migration of a saved one.
func purse_gold(uid: int) -> int:
	if items.id_of(uid) != OLD_PURSE:
		return 0
	var own := items.legacy_gold(uid)
	return own if own >= 0 else OLD_PURSE_GOLD


## The retired coin purse (601 amended) and the gold a saved one without
## its own held (its old catalog yield).
const OLD_PURSE := "coin_purse"
const OLD_PURSE_GOLD := 10


## [param by] throws what is in one of its hands ([param slot]) toward
## [param target]: a hurl (606 amended) along the line to it, as far as
## throw_reach, over water, until a wall, a closed door or higher ground
## stops it or it hits a body; the body is launched at the thing's weight x
## throw_speed (by mass: a 10 kg rock moves a 25 kg imp a cell), staggered,
## and hurt by the thing's energy. It lands on the last dry cell it reached,
## before a body it hit. False, and nothing moves, if it cannot.
func try_throw(by: GridEntity, slot: int, target: Vector2i) -> bool:
	if not Net.is_authority() or not _can_handle(by) or is_stunned(by):
		return false
	if not has_hands(by) or slot not in [Items.RIGHT_HAND, Items.LEFT_HAND] or by.slots[slot].is_empty() or target == by.tile:
		return false
	# A hurl (606 amended) toward the cell aimed at, as far as the arm sends
	# the thing, at throw_speed: a body hit is launched by mass, staggered,
	# and hurt by the thing's energy; the thing falls before it.
	var reach := mini(throw_reach(by, by.slots[slot]), distance(by.tile, target))
	var out := hurl(by, slot, Vector2(target - by.tile), reach, throw_speed, {"lands": "before", "hurts": true})
	if out["thrown"]:
		by.protected = false  # 661 amended (3): a thing thrown ends spawn grace and a shelter, as a blow begun does.
	return out["thrown"]


## A thud where [param id] came down at [param cell] (put down or thrown
## by [param by]), heard as far as its weight says.
func _thud(cell: Vector2i, id: String, by: GridEntity) -> void:
	if cell != NO_CELL:
		var heavy := Items.weight_of(id) >= THUD_HEAVY_KG
		noise(cell, Senses.NOISE_THUD_HEAVY if heavy else Senses.NOISE_THUD_LIGHT, &"thud", by)


## The weapon [param entity] fights with: what is in its right hand if it
## has a verb (Items.verb_of), else its left hand's, else "" (bare hands,
## or no hands). A guard (block) counts only if nothing else is held: a
## shield in the left hand guards (guard) while the right hand fights.
func wielded(entity: GridEntity) -> String:
	if not holds_in_hands(entity):
		return ""
	var guard_only := ""
	for slot in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		var id := entity.slots[slot]
		var kind := str(Items.verb_of(id).get("kind", "")) if not id.is_empty() else ""
		if kind == "block":
			guard_only = id if guard_only.is_empty() else guard_only
		elif not kind.is_empty():
			return id
	return guard_only


## [param entity]'s guard: the block verb of what it holds (the shield
## over a sword's, the larger absorb), {} for none.
func guard(entity: GridEntity) -> Dictionary:
	var best := {}
	if holds_in_hands(entity):
		for slot in [Items.RIGHT_HAND, Items.LEFT_HAND]:
			var verb := Items.verb_of(entity.slots[slot]) if not entity.slots[slot].is_empty() else {}
			if verb.get("kind") == "block" and float(verb["absorb"]) > float(best.get("absorb", -1.0)):
				best = verb
	return best


## What [param entity]'s right button does with what it holds (decision
## 329): "block" with a block verb in its left hand (a shield), "draw"
## with a ranged one in a hand (a bow, held in both), "" for neither: the
## button shoves and tosses, as with empty hands.
func off_hand(entity: GridEntity) -> String:
	if not holds_in_hands(entity):
		return ""
	var left := entity.slots[Items.LEFT_HAND]
	if not left.is_empty() and Items.verb_of(left).get("kind") == "block":
		return "block"
	if not drawn_with(entity).is_empty() and quiver_check.call(entity):
		return "draw"  # A bow with arrows to shoot (decision 375).
	return ""


## The hand [param entity]'s bundle of arrows is in, the one its bow is not
## (decision 375), while it has condition left; -1 for none.
func bundle_slot(entity: GridEntity) -> int:
	var bow := drawn_slot(entity)
	if bow < 0:
		return -1
	var other := Items.LEFT_HAND if bow == Items.RIGHT_HAND else Items.RIGHT_HAND
	if Items.ammo_of(entity.slots[other]).is_empty():
		return -1
	if other < entity.slot_items.size() and entity.slot_items[other] != 0 and items.condition_of(entity.slot_items[other]) == 0:
		return -1  # Spent: the fletcher mends it.
	return other


## A blunt hit on [param entity] (decision 375: a blunt weapon's blow, an
## impact, a knockdown) wears the bundle of arrows in its hands by one.
func _wear_bundle(entity: GridEntity) -> void:
	if not Net.is_authority() or not _alive(entity) or not holds_in_hands(entity):
		return
	for slot in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		if slot < entity.slot_items.size() and not Items.ammo_of(entity.slots[slot]).is_empty():
			var uid := slot_uid(entity, slot)
			if items.condition_of(uid) > 0:
				items.set_condition(uid, items.condition_of(uid) - 1)
				_order_ammo(entity, slot)  # A spent bundle goes to the back of its stack, the next leads (619 amended (4)).
				_log("wear: %s's %s %d of %d" % [entity.name, entity.slots[slot], items.condition_of(uid), Items.condition_max(entity.slots[slot])])
				if entity.raised == "draw" and off_hand(entity) != "draw":
					entity.raised = ""  # Spent.
				_show_notes(entity)
			return


## [param entity] is ailed by [param kind] ("burn", "bleed"; decision
## 375) for [param ticks], losing [param amount] hp every [param every];
## a new one replaces a shorter. Burning is for what fire hurts (FLESH,
## WOOD), bleeding for creatures.
func afflict(entity: GridEntity, kind: String, ticks: int, every: int, amount: int) -> void:
	if not Net.is_authority() or not _alive(entity) or ticks <= 0 or amount <= 0 or is_sheltered(entity):
		return  # (Arriving, decision 661: nothing takes hold.)
	if kind == "bleed" and not entity.is_creature() or kind == "burn" and not entity.is_breakable():
		return
	var until := tick + ticks
	if int(entity.ailments.get(kind, [0])[0]) >= until:
		return
	var ailing := entity.ailments.duplicate()
	ailing[kind] = [until, maxi(every, 1), amount]
	entity.ailments = ailing
	_log("ail: %s %s for %d ticks" % [entity.name, kind, ticks])


## [param entity]'s [param kind] ailment ends now (a bandage stops bleeding).
func cure(entity: GridEntity, kind: String) -> void:
	if entity.ailments.has(kind):
		var ailing := entity.ailments.duplicate()
		ailing.erase(kind)
		entity.ailments = ailing


## What ails the zone's entities hurts them, every so often, until it ends.
func _tend_ailments() -> void:
	for entity in _entities.duplicate():
		if entity.ailments.is_empty() or not _alive(entity):
			continue
		for kind: String in entity.ailments.keys():
			var ail: Array = entity.ailments[kind]
			if tick >= int(ail[0]):
				cure(entity, kind)
			elif (int(ail[0]) - tick) % int(ail[1]) == 0:
				# No blow: the wound breaks no calm, so a bleeding body can be
				# bandaged (calm, BANDAGE_CALM_TICKS; decision 375).
				var hurt: int = entity.hurt_tick
				damage(entity, int(ail[2]), null, &"fire" if kind == "burn" else &"bleed")
				entity.hurt_tick = hurt
				if not _alive(entity):
					break


## The ranged thing in [param entity]'s hands (left first), "" for none.
func drawn_with(entity: GridEntity) -> String:
	var slot := drawn_slot(entity)
	return entity.slots[slot] if slot >= 0 else ""


## The hand [param entity]'s bow is in (drawn_with); -1 for none.
func drawn_slot(entity: GridEntity) -> int:
	if not holds_in_hands(entity):
		return -1
	for slot in [Items.LEFT_HAND, Items.RIGHT_HAND]:
		var id := entity.slots[slot]
		if not id.is_empty() and Items.verb_of(id).get("kind") == "ranged":
			return slot
	return -1


## [param by] raises its off hand (the right button pressed): [param kind]
## "block" or "draw", as off_hand says it can; "" lowers it (released). A
## stance is only shown and kept: combat (the roadmap's weapons as verbs)
## reads it. False if it holds nothing for it. A [param lob] draw (decision
## 677, the right button) aims at the sky, loosed by try_lob; one drawn the
## other way already is kept, false.
func try_stance(by: GridEntity, kind: String, lob := false) -> bool:
	if not Net.is_authority() or not is_instance_valid(by):
		return false
	if kind.is_empty():
		by.draw_queued = false
		if not by.shot_queued.is_empty() and not bool(by.shot_queued["let"]):
			by.shot_queued = {}  # 677 amended (4): a queued tap let down before its release is gone.
		if is_finite(by.loose_held) or by.lob_held != NO_CELL or not by.shot_queued.is_empty():
			return true  # 928: a loose let go is the shot's; only the draw asked after it is let down.
		by.raised = ""
		by.lobbing = false
		return true
	if kind != off_hand(by) or kind == "draw" and not quiver_check.call(by):
		return false
	if kind == "block" and tick < by.guard_broken_until or is_stunned(by):
		return false  # A broken guard comes back up only after a while; nothing is raised reeling or lying.
	if kind == "draw" and not by.shot_queued.is_empty() and bool(by.shot_queued["let"]):
		# 677 amended (4): one shot waits at a time; Shift kept down asks its flat draw after it (928).
		by.draw_queued = not lob
		return false
	var held := is_finite(by.loose_held) or by.lob_held != NO_CELL
	if kind == "draw" and (held and by.lobbing != lob or lob and by.raised != "draw" and tick < by.bow_ready_tick):
		# 677 amended (4): the other kind's tap inside a held shot, or a lob in the string hand's wait,
		# waits whole and is replayed when the hand is back (_tend_held_looses); the newest press's.
		by.shot_queued = {"lob": lob, "let": false, "angle": NAN, "cell": NO_CELL}
		return false
	if by.raised == "draw" and kind == "draw" and by.lobbing != lob:
		return false  # One draw at a time (677).
	if kind == "draw" and not lob and (is_finite(by.loose_held) or by.raised != "draw" and tick < by.bow_ready_tick):
		by.draw_queued = true  # 928: drawn once the held shot has flown and the string hand is back (_tend_held_looses).
		return false
	if kind == "draw" and by.raised != "draw" and tick < by.bow_ready_tick:
		return false  # 928: the string hand back from a loose before the next arrow is set.
	if by.raised != kind:
		by.raised = kind
		by.raised_tick = tick
		by.loose_held = NAN
		by.lob_held = NO_CELL
		by.draw_queued = false
		by.lobbing = lob and kind == "draw"
		if kind == "draw":
			stand_firm(by)
	return true


## [param by] stopped where it stands (583 amended; Jeff: "the point of
## shift is to stand firm and start nocking"): a free body's walk halted,
## an attack walked to dropped.
func stand_firm(by: GridEntity) -> void:
	if free_body(by):
		halt(by, tick)  # A free body's walk stops where it is (688).
	by.action_order = GridEntity.Order.NONE
	by.action_target = null


## How far [param entity]'s bow is drawn, 0 to 1: nothing until its first
## step (the nock, draw_min ticks), 1 from full draw on (decision 928: the
## hunting bow's full is that first step, one tick's pull, so it snaps); 0
## when not drawing. For the pull's pose and the creak; what it shoots is its step.
func draw_of(entity: GridEntity) -> float:
	if not is_instance_valid(entity) or entity.raised != "draw":
		return 0.0
	var verb := Items.verb_of(drawn_with(entity))
	if verb.is_empty():
		return 0.0
	# 928: nothing before its first step (the nock), whole from full draw on, which for the hunting
	# bow is that first step (one tick's pull); a bow full at a later step grows to it as before.
	var step := draw_step(entity)
	if step < 0:
		return 0.0
	if step >= int(verb.get("full", 0)):
		return 1.0
	return clampf(float(tick - entity.raised_tick) / draw_full_ticks(entity), 0.0, 1.0)


## A quick bow (decision 365) draws in less time, and one drawn by loaded
## arms in more (decision 676: arms_load, the armour's arm share on top of
## the bow and its arrows; it took the place of the armour's "draw"): its
## ticks' multiple.
func _draw_quick(entity: GridEntity) -> float:
	var practised := 1.0 - ART_BOW_DRAW * art_feel(entity, "bow")  # Weapon memory (766).
	return float(Items.strength_value(slot_strength(entity, drawn_slot(entity)), "draw", 1.0)) * arms_load(entity) * practised


## The multiple of its bow's draw ticks [param entity] draws in (_draw_quick):
## the views' pull reads it as the sim does.
func draw_quick(entity: GridEntity) -> float:
	return _draw_quick(entity)


## The last of its bow's steps [param entity] can reach (decisions 622
## step 2, 669): the bow's last step. Armour caps no reach (622 amended;
## Jeff: "items shouldnt have direct impacts, they should just form stats
## like weight/mass"); the arms' load scales the ticks (676).
func step_cap(entity: GridEntity) -> int:
	return (Items.verb_of(drawn_with(entity)).get("steps", []) as Array).size() - 1


## The ticks [param entity]'s bow takes to full draw (decision 669: its
## verb's full step), quickness counted: where the pull is full.
func draw_full_ticks(entity: GridEntity) -> float:
	var verb := Items.verb_of(drawn_with(entity))
	if verb.is_empty():
		return 1.0
	return maxf(1.0, Items.step_ticks(verb, int(verb["full"])) * _draw_quick(entity))


## The step [param entity]'s drawn bow has reached (decisions 583, 669;
## Items.step_at over its ticks drawn, quickness counted): 0, the verb's
## first, at draw_min ticks, one more as each of its draw_steps passes,
## held at the bow's last (step_cap); -1 before
## draw_min or when not drawing.
func draw_step(entity: GridEntity) -> int:
	if not is_instance_valid(entity) or entity.raised != "draw":
		return -1
	var verb := Items.verb_of(drawn_with(entity))
	if verb.is_empty():
		return -1
	var held := float(tick - entity.raised_tick) / maxf(0.01, _draw_quick(entity))
	if entity.lobbing:
		held -= float(verb.get("lob_draw_min", verb["draw_min"])) - float(verb["draw_min"])  # 677: the lob's first step later.
	var step := Items.step_at(verb, held)
	return -1 if step < 0 else mini(step, step_cap(entity))


## The cells a shot from [param entity]'s bow drawn to [param step]
## reaches (decision 669): that step's; 0 for no step.
func reach_at(entity: GridEntity, step: int) -> int:
	var steps: Array = Items.verb_of(drawn_with(entity)).get("steps", [])
	if step < 0 or steps.is_empty():
		return 0
	return int(steps[mini(step, steps.size() - 1)])


## The cells [param entity]'s drawn bow reaches now (its step's;
## decisions 583, 669); 0 before draw_min or when
## not drawing. What the views show.
func range_of(entity: GridEntity) -> int:
	return reach_at(entity, draw_step(entity))


## The cells within which [param entity]'s drawn bow strikes at full
## strength (decision 669): full draw's reach,
## shown on the aim once it is drawn past full draw; 0 before full draw or
## when not drawing.
func full_range_of(entity: GridEntity) -> int:
	var verb := Items.verb_of(drawn_with(entity))
	if verb.is_empty() or draw_step(entity) < int(verb.get("full", 0)):
		return 0
	return reach_at(entity, int(verb["full"]))


## The damage multiple of a shot from [param entity]'s bow drawn to
## [param step] striking a body [param away] cells off (Items.damage_for;
## decision 669).
func shot_strength(entity: GridEntity, step: int, away: int) -> float:
	return Items.damage_for(Items.verb_of(drawn_with(entity)), step, away)


## The cells the bow in [param entity]'s hands reaches at its longest step
## (step_cap; decisions 622 step 2, 669); 0 with none.
func longest_range(entity: GridEntity) -> int:
	var verb := Items.verb_of(drawn_with(entity))
	if verb.is_empty() or (verb.get("steps", []) as Array).is_empty():
		return int(verb.get("cells", 0))
	return reach_at(entity, step_cap(entity))


## The half-angle in radians of the cone [param entity]'s drawn bow
## looses in now (decision 620; Items.spread_at from its hold, which
## replicates, so a client's cone is the server's), narrowed by a steady
## buff (decision 642: buffs replicate too); -1 when not drawing.
func spread_of(entity: GridEntity) -> float:
	if not is_instance_valid(entity) or entity.raised != "draw":
		return -1.0
	var verb := Items.verb_of(drawn_with(entity))
	if verb.is_empty():
		return -1.0
	var steady := clampf(buff(entity, "steady"), 0.0, 1.0)
	var practised := 1.0 - ART_BOW_STEADY * art_feel(entity, "bow")  # Weapon memory (766).
	return Items.spread_at(verb, float(tick - entity.raised_tick) / maxf(0.01, _draw_quick(entity))) * (1.0 - steady) * practised


## The angle [param by]'s arrow flies at, aimed at [param angle] in a cone
## of half-angle [param spread] (decision 620): the aim plus spread times
## half the sum of two rolls in -1..1 (most near the aim, the edge rare),
## seeded by shot_salt, its name and the tick. No spread, the aim.
func scatter(by: GridEntity, angle: float, spread: float) -> float:
	if spread <= 0.0 or not is_instance_valid(by):
		return angle
	var roll := RandomNumberGenerator.new()
	roll.seed = hash("%d/%s/%d" % [shot_salt, by.name, tick])
	return angle + spread * (roll.randf_range(-1.0, 1.0) + roll.randf_range(-1.0, 1.0)) / 2.0


## [param by] lets its drawn bow go at [param angle] (radians on the grid,
## Vector2.angle(): 0 east, PI / 2 south; the right button released):
## loosed is emitted with its step (draw_step) and the aim, and it shoots
## (shoot) along a line rolled in its cone (scatter, spread_of; decision
## 620), facing the aim; before the first step, nothing. The stance ends
## either way.
func try_loose(by: GridEntity, angle: float) -> bool:
	if not Net.is_authority() or not is_instance_valid(by) or not is_finite(angle):
		return false
	if _let_queued(by, false, angle, NO_CELL):
		return true
	if by.raised != "draw" or by.lobbing:
		return false
	var step := draw_step(by)
	if step < 0 and tick - by.raised_tick >= int(Items.verb_of(drawn_with(by)).get("hold_from", 99)):
		by.loose_held = angle  # 928: let go in the nock, held (a second, the newer angle); it flies the tick the draw counts.
		return true
	var spread := spread_of(by)  # Before the stance ends: after it, none.
	by.raised = ""
	if step < 0:
		return false
	var flown := scatter(by, angle, spread)
	_log("loose: %s at %.2f rad, flies %.2f (cone %.2f), step %d" % [by.name, angle, flown, spread, step])
	loosed.emit(by, angle, step)
	if drawn_with(by) == "bow" and step >= int(Items.verb_of("bow").get("full", 0)):
		practise(by, "bow", ART_DEED_LOOSE)  # 766: a full draw let go.
	shoot(by, flown, step, angle)
	if step == 0:  # 928: the snap's shot alone waits; an aimed one draws again at once, as before 928.
		by.bow_ready_tick = tick + int(Items.verb_of(drawn_with(by)).get("loose_recover", 0))
	return true


## The radius in cells of the circle [param entity]'s lob comes down in
## now (decision 677): its verb's lob_circle at its step; -1 when not
## lobbing or before the first step. [param at_step] reads it at that step
## in place of the step drawn now (677 amended (5): the tap's first step).
func lob_radius(entity: GridEntity, at_step := DRAWN_NOW) -> float:
	if not is_instance_valid(entity) or entity.raised != "draw" or not entity.lobbing:
		return -1.0
	var step := draw_step(entity) if at_step == DRAWN_NOW else at_step
	var circle: Array = Items.verb_of(drawn_with(entity)).get("lob_circle", [])
	if step < 0 or circle.is_empty():
		return -1.0
	return float(circle[mini(step, circle.size() - 1)])


## The radius in cells of the circle [param entity]'s lob aimed at [param
## cell] comes down in (677 amended (3); Jeff: "with short range shots the
## cone moves around wildly"): lob_radius scaled by the aim's share of the
## reach drawn (lob_aim over range_of), so a near lob's circle is as narrow
## for its distance as a far one's, at least lob_volley_min; -1 as
## lob_radius. The server rolls the falls in it and the aim draws it.
## [param at_step] as lob_radius's.
func lob_circle_at(entity: GridEntity, cell: Vector2i, at_step := DRAWN_NOW) -> float:
	var radius := lob_radius(entity, at_step)
	var reach := range_of(entity) if at_step == DRAWN_NOW else reach_at(entity, at_step)
	if radius < 0.0 or reach <= 0:
		return radius
	var share := minf(1.0, Vector2(lob_aim(entity, cell, at_step)).distance_to(shot_origin(entity)) / float(reach))
	return maxf(float(Items.verb_of(drawn_with(entity)).get("lob_volley_min", 1.0)), radius * share)


## The cell [param entity]'s lob aimed at [param cell] is aimed at (decision
## 677): that cell, drawn in along the line to the reach drawn so far
## (range_of); its own cell before the first step. [param at_step] as
## lob_radius's: drawn in to that step's reach.
func lob_aim(entity: GridEntity, cell: Vector2i, at_step := DRAWN_NOW) -> Vector2i:
	var reach := range_of(entity) if at_step == DRAWN_NOW else reach_at(entity, at_step)
	var start := shot_origin(entity)  # A free body's centre (688).
	var way := Vector2(cell) - start
	if reach <= 0:
		return entity.tile
	if way.length() > float(reach):
		way = way.normalized() * float(reach)
	return Vector2i((start + way).round())


## Whether a lob may come down on [param cell] (decision 677): ground under
## open sky, never a wall's cell, a roof's or indoors.
func lob_open(cell: Vector2i) -> bool:
	return is_walkable(cell) and fields.under_sky(cell)


## Where the lob [param entity] lets go at [param cell] now, before its first step, will come
## down (677 amended (5); ui-design: the tap showed nothing till the volley's ring): [the cell, the
## circle's radius] as try_lob reads them the tick the first step counts (lob_held: step 0, the
## cell drawn in to its reach); [NO_CELL, -1.0] when the let-go is no such tap (not lobbing, past
## the first step) or try_lob would let it fall with nothing loosed (let go before hold_from, or
## onto its own cell or ground it cannot come down on). Main reads it at the let-go, for the ring.
func lob_first_fall(entity: GridEntity, cell: Vector2i) -> Array:
	if not is_instance_valid(entity) or entity.raised != "draw" or not entity.lobbing or draw_step(entity) >= 0:
		return [NO_CELL, -1.0]
	var verb := Items.verb_of(drawn_with(entity))
	if verb.is_empty() or tick - entity.raised_tick < int(verb.get("hold_from", 99)):
		return [NO_CELL, -1.0]
	var aimed := lob_aim(entity, cell, 0)
	if aimed == entity.tile or not lob_open(aimed):
		return [NO_CELL, -1.0]
	return [aimed, lob_circle_at(entity, cell, 0)]


## Where an arrow lobbed from [param from] to [param to] is [param t] (0 to
## 1) of its flight (decision 677; the views fly it, physics reads it): the
## line between, lifted on a parabola [param apex] times the ground
## covered at its height.
static func lob_point(from: Vector3, to: Vector3, t: float, apex := 0.25) -> Vector3:
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	return from.lerp(to, t) + Vector3.UP * 4.0 * apex * flat * t * (1.0 - t)


## The ticks an arrow lobbed [param cells] off by a bow of [param verb] is
## aloft (decision 677): lob_flight plus lob_per_cell each cell, at least 1.
static func lob_ticks(verb: Dictionary, cells: int) -> int:
	return maxi(1, roundi((float(verb.get("lob_flight", 0.6)) + float(verb.get("lob_per_cell", 0.05)) * cells) * TICK_RATE))


## Lobs in the air (decision 677; try_lob, _tend_lobs): {by, zone, cell,
## at (the zone's tick it comes down), amount, down, slot}.
var _lobs: Array[Dictionary] = []


## [param by] lets its lobbed bow go (decision 677; Jeff: "right click hold
## and release to fire"): aimed at [param cell] (lob_aim), it comes down in
## a cell rolled in its circle (lob_circle_at; the aim if that one is closed),
## lob_ticks later, when whoever stands there is struck (_tend_lobs). Its
## loose costs lob_cost stamina. Let go before the first step it is held,
## the cell kept, and lobbed the tick that step counts (677 amended (4),
## _tend_held_looses). With the aim not open to the sky (lob_open), nothing,
## the arrow kept, and the stance ends.
func try_lob(by: GridEntity, cell: Vector2i) -> bool:
	if not Net.is_authority() or not is_instance_valid(by):
		return false
	if _let_queued(by, true, NAN, cell):
		return true
	if by.raised != "draw" or not by.lobbing:
		return false
	var verb := Items.verb_of(drawn_with(by))
	var step := draw_step(by)
	if step < 0 and not verb.is_empty() and tick - by.raised_tick >= int(verb.get("hold_from", 99)):
		by.lob_held = cell  # 677 amended (4): let go before the first step, held (a second, the newer cell).
		return true
	var aimed := lob_aim(by, cell)
	var radius := lob_circle_at(by, cell)
	by.raised = ""
	by.lobbing = false
	if step < 0 or verb.is_empty() or aimed == by.tile or not lob_open(aimed):
		return false
	var falls := volley_falls(aimed, radius, int(verb.get("lob_volley", 3)),
			hash("lob/%d/%s/%d" % [shot_salt, by.name, tick]))
	if by.max_stamina > 0 and by.pays_swings:
		by.stamina = maxi(0, by.stamina - int(verb.get("lob_cost", 0)))
		by._world_note_exertion(tick)
	var ticks := lob_ticks(verb, distance(by.tile, aimed))
	var way := Vector2(aimed - by.tile).normalized()
	by._world_set_facing(Vector2i(roundi(way.x), roundi(way.y)))
	_lobs.append({"by": by, "zone": zone.name, "falls": falls, "at": tick + ticks, "next": 0, "struck": {},
		"amount": maxi(1, roundi(by.attack_damage * float(verb["damage"]) * float(verb.get("lob_damage", 1.0)))),
		"down": int(verb.get("lob_down", 0)), "slot": drawn_slot(by)})
	_log("lob: %s at %s, %d falls in a circle %.1f (step %d) from %d ticks" % [by.name, aimed, falls.size(), radius, step, ticks])
	by.protected = false  # 661 amended (3): a lob let fly ends spawn grace and a shelter, as a blow begun does.
	by._world_lobbed(aimed, ticks, radius, falls)
	noise(by.tile, NOISE_BOW, &"bow", by)
	if step == 0:  # 928: as try_loose, the snap's step alone waits.
		by.bow_ready_tick = tick + int(verb.get("loose_recover", 0))
	return true


## A volley's [param count] falls in the circle [param radius] about
## [param centre] (677 amended (2)), rolled by [param seed]: points in cell
## units, each in a cell open to the sky (lob_open), rolled again a few
## times, else the centre.
func volley_falls(centre: Vector2i, radius: float, count: int, seed_value: int) -> PackedVector2Array:
	var roll := RandomNumberGenerator.new()
	roll.seed = seed_value
	var falls := PackedVector2Array()
	for i in count:
		var at := Vector2(centre)
		for attempt in 4:
			var point := Vector2(centre) + Vector2.from_angle(roll.randf() * TAU) * radius * sqrt(roll.randf())
			if lob_open(Vector2i(point.round())):
				at = point
				break
		falls.append(at)
	return falls


## Each tick, the volleys due in this zone come down (decision 677; 677
## amended (2): a fall a tick from "at"): whoever's struck cell holds a
## fall's point then (struck_cell: a free body by its centre, 699) takes
## one arrow's damage (no guard meets it; armour's deflect_shot does), and
## the first of a volley to strike a body knocks it down lob_down ticks (a
## draugr staggers: knock_down); a friend is spared, as by a flat shot.
## Nobody there, a thud. lob_landed each fall either way.
func _tend_lobs() -> void:
	for lob: Dictionary in _lobs.duplicate():
		if lob["zone"] != zone.name:
			continue
		var falls: PackedVector2Array = lob["falls"]
		while int(lob["next"]) < falls.size() and tick >= int(lob["at"]) + int(lob["next"]):
			_lob_falls(lob, Vector2i(falls[int(lob["next"])].round()))
			lob["next"] = int(lob["next"]) + 1
		if int(lob["next"]) >= falls.size():
			_lobs.erase(lob)


func _lob_falls(lob: Dictionary, cell: Vector2i) -> void:
	var by: GridEntity = lob["by"] if is_instance_valid(lob["by"]) else null
	var hit: GridEntity = null
	for body in bodies_struck_at(cell) if by != null else []:
		if body != by and _alive(body):
			hit = body
			break
	if hit == null or not can_target(by, hit) or spares(by, hit) or not hit.is_breakable():
		noise(cell, Senses.NOISE_THUD_LIGHT, &"thud", by)
		lob_landed.emit(by, cell, null)
		return
	var amount := armour_turns(hit, int(lob["amount"]), "deflect_shot")
	_log("lob: %s's hits %s at %s for %d" % [by.name, hit.name, cell, amount])
	if amount > 0 and not is_sheltered(hit):
		if hit is Monster and is_instance_valid(by) and by is Player:
			practise(by, "bow", ART_DEED_HIT * _art_worth(hit))  # 766.
		damage(hit, amount, by, &"shot")
		if hit.is_creature():
			_credit(by, int(lob["slot"]), "felled" if not _alive(hit) else "shot")
			if not _alive(hit):
				_felled_with(by, int(lob["slot"]), hit)
		if _alive(hit) and not (lob["struck"] as Dictionary).has(hit):
			knock_down(hit, by, int(lob["down"]))
		(lob["struck"] as Dictionary)[hit] = true
	lob_landed.emit(by, cell, hit)


## [param by]'s shot at [param angle], its bow drawn to [param step]
## (decision 583; 335 before it). Along the ray from its cell's centre
## (shot_aim), as far as that step's cells, it hits the first body there; a
## wall, a closed door, higher ground or the map's end stops it first, and
## past its range it comes down. A body it may not attack (can_target) or a
## friend it spares (spares) stops it unharmed. Damage is its blow
## (attack_damage) times the bow's damage times its damage_for (decision
## 669: the step's up to full draw, past it the band the body stands in),
## at least 1, cause &"shot"; no push. It faces the
## shot (or [param aimed], where it aimed, when its arrow strayed), is heard
## NOISE_BOW about it, and the views draw the arrow's flight to where it
## stopped and what stopped it (GridEntity.shot). The body struck, or null.
func shoot(by: GridEntity, angle: float, step: int, aimed := NAN) -> GridEntity:
	if not Net.is_authority() or not is_instance_valid(by) or step < 0 or not is_finite(angle):
		return null
	var verb := Items.verb_of(drawn_with(by))
	if verb.is_empty():
		return null
	step = mini(step, (verb["steps"] as Array).size() - 1)
	var aim := shot_aim(by, angle, reach_at(by, step))
	var hit: GridEntity = aim["hit"]
	var way := Vector2.from_angle(angle if is_nan(aimed) else aimed)
	by._world_set_facing(Vector2i(roundi(way.x), roundi(way.y)))
	by._world_shot(aim["end"], aim["struck"])
	by.protected = false  # 661 amended (3): an arrow loosed ends spawn grace and a shelter, as a blow begun does.
	noise(by.tile, NOISE_BOW, &"bow", by)
	if hit == null:
		# A miss lands with a thud where it stops (397 amended (2); Jeff's
		# hunting: "you want to have distance"): game near it bolts, the shot
		# heard where it fell, not only at the bow.
		noise(aim["cell"], Senses.NOISE_THUD_LIGHT, &"thud", by)
	if hit == null or not can_target(by, hit) or spares(by, hit) or not hit.is_breakable():
		_log("shot: %s at %.2f rad, step %d, %s" % [by.name, angle, step, "nothing hit (%s at %s)" % [aim["struck"], aim["end"]] if hit == null else "stopped by %s" % hit.name])
		return null
	var amount := maxi(1, roundi(by.attack_damage * float(verb["damage"]) * Items.damage_for(verb, step, distance(by.tile, hit.tile))))
	var met: Variant = _meet_guard(hit, by, amount, 0.0, true)
	if met != null:
		amount = met[0]
	amount = armour_turns(hit, amount, "deflect_shot")
	_log("shot: %s hits %s at %s for %d, step %d" % [by.name, hit.name, hit.tile, amount, step])
	if amount > 0 and not is_sheltered(hit):  # (Arriving, 661: no harm, no credit.)
		var creature := hit.is_creature()
		var ammo := Items.ammo_of(by.slots[bundle_slot(by)]) if bundle_slot(by) >= 0 else {}
		if hit is Monster and drawn_with(by) == "bow":
			practise(by, "bow", ART_DEED_HIT * _art_worth(hit))  # 766.
		damage(hit, amount, by, &"shot")
		if creature:
			_credit(by, drawn_slot(by), "felled" if not _alive(hit) else "shot")
			if not _alive(hit):
				_felled_with(by, drawn_slot(by), hit)
		if not str(ammo.get("effect", "")).is_empty() and _alive(hit):
			afflict(hit, ammo["effect"], int(ammo["ticks"]), int(ammo["every"]), int(ammo["amount"]))  # Flame, barbed.
	return hit


## The guard [param target] meets a blow from [param source]'s side with
## (decision 340): a raised shield's (raised "block": the block verb in
## its left hand) when the blow comes within its arc of where the target
## faces (arc: 45 degree steps either side; a shield's 1, the facing cell
## and the two beside it); else, raising nothing and its next blow ready
## (not mid-swing), a sword's in its right hand (arc 0, straight ahead).
## {} for none, and when stunned.
func guarding(target: GridEntity, source: GridEntity) -> Dictionary:
	if not holds_in_hands(target) or is_stunned(target) or not is_instance_valid(source) or source.tile == target.tile:
		return {}
	var held := ""
	if target.raised == "block":
		if tick >= target.bash_moment_until:  # Down for a bash's moment (decision 379).
			held = target.slots[Items.LEFT_HAND]
	elif target.raised.is_empty() and tick >= target.next_attack_tick and target.wind_up.is_empty():
		held = target.slots[Items.RIGHT_HAND]  # Not mid-lead (338 amended): the sword is swinging.
	var verb := Items.verb_of(held) if not held.is_empty() else {}
	if verb.get("kind") != "block" or target.facing == Vector2i.ZERO:
		return {}
	var off := off_facing(target, source)  # Any of its body (340 amended (2)), not its centre alone.
	var wider := ART_SWORD_ARC * art_feel(target, "swordplay") if held == "sword" else 0.0  # Swordplay (766).
	return verb if off <= float(verb["arc"]) * PI / 4.0 + 0.01 + wider else {}


## 340 amended (5) (the coordinator's, from playtest's joined crypt fight: two
## lunges hurt a player holding her shield up, with no line saying why): a
## told blow or lunge reaching a raised shield that doesn't meet it logs why,
## for the box's journal: how far the striker's body lay off its holder's
## facing, the facing, and stunned, in a bash's moment or its hands not free
## when so. The holder is named by kind, never by name or id ("a player's", "a
## companion's", a resident by trade): the journal is read by grep.
const FACING_WORDS: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
func _log_guard_miss(target: GridEntity, source: GridEntity, what: String) -> void:
	var why: Array[String] = []
	if is_stunned(target):
		why.append("stunned")
	if tick < target.bash_moment_until:
		why.append("in a bash's moment")
	if not holds_in_hands(target):
		why.append("hands not free")
	var way := "none"
	if target.facing != Vector2i.ZERO:
		way = FACING_WORDS[posmod(roundi(rad_to_deg(atan2(float(target.facing.x), -float(target.facing.y))) / 45.0), 8)]
	_log("guard: %s raised shield misses %s's %s (off %d°, facing %s%s)" % [_whose(target), source.name, what,
			roundi(rad_to_deg(off_facing(target, source))), way, "" if why.is_empty() else ", " + ", ".join(why)])


## [param body] named by kind for a journal line (no player's name or id):
## "a player's", "a companion's", a resident by trade ("a smith's"), anything
## else by its node name.
func _whose(body: GridEntity) -> String:
	if body is Player:
		return "a player's"
	if body is Companion:
		return "a companion's"
	if "trade" in body and not str(body.get("trade")).is_empty():
		return "a %s's" % str(body.get("trade"))
	return "%s's" % body.name


## 340 amended (5) (the coordinator's: a companion shouts when her player is
## flanked; companions call it, voice words it): whether [param body], holding
## a shield (a block verb in its left hand, raised or lowered), has two or
## more foes fighting it within their own reach (a monster whose target it
## is: adjacent with no wall between, or within its told lunge's reach) where
## no one of the eight facings covers them all by its shield's own arc and
## the near edge of each body (guarding's rule, so it never says otherwise
## than the shield would). False with no shield, with one foe, or with two
## one facing covers (two on neighbouring sides, from the diagonal between).
## Server side, read only; it may change each tick as they move.
func is_flanked(body: GridEntity) -> bool:
	if not _alive(body) or not holds_in_hands(body):
		return false
	var held: String = body.slots[Items.LEFT_HAND]
	var verb := Items.verb_of(held) if not held.is_empty() else {}
	if verb.get("kind") != "block":
		return false
	var foes: Array[GridEntity] = []
	for each in _entities:
		if each == body or not (each is Monster) or not _alive(each) or each.hp <= 0 or (each as Monster).target != body:
			continue
		var reach := int((each as Monster).lunge.get("reach", 1)) if not (each as Monster).lunge.is_empty() else 1
		if can_melee(each.tile, body.tile) or distance(each.tile, body.tile) <= reach:
			foes.append(each)
	if foes.size() < 2:
		return false
	var arc := float(verb["arc"]) * PI / 4.0 + 0.01
	for k in 8:
		var facing := Vector2.UP.rotated(deg_to_rad(45.0 * k))
		if foes.all(func(foe: GridEntity) -> bool: return _off_from(facing, body, foe) <= arc):
			return false
	return true


## How far [param source]'s body lies off [param target]'s facing, in
## radians (340 amended (2), the coordinator's: a guard meets a blow when
## any of the striker's body is in its arc, not only its centre, so a
## straight-ahead guard isn't skipped by a body standing off the line): its
## centre's angle less the half-angle its body spans from there, never
## under 0. A body on the grid is its cell's inscribed circle (half a cell
## across each way: its cell's, without the corners, so a neighbour a
## diagonal off stays off a straight-ahead guard), a free body FREE_RADIUS.
func off_facing(target: GridEntity, source: GridEntity) -> float:
	return _off_from(Vector2(target.facing), target, source)


## off_facing for [param facing] (one [param target] might turn to): flanked
## asks it of each of the eight.
func _off_from(facing: Vector2, target: GridEntity, source: GridEntity) -> float:
	var at := body_centre(source) - body_centre(target)
	if at.length() < 0.001 or facing == Vector2.ZERO:
		return 0.0
	var radius := FREE_RADIUS if free_body(source) else 0.5
	return maxf(0.0, absf(facing.angle_to(at)) - asin(clampf(radius / at.length(), 0.0, 1.0)))


## 340 amended: [param target]'s lowered shield, guarding its arm's side
## against [param source]: not raised, a shield in its left hand, the source
## within LOWERED_ARC of its left (facing turned a quarter left), not stunned,
## winded, broken or in a bash's moment. Its verb with absorb at
## LOWERED_ABSORB_SHARE and "lowered" true, else {}. Only _meet_guard reads
## it: the monsters' AI (guarding) sees a lowered shield as no guard.
func lowered_guard(target: GridEntity, source: GridEntity) -> Dictionary:
	if not target.raised.is_empty() or target.facing == Vector2i.ZERO or not holds_in_hands(target) or is_stunned(target):
		return {}
	if target.winded or tick < target.guard_broken_until or tick < target.bash_moment_until:
		return {}
	if not is_instance_valid(source) or source.tile == target.tile:
		return {}
	var held: String = target.slots[Items.LEFT_HAND]
	if held.is_empty() or not "shield" in Items.def(held).get("tags", []):
		return {}
	var verb := Items.verb_of(held)
	if verb.get("kind") != "block":
		return {}
	var left := Vector2(target.facing.y, -target.facing.x)
	if absf((body_centre(source) - body_centre(target)).angle_to(left)) > LOWERED_ARC * PI / 4.0 + 0.01:
		return {}
	var lowered := verb.duplicate()
	lowered["absorb"] = float(verb["absorb"]) * LOWERED_ABSORB_SHARE
	lowered["lowered"] = true
	return lowered


## A blow of [param amount] damage and [param force] (its push before
## knockback_min_force; 0 for a shot) from [param source] on
## [param target], met by its guard (guarding; decision 340): null when
## there is none, else [damage, force] what is left. A blow weighs its
## damage plus its force: the guard pays the verb's stamina times that (at
## least 1) and takes absorb of both (a shield all, a sword half, the
## damage taken off rounded up). A blow weighing breaks_at or more (a
## brute's, a hammer's; never a [param shot]), or too little stamina,
## breaks it: the blow lands whole, the shield is lowered, its holder
## stunned GUARD_BREAK_STUN and unable to raise one again for
## GUARD_BROKEN_TICKS. A [param crushing] blow (a wound-up one, decision
## 392) breaks it whatever it weighs. A player's guard is the exception
## (340 amended (2), _meet_player_guard): never broken by a blow, never a
## stun for having raised it. [param told]: a told blow (Hit.told, a
## lunge's), which a player's raised shield takes whole (340 amended (4)).
func _meet_guard(target: GridEntity, source: GridEntity, amount: int, force: float, shot := false,
		crushing := false, told := false) -> Variant:
	var verb := guarding(target, source)
	if verb.is_empty() and told and target.raised == "block" and not is_sheltered(target):
		_log_guard_miss(target, source, "told lunge" if shot else "told blow")
	if verb.is_empty():
		verb = lowered_guard(target, source)  # 340 amended: its shield's side, at half.
	if verb.is_empty() or is_sheltered(target):
		return null  # (Arriving, decision 661: nothing reaches its guard.)
	var weight := amount + force
	var slot := Items.LEFT_HAND if target.raised == "block" or verb.get("lowered", false) else Items.RIGHT_HAND  # As found.
	var steady := float(Items.strength_value(slot_strength(target, slot), "guard_stamina", 1.0))
	var cost := maxi(1, ceili(float(verb["stamina"]) * weight * steady))
	if target is Player:
		return _meet_player_guard(target as Player, source, verb, slot, amount, force, cost, shot, crushing, told)
	_mark_fight(source, target)  # A blow met is still a fight (804, combat's side).
	target._world_note_exertion(tick)
	var heavy := (weight >= float(verb["breaks_at"]) or crushing) and not shot
	if heavy or target.max_stamina > 0 and target.stamina < cost:
		if heavy and target.max_stamina > 0:
			target.stamina = maxi(0, target.stamina - cost)  # 340 amended: one short of stamina keeps what it has.
		target.raised = ""
		target.guard_broken_until = tick + GUARD_BROKEN_TICKS
		_stun_for(target, GUARD_BREAK_STUN, &"broken")
		_log("guard: %s's guard broken by %s (a blow of %d, force %.2f)" % [target.name, source.name, amount, force])
		target._world_guarded(true)
		guard_met.emit(target, source, true)
		return [amount, force]
	if target.max_stamina > 0:
		target.stamina -= cost
	var absorb := clampf(float(verb["absorb"]), 0.0, 1.0)
	_log("guard: %s takes %s's blow (%d, force %.2f) for %d stamina" % [target.name, source.name, amount, force, cost])
	target._world_guarded(false)
	guard_met.emit(target, source, false)
	if target.raised == "block" and not shot:
		_stun_for(source, SHIELD_RECOIL_STUN, &"guarded")  # 340 amended: thrown back off it, the holder's opening.
	_credit(target, slot, "guarded")
	if slot == Items.RIGHT_HAND and target.slots[slot] == "sword" and source is Monster:
		practise(target, "swordplay", ART_DEED_PARRY * _art_worth(source))  # 766.
	return [maxi(0, amount - ceili(amount * absorb - 0.001)), force * (1.0 - absorb)]


## A player's guard meeting a blow (340 amended (2), the coordinator's
## rulings on combat's guard table, Jeff's rule that a choice is a bonus,
## never a penalty): what _meet_guard returns. Its weight sets only the
## stamina it costs; no blow breaks it and nothing stuns its holder for
## having raised it. A shield short of the stamina gives out: the blow
## lands whole, the shield is lowered and can't come up for
## GUARD_BROKEN_TICKS. The sword's parry (the right hand's, made without
## asking) is never worse than a bare hand: it costs at most parry_cap, and
## a blow it can't hold (crushing, of its breaks_at or more, or one it
## hasn't the stamina for) it doesn't meet: null, nothing paid.
## A [param told] blow (340 amended (4), the coordinator's ruling: one rule a
## player can learn) met on the raised shield is taken whole, so nothing
## pushes, for at most a light blow's stamina (parry_cap), and never gives it
## out: short of that stamina, it takes half (LOWERED_ABSORB_SHARE) for what
## is left and stays up. A lowered shield's side and the parry are as above.
func _meet_player_guard(target: Player, source: GridEntity, verb: Dictionary, slot: int, amount: int, force: float,
		cost: int, shot: bool, crushing: bool, told := false) -> Variant:
	var heavy := crushing and not shot
	var held := (told or heavy) and slot == Items.LEFT_HAND and target.raised == "block"  # A wound-up blow is told.
	if slot == Items.RIGHT_HAND:
		cost = mini(cost, parry_cap(target))
		if heavy or amount + force >= float(verb["breaks_at"]) or target.max_stamina > 0 and target.stamina < cost:
			return null  # A parry it can't hold is none, as on a bare hand.
	elif held:
		cost = mini(cost, parry_cap(target))  # 340 amended (4): a told blow, a light blow's stamina at most.
	_mark_fight(source, target)  # A blow met is still a fight (804, combat's side).
	target._world_note_exertion(tick)
	var short := held and target.max_stamina > 0 and target.stamina < cost
	if short:
		cost = target.stamina  # 340 amended (4): short, it takes half and stays up.
	if target.max_stamina > 0 and target.stamina < cost:
		target.raised = ""
		target.guard_broken_until = tick + GUARD_BROKEN_TICKS
		_log("guard: %s's guard gives out under %s's blow (a blow of %d, force %.2f; %d stamina for %d)" % [
				target.name, source.name, amount, force, target.stamina, cost])
		target._world_guarded(true)
		guard_met.emit(target, source, true)
		return [amount, force]
	if target.max_stamina > 0:
		target.stamina -= cost
	var absorb := clampf(float(verb["absorb"]), 0.0, 1.0)
	if held:
		absorb = LOWERED_ABSORB_SHARE if short else 1.0  # 340 amended (4): whole, or half when short.
	_log("guard: %s takes %s's %s (%d, force %.2f) for %d stamina%s" % [target.name, source.name,
			"told blow" if held else "blow", amount, force, cost, ", short: half" if short else ""])
	target._world_guarded(false)
	guard_met.emit(target, source, false)
	if target.raised == "block" and not shot:
		_stun_for(source, SHIELD_RECOIL_STUN, &"guarded")  # 340 amended: thrown back off it, the holder's opening.
	_credit(target, slot, "guarded")
	if slot == Items.RIGHT_HAND and target.slots[slot] == "sword" and source is Monster:
		practise(target, "swordplay", ART_DEED_PARRY * _art_worth(source))  # 766.
	return [maxi(0, amount - ceili(amount * absorb - 0.001)), force * (1.0 - absorb)]


## The most [param target]'s parry costs (340 amended (2), the coordinator's
## cap): what one light blow of its own costs (swing_cost), so a parry made
## without asking never takes the stamina its own blows want.
func parry_cap(target: GridEntity) -> int:
	return maxi(1, swing_cost(target))


## Whether [param source]'s blows can be told ones (340 amended (4), the
## coordinator's pick: weapons only): anyone's but a beast's, a kind on the
## "wild" side (the wolves, the old grey, the great bear, the boars, the hill
## cat), whose blows and told moves stay as they were. People and the dead
## strike with arms, a weapon or none.
func strikes_told(source: GridEntity) -> bool:
	return not (source is Monster and str((Monster.kinds().get(kind_of(source), {}) as Dictionary).get("side", "")) == "wild")


## A told move's harm met by [param body]'s raised shield (340 amended (3),
## the coordinator's rule 2, enemy-ai's option (c)): what is left of
## [param harm]. A told move is stepped out of; a raised shield facing it
## takes it whole (340 amended (4), one rule with a told blow's) for the
## stamina a point of harm costs, at most a light blow's (parry_cap), never
## breaks and stuns no one, and its maker isn't thrown back. Short of that
## stamina it takes half (LOWERED_ABSORB_SHARE) for what is left and stays
## up: a shield never gives out to a told move. Facing:
## [param way] is the told line's direction, the way [param by] comes along
## (a charge's, a throw's, a cone's), read as -way against the holder's
## facing so a shield turned onto the line meets him whatever cell he
## arrives in; Vector2.ZERO (a ring, a spin) reads his body (off_facing).
## A sword's parry and a lowered shield meet no told move.
## [param stunned_until]: the holder's stunned_until_tick as it stood before
## this move's own push or launch, for a site that pushes first (the hurl,
## the told charge): the stagger the move itself gives never keeps its own
## shield from meeting it (dungeon's site tests). -1 reads it now.
func told_guard(body: GridEntity, by: GridEntity, harm: int, way := Vector2.ZERO, stunned_until := -1) -> int:
	var stunned := tick < (body.stunned_until_tick if stunned_until < 0 else stunned_until)
	if harm <= 0 or body.raised != "block" or is_sheltered(body) or not holds_in_hands(body) or stunned:
		return harm
	if tick < body.bash_moment_until or body.facing == Vector2i.ZERO or not is_instance_valid(by) or by == body:
		return harm
	var verb := Items.verb_of(body.slots[Items.LEFT_HAND]) if not body.slots[Items.LEFT_HAND].is_empty() else {}
	if verb.get("kind") != "block":
		return harm
	var off := absf(Vector2(body.facing).angle_to(-way)) if way != Vector2.ZERO else off_facing(body, by)
	if off > float(verb["arc"]) * PI / 4.0 + 0.01:
		return harm
	var steady := float(Items.strength_value(slot_strength(body, Items.LEFT_HAND), "guard_stamina", 1.0))
	var cost := mini(maxi(1, ceili(float(verb["stamina"]) * harm * steady)), parry_cap(body))
	_mark_fight(by, body)
	body._world_note_exertion(tick)
	var short := body.max_stamina > 0 and body.stamina < cost
	if short:
		cost = body.stamina  # 340 amended (4): short, it takes half and stays up.
	if body.max_stamina > 0:
		body.stamina -= cost
	var absorb := LOWERED_ABSORB_SHARE if short else 1.0
	var left := maxi(0, harm - ceili(harm * absorb - 0.001))
	_log("guard: %s takes %s's told move on its shield (%d harm, %d left) for %d stamina" % [body.name, by.name, harm, left, cost])
	body._world_guarded(false)
	guard_met.emit(body, by, false)
	_credit(body, Items.LEFT_HAND, "guarded")
	return left


## A told move landing on [param body] (340 amended (3); enemy-ai's sites
## and the draugr's): [param harm] is the move's whole harm, its launch's
## impact counted in it (as BoarKing._gore counts it). It meets the guard
## first on the whole (told_guard, [param way] as there); then, with
## [param impulse] over 0, the body is launched along [param push_dir]
## unchanged (the guard never shortens the throw) and the launch's impact
## comes out of what is left; the rest lands as &"attack". With no impulse
## nothing is launched and what is left lands whole. What it took in all.
## Taken whole on a shield (340 amended (4)) nothing is left, but the throw
## still throws and a wall's impact, the launch's own, still lands.
## Server only.
## Which moves come here (the coordinator's ruling on 340 amended (3)): only
## a told move that skips a raised guard today (the draugr's spin, throw,
## hurl and charge; the bear's swipe, slam and charge; the grey's lunge; the
## king's charge; the cat's pounce; Skeech's ambush). A told move that already meets the guard
## as a plain blow (the robber's lunge, World._meet_guard in
## Monster._tend_ambush) keeps that path whole, full absorb and its maker
## thrown back: a raised shield never does less than it did. monster_test
## _test_lunge fails if the robber's lunge is routed here.
func told_hit(by: GridEntity, body: GridEntity, harm: int, push_dir: Vector2, impulse: float, way := Vector2.ZERO) -> int:
	if not _alive(body):
		return 0
	var left := told_guard(body, by, harm, way)
	var impact := 0
	if impulse > 0.0 and push_dir != Vector2.ZERO:
		impact = int(launch(by, body, push_dir, impulse)["impact_damage"])
	var rest := maxi(0, left - impact)
	if rest > 0 and _alive(body):
		damage(body, rest, by, &"attack")
	return rest + impact


## Whether [param by]'s arrow spares [param body] (decision 456; Jeff:
## "arrows dont harm friendlies, but it might hit and stick out for a
## little while"): a player's or a companion's shot ends at a resident, a
## companion or a player on the line, no harm, no stagger, no ailment (the
## views stick the arrow in them a while). A monster's is never stopped.
static func spares(by: GridEntity, body: GridEntity) -> bool:
	return (by is Player or by is Companion) and (body is Resident or body is Companion or body is Player)


## Where [param by]'s shot at [param angle] would go with the bow in its
## hands, reaching [param cells] (its longest step's when under 0; decision
## 583): {end: the point it stops at (cell units, a cell's centre at
## Vector2(cell)), cell: the last cell it crosses (its own if none), hit:
## the first body on the way, or null, struck: what stopped it, &"body"
## or shot_ray's}; {} with no bow. The server's shoot, a client's aim while
## drawing (Main) and an archer's clear shot (Monster) read the same ray.
func shot_aim(by: GridEntity, angle: float, cells := -1) -> Dictionary:
	var verb := Items.verb_of(drawn_with(by))
	if verb.is_empty() or not is_finite(angle):
		return {}
	var start := shot_origin(by)
	var ray := shot_ray(by.tile, angle, int(verb["cells"]) if cells < 0 else cells, start)
	var out := {"end": ray["end"], "cell": by.tile, "hit": null, "struck": ray["struck"]}
	var way := Vector2.from_angle(angle)
	for cell: Vector2i in ray["cells"]:
		out["cell"] = cell
		var body: GridEntity = _occupancy.get(cell)
		if body != null and body != by:
			out["hit"] = body
			out["struck"] = &"body"
			out["end"] = start + way * maxf(0.0, way.dot(Vector2(cell) - start))  # Abreast of its centre.
			break
	return out


## The ray of a shot from [param from]'s centre at [param angle] (radians
## on the grid; decision 583), at most [param cells] away as
## World.distance counts (Chebyshev: as far along a diagonal as straight):
## {cells: every cell it crosses, in order, not its own; where it passes
## exactly through a corner, both cells beside it too (a supercover: no
## slipping between two bodies), end: the point it stops at, struck: what
## stopped it, &"wood" (a closed door), &"stone" (a wall, higher ground,
## the map's end) or &"ground" (its range spent: it comes down past end);
## &"body" is shot_aim's, a body on the way}.
## A wall edge or a closed door is crossed as sight is
## (_sight_crosses_edge); over relief (decision 525) the arrow flies from
## the eye toward the aim height over the range's end, and ground above
## that stops it. [param origin]: where in [param from] it starts, a free
## body's centre (688, combat's side; shot_origin); the cell's centre if not
## given.
func shot_ray(from: Vector2i, angle: float, cells: int, origin := Vector2(NAN, NAN)) -> Dictionary:
	var out: Array[Vector2i] = []
	var start := origin if origin.is_finite() else Vector2(from)
	var result := {"cells": out, "end": start, "struck": &"ground"}
	if cells <= 0 or not is_finite(angle):
		return result
	var way := Vector2.from_angle(angle)
	way = Vector2(0.0 if absf(way.x) < 1e-9 else way.x, 0.0 if absf(way.y) < 1e-9 else way.y)
	var reach := float(cells) / maxf(absf(way.x), absf(way.y))
	var s := Vector2i(1 if way.x > 0.0 else -1, 1 if way.y > 0.0 else -1)
	var delta := Vector2(INF if way.x == 0.0 else 1.0 / absf(way.x), INF if way.y == 0.0 else 1.0 / absf(way.y))
	# The ray's length to the first cell side across, each axis (half a cell from the centre).
	var next := Vector2(INF if way.x == 0.0 else (float(from.x) + 0.5 * s.x - start.x) / way.x,
		INF if way.y == 0.0 else (float(from.y) + 0.5 * s.y - start.y) / way.y)
	var top := height_at(from)
	var eye := elevation_at(from) + Relief.EYE_M
	var aim_at: Vector2i = Vector2i((start + way * reach).round())
	var drop_per_cell := (eye - elevation_at(aim_at) - Relief.AIM_M) / reach
	var at := from
	while true:
		var t := minf(next.x, next.y)
		if t > reach + 1e-6:
			result["end"] = start + way * reach
			return result
		var step := Vector2i(s.x if next.x - t < 1e-6 else 0, s.y if next.y - t < 1e-6 else 0)
		var point := start + way * t
		if step.x != 0 and step.y != 0:
			for side: Vector2i in [Vector2i(step.x, 0), Vector2i(0, step.y)]:
				if not edge_blocks_sight(at, side) and _shot_open(from, at + side, eye, drop_per_cell, top):
					out.append(at + side)
		if _sight_crosses_edge(at, step):
			result["end"] = point
			result["struck"] = _edge_struck(at, step)
			return result
		if not _shot_open(from, at + step, eye, drop_per_cell, top):
			result["end"] = point
			result["struck"] = &"stone"
			return result
		at += step
		out.append(at)
		next += Vector2(delta.x if step.x != 0 else 0.0, delta.y if step.y != 0 else 0.0)
	return result


## Whether a shot from [param from] flies through [param cell]: ground or
## water, and not above the arrow (shot_ray's line, or without relief no
## higher than the shooter's cell).
func _shot_open(from: Vector2i, cell: Vector2i, eye: float, drop_per_cell: float, top: float) -> bool:
	if not (is_walkable(cell) or is_water(cell)):
		return false
	if _relief_given:
		return elevation_at(cell) <= eye - drop_per_cell * Vector2(from).distance_to(Vector2(cell))
	return height_at(cell) <= top


## What a shot crossing from [param at] by [param step] meets on the edge
## that stops it: &"wood" for a closed door on any edge of the way, else
## &"stone".
func _edge_struck(at: Vector2i, step: Vector2i) -> StringName:
	var edges: Array = [[at, step]]
	if step.x != 0 and step.y != 0:
		var via_x := Vector2i(step.x, 0)
		var via_y := Vector2i(0, step.y)
		edges = [[at, via_x], [at + via_x, via_y], [at, via_y], [at + via_y, via_x]]
	for edge: Array in edges:
		var door := door_across(edge[0], edge[1])
		if door != null and not door.open:
			return &"wood"
	return &"stone"


## Whether [param entity] carries the key to [param lock] (a thing whose
## catalog "opens" is it), in its pack or a hand: World.key_check's own.
func holds_key(entity: GridEntity, lock: String) -> bool:
	if lock.is_empty() or not is_instance_valid(entity):
		return false
	for id in entity.slots:
		if not id.is_empty() and Items.opens_of(id) == lock:
			return true
	return false


## [param by] uses what is in its slot [param slot], by the thing's catalog
## use: a bandaging kit ("bandage") bandages [param by] (try_bandage). A
## thing with effects (food, a draught, a
## charm) is consumed, whatever its use is called ("eat", "drink"...): its
## buffs go on [param by] (add_buff) and it is gone. A key is used by
## carrying it (holds_key). False, and nothing happens, if it cannot.
func try_use(by: GridEntity, slot: int) -> bool:
	if not Net.is_authority() or not _can_handle(by) or is_stunned(by):
		return false
	if slot < 0 or slot >= by.slots.size() or by.slots[slot].is_empty():
		return false
	var id := by.slots[slot]
	var effects: Array = Items.def(id).get("effects", [])
	if not effects.is_empty():
		var uid := take_item(by, by, slot)
		if uid == 0:
			return false
		items.end(uid, "consumed", "by %s" % _label_of(by), zone.name, by.tile)
		for effect: Dictionary in effects:
			add_buff(by, effect["kind"], effect["amount"], effect["ticks"])
		_log("use: %s consumed %s" % [by.name, id])
		return true
	if not str(Items.def(id).get("cooks", "")).is_empty():
		return try_cook(by, slot)  # A raw thing at a fire (805 amended (3)).
	match str(Items.def(id).get("use", "")):
		"bandage":
			return try_bandage(by, by)
		"fish":
			return try_fish(by)
	return false


## Puts a buff on [param entity]: [param kind] (Items.BUFF_KINDS) raised by
## [param amount] for [param ticks]. Buffs of a kind do not add up: one on
## already keeps the larger amount and the later end (a second meal tops
## the first up, it does not double it). Mass shows at once (_weigh).
func add_buff(entity: GridEntity, kind: String, amount: float, ticks: int) -> void:
	if not Net.is_authority() or kind not in Items.BUFF_KINDS or amount <= 0.0 or ticks <= 0:
		return
	var now: Dictionary = entity.buffs.duplicate(true)
	var had: Array = now.get(kind, [])
	now[kind] = [maxf(amount, float(had[0])) if not had.is_empty() else amount,
		maxi(tick + ticks, int(had[1])) if not had.is_empty() else tick + ticks]
	if kind == "heal":
		# Its start: the drink's own tick heals nothing (682), whichever runs
		# first. One renewed keeps the start it had, so a renewal loses no
		# tick (682 amended: a rest camp's renews every second).
		now[kind].append(int(had[2]) if had.size() > 2 else tick)
	entity.buffs = now
	_buffed[entity] = true
	if kind == "mass":
		_weigh(entity)
	buff_changed.emit(entity, kind, &"started" if had.is_empty() else &"renewed")


## How much [param kind] is raised on [param entity] now (0 for none): for
## whatever reads aura or wits; mass is already in its mass.
func buff(entity: GridEntity, kind: String) -> float:
	var on: Array = entity.buffs.get(kind, [])
	return float(on[0]) if not on.is_empty() else 0.0


## The aura's multiplier at its most (789; the plan's x3, a draft): the
## aura is the multiplier over this, so 0..1.
const AURA_MOST := 3.0
## Seconds of night out of doors count this many times over toward a
## charm's charge (789: "faster at night").
const CHARM_NIGHT := 2.0
## Who wears a charm in its charm slot (789), for _tend_charms.
var _charmed: Dictionary[GridEntity, bool] = {}


## The uid of the charm [param entity] wears in its charm slot (789), 0 for
## none: a thing worn there with a "cap" (a charm's).
func worn_charm(entity: GridEntity) -> int:
	if entity.slots.size() <= Items.CHARM or entity.slots[Items.CHARM].is_empty():
		return 0
	if not Items.worn_of(entity.slots[Items.CHARM]).has("cap"):
		return 0
	return slot_uid(entity, Items.CHARM)


## How much [param uid]'s charge grows in one second worn by
## [param entity] (789): its cap over its "hours" of wearing, more at night
## out of doors (CHARM_NIGHT).
func charm_rate(entity: GridEntity, uid: int) -> float:
	var worn := Items.worn_of(items.id_of(uid))
	var rate := float(worn.get("cap", 0.0)) / maxf(float(worn.get("hours", 6.0)) * 3600.0, 1.0)
	return rate * (CHARM_NIGHT if Companion.is_night() and entity.zone == zone.name else 1.0)


## [param entity]'s slots changed: whether it wears a charm now, and its
## aura (789), which jumps at once on and off.
func _wear_charm(entity: GridEntity) -> void:
	if not (entity is Player or entity is Companion):
		return
	if worn_charm(entity) != 0:
		_charmed[entity] = true
	else:
		_charmed.erase(entity)
	_show_aura(entity)


## Once a second, each worn charm in this zone charges toward its cap (789;
## the plan: "about two evenings to its cap", by time worn online). Nothing
## takes it away: downed, dropped or traded, the charge stays in the charm.
func _tend_charms() -> void:
	if _charmed.is_empty() or tick % TICK_RATE != 0:
		return
	# A freed key is never looked up or erased (a typed dictionary refuses
	# one; decision 572 amended): the live ones are kept.
	if _charmed.keys().any(func(held: Variant) -> bool: return not is_instance_valid(held)):
		var live: Dictionary[GridEntity, bool] = {}
		for held: Variant in _charmed.keys():
			if is_instance_valid(held):
				live[held] = true
		_charmed = live
	for entity: GridEntity in _charmed.keys():
		if entity.zone != zone.name or not entity.spawned:
			continue
		var uid := worn_charm(entity)
		if uid == 0:
			_charmed.erase(entity)
			_show_aura(entity)
			continue
		var cap := float(Items.worn_of(items.id_of(uid)).get("cap", 0.0))
		var charge := items.charge_of(uid)
		if charge < cap:
			items.set_charge(uid, minf(charge + charm_rate(entity, uid), cap))
		_show_aura(entity)  # Set only when it changes.


## [param entity]'s aura (789, phase 1): (1 + its worn charm's charge) over
## AURA_MOST, to the hundredth; 0 with no charm. Set only when it changes.
## (The floor and the Magic spoke come with the card's web, later.)
func _show_aura(entity: GridEntity) -> void:
	var uid := worn_charm(entity)
	var aura := 0.0 if uid == 0 else snappedf(clampf((1.0 + items.charge_of(uid)) / AURA_MOST, 0.0, 1.0), 0.01)
	if not is_equal_approx(entity.aura, aura):
		entity.aura = aura


## Buffs whose time is up wear off (this zone's buffed only).
func _fade_buffs() -> void:
	if _buffed.is_empty():
		return
	# One freed some other way never goes into a typed variable, nor is
	# looked up or erased by (a typed dictionary refuses a freed key):
	# the live ones are kept (decision 572 amended).
	if _buffed.keys().any(func(held: Variant) -> bool: return not is_instance_valid(held)):
		var live: Dictionary[GridEntity, bool] = {}
		for held: Variant in _buffed.keys():
			if is_instance_valid(held):
				live[held] = true
		_buffed = live
	for entity: GridEntity in _buffed.keys():
		if entity.zone != zone.name:
			continue
		_heal_tick(entity)
		var now: Dictionary = entity.buffs.duplicate(true)
		var faded: Array[String] = []
		for kind: String in entity.buffs:
			if int(entity.buffs[kind][1]) <= tick:
				now.erase(kind)
				faded.append(kind)
		if faded.is_empty():
			continue
		entity.buffs = now
		if now.is_empty():
			_buffed.erase(entity)
		if "mass" in faded:
			_weigh(entity)
		for kind in faded:
			_log("buff: %s's %s wore off" % [entity.name, kind])
			buff_changed.emit(entity, kind, &"faded")


## A heal buff on [param entity] (decision 682; physics' rules) gives its
## amount in hp a second, whole hp at TICK_RATE (_carried: 1 a second is 20
## over 200 ticks: the ticks after its start, on[2], to its end, so a drink
## heals its amount x ticks whether it came before this pass or after),
## never past max_hp (heal) nor to a downed body; a hit does not stop it
## and a bleed or a burn runs beside it. At death it ends (this pass fades it).
func _heal_tick(entity: GridEntity) -> void:
	var on: Array = entity.buffs.get("heal", [])
	if on.is_empty() or int(on[1]) < tick or (on.size() > 2 and tick <= int(on[2])):  # Its last tick heals too, then this pass fades it.
		return
	if entity.hp <= 0:
		var now: Dictionary = entity.buffs.duplicate(true)
		now["heal"] = [on[0], tick]
		entity.buffs = now
		return
	if not is_downed(entity):
		heal(entity, _carried(float(on[0]) / TICK_RATE, tick))


## How many cells [param by] can throw [param id]: its strength over the
## thing's weight (square root: a sack goes a cell or two, a kit across a
## room), 1 to THROW_MAX.
func throw_reach(by: GridEntity, id: String) -> int:
	return clampi(floori(THROW_PER_STRENGTH * by.strength / sqrt(maxf(Items.weight_of(id), 0.5))), 1, THROW_MAX)


## [param cell] if it has room for one more thing, else the nearest that
## does, within GROUND_SPILL (dry floor); NO_CELL if none.
func _ground_room(cell: Vector2i, uid := 0) -> Vector2i:
	for radius in GROUND_SPILL + 1:
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var each := cell + Vector2i(dx, dy)
				# Nothing put down on a level link's cell (decision 571).
				if is_walkable(each) and not is_water(each) and not is_link_cell(each) \
						and _ground_takes(zone.ground.get(each, PackedInt32Array()), uid):
					return each
	return NO_CELL


## Whether [param cell] could take [param uid] (0: anything) on the ground
## itself, as put_on_ground's nearest try: walkable, dry, no level link, room
## left (Main's far room for a re-lay's gathered pile, 790 amended (12)).
func ground_has_room(cell: Vector2i, uid := 0) -> bool:
	var there: PackedInt32Array = zone.ground.get(cell, PackedInt32Array())
	return is_walkable(cell) and not is_water(cell) and not is_link_cell(cell) and _ground_takes(there, uid)


## Whether a cell holding [param there] has room for [param uid] (0: for
## anything): fewer than GROUND_PER_CELL heaps, a stackable kind's units
## a heap up to its stack (decision 619), or a heap of its kind with room.
func _ground_takes(there: PackedInt32Array, uid := 0) -> bool:
	var of_kind := {}
	for each in there:
		var id := items.id_of(each)
		of_kind[id] = int(of_kind.get(id, 0)) + 1
	var heaps := 0
	for id: String in of_kind:
		heaps += ceili(float(of_kind[id]) / Items.stack_of(id))
	if heaps < GROUND_PER_CELL:
		return true
	var mine := items.id_of(uid) if uid != 0 else ""
	return not mine.is_empty() and int(of_kind.get(mine, 0)) % Items.stack_of(mine) != 0


## [param by] (a player or a companion, alive, not stunned, carrying a
## bandaging kit: a thing whose catalog use is "bandage") starts
## bandaging [param patient]: itself, or a player or a companion beside it,
## hurt, not already being bandaged or mending, both out of combat (no
## hostile within BANDAGE_SAFE, neither hurt for BANDAGE_CALM_TICKS). It
## takes BANDAGE_TICKS; moving, attacking or shoving, either of them hurt
## or a hostile coming near breaks it off (_tend_wounds). Done, the patient
## mends (mending 2): BANDAGE_HEAL hp, one every BANDAGE_REGEN_TICKS, while
## the bandager may walk away; a hurt stops it. The kit is gear: it is not
## used up. False, and nothing starts, if it cannot.
func try_bandage(by: GridEntity, patient: GridEntity) -> bool:
	if not Net.is_authority() or not _can_handle(by) or is_stunned(by) or not has_hands(by):
		return false
	if not is_instance_valid(patient) or not patient.spawned or patient.hp <= 0 or not has_hands(patient):
		return false
	if not bandage_within(by, patient):
		return false
	if patient.hp >= patient.max_hp or patient.mending != 0 or by.mending == 1 or _bandaging.has(by):
		return false
	if bandage_kit(by) < 0 or not calm(by) or not calm(patient):
		return false
	_bandaging[by] = {"patient": patient, "until": tick + BANDAGE_TICKS, "from": tick, "tile": by.tile,
		"exerted": by.last_exertion_tick()}
	patient.mending = 1
	by.tending = String(patient.name)  # The views' kneel and ruffle.
	if free_body(by):
		halt(by, tick)  # Its banked free steps dropped (713): one after this would break it before a view saw it.
	cure(patient, "bleed")  # A bandage stops bleeding at once (decision 375).
	_log("bandage: %s starts on %s" % [by.name, patient.name])
	bandage_changed.emit(by, patient, &"started")
	return true


## How far a bandager reaches its patient (decision 713; Jeff: "Player has
## no way to apply bandages to their companion"): a step beside, or within
## BANDAGE_REACH cells with a clear line (has_line_of_sight), in one zone.
const BANDAGE_REACH := 2


## Whether [param by] reaches [param patient] to bandage it (itself always).
func bandage_within(by: GridEntity, patient: GridEntity) -> bool:
	if patient == by:
		return true
	if patient.zone != by.zone:
		return false
	return can_melee(by.tile, patient.tile) \
			or distance(by.tile, patient.tile) <= BANDAGE_REACH and has_line_of_sight(by.tile, patient.tile)


## Why [param by] could not begin bandaging [param patient] now
## (try_bandage's checks, in its order), "" if they could: "gone",
## "not_beside", "no_wound", "mending", "busy", "no_kit", "hurt_now" (either
## hurt within BANDAGE_CALM_TICKS), "not_safe" (a monster within
## BANDAGE_SAFE of either). Said by companions in her words and to a player
## as a line (decision 625).
func bandage_refusal(by: GridEntity, patient: GridEntity) -> String:
	if not is_instance_valid(by) or not is_instance_valid(patient) or not patient.spawned or patient.hp <= 0 or not has_hands(patient):
		return "gone"
	if not bandage_within(by, patient):
		return "not_beside"
	if patient.hp >= patient.max_hp:
		return "no_wound"
	if patient.mending != 0:
		return "mending"
	if by.mending == 1 or _bandaging.has(by) or is_stunned(by) or not has_hands(by):
		return "busy"
	if bandage_kit(by) < 0:
		return "no_kit"
	if tick - by.hurt_tick < BANDAGE_CALM_TICKS or tick - patient.hurt_tick < BANDAGE_CALM_TICKS:
		return "hurt_now"
	if not calm(by) or not calm(patient):
		return "not_safe"
	return ""


## Why the last bandaging broken off (bandage_changed "interrupted") was:
## "patient_moved", "moved", "hurt", "not_safe", "gone" (decision 625).
var bandage_broke_why := ""


## The slot of [param entity]'s bandaging kit (a thing used to "bandage"), -1 if none.
func bandage_kit(entity: GridEntity) -> int:
	for slot in entity.slots.size():
		if not entity.slots[slot].is_empty() and Items.def(entity.slots[slot]).get("use") == "bandage":
			return slot
	return -1


## Out of combat: not hurt for BANDAGE_CALM_TICKS and no hostile within
## BANDAGE_SAFE cells (the cells round it looked at, not every monster).
func calm(entity: GridEntity) -> bool:
	if tick - entity.hurt_tick < BANDAGE_CALM_TICKS:
		return false
	for dy in range(-BANDAGE_SAFE, BANDAGE_SAFE + 1):
		for dx in range(-BANDAGE_SAFE, BANDAGE_SAFE + 1):
			var other: GridEntity = _occupancy.get(entity.tile + Vector2i(dx, dy))
			if other != null and other is Monster and other.hp > 0:
				return false
	return true


## Each tick: bandaging under way goes on, ends (the patient mends from
## now) or is broken off; and the mending mend.
func _tend_wounds() -> void:
	for by: GridEntity in _bandaging.keys():
		var job: Dictionary = _bandaging[by]
		var patient: GridEntity = job["patient"]
		if _alive(by) and by.zone != zone.name:
			continue  # Another zone's: its own step tends it.
		var broken := not _alive(by) or not _alive(patient)
		if not broken:
			broken = by.tile != job["tile"] or by.last_exertion_tick() != job["exerted"] \
					or by.hurt_tick >= job["from"] or patient.hurt_tick >= job["from"] \
					or not calm(by) or not calm(patient)
		if not broken and not bandage_within(by, patient):
			broken = true  # The patient gone out of reach (713; 625's "if target moves it interrupts", now past the reach).
		if broken:
			_bandaging.erase(by)
			if is_instance_valid(by):
				by.tending = ""
			if _alive(patient):
				patient.mending = 0
			bandage_broke_why = "gone" if not _alive(by) or not _alive(patient) else "patient_moved" if not bandage_within(by, patient) \
				else "moved" if by.tile != job["tile"] or by.last_exertion_tick() != job["exerted"] \
				else "hurt" if by.hurt_tick >= job["from"] or patient.hurt_tick >= job["from"] else "not_safe"
			_log("bandage: %s's bandaging of %s broken off" % [by.name, patient.name])
			bandage_changed.emit(by, patient, &"interrupted")
		elif tick >= int(job["until"]):
			_bandaging.erase(by)
			by.tending = ""
			patient.mending = 2
			_mending[patient] = {"left": BANDAGE_HEAL, "next": tick, "from": tick}  # The first hp as it is done (713).
			_log("bandage: %s bandaged %s" % [by.name, patient.name])
			bandage_changed.emit(by, patient, &"done")
	for patient: GridEntity in _mending.keys():
		if is_instance_valid(patient) and patient.zone != zone.name:
			continue
		var mend: Dictionary = _mending[patient]
		var stop := not _alive(patient) or patient.hurt_tick >= int(mend["from"])
		if not stop and tick >= int(mend["next"]):
			heal(patient, 1)
			mend["left"] = int(mend["left"]) - 1
			mend["next"] = tick + BANDAGE_REGEN_TICKS
			stop = int(mend["left"]) <= 0 or patient.hp >= patient.max_hp
		if stop:
			_mending.erase(patient)
			if is_instance_valid(patient):
				patient.mending = 0
			bandage_changed.emit(null, patient, &"mended")


# --- Fishing and cooking (805 amended (3)) --------------------------------------------

## A rod's reach: water within this many cells of the angler (any way round).
const FISH_REACH := 2
## Every body of water fishes (805 amended (11), "fishing that works"); one
## of fewer cells than this is small, and economy keeps it a thinner stock
## (fish_body_size, economy.json ponds.small).
const FISH_BODY_SMALL := 8
## The cast's flight: the float in the air, then on the water.
const FISH_CAST_TICKS := 15
## The wait after the cast lands, before the bite: FISH_WAIT_LEAST to
## FISH_WAIT_MOST ticks, a seeded roll per cast (the whole cast 15-30 s).
const FISH_WAIT_LEAST := 120
const FISH_WAIT_MOST := 270
## While fish feed (805 amended (10), Weather.fish_feeding) the wait's top
## comes down toward FISH_WAIT_KEEN: a bite sooner at dawn, at dusk and in
## rain, never later than FISH_WAIT_MOST; FISH_WAIT_LEAST stays.
const FISH_WAIT_KEEN := 160
## The bite: the float dips, the splash and its cue; at its end the catch
## lands or slips the hook. Long enough to answer (805 amended (11)): a
## click while the float is down strikes (try_strike), which cuts it short.
const FISH_BITE_TICKS := 30
## A strike at the bite (805 amended (11)): the cast's roll is taken times
## this, so a catch is likelier than a bite left alone (0.6 becomes 0.9 at
## economy's catch); never less likely. A bonus: the unanswered bite lands
## as it always did.
const FISH_STRIKE_ROLL := 2.0 / 3.0
## How long a cast's end ("landed", "missed") stays shown before it clears.
const FISH_END_TICKS := 8
## Without the pond's own stock (economy's pond_catch), a bite's chance.
const FISH_CATCH := 0.6
## Cooking at a fire: this many ticks, broken as a cast is.
const COOK_TICKS := 100
## How far from a fire cooking reaches, in cells either way (805 amended
## (11)): two, so the square's fire cooks from its seats round the pit
## (its place's rect, two out) and the Mughouse's hearth from the benches
## beside it; one cell left them all refused.
const COOK_REACH := 2

## A cast ([param state] &"cast"), the bite (&"bite"), a fish landed
## (&"caught", [param uid] the fish), the bite missed (&"missed") or a cast
## broken off (&"broken": fish_broke_why says why). Server only.
signal fishing_changed(by: GridEntity, state: StringName, uid: int)
## Cooking began (&"started"), was done (&"done", [param uid] the cooked
## thing) or broken off (&"broken": fish_broke_why). Server only.
signal cooking_changed(by: GridEntity, state: StringName, uid: int)

## Server: casts under way, angler -> {pond, at, tile, from, exerted, bite,
## ends, rod, roll, over (once landed or missed)}; cooking, cook -> {raw,
## made, slot, tile, from, exerted, until}.
var _fishing: Dictionary[GridEntity, Dictionary] = {}
var _cooking: Dictionary[GridEntity, Dictionary] = {}
## Why the last cast or cooking broke off: "moved", "hurt", "lowered", "gone".
var fish_broke_why := ""
## Where the last catch went, set before fishing_changed's "caught" (857):
## "self" (its angler's slots), "keeper" (a companion's, into her keeper's
## pack: she had no room), "ground" (at its angler's feet); "" for a miss.
var fish_landed_to := ""


## The hand holding a rod (a thing whose catalog use is "fish"), -1 if none.
func rod_hand(entity: GridEntity) -> int:
	for slot: int in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		if slot < entity.slots.size() and not entity.slots[slot].is_empty() and Items.def(entity.slots[slot]).get("use") == "fish":
			return slot
	return -1


## The slot holding a rod anywhere on [param entity] (805 amended (11)): a
## hand's first (rod_hand), else the pack's first; -1 if none.
func rod_slot(entity: GridEntity) -> int:
	var hand := rod_hand(entity)
	if hand >= 0:
		return hand
	for slot: int in Items.pack_slots_of(entity.slots):
		if slot < entity.slots.size() and not entity.slots[slot].is_empty() and Items.def(entity.slots[slot]).get("use") == "fish":
			return slot
	return -1


## Rods taken from the pack to cast (805 amended (11)): angler -> {rod_slot
## (where the rod came from and goes back to), held (what the right hand
## held, gone to rod_slot by the swap), tile (where it was taken up)}.
var _rod_put: Dictionary[GridEntity, Dictionary] = {}


## [param by]'s rod into its right hand from the pack, to cast (805 amended
## (11)): what that hand held goes to the rod's square by the swap, and both
## go back on its first step after the cast (_tend_rods) or at a blow. True
## with a rod in a hand (one already there: nothing moved).
func _rod_to_hand(by: GridEntity) -> bool:
	if rod_hand(by) >= 0:
		return true
	var from := rod_slot(by)
	if from < 0:
		return false
	var held := by.slots[Items.RIGHT_HAND]
	if not try_transfer(by, by, from, by, Items.RIGHT_HAND):
		return false
	if rod_hand(by) < 0:
		return false
	if not _rod_put.has(by):
		_rod_put[by] = {"rod_slot": from, "held": held, "tile": by.tile}
	return true


## [param by]'s rod back to the square it came from and what its right hand
## held back in that hand (805 amended (11)), if it was taken up to cast
## (_rod_to_hand). Taken from an empty hand, its square is kept for it (a
## catch skips it, _stow_catch, 805 amended (19)) unless the pack had no
## other room: then the first free pack square (animation's dry run, 11-11);
## with none, it stays in hand.
func _rod_back(by: GridEntity) -> void:
	var put: Dictionary = _rod_put.get(by, {})
	_rod_put.erase(by)
	if put.is_empty() or not is_instance_valid(by) or by.slots.size() <= Items.RIGHT_HAND:
		return
	var hand := rod_hand(by)
	if hand != Items.RIGHT_HAND:
		return  # Put away or moved by hand since: nothing to undo.
	var back := int(put["rod_slot"])
	if back >= by.slots.size():
		return
	var held := str(put["held"])
	if by.slots[back].is_empty() or (not held.is_empty() and by.slots[back] == held):
		try_transfer(by, by, Items.RIGHT_HAND, by, back)  # The swap: the rod back, the weapon to hand.
	elif held.is_empty():
		var free := free_pack_slot(by)
		if free >= 0:
			try_transfer(by, by, Items.RIGHT_HAND, by, free)


## The empty pack square [param by]'s rod came from while it is out to
## cast (_rod_put), kept for it (805 amended (19)); -1 if none.
func _rod_square(by: GridEntity) -> int:
	var put: Dictionary = _rod_put.get(by, {})
	if put.is_empty():
		return -1
	var square := int(put["rod_slot"])
	return square if square < by.slots.size() and by.slots[square].is_empty() else -1


## Each tick (805 amended (11)): a rod taken up to cast goes back once its
## angler has stepped off the cell it cast from and is not casting.
func _tend_rods() -> void:
	for by: GridEntity in _rod_put.keys():
		if not is_instance_valid(by) or not _alive(by):
			_rod_put.erase(by)
		elif not _fishing.has(by) and by.tile != _rod_put[by]["tile"]:
			_rod_back(by)


## The slot holding a pick (a thing that bites a seam, Seam.bites) on
## [param entity] (769 amended (13)): a hand's first, else the pack's
## first; -1 if none. As rod_slot.
func pick_slot(entity: GridEntity) -> int:
	if not is_instance_valid(entity):
		return -1
	for slot: int in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		if slot < entity.slots.size() and Seam.bites(entity.slots[slot]):
			return slot
	for slot: int in Items.pack_slots_of(entity.slots):
		if slot < entity.slots.size() and Seam.bites(entity.slots[slot]):
			return slot
	return -1


## Picks taken from the pack to dig (769 amended (13)): digger -> {pick
## (its id), pick_slot (the square it came from), out (what the hands held,
## right first: [id, hand, the square it went to]), tile (where it was taken
## up), from (the tick)}.
var _pick_put: Dictionary[GridEntity, Dictionary] = {}


## [param by]'s pick into its hands from the pack, to dig a seam (769
## amended (13), the coordinator after playtest's whole-loop run: a pick in
## the pack only walked him there): by try_equip (722, the double click's
## own), so what the right hand held goes to the pick's square and a thing
## in the left (a shield, a torch) to the first free one; with no room for
## it, try_equip's own line is told and nothing moves. Both go back on its
## first step off the cell or at once when it is struck (_tend_picks).
## Each take that moves anything keeps what the hands held at that take,
## never an older take's (769 amended (14), playtest's second run: a sword
## taken up by hand on the cell stayed in the pack and the rod came back).
## True with a pick in a hand (one already there: nothing moved).
func pick_to_hand(by: GridEntity) -> bool:
	var from := pick_slot(by)
	if from < 0:
		return false
	if from == Items.RIGHT_HAND or from == Items.LEFT_HAND:
		return true
	var before := by.slots.duplicate()
	var id := before[from]
	if not try_equip(by, by, from).is_empty():
		return false
	var out: Array = []
	for hand: int in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		var held := before[hand]
		if held.is_empty():
			continue
		var square := from if out.is_empty() else -1  # try_equip: the first out into the slot it left.
		if square < 0:
			for slot: int in Items.pack_slots_of(by.slots):
				if slot != from and slot < before.size() and before[slot].is_empty() and by.slots[slot] == held:
					square = slot
					break
		out.append([held, hand, square])
	# A take that moved anything is read against the hands he held now: an older record on this
	# cell (the pick put away by hand, another thing taken up) is stale (769 amended (14)).
	_pick_put[by] = {"pick": id, "pick_slot": from, "out": out, "tile": by.tile, "from": tick}
	return true


## [param by]'s pick back to its square and what its hands held back in
## them (769 amended (13)), if it was taken up to dig (pick_to_hand). Moved
## by hand since (the pick not in its right hand, or a thing not on the
## square it went to), that much is left as it is: nothing is undone that
## its player moved, and nothing is dropped.
func _pick_back(by: GridEntity) -> void:
	var put: Dictionary = _pick_put.get(by, {})
	_pick_put.erase(by)
	if put.is_empty() or not is_instance_valid(by) or by.slots.size() <= Items.RIGHT_HAND:
		return
	if by.slots[Items.RIGHT_HAND] != str(put["pick"]):
		return  # Put away or moved by hand since: nothing to undo.
	var back := int(put["pick_slot"])
	var out: Array = put["out"]
	if out.is_empty():
		if back < by.slots.size() and by.slots[back].is_empty():
			try_transfer(by, by, Items.RIGHT_HAND, by, back)
		else:
			var free := free_pack_slot(by)
			if free >= 0:
				try_transfer(by, by, Items.RIGHT_HAND, by, free)
		return
	for i in out.size():
		var entry: Array = out[i]
		var held := str(entry[0])
		var hand := int(entry[1])
		var square := int(entry[2])
		if square < 0 or square >= by.slots.size() or by.slots[square] != held:
			continue
		if i == 0:
			# The swap: the pick back to its square, the first thing to the right hand, then to its own.
			if back != square or not try_transfer(by, by, square, by, Items.RIGHT_HAND):
				return
			if hand != Items.RIGHT_HAND:
				try_transfer(by, by, Items.RIGHT_HAND, by, hand)
		elif by.slots[hand].is_empty():
			try_transfer(by, by, square, by, hand)


## Each tick (769 amended (13)): a pick taken up to dig goes back once its
## digger has stepped off the cell it was taken up on, or at once when it
## is struck (its weapon in hand again). Struck, its dig ends too, as a blow
## reels a rod in: an order at a seam still waiting (a click made while the
## pick wound up or cooled down) is dropped and a pick's blow winding up at
## one given up, so it would not take the pick up again a tick later; he
## stands weapon in hand till he clicks the seam again.
func _tend_picks() -> void:
	for by: GridEntity in _pick_put.keys():
		if not is_instance_valid(by) or not _alive(by):
			_pick_put.erase(by)
		elif by.slots.size() <= Items.RIGHT_HAND or by.slots[Items.RIGHT_HAND] != str(_pick_put[by]["pick"]):
			_pick_put.erase(by)  # The pick put away by hand: nothing to put back (769 amended (14)).
		elif by.hurt_tick >= int(_pick_put[by]["from"]):
			_end_dig(by)
			_pick_back(by)
		elif by.tile != _pick_put[by]["tile"]:
			_pick_back(by)


## [param by]'s dig at a seam ended (769 amended (13), struck): its waiting
## order at a seam dropped, its blow winding up at one given up.
func _end_dig(by: GridEntity) -> void:
	if is_instance_valid(by.action_target) and by.action_target is Seam and by.has_method("_clear_action"):
		by.call("_clear_action")
	var aimed: Variant = by.wind_up.get("target")
	if is_instance_valid(aimed) and aimed is Seam:
		cancel_wind_up(by)


## The water cell [param entity] would cast into: [param wanted] if it is
## water within FISH_REACH (a click on it, 805 amended (11)); else within
## FISH_REACH, the one most ahead of its facing, then the nearest; NO_CELL if none.
func cast_cell(entity: GridEntity, wanted := NO_CELL) -> Vector2i:
	if wanted != NO_CELL and wanted != entity.tile and fishes(wanted) \
			and absi(wanted.x - entity.tile.x) <= FISH_REACH and absi(wanted.y - entity.tile.y) <= FISH_REACH:
		return wanted
	var best := NO_CELL
	var best_score := -INF
	var ahead := Vector2(entity.facing).normalized() if entity.facing != Vector2i.ZERO else Vector2.ZERO
	for dy in range(-FISH_REACH, FISH_REACH + 1):
		for dx in range(-FISH_REACH, FISH_REACH + 1):
			var cell := entity.tile + Vector2i(dx, dy)
			if (dx == 0 and dy == 0) or not fishes(cell):
				continue
			var way := Vector2(dx, dy)
			var score := ahead.dot(way.normalized()) * 2.0 - way.length() * 0.5
			if score > best_score:
				best_score = score
				best = cell
	return best


## The stock [param cell]'s water fishes from (805 amended (8)), "" if it
## fishes none (not water: since 805 amended (11) every water cell is some
## body's): a fishing place over any cell of its body (maps' "fishing"
## place, Holdings' id: its stock and its name), else the body's own id,
## "<zone>/pool_<x>_<y>" or "<zone>/river_<x>_<y>" (pond_name). The angler's
## cell, [param _from], no longer decides: any bank of a body fishes it.
func pond_at(cell: Vector2i, _from := NO_CELL) -> String:
	return pond_in(zone.name, cell)


## The fishable water cells of [param zone_name] (fish_waters_of, laid once at least), for the asked fish
## answer (890 amended (1)); empty for a zone not laid.
func fish_cells(zone_name: String) -> Array:
	return (_fish_waters.get(zone_name, {}) as Dictionary).keys()


## Whether [param cell] is water that fishes (805 amended (11)): some body's,
## so not a well's (fish_waters_of). A click on it casts; is_water is what
## stops walkers.
func fishes(cell: Vector2i) -> bool:
	return (_fish_waters.get(zone.name, {}) as Dictionary).has(cell)


## pond_at in zone [param zone_name] (laid once at least).
func pond_in(zone_name: String, cell: Vector2i) -> String:
	var waters: Dictionary = _fish_waters.get(zone_name, {})
	var key := str(waters.get(cell, ""))
	if key.is_empty():
		return ""
	var body := "%s/%s" % [zone_name, key]
	if not _fish_stock_of.has(body):
		var stock := body
		if holdings != null:
			for id in holdings.places_in(zone_name):
				if str(holdings.place(id).get("kind", "")) != "fishing":
					continue
				for each: Vector2i in waters:
					if waters[each] == key and holdings.covers(id, each):
						stock = id
						break
				if stock != body:
					break
		_fish_stock_of[body] = stock
	return _fish_stock_of[body]


## What a stock (pond_at's) is called: its fishing place's name ("the
## pond"), else "the river" for a river's reach and "a pool" for a pool
## (805 amended (8)).
func pond_name(pond: String) -> String:
	if holdings != null and holdings.all_places().has(pond):
		return str(holdings.place(pond).get("name", ""))
	return "the river" if pond.get_file().begins_with("river_") else "a pool"


## [param terrain]'s fishable water (805 amended (8); every body since 805
## amended (11), Jeff's "fishing still doesn't work": water a player can
## see fishes): water cell -> its body's key. A body is 8-connected "water"
## (a ford is never water: it is walked, not fished). One a stream path runs
## through is the river, "river_<x>_<y>", narrow, bridged or wide; any other
## a pool, "pool_<x>_<y>", whatever its size. <x>, <y>: its first cell,
## least y then least x. Water under a building standing on it (a well,
## Level.ON_WATER; terrain "covered_water") is no body's: it doesn't fish.
static func fish_waters_of(terrain: Dictionary) -> Dictionary[Vector2i, String]:
	var covered: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in terrain.get("covered_water", []):
		covered[cell] = true
	var wet: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in terrain.get("water", []):
		if not covered.has(cell):
			wet[cell] = true
	var flowing: Dictionary[Vector2i, bool] = {}
	for stream: Dictionary in terrain.get("streams", []):
		for cell: Vector2i in stream.get("path", []):
			flowing[cell] = true
	var out: Dictionary[Vector2i, String] = {}
	var seen: Dictionary[Vector2i, bool] = {}
	for start: Vector2i in wet:
		if seen.has(start):
			continue
		seen[start] = true
		var body: Array[Vector2i] = [start]
		var river := false
		var first := start
		var i := 0
		while i < body.size():
			var cell := body[i]
			i += 1
			river = river or flowing.has(cell)
			if cell.y < first.y or cell.y == first.y and cell.x < first.x:
				first = cell
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var next := cell + Vector2i(dx, dy)
					if wet.has(next) and not seen.has(next):
						seen[next] = true
						body.append(next)
		var key := "%s_%d_%d" % ["river" if river else "pool", first.x, first.y]
		for cell in body:
			out[cell] = key
	return out


## How many cells the body of water [param pond] is (805 amended (11), for
## economy's thin stock on small water): a body's own id
## ("<zone>/pool_<x>_<y>", "<zone>/river_<x>_<y>") its cell count; a
## fishing place's id, or one not known, 0 (economy's full row).
func fish_body_size(pond: String) -> int:
	var zone_name := pond.get_base_dir()
	var key := pond.get_file()
	if holdings != null and holdings.all_places().has(pond):
		return 0
	return int(_fish_body_cells.get(zone_name, {}).get(key, 0))


## [param waters]' bodies (fish_waters_of's) by key -> how many cells.
static func fish_body_counts(waters: Dictionary) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for cell: Vector2i in waters:
		var key := str(waters[cell])
		out[key] = out.get(key, 0) + 1
	return out


## Whom a pond counts a cast for (economy's anglers): a player's id, a
## companion's keeper's; "" for anyone else.
func _angler_id(entity: GridEntity) -> String:
	if entity is Player:
		return (entity as Player).player_id
	if entity is Companion:
		return (entity as Companion).keeper_id
	return ""


## The longest wait for a bite while fish feed [param feeding] (0..1,
## Weather.fish_feeding): FISH_WAIT_MOST at 0, FISH_WAIT_KEEN at 1.
static func fish_wait_most(feeding: float) -> int:
	return roundi(lerpf(FISH_WAIT_MOST, FISH_WAIT_KEEN, clampf(feeding, 0.0, 1.0)))


## A cast's longest wait (983): the water's feeding [param feeding], or a
## fisher's own [param keen] when keener (economy's pond_keen: his visit's
## wanderer overcome, with BANK_BOAR; 0 otherwise, the wait as before).
static func cast_wait_most(feeding: float, keen: float) -> int:
	return fish_wait_most(maxf(feeding, keen))


## Why [param by] could not cast now (try_fish's checks, in its order), ""
## if it could: "no_rod" (none anywhere on it: since 805 amended (11) a rod
## in the pack goes to hand by itself), "busy", "no_water" (none within
## FISH_REACH), "fished_out" (its pond's stock is 0 today). [param wanted]:
## the water cell clicked, if one was (cast_cell). Every water cell fishes
## since 805 amended (11), so nothing says "nothing takes the line" any more.
func fish_refusal(by: GridEntity, wanted := NO_CELL) -> String:
	if rod_slot(by) < 0:
		return "no_rod"
	if _fishing.has(by) or _cooking.has(by) or _bandaging.has(by) or is_stunned(by) or not has_hands(by) or is_downed(by):
		return "busy"
	var at := cast_cell(by, wanted)
	var pond := pond_at(at, by.tile) if at != NO_CELL else ""
	if pond.is_empty():
		return "no_water"
	if economy != null and economy.has_method("pond_fish") and int(economy.call("pond_fish", pond)) <= 0:
		return "fished_out"
	return ""


## [param by] (a player or a companion with a rod on it) casts into the
## water within FISH_REACH (cast_cell: [param wanted], the water cell
## clicked, if it is in reach), any body of water (pond_at): a rod in the
## pack goes to its right hand first (_rod_to_hand, 805 amended (11)); the
## float flies (FISH_CAST_TICKS), sits (a seeded FISH_WAIT_LEAST to
## FISH_WAIT_MOST), then bites (FISH_BITE_TICKS), and the catch lands
## (economy's pond_catch, else FISH_CATCH) into its pack, or at its feet
## with the pack full. Moving, a blow, a hurt or lowering the rod reels in
## (_tend_fishing). Asked again while casting: at the bite it strikes
## (try_strike, 805 amended (11)); otherwise a click on water ([param
## wanted] given) leaves the cast be, and using the rod (none given) reels
## in. False, and nothing starts, if it cannot (fish_refusal).
func try_fish(by: GridEntity, wanted := NO_CELL) -> bool:
	if not Net.is_authority() or not _can_handle(by):
		return false
	if _fishing.has(by):
		if _fishing[by].has("over"):
			return true
		if str(by.fishing.get("state", "")) == "bite":
			return try_strike(by)
		if wanted == NO_CELL:
			_reel_in(by, "lowered")
		return true
	var no := fish_refusal(by, wanted)
	if not no.is_empty():
		# Counts only (805 amended (14)): the reason and who, never a name, id or cell.
		print("[fish] refused %s %s" % [no, "companion" if by is Companion else "player"])
		return false
	if not _rod_to_hand(by):
		return false
	var at := cast_cell(by, wanted)
	var pond := pond_at(at, by.tile)
	if at != by.tile:
		face(by, (at - by.tile).sign())
	var roll := RandomNumberGenerator.new()
	roll.seed = hash("%s:%d:%s" % [by.name, tick, at])
	var keen := 0.0
	if by is Player and economy != null and economy.has_method("pond_keen"):
		keen = float(economy.call("pond_keen", pond, _angler_id(by)))  # 983: his visit's wanderer overcome, with BANK_BOAR.
	var bite := tick + FISH_CAST_TICKS + roll.randi_range(FISH_WAIT_LEAST, cast_wait_most(Weather.fish_feeding(fields.region, DayNight.now()), keen))
	_fishing[by] = {"pond": pond, "at": at, "tile": by.tile, "from": tick, "exerted": by.last_exertion_tick(),
		"bite": bite, "ends": bite + FISH_BITE_TICKS, "rod": rod_hand(by), "roll": roll.randf()}
	by.fishing = {"state": "cast", "at": at}
	if free_body(by):
		halt(by, tick)  # Its banked free steps dropped, as a bandager's (713).
	if economy != null and economy.has_method("pond_cast"):
		economy.call("pond_cast", pond, _angler_id(by), at)
	_log("fish: %s casts into %s at %s" % [by.name, pond, at])
	fishing_changed.emit(by, &"cast", 0)
	return true


## The strike (805 amended (11)): a click while the float is down. During
## the bite the catch is decided now, the cast's roll taken times
## FISH_STRIKE_ROLL (likelier than a bite left alone); else nothing. True
## if it struck.
func try_strike(by: GridEntity) -> bool:
	if not Net.is_authority() or not _fishing.has(by) or str(by.fishing.get("state", "")) != "bite":
		return false
	_fishing[by]["roll"] = float(_fishing[by]["roll"]) * FISH_STRIKE_ROLL
	_fishing[by]["struck"] = true
	_land_catch(by)
	return true


## [param by]'s cast broken off for [param why] (fish_broke_why).
func _reel_in(by: GridEntity, why: String) -> void:
	_fishing.erase(by)
	if is_instance_valid(by):
		by.fishing = {}
	fish_broke_why = why
	_log("fish: %s reels in (%s)" % [by.name if is_instance_valid(by) else "?", why])
	fishing_changed.emit(by, &"broken", 0)
	if why == "hurt" or why == "gone":
		_rod_back(by)  # 805 amended (11): a blow puts the weapon back in hand at once.


## Why a job (a cast, cooking) begun as [param job] is broken now, "" if
## it is not: "gone" (dead or downed), "hurt", "moved" (a step, a blow).
func _job_broken(by: GridEntity, job: Dictionary) -> String:
	if not _alive(by) or is_downed(by):
		return "gone"
	if by.hurt_tick >= int(job["from"]):
		return "hurt"
	if by.tile != job["tile"] or by.last_exertion_tick() != int(job["exerted"]):
		return "moved"
	return ""


## The bite's end: the catch lands into the pack (else at the feet), or
## slips the hook.
func _land_catch(by: GridEntity) -> void:
	var job: Dictionary = _fishing[by]
	var caught: bool
	if economy != null and economy.has_method("pond_catch"):
		# The cast's seeded roll; a companion's catch is not her player's own (983: DUE_CATCHES counts his).
		caught = bool(economy.call("pond_catch", job["pond"], _angler_id(by), float(job["roll"]), not by is Companion))
	else:
		caught = float(job["roll"]) < FISH_CATCH
	job["over"] = tick + FISH_END_TICKS
	var uid := 0
	if caught:
		uid = items.mint("fish", "caught", _label_of(by), zone.name, job["at"])
		fish_landed_to = _stow_catch(by, uid)
	else:
		fish_landed_to = ""
	by.fishing = {"state": "landed" if caught else "missed", "at": job["at"]}
	_log("fish: %s %s at %s" % [by.name, "lands a fish" if caught else "loses the bite", job["pond"]])
	fishing_changed.emit(by, &"caught" if caught else &"missed", uid)


## [param uid], a catch, into [param by]'s own room (room_for: its pack
## first), else a companion's into her keeper's pack (alive, in her zone:
## onto his stack of it, else a free pack square, never a hand; 857, the
## coordinator's room rule), else at its feet. Where it went (fish_landed_to).
func _stow_catch(by: GridEntity, uid: int) -> String:
	var slot := room_for(by, uid)
	var kept := _rod_square(by)
	if slot >= 0 and slot == kept:
		# 805 amended (19): a new stack skips the square a rod out to cast
		# came from (playtest's pondbeast run: the first perch took it, and
		# the rod came back to the next square); it takes it only when the
		# pack has no other room.
		for packed: int in pack_slots(by):
			if packed != kept and packed < by.slots.size() and by.slots[packed].is_empty():
				slot = packed
				break
	if slot >= 0 and put_item(by, by, slot, uid):
		return "self"
	var keeper: Variant = by.get("keeper") if by is Companion else null
	if keeper is GridEntity and _alive(keeper) and (keeper as GridEntity).zone == by.zone and has_hands(keeper):
		var into := -1
		for packed: int in pack_slots(keeper):
			if packed < keeper.slots.size() and stacks_onto(slot_uid(keeper, packed), uid):
				into = packed
				break
		if into < 0:
			into = free_pack_slot(keeper)
		if into >= 0 and put_item(keeper, keeper, into, uid):  # His own hands: she need not stand beside him.
			return "keeper"
	put_on_ground(uid, by.tile)
	return "ground"


## Each tick: casts fly, wait, bite and land, or break off; cooking cooks.
func _tend_fishing() -> void:
	for by: GridEntity in _fishing.keys():
		var job: Dictionary = _fishing[by]
		if _alive(by) and by.zone != zone.name:
			continue
		if job.has("over"):
			if tick >= int(job["over"]):
				_fishing.erase(by)
				if is_instance_valid(by):
					by.fishing = {}
			continue
		var why := _job_broken(by, job)
		if why.is_empty() and rod_hand(by) != int(job["rod"]):
			why = "lowered"
		if not why.is_empty():
			_reel_in(by, why)
		elif tick >= int(job["ends"]):
			_land_catch(by)
		elif tick >= int(job["bite"]):
			if str(by.fishing.get("state", "")) != "bite":
				by.fishing = {"state": "bite", "at": job["at"]}
				fishing_changed.emit(by, &"bite", 0)
		elif tick >= int(job["from"]) + FISH_CAST_TICKS and str(by.fishing.get("state", "")) == "cast":
			by.fishing = {"state": "wait", "at": job["at"]}
	for by: GridEntity in _cooking.keys():
		var job: Dictionary = _cooking[by]
		if _alive(by) and by.zone != zone.name:
			continue
		var why := _job_broken(by, job)
		if why.is_empty() and not _beside_fire(by.tile):
			why = "moved"
		if not why.is_empty():
			_cooking.erase(by)
			fish_broke_why = why
			cooking_changed.emit(by, &"broken", 0)
		elif tick >= int(job["until"]):
			_cooking.erase(by)
			_cook_done(by, job)


## Whether a fire burns on [param cell] or within COOK_REACH of it.
func _beside_fire(cell: Vector2i) -> bool:
	for dy in range(-COOK_REACH, COOK_REACH + 1):
		for dx in range(-COOK_REACH, COOK_REACH + 1):
			if is_fire(cell + Vector2i(dx, dy)):
				return true
	return false


## Why [param by] could not cook what is in [param slot] now, "" if it
## could: "not_raw" (no "cooks" in its row), "busy", "no_fire".
func cook_refusal(by: GridEntity, slot: int) -> String:
	if slot < 0 or slot >= by.slots.size() or by.slots[slot].is_empty() or str(Items.def(by.slots[slot]).get("cooks", "")).is_empty():
		return "not_raw"
	if _fishing.has(by) or _cooking.has(by) or _bandaging.has(by) or is_stunned(by) or not has_hands(by) or is_downed(by):
		return "busy"
	if not _beside_fire(by.tile):
		return "no_fire"
	return ""


## [param by] cooks one of what is in [param slot] (a raw thing whose row
## names what it "cooks" to: a perch to a roast perch, meat to roast meat)
## at a fire on or beside its cell: COOK_TICKS, broken as a cast is, then
## one raw unit is gone and the cooked one is in the pack (else at its
## feet). False, and nothing starts, if it cannot (cook_refusal).
func try_cook(by: GridEntity, slot: int) -> bool:
	if not Net.is_authority() or not _can_handle(by) or not cook_refusal(by, slot).is_empty():
		return false
	var raw := by.slots[slot]
	_cooking[by] = {"raw": raw, "made": str(Items.def(raw)["cooks"]), "slot": slot, "tile": by.tile, "from": tick,
		"exerted": by.last_exertion_tick(), "until": tick + COOK_TICKS}
	if free_body(by):
		halt(by, tick)
	_log("cook: %s cooks %s" % [by.name, raw])
	cooking_changed.emit(by, &"started", 0)
	return true


## The cooking done: one raw unit out (its slot, else any holding it), the
## cooked thing in.
func _cook_done(by: GridEntity, job: Dictionary) -> void:
	var slot := int(job["slot"])
	if slot >= by.slots.size() or by.slots[slot] != job["raw"]:
		slot = Array(by.slots).find(str(job["raw"]))
	var raw_uid := _take_out(by, slot) if slot >= 0 else 0
	if raw_uid == 0:
		fish_broke_why = "gone"
		cooking_changed.emit(by, &"broken", 0)
		return
	items.end(raw_uid, "cooked", "by %s" % _label_of(by), zone.name, by.tile)
	var uid := items.mint(str(job["made"]), "cooked", _label_of(by), zone.name, by.tile)
	var into := room_for(by, uid)
	if into < 0 or not put_item(by, by, into, uid):
		put_on_ground(uid, by.tile)
	_log("cook: %s cooked %s" % [by.name, job["made"]])
	cooking_changed.emit(by, &"done", uid)

## Puts saved contents back into [param entity]'s slots (unknown items
## dropped, cut or padded to its size), each with its saved instance from
## [param uids] where the book still has it, a new one ("migrated": a save
## from before instances, or one it lost) where not. Server only.
func set_slots(entity: GridEntity, contents: Variant, uids: Variant = []) -> void:
	if not Net.is_authority():
		return
	contents = _purses_migrated(entity, contents, uids)
	var tidy := Items.tidy(contents, entity.slots.size())
	var kept := PackedInt32Array()
	kept.resize(tidy.size())
	var carrier := _carrier_of(entity)
	for slot in tidy.size():
		if tidy[slot].is_empty():
			continue
		var uid := 0
		if (uids is Array or uids is PackedInt32Array) and slot < uids.size() and (uids[slot] is int or uids[slot] is float):
			uid = int(uids[slot])
		if uid in kept or items.id_of(uid) != tidy[slot]:
			uid = items.mint(tidy[slot], "migrated", _label_of(entity), entity.zone, entity.tile)
		items.place(uid, holder_key(entity), carrier[0], carrier[1])
		kept[slot] = uid
	if tidy != entity.slots or kept != entity.slot_items:
		entity.slots = tidy
		entity.slot_items = kept
		_slots_changed(entity)


## [param contents] (set_slots') with any old coin purse in them taken out
## (601 amended: gold is never a thing): its gold (purse_gold) into a
## player's record gold, else dropped where [param entity] stands; the
## purse ended. As they were when none.
func _purses_migrated(entity: GridEntity, contents: Variant, uids: Variant) -> Variant:
	if not (contents is Array or contents is PackedStringArray) or not OLD_PURSE in Array(contents):
		return contents
	var out: Array = Array(contents)
	for slot in out.size():
		if str(out[slot]) != OLD_PURSE:
			continue
		var uid := int(uids[slot]) if (uids is Array or uids is PackedInt32Array) and slot < uids.size() \
				and (uids[slot] is int or uids[slot] is float) else 0
		var gold := purse_gold(uid) if items.id_of(uid) == OLD_PURSE else OLD_PURSE_GOLD  # A purse with no instance: the old yield.
		out[slot] = ""
		if items.has(uid):
			items.end(uid, "migrated", "into gold (601 amended)", entity.zone, entity.tile)
		var player_id: Variant = entity.get("player_id")
		if player_id is String and not str(player_id).is_empty() and economy != null:
			add_gold(player_id, gold, "a coin purse")
		else:
			drop_gold(entity.zone if not entity.zone.is_empty() else zone.name, entity.tile, gold)
		print("[state] %s's coin purse: %d gold (601 amended)" % [Companion.log_name(entity), gold])
	return out


func spawn(entity: GridEntity, at: Vector2i) -> bool:
	if not Net.is_authority():
		return false
	if entity.spawned or entity.holds_cell and not is_free(at):
		push_warning("World.spawn: cannot place %s at %s" % [Companion.log_name(entity), at])
		return false
	if entity.holds_cell:
		_occupancy[at] = entity  # One holding no cell (a Locker, 722) stands where it is put.
	_entities.append(entity)
	_roster_changed()
	if entity is Cargo or entity is Monster and not entity.slots.is_empty():
		_weigh(entity)  # What its spawn spec put in it (loot, its hands) weighs from the start.
	zone.comings += 1
	entity.zone = zone.name
	entity._world_place(_next_id, at)
	if entity is Player:
		free_drop(entity as Player)  # What a body sent before it was placed is not walked (688 amended).
		_free_floor(entity as Player)
	_next_id += 1
	if entity is Monster and not (entity as Monster).named_id.is_empty():
		_named_arrived(entity as Monster)
	return true


## [param entity] out of the world and freed, from its own zone (657): one in
## another zone than World is in is taken out there (World enters it and
## comes back), never left in its zone's entities and occupancy, freed.
func despawn(entity: GridEntity) -> void:
	if not Net.is_authority():
		return
	if not entity.spawned:
		return
	if entity.zone != zone.name and zones.has(entity.zone):
		var was := enter(zones[entity.zone])
		despawn(entity)
		enter(was)
		return
	if entity is Monster and not (entity as Monster).named_id.is_empty():
		_keep_named_weapon(entity as Monster)  # Gone away (702): it comes back with it.
	if entity is Player:
		for each: GridEntity in _entities.duplicate():
			if each is Locker and (each as Locker).player_id == (entity as Player).player_id:
				despawn(each)  # Its chest goes with it (722); the record keeps what is in it.
	_let_go_things(entity)
	_forget_jobs(entity)
	if _laying_again:
		pass  # The same body laid again at once (lay_again): a move, nobody forgets it.
	elif _stepping:
		_gone_this_step.append(entity)  # Told at the step's end (897): a holder may be mid-tick on it.
	else:
		_tell_holders(entity)
	if _occupancy.get(entity.tile) == entity:
		_occupancy.erase(entity.tile)  # Not one that holds no cell (vacate): another may stand there.
	_entities.erase(entity)
	_roster_changed()
	zone.comings += 1
	entity._world_remove()
	entity_despawned.emit(entity)
	if entity.sync != null and entity.is_inside_tree() and not _freeing.has(entity):
		_freeing.append(entity)
		entity.tree_exited.connect(_freed.bind(entity), CONNECT_ONE_SHOT)
	entity.queue_free()


func _freed(entity: GridEntity) -> void:
	_freeing.erase(entity)


## Decision 897: World.step is running (its zones' ticks): a despawn in it
## is told to its holders at the step's end (_gone_this_step), not mid-tick,
## where the one whose blow killed it is still reading its target. Freed only
## at the frame's end, it is whole till then.
var _stepping := false
var _gone_this_step: Array[GridEntity] = []
## lay_again is taking a body off to lay it again: its despawn tells nobody.
var _laying_again := false


## Decision 897: the same body taken off and laid at [param at] in one call,
## spawn's resets and all (the tests' teleport): it never left the world, so
## no holder forgets it, where a despawn would tell them all. Nothing in the
## game lays one body again: a body that leaves is gone (travel makes a new).
func lay_again(entity: GridEntity, at: Vector2i) -> bool:
	_laying_again = true
	despawn(entity)
	_laying_again = false
	return spawn(entity, at)


## Every despawn of this step told to its holders (897), at the step's end.
func _tell_gone() -> void:
	var gone := _gone_this_step
	_gone_this_step = []
	for each: Variant in gone:
		if is_instance_valid(each):
			_tell_holders(each as GridEntity)


## Decision 897: every entity of every loaded zone forgets [param entity],
## which is leaving the world (GridEntity.forget): a monster's target, a
## beast's foe, a pack's lead, an order. Every zone, since a holder may point
## across a link (a player's travel is a despawn here and a new body there).
## Nothing a tick; one pass over the loaded zones' entities a despawn.
func _tell_holders(entity: GridEntity) -> void:
	var lists: Array = [_entities]  # The zone World is in (or the one world, with no zones).
	for each_zone: Zone in zones.values():
		if each_zone != zone:
			lists.append(each_zone.entities)
	for listed: Array[GridEntity] in lists:
		for each: GridEntity in listed:
			if each != entity and is_instance_valid(each):
				each.forget(entity)


## [param entity] leaving the world, before it is freed (decision 572
## amended): no job of the world's keeps it, as key or as patient or body.
## A bandaging or a channel it was in ends as broken off (told, as ever); its
## buff, mending, wind-up and downed lapse with it. A freed node read by
## these each tick crashed the release template (572).
func _forget_jobs(entity: GridEntity) -> void:
	_boss_moves.erase(entity)
	_flank_guard_until.erase(entity)
	_steady.erase(entity)
	_steady_after.erase(entity)
	_axes.erase(entity)
	for id: int in _telegraphs.keys():
		if _telegraphs[id]["source"] == entity:
			end_telegraph(id, false)  # Its source gone: never lands (decision 602).
	_buffed.erase(entity)
	_mending.erase(entity)
	if entity is Player:
		_forget_fight(entity)  # Its fight's ledger (804): none is told to one gone.
		_fight_last_won.erase(entity)
	_fishing.erase(entity)
	_cooking.erase(entity)
	_winders.erase(entity)
	_rushers.erase(entity)
	_downed.erase(entity)
	# Untyped till checked, by keys and values side by side (a typed
	# dictionary refuses a freed key even to look up or erase): a job holding
	# one freed some other way goes quietly, one naming [param entity] as
	# broken off.
	var keys := _bandaging.keys()
	var jobs := _bandaging.values()
	var kept: Dictionary[GridEntity, Dictionary] = {}
	var broken: Array = []
	for i in keys.size():
		var patient: Variant = jobs[i]["patient"]
		if not is_instance_valid(keys[i]) or not is_instance_valid(patient):
			if is_instance_valid(keys[i]):
				keys[i].tending = ""
			continue
		if keys[i] == entity or patient == entity:
			broken.append([keys[i], patient])
		else:
			kept[keys[i]] = jobs[i]
	_bandaging = kept
	for pair: Array in broken:
		pair[0].tending = ""
		if pair[1] != entity and _alive(pair[1]):
			pair[1].mending = 0
		bandage_changed.emit(pair[0], pair[1], &"interrupted")
	keys = _channels.keys()
	jobs = _channels.values()
	var channels: Dictionary[GridEntity, Dictionary] = {}
	var ending: Array = []
	for i in keys.size():
		if not is_instance_valid(keys[i]) or not is_instance_valid(jobs[i]["body"]):
			continue
		channels[keys[i]] = jobs[i]
		if keys[i] == entity or jobs[i]["body"] == entity:
			ending.append(keys[i])
	_channels = channels
	for by: GridEntity in ending:
		_end_channel(by, &"broken")


## Spawn grace: for [param ticks], or until it moves or attacks, monsters do
## not target [param entity].
func protect(entity: GridEntity, ticks: int) -> void:
	if not Net.is_authority():
		return
	if not entity.spawned:
		return
	entity.protected = true
	entity.protected_until_tick = tick + ticks
	entity.sheltered = false
	entity.shelter_lead = null


## Arrival shelter (decision 661; a zone's view takes seconds to build, the
## sim does not wait): spawn grace for [param ticks] that also keeps every
## harm off [param entity] (damage of any cause but bleeding, a push, a stun,
## a knock-down), from monsters and players alike. It ends as the grace does
## (time, a step, an attack) or by unshelter (the client's view built). A
## companion's, with [param lead] her player, lasts while his does, and her
## own steps do not end it.
func shelter(entity: GridEntity, ticks: int, lead: GridEntity = null) -> void:
	protect(entity, ticks)
	if entity.protected:
		entity.sheltered = true
		entity.shelter_lead = lead


## Whether [param entity] is sheltered now (decision 661): its grace on and
## not ended, and a companion's player sheltered too.
func is_sheltered(entity: GridEntity) -> bool:
	if not entity.sheltered or not entity.protected:
		return false
	if entity.shelter_lead != null:
		return is_instance_valid(entity.shelter_lead) and is_sheltered(entity.shelter_lead)
	return true


## [param entity]'s shelter over, its view built (decision 661): harm can
## land again at once, and plain spawn grace runs [param grace] ticks from
## now. Nothing when it is not sheltered.
func unshelter(entity: GridEntity, grace: int) -> void:
	if not Net.is_authority() or not is_sheltered(entity):
		return
	entity.sheltered = false
	entity.shelter_lead = null
	entity.protected_until_tick = tick + grace


## Puts back state read from a snapshot, right after spawn. Values are clamped
## to what the entity allows; a facing that is not a direction is ignored.
func restore(entity: GridEntity, hp: int, stamina: int, facing: Vector2i) -> void:
	if not Net.is_authority():
		return
	if not entity.spawned:
		return
	if entity.max_hp > 0:
		entity.hp = clampi(hp, 1, entity.max_hp)
	if entity.max_stamina > 0:
		entity.stamina = clampi(stamina, 0, entity.max_stamina)
	if facing in DIRECTIONS:
		entity._world_set_facing(facing)


## Gives [param entity] back [param amount] hp, up to its max (a
## companion resting out of combat). Server only.
func heal(entity: GridEntity, amount: int) -> void:
	if not Net.is_authority():
		return
	if not entity.spawned or amount <= 0 or entity.max_hp <= 0:
		return
	entity.hp = mini(entity.hp + amount, entity.max_hp)


## Moves [param entity] one tile in [param direction] (one of [constant DIRECTIONS]),
## pushing any chain of pushable entities whose total mass does not exceed the
## mover's. Resolves immediately. Diagonals may not cut a wall corner.
func try_move(entity: GridEntity, direction: Vector2i) -> bool:
	if not Net.is_authority():
		return false
	if not entity.spawned or direction not in DIRECTIONS:
		return false
	if tick < entity.next_move_tick or is_stunned(entity):
		return false
	if entity.raised == "draw":
		return false  # A drawn bow stands firm (583 amended; Jeff): no step till it is loosed or let down.
	if _meets_brace(entity, entity.tile + direction, direction):
		return false
	# A level link's cell is a player's way out alone (decision 571): no
	# other body steps onto one.
	if not entity is Player and is_link_cell(entity.tile + direction):
		return false
	if entity is Monster and _into_mates_tell(entity, entity.tile + direction):
		return false  # 898: never into a mate's told strike from outside it; it waits the tick.
	var duration := step_ticks(entity, direction)
	# A walk in progress keeps its own clock: a step due at 12.5 and taken
	# on tick 13 starts at 12.5, so the next is due at 15, not 15.5.
	var start := float(tick)
	if tick - entity.next_move_tick < 1.0:
		start = entity.next_move_tick
	if not _swap_with_own(entity, direction, duration, start) and not _shift(entity, entity, direction, entity.mass, duration, start):
		_step_refused(entity, direction)
		return false
	entity.next_move_tick = start + duration
	entity.step_velocity = Vector2(direction) / duration  # Its momentum (body_velocity).
	entity.step_until = entity.next_move_tick
	entity.last_step_tick = tick  # (A braced spear stands still: braced.)
	entity._world_set_facing(direction)
	_stepped_off(entity, entity.tile - direction, duration)
	return true


## What a step of [param entity]'s in [param direction] that did not go
## tells (try_move's refusal; a free body pressing an edge it cannot cross,
## _free_pressed, 688 amended (4)): a creature ahead bumped, the map's edge
## walked off, a link's cell someone stands on taken all the same, a burial
## niche's edge pressed.
func _step_refused(entity: GridEntity, direction: Vector2i) -> void:
	var ahead: GridEntity = _occupancy.get(entity.tile + direction)
	if ahead != null and ahead.is_creature() \
			and not _terrain_blocks_step(entity.tile, direction, true):
		entity_bumped.emit(entity, ahead, direction)
	elif not is_walkable(entity.tile + direction):
		walked_off.emit(entity, direction)
	# Someone on a link's cell does not shut the way: a player who
	# steps at it takes the link all the same (decision 571). A shut door
	# they may not open (locked, no key: the hidden niche's slab, 608
	# amended (2)) does shut it.
	var shut := _closed_door_across(entity.tile, direction)
	if entity is Player and is_link_cell(entity.tile + direction) \
			and not _terrain_blocks_step(entity.tile, direction, true) and (shut == null or may_open(entity, shut)):
		link_bumped.emit(entity, entity.tile + direction)
	if shut != null and not may_open(entity, shut):
		door_pressed.emit(entity, shut)
	# A step into a burial niche's edge that stops it presses on the
	# niche (608): the hidden door's slab gives to a press, nothing else.
	if (direction.x == 0 or direction.y == 0) and niche_edges.has(Terrain.edge_key(entity.tile, direction)) \
			and edge_blocks(entity.tile, direction):
		niche_pressed.emit(entity, Terrain.edge_key(entity.tile, direction))


## What a step does as [param entity] leaves [param left] for its tile
## over [param duration] ticks (try_move; a free body's claim, 688): the
## grass it left trampled, spawn grace ended, its footstep and its armour's
## clank heard.
func _stepped_off(entity: GridEntity, left: Vector2i, duration: float) -> void:
	_trample(entity, left)
	entity.step_gap = tick - entity._cell_step_tick  # A stalk's slow steps (764).
	entity._cell_step_tick = tick
	if entity.shelter_lead == null or not is_sheltered(entity):
		entity.protected = false  # Moving ends spawn grace (a companion's shelter: her player's act does, 661).
	if entity is Player or entity is Companion:
		noise(entity.tile, step_noise(entity), &"step", entity)
		var worn := entity.slots[Items.ARMOUR] if entity.slots.size() > Items.ARMOUR else ""
		noise(entity.tile, int(armour_noise(worn, CLANK_WALK_TICKS / maxf(duration, 0.001))["radius"]), &"clank", entity)  # 676 1b: none at 0.


## The noise a worn [param worn_id] makes a step at [param pace] (a walk's
## speed 1; decision 676 step 1b): {radius, kind}, its material's clank a kg
## (clank_plate, clank_mail; leather and robes none) times its kg times the
## pace, rounded, under CLANK_MAX; kind "plate", "mail", or "none" at 0. The
## server's &"clank" noise and a client's sound read the same.
func armour_noise(worn_id: String, pace := 1.0) -> Dictionary:
	var look := str(Items.armour_of(worn_id).get("look", ""))
	var per_kg := {"plate": clank_plate, "mail": clank_mail}.get(look, 0.0) as float
	var radius := mini(roundi(per_kg * Items.weight_of(worn_id) * clampf(pace, 0.0, 2.0)), CLANK_MAX) if per_kg > 0.0 else 0
	return {"radius": radius, "kind": look if radius > 0 else "none"}


## Whether [param at] is one of this zone's level links' cells (Fields
## link_cells, decision 571).
func is_link_cell(at: Vector2i) -> bool:
	return fields.link_cells.has(at)


## This zone's ways out (decision 702): a dungeon's (level.json "depth")
## level links' cells but those hidden, closed or sealed, which a routed
## band runs for; none elsewhere.
func ways_out() -> Array[Vector2i]:
	return fields.way_out_cells


## Each body but a player that finds itself on a level link's cell (spawned
## or saved there, pushed on) steps off it, the first free way (decision
## 571), when its step's timer lets it; a link's cell is a player's way out.
func _clear_links() -> void:
	for at: Vector2i in fields.link_cells:
		var on: GridEntity = _occupancy.get(at)
		if on == null or on is Player or not on.spawned or tick < on.next_move_tick:
			continue
		for direction: Vector2i in DIRECTIONS:
			if try_move(on, direction):
				break


## A swing at nothing: the attack's cooldown, facing and lunge, with no
## target. Refused like an attack while cooling down, mid-step or stunned.
func try_swing(entity: GridEntity, direction: Vector2i, paid := false) -> bool:
	if not Net.is_authority():
		return false
	if not entity.spawned or direction not in DIRECTIONS or is_stunned(entity):
		return false
	if tick < entity.next_attack_tick or tick < entity.next_move_tick:
		return false
	entity.next_attack_tick = tick + attack_ticks_of(entity)
	_halt_for_blow(entity, tick + blow_stand_ticks(entity, &"blow"))  # A whiff as a blow (Jeff's lost clicks; 688 amended (13)).
	entity._world_set_facing(direction)
	entity.protected = false
	if not paid:
		_pay_swing(entity, true)  # A whiff (decision 597).
		entity._world_note_exertion(tick)
	entity._world_swung(direction)
	entity_swung.emit(entity, direction)
	noise(entity.tile, Senses.NOISE_FIGHT, &"fight", entity)
	return true


## Turns a creature that is standing still to face [param direction]
## (the cursor, in WASD). Refused while it is mid-step.
func face(entity: GridEntity, direction: Vector2i) -> void:
	if not Net.is_authority():
		return
	if not entity.spawned or direction not in DIRECTIONS or tick < entity.next_move_tick:
		return
	entity._world_set_facing(direction)


## Melee: attack_damage (or [param hit_damage], when given) plus a push of
## half the shove force, at no stamina cost. Queued; resolved after every
## entity has acted this tick.
func try_attack(attacker: GridEntity, target: GridEntity, hit_damage := -1) -> bool:
	if not Net.is_authority():
		return false
	return _try_hit(attacker, target, attacker.attack_damage if hit_damage < 0 else hit_damage, false)


## Shove: no direct damage, only a push at full force, paid for in stamina
## whether or not anything moves. Queued like an attack.
##
## [param direction] aims it: Vector2i.ZERO pushes the target straight away
## from the attacker; one of [constant DIRECTIONS] tosses it that way instead.
## Tossed straight back at the attacker it goes over the attacker's head and
## lands on the tile behind, which must be free.
func try_shove(attacker: GridEntity, target: GridEntity,
		direction := Vector2i.ZERO) -> bool:
	if not Net.is_authority():
		return false
	if attacker.strength <= 0:
		return false
	return _try_hit(attacker, target, 0, true, direction)


## The ticks [param entity]'s weapon winds a blow up before striking it
## (decision 392: its verb's windup, the giant axe's 8; else its lead, the
## sword's 2, 338 amended); 0, it strikes at once.
func windup_ticks(entity: GridEntity) -> int:
	if not is_instance_valid(entity):
		return 0
	var verb := blow_verb(entity)
	var heavy := int(verb.get("windup", 0))
	return heavy if heavy > 0 else int(verb.get("lead", 0))


## Whether [param entity]'s wind-up is committed against a blow of
## [param amount] (392 amended (5)): it is winding a heavy blow (no lead)
## whose verb is "committed" and the blow is lighter than that. Such a blow
## hurts it but neither pushes nor staggers it, so the wind-up goes on; a
## stun, a knock-down, a bash or a broken guard still spoils it.
func braces_against(entity: GridEntity, amount: int) -> bool:
	if not is_instance_valid(entity) or entity.wind_up.is_empty() or bool(entity.wind_up.get("lead", false)):
		return false
	var committed := int(blow_verb(entity).get("committed", 0))
	return committed > 0 and amount < committed


## The ticks [param entity] stands planted after its wound-up heavy blow
## lands or whiffs (decision 750; Jeff: the Tomb Sledge should "move like it
## has mass"): its verb's recover; 0 for none, or for a lead. A free body
## already stands till its next blow after any blow (688), so for a player
## it is a floor, not more. The views time the swing's recovery to it.
func recover_ticks(entity: GridEntity) -> int:
	if not is_instance_valid(entity):
		return 0
	var verb := blow_verb(entity)
	return int(verb.get("recover", 0)) if int(verb.get("windup", 0)) > 0 else 0


## The blow [param entity] is winding up (try_wind_up): {target, lands,
## direction, from}; {} for none.
func winding(entity: GridEntity) -> Dictionary:
	return entity.wind_up if is_instance_valid(entity) else {}


## [param by] winds up its heavy weapon's blow at [param target] (decision
## 392; the player's attack with such a weapon, Player._pursue_action, and
## any monster's AI): windup_ticks from now it is struck (_tend_wind_ups),
## breaking any guard it meets at full weight, if the target is still in
## reach; else it whiffs. Until then a walk away (a free body's intent off
## its way, _free_give_up_wind_up), a stun, a knockdown or being moved off its cell gives it up
## (cancel_wind_up); after, nothing does. The views wind up with it
## (GridEntity.winding). False, nothing begun, if it cannot strike now.
func try_wind_up(by: GridEntity, target: GridEntity, lead_ticks := 0) -> bool:
	if not Net.is_authority() or not is_instance_valid(by) or not is_instance_valid(target):
		return false
	# 338 amended (4): [param lead_ticks] over 0 is a monster's plain blow's
	# lead (its kind's fight "lead_ticks"), longer than its weapon's own; a
	# heavy weapon's wind-up is never shortened by it.
	var heavy := int(blow_verb(by).get("windup", 0)) > 0
	var ticks := blow_stand_ticks(by, &"wind_up", lead_ticks)  # 688 amended (13).
	if ticks <= 0 or not by.wind_up.is_empty() or not by.spawned or not target.spawned or by == target:
		return false
	if not can_target(by, target) or is_stunned(by) or is_down(by):
		return false
	if tick < by.next_attack_tick or tick < by.next_move_tick or not in_reach(by, target):
		return false
	var direction := melee_way(by, target)
	# A lead (338 amended) is no heavy blow: never crushing, and its
	# ticks come out of the weapon's own cycle, hit to hit attack_ticks_of.
	var lead := not heavy
	by.wind_up = {"target": target, "lands": tick + ticks, "direction": direction, "from": by.tile, "began": tick, "lead": lead}
	if not lead and _takes_windup_slack(by):
		by.wind_up["apart"] = body_centre(by).distance_to(body_centre(target))  # 874 amended (1).
	if lead and by.has_method("tells_bite") and bool(by.call("tells_bite")):
		# The old grey's told bite (enemy-ai, the coordinator's approval 11-15), and any row's told
		# lead (its "tells": the digger's stab, a first fight): its lead lays its target's struck
		# cell, fixed as it begins and flank-marked, for its whole lead; as it lands it strikes
		# whoever stands there (_land_told_bite).
		var aim := struck_cell(target) - by.tile
		var told := telegraph(by, str(by.call("tell_kind")) if by.has_method("tell_kind") else "bite", Telegraph.line(by.tile, Vector2(aim).normalized(), Vector2(aim).length(), 1), ticks, true)
		if told > 0:
			by.wind_up["tell"] = told
			by.wind_up["bite_tell"] = told_cells(told)
	# Planted through its landing tick (392 amended (6)): a free body's own walk is taken before its
	# wind-ups are struck in a tick (_step_zone), so a plant ending as it lands let a step that
	# tick carry it off its cell and give a paid blow up. Its strike, whiff or recover stands
	# on from there as ever, so the stand (blow_stand) is unchanged.
	_halt_for_blow(by, tick + ticks + 1)
	_pay_swing(by, false)  # Paid as it begins; given up, not refunded (decision 597).
	_winders[by] = true
	by._world_set_facing(direction)
	by._world_note_exertion(tick)
	by.protected = false
	by._world_winding(direction, ticks)
	if _logs_wind_up(by, by.wind_up):
		_log("windup: %s winds up at %s, %d ticks" % [by.name, target.name, ticks])
	return true


## Whether [param entity]'s wind-up [param wound] is logged: not a monster's
## plain blow's lead (338 amended (4)), every blow of every fight's two
## lines more in the box's journal; its hurt line says it landed.
func _logs_wind_up(entity: GridEntity, wound: Dictionary) -> bool:
	return not (entity is Monster and bool(wound.get("lead", false)))


## [param entity]'s wind-up given up (decision 392): nothing is struck, and
## the views are told (GridEntity.winding, 0 ticks).
func cancel_wind_up(entity: GridEntity) -> void:
	if not is_instance_valid(entity) or entity.wind_up.is_empty():
		return
	var direction: Vector2i = entity.wind_up["direction"]
	var logs := _logs_wind_up(entity, entity.wind_up)
	if entity.wind_up.has("tell"):
		end_telegraph(int(entity.wind_up["tell"]), false)  # A told bite given up (the old grey's).
	entity.wind_up = {}
	_winders.erase(entity)
	entity._world_winding(direction, 0)
	if logs:
		_log("windup: %s gives up its wind-up" % entity.name)


## Each wind-up (try_wind_up) on: given up if its winder was moved off its
## cell, stunned or knocked down; struck when due, before the tick's hits
## resolve: a crushing blow (Hit.crushing) at its target if still in
## reach, else a swing at the air.
func _tend_wind_ups() -> void:
	for entity: GridEntity in _winders.keys():
		if not _alive(entity) or entity.wind_up.is_empty():
			_winders.erase(entity)
			continue
		if entity.zone != zone.name:
			continue  # Another zone's: its own step tends it, on its own tick.
		# 887: a lead walked off its way (_free_give_up_wind_up) goes with its walker off its cell.
		var walked: bool = entity.wind_up.get("walked", false)
		if (entity.tile != entity.wind_up["from"] and not walked) or is_stunned(entity) or is_down(entity):
			cancel_wind_up(entity)
			continue
		if tick < int(entity.wind_up["lands"]):
			continue
		# Untyped till checked: a target freed since cannot be a GridEntity.
		var aimed: Variant = entity.wind_up["target"]
		var direction: Vector2i = entity.wind_up["direction"]
		var lead: bool = entity.wind_up.get("lead", false)
		var began: int = entity.wind_up.get("began", tick)
		var bonus: int = entity.wind_up.get("bonus", 0)  # A told backstab's harm on top (a FLANK monster's, from behind).
		var logs := _logs_wind_up(entity, entity.wind_up)
		var apart: float = entity.wind_up.get("apart", -1.0)  # 874 amended (1): how far apart as it began.
		if entity.wind_up.has("bite_tell"):
			_land_told_bite(entity, began)
			continue
		var reaches := is_instance_valid(aimed) and (aimed as GridEntity).spawned and _wind_up_reaches(entity, aimed as GridEntity, lead, apart)
		if walked and not reaches:
			# 887: her step took her out of reach: given up, not swung at the air, its stamina back.
			cancel_wind_up(entity)
			if entity.max_stamina > 0 and entity.pays_swings:
				entity.stamina = mini(entity.max_stamina, entity.stamina + swing_cost(entity))
			continue
		entity.wind_up = {}
		_winders.erase(entity)
		var first := _hits.size()
		_landing_apart = apart
		var struck := reaches and _try_hit(entity, aimed as GridEntity, entity.attack_damage + bonus, false, Vector2i.ZERO, true, lead)
		_landing_apart = -1.0
		if struck:
			for i in range(first, _hits.size()):
				_hits[i].crushing = not lead
				_hits[i].told = strikes_told(entity) and (not lead or tick - began >= TOLD_LEAD_TICKS)  # 340 amended (4).
			if logs:
				_log("windup: %s at %s strikes %s at %s" % [entity.name, entity.tile, (aimed as GridEntity).name, (aimed as GridEntity).tile])
		else:
			try_swing(entity, direction, true)
			if logs:
				_log("windup: %s at %s strikes the air" % [entity.name, entity.tile])
		var recover := blow_stand_ticks(entity, &"recover")  # 688 amended (13).
		if not lead and recover > 0:
			# 750: the head in the ground; it stands planted, the striker's opening.
			entity.next_move_tick = maxf(entity.next_move_tick, tick + recover)
			_halt_for_blow(entity, tick + recover)
		if lead:
			# Its next blow attack_ticks_of after this one began, not after it landed.
			entity.next_attack_tick = mini(entity.next_attack_tick, began + attack_ticks_of(entity))
			# 887: the lead was its stand: once it lands it stands no longer than its plant through
			# the landing tick (none, walked), so a reader steps out of the next red at once.
			entity.free_halt_until = mini(entity.free_halt_until, mini(entity.next_attack_tick, tick + (0 if walked else 1)))


## The old grey's told bite lands (try_wind_up's "bite_tell"): whoever
## stands on its cell, fixed as it began (tell_struck, its pack spared), is
## bitten; nobody, a bite at the air. Its next bite attack_ticks_of after this
## one began, as every lead's.
func _land_told_bite(entity: GridEntity, began: int) -> void:
	var cells: Array[Vector2i] = entity.wind_up["bite_tell"]
	var told := int(entity.wind_up.get("tell", 0))
	var direction: Vector2i = entity.wind_up["direction"]
	entity.wind_up = {}
	_winders.erase(entity)
	end_telegraph(told, true)
	var bitten := false
	for body in tell_struck(entity, cells):
		if body != entity and body.spawned and body.hp > 0 and body.max_hp > 0 and not (entity is Monster and (entity as Monster).spares(body)):
			if _try_hit(entity, body, entity.attack_damage, false, Vector2i.ZERO, true, true):
				bitten = true
				break  # One bite, one body.
	if not bitten:
		try_swing(entity, direction, true)
	entity.next_attack_tick = mini(entity.next_attack_tick, began + attack_ticks_of(entity))
	entity.free_halt_until = mini(entity.free_halt_until, entity.next_attack_tick)


## Whether a wound-up blow by [param entity] reaches [param aimed] as it
## lands: in reach, or for a [param lead] (338 amended) up to
## lead_slack past it with nothing between, where a body is free; for a
## wind-up that takes windup_slack (_takes_windup_slack, 874), up to that
## past it with nothing between; or (874 amended (1)), given [param apart],
## the centres apart as it began, no more than WINDUP_STEP_GAIN further
## apart than that, capped at WINDUP_STEP past reach, nothing between: his
## one step back, straight or diagonal, from wherever she began, the edge
## of her reach or beside him.
func _wind_up_reaches(entity: GridEntity, aimed: GridEntity, lead: bool, apart := -1.0) -> bool:
	if in_reach(entity, aimed):
		return true
	if not lead and _takes_windup_slack(entity):
		var from := body_centre(entity)
		var to := body_centre(aimed)
		var verb := blow_verb(entity)
		if _body_reach(from, to, entity, aimed, verb, windup_slack):
			return true
		if apart < 0.0 or from.distance_to(to) > apart + WINDUP_STEP_GAIN + 0.01:
			return false
		return _body_reach(from, to, entity, aimed, verb, WINDUP_STEP + 0.01)
	if not lead or not (free_body(entity) or free_body(aimed)):
		return false
	return _body_reach(body_centre(entity), body_centre(aimed), entity, aimed, blow_verb(entity), lead_slack)


## Whether [param entity]'s wound-up blow takes windup_slack (874): not a
## monster's (its leads take lead_slack), not a knockback verb's.
func _takes_windup_slack(entity: GridEntity) -> bool:
	return windup_slack > 0.0 and not entity is Monster and str(blow_verb(entity).get("kind", "")) != "knockback"


## The shield in [param entity]'s left hand, if it can bash (decision 379):
## its block verb, with bash_force over 0; {} for none.
func bash_verb(entity: GridEntity) -> Dictionary:
	if not is_instance_valid(entity) or not holds_in_hands(entity):
		return {}
	var verb := Items.verb_of(entity.slots[Items.LEFT_HAND])
	return verb if verb.get("kind") == "block" and float(verb.get("bash_force", 0.0)) > 0.0 else {}


## Whether [param entity] could bash now (decision 379): a shield that bashes,
## not stunned, its bash_ticks since the last one passed, and the stamina for
## it. For the monsters' AI as well as the player's.
func bash_ready(entity: GridEntity) -> bool:
	var verb := bash_verb(entity)
	if verb.is_empty() or is_stunned(entity) or tick < entity.next_bash_tick or entity.winded:
		return false  # Winded: no bash (decision 597).
	return entity.max_stamina <= 0 or entity.stamina >= int(verb["bash_stamina"])


## A shield bash by [param by] on [param target], the body beside it
## (decision 379; the player's left button with the shield raised, Player's
## _pursue_action, and any monster's AI): a shove through _push, its force a
## blow's push (ATTACK_FORCE_FACTOR) times the shield's bash_force, pushing
## only from knockback_min_force; no damage; always a stagger of
## bash_stagger ticks; a guard up against it (guarding) is opened: lowered,
## not raised again for GUARD_BROKEN_TICKS, without 340's long stun. Costs
## bash_stamina, then bash_ticks till the next. The bearer's own raised shield
## is down for the bash's moment (bash_stagger ticks). Queued like an attack;
## no guard meets it. False, nothing spent, if it cannot.
func try_bash(by: GridEntity, target: GridEntity) -> bool:
	if not Net.is_authority() or not is_instance_valid(by) or not is_instance_valid(target):
		return false
	if not by.spawned or not target.spawned or by == target or not can_target(by, target) or not bash_ready(by):
		return false
	if not in_reach(by, target, true) or tick < by.next_move_tick:
		return false
	var verb := bash_verb(by)
	var aim := target.tile - by.tile
	var line := melee_way(by, target)  # The cells' way, or the centres' where a free body is in it (699).
	var way := Vector2(line).normalized() * push_force(by, target) * ATTACK_FORCE_FACTOR * float(verb["bash_force"]) \
			+ momentum_push(by, target, Vector2(line))  # Lunging into it (decision 592).
	var force := way.length()
	var raw_force := force
	if force < knockback_min_force:
		force = 0.0  # Too light to move it: the stagger alone.
	if by.max_stamina > 0:
		by.stamina -= int(verb["bash_stamina"])
	by.next_bash_tick = tick + int(verb["bash_ticks"])
	by.bash_moment_until = tick + int(verb["bash_stagger"])
	_halt_for_blow(by, tick + blow_stand_ticks(by, &"bash"))  # A free body stands for its bash's moment (688; 688 amended (13)).
	by._world_set_facing(line)
	by._world_swung(line)
	entity_swung.emit(by, line)
	by._world_note_exertion(tick)
	by.protected = false
	noise(by.tile, Senses.NOISE_FIGHT, &"fight", by)
	_queue_hit(by, target, aim, line, 0, force, raw_force, true, 0)
	_hits[-1].push_way = way
	_hits[-1].bash = int(verb["bash_stagger"])
	return true


## A bash's hit landing (try_bash, decision 379): the guard up against it
## opened, the target staggered, the shield credited "guarded" (365).
func _bash_lands(hit: Hit) -> void:
	var opened := not guarding(hit.target, hit.source).is_empty()
	if opened:
		hit.target.raised = ""
		hit.target.guard_broken_until = tick + GUARD_BROKEN_TICKS
		hit.target._world_guarded(true)
	_stun_for(hit.target, hit.bash, &"bash")
	# 379 amended: the one bashed told so, from whom and which way (ZERO: it did not move).
	var moved := Vector2i.ZERO if hit.force <= 0.0 else Vector2i(hit.push_way.normalized().round())
	hit.target._world_bashed(moved, hit.source.get_path() if is_instance_valid(hit.source) else NodePath())
	_log("bash: %s bashes %s%s, force %.2f" % [hit.source_name, hit.target_name, ", its guard opened" if opened else "", hit.force])
	if hit.target.is_creature():
		_credit(hit.source, Items.LEFT_HAND, "guarded")
	shield_bashed.emit(hit.source, hit.target, opened)


## [param cause] is &"attack", &"shot", &"impact" or &"fire". Only FLESH and WOOD with
## max_hp > 0 can be hurt; at 0 hp the entity is removed and its tile is empty.
func damage(target: GridEntity, amount: int, source: GridEntity = null,
		cause: StringName = &"attack") -> void:
	if not Net.is_authority():
		return
	if target is Seam:
		_strike_seam(target as Seam, source, cause)
		return
	if not target.spawned or amount <= 0 or not target.is_breakable():
		return
	if not target.holds_cell:
		return  # Gone (573 amended (4), the draugr at rest): nothing there to hurt.
	if (is_downed(target) or _downed.has(target)) and cause != &"bled":
		# Downed (decision 544): no blow lands on the fallen. Nor in the tick
		# its window ran out, before _tend_downed bleeds it: a fire's or a
		# blow's damage there laid it downed again, a fresh window each time
		# (544 amended: playtest's body in Umbrage's square fire, 12
		# windows, 2 minutes down).
		return
	if is_sheltered(target) and cause != &"bled":
		return  # Arriving, its view not built (decision 661): nothing lands.
	var lost := mini(amount, target.hp)
	target.hp -= lost
	target.hurt_tick = tick
	_log_hurt(target, lost, source, cause)  # 544 amended (2).
	if target.hp == 0 and target is Monster and (target as Monster).never_dies:
		target.hp = 1  # The practice dummy (decision 673): held at 1, full again when let be.
	if cause != &"fire":
		var loud := float(Senses.NOISE_FIGHT)
		if cause == &"attack" and is_instance_valid(source):
			loud *= float(Items.strength_value(slot_strength(source, Items.RIGHT_HAND), "noise", 1.0))  # A quiet blade's.
		noise(target.tile, roundi(loud), &"fight", source)
	target._world_damaged(amount, cause)
	entity_damaged.emit(target, amount, source, cause)
	if is_instance_valid(source):
		_mark_fight(source, target)  # 804, combat's side: in it together.
		_take_grudges(target, source, lost)  # Decisions 417, 473.
		_named_fight(target, source)
		if target is Monster and cause in [&"attack", &"shot"]:
			(target as Monster).note_struck(source)  # It answers who struck it.
	if target.hp == 0 and spared.is_valid():
		var by := str(spared.call(target, source, cause))
		if by != "":
			target.hp = 1
			entity_taken.emit(target, by)
			return
	if target.hp == 0 and downed.is_valid() and cause != &"bled":
		var ticks := int(downed.call(target, source, cause))
		if ticks > 0:
			lay_downed(target, ticks, source, cause)
			if target is Player:
				Apex.forget_fighter(target)  # Out of an apex's fight till they strike again (780 amended (20)).
			entity_downed.emit(target, source, ticks)
			return
	if target.hp == 0:
		if not target.is_creature():
			noise(target.tile, Senses.NOISE_BREAK, &"break", source)  # A crate or a barrel smashed.
		if target is Monster and not (target as Monster).named_id.is_empty():
			_named_fell(target as Monster, source)
		if target is Monster:
			_foe_beaten(target as Monster, false)  # 804, combat's side.
		elif target is Player:
			_forget_fight(target as Player)
			Apex.forget_fighter(target)  # 780 amended (20).
		entity_died.emit(target, cause)
		var spilt: Array[int] = []
		if target is Cargo:
			spilt = empty_container(target)
		elif target is Monster:
			spilt = empty_container(target)  # What it carried (loot, decision 330).
			spilt.append_array((target as Monster).remains())  # An animal's meat and hide (decision 318).
		var gold := (target as Monster).purse_gold() if target is Monster else 0  # 601 amended: a count, never a thing.
		var at := target.tile
		despawn(target)
		for uid in spilt:
			if is_instance_valid(source) and target is Animal:
				_put_down_by[uid] = _label_of(source)  # Who left a kill's remains (761).
			put_on_ground(uid, at)
		if gold > 0:
			drop_gold(zone.name, at, gold)


## A blow on [param seam] by [param source] (decision 769): with a
## tool (Seam.bites) it takes one of the seam's hp whatever the blow's
## damage; at none a sack of ore (Seam.ORE) is minted at the miner's feet
## and the seam is whole again, or spent with its last. Without one, or on
## rubble, the blow rings off it. Either is heard as a fight is.
func _strike_seam(seam: Seam, source: GridEntity, cause: StringName) -> void:
	if cause != &"attack" or not is_instance_valid(source) or not seam.spawned:
		return
	noise(seam.tile, Senses.NOISE_FIGHT, &"fight", source)
	seam.struck_by = source
	seam.struck_at = tick
	if seam.spent or not Seam.bites(wielded(source)):
		_log("seam: %s's blow rings off %s" % [source.name, seam.name])
		seam_rang.emit(seam, source)
		return
	seam.hp = maxi(seam.hp - 1, 0)
	seam.hurt_tick = tick
	seam._world_damaged(1, cause)
	var uid := 0
	if seam.hp == 0:
		uid = items.mint(Seam.ORE, "mined", _label_of(source), seam.zone, seam.tile)
		put_on_ground(uid, source.tile)
		seam.sacks -= 1
		if seam.spent:
			seam.spent_at = steps
		else:
			seam.hp = seam.max_hp
		seam.keep()
		if economy != null and economy.workings_on():
			var place := economy.workings_of_zone(str(seam.zone))
			if not place.is_empty():
				economy.workings_mined(place)  # 835: one of the period's sacks dug.
		_log("seam: %s mines a sack from %s, %d left" % [source.name, seam.name, seam.sacks])
	seam_mined.emit(seam, source, uid)


## Zone [param here]'s workings laid for the period as it opens (Main._open_zone, 835 amended (5)), before
## any peer is sent its seams: a level's seams are all full, and laid only at the next world tick a client
## that came in first drew them so till then, and struck rubble drawn as ore (playtest's TASK 64 run). The
## count newly filled; 0 off, or not a workings' zone.
func lay_workings(here: Zone) -> int:
	if not Net.is_authority() or here == null or economy == null or not economy.workings_on():
		return 0
	var place := economy.workings_of_zone(here.name)
	return 0 if place.is_empty() else _wake_workings(here.entities, here, place)


## Every spent seam in every zone whose refill_days have passed full again
## (decision 769; Main, each world tick). The count filled.
func refill_seams() -> int:
	if not Net.is_authority():
		return 0
	var filled := 0
	var lists: Array = [[_entities, zone]]  # The zone entered, registered or not (a test's room).
	for each: Zone in zones.values():
		if not is_same(each.entities, _entities):
			lists.append([each.entities, each])
	for pair: Array in lists:
		var list: Array = pair[0]
		var place := economy.workings_of_zone((pair[1] as Zone).name) if economy != null and economy.workings_on() else ""
		if not place.is_empty():
			filled += _wake_workings(list, pair[1], place)  # 835: the period's sacks, not each seam's own clock.
			continue
		for entity: GridEntity in list:
			var seam := entity as Seam
			if seam == null or not seam.spent or seam.spent_at < 0:
				continue
			if steps - seam.spent_at < roundi(seam.refill_days * DayNight.day_steps):
				continue
			seam.sacks = seam.full_sacks
			seam.spent_at = -1
			seam.hp = seam.max_hp
			seam.keep()
			filled += 1
	return filled


## The seams of workings [param place] in zone [param here] ([param list],
## its entities) as Economy.workings_plan says (835): once a period, and
## again whenever its seams are new (the mine laid again), each holds one
## sack; quota less those dug this period are full, the rest worked out.
## The full ones are picked from the deeper deep_share of the seams by
## steps from the "from" spawn over the zone's floor, shuffled by the
## period, so the trip passes the guards but is not one fixed walk. The
## count newly filled.
func _wake_workings(list: Array, here: Zone, place: String) -> int:
	var plan := economy.workings_plan(place)
	var period := int(plan["period"])
	var seams: Array[Seam] = []
	var stale := false
	for entity: GridEntity in list:
		var seam := entity as Seam
		if seam != null:
			seams.append(seam)
			stale = stale or int(seam.spawn_spec.get("props", {}).get("period", -1)) != period
	if seams.is_empty() or not stale:
		return 0
	var depth := _steps_from_spawn(here, economy.workings_rule().get("places", {}).get(place, {}).get("from", ""))
	seams.sort_custom(func(a: Seam, b: Seam) -> bool:
		var da := int(depth.get(a.tile, -1))
		var db := int(depth.get(b.tile, -1))
		return da > db if da != db else (a.tile.x < b.tile.x if a.tile.x != b.tile.x else a.tile.y < b.tile.y))
	var want := clampi(int(plan["quota"]) - int(plan["mined"]), 0, seams.size())
	# 835 amended (2): near_share of the sacks (rounded down) from the nearer seams, the rest from the deeper
	# deep_share: fewer monsters by the way to the near ones (TASK 63's measure).
	var deep_pool := clampi(ceili(seams.size() * float(economy.workings_rule().get("deep_share", 0.5))), 0, seams.size())
	var near := clampi(floori(want * float(economy.workings_rule().get("near_share", 0.0))), 0, seams.size() - deep_pool)
	var deeper := clampi(deep_pool, want - near, seams.size())
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%s:%d" % [place, period])
	var chosen := _drawn(seams.slice(0, deeper), want - near, dice) + _drawn(seams.slice(deeper), near, dice)
	var filled := 0
	for seam: Seam in seams:
		var full := seam in chosen
		if full and seam.spent:
			filled += 1
		seam.full_sacks = 1  # Sets sacks 1 too.
		if not full:
			seam.sacks = 0
		seam.spent_at = -1 if full else steps
		seam.hp = seam.max_hp
		var props: Dictionary = seam.spawn_spec.get("props", {})
		props["period"] = period
		seam.spawn_spec["props"] = props
		seam.keep()
	_log("workings: %s laid for period %d, %d of %d seams full" % [place, period, chosen.size(), seams.size()])
	return filled


## [param count] of [param pool] in an order [param dice] shuffles (835's period draw).
func _drawn(pool: Array[Seam], count: int, dice: RandomNumberGenerator) -> Array[Seam]:
	for i in range(pool.size() - 1, 0, -1):
		var j := dice.randi_range(0, i)
		var swap: Seam = pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	return pool.slice(0, count)


## Steps over [param here]'s floor from [param from] (835): a spawn point's
## name in its level, or a cell [x, y]; {cell: steps}, 4 ways; {} without it.
func _steps_from_spawn(here: Zone, from: Variant) -> Dictionary:
	var start: Variant = Vector2i(int(from[0]), int(from[1])) if from is Array and (from as Array).size() == 2 		else Level.load_level(here.name).get("spawn_points", {}).get(str(from))
	var out := {}
	if not start is Vector2i:
		return out
	var queue: Array[Vector2i] = [start]
	out[start] = 0
	var at := 0
	while at < queue.size():
		var cell := queue[at]
		at += 1
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next := cell + way
			if here.floor.has(next) and not out.has(next):
				out[next] = int(out[cell]) + 1
				queue.append(next)
	return out


## Whether [param cell] of the zone entered is a recess (decision
## 769, the two-cell passages rule): a seam stands only where one
## side of four opens, so its rubble never narrows a way.
func in_recess(cell: Vector2i) -> bool:
	var open := 0
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		if not _terrain_blocks_step(cell, way, true):
			open += 1
	return open == 1


## Player intent: swing toward [param direction] where it stands (decision
## 593's stand-and-swing; the WASD scheme's click), at the next free tick:
## whatever stands in its way then (stand_target) takes the blow, else it is
## a swing at the air. It never steps.
func order_swing(entity: GridEntity, direction: Vector2i) -> void:
	if not Net.is_authority():
		return
	if not entity.spawned or direction not in DIRECTIONS:
		return
	entity.action_order = GridEntity.Order.SWING
	entity.action_target = null
	entity.action_direction = direction
	entity.action_tick = tick  # Decision 942: when it was asked, against a told cell's start.


## Player intent (decision 593: Ctrl and a click): [param entity]'s
## signature move (signature_of) at [param target], from where it stands:
## refused out of reach, never walked to.
func order_signature(entity: GridEntity, target: GridEntity) -> void:
	if not Net.is_authority() or signature_of(entity).is_empty():
		return
	_order_action(entity, GridEntity.Order.SIGNATURE, target, Vector2i.ZERO)


## [param entity]'s signature move (decision 593): "bash" with a shield that
## bashes in its left hand (bash_verb, 379), else what the weapon in its
## right hand names as its "signature" (the bow's heavy shot, the spear's
## charge, later); "" for none.
func signature_of(entity: GridEntity) -> String:
	if not bash_verb(entity).is_empty():
		return "bash"
	if not is_instance_valid(entity) or not holds_in_hands(entity):
		return ""
	return str(Items.verb_of(entity.slots[Items.RIGHT_HAND]).get("signature", ""))


## Who a swing by [param entity] toward [param direction] from where it
## stands would strike (decision 593): the first body that way it may attack
## and can reach (in_reach: the cell beside, a spear's further along), never
## its keeper's own companion; null for none.
func stand_target(entity: GridEntity, direction: Vector2i) -> GridEntity:
	if direction not in DIRECTIONS:
		return null
	var cells := 1
	var verb := blow_verb(entity)
	if verb.get("kind") == "reach":
		cells = int(verb["cells"])
	for i in range(1, cells + 1):
		var other: GridEntity = _occupancy.get(entity.tile + direction * i)
		if other == null or other == entity:
			continue
		if not other.spawned or not can_target(entity, other) or not in_reach(entity, other):
			return null
		if other.keeper_peer != 0 and other.keeper_peer == entity.owner_peer:
			return null
		return other
	return null


## Player intent: attack [param target] on the entity's next free tick.
func order_attack(entity: GridEntity, target: GridEntity) -> void:
	if not Net.is_authority():
		return
	_order_action(entity, GridEntity.Order.ATTACK, target, Vector2i.ZERO)


## Player intent: shove [param target] on the entity's next free tick.
## With a [param direction] it is a toss: the target goes that way instead of
## straight away from the entity.
func order_shove(entity: GridEntity, target: GridEntity, direction := Vector2i.ZERO) -> void:
	if not Net.is_authority():
		return
	if direction != Vector2i.ZERO and direction not in DIRECTIONS:
		return
	_order_action(entity, GridEntity.Order.SHOVE, target, direction)


## A strike's order set: a free body's client closes in (697); a body on the
## grid walks up to it (Player._pursue_action).
func _order_action(entity: GridEntity, order: GridEntity.Order, target: GridEntity,
		direction: Vector2i) -> void:
	if not Net.is_authority():
		return
	if not entity.spawned or not target.spawned or entity == target:
		return
	if not can_target(entity, target):
		return
	entity.action_order = order
	entity.action_target = target
	entity.action_direction = direction
	entity.action_tick = tick


# --- Input from any peer ------------------------------------------------------
# Input code calls command_*. On the server that is the gated order_* directly;
# on a client it is an RPC to the server, which checks that the sender owns the
# entity before calling the same order_*. Clients never call try_*.

func command_attack(entity: GridEntity, target: GridEntity) -> void:
	if Net.is_authority():
		order_attack(entity, target)
	else:
		_note_strike_sent(entity)
		_to_server(&"request_attack", [entity.get_path(), target.get_path()])


func command_shove(entity: GridEntity, target: GridEntity, direction := Vector2i.ZERO) -> void:
	if Net.is_authority():
		order_shove(entity, target, direction)
	else:
		_predict_shove(entity, target, direction)
		_note_strike_sent(entity)
		_to_server(&"request_shove", [entity.get_path(), target.get_path(), direction])


## Client: a plain shove the server will take at once (the shover standing,
## for longer than the server is behind the screen, next to the target, off
## cooldown as far as this client knows) is shown
## now: the target is slid to where predict_push_end says the push leaves
## it, and the server's word confirms or corrects it (GridEntity.guess_knock).
func _predict_shove(entity: GridEntity, target: GridEntity, direction: Vector2i) -> void:
	var aim := target.tile - entity.tile
	if direction != Vector2i.ZERO and direction != aim:
		return  # A toss: not guessed.
	var now := tick + tick_alpha
	if not can_melee(entity.tile, target.tile) \
			or now < entity._reel_until or tick < entity._guessed_ready_tick:
		return
	entity._guessed_ready_tick = tick + entity.attack_ticks
	var end := predict_push_end(entity, target, aim)
	if end != target.tile:
		target.guess_knock(end, push_slide_ticks(distance(target.tile, end)))


## Client: a blow was sent, which the server may only take once a step is
## over and a round trip has passed; until it has cooled down from that, no
## shove is guessed (it would wait on the server, and the guess be taken back).
func _note_strike_sent(entity: GridEntity) -> void:
	var later := float(entity.attack_ticks) + Net.rtt_ticks()
	entity._guessed_ready_tick = maxi(entity._guessed_ready_tick, tick + ceili(later))


## Where a plain shove by [param mover] leaves [param body], pushed
## [param direction], by the same reckoning as _push for the first body
## (force, stamina, mass, terrain, whoever is in the way), changing
## nothing. A client's guess: the server's _push is what happens.
func predict_push_end(mover: GridEntity, body: GridEntity, direction: Vector2i) -> Vector2i:
	var force := push_force(mover, body)
	var cost := shove_cost(force, body)
	if mover.max_stamina > 0 and cost > 0 and mover.stamina < cost:
		force *= float(mover.stamina) / cost
	var max_tiles: int = mini(floori(force * slide_per_speed + 0.001), max_travel)  # The mover standing (decision 592).
	var at := body.tile
	var tiles := 0
	while tiles < max_tiles:
		var next := at + direction
		if is_water(next) and not edge_blocks(at, direction):
			break
		if _terrain_blocks_step(at, direction, false, false) or height_step(at, direction) < 0 \
				or _occupancy.has(next):
			break
		var drop := height_step(at, direction)
		at = next
		tiles += 1
		if drop > 0 or (is_burning(next) and body.is_creature()):
			break
	return at


## Sends [param method] to the server, after Net.test_lag seconds when that
## test hook is set (to stand in for a long way to the server).
func _to_server(method: StringName, args: Array) -> void:
	if Net.test_lag > 0.0:
		await get_tree().create_timer(Net.test_lag).timeout
	callv("rpc_id", [1, method] + args)


## A free body's input commands from its client (decision 689;
## FreeNet.pack_commands): the newest few, each seq taken once (take_free).
## Unreliable: the next send repeats what one lost. A sender that does not
## own the body, or a packet of the wrong shape, is dropped (logged once a
## peer).
@rpc("any_peer", "call_remote", "unreliable_ordered")
func request_free(entity_path: NodePath, packed: PackedByteArray) -> void:
	if Net.is_authority():
		free_from(multiplayer.get_remote_sender_id(), entity_path, packed)


## request_free's work, by [param sender] (free_net_test's way in): false
## for one refused.
func free_from(sender: int, entity_path: NodePath, packed: PackedByteArray) -> bool:
	var entity := _entity_at_path(entity_path) if Net.is_peer_authenticated(sender) else null
	if not entity is Player or entity.owner_peer != sender:
		_free_refused(sender, "not its body: %s" % entity_path)
		return false
	var commands := FreeNet.unpack_commands(packed)
	if commands.is_empty():
		_free_refused(sender, "a packet of %d bytes" % packed.size())
		return false
	if commands.any(func(command: Dictionary) -> bool: return (command["intent"] as Vector2).length() > 0.01):
		# 724: a free body's first move is its order, for --test-hold (it
		# waited its 20 s for grid orders that never come: physics' "server
		# froze for one 20.4 s frame").
		Net.test_note_order(sender, tick)
	var was := enter_named(entity.zone)
	take_free(entity as Player, commands)
	enter(was)
	return true


## 689 amended (14): each connection's last command taken (World.take_free), by its peer id, kept across its body's
## re-join (a travel, the near-death return, a room rebuilt under it: each places a new body at the same path). Cleared
## when the peer leaves (free_forget) and on reset (Main._start_level carries it over a rebuilt room). A peer id is the
## connection's, not a player's id: never logged, saved or sent.
var free_last: Dictionary[int, int] = {}
## How far past its connection's last command taken a placed body's count starts (689 amended (14)): every command its
## client sent before it heard of the move (a handful in flight; the run's 2 to 3) is under it, taken already, not
## walked on the new body; half FreeNet.Own.COUNT_GAP, so the client's first after the move (its last sent + COUNT_GAP,
## never under the server's last taken + COUNT_GAP) is always after it.
const FREE_FLOOR_GAP := 512


## [param player], placed (World.spawn): its count starts FREE_FLOOR_GAP past its connection's last taken, mod 65536
## (689 amended (14)); a connection that has sent none takes any (free_seen -1). free_acked as free_seen, so the state's
## acked is a real count, never -1's 65535 read as one.
func _free_floor(player: Player) -> void:
	var last: int = free_last.get(player.owner_peer, -1)
	if last < 0:
		return
	player.free_seen = (last + FREE_FLOOR_GAP) & 0xFFFF
	player.free_acked = player.free_seen


## [param peer] gone (Main._on_peer_disconnected): its count with it (689 amended (14)).
func free_forget(peer: int) -> void:
	free_last.erase(peer)


## The most input commands a second a free body takes from its client
## (decision 689): about 30 come; the rest are dropped.
const FREE_COMMANDS_PER_SECOND := 40.0
## Free commands refused, by peer and reason (a body's path among them),
## counted; logged the first time each, then at 100 and 1000 (689; 697:
## once a body, not once a peer, so one after a travel shows).
var _free_refused_peers: Dictionary[String, int] = {}


func _free_refused(peer: int, why: String) -> void:
	var key := "%d %s" % [peer, why]
	var count: int = _free_refused_peers.get(key, 0) + 1
	_free_refused_peers[key] = count
	if count in [1, 100, 1000]:
		_log("refused free commands from peer %d (%s)%s" % [peer, why, "" if count == 1 else ", %d times" % count])


## [param commands] from [param player]'s client (decision 689), or a
## host's own: each one newer than the last taken goes to free_input, at
## most FREE_COMMANDS_PER_SECOND a second (by the clock, not the tick).
## The speed is the bank's (688): no command moves it faster.
func take_free(player: Player, commands: Array[Dictionary]) -> void:
	if not free_body(player):
		return
	var now := Time.get_ticks_msec()
	player.free_allowance = minf(player.free_allowance + (now - player.free_allowance_at) / 1000.0 * FREE_COMMANDS_PER_SECOND,
			FREE_COMMANDS_PER_SECOND)
	player.free_allowance_at = now
	for command in commands:
		var seq: int = command["seq"]
		if player.free_seen >= 0 and not FreeNet.seq_after(seq, player.free_seen):
			continue  # Taken already (each send repeats the last few).
		if player.free_allowance < 1.0:
			return
		player.free_allowance -= 1.0
		player.free_seen = seq
		free_last[player.owner_peer] = seq
		var intent: Vector2 = command["intent"]
		free_input(player, intent.limit_length(1.0), float(command["ticks"]) / TICK_RATE, seq)


@rpc("any_peer", "call_remote", "reliable")
func request_attack(entity_path: NodePath, target_path: NodePath) -> void:
	if not Net.is_authority():
		return
	var entity := _entity_owned_by_sender(entity_path)
	var target := _entity_at_path(target_path)
	if entity != null and target != null and target.zone == entity.zone:
		var was := enter_named(entity.zone)
		order_attack(entity, target)
		enter(was)


@rpc("any_peer", "call_remote", "reliable")
func request_shove(entity_path: NodePath, target_path: NodePath, direction: Vector2i) -> void:
	if not Net.is_authority():
		return
	var entity := _entity_owned_by_sender(entity_path)
	var target := _entity_at_path(target_path)
	if entity != null and target != null and target.zone == entity.zone:
		var was := enter_named(entity.zone)
		order_shove(entity, target, direction)
		enter(was)


## Any other player command, from input code on any peer. On the server it
## is handed straight to command_received; on a client it goes by RPC.
func command(entity: GridEntity, command_name: String, args: Dictionary) -> void:
	if Net.is_authority():
		command_received.emit(entity, command_name, args)
	else:
		request_command.rpc_id(1, entity.get_path(), command_name, args)


@rpc("any_peer", "call_remote", "reliable")
func request_command(entity_path: NodePath, command_name: String, args: Dictionary) -> void:
	if not Net.is_authority():
		return
	var entity := _entity_owned_by_sender(entity_path)
	if entity != null:
		var was := enter_named(entity.zone)
		command_received.emit(entity, command_name, args)
		enter(was)


func _entity_at_path(path: NodePath) -> GridEntity:
	var entity := get_node_or_null(path) as GridEntity
	if entity == null or not entity.spawned:
		return null
	return entity


## The entity at [param path], but only if the peer that sent the current RPC
## owns it. Anything else is rejected and logged.
func _entity_owned_by_sender(path: NodePath) -> GridEntity:
	var sender := multiplayer.get_remote_sender_id()
	if not Net.is_peer_authenticated(sender):
		_log("ignored order from unauthenticated peer %d" % sender)
		return null
	var entity := _entity_at_path(path)
	if entity == null or entity.owner_peer != sender:
		_log("rejected order from peer %d for %s" % [sender, path])
		return null
	return entity


# --- Client mirror (non-server only) -------------------------------------------
# Nothing derived is replicated. A client gets entity tiles and rebuilds the
# occupancy map from them; terrain comes from the same level data the server
# loaded.

@rpc("authority", "call_remote", "unreliable_ordered")
func _net_tick(server_tick: int) -> void:
	if Net.is_authority():
		return
	tick = server_tick
	var error := server_tick - _clock
	if absf(error) > CLOCK_SNAP_TICKS:
		_clock = server_tick
		_clock_drift = 0.0
	else:
		_clock_drift = error * CLOCK_PULL
	tick_alpha = _clock - tick
	DayNight.update()
	fields.update_weather(DayNight.now())
	ticked.emit(tick)


## The server is half way through [param server_tick] (Net.tick_send_hz 20).
@rpc("authority", "call_remote", "unreliable_ordered")
func _net_half_tick(server_tick: int) -> void:
	if Net.is_authority() or server_tick < tick:
		return
	var error := server_tick + 0.5 - _clock
	if absf(error) <= CLOCK_SNAP_TICKS:
		_clock_drift = error * CLOCK_PULL


func mirror_reset() -> void:
	if Net.is_authority():
		return
	_entities.clear()
	_roster_changed()
	_occupancy.clear()
	_grid_rect = Rect2i()
	_grid_steps = PackedByteArray()
	_floor.clear()
	_fire.clear()
	_edges.clear()
	_height.clear()
	_stairs.clear()
	_relief = PackedFloat32Array()
	_relief_size = Vector2i.ZERO
	_relief_given = false
	_water.clear()
	_fords.clear()
	_solid.clear()
	_heard_over.clear()
	tick = 0
	tick_alpha = 0.0
	_clock = 0.0
	_clock_drift = 0.0
	_accumulator = 0.0


## [param terrain] is what Terrain.parse returns; a client reads the same
## map the server does.
func mirror_terrain(terrain: Dictionary) -> void:
	if Net.is_authority():
		return
	_set_terrain(terrain)


func mirror_add(entity: GridEntity) -> void:
	if Net.is_authority():
		return
	if entity not in _entities:
		_entities.append(entity)
		_roster_changed()
	entity._mirror_attach()
	mirror_changed()


func mirror_remove(entity: GridEntity) -> void:
	if Net.is_authority():
		return
	_entities.erase(entity)
	_roster_changed()
	mirror_changed()


## Rebuilds occupancy from the entities' replicated tiles.
func mirror_changed() -> void:
	if Net.is_authority():
		return
	_occupancy.clear()
	for entity in _entities:
		if entity.holds_cell:
			_occupancy[entity.tile] = entity


func _try_hit(attacker: GridEntity, target: GridEntity, hit_damage: int, is_shove: bool,
		push_direction := Vector2i.ZERO, paid := false, lead := false) -> bool:
	if not Net.is_authority():
		return false
	if not attacker.spawned or not target.spawned or attacker == target:
		return false
	if not can_target(attacker, target) or is_stunned(attacker):
		return false
	if tick < attacker.next_attack_tick or not (in_reach(attacker, target, is_shove) or lead and _wind_up_reaches(attacker, target, true)
			or paid and not lead and not is_shove and _takes_windup_slack(attacker) and _wind_up_reaches(attacker, target, false, _landing_apart)):
		return false
	# No hitting mid-step: the attacker's tile changes when a step starts, but
	# on screen it is still crossing over, so the blow would land from afar.
	if tick < attacker.next_move_tick:
		return false
	var aim: Vector2i = target.tile - attacker.tile
	var way := melee_way(attacker, target)  # The cells' way, or the centres' where a free body is in it (699).
	if push_direction == Vector2i.ZERO:
		push_direction = way  # A spear's reach: pushed one cell's way.
	elif push_direction not in DIRECTIONS:
		return false
	elif push_direction == -way and not _can_land_behind(attacker, push_direction):
		# Overhead toss with nowhere to come down: refused, costs nothing.
		return false
	# The weapon in the blow (decision 338): its speed, and below its
	# damage (twice from behind with a dagger) and its force.
	var verb := {} if is_shove else blow_verb(attacker)
	attacker.next_attack_tick = tick + attack_ticks_of(attacker) if not is_shove else tick + attacker.attack_ticks
	# Jeff's lost clicks: a free body stands for the blow's own moment, not its cycle (the cycle still
	# gates its next blow), so a click away walks at once after it.
	_halt_for_blow(attacker, tick + blow_stand_ticks(attacker, &"shove" if is_shove else &"blow"))  # 688 amended (13).
	attacker._world_set_facing(way)
	if not is_shove:
		attacker._world_swung(way)
		entity_swung.emit(attacker, way)
	attacker._world_note_exertion(tick)
	attacker.protected = false  # So does attacking or shoving.
	var force := push_force(attacker, target)
	if not is_shove and not paid:
		_pay_swing(attacker, false)  # Decision 597, after its push is weighed; a wound-up blow paid as it began.
	if is_shove:
		# Paid now, whatever the shove goes on to do. Short on stamina: the
		# force shrinks in proportion and everything left is spent.
		var cost := shove_cost(force, target)
		if attacker.max_stamina > 0 and cost > 0:
			if attacker.stamina < cost:
				force *= float(attacker.stamina) / cost
				attacker.stamina = 0
			else:
				attacker.stamina -= cost
	if not is_shove:
		force *= ATTACK_FORCE_FACTOR * float(verb.get("force", 1.0))
	# Moving into it adds the attacker's momentum (decision 592), and
	# moving across it angles the push; a toss is aimed, and takes none.
	var push_way := Vector2(push_direction)
	if push_direction == way:
		push_way = push_way.normalized() * force + momentum_push(attacker, target, push_way)
		force = push_way.length()
	var raw_force := force
	if not is_shove and force < knockback_min_force:
		force = 0.0  # A blow too light to knock back: damage only.
	if not is_shove and hit_damage > 0 and not verb.is_empty():
		var scale := float(verb["damage"])
		# A dagger's double from behind, or (899) against a robber open after a lunge she stepped out of.
		if verb.get("kind") == "backstab" and (is_behind(attacker, target) \
				or (target is Monster and (target as Monster).open_after_miss())):
			scale *= float(verb["behind"])
		hit_damage = maxi(1, roundi(hit_damage * scale))
	if not is_shove and hit_damage > 0 and attacker.winded:
		hit_damage = maxi(1, roundi(hit_damage * winded_blow_scale))  # Decision 597.
	var down := int(verb["down_ticks"]) if verb.get("kind") == "knockdown" else 0
	if down > 0:
		down += int(Items.strength_value(slot_strength(attacker, Items.RIGHT_HAND), "down_ticks", 0))  # A heavy axe's.
	var deed := ""
	if not is_shove:
		deed = "downed" if down > 0 else "behind" if verb.get("kind") == "backstab" and is_behind(attacker, target) else "struck"
	_queue_hit(attacker, target, aim, push_direction, hit_damage, force, raw_force, is_shove, down)
	_hits[-1].push_way = push_way
	_hits[-1].deed = deed
	_hits[-1].pierce = verb.get("kind") in ["backstab", "reach"]
	if down > 0 and way in DIRECTIONS:
		# A giant axe's arc (decision 343): the cells either side of the
		# one struck, a step of 45 degrees each, take the same blow; a
		# friend there is spared as an arrow spares it (343 amended, 456).
		for turn in range(1, int(verb["arc"]) + 1):
			for side in [-1, 1]:
				var side_way := Vector2(way).rotated(side * turn * PI / 4.0)
				var cell := attacker.tile + Vector2i(clampi(roundi(side_way.x), -1, 1), clampi(roundi(side_way.y), -1, 1))
				var other: GridEntity = _occupancy.get(cell)
				if other != null and other != target and other != attacker and other.spawned \
						and can_target(attacker, other) and not spares(attacker, other) and can_melee(attacker.tile, cell):
					_queue_hit(attacker, other, cell - attacker.tile, cell - attacker.tile, hit_damage, force, raw_force, false, down)
					_hits[-1].deed = deed
	return true


## [param hit]'s push, held to its weapon's "max_cells" (the war hammer's
## 1: Jeff on v0.1.208, its knockback too high; a stagger and a one-cell
## shove): no more speed than slides it that far, so what it knocks on and
## any impact are a cell's too. A shove, or a verb without it (or 0), as
## it was.
func _capped_blow_push(hit: Hit) -> float:
	if hit.shove or not is_instance_valid(hit.source):
		return hit.force
	var cells := int(blow_verb(hit.source).get("max_cells", 0))
	if cells <= 0:
		return hit.force
	return minf(hit.force, (float(cells) + 0.5) / slide_per_speed)  # Half a cell over: _push floors its reach.


## 989: whether [param hit] moves what it strikes: a shove or a shield's bash always; a blow only with
## blow_knockback on, or as the Tomb Sledge's knockback verb (built as a throw: its look first, 874).
## A braced spear's blow on a charge ("braced") throws it back by its own momentum: a body in motion met.
func _blow_pushes(hit: Hit) -> bool:
	if hit.shove or hit.bash > 0 or blow_knockback != 0 or hit.deed == "braced":
		return true  # (A charge run onto a braced spear: thrown back by its own momentum, a body in motion meeting a stop.)
	return is_instance_valid(hit.source) and str(blow_verb(hit.source).get("kind", "")) == "knockback"


## A Hit of [param attacker] on [param target] queued for _resolve_hits.
func _queue_hit(attacker: GridEntity, target: GridEntity, aim: Vector2i, push_direction: Vector2i, hit_damage: int,
		force: float, raw_force: float, is_shove: bool, down_ticks: int) -> void:
	var hit := Hit.new()
	hit.source = attacker
	hit.target = target
	hit.source_id = attacker.id
	hit.source_name = attacker.name
	hit.target_name = target.name
	hit.direction = aim
	hit.push_direction = push_direction
	hit.damage = hit_damage
	hit.force = force
	hit.shove = is_shove
	hit.raw_force = raw_force
	hit.down_ticks = down_ticks
	_hits.append(hit)


## Ascending source id. A hit whose target is no longer where it was aimed
## (an earlier hit or a move displaced something) is dropped, never re-aimed.
func _resolve_hits() -> void:
	if _hits.is_empty():
		return
	var hits := _hits
	_hits = []
	hits.sort_custom(func(a: Hit, b: Hit) -> bool: return a.source_id < b.source_id)
	for hit in hits:
		if not _alive(hit.source) or not _alive(hit.target) \
				or hit.target.tile != hit.source.tile + hit.direction:
			if is_instance_valid(hit.source) and _logs_for(hit.source):
				_log("hit dropped: %s -> %s (no longer lined up)" % [hit.source_name, hit.target_name])
			continue
		if hit.bash > 0:
			_bash_lands(hit)
		if not hit.shove:
			var met: Variant = _meet_guard(hit.target, hit.source, hit.damage, hit.raw_force, false, hit.crushing, hit.told)
			if met != null:
				hit.damage = met[0]
				hit.force = met[1] if met[1] >= knockback_min_force else 0.0
		if hit.pierce:
			hit.damage = armour_turns(hit.target, hit.damage, "deflect_pierce")
		# 392 amended (5): a committed wind-up stands through a light blow.
		var braced := not hit.shove and hit.bash <= 0 and braces_against(hit.target, hit.damage)
		if braced:
			hit.force = 0.0
			_log("windup: %s stands through %s's blow (%d)" % [hit.target_name, hit.source_name, hit.damage])
		var is_creature := hit.target.is_creature()
		var landed := hit.damage > 0 and not is_sheltered(hit.target) and is_creature
		if hit.damage > 0 and not is_sheltered(hit.target):  # (Arriving, 661: no harm, wear or credit.)
			var creature := hit.target.is_creature()
			if hit.target is Monster and not hit.shove and wielded(hit.source) == "sword":
				practise(hit.source, "swordplay", ART_DEED_BLOW * _art_worth(hit.target))  # 766.
			damage(hit.target, hit.damage, hit.source, &"attack")
			if not hit.shove and not braced:
				_try_flank(hit.source, hit.target)  # 780, combat's side.
			if hit.down_ticks > 0 and _alive(hit.target) and hit.target.is_creature():
				knock_down(hit.target, hit.source, hit.down_ticks)
			if bool(Items.def(wielded(hit.source)).get("blunt", false)):
				_wear_bundle(hit.target)
			if creature and not braced and _alive(hit.target) and holder_grudge(hit.source, kind_of(hit.target)):
				_stun_for(hit.target, int(Items.growth()["grudge_stagger"]))  # A grudge's blow (decision 417).
		var lived := _alive(hit.target)
		var way := hit.push_way if hit.push_way != Vector2.ZERO else Vector2(hit.push_direction)
		var pushes := _blow_pushes(hit)
		if not pushes:
			hit.force = 0.0  # 989: it hurts where it stands.
		if hit.force > 0.0 and _alive(hit.target):
			_push(hit.source, hit.target, way, _capped_blow_push(hit), hit.push_direction != hit.direction)
		if _alive(hit.target) and not is_sheltered(hit.target):
			if not pushes or not _teeter_struck(hit.target, hit.source, way.normalized() * hit.raw_force):  # Over the rim (783).
				_rush_struck(hit.target, way.normalized() * hit.raw_force)  # A rush slowed or stopped (604).
		# The gear's deed once the push is done (783, combat's): a blow whose
		# knockback sent its foe to a fall that killed it felled it; a shove
		# has no deed.
		var killed := not _alive(hit.target)
		var fell_dead := lived and killed and is_creature and not hit.shove
		if (landed or fell_dead) and not hit.deed.is_empty():
			_credit(hit.source, Items.RIGHT_HAND, "felled" if killed else hit.deed)
		if (landed or fell_dead) and killed:
			_felled_with(hit.source, Items.RIGHT_HAND, hit.target)


## Force push (decision 592). [param force] is the speed the push gives
## [param first]; it slides slide_per_speed cells a unit of it (at most
## max_travel) along [param way], a line at any angle traced a cell at a
## time, losing speed as it goes. Stopped by a wall, a closed door or a
## step up, the speed left (u) hurts it, impact_per_energy x 1/2 m u^2;
## by a body, the two collide: the one met goes on at
## (1 + restitution) m1 u / (m1 + m2) (and may knock on another), the
## energy lost is shared as impact. Off a drop it falls, and the fall is
## what hurts. Nothing here knows what kind of entity it is pushing. A free
## body (688 amended (2)) slides from its centre, not a cell at a time
## (_free_slide): the same reach, at any angle, sliding along a wall it
## meets at a slant, and its slide is shown over the ticks after.
## [param toss]: the first body was tossed (aimed another way than straight
## on), for the views; what it knocks on is pushed. [param stagger]: the
## ticks a body that slid stays stunned past its slide (combat's; -1,
## knockback_stun_ticks). What happened to each body set moving, in order:
## {body, from, to, cells, stopped_by, impact}.
func _push(mover: GridEntity, first: GridEntity, way: Vector2, force: float, toss := false,
		stagger := -1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if way == Vector2.ZERO:
		return out
	# One cell a step along the line: the longer axis a whole cell each.
	var line := way / maxf(absf(way.x), absf(way.y))
	var body: GridEntity = first
	var u: float = force
	var set_moving: Dictionary[GridEntity, bool] = {}  # 688 amended (11): each met once a push.
	while body != null and u > 0.0:
		set_moving[body] = true
		if is_sheltered(body):
			# Arriving (decision 661): it does not give, and the push ends.
			if _logs_for(mover):
				_log("push: %s -> %s blocked: sheltered on arrival" % [mover.name, body.name])
			return out
		# An exhausted or downed body counts as less mass (pushed_mass).
		var body_mass := pushed_mass(body)
		# A cart on its rails rolls on instead of sliding (decision 794).
		if not toss and _start_roll(mover, body, line, u):
			out.append({"body": body, "from": body.tile, "to": body.tile, "cells": 0, "stopped_by": "rolling", "impact": 0})
			break
		# Less than a tile's worth of speed moves nothing and hurts nothing.
		# The ground it can cross: open cells' worth, each cell costing its
		# ground_drag (607), so a ford or grass or a slope up shortens it.
		var reach := u * slide_per_speed + 0.001
		var spent := 0.0
		var max_tiles: int = mini(floori(reach), max_travel)
		if max_tiles == 0:
			if _logs_for(mover):
				_log("push: %s -> %s blocked: too heavy (mass %s, speed %.2f)" % [mover.name, body.name, body_mass, u])
			return out
		var start: Vector2i = body.tile
		var tiles := 0
		var stopped := false
		var collided := false
		var stopped_by := "nothing (force spent)"
		var blocker: GridEntity = null
		var direction := Vector2i(roundi(line.x), roundi(line.y))
		# An overhead toss: the first body is lifted over the mover's own tile
		# and comes down behind it. That is two tiles of travel in one go.
		var lofted := body == first and body.tile + direction == mover.tile
		if lofted:
			if max_tiles < 2:
				stopped_by = "nothing (too heavy to lift overhead)"
				max_tiles = 0
			elif not _can_land_behind(mover, direction):
				stopped_by = "nothing (no room to land)"
				max_tiles = 0
			else:
				var landing: Vector2i = mover.tile + direction
				body._world_note_moved(tick)
				_relocate(body, landing)
				tiles = 2
				spent = 2.0  # Through the air.
				if is_burning(landing) and body.is_creature():
					stopped = true
					stopped_by = "fire"
					max_tiles = 0
		var door_hit: Door = null
		var fall := 0
		var teeter_way := Vector2i.ZERO  # Stopped on a rim, the drop this way (783).
		var glance := 0.0
		var traced := false
		if free_body(body) and not lofted:
			var slid := _free_slide(body, line.normalized(), u)
			traced = true
			tiles = slid["cells"]
			stopped = slid["stopped"]
			collided = slid["collided"]
			stopped_by = slid["stopped_by"]
			blocker = slid["blocker"]
			door_hit = slid["door"]
			fall = slid["fall"]
			teeter_way = slid["teeter"]
			glance = slid["glance"]
			spent = (u - float(slid["speed"])) * slide_per_speed  # So what is left below is the speed it stopped at.
			var going: Vector2 = slid["way"]
			line = going / maxf(absf(going.x), absf(going.y))  # Whom it meets goes on its way now.
			direction = Vector2i(roundi(line.x), roundi(line.y))
			body.free_kick_path = slid["path"]
			body.free_kick_at = tick
			body.free_kick_ticks = push_slide_ticks(maxi(tiles, 1))
			_free_kicked[body] = true
			body.free_way = Vector2.ZERO
			if body is Player:
				free_drop(body as Player)  # What it sent is not walked: the slide overrides it.
		while not traced and tiles < max_tiles:
			var next: Vector2i = start + Vector2i((line * (tiles + 1)).round())
			direction = next - body.tile
			var cost := ground_drag(body.tile, direction)
			if spent + cost > reach:
				break  # Its speed spent on the ground before this cell.
			if is_water(next) and not edge_blocks(body.tile, direction):
				# The water's edge: it stops there, unhurt.
				stopped = true
				stopped_by = "water"
				break
			if _terrain_blocks_step(body.tile, direction, false, false):
				stopped = true
				collided = true
				door_hit = _closed_door_across(body.tile, direction)
				stopped_by = "wall" if door_hit == null else door_hit.name
				break
			var drop := height_step(body.tile, direction)
			if drop < 0:
				# Nothing is pushed up a step.
				stopped = true
				collided = true
				stopped_by = "a ledge"
				break
			blocker = _occupancy.get(next)
			if blocker != null:
				stopped = true
				collided = true
				stopped_by = blocker.name
				break
			if drop > 0 and body.is_creature() and body.teeter == Vector2i.ZERO \
					and u - (spent + cost) / slide_per_speed < teeter_speed:
				# Too little speed left to go over (decision 783): on the rim.
				teeter_way = direction
				stopped = true
				stopped_by = "the rim (teetering)"
				break
			_relocate(body, next)
			tiles += 1
			spent += cost
			if drop > 0:
				# Off a ledge: it falls, and the fall is what hurts.
				fall = drop
				stopped = true
				stopped_by = "a fall of %d" % drop
				break
			if is_burning(next) and body.is_creature():
				stopped = true
				stopped_by = "fire"
				break
		# A body this push already set moving, met again (688 amended (11)): the chain ends
		# there, and the end hurts neither (no wall's slam, no speed handed back), so a blow's
		# impact reaches each body once however the chain turned.
		var met_again := blocker != null and set_moving.has(blocker)
		if met_again:
			stopped_by = "%s (met again)" % blocker.name
			blocker = null
			collided = false
		if tiles > 0:
			body.step_velocity = Vector2.ZERO  # Thrown off its feet: no step's momentum left.
			if _rushers.has(body) and body != mover:
				_end_rush(body, "knocked")  # Off its line (decision 604).

		# Speed spent on travel; what is left is what hits.
		var remaining := 0.0
		if stopped and fall == 0 and teeter_way == Vector2i.ZERO and not met_again:  # A rim hurts nothing.
			remaining = maxf(u - spent / slide_per_speed, 0.0)
		var impact := 0
		var passed := 0.0
		var blocker_impact := 0
		var wall_body := blocker != null and is_sheltered(blocker)
		if wall_body:
			# Arriving (decision 661): it does not give, so it is met as a
			# wall is, and nothing goes on.
			stopped_by = "%s (sheltered)" % blocker.name
			impact = roundi(impact_per_energy * 0.5 * body_mass * remaining * remaining)
		elif blocker != null:
			# A collision along the line: the one met takes up the speed.
			var blocker_mass := pushed_mass(blocker)
			passed = (1.0 + restitution) * body_mass * remaining / (body_mass + blocker_mass)
			var lost := 0.5 * body_mass * remaining * remaining - 0.5 * blocker_mass * passed * passed
			impact = roundi(impact_per_energy * maxf(lost, 0.0) * 0.5)
			blocker_impact = impact
		else:
			impact = roundi(impact_per_energy * 0.5 * body_mass * remaining * remaining)
		# A free body's slant into a wall it slid along: the speed it lost into it.
		impact += roundi(impact_per_energy * 0.5 * body_mass * glance * glance)

		if tiles > 0:
			body._world_slide_from(start, tick, push_slide_ticks(tiles))
		body._world_pushed(tiles, lofted and tiles > 0, toss and body == first, start, tick,
				push_slide_ticks(tiles), mover.owner_peer)
		var note := ""
		var next_body: GridEntity = null
		if impact > 0:
			# What it hit, for the views: a wall's stone, a door's wood, a body.
			var against := &""
			if blocker != null:
				against = &"body"
			elif door_hit != null:
				against = &"wood" if door_hit.body_material == GridEntity.BodyMaterial.WOOD else &"stone"
			elif collided or glance > 0.0:
				against = &"stone"
			_impact(body, impact, mover, against)
			if door_hit != null:
				_hit_door(door_hit, impact, mover)
		if fall > 0 and _alive(body):
			impact = _fall_hurt(body, fall, mover)
		# Running into something stuns, even with no force left to hurt.
		if collided:
			_stun(body, remaining)
		if tiles > 0 and fall == 0:
			_stun_for(body, push_slide_ticks(tiles) + (knockback_stun_ticks if stagger < 0 else stagger))
		if teeter_way != Vector2i.ZERO and _alive(body):
			_start_teeter(body, teeter_way)
		if blocker != null and not wall_body:
			_stun(blocker, remaining)
			note = " (%s takes %d, goes on at %.2f)" % [blocker.name, blocker_impact, passed]
			if blocker_impact > 0:
				_impact(blocker, blocker_impact, mover, &"body")
			if _alive(blocker):
				next_body = blocker
		_log("push: %s -> %s dir=%s force=%.2f tiles=%d impact=%d stopped_by=%s%s" % [
			mover.name, body.name, direction, u, tiles, impact, stopped_by, note])
		entity_pushed.emit(body, mover, direction, tiles, impact, stopped_by)
		out.append({"body": body, "from": start, "to": body.tile if is_instance_valid(body) else start,
			"cells": tiles, "stopped_by": stopped_by, "impact": impact})

		body = next_body  # It goes on from where it was met, the same way.
		u = passed
	return out


## A blow's push (decision 592), for combat: [param target] struck by
## [param source] with [param blow]'s impulse (kg x speed; blow_impulse
## gives the default), along its direction (a Vector2 at any angle; ZERO,
## source to target), the source's momentum added, held to
## knockback_min_force (not with no_floor true: the draugr's spin, which
## throws whoever it strikes, 603 amended (4)), then slid; its stagger the
## ticks stunned past the slide (-1, knockback_stun_ticks). Damage is the caller's. Server only;
## at once, not queued. {moved, distance (cells), cells (each body's end),
## stopped_by, impact_damage (the target's), struck (bodies knocked on),
## knocked_down, speed}; emitted as blow_resolved.
func apply_blow(source: GridEntity, target: GridEntity, blow: Dictionary) -> Dictionary:
	var result := _slide_result()
	if not Net.is_authority() or not _alive(source) or not _alive(target) or source == target:
		return result
	var direction: Vector2 = blow.get("direction", Vector2.ZERO)
	if direction == Vector2.ZERO:
		direction = body_centre(target) - body_centre(source)  # Centres (699).
	if direction == Vector2.ZERO:
		return result
	var way := direction.normalized() * float(blow.get("impulse", 0.0)) / maxf(pushed_mass(target), 0.001) \
			+ momentum_push(source, target, direction)
	if bool(blow.get("blow", false)) and blow_knockback == 0:
		way = Vector2.ZERO  # 989: a sweep's blow (sweep) hurts where it stands; nothing moved, nothing over a rim.
	result["speed"] = way.length()
	if way.length() >= knockback_min_force or bool(blow.get("no_floor", false)) and way.length() > 0.0:
		_fill_slide(result, target, _push(source, target, way, way.length(), false, int(blow.get("stagger", -1))))
	if _alive(target) and not is_sheltered(target) and not _teeter_struck(target, source, way):  # Over the rim (783).
		_rush_struck(target, way)  # A rush slowed or stopped (604).
	result["knocked_down"] = is_down(target)
	blow_resolved.emit(source, target, result)
	return result


## A body launched (decision 598): [param body] thrown by [param by] along
## [param toward] (any angle) at [param impulse] over its pushed mass, through
## 592's _push: it slides, meets walls, bodies and drops as any push does, and
## is not held to knockback_min_force (a throw, not a blow). Aimed back past
## [param by] from beside it, it goes over its head and lands behind, as a
## toss does. For the staff's grab and throw (combat weighs its cost by
## mass_of) and the heavy shot. [param stagger] as apply_blow's. Server only,
## at once. The same result as apply_blow's; emitted as launched.
func launch(by: GridEntity, body: GridEntity, toward: Vector2, impulse: float, stagger := -1) -> Dictionary:
	var result := _slide_result()
	if not Net.is_authority() or not _alive(by) or not _alive(body) or by == body or toward == Vector2.ZERO \
			or impulse <= 0.0:
		return result
	var speed := impulse / maxf(pushed_mass(body), 0.001)
	result["speed"] = speed
	var away := Vector2(body.tile - by.tile)
	_fill_slide(result, body, _push(by, body, toward, speed, toward.normalized().dot(away.normalized()) < 0.99, stagger))
	if _alive(body) and not _teeter_struck(body, by, toward.normalized() * speed):  # Over the rim (783).
		_rush_struck(body, toward.normalized() * speed)  # A rush slowed or stopped (604).
	result["knocked_down"] = is_down(body)
	_log("launch: %s throws %s toward %s at %.2f: %d cells, stopped by %s" % [by.name, body.name, toward, speed,
			result["distance"], result["stopped_by"]])
	launched.emit(by, body, result)
	return result


## An empty result of a slide (apply_blow's, launch's).
func _slide_result() -> Dictionary:
	return {"moved": false, "distance": 0, "cells": [], "stopped_by": "", "impact_damage": 0,
		"struck": [], "knocked_down": false, "speed": 0.0}


## [param result] filled from _push's [param pushed], [param target] the
## body set moving first.
func _fill_slide(result: Dictionary, target: GridEntity, pushed: Array[Dictionary]) -> void:
	for each: Dictionary in pushed:
		result["cells"].append(each["to"])
		if each["body"] == target:
			result["moved"] = each["cells"] > 0
			result["distance"] = each["cells"]
			result["stopped_by"] = each["stopped_by"]
			result["impact_damage"] = each["impact"]
		else:
			result["struck"].append(each["body"])


## A body moving itself down a line (decision 596): [param entity] lunges
## up to [param cells] along [param toward] (any angle, traced a cell at a
## time as a push is), each cell a step of lunge_ticks_per_cell times the
## cell's ground_drag (607 amended; its drive is not spent), so its
## velocity and momentum are real (body_velocity). Walls, closed doors,
## ledges, water, fire and a link's cell stop it as they stop a walk; a
## braced spear meets it as it meets a charge. [param opts]: blow ({impulse,
## stagger}, as apply_blow's), through (bool). Without through (a shield
## bash) it stops at the first body met and the blow lands there through
## apply_blow, its momentum added. With through (a charge down a line) each
## body met is a collision of the whole charger at its speed: the one met
## is pushed at (1 + restitution) m1 u / (m1 + m2) plus the blow's impulse
## over its mass, the charger goes on at (m1 - restitution m2) u / (m1 + m2)
## if that is lunge_min_speed or more and the cell came free, else it stops
## there; the energy lost is shared between them as impact. Server only, at
## once. {cells (moved), stopped_by, struck: [{body, cells, impact}],
## impact_damage (the lunger's)}; emitted as lunge_resolved.
func lunge(entity: GridEntity, toward: Vector2, cells: int, opts := {}) -> Dictionary:
	var state := _lunge_begin(entity, toward, cells, opts)
	if state.is_empty():
		return {"cells": 0, "stopped_by": "", "struck": [], "impact_damage": 0}
	while str(state["reason"]).is_empty():
		_lunge_cell(state, false)
	var moved: int = state["moved"]
	if moved > 0:
		entity._world_slide_from(state["start"], tick, float(state["spent_ticks"]))
		entity.next_move_tick = maxf(entity.next_move_tick, tick + float(state["spent_ticks"]))
	var result := _lunge_finish(state)
	_log("lunge: %s from %s %d cells toward %s, stopped by %s" % [entity.name, state["start"], moved, toward, result["stopped_by"]])
	lunge_resolved.emit(entity, result)
	return result


## A charge spread over time (decision 604): 596's lunge, a cell each
## lunge_ticks_per_cell / its speed x the cell's ground_drag, from the next tick on (_tend_rushes),
## so it can be met and struck on the way. [param opts] as lunge's, and
## "to": the cell it runs for (arrived there), else it runs its cells. Its
## speed u starts at 1 and is changed by what it meets: every hit on it
## (any blow or shove, even one under knockback_min_force) adds the hit's
## speed along the rush (impulse over its mass; the part behind it adds
## nothing), and it ends when u is rush_stop_speed or less ("blow"). A push
## that moves it ends it ("knocked"); so do a braced spear ("brace"), a body
## it cannot go on through ("body"), the terrain ("wall") and a stun
## ("stunned"); reaching its cell or running its cells is "arrived". Each
## end emits rush_ended(entity, reason, at, result). True if it started.
## Server only. A rushing body does not walk or strike on its own. A told
## run passes "within": its telegraph's cells (told_cells), and it stops,
## "arrived", before a cell its mark didn't show: a slanted run steps its
## cells along its slant, further than the line it told (780 amended (27),
## 602's promise that a blow lands where it's marked).
func rush(entity: GridEntity, toward: Vector2, cells: int, opts := {}) -> bool:
	if _rushers.has(entity):
		return false
	var state := _lunge_begin(entity, toward, cells, opts)
	if state.is_empty():
		return false
	state["due"] = float(tick) + 1.0
	_rushers[entity] = state
	entity.next_move_tick = maxf(entity.next_move_tick, state["due"])
	_log("rush: %s from %s toward %s, %d cells%s" % [entity.name, entity.tile, toward, cells,
			"" if state["to"] == NO_CELL else " to %s" % state["to"]])
	return true


## Whether [param entity] is rushing (rush).
func rushing(entity: GridEntity) -> bool:
	return _rushers.has(entity)


## Each rush's cell when due, in id order (the zone's step, before the act
## phase): only this zone's rushers (604 amended), since each zone keeps its
## own tick, terrain and occupancy.
func _tend_rushes() -> void:
	if _rushers.is_empty():
		return
	var each: Array[GridEntity] = []
	each.assign(_rushers.keys())
	each.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return a.id < b.id)
	for entity in each:
		var state: Dictionary = _rushers.get(entity, {})
		if state.is_empty():
			continue
		if not _alive(entity):
			_rushers.erase(entity)
			continue
		if entity.zone != zone.name:
			continue  # Another zone's, on its own clock and ground (604 amended).
		if is_stunned(entity):
			_end_rush(entity, "stunned")
			continue
		if float(tick) < float(state["due"]):
			continue
		_lunge_cell(state, true)
		if not str(state["reason"]).is_empty():
			_end_rush(entity, state["reason"])
		else:
			state["due"] = float(tick) + float(state["cell_ticks"])
			entity.next_move_tick = maxf(entity.next_move_tick, state["due"])


## A hit on [param body] (a blow's, shove's or launch's [param way], its
## speed vector before the threshold): a rushing body's speed changes by its
## part along the rush (decision 604), ending the rush once spent.
func _rush_struck(body: GridEntity, way: Vector2) -> void:
	var state: Dictionary = _rushers.get(body, {})
	if state.is_empty() or way == Vector2.ZERO:
		return
	var along := way.dot(Vector2(state["line"]).normalized())
	if along >= 0.0:
		return  # From behind: it adds nothing, and never stops it.
	state["u"] = float(state["u"]) + along
	_log("rush: %s struck, %.2f, its speed now %.2f" % [body.name, along, state["u"]])
	if float(state["u"]) <= rush_stop_speed:
		_end_rush(body, "blow")
	else:
		state["ticks"] = maxf(lunge_ticks_per_cell, 0.1) / float(state["u"])
		body.step_velocity = Vector2(state["line"]) / (float(state["ticks"]) * float(state["drag"]))


## [param body] stops on a rim teetering (decision 783), the drop
## [param way] from its cell: stunned teeter_ticks, then it finds its feet
## (_tend_teeters) unless a hit toward the drop sends it over first
## (_teeter_struck).
func _start_teeter(body: GridEntity, way: Vector2i) -> void:
	body.teeter = way
	body.teeter_until = tick + teeter_ticks
	_teetering[body] = body.tile
	_stun_for(body, teeter_ticks)
	_log("teeter: %s on the rim at %s, the drop %s" % [body.name, body.tile, way])


## A hit on [param body] by [param source] (a blow's, shove's or launch's
## [param way], before the threshold, as _rush_struck's): one teetering
## (decision 783) with any part of it toward the drop goes over, however
## light. Whether it went.
func _teeter_struck(body: GridEntity, source: GridEntity, way: Vector2) -> bool:
	if body.teeter == Vector2i.ZERO or way.dot(Vector2(body.teeter)) <= 0.0 or not _alive(source):
		return false
	if body.teeter_until == tick + teeter_ticks:
		return false  # The push that set it teetering, this tick: not twice.
	var toward := body.teeter
	var next := body.tile + toward
	if height_step(body.tile, toward) <= 0 or not is_walkable(next) or _occupancy.has(next):
		_end_teeter(body)  # The drop gone or filled: nothing to go over.
		return false
	_log("teeter: %s struck over the rim by %s" % [body.name, source.name])
	# Through _push, as any push off a ledge: it is still teetering, so it
	# goes over (its fall ends the teeter, _fall_hurt).
	_push(source, body, Vector2(toward), maxf(teeter_speed, ground_drag(body.tile, toward) / slide_per_speed + 0.01))
	return true


## The ways the rails on [param cell] run (decision 794): toward each
## orthogonal neighbour with track; none off the track.
func rails(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not _track.has(cell):
		return out
	for way: Vector2i in DIRECTIONS.slice(0, 4):
		if _track.has(cell + way):
			out.append(way)
	return out


## Whether [param cell]'s track is a buffer (decision 794: "mine_track"
## variant 3), where a rolling cart stops.
func is_buffer(cell: Vector2i) -> bool:
	return _track.get(cell, 0) == 3


## Whether [param cart] is rolling on its rails (decision 794).
func is_rolling(cart: GridEntity) -> bool:
	return _rolling.has(cart)


## [param cart] pushed by [param by] along [param line] at [param u] (cells
## a second): a Cargo on track whose rails run within 60 degrees of the
## push rolls that way (decision 794) at the push's speed along them, at
## most cart_top_speed, its next cell due at [param next] (now, -1). One
## already rolling has the push added to its speed along its way (a push
## against it slows it, or turns it back); [param walked] (a walker's step
## into it) keeps the faster of the two instead, so walking behind a cart
## never speeds it past the walk. Whether it took the push as a roll
## (false: not a cart on rails, or not along them, and the push goes on as
## any push does).
func _start_roll(by: GridEntity, cart: GridEntity, line: Vector2, u: float, walked := false, next := -1.0) -> bool:
	if not cart is Cargo or not _track.has(cart.tile) or line == Vector2.ZERO or not _alive(cart):
		return false
	var unit := line.normalized()
	var way := Vector2i.ZERO
	var along := 0.5
	for rail: Vector2i in rails(cart.tile):
		if unit.dot(Vector2(rail)) > along:
			along = unit.dot(Vector2(rail))
			way = rail
	if way == Vector2i.ZERO:
		return false
	var v := u * along
	if _rolling.has(cart):
		var state: Dictionary = _rolling[cart]
		var had: float = state["v"]
		var going: Vector2i = state["way"]
		if walked:
			v = maxf(v, had) if going == way else v
		elif going == way:
			v += had
		elif going == -way:
			v -= had
			if v < 0.0:
				way = going
				v = -v
		if next < 0.0 and going == way:
			next = float(state["next"])
	v = minf(v, cart_top_speed)
	if v < cart_stop_speed:
		if _rolling.has(cart):
			_end_roll(cart, "pushed to a stop")
		return true
	_rolling[cart] = {"by": by, "v": v, "way": way, "next": float(tick) if next < 0.0 else next}
	_log("roll: %s pushes %s %s at %.2f" % [by.name, cart.name, way, v])
	return true


## Each rolling cart's next cell, when due (decision 794).
func _tend_rolls() -> void:
	for cart: GridEntity in _rolling.keys():
		if not _alive(cart) or not _track.has(cart.tile):
			_rolling.erase(cart)
			continue
		var state: Dictionary = _rolling[cart]
		if float(tick) + 0.001 >= float(state["next"]):
			_roll_step(cart, state)


## [param cart] rolls on a cell along its rails, or stops (decision 794): on
## round a bend (the one other way its rails run), or stopped at a buffer,
## the track's end, a wall or a step; a body in its way takes 592's
## collision (the one met goes on at (1 + restitution) m1 v / (m1 + m2),
## pushed by whoever last pushed the cart, as a shove: 783's credit), the
## cart going on with what is left unless the body stayed. The slope adds
## or takes speed by its height (v^2 += 2 roll_gravity dh), the rails take
## track_drag of a ground cell's slide speed; too slow to reach the next
## cell, it rolls back if the way behind is downhill, else stops.
func _roll_step(cart: GridEntity, state: Dictionary) -> void:
	var at := cart.tile
	var way: Vector2i = state["way"]
	var v: float = state["v"]
	if not _track.has(at + way):
		var others := rails(at).filter(func(rail: Vector2i) -> bool: return rail != -way and rail != way)
		if others.size() != 1 or is_buffer(at):
			_end_roll(cart, "the buffer" if is_buffer(at) else "the track's end")
			return
		way = others[0]
	var next := at + way
	if _terrain_blocks_step(at, way, false, true):
		_end_roll(cart, "wall" if _terrain_blocks_step(at, way, false, false) else "a step")
		return
	var by: GridEntity = state["by"] if _alive(state["by"]) else cart
	var blocker: GridEntity = _occupancy.get(next)
	if blocker != null:
		var mass := pushed_mass(cart)
		var other := pushed_mass(blocker)
		var passed := (1.0 + restitution) * mass * v / (mass + other)
		_log("roll: %s runs into %s at %.2f (passes %.2f)" % [cart.name, blocker.name, v, passed])
		if not is_sheltered(blocker):
			_push(by, blocker, Vector2(way), passed)
		v = v * (mass - restitution * other) / (mass + other)
		if v < cart_stop_speed or _occupancy.get(next) != null:
			_end_roll(cart, "a body")
			return
	var squared := v * v + 2.0 * roll_gravity * (elevation_at(at) - elevation_at(next))
	v = sqrt(maxf(squared, 0.0)) - track_drag / slide_per_speed
	if squared <= 0.0 or v < cart_stop_speed:
		var back := at - way
		if _track.has(back) and elevation_at(back) < elevation_at(at) - 0.01 and not _terrain_blocks_step(at, -way, false, true):
			state["way"] = -way
			state["v"] = cart_stop_speed
			state["next"] = float(tick) + TICK_RATE / cart_stop_speed
			return
		_end_roll(cart, "nothing (its speed spent)")
		return
	v = minf(v, cart_top_speed)
	var ticks := TICK_RATE / v
	cart.move_ticks = ticks
	cart.step_velocity = Vector2(way) / ticks
	cart._world_set_facing(way)
	_relocate(cart, next)
	state["way"] = way
	state["v"] = v
	state["next"] = float(tick) + ticks


## [param cart] stops rolling (decision 794), [param why] for the log.
func _end_roll(cart: GridEntity, why: String) -> void:
	if not _rolling.has(cart):
		return
	_rolling.erase(cart)
	if is_instance_valid(cart):
		cart.step_velocity = Vector2.ZERO
		_log("roll: %s stops (%s) at %s" % [cart.name, why, cart.tile])


## [param body] no longer teeters (decision 783): it found its feet, went
## over, or the rim is gone.
func _end_teeter(body: GridEntity) -> void:
	_teetering.erase(body)
	if is_instance_valid(body):
		body.teeter = Vector2i.ZERO
		body.teeter_until = 0


## The world tick's (decision 783): a body teetering past its teeter_ticks,
## or moved off its rim some other way, finds its feet.
func _tend_teeters() -> void:
	if _teetering.is_empty():
		return
	for body: Variant in _teetering.keys():
		if not is_instance_valid(body):
			_teetering.erase(body)
		elif not _alive(body) or tick >= (body as GridEntity).teeter_until or (body as GridEntity).tile != _teetering[body]:
			_end_teeter(body as GridEntity)


## A fall of [param levels] for [param body], knocked off a ledge by
## [param source] (decision 783): fall_hp_per_level a level through
## World.damage (cause &"impact", so a foe it kills is the source's: its
## slayer, quests, grudges and loot, its drop where it lands), all its hp
## from fall_lethal_levels (the arena's dummy never dies: damage's rule),
## and a creature that lives lies down fall_down_ticks. The damage done.
func _fall_hurt(body: GridEntity, levels: int, source: GridEntity) -> int:
	_end_teeter(body)
	var amount := fall_hp_per_level * levels
	if levels >= fall_lethal_levels:
		amount = maxi(amount, body.hp)
	_stun(body, 0.0)
	var at := body.tile
	if body is Monster and is_instance_valid(source):
		(body as Monster).note_struck(source)  # Its slayer the shover's (damage notes only attack and shot).
	_impact(body, amount, source, &"stone")
	var alive := _alive(body)
	if alive and body.is_creature():
		knock_down(body, source, fall_down_ticks, true)  # A fall floors her, grace or none (343 amended (2)).
	_log("fall: %s fell %d levels to %s, %d hp%s" % [body.name if is_instance_valid(body) else "?", levels, at, amount,
			"" if alive else ", dead: what it carried lies there"])
	return amount


## [param entity]'s rush ends for [param reason]: rush_ended.
func _end_rush(entity: GridEntity, reason: String) -> void:
	var state: Dictionary = _rushers.get(entity, {})
	if state.is_empty():
		return
	_rushers.erase(entity)
	if str(state["reason"]).is_empty():
		state["reason"] = reason
		state["stopped_by"] = reason
	var result := _lunge_finish(state)
	result["reason"] = reason
	_log("rush: %s ends at %s after %d cells: %s" % [entity.name, entity.tile if _alive(entity) else state["start"], state["moved"], reason])
	rush_ended.emit(entity, reason, entity.tile if _alive(entity) else NO_CELL, result)


## A lunge's or a rush's state, or {} if [param entity] cannot.
func _lunge_begin(entity: GridEntity, toward: Vector2, cells: int, opts: Dictionary) -> Dictionary:
	if not Net.is_authority() or not _alive(entity) or is_stunned(entity) or toward == Vector2.ZERO or cells <= 0:
		return {}
	var line := toward / maxf(absf(toward.x), absf(toward.y))
	var ticks := maxf(lunge_ticks_per_cell, 0.1)
	# Its own speed from the start (a cell a lunge step), for the momentum it
	# carries and for a braced spear to read.
	entity.step_velocity = line / ticks
	entity.step_until = tick + cells * ticks
	entity._world_set_facing(Vector2i(roundi(line.x), roundi(line.y)))
	entity._world_note_exertion(tick)
	entity.protected = false
	return {"entity": entity, "start": entity.tile, "line": line, "cells": cells, "ticks": ticks,
		"u": line.length() / ticks, "blow": opts.get("blow", {}), "through": bool(opts.get("through", false)), "told": bool(opts.get("told", false)),
		"to": opts.get("to", NO_CELL), "within": opts.get("within", []), "moved": 0, "drag": 1.0, "cell_ticks": ticks, "spent_ticks": 0.0, "reason": "", "stopped_by": "", "struck": [], "impact": 0}


## One cell of a lunge or a rush ([param timed]: a rush's, drawn as it is
## taken). Sets state's reason and stopped_by when it ends.
func _lunge_cell(state: Dictionary, timed: bool) -> void:
	var entity: GridEntity = state["entity"]
	var line: Vector2 = state["line"]
	var moved: int = state["moved"]
	if moved >= int(state["cells"]) or entity.tile == state["to"]:
		state["reason"] = "arrived"
		state["stopped_by"] = "nothing (the lunge's length)"
		return
	var next: Vector2i = state["start"] + Vector2i((line * (moved + 1)).round())
	var direction := next - entity.tile
	if _terrain_blocks_step(entity.tile, direction, true) or not is_walkable(next) \
			or entity.is_creature() and is_burning(next) or not entity is Player and is_link_cell(next):
		state["reason"] = "wall"
		state["stopped_by"] = "wall" if _closed_door_across(entity.tile, direction) == null else "a door"
		return
	# After the terrain: a wall at its told end is still a wall (the king crashes).
	if not (state["within"] as Array).is_empty() and not next in (state["within"] as Array):
		state["reason"] = "arrived"
		state["stopped_by"] = "nothing (its told line's end)"
		return
	# The ground (607 amended): this cell takes ground_drag times its time, and
	# the body is at that cell's speed in it (what a spear or a body met
	# feels); its drive, u, is not spent, so it picks up on open ground.
	var drag := ground_drag(entity.tile, direction)
	state["drag"] = drag
	var cell_ticks := float(state["ticks"]) * drag
	entity.step_velocity = line / cell_ticks
	if _meets_brace(entity, next, direction, true):
		state["reason"] = "brace"
		state["stopped_by"] = "a braced spear"
		return
	var blow: Dictionary = state["blow"]
	var body: GridEntity = null
	for each in bodies_struck_at(next):  # Its holder first, as the hurl's (688 amended (5)).
		if each != entity:
			body = each
			break
	if body == null and _occupancy.has(next) and _occupancy[next] != entity:
		# A free body's held cell its circle has left (its claim waiting on
		# its own companion's): the cell stops the charge, nobody is struck.
		state["reason"] = "body"
		state["stopped_by"] = "a cell held (%s)" % (_occupancy[next] as GridEntity).name
		return
	if body != null:
		if not state["through"]:
			state["reason"] = "body"
			state["stopped_by"] = body.name
			if not blow.is_empty():
				var landed := apply_blow(entity, body, {"impulse": float(blow.get("impulse", 0.0)),
						"direction": line, "stagger": int(blow.get("stagger", -1))})
				state["struck"].append({"body": body, "cells": landed["distance"], "impact": landed["impact_damage"]})
			return
		var u: float = float(state["u"]) / drag  # Its speed in this cell.
		var m1 := pushed_mass(entity)
		var m2 := pushed_mass(body)
		var given := (1.0 + restitution) * m1 * u / (m1 + m2)
		var kept := (m1 - restitution * m2) * u / (m1 + m2)
		var lost := 0.5 * m1 * u * u - 0.5 * m1 * maxf(kept, 0.0) * maxf(kept, 0.0) - 0.5 * m2 * given * given
		var impact := roundi(impact_per_energy * maxf(lost, 0.0) * 0.5)
		var speed := given + float(blow.get("impulse", 0.0)) / maxf(m2, 0.001)
		var stunned_until := body.stunned_until_tick  # Before the push staggers it (340 amended (3)).
		var pushed := _push(entity, body, line, speed, false, int(blow.get("stagger", -1)))
		var went := 0
		for each: Dictionary in pushed:
			if each["body"] == body:
				went = each["cells"]
		# A told charge (340 amended (3)): the one met takes it on a raised shield facing the line;
		# all of it taken there, it has no impact (no stagger, no wear) and struck counts what it took.
		var taken := told_guard(body, entity, impact, line, stunned_until) if impact > 0 and bool(state.get("told", false)) else impact
		if impact > 0:
			if taken > 0:
				_impact(body, taken, entity, &"body")
			_impact(entity, impact, entity, &"body")
			state["impact"] = int(state["impact"]) + impact
		state["struck"].append({"body": body, "cells": went, "impact": taken})
		_log("lunge: %s meets %s at %.2f: it goes %d, the charge goes on at %.2f" % [entity.name, body.name, u, went, kept])
		kept *= drag  # Back to its drive.
		state["u"] = kept
		if kept > 0.0:
			state["ticks"] = maxf(lunge_ticks_per_cell, 0.1) / kept
			cell_ticks = float(state["ticks"]) * drag
		if not _alive(entity) or kept < lunge_min_speed or _occupancy.has(next):
			state["reason"] = "body"
			state["stopped_by"] = body.name
			return
	var from := entity.tile
	_relocate(entity, next)
	state["moved"] = moved + 1
	_trample(entity, from)
	state["cell_ticks"] = cell_ticks
	state["spent_ticks"] = float(state["spent_ticks"]) + cell_ticks
	entity.step_velocity = line / cell_ticks
	entity.step_until = tick + cell_ticks
	entity.last_step_tick = tick
	if timed:
		entity._world_slide_from(from, tick, cell_ticks)
	if entity.tile == state["to"]:
		state["reason"] = "arrived"
		state["stopped_by"] = "nothing (it arrived)"


## A lunge's or a rush's result from its state.
func _lunge_finish(state: Dictionary) -> Dictionary:
	var entity: GridEntity = state["entity"]
	if _alive(entity) and entity.is_creature():
		noise(entity.tile, Senses.NOISE_FIGHT, &"fight", entity)
	return {"cells": state["moved"], "stopped_by": state["stopped_by"], "struck": state["struck"],
		"impact_damage": state["impact"]}


## A sweep through a cone (decision 605): every body within [param cells]
## of [param source] whose angle off [param toward] is within half of
## [param arc_degrees], and that a swing could reach (no wall or closed door
## on the cells between: _sweep_reaches), takes apply_blow along its own
## line from the source, so the push fans out. [param blow] as apply_blow's
## (impulse, stagger; swing_impulse gives a weapon's; "only", an Array, to
## push those alone: decision 810's struck). The bodies are taken
## as they stand when it starts and struck from one edge of the cone to the
## other; one already knocked out of it on the way is passed over. Server
## only, at once. Each struck body's {body, result}; emitted as swept.
func sweep(source: GridEntity, toward: Vector2, arc_degrees: float, cells: int, blow: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not Net.is_authority() or not _alive(source) or toward == Vector2.ZERO or cells <= 0:
		return out
	var half := deg_to_rad(arc_degrees) / 2.0 + 0.01
	var found: Array[Array] = []
	for dy in range(-cells, cells + 1):
		for dx in range(-cells, cells + 1):
			var off := Vector2i(dx, dy)
			if off == Vector2i.ZERO:
				continue
			var body: GridEntity = _occupancy.get(source.tile + off)
			if body == null or body == source or not _alive(body):
				continue
			if blow.has("only") and body not in (blow["only"] as Array):
				continue  # Only those its tell struck (decision 810): a body spared is not pushed either.
			var angle := toward.angle_to(Vector2(off))
			if absf(angle) <= half and _sweep_reaches(source.tile, source.tile + off):
				found.append([angle, body])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for each: Array in found:
		var body: GridEntity = each[1]
		if not _alive(body):
			continue
		var off := body.tile - source.tile
		if maxi(absi(off.x), absi(off.y)) > cells or absf(toward.angle_to(Vector2(off))) > half:
			continue  # Knocked out of the cone by one struck before it.
		out.append({"body": body, "result": apply_blow(source, body, {"impulse": float(blow.get("impulse", 0.0)),
				"direction": Vector2(off), "stagger": int(blow.get("stagger", -1)), "blow": true})})  # 989: a blow.
	_log("sweep: %s toward %s, %.0f degrees, %d cells: %d struck" % [source.name, toward, arc_degrees, cells, out.size()])
	swept.emit(source, out)
	return out


## Whether a swing from [param from] reaches [param to]: every step of the
## straight line between them open (can_melee), bodies aside.
func _sweep_reaches(from: Vector2i, to: Vector2i) -> bool:
	var off := to - from
	var steps := maxi(absi(off.x), absi(off.y))
	var at := from
	for k in range(1, steps + 1):
		var next := from + Vector2i((Vector2(off) * float(k) / steps).round())
		if not can_melee(at, next):
			return false
		at = next
	return true


## A weapon's swing's impulse (decision 605): [param wielder]'s blow with
## [param item] (blow_impulse at its verb) and the thing's own weight swung,
## weight x swing_speed. For the draugr's 7 kg battle axe, 178: an 80 kg
## player knocked 3 cells.
func swing_impulse(wielder: GridEntity, item: String) -> float:
	return blow_impulse(wielder, Items.verb_of(item)) + Items.weight_of(item) * swing_speed


## A thing thrown down a line (decision 606; 606 amended, its options):
## what [param by] holds in
## [param slot] leaves its hand and flies along [param toward] (any angle,
## traced a cell at a time), at most [param cells]; a wall, a closed door or
## higher ground stops it before. The first body on the line is launched
## (598) along it at the thing's weight x [param speed] and takes impact by
## 592's rule; the thing lands at that body's feet (the cell it was struck
## on), else where its flight ended, on dry ground (put_on_ground, spilling
## if the cell is full), for anyone to pick up. Its flight is told to the
## views (GridEntity.hurled). The damage of the hit is the caller's (combat).
## A body struck and not moved still staggers by the hit's speed (_stun).
## [param opts]: lands ("feet", the default; "before": the cell before the
## body, the thrower's own if it stood beside it, as the pack's throw has
## it), hurts (the body takes impact_per_energy x 1/2 x the thing's weight
## x [param speed]^2, its energy: the pack's throw, at a real speed; a
## caller dealing the hit's damage itself, as combat's axe does, leaves it
## off). Server only, at once. {thrown, landed (a cell, NO_CELL if it found
## no ground), hit (the body, or null), hit_result (launch's, {} for none),
## impact}; emitted as hurled.
func hurl(by: GridEntity, slot: int, toward: Vector2, cells: int, speed: float, opts := {}) -> Dictionary:
	var out := {"thrown": false, "landed": NO_CELL, "hit": null, "hit_result": {}, "impact": 0}
	if not Net.is_authority() or not _alive(by) or is_stunned(by) or not holds_in_hands(by) \
			or slot not in [Items.RIGHT_HAND, Items.LEFT_HAND] or by.slots[slot].is_empty() or toward == Vector2.ZERO or cells <= 0:
		return out
	var id := by.slots[slot]
	var line := toward / maxf(absf(toward.x), absf(toward.y))
	var at := by.tile
	var dry := by.tile
	var hit: GridEntity = null
	for k in range(1, cells + 1):
		var next: Vector2i = by.tile + Vector2i((line * k).round())
		var step := next - at
		if _terrain_blocks_step(at, step, false, false) and not is_water(next) or edge_blocks(at, step):
			break
		for body in bodies_struck_at(next):  # A free body by struck_cell (enemy-ai's free-walk audit).
			if body != by:
				hit = body
				break
		if hit != null:
			at = next
			break
		at = next
		if not is_water(at):
			dry = at
	var uid := _take_out(by, slot)  # A wielding monster's hand too (the draugr's axe).
	if uid == 0:
		return out
	_put_down_by[uid] = _label_of(by)
	var feet := at if hit != null and str(opts.get("lands", "feet")) == "feet" else dry
	out["thrown"] = true
	if hit != null:
		items.note(uid, "thrown", "at %s by %s" % [_label_of(hit), _label_of(by)], zone.name, hit.tile)
		out["hit"] = hit
		out["stunned_until"] = hit.stunned_until_tick  # Before the launch (340 amended (3): the told guard reads it).
		var weight := Items.weight_of(id)
		out["hit_result"] = launch(by, hit, line, weight * speed)
		if _alive(hit) and not out["hit_result"].get("moved", false):
			_stun(hit, float(out["hit_result"].get("speed", 0.0)))  # Struck where it stands: it staggers.
		if bool(opts.get("hurts", false)) and _alive(hit):
			out["impact"] = roundi(impact_per_energy * 0.5 * weight * speed * speed)
			if out["impact"] > 0:
				_impact(hit, out["impact"], by, &"body")
	var landed := put_on_ground(uid, feet, by.tile)
	out["landed"] = landed
	_thud(landed, id, by)
	by._world_hurled(id, landed if landed != NO_CELL else at)
	_log("hurl: %s threw %s from %s toward %s, landing at %s%s" % [by.name, id, by.tile, toward, landed,
			"" if hit == null else ", hitting %s" % hit.name])
	hurled.emit(by, id, landed, hit)
	return out


## The impulse of [param attacker]'s blow with [param verb] (blow_verb's),
## standing (decision 592's draft, today's feel): strength x its mass x
## shove_scale x ATTACK_FORCE_FACTOR x the verb's force x its stamina
## fraction. A body of mass m is pushed at this over m.
func blow_impulse(attacker: GridEntity, verb: Dictionary) -> float:
	if attacker.strength <= 0:
		return 0.0
	return attacker.strength * attacker.mass * shove_scale * ATTACK_FORCE_FACTOR * float(verb.get("force", 1.0)) \
			* attacker.stamina_fraction()


## True if a body tossed over [param mover] in [param direction] has a free
## tile to come down on directly behind it, with no wall in the way.
func _can_land_behind(mover: GridEntity, direction: Vector2i) -> bool:
	var from: Vector2i = mover.tile - direction
	return not _terrain_blocks_step(from, direction) \
			and not _terrain_blocks_step(mover.tile, direction) \
			and not _occupancy.has(mover.tile + direction)


## Ticks a push of [param tiles] is drawn sliding.
static func push_slide_ticks(tiles: int) -> int:
	return clampi(tiles * PUSH_SLIDE_TICKS_PER_TILE, 1, MAX_PUSH_SLIDE_TICKS)


## Creatures only. A longer stun replaces a shorter one; they do not add up.
func _stun(entity: GridEntity, remaining_force: float) -> void:
	_stun_for(entity, stun_ticks_base + roundi(remaining_force * stun_ticks_per_force))


## Stuns [param entity] for [param ticks] from now, if that is longer. A
## steadied body (843) isn't, unless [param through_steady] (a flank) or it
## is his own crash; a boss or apex staggered is steadied as it ends.
func _stun_for(entity: GridEntity, ticks: int, cause: StringName = &"", through_steady := false) -> void:
	if not _alive(entity) or not entity.is_creature() or is_sheltered(entity):
		return
	if _steady.has(entity) and not through_steady and cause != &"crash":
		return  # Steadied (843): the blow's harm and push as ever, no stagger.
	entity.draw_queued = false  # 928: a draw asked for after a shot does not begin once struck reeling.
	entity.shot_queued = {}  # 677 amended (4): nor a tap waiting behind a held shot.
	if cause == &"" and entity.stun_cause_tick == tick:
		cause = entity.stun_cause  # The same blow's stun drawn out (a bash's slide): its cause kept.
	if tick + ticks > entity.stunned_until_tick:
		entity._world_stunned(tick + ticks, ticks, cause)  # Its cause told with it (379 amended).
		if steadies(entity):
			_steady_after[entity] = true


## Whether [param entity] steadies coming out of a stagger (843): a boss
## (Monster.boss: the draugr, the named chiefs) or an apex. Ordinary foes
## and the risen dead never do.
func steadies(entity: GridEntity) -> bool:
	return entity is Monster and ((entity as Monster).boss or Monster.is_apex(kind_of(entity)))


## Whether [param entity] is steadied now (843). Server only: false off
## authority.
func is_steadied(entity: GridEntity) -> bool:
	return _steady.has(entity)


## Steadied (843), each tick in this zone: a boss or apex out of its
## stagger (no longer stunned, not lying) is steadied; one steadied
## steady_ticks with no told move of his begun since under way is steadied
## no more. A told move resolving ends it sooner (end_telegraph).
func _tend_steady() -> void:
	if _steady_after.is_empty() and _steady.is_empty():
		return
	for entity: Variant in _steady_after.keys():
		if not _alive(entity):
			_steady_after.erase(entity)
		elif entity.zone == zone.name and not is_stunned(entity) and not is_down(entity):
			_steady_after.erase(entity)
			_steady_begin(entity)
	for entity: Variant in _steady.keys():
		if not _alive(entity):
			_steady.erase(entity)
		elif entity.zone == zone.name and tick >= int(_steady[entity]["until"]) \
				and _told_since(entity, int(_steady[entity]["from"])) == 0:
			_steady_end(entity, "its time out")


func _steady_begin(entity: GridEntity) -> void:
	var fresh := not _steady.has(entity)
	_steady[entity] = {"from": tick, "until": tick + steady_ticks}
	if fresh:
		(entity as Monster)._cry(&"steady", 0)  # Quiet (radius 0): told to the views, heard by no one.
	_log("steady: %s sets himself" % entity.name)


func _steady_end(entity: GridEntity, why: String) -> void:
	if not _steady.has(entity):
		return
	_steady.erase(entity)
	if _alive(entity):
		(entity as Monster)._cry(&"steady_over", 0)
	_log("steady: %s's over, %s" % [entity.name, why])


## A telegraph of [param entity]'s begun at or after [param from] and not
## yet over: its id, 0 for none.
func _told_since(entity: GridEntity, from: int) -> int:
	for id: int in _telegraphs:
		if _telegraphs[id]["source"] == entity and int(_telegraphs[id]["data"]["from_tick"]) >= from:
			return id
	return 0


## [param against] is what it hit: &"stone", &"wood", &"body", or &"" (it
## was stopped by fire, not by anything).
func _impact(entity: GridEntity, amount: int, source: GridEntity, against: StringName) -> void:
	entity._world_impacted(amount, against)
	damage(entity, amount, source, &"impact")
	_wear_bundle(entity)


## Resting and walking regain stamina. Attacking, shoving, or being moved more
## than one tile in a tick stops it for that tick and stamina_regen_delay more.
func _regen_stamina() -> void:
	for entity in _entities:
		# Winded (decision 597): from 0 until back at recover_at, for those
		# who pay for their swings.
		if entity.max_stamina > 0 and entity.pays_swings and not entity.winded and entity.stamina <= 0:
			entity.winded = true
		elif entity.winded and (entity.stamina >= mini(recover_at, entity.max_stamina) or not entity.pays_swings):
			entity.winded = false
		var delay := winded_regen_delay if entity.winded else stamina_regen_delay
		var every := maxi(1, entity.stamina_regen_every)
		if entity.max_stamina > 0 and entity.stamina < entity.max_stamina \
				and tick - entity.last_exertion_tick() > delay and tick % every == 0:
			var breath := entity.stamina_regen_amount if entity.stamina_regen_amount > 0 else stamina_regen
			var rate := breath * load_breath(entity)
			if rate < breath:
				# The fraction carried by the breath's count: plate's 1.6 a
				# breath gives 1, 2, 2, 1, 2..., with no state kept.
				var n := tick / every
				breath = floori(rate * (n + 1)) - floori(rate * n)
			entity.stamina = mini(entity.stamina + breath, entity.max_stamina)


func _apply_hazards() -> void:
	if not fields.has_heat():
		return
	if _carried_heat():
		for entity in _entities.duplicate():
			if _alive(entity) and entity.is_creature() and is_burning(entity.tile):
				damage(entity, FIRE_DAMAGE, null, &"fire")
		return
	# Nobody carries heat (as now, always): only who stands where the map's
	# own heat burns, in id order as above, not every entity.
	var burning: Array[GridEntity] = []
	for cell in fields.hot_cells(self, HEAT_BURN):
		var entity: GridEntity = _occupancy.get(cell)
		if entity != null and _alive(entity) and entity.is_creature():
			burning.append(entity)
	burning.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return a.id < b.id)
	for entity in burning:
		damage(entity, FIRE_DAMAGE, null, &"fire")


## One walking step for [param entity], shoving the pushable chain ahead of
## it, drawn from [param start] (a tick, maybe fractional) for
## [param duration] ticks.
func _shift(mover: GridEntity, entity: GridEntity, direction: Vector2i, push_budget: float,
		duration: float, start: float) -> bool:
	var from: Vector2i = entity.tile
	var to: Vector2i = from + direction
	if _step_blocked(from, direction, entity.is_creature()):
		return false
	var door := _closed_door_across(from, direction)
	if door != null and not may_open(entity, door):
		return false
	var blocker: GridEntity = _occupancy.get(to)
	if blocker != null:
		if not blocker.pushable or blocker.mass > push_budget:
			return false
		if not _shift(mover, blocker, direction, push_budget - blocker.mass, duration, start):
			return false
	if door != null:
		_set_door(door, true, entity)  # A creature that may; anything else was blocked above.
	_relocate(entity, to)
	entity._world_slide_from(from, start, duration)
	if entity != mover:
		entity._world_pushed(1, false, false, from, start, duration, mover.owner_peer)
		_log("push: %s -> %s dir=%s tiles=1 impact=0 stopped_by=nothing (walked into)" % [
			mover.name, entity.name, direction])
		entity_pushed.emit(entity, mover, direction, 1, 0, "nothing (walked into)")
		# Walked into along its rails, a cart rolls on (decision 794): at the
		# walker's pace, or what its shove would give it if less.
		if duration > 0.0 and entity is Cargo and _track.has(entity.tile):
			entity.move_ticks = duration
			_start_roll(mover, entity, Vector2(direction), minf(TICK_RATE / duration, push_force(mover, entity)), true, start + duration)
	return true


## A player's step into their own companion's cell (the swap rule; ui's
## trace: held-key corrections beside her were steps the server took late,
## waiting on her make_way or bump): they change places on this tick, the
## step on its own clock from [param start]. Only their own companion,
## alive, not downed, lying or stunned; dodging or fighting she swaps
## all the same (679 amended: her intent is the server's alone, and a
## refusal the client cannot foresee snaps his own body back; a wind-up she
## began is given up, moved off its cell, and a blow lands from where she
## now stands or misses); never across a wall, a closed door or a corner
## (swap_places). False, nothing done, otherwise (decision 679).
func _swap_with_own(entity: GridEntity, direction: Vector2i, duration: float, start: float) -> bool:
	if not entity is Player:
		return false
	var pet := _occupancy.get(entity.tile + direction) as Companion
	if pet == null or pet.keeper != entity or not _alive(pet) or is_downed(pet) or is_down(pet) or is_stunned(pet):
		return false
	return swap_places(entity, pet, duration, start)


## [param a] and [param b], side by side, change places at once, each
## sliding over [param duration] ticks as a step from [param start] (this
## tick when not given): a companion making way for her player where there
## is no room to step aside (Companion.bumped), a player's step into her
## (_swap_with_own). Both must be creatures, next to each other, with
## nothing between.
func swap_places(a: GridEntity, b: GridEntity, duration: float, start := -1.0) -> bool:
	if not Net.is_authority() or not a.is_creature() or not b.is_creature() or not are_adjacent(a.tile, b.tile):
		return false
	if free_body(a) or free_body(b):
		return false  # A free body passes through his own companion instead (688).
	var direction: Vector2i = b.tile - a.tile
	if _terrain_blocks_step(a.tile, direction, true) or _terrain_blocks_step(b.tile, -direction, true) \
			or _closed_door_across(a.tile, direction) != null:
		return false
	var at: Vector2i = a.tile
	var bt: Vector2i = b.tile
	var from := float(tick) if start < 0.0 else start
	_occupancy[at] = b
	_occupancy[bt] = a
	for each: Array in [[a, at, bt], [b, bt, at]]:
		var entity: GridEntity = each[0]
		entity._world_set_tile(each[2])
		entity._world_note_moved(tick)
		entity._world_slide_from(each[1], from, duration)
		entity.next_move_tick = from + duration
	_log("swap: %s %s <-> %s %s" % [a.name, at, b.name, bt])
	entity_moved.emit(a, at, bt)
	entity_moved.emit(b, bt, at)
	return true


## A free body (688, combat's side; ui: "an attack or swing stops the body
## for its windup") stands where it is from its blow, swing, shove, door's
## bash or wind-up until [param until_tick] (halt), where a body on the grid
## is refused mid-step. Nothing for a body on the grid.
func _halt_for_blow(entity: GridEntity, until_tick: int) -> void:
	if free_body(entity):
		halt(entity, until_tick)


## How long a free body stands for one part of a blow it fires now (688 amended (13)): the one
## reckoning every server halt for a blow reads (_halt_for_blow's callers), whole in blow_stand,
## which free_net_test _test_blow_stands holds to what the server stands for every verb and
## order, so a change to any stand is seen there. [param part]: &"blow" a plain blow, a swing at
## nothing or a lead's strike (its moment, not its cycle: Jeff's lost clicks); &"shove"; &"wind_up"
## a heavy's wind-up or a lead (338 amended; [param lead_ticks] a monster kind's own lead, never
## shortening a heavy's); &"recover" a heavy's head in the ground after it lands (750); &"bash" a
## bash's moment. 0 for anything else.
func blow_stand_ticks(entity: GridEntity, part: StringName, lead_ticks := 0) -> int:
	match part:
		&"blow":
			return mini(attack_ticks_of(entity), BLOW_STAND_TICKS)
		&"shove":
			return mini(entity.attack_ticks, BLOW_STAND_TICKS)
		&"wind_up":
			var heavy := int(blow_verb(entity).get("windup", 0)) > 0
			return windup_ticks(entity) if heavy or lead_ticks <= 0 else maxi(lead_ticks, windup_ticks(entity))
		&"recover":
			return recover_ticks(entity)
		&"bash":
			return int(bash_verb(entity).get("bash_stagger", 0))
	return 0


## What a player's [param order] at [param target] (or [param direction], a swing) fires as, in
## reach and ready (Player._pursue_action, which reads it): &"swing" at nothing, &"blow",
## &"wind_up" (its weapon winds up, heavy or a lead), &"shove", &"bash" (a signature that is
## one), &"" none.
func blow_of(entity: GridEntity, order: GridEntity.Order, target: GridEntity, direction := Vector2i.ZERO) -> StringName:
	match order:
		GridEntity.Order.SWING:
			if stand_target(entity, direction) == null:
				return &"swing"
			return &"wind_up" if windup_ticks(entity) > 0 else &"blow"
		GridEntity.Order.ATTACK:
			return &"wind_up" if windup_ticks(entity) > 0 else &"blow"
		GridEntity.Order.SHOVE:
			return &"shove"
		GridEntity.Order.SIGNATURE:
			return &"bash" if signature_of(entity) == "bash" else &""
	return &""


## The whole stand of a blow of kind [param kind] fired now (688 amended (13)), its parts as
## the server halts them: {"ticks": from the fire to its end, "lands": ticks to a wind-up's
## landing (0 none), "walked_off": whether a walk off its way ends the stand at once (a
## heavy's given up, _free_give_up_wind_up; since 887 a lead's halt lifted, its blow judged by
## reach as it lands)}.
func blow_stand(entity: GridEntity, kind: StringName) -> Dictionary:
	match kind:
		&"blow", &"swing":
			return {"ticks": blow_stand_ticks(entity, &"blow"), "lands": 0, "walked_off": false}
		&"shove":
			return {"ticks": blow_stand_ticks(entity, &"shove"), "lands": 0, "walked_off": false}
		&"bash":
			return {"ticks": blow_stand_ticks(entity, &"bash"), "lands": 0, "walked_off": false}
		&"wind_up":
			var w := blow_stand_ticks(entity, &"wind_up")
			var heavy := int(blow_verb(entity).get("windup", 0)) > 0
			if heavy:
				# Landed through _try_hit (its moment), then planted recover ticks (750).
				return {"ticks": w + maxi(blow_stand_ticks(entity, &"blow"), blow_stand_ticks(entity, &"recover")), "lands": w, "walked_off": true}
			# A lead (887): planted through its landing tick and no longer, cut to its next blow's start.
			return {"ticks": mini(w + 1, attack_ticks_of(entity)), "lands": w, "walked_off": true}
	return {"ticks": 0, "lands": 0, "walked_off": false}


## Where [param entity]'s shots and lobs start (688, combat's side): a free
## body's own centre (free_pos), else its cell's. On a client free_pos is
## not kept (a replicated tile leaves it where the body was placed), so
## its own body's centre is where its view draws it (689's FreeNet.Own),
## and any other's its cell's (677 amended: aimed from the join cell, the
## lob's circle fell on walls and roofs and showed red).
func shot_origin(entity: GridEntity) -> Vector2:
	if not free_body(entity):
		return Vector2(entity.tile)
	if Net.is_authority():
		return entity.free_pos
	var view: Variant = entity.get("free_view")
	if view is FreeNet.Own and (view as FreeNet.Own).base != Vector2.INF:
		return (view as FreeNet.Own).shown(entity)
	return Vector2(entity.tile)


## Whether [param entity] moves as a free body (decision 688): a player,
## always since 703.
func free_body(entity: GridEntity) -> bool:
	if not Net.is_authority():
		# A client's rules follow each body (decision 693): free while the
		# server sends its free state, whatever a client starts with.
		return entity is Player and not (entity as Player).free_state.is_empty()
	return entity is Player


## Queues one input command for [param entity]'s free body (688): its
## [param intent], a way of length up to 1 (shorter walks slower), held for
## [param seconds], numbered [param seq] by its client (688 amended: the
## server's ack, Player.free_acked). Applied in order in its act
## (tend_free_body). Server only.
func free_input(entity: GridEntity, intent: Vector2, seconds: float, seq := -1) -> void:
	if not Net.is_authority() or not free_body(entity) or not is_finite(intent.x) or not is_finite(intent.y):
		return
	var player := entity as Player
	_free_give_up_wind_up(player, intent)
	if player.free_inputs.size() >= FREE_INPUTS_MAX:
		_free_acked(player, player.free_inputs.pop_front())
	player.free_inputs.append({"intent": intent.limit_length(1.0), "ticks": clampf(seconds * TICK_RATE, 0.0, FREE_BANK_TICKS),
		"used": 0.0, "seq": seq})


## A free body's wind-up given up by walking off it (392 amended, the
## coordinator's; ui and items: under free walk the halt dropped every
## command and the grid's cancel, a step off its cell, never came, so every
## heavy wind-up landed): an [param intent] of at least
## WIND_UP_LEAVE_INTENT not strictly within WIND_UP_KEEP_ANGLE of the way to its target ends
## it (cancel_wind_up, paid and not refunded as ever) and lifts its halt, so
## the command walks. Pressing on at the foe, as a chase's late commands
## do, keeps it.
##
## 887: a lead (338 amended, the sword's 2 ticks) walked off its way is not given up here: it
## is marked "walked" and its halt lifted, so the body steps at once (a reader steps out of a
## robber's red); it lands as it falls due if the target is still in reach then (lead_slack
## past it), so a click made walking still lands (392 amended (6)), and only a step that took
## her out of reach gives it up, its stamina given back (_tend_wind_ups).
func _free_give_up_wind_up(player: Player, intent: Vector2) -> void:
	_free_drop_order(player, intent)
	if player.wind_up.is_empty() or intent.length() < WIND_UP_LEAVE_INTENT:
		return
	var target: Variant = player.wind_up.get("target")
	var way := Vector2(player.wind_up["direction"])
	if is_instance_valid(target):
		way = body_centre(target) - body_centre(player)
	if way.length() > 0.001 and intent.normalized().dot(way.normalized()) > cos(deg_to_rad(WIND_UP_KEEP_ANGLE)):
		return
	player.free_halt_until = tick
	if player.wind_up.get("lead", false):
		player.wind_up["walked"] = true
		return
	cancel_wind_up(player)


## Jeff's lost clicks: a move away from [param player]'s ordered target (an
## [param intent] of at least WIND_UP_LEAVE_INTENT not within
## WIND_UP_KEEP_ANGLE of the way to it) drops the order, so a blow clicked
## before the click away never fires after it and pins the body again.
func _free_drop_order(player: Player, intent: Vector2) -> void:
	if player.action_order == GridEntity.Order.NONE or intent.length() < WIND_UP_LEAVE_INTENT:
		return
	var target: Variant = player.action_target
	if player.action_order != GridEntity.Order.SWING and is_instance_valid(target):
		var way := body_centre(target as GridEntity) - body_centre(player)
		if way.length() > 0.001 and intent.normalized().dot(way.normalized()) > cos(deg_to_rad(WIND_UP_KEEP_ANGLE)):
			return
	player._clear_action()


## [param command] is done with, whether applied or dropped (688 amended):
## its seq acknowledged, so the client replays it no more.
func _free_acked(player: Player, command: Dictionary) -> void:
	var seq := int(command.get("seq", -1))
	# The newer by the count's wrapping order (689 amended (14)): a count gone on past 65535 is newer than one before it.
	if seq >= 0 and (player.free_acked < 0 or FreeNet.seq_after(seq, player.free_acked)):
		player.free_acked = seq
	player.free_used = 0.0


## Every command waiting on [param player]'s free body dropped, each
## acknowledged (688 amended: a halt, a spawn).
func free_drop(player: Player) -> void:
	for command: Dictionary in player.free_inputs:
		_free_acked(player, command)
	player.free_inputs.clear()
	player.free_used = 0.0


## [param entity]'s free body stops where it is and takes no intent before
## [param until_tick] (688; combat's attacks and wind-ups, stand_firm): its
## velocity and its waiting commands are dropped.
func halt(entity: GridEntity, until_tick: int) -> void:
	entity.free_halt_until = maxi(entity.free_halt_until, until_tick)
	entity.free_way = Vector2.ZERO
	if entity is Player:
		free_drop(entity as Player)


## Whether [param entity]'s free body ignores its intent now (688): halted,
## a bow drawn (it stands firm, 583 amended), stunned, lying or downed, or
## a push's slide being shown (688 amended (2)).
func free_held(entity: GridEntity) -> bool:
	return tick < entity.free_halt_until or entity.raised == "draw" or is_stunned(entity) \
			or is_down(entity) or is_downed(entity) or not entity.free_kick_path.is_empty()


## A free body's turn (688, from Player._sim_tick): a tick's more real time
## banked, its commands applied in order while the bank lasts, each moving
## the body (_free_glide, its effects on); a held body's command spends its
## time standing. Each command used up is acknowledged (free_acked), and
## free_used is what the head one has had. A body that moved has stepped
## (last_step_tick: a spear braced only standing still) and carries its
## velocity as a step's momentum (step_velocity, step_until).
func tend_free_body(player: Player) -> void:
	if not Net.is_authority() or not player.spawned:
		return
	player.free_bank = minf(player.free_bank + 1.0, FREE_BANK_TICKS)
	if not player.free_kick_path.is_empty():
		# A push's slide being shown (688 amended (2), _tend_free_kicks): what
		# it sends meanwhile is dropped, acknowledged, as a halt's is.
		free_drop(player)
		return
	var was := player.free_pos
	var way := Vector2.ZERO
	var pressing := Vector2.ZERO
	while not player.free_inputs.is_empty() and player.free_bank > 0.001:
		var command: Dictionary = player.free_inputs[0]
		var ticks := minf(float(command["ticks"]), player.free_bank)
		way = _free_glide(player, player.free_pos, command["intent"], ticks, true)[1]
		if not free_held(player):
			pressing = command["intent"]
		player.free_bank -= ticks
		command["ticks"] = float(command["ticks"]) - ticks
		command["used"] = float(command["used"]) + ticks
		player.free_used = float(command["used"])
		if float(command["ticks"]) <= 0.001:
			_free_acked(player, player.free_inputs.pop_front())
	player.free_way = way
	_free_pressed(player, pressing)
	if player.free_pos.distance_to(was) > 0.01:
		player.last_step_tick = tick
		player.step_velocity = way
		player.step_until = tick + 1.0


## [param player]'s free body pressing [param intent] (this tick's, ZERO for
## none) into the edges of its cell (688 amended (4); Jeff: the barrow's
## hidden niche no longer opened): each straight way the intent leans at
## least FREE_PRESS_LEAN into, whose edge the body cannot cross and its
## circle is against, counted a tick at a time; at FREE_PRESS_TICKS it is a
## step refused there (_step_refused: the niche pressed, the map's edge
## walked off), and counts again from none, as a grid walk's refused steps
## come again while it is held. Brushing past along a wall leans too little
## into it to press.
func _free_pressed(player: Player, intent: Vector2) -> void:
	if player.free_press_tile != player.tile:
		player.free_press.clear()
		player.free_press_tile = player.tile
	for axis: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var against := intent.dot(Vector2(axis)) >= FREE_PRESS_LEAN \
				and (player.free_pos - Vector2(player.tile)).dot(Vector2(axis)) >= 0.5 - FREE_RADIUS - 0.01 \
				and _terrain_blocks_step(player.tile, axis)
		if not against:
			player.free_press.erase(axis)
			continue
		player.free_press[axis] = int(player.free_press.get(axis, 0)) + 1
		if int(player.free_press[axis]) >= FREE_PRESS_TICKS:
			player.free_press.erase(axis)
			_step_refused(player, axis)


## Where [param entity]'s free body would go from [param from] by
## [param intent] for [param ticks] (688 amended), touching nothing: no
## door opened, no crate shifted, no cell held, nothing told, whoever asks
## (a client's or a host's replay of its own commands, ui's 689). Its cell
## is [param held] (the cell it holds at [param from]; its tile if not
## given): a replay of several commands passes each the last one's, as the
## server's body holds its cell from one to the next (688 amended (3)).
## [centre, velocity in cells a tick, the cell it would hold].
func free_glide(entity: GridEntity, from: Vector2, intent: Vector2, ticks: float, held := NO_CELL) -> Array:
	return _free_glide(entity, from, intent, ticks, false, held)


## A free body's move (688): at its walk's speed (1 / step_ticks the way it
## mostly goes, from its cell: load, winded, the speed buff and the ground
## count, and a diagonal costs what a straight does), a substep at a time,
## each pushed out of what is solid (_free_resolve). A substep kept under a
## quarter of its move (head on into a corner) is tried along the way the
## intent mostly points alone, then the other (688 amended: it slides off
## rather than stall; x first on a tie). With [param effects] (the server's
## own turn) it also faces its way, writes its free_pos, opens and shifts
## what it presses and holds the cell its centre is in (_free_claim), a
## substep at a time. [centre, velocity, cell held].
func _free_glide(entity: GridEntity, from: Vector2, intent: Vector2, ticks: float, effects: bool, held := NO_CELL) -> Array:
	if held == NO_CELL or effects:
		held = entity.tile
	if free_held(entity) or intent.length() < 0.001 or ticks <= 0.0:
		return [from, Vector2.ZERO, held]
	var axis := _free_axis(intent)
	if effects:
		var facing := Vector2i(signi(roundi(intent.x * 1.3)), signi(roundi(intent.y * 1.3)))
		entity._world_set_facing(facing if facing != Vector2i.ZERO else axis)
	var p := from
	# The speed is read from the cell held, a substep at a time (688 amended
	# (3)), so a command split across the server's bank goes as its client's
	# replay of it whole does, however many cells it crosses.
	var speed := 1.0
	var velocity := Vector2.ZERO
	var left := ticks
	var guard := 0
	while left > 0.0001 and guard < 128:
		speed = 1.0 / maxf(step_ticks(entity, axis, held), 0.001)
		velocity = intent * speed
		var dt := minf(left, FREE_SUBSTEP / velocity.length())
		var move := velocity * dt
		# Cut short where the cell held would change, so the speed changes
		# there and not at whichever substep's end follows, which a split
		# command's substeps would place elsewhere.
		var cut := _free_cell_exit(p - Vector2(held), move)
		if cut < 1.0:
			dt *= cut
			move *= cut
		var to := _free_resolve(entity, p + move, intent, effects)
		if to.distance_to(p) < 0.25 * move.length():
			var other := Vector2i(axis.y, axis.x).abs()
			for along: Vector2 in [Vector2(axis).abs(), Vector2(other)]:
				var part := move * along
				if part.length() < 0.0001:
					continue
				var tried := _free_resolve(entity, p + part, intent, effects)
				if tried.distance_to(p) > to.distance_to(p) + 0.0001:
					to = tried
				if to.distance_to(p) >= 0.25 * move.length():
					break
		p = to
		if effects:
			entity.free_pos = p
			_free_claim(entity, 1.0 / speed)
			held = entity.tile
		else:
			held = _free_cell_from(held, p)
		left -= dt
		guard += 1
	return [p, velocity, held]


## The part of [param move] from [param off] (from the held cell's centre)
## at which the centre just passes FREE_HYSTERESIS beyond that cell's edge
## (688 amended (3)), 1 if it does not; never so little it barely moves.
static func _free_cell_exit(off: Vector2, move: Vector2) -> float:
	var limit := 0.5 + FREE_HYSTERESIS + 0.0005
	var cut := 1.0
	for i in 2:
		if absf(move[i]) < 0.000001:
			continue
		var t := (signf(move[i]) * limit - off[i]) / move[i]
		if t > 0.0 and t < cut:
			cut = t
	return cut if cut * move.length() > 0.0005 else 1.0


## The straight way [param intent] mostly points (688), x on a tie.
static func _free_axis(intent: Vector2) -> Vector2i:
	if absf(intent.x) >= absf(intent.y):
		return Vector2i(signi(roundi(signf(intent.x))), 0)
	return Vector2i(0, signi(roundi(signf(intent.y))))


## The cell [param entity]'s free body would hold with its centre at
## [param at] (688 amended), touching nothing: its tile, until the centre is
## FREE_HYSTERESIS past that cell's edge on either axis, then the cell the
## centre is in. Others there are _free_claim's to wait on.
func free_cell(entity: GridEntity, at: Vector2) -> Vector2i:
	return _free_cell_from(entity.tile, at)


## free_cell's rule from [param held], whatever is held.
static func _free_cell_from(held: Vector2i, at: Vector2) -> Vector2i:
	var off := at - Vector2(held)
	if absf(off.x) <= 0.5 + FREE_HYSTERESIS and absf(off.y) <= 0.5 + FREE_HYSTERESIS:
		return held
	return Vector2i(roundi(at.x), roundi(at.y))


## [param at] for [param entity]'s free body, pushed out of what is solid
## to it (688): the edges a step from the side its centre is on could not
## cross (_terrain_blocks_step: a wall, a closed door, a step up, the edge
## of the walkable), and the cells others hold (a monster, another player,
## a crate; never its own companion, whom it passes through). With
## [param effects], pressing [param intent] into a closed door it may open
## opens it; into a crate it shifts it a cell, at its walk's pace. A circle
## of FREE_RADIUS slides along what it meets and never cuts a corner.
## Without [param pass_own] (a push's slide, 688 amended (2)) its own
## companion is met as anyone is.
func _free_resolve(entity: GridEntity, at: Vector2, intent: Vector2, effects := true, pass_own := true) -> Vector2:
	var p := at
	for _pass in 3:
		var c := Vector2i(roundi(p.x), roundi(p.y))
		var moved := false
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var cell: Vector2i = c + Vector2i(dx, dy)
				for direction: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
					var out := _free_off_edge(entity, p, cell, direction, intent, effects)
					if out != p:
						p = out
						moved = true
				var square := _free_off_cell(entity, p, cell, intent, effects, pass_own)
				if square != p:
					p = square
					moved = true
		if not moved:
			break
	return p


## [param p] pushed off the edge between [param cell] and the cell
## [param direction] (east or south) of it, if that edge is solid from the
## side [param p] is on and the circle reaches it (688). A closed door
## pressed into opens only with [param effects].
func _free_off_edge(entity: GridEntity, p: Vector2, cell: Vector2i, direction: Vector2i, intent: Vector2, effects := true) -> Vector2:
	var across := direction.x  # 1: the edge is vertical, at x = cell.x + 0.5.
	var line := (cell.x if across == 1 else cell.y) + 0.5
	var along := p.y if across == 1 else p.x
	var middle := float(cell.y if across == 1 else cell.x)
	var offset := (p.x if across == 1 else p.y) - line
	var nearest := clampf(along, middle - 0.5, middle + 0.5)
	var gap := Vector2(offset, along - nearest) if across == 1 else Vector2(along - nearest, offset)
	if gap.length() >= FREE_RADIUS:
		return p
	var side := cell if offset < 0.0 else cell + direction
	var way := direction if offset < 0.0 else -direction
	if not _terrain_blocks_step(side, way):
		return p
	var door := _closed_door_across(side, way) if effects else null
	if door != null and intent.dot(Vector2(way)) > 0.0 and may_open(entity, door):
		_set_door(door, true, entity)
		if not _terrain_blocks_step(side, way):
			return p
	if gap.length() < 0.00001:
		return p - Vector2(way) * FREE_RADIUS
	return p + gap.normalized() * (FREE_RADIUS - gap.length())


## [param p] pushed out of [param cell], if another holds it that
## [param entity]'s free body may not pass (688): its own companion it
## passes through. With [param effects], pressing [param intent] into a
## pushable one beside its own cell shifts it a cell when its walk allows,
## and one on a link's cell is bumped as a refused step was.
## Whether [param other] is [param entity]'s own companion, on any peer
## (689): her keeper is the server's alone; a client knows her by her
## keeper's peer, so its replay passes through her as the server does.
static func _own_companion_of(other: GridEntity, entity: GridEntity) -> bool:
	if not other is Companion:
		return false
	var her := other as Companion
	return her.keeper == entity or her.keeper_peer != 0 and her.keeper_peer == entity.owner_peer


func _free_off_cell(entity: GridEntity, p: Vector2, cell: Vector2i, intent: Vector2, effects := true, pass_own := true) -> Vector2:
	if cell == entity.tile:
		return p
	var other: GridEntity = _occupancy.get(cell)
	if other == null or other == entity or pass_own and _own_companion_of(other, entity):
		return p
	var low := Vector2(cell) - Vector2(0.5, 0.5)
	var nearest := p.clamp(low, low + Vector2.ONE)
	var gap := p - nearest
	# 699 amended: a foe's cell is stood off farther, so two in a fight are
	# at least 1.0 apart centre to centre, never chest to chest. A push's
	# slide (not pass_own) meets it body to body, as ever.
	var keep := FOE_GAP if pass_own and _keeps_apart(entity, other) else FREE_RADIUS
	if gap.length() >= keep:
		return p
	# 688 amended (14): a charge moves only bodies in its told cells. A rushing body's cell does
	# not push a walking body whose centre is outside it (an edge brush); the cell a rush ends on
	# is stood off from then, once. Server only: a client's replay, which knows no rush, stands
	# off it as before, and is corrected back by at most FOE_GAP, under BLEND_MAX.
	if pass_own and gap.length() > 0.00001 and rushing(other):
		return p
	var axis := _free_axis(intent)
	if effects and entity is Player and is_link_cell(cell) and tick - (entity as Player).free_bumped_tick >= FREE_BUMP_TICKS:
		(entity as Player).free_bumped_tick = tick
		link_bumped.emit(entity, cell)  # A body on a link's cell never shuts the way (571).
	if effects and other.pushable and cell == entity.tile + axis and tick >= entity.next_move_tick:
		var duration := step_ticks(entity, axis)
		if _shift(entity, other, axis, entity.mass, duration, float(tick)):
			entity.next_move_tick = tick + duration
			return p
	if gap.length() > 0.00001:
		return p + gap.normalized() * (keep - gap.length())
	# Its centre inside the cell (it took the cell under the body): out by
	# the nearest face.
	var into := p - Vector2(cell)
	if absf(into.x) >= absf(into.y):
		return Vector2(cell.x + signf(into.x) * (0.5 + keep), p.y)
	return Vector2(p.x, cell.y + signf(into.y) * (0.5 + keep))


## Whether [param entity] keeps FOE_GAP off [param other]'s cell (699
## amended): a player's or a companion's free body and a monster it may
## strike (an animal too), so a fight stands at blade's length.
func _keeps_apart(entity: GridEntity, other: GridEntity) -> bool:
	return (entity is Player or entity is Companion) and other is Monster and can_target(entity, other)


## [param entity]'s free body holds the cell its centre is in (free_cell),
## as a step there would (688): the cell claimed (_relocate: entity_moved,
## interest, links), slid for the views over [param duration], and the
## step's grass, grace, noise and clank (_stepped_off). Its own companion's
## cell it waits on, bumping her (entity_bumped, every FREE_BUMP_TICKS) so
## she yields.
func _free_claim(entity: GridEntity, duration: float) -> void:
	var held := entity.tile
	var cell := free_cell(entity, entity.free_pos)
	if cell == held or not is_walkable(cell):
		return
	var other: GridEntity = _occupancy.get(cell)
	if other != null and other != entity:
		if other is Companion and entity is Player and tick - (entity as Player).free_bumped_tick >= FREE_BUMP_TICKS:
			(entity as Player).free_bumped_tick = tick
			entity_bumped.emit(entity, other, (cell - held).clamp(Vector2i(-1, -1), Vector2i(1, 1)))
		return
	entity._free_claiming = true
	_relocate(entity, cell)
	entity._free_claiming = false
	entity._world_slide_from(held, float(tick), duration)
	_stepped_off(entity, held, duration)


## Tests only (push_test, 688 amended (11)): a slide shoved forward or across out of an
## overlap is read as stopped, as before the mend, so the push's chain end for a body met
## again is tested on the shape that found it.
var _test_overlap_stops := false


## A free body's slide from a push (688 amended (2)), decided at once as
## _push's cells are: [param body]'s centre traced from its free_pos along
## [param way] at speed [param u], a substep at a time through the free
## collision (_free_resolve, its own companion met as anyone), each cell
## crossed costing its ground_drag a cell's length, as far as
## u x slide_per_speed cells (at most max_travel). The cells its centre
## comes to hold are taken on the way (_free_cell_from). Met head on (within
## FREE_GLANCE_COS of the wall's normal), a wall, a closed door or a step up
## stops it; at a slant it goes on along it, its speed into it lost (the
## glance, which hurts). A body met stops it (_push hands the speed on);
## water at the edge stops it unhurt; a drop it goes off and falls; fire
## stops a creature in it. {path (the centres, from its free_pos), cells,
## speed (left at the end), stopped, collided, stopped_by, blocker, door,
## fall, teeter (the axis of a rim it stopped on teetering, decision 783;
## ZERO for none), glance (the most speed it lost into a wall it slid
## along), way (the way it was going at the end)}.
func _free_slide(body: GridEntity, way: Vector2, u: float) -> Dictionary:
	var dir := way.normalized()
	var out := {"path": PackedVector2Array([body.free_pos]), "cells": 0, "speed": 0.0, "stopped": false,
		"collided": false, "stopped_by": "nothing (force spent)", "blocker": null, "door": null, "fall": 0,
		"teeter": Vector2i.ZERO, "glance": 0.0, "way": dir}
	var speed := u
	var p := body.free_pos
	var travelled := 0.0
	var guard := 0
	while speed > 0.0001 and travelled < max_travel - 0.0001 and guard < 256:
		guard += 1
		var held := body.tile
		var drag := ground_drag(held, _free_axis(dir))
		var move := dir * minf(minf(FREE_SUBSTEP, speed * slide_per_speed / drag), max_travel - travelled)
		move *= _free_cell_exit(p - Vector2(held), move)
		var want := p + move
		var to := _free_resolve(body, want, dir, false, false)
		var gone := to.distance_to(p)
		travelled += gone
		speed = maxf(speed - gone * drag / slide_per_speed, 0.0)
		p = to
		out["path"].append(p)
		var cell := _free_cell_from(body.tile, p)
		if cell != body.tile and is_walkable(cell) and not _occupancy.has(cell):
			body._free_claiming = true
			_relocate(body, cell)
			body._free_claiming = false
			out["cells"] += 1
			if is_burning(cell) and body.is_creature():
				out["stopped"] = true
				out["stopped_by"] = "fire"
				break
		if to.distance_to(want) < 0.001:
			continue
		# Something stopped it: what lies the way it was pressed.
		var into := (want - to).normalized()
		if dir.dot(into) <= 0.0 and not _test_overlap_stops:
			# Put forward or across its way, not held back (688 amended (11)): shoved out of an
			# overlap, its own companion's cell, which it walks through (_free_resolve's pass_own),
			# met as solid by a slide. Nothing stopped it, so it goes on from there; read as a
			# stop, she was named its blocker behind it and the push bounced between them.
			continue
		var met := _free_met(body, to, into)
		if met != null:
			out["stopped"] = true
			out["collided"] = true
			out["blocker"] = met
			out["stopped_by"] = met.name
			break
		held = body.tile
		var axis := _free_axis(into)
		var next := held + axis
		if is_water(next) and not edge_blocks(held, axis):
			out["stopped"] = true
			out["stopped_by"] = "water"
			break
		var drop := height_step(held, axis) if is_walkable(next) else 0
		if drop > 0 and not edge_blocks(held, axis) and not _occupancy.has(next) \
				and body.is_creature() and body.teeter == Vector2i.ZERO and speed < teeter_speed:
			# Too little speed left to go over (decision 783): on the rim.
			out["teeter"] = axis
			out["stopped"] = true
			out["stopped_by"] = "the rim (teetering)"
			break
		if drop > 0 and not edge_blocks(held, axis) and not _occupancy.has(next):
			# Off a ledge: it falls, and the fall is what hurts.
			body._free_claiming = true
			_relocate(body, next)
			body._free_claiming = false
			out["path"].append(Vector2(next))
			out["cells"] += 1
			out["fall"] = drop
			out["stopped"] = true
			out["stopped_by"] = "a fall of %d" % drop
			break
		var door := _closed_door_across(held, axis)
		var cosine := dir.dot(into)
		var along := dir - into * cosine
		if cosine >= FREE_GLANCE_COS or along.length() < 0.001:
			out["stopped"] = true
			out["collided"] = true
			out["door"] = door
			out["stopped_by"] = "a ledge" if drop < 0 else "wall" if door == null else door.name
			break
		out["glance"] = maxf(out["glance"], speed * cosine)
		speed *= along.length()
		dir = along.normalized()
	out["speed"] = speed if out["stopped"] else 0.0
	out["way"] = dir
	return out


## The body whose cell [param body]'s free circle at [param p] touches the
## way [param into] points (688 amended (2)), its own companion too; null
## for none.
func _free_met(body: GridEntity, p: Vector2, into: Vector2) -> GridEntity:
	var c := Vector2i(roundi(p.x), roundi(p.y))
	var best: GridEntity = null
	var best_dot := 0.0
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var cell: Vector2i = c + Vector2i(dx, dy)
			var other: GridEntity = _occupancy.get(cell)
			if other == null or other == body or cell == body.tile:
				continue
			var low := Vector2(cell) - Vector2(0.5, 0.5)
			if p.distance_to(p.clamp(low, low + Vector2.ONE)) > FREE_RADIUS + 0.01:
				continue
			var ahead := (Vector2(cell) - p).normalized().dot(into)
			if ahead > best_dot:
				best_dot = ahead
				best = other
	return best


## Each pushed free body's slide in this zone shown a tick further (688
## amended (2)), before anyone acts, whether it may act or not (a stunned
## body skips its turn): what it sent meanwhile dropped and acknowledged,
## its state packed for its client.
func _tend_free_kicks() -> void:
	for body: GridEntity in _free_kicked.keys():
		if not _alive(body) or body.free_kick_path.is_empty():
			_free_kicked.erase(body)
			continue
		if body.zone != zone.name:
			continue  # Its own zone's clock shows it (604 amended's lesson).
		var player := body as Player
		free_drop(player)
		_free_kick_show(player)
		player.pack_free()


## The slide decided for [param player]'s free body (688 amended (2)) shown
## a tick further: its centre along the path, slowing to a stop over
## free_kick_ticks; done, the path cleared.
func _free_kick_show(player: Player) -> void:
	var path := player.free_kick_path
	var t := clampf(float(tick - player.free_kick_at) / maxf(player.free_kick_ticks, 1), 0.0, 1.0)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i].distance_to(path[i - 1])
	var left := length * (1.0 - (1.0 - t) * (1.0 - t))
	var at := path[path.size() - 1]
	for i in range(1, path.size()):
		var piece := path[i].distance_to(path[i - 1])
		if left <= piece:
			at = path[i - 1].lerp(path[i], left / piece if piece > 0.0 else 1.0)
			break
		left -= piece
	player.free_way = at - player.free_pos
	player.free_pos = at
	if t >= 1.0:
		player.free_kick_path = PackedVector2Array()
		player.free_way = Vector2.ZERO


func _relocate(entity: GridEntity, to: Vector2i) -> void:
	var from: Vector2i = entity.tile
	if _occupancy.get(from) == entity:
		_occupancy.erase(from)
	_occupancy[to] = entity
	entity._world_set_tile(to)
	entity._world_note_moved(tick)
	entity_moved.emit(entity, from, to)


# --- Queries (safe anywhere) --------------------------------------------------

func is_walkable(at: Vector2i) -> bool:
	return _floor.has(at)


## Every walkable cell of the zone's terrain, in no set order (a copy).
func floor_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_floor.keys())
	return out


## A cell's height in whole levels (0..6 from height.png; relief.png's
## elevation rounded to levels, decision 525).
func height_at(at: Vector2i) -> int:
	return _height.get(at, 0)


## A cell's elevation in metres (decision 525), 0 off the map.
func elevation_at(at: Vector2i) -> float:
	return Relief.at(_relief, _relief_size, at)


## Whether this zone's level gave its ground in relief.png (decision 525).
func has_relief() -> bool:
	return _relief_given


## The terrain's elevation field (Level's "relief"), or one derived from
## its whole levels for a terrain that has none (Terrain.parse's, a test's).
func _load_relief(terrain: Dictionary) -> void:
	_relief_given = bool(terrain.get("relief_given", false))
	if terrain.has("relief"):
		# As walked: the bridges' decks over the water (505 amended).
		_relief = Level.walk_relief(terrain)
		_relief_size = terrain["relief_size"]
		return
	var high := Vector2i.ZERO
	for cell: Vector2i in _floor:
		high = high.max(cell + Vector2i.ONE)
	for cell: Vector2i in _height:
		high = high.max(cell + Vector2i.ONE)
	_relief_size = high
	_relief = Relief.derived(_height, high)


## The way the stair on [param at] climbs, or ZERO for none.
func stair_at(at: Vector2i) -> Vector2i:
	return _stairs.get(at, Vector2i.ZERO)


func is_water(at: Vector2i) -> bool:
	return _water.has(at)


## The cover of [param at] (decision 508), 0..1: how well it hides who
## stands in it from a look at a distance (Senses decides what it does).
## TALL_GRASS_COVER on standing tall grass, 0 trampled, open or off the map.
## A lookup: no allocation.
func cover_at(at: Vector2i) -> float:
	if not _cover_rect.has_point(at):
		return 0.0
	var cover := _cover[(at.y - _cover_rect.position.y) * _cover_rect.size.x + at.x - _cover_rect.position.x]
	return 0.0 if cover > 0.0 and _trampled_here.has(at) else cover


## Whether [param at] is tall grass, standing or trampled (decision 508).
func is_tall_grass(at: Vector2i) -> bool:
	return _cover_rect.has_point(at) and _cover[(at.y - _cover_rect.position.y) * _cover_rect.size.x + at.x - _cover_rect.position.x] > 0.0


## Whether [param at] is tall grass trampled flat now.
func is_trampled(at: Vector2i) -> bool:
	return _trampled_here.has(at)


## The cover array over the bounds of the terrain's tall grass.
func _load_cover(terrain: Dictionary) -> void:
	_cover = PackedFloat32Array()
	_cover_rect = Rect2i()
	var grass: Array = terrain.get("tall_grass", [])
	if grass.is_empty():
		return
	_cover_rect = Rect2i(grass[0], Vector2i.ONE)
	for cell: Vector2i in grass:
		_cover_rect = _cover_rect.expand(cell)
	_cover_rect.size += Vector2i.ONE
	_cover.resize(_cover_rect.size.x * _cover_rect.size.y)
	for cell: Vector2i in grass:
		_cover[(cell.y - _cover_rect.position.y) * _cover_rect.size.x + cell.x - _cover_rect.position.x] = TALL_GRASS_COVER
	_trampled_here = _trampled_of(fields.level)


## [param level]'s trampled cells, made if it has none (the dictionary
## itself: _trampled_here is the same one).
func _trampled_of(level: String) -> Dictionary:
	if not trampled.has(level):
		trampled[level] = {}
	return trampled[level]


## [param entity] stepped off [param at]: standing tall grass left by a
## body of TRAMPLE_MASS or more is flattened for TRAMPLE_DAYS, a trail
## behind it, while the cell it stands in keeps hiding it (508 amended).
func _trample(entity: GridEntity, at: Vector2i) -> void:
	if entity.mass < TRAMPLE_MASS or not is_tall_grass(at):
		return
	var flat := not _trampled_here.has(at)
	_trampled_here[at] = steps + int(TRAMPLE_DAYS * DayNight.day_steps)
	if flat and Net.is_authority():
		grass_changed.emit(fields.level, PackedInt32Array([at.x, at.y]), PackedInt32Array())


## The world tick's: trampled grass whose time has come stands again, in
## every level.
func _regrow() -> void:
	for level: String in trampled:
		var cells: Dictionary = trampled[level]
		var stood := PackedInt32Array()
		for cell: Vector2i in cells.keys():
			if int(cells[cell]) <= steps:
				cells.erase(cell)
				stood.append_array([cell.x, cell.y])
		if not stood.is_empty():
			grass_changed.emit(level, PackedInt32Array(), stood)


## Blood on [param cell] of the level World is in (decision 764; outdoors
## only): it fades BLOOD_DAYS on; marked again, its time starts over.
func mark_blood(cell: Vector2i) -> void:
	if not fields.outdoor:
		return
	if not blood.has(fields.level):
		blood[fields.level] = {}
	var until := steps + int(BLOOD_DAYS * maxi(DayNight.day_steps, 1))
	blood[fields.level][cell] = until
	blood_changed.emit(fields.level, PackedInt32Array([cell.x, cell.y, _blood_left(until)]), PackedInt32Array())


## The whole seconds before a mark fading at step [param until] goes.
func _blood_left(until: int) -> int:
	return maxi(0, ceili(float(until - steps) / TICK_RATE))


## The world tick's: blood whose time has come is gone, in every level.
func _fade_blood() -> void:
	for level: String in blood:
		var cells: Dictionary = blood[level]
		var gone := PackedInt32Array()
		for cell: Vector2i in cells.keys():
			if int(cells[cell]) <= steps:
				cells.erase(cell)
				gone.append_array([cell.x, cell.y])
		if not gone.is_empty():
			blood_changed.emit(level, PackedInt32Array(), gone)


## [param level]'s blood, [x, y, seconds left, ...] (the "blood" message).
func blood_cells(level: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	var cells: Dictionary = blood.get(level, {})
	for cell: Vector2i in cells:
		if int(cells[cell]) > steps:
			out.append_array([cell.x, cell.y, _blood_left(int(cells[cell]))])
	return out


## The snapshot's: level -> [x, y, the step it fades, ...].
func blood_to_dict() -> Dictionary:
	var out := {}
	for level: String in blood:
		var flat: Array = []
		for cell: Vector2i in blood[level]:
			flat.append_array([cell.x, cell.y, int(blood[level][cell])])
		if not flat.is_empty():
			out[level] = flat
	return out


func blood_from_dict(data: Dictionary) -> void:
	blood.clear()
	for level: Variant in data:
		var flat: Variant = data[level]
		if not flat is Array:
			continue
		var cells := {}
		for i in range(0, (flat as Array).size() - 2, 3):
			cells[Vector2i(int(flat[i]), int(flat[i + 1]))] = int(flat[i + 2])
		blood[str(level)] = cells


## A print on [param cell] of the level World is in (decision 780; outdoors
## only), [param facing] 0..7 clockwise from north (the way it walked): it
## fades TRACK_DAYS on. Past TRACKS_MOST in the level, the oldest goes.
func mark_track(cell: Vector2i, facing: int) -> void:
	if not fields.outdoor:
		return
	if not tracks.has(fields.level):
		tracks[fields.level] = {}
	var cells: Dictionary = tracks[fields.level]
	var gone := PackedInt32Array()
	cells.erase(cell)
	while cells.size() >= TRACKS_MOST:
		var oldest: Vector2i = cells.keys()[0]  # Kept in the order marked.
		cells.erase(oldest)
		gone.append_array([oldest.x, oldest.y])
	var until := steps + int(TRACK_DAYS * maxi(DayNight.day_steps, 1))
	cells[cell] = [until, posmod(facing, 8)]
	tracks_changed.emit(fields.level, PackedInt32Array([cell.x, cell.y, _blood_left(until), posmod(facing, 8)]), gone, false)


## The facing 0..7 (clockwise from north, north up the map) of a step by
## [param delta].
static func track_facing(delta: Vector2i) -> int:
	var d := Vector2i(signi(delta.x), signi(delta.y))
	return [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)].find(d)


func _fade_tracks() -> void:
	for level: String in tracks:
		var cells: Dictionary = tracks[level]
		var gone := PackedInt32Array()
		for cell: Vector2i in cells.keys():
			if int(cells[cell][0]) <= steps:
				cells.erase(cell)
				gone.append_array([cell.x, cell.y])
		if not gone.is_empty():
			tracks_changed.emit(level, PackedInt32Array(), gone, false)


## [param level]'s tracks, [x, y, seconds left, facing, ...] (the "tracks"
## message).
func track_cells(level: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	var cells: Dictionary = tracks.get(level, {})
	for cell: Vector2i in cells:
		if int(cells[cell][0]) > steps:
			out.append_array([cell.x, cell.y, _blood_left(int(cells[cell][0])), int(cells[cell][1])])
	return out


## The snapshot's: level -> [x, y, the step it fades, facing, ...].
func tracks_to_dict() -> Dictionary:
	var out := {}
	for level: String in tracks:
		var flat: Array = []
		for cell: Vector2i in tracks[level]:
			flat.append_array([cell.x, cell.y, int(tracks[level][cell][0]), int(tracks[level][cell][1])])
		if not flat.is_empty():
			out[level] = flat
	return out


func tracks_from_dict(data: Dictionary) -> void:
	tracks.clear()
	for level: Variant in data:
		var flat: Variant = data[level]
		if not flat is Array:
			continue
		var cells := {}
		for i in range(0, (flat as Array).size() - 3, 4):
			cells[Vector2i(int(flat[i]), int(flat[i + 1]))] = [int(flat[i + 2]), posmod(int(flat[i + 3]), 8)]
		tracks[str(level)] = cells


## [param level]'s trampled cells, flat [x, y, ...] (the "grass" message).
func trampled_cells(level: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for cell: Vector2i in trampled.get(level, {}):
		out.append_array([cell.x, cell.y])
	return out


## The snapshot's: level -> [x, y, the step it stands again, ...].
func trampled_to_dict() -> Dictionary:
	var out := {}
	for level: String in trampled:
		var flat: Array = []
		for cell: Vector2i in trampled[level]:
			flat.append_array([cell.x, cell.y, int(trampled[level][cell])])
		if not flat.is_empty():
			out[level] = flat
	return out


func trampled_from_dict(data: Dictionary) -> void:
	for level: String in trampled:
		trampled[level].clear()
	for level: Variant in data:
		var flat: Variant = data[level]
		if not flat is Array:
			continue
		var cells := _trampled_of(str(level))
		for i in range(0, (flat as Array).size() - 2, 3):
			cells[Vector2i(int(flat[i]), int(flat[i + 1]))] = int(flat[i + 2])
	_trampled_here = _trampled_of(fields.level)


## A client's: the "grass" message for [param level] ({level, full: its
## whole trampled set in flat, or flat newly trampled and stood standing
## again}); grass_changed for the view.
func grass_told(level: String, data: Dictionary) -> void:
	var cells := _trampled_of(level)
	var flat: Variant = data.get("flat", PackedInt32Array())
	var stood: Variant = data.get("stood", PackedInt32Array())
	if bool(data.get("full", false)):
		cells.clear()
	for i in range(0, (flat as PackedInt32Array).size() - 1 if flat is PackedInt32Array else 0, 2):
		cells[Vector2i(flat[i], flat[i + 1])] = 0
	for i in range(0, (stood as PackedInt32Array).size() - 1 if stood is PackedInt32Array else 0, 2):
		cells.erase(Vector2i(stood[i], stood[i + 1]))
	grass_changed.emit(level, flat if flat is PackedInt32Array and not bool(data.get("full", false)) else PackedInt32Array(),
		stood if stood is PackedInt32Array else PackedInt32Array())


## Whether [param at] is a ford (decision 505): floor, walked into at
## FORD_TICK_SCALE; not water (is_water is deep water only).
func is_ford(at: Vector2i) -> bool:
	return _fords.has(at)


func is_torch(at: Vector2i) -> bool:
	return _torches.has(at)


## How a step from [param from] in [param direction] meets the ground: 0 on
## the level or by a stair (the lower cell's stair climbing that way, one
## level), n > 0 a drop of n levels off a ledge, n < 0 a ledge n levels up.
## A diagonal across any change of height is a ledge (stairs are
## orthogonal), up or down as the destination is.
func height_step(from: Vector2i, direction: Vector2i) -> int:
	return Relief.step(_relief, _relief_size, _stairs, from, direction)


## What is on the edge leaving [param from] in orthogonal [param direction];
## OPEN for a diagonal, which crosses a corner, not an edge.
func edge_kind(from: Vector2i, direction: Vector2i) -> int:
	if direction.x != 0 and direction.y != 0:
		return Terrain.Edge.OPEN
	return _edges.get(Terrain.edge_key(from, direction), Terrain.Edge.OPEN)


## The door node on that edge, or null.
func door_across(from: Vector2i, direction: Vector2i) -> Door:
	if direction.x != 0 and direction.y != 0:
		return null
	return _doors.get(Terrain.edge_key(from, direction))


func _closed_door_across(from: Vector2i, direction: Vector2i) -> Door:
	var door := door_across(from, direction)
	return door if door != null and not door.is_open() else null


## True if the edge leaving [param from] in orthogonal [param direction]
## cannot be crossed: a wall, or a closed door unless the crosser
## [param opens_doors] (creatures do, by walking through). A door edge whose
## node has not arrived yet counts as closed.
func edge_blocks(from: Vector2i, direction: Vector2i, opens_doors := false) -> bool:
	match edge_kind(from, direction):
		Terrain.Edge.WALL:
			return true
		Terrain.Edge.DOOR:
			var door := door_across(from, direction)
			if door != null and door.is_open():
				return false
			return not opens_doors
	return false


## A closed door or a wall: what stops sight, unless the eye of the sight
## being walked is above both cells it stands between (higher cells see
## over lower walls), or the wall is a field's fence (Fields.fences).
func edge_blocks_sight(from: Vector2i, direction: Vector2i) -> bool:
	if _eye >= 0.0 and _eye - maxf(elevation_at(from), elevation_at(from + direction)) > Relief.WALK_RISE:
		return false
	match edge_kind(from, direction):
		Terrain.Edge.WALL:
			return not fields.fences.has(Terrain.edge_key(from, direction))
		Terrain.Edge.DOOR:
			var door := door_across(from, direction)
			return door == null or not door.is_open()
	return false


func is_free(at: Vector2i) -> bool:
	return is_walkable(at) and not _occupancy.has(at)


func is_fire(at: Vector2i) -> bool:
	return _fire.has(at) or int((hearths_lit.get(zone.name, {}) as Dictionary).get(at, -1)) > tick


# --- Hearths (825, "hill cave rest") -------------------------------------------

## A hearth lit or renewed ([param zone_name]'s), and one gone out.
signal hearths_changed(zone_name: String)
## How long a lit hearth burns: about ten minutes, a light again renewing it
## (the coordinator). Rain and fights leave it be.
const HEARTH_BURN_TICKS := 10 * 60 * TICK_RATE
## Each zone's lit hearths, {zone: {cell: the tick it goes out}}. Saved (as
## ticks left), and to clients in the "hearths" message.
var hearths_lit: Dictionary = {}
## Each zone's hearth cells, {zone: {cell: true}}, from its terrain's
## "fire_rings" (Level.fire_rings_of) as the level loads.
var _hearth_cells: Dictionary = {}


## [param by] lights the hearth at [param at], or renews its burn, from on
## it or a cell beside it, at no cost (the woodpile by it is the wood).
## False if there is no hearth there or [param by] is too far.
func light_hearth(by: GridEntity, at: Vector2i) -> bool:
	if not (_hearth_cells.get(zone.name, {}) as Dictionary).has(at):
		return false
	if maxi(absi(by.tile.x - at.x), absi(by.tile.y - at.y)) > 1:
		return false
	var lit: Dictionary = hearths_lit.get(zone.name, {})
	lit[at] = tick + HEARTH_BURN_TICKS
	hearths_lit[zone.name] = lit
	hearths_changed.emit(zone.name)
	return true


## Whether [param at] is a hearth in this zone, lit or cold.
func is_hearth(at: Vector2i) -> bool:
	return (_hearth_cells.get(zone.name, {}) as Dictionary).has(at)


## [param zone_name]'s burning hearths.
func lit_hearths(zone_name: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var lit: Dictionary = hearths_lit.get(zone_name, {})
	for cell: Vector2i in lit:
		if int(lit[cell]) > tick:
			out.append(cell)
	return out


## The hearths whose burn has run out go cold, each zone's change told.
func burn_hearths() -> void:
	for zone_name: String in hearths_lit.keys():
		var lit: Dictionary = hearths_lit[zone_name]
		var out := lit.keys().filter(func(cell: Vector2i) -> bool: return int(lit[cell]) <= tick)
		for cell: Vector2i in out:
			lit.erase(cell)
		if lit.is_empty():
			hearths_lit.erase(zone_name)
		if not out.is_empty():
			hearths_changed.emit(zone_name)


## [param zone_name]'s burning hearths as [x, y, ticks left] (the save, and
## the "hearths" message's "lit").
func hearths_left(zone_name: String) -> Array:
	var out := []
	var lit: Dictionary = hearths_lit.get(zone_name, {})
	for cell: Vector2i in lit:
		if int(lit[cell]) > tick:
			out.append([cell.x, cell.y, int(lit[cell]) - tick])
	return out


## The save's hearths, {zone: [[x, y, ticks left]]}.
func hearths_to_dict() -> Dictionary:
	var out := {}
	for zone_name: String in hearths_lit:
		var left := hearths_left(zone_name)
		if not left.is_empty():
			out[zone_name] = left
	return out


## [param zone_name]'s burning hearths from [x, y, ticks left] rows (a save's
## or the "hearths" message's), as burning from now; the zone's change told.
func set_hearths(zone_name: String, rows: Variant) -> void:
	var lit := {}
	if rows is Array:
		for row: Variant in rows:
			if row is Array and (row as Array).size() == 3:
				lit[Vector2i(int(row[0]), int(row[1]))] = tick + maxi(1, int(row[2]))
	if lit.is_empty():
		hearths_lit.erase(zone_name)
	else:
		hearths_lit[zone_name] = lit
	hearths_changed.emit(zone_name)


## The save's hearths back (hearths_to_dict's).
func hearths_from_dict(data: Variant) -> void:
	hearths_lit.clear()
	if data is Dictionary:
		for zone_name: Variant in data:
			set_hearths(str(zone_name), data[zone_name])


# --- Din: what wildlife keeps away from (decision 740) -------------------------------

## The din source covering [param cell] nearest it, {from, radius, kind}
## ("town", "fire", "fight", "player"), {} for none. A [param predator]
## heeds towns and fires only: it hunts the rest. Without [param players],
## a player's own is not counted (an animal near one flees it by sight).
func din_at(cell: Vector2i, predator := false, players := true) -> Dictionary:
	_din_sources()
	var best := {}
	var best_d := INF
	for each in _din:
		if predator and each["kind"] in ["fight", "player"] or not players and each["kind"] == "player":
			continue
		var d := Vector2(cell - (each["from"] as Vector2i)).length()
		if d <= float(each["radius"]) and d < best_d:
			best = each
			best_d = d
	return best


## The town din source whose radius and [param band] past it cover
## [param cell], nearest it, {} for none (740 amended (2): Herds' homes keep
## home_clear past a town's din).
func town_din_within(cell: Vector2i, band: float) -> Dictionary:
	_din_sources()
	var best := {}
	var best_d := INF
	for each in _din:
		if each["kind"] != "town":
			continue
		var d := Vector2(cell - (each["from"] as Vector2i)).length()
		if d <= float(each["radius"]) + band and d < best_d:
			best = each
			best_d = d
	return best


## A cell out of [param din] (din_at's) away from its source, past its edge,
## walkable, free and in no din; NO_CELL if none near.
func out_of_din(cell: Vector2i, din: Dictionary, predator := false) -> Vector2i:
	var from: Vector2i = din["from"]
	var way := Vector2(cell - from)
	if way.length() < 0.5:
		way = Vector2(1, 0)
	var aim := from + Vector2i((way.normalized() * (float(din["radius"]) + 2.0)).round())
	for reach in 4:
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				if maxi(absi(dx), absi(dy)) != reach:
					continue
				var at := aim + Vector2i(dx, dy)
				if is_walkable(at) and is_free(at) and not is_fire(at) and din_at(at, predator).is_empty():
					return at
	return NO_CELL


## The zone's din sources, made again once a second: each town (a
## stockpile place, out to its standing buildings: _town_reach), each fire
## cell (one source to the cells within 3 of it), each fight heard lately,
## each player.
func _din_sources() -> void:
	if zone == null:
		return
	var made: Array = _din_made.get(zone.name, [])
	if not made.is_empty() and _din_tick > -1000000 and tick >= int(made[0]) and tick - int(made[0]) < TICK_RATE:
		_din = made[1]
		return
	_din_tick = tick
	_din = []
	_din_made[zone.name] = [tick, _din]
	if holdings != null:
		for id in holdings.places_in(zone.name):
			var place := holdings.place(id)
			if str(place.get("kind", "")) != "stockpile":
				continue
			var reach := _town_reach(id, place["cell"])
			var radius := maxf(float(din_rules["town_base"]), reach + float(din_rules["town_margin"])) if reach >= 0.0 else float(din_rules["town_base"])
			_din.append({"from": place["cell"], "radius": radius, "kind": "town"})
	var fires: Array[Vector2i] = []
	for cell: Vector2i in _fire:
		if fires.any(func(f: Vector2i) -> bool: return maxi(absi(f.x - cell.x), absi(f.y - cell.y)) <= 3):
			continue
		fires.append(cell)
		_din.append({"from": cell, "radius": float(din_rules["fire"]), "kind": "fire"})
	var heard := roundi(float(din_rules["fight_seconds"]) * TICK_RATE)
	_fights = _fights.filter(func(f: Array) -> bool: return tick - int(f[2]) <= heard and tick >= int(f[2]))
	for each: Array in _fights:
		if each[0] == zone.name:
			_din.append({"from": each[1], "radius": float(din_rules["fight"]), "kind": "fight"})
	for entity in sought():
		if entity is Player and entity.spawned:
			_din.append({"from": entity.tile, "radius": float(din_rules["player"]), "kind": "player"})


## How far town [param town_id]'s standing buildings in the open zone reach
## from [param from] (740 amended (1); Jeff's "not cluster around the
## town": Umbrage's houses stood to 24 cells while its din was 16): the
## farthest cell of any of its town buildings (Fields.town_buildings, the
## level's and its grown plots) that is not only planned and not gone, by
## Towns (a client's by the "town" message). -1 with none. Made with the
## din, so a building that rises counts from then on.
func _town_reach(town_id: String, from: Vector2i) -> float:
	var told: Dictionary = towns.buildings_of(town_id) if towns != null else towns_seen.get(town_id, {})
	var reach := -1.0
	for building: Dictionary in fields.town_buildings:
		if str(building.get("town_id", "")) != town_id:
			continue
		var state := str(told.get(building.get("use", ""), {}).get("state", Towns.STANDING))
		if state == Towns.PLANNED or state == "gone":
			continue
		var rect: Rect2i = building["rect"]
		for corner: Vector2i in [rect.position, rect.position + Vector2i(rect.size.x - 1, 0),
				rect.position + Vector2i(0, rect.size.y - 1), rect.end - Vector2i.ONE]:
			reach = maxf(reach, Vector2(corner - from).length())
	return reach


## F7's din radii (673's panel; decision 740).
func din_value(path: String) -> Variant:
	var key := path.trim_prefix("din.")
	return float(din_rules[key]) if path.begins_with("din.") and din_rules.has(key) else null


func set_din_value(path: String, value: Variant) -> bool:
	if din_value(path) == null or not (value is int or value is float):
		return false
	din_rules[path.trim_prefix("din.")] = maxf(0.0, float(value))
	_din_tick = -1000000  # Every zone's made again.
	return true


func din_fields() -> Array:
	var out := []
	for key: String in din_rules:
		out.append({"path": "din." + key, "group": "Wildlife din", "min": 0.0, "max": 60.0, "owner": "enemy-ai", "takes": "now"})
	return out


func get_entity_at(at: Vector2i) -> GridEntity:
	return _occupancy.get(at)


func get_entities() -> Array[GridEntity]:
	return _entities.duplicate()


## Every entity in the zone. Not a copy: read it, do not change it, and do
## not spawn or despawn while going through it (get_entities for that).
func entities() -> Array[GridEntity]:
	return _entities


## The players and companions in the zone, in id order: what a monster
## looks for, without going through every crate and monster. Not a copy:
## read it, do not change it.
func sought() -> Array[GridEntity]:
	_take_roster()
	return _sought


## The monsters in the zone, in id order. Not a copy, as sought().
func monsters() -> Array[GridEntity]:
	_take_roster()
	return _monsters


## The zone's residents' bodies (Resident, decision 333), in id order. Not a
## copy, as sought(). Not sought: they wake no monster's tier.
func townsfolk() -> Array[GridEntity]:
	_take_roster()
	return _townsfolk


func _roster_changed() -> void:
	_roster_current = false
	_mask_current = false  # World.masked's own list of the zone's companions (279 amended (4)).


func _take_roster() -> void:
	if _roster_current:
		return
	# New arrays, not cleared ones: one handed out before stays as it was.
	_sought = []
	_hearers = []
	_monsters = []
	_townsfolk = []
	_actors = []
	for entity in _entities:
		if entity.acts:
			_actors.append(entity)
		if entity is Player or entity is Companion:
			_sought.append(entity)
			if entity is Companion:
				_hearers.append(entity)
		elif entity is Monster:
			_monsters.append(entity)
		elif entity is Resident:
			_townsfolk.append(entity)
			_hearers.append(entity)
	_roster_current = true


## True if occupancy and the entity list describe the same thing: every entity
## is the occupant of its own walkable tile, and nothing else is occupied.
func is_occupancy_consistent() -> bool:
	if _occupancy.size() != _entities.size():
		return false
	for entity in _entities:
		if not is_instance_valid(entity) or not is_walkable(entity.tile) \
				or _occupancy.get(entity.tile) != entity:
			return false
	return true


## Distance in steps (a diagonal is one step). Used for reach and sight range.
func distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## Ticks one walking step in [param direction] takes for [param entity];
## may be fractional. The step is from [param from], the entity's tile if
## not given: a walk planned ahead (a client's prediction, an offscreen
## walk) or a step already taken (a slide drawn after the tile moved) passes
## the step's own start, or its slope, ford and grass are another cell's and
## the client's pace drifts from the server's (perf, 2026-10-19, looking
## into rubber banding by the wilds town's chests, on grass and slopes).
func step_ticks(entity: GridEntity, direction: Vector2i, from := NO_CELL) -> float:
	if entity is Cargo and _track.has(entity.tile if from == NO_CELL else from):
		return entity.move_ticks  # A cart on its rails (decision 794): its roll's step, replicated.
	var ticks := entity.move_ticks * (DIAGONAL_TICK_SCALE if direction.x != 0 and direction.y != 0 else 1.0)
	if from == NO_CELL:
		from = entity.tile
	if entity.winded:
		ticks *= winded_move_scale  # Decision 597; winded replicates, so a client's prediction agrees.
	ticks /= 1.0 + buff(entity, "speed")  # A stamina potion (decision 562); buffs replicate, so a client's prediction agrees.
	ticks *= walk_load(entity)  # Its body's load (676); replicated, so a client's prediction agrees.
	if crouching(entity):
		ticks /= maxf(crouch_pace(entity), 0.05)  # Creeping (784 amended (2)); crouched replicates.
	return ticks * ground_drag(from, direction)  # The ground (607), as a slide meets it.


## How hard the ground is to cross from [param from] the way
## [param direction] points (decision 607), one multiple for a walk's step
## time (step_ticks) and a slide's speed spent a cell (_push): uphill
## (Relief.pace, decision 525; a stair is not), times a ford's
## FORD_TICK_SCALE (wading), else tall grass standing TALL_GRASS_TICK_SCALE;
## 1 on open level ground. Downhill is no easier yet. A lunge's and a rush's
## cells read it too (607 amended).
func ground_drag(from: Vector2i, direction: Vector2i) -> float:
	var to := from + direction
	var drag := Relief.pace(elevation_at(to) - elevation_at(from), direction.x != 0 and direction.y != 0)
	if _fords.has(to):
		return drag * FORD_TICK_SCALE
	return drag * TALL_GRASS_TICK_SCALE if cover_at(to) > 0.0 else drag


func are_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return distance(a, b) == 1


## No friendly fire: an entity controlled by a peer may not attack or shove
## another peer-controlled entity. This is decided when a hit is accepted; the
## push code itself still treats every body alike, so a player can be caught
## by a crate or monster that someone else sent flying.
func can_target(attacker: GridEntity, target: GridEntity) -> bool:
	return target.holds_cell and (attacker.owner_peer == 0 or target.owner_peer == 0)


## [param entity] out of everyone's way (573 amended (4): the draugr gone at
## rest): kept in the zone's entities, its tile [param at] (where it is
## saved), but it holds no cell, so another may stand there, and nothing
## strikes it (can_target). hold_cell takes one again. Server only.
func vacate(entity: GridEntity, at: Vector2i) -> void:
	if not Net.is_authority():
		return
	if _occupancy.get(entity.tile) == entity:
		_occupancy.erase(entity.tile)
	entity.holds_cell = false
	if entity.tile != at:
		var from := entity.tile
		entity._world_set_tile(at)
		entity_moved.emit(entity, from, at)


## [param entity], vacated, holding a cell again: [param at] if free, else
## the first free one beside it (a step, no wall edge between); false, and
## still vacated, with none (it waits). Server only.
func hold_cell(entity: GridEntity, at: Vector2i) -> bool:
	if not Net.is_authority():
		return false
	if entity.holds_cell:
		return true
	var cell := at
	if not is_free(at):
		cell = NO_CELL
		for way in Relief.FOUR:
			if is_free(at + way) and not _terrain_blocks_step(at, way):
				cell = at + way
				break
		if cell == NO_CELL:
			return false
	_occupancy[cell] = entity
	entity.holds_cell = true
	if entity.tile != cell:
		var from := entity.tile
		entity._world_set_tile(cell)
		entity_moved.emit(entity, from, cell)
	return true


## Adjacent, with no wall or closed door between: nothing hits through a wall
## or diagonally past its corner.
func can_melee(from: Vector2i, to: Vector2i) -> bool:
	return are_adjacent(from, to) and not _terrain_blocks_step(from, to - from)


## Stunned entities cannot move, attack or shove, and skip their turn.
func is_stunned(entity: GridEntity) -> bool:
	return tick < entity.stunned_until_tick


## Mass used when [param entity] is on the receiving end of a push: halved
## while it is exhausted.
func pushed_mass(entity: GridEntity) -> float:
	var mass := entity.mass * EXHAUSTED_MASS_FACTOR if entity.is_exhausted() else entity.mass
	return mass * DOWN_MASS_FACTOR if is_down(entity) else mass


## Whether [param attacker] can strike [param target] where they stand:
## beside it (can_melee), or, with a spear's reach verb and not a
## [param shove], as far as its cells in a straight line (also diagonal)
## with every cell between empty and every step open (decision 344).
func in_reach(attacker: GridEntity, target: GridEntity, shove := false) -> bool:
	var verb := {} if shove else blow_verb(attacker)
	if free_body(attacker) or free_body(target):
		return _body_reach(body_centre(attacker), body_centre(target), attacker, target, verb)
	return _cell_reach(attacker.tile, target.tile, verb)


## The grid's reach (in_reach), from [param from] to [param to]: adjacent
## with no wall between, or a reach verb's straight line, no body on it.
func _cell_reach(from: Vector2i, to: Vector2i, verb: Dictionary) -> bool:
	if can_melee(from, to):
		return true
	if verb.get("kind") != "reach":
		return false
	var offset := to - from
	var cells := distance(from, to)
	if cells > int(verb["cells"]) or cells < 2:
		return false
	var step := offset / cells
	if step * cells != offset:
		return false  # Not on a straight line.
	var at := from
	for i in cells:
		if not can_melee(at, at + step) or i < cells - 1 and _occupancy.has(at + step):
			return false
		at += step
	return true


## Reach by bodies (decision 699), where a free body is in it: [param target]
## at [param to] struck from [param from] (centres, or a cell it might
## stand on) while they are at most the verb's reach plus both radii apart
## and nothing that would stop a step lies between; a reach verb past a
## plain blow's, no body on the cells between either.
func _body_reach(from: Vector2, to: Vector2, attacker: GridEntity, target: GridEntity, verb: Dictionary, slack := 0.0) -> bool:
	var apart := from.distance_to(to)
	if apart > span_of(verb) + slack or apart < 0.001:
		return false
	var cells := _cells_between(from, to)
	if cells.is_empty():
		return false  # A wall, a closed door or a step up between.
	if apart > melee_reach + 2.0 * FREE_RADIUS:
		for cell in cells.slice(1, cells.size() - 1):
			var other: GridEntity = _occupancy.get(cell)
			if other != null and other != attacker and other != target:
				return false
	return true


## The cells the segment [param from] to [param to] crosses, in order, or
## [] when an edge between two of them would stop a step (decision 699:
## melee's clear line, terrain only).
func _cells_between(from: Vector2, to: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = [Vector2i(from.round())]
	var samples := maxi(1, ceili(from.distance_to(to) / 0.05))
	for i in range(1, samples + 1):
		var cell := Vector2i(from.lerp(to, float(i) / samples).round())
		if cell == out[-1]:
			continue
		if _terrain_blocks_step(out[-1], cell - out[-1]):
			return []
		out.append(cell)
	return out


## How far apart two centres may be for [param attacker]'s blow to land
## where a free body is in it (decision 699): its reach plus both radii.
func reach_limit(attacker: GridEntity) -> float:
	return span_of(blow_verb(attacker))


## How far apart two centres may be for [param swinger]'s wound-up blow to
## land on the body it aims at (_wind_up_reaches, read for the drawn step
## of animation's heavy swings): reach_limit, plus windup_slack where it
## takes it (not a monster's, not a knockback verb's). Leaves out 874
## amended (1)'s one step back during the wind-up, so a drawing that reads
## it errs short, never onto a body the blow misses.
func wind_up_range(swinger: GridEntity) -> float:
	return reach_limit(swinger) + (windup_slack if _takes_windup_slack(swinger) else 0.0)


## Whether a blow from centre [param from] to centre [param to] has a clear
## line by terrain (_cells_between: no wall, closed door or step up between),
## as _body_reach asks; bodies between are the caller's to weigh.
func blow_line_clear(from: Vector2, to: Vector2) -> bool:
	return from.distance_to(to) >= 0.001 and not _cells_between(from, to).is_empty()


## How far apart two centres may be for a blow of [param verb] to land
## where a free body is in it (699 amended: striking distance): the verb's
## "span" in cells (metres), body to body, a sword's 1.6, an axe's 1.8;
## none (0, fists' and most), melee_reach plus both radii (1.5) as before;
## a reach verb at least its cells (a spear's 2.5).
func span_of(verb: Dictionary) -> float:
	var span := float(verb.get("span", 0.0))
	if span <= 0.0:
		span = melee_reach + 2.0 * FREE_RADIUS
	if verb.get("kind") == "reach":
		span = maxf(span, float(verb["cells"]) - 0.1 + 2.0 * FREE_RADIUS)
	return span


## Where [param entity]'s body is, in cells (decision 699): a free body's
## centre (as its shots start, shot_origin), else its cell's.
func body_centre(entity: GridEntity) -> Vector2:
	return shot_origin(entity)


## The way [param attacker] strikes [param target], one of DIRECTIONS
## (decision 699): on the grid the cells' (clamped); where a free body is
## in it, the line between the centres to the nearest 45 degrees.
func melee_way(attacker: GridEntity, target: GridEntity) -> Vector2i:
	if not free_body(attacker) and not free_body(target):
		return (target.tile - attacker.tile).clamp(Vector2i(-1, -1), Vector2i(1, 1))
	var v := body_centre(target) - body_centre(attacker)
	if v.length() < 0.001:
		return Vector2i.ZERO
	var angle := snappedf(v.angle(), PI / 4.0)
	return Vector2i(roundi(cos(angle)), roundi(sin(angle)))


## The cells [param attacker] could stand on to strike [param target] where
## it is now (decision 699; enemy-ai's approach), nearest [param attacker]
## first: strike_cells_at its centre.
func strike_cells(attacker: GridEntity, target: GridEntity) -> Array[Vector2i]:
	return strike_cells_at(attacker, body_centre(target), target)


## The cells [param attacker] could stand on to strike [param target] were
## its centre at [param centre] (a lead on a moving target; enemy-ai's):
## walkable, nobody else's, in its reach by in_reach's rule from there,
## nearest [param attacker] first. A body on the grid at its own cell: the
## neighbours with no wall between (and a reach verb's line), as ever.
func strike_cells_at(attacker: GridEntity, centre: Vector2, target: GridEntity) -> Array[Vector2i]:
	var verb := blow_verb(attacker)
	var span := ceili(span_of(verb))
	var at := Vector2i(centre.round())
	var by_cells := not free_body(attacker) and not free_body(target)
	var out: Array[Vector2i] = []
	for dy in range(-span, span + 1):
		for dx in range(-span, span + 1):
			var cell := at + Vector2i(dx, dy)
			if cell == at or cell == target.tile or not is_walkable(cell):
				continue
			var other: GridEntity = _occupancy.get(cell)
			if other != null and other != attacker and other != target:
				continue
			if _cell_reach(cell, at, verb) if by_cells else _body_reach(Vector2(cell), centre, attacker, target, verb):
				out.append(cell)
	var from := attacker.tile
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a - from).length_squared() < Vector2(b - from).length_squared())
	return out


## Whether [param entity]'s spear is braced (decision 344): a reach
## verb with brace in its hand, BRACE_TICKS without a step, not stunned.
func braced(entity: GridEntity) -> bool:
	var verb := blow_verb(entity)
	return verb.get("kind") == "reach" and bool(verb.get("brace", false)) and not is_stunned(entity) \
			and tick - entity.last_step_tick >= int(Items.strength_value(slot_strength(entity, Items.RIGHT_HAND), "brace_ticks", BRACE_TICKS))


## A charging [param mover] stepping onto [param cell] meets a braced
## spear whose reach, along where its holder faces, covers the cell
## (decision 344): the step is refused, and the holder's blow is
## queued on it: its blow times the spear's damage times
## BRACE_DAMAGE_FACTOR, pushed back the way it came with BRACE_FORCE_PER_KG
## times its mass. True when it was stopped.
## [param rushing]: it is lunging (decision 596), whatever kind it is.
func _meets_brace(mover: GridEntity, cell: Vector2i, direction: Vector2i, rushing := false) -> bool:
	if not rushing and (not mover is Monster or not (mover as Monster).charging()):
		return false
	for facing: Vector2i in DIRECTIONS:
		for k in [1, 2]:
			var holder: GridEntity = _occupancy.get(cell - facing * k)
			if holder == null or holder == mover or holder.facing != facing or not braced(holder) \
					or k > int(blow_verb(holder)["cells"]) or not can_target(holder, mover):
				continue
			if k == 2 and (_occupancy.has(cell - facing) and _occupancy.get(cell - facing) != mover or not can_melee(holder.tile, cell - facing)):
				continue
			var amount := maxi(1, roundi(holder.attack_damage * float(blow_verb(holder)["damage"]) * BRACE_DAMAGE_FACTOR))
			# Pushed back by the spear's blow and its own momentum, turned
			# (decision 592): a collision, not held to knockback_min_force.
			var force := push_force(holder, mover) * ATTACK_FORCE_FACTOR * float(blow_verb(holder)["force"]) \
					+ (1.0 + brace_restitution) * body_velocity(mover).length()  # All of it: a body run onto a stop.
			_log("brace: %s's spear stops %s's charge (%d, force %.2f)" % [holder.name, mover.name, amount, force])
			_queue_hit(holder, mover, mover.tile - holder.tile, -direction, amount, force, force, false, 0)
			_hits[-1].deed = "braced"
			holder._world_swung(cell - holder.tile)
			braced_against.emit(holder, mover)
			return true
	return false


## Whether [param entity] lies downed (decision 544): at 1 hp, not acting,
## no blow landing, no foe minding it, till downed_until.
func is_downed(entity: GridEntity) -> bool:
	return is_instance_valid(entity) and tick < entity.downed_until


## Lays [param target] downed for [param ticks] (decision 544): 1 hp, lying
## (down_until, as knocked down) and stunned as long, whatever it was doing
## dropped. Server only.
func lay_downed(target: GridEntity, ticks: int, by: GridEntity = null, cause: StringName = &"") -> void:
	if not Net.is_authority() or ticks <= 0 or not _alive(target):
		return
	target.hp = maxi(target.hp, 1)
	target.downed_until = tick + ticks
	target.down_until = maxi(target.down_until, target.downed_until)
	target.raised = ""
	_stun_for(target, ticks)
	if _bandaging.has(target):
		# Broken off as _tend_wounds would: the patient free to be bandaged again.
		var patient: GridEntity = _bandaging[target]["patient"]
		_bandaging.erase(target)
		if _alive(patient):
			patient.mending = 0
		bandage_broke_why = "hurt"
		_log("bandage: %s's bandaging of %s broken off (downed)" % [target.name, patient.name])
		bandage_changed.emit(target, patient, &"interrupted")
	target.tending = ""
	if _channels.has(target):
		_end_channel(target, &"broken")
	_downed[target] = true
	_flush_hurts(target)  # What it lost told before it lies down (544 amended (2)).
	var why := ""
	if cause != &"":
		why = " (by %s, %s)" % [_cause_label(by, cause), cause]
	_log("downed: %s lies downed for %d ticks%s" % [target.name, ticks, why])


## [param body]'s downed window, and its lying and stun with it, longer by
## [param ticks] (a slowed heart, Mortally Wounded). Server only.
func extend_downed(body: GridEntity, ticks: int) -> void:
	if not Net.is_authority() or ticks <= 0 or not is_downed(body):
		return
	body.downed_until += ticks
	body.down_until = maxi(body.down_until, body.downed_until)
	_stun_for(body, body.downed_until - tick)


## [param body], downed, gets up at [param hp] (a channel done, decision
## 544). Server only.
func raise_downed(body: GridEntity, hp: int) -> void:
	if not Net.is_authority() or not _alive(body) or not is_downed(body):
		return
	body.downed_until = 0
	body.down_until = tick
	body.stunned_until_tick = tick
	_downed.erase(body)
	heal(body, clampi(hp, 1, body.max_hp) - body.hp)
	_log("downed: %s gets up at %d hp" % [body.name, body.hp])


## [param by] begins to bring back the downed [param body] (decision 544):
## beside it, holding still, for [param ticks]; done unless meanwhile
## [param by] moves, exerts itself or is hit, or [param body] gets up or
## dies (_tend_downed). Who may is Main's (the blessing, the half, the
## count). False if it cannot start.
func try_channel(by: GridEntity, body: GridEntity, ticks: int) -> bool:
	if not Net.is_authority() or ticks <= 0 or not _alive(by) or not _alive(body) or by == body:
		return false
	if is_downed(by) or is_stunned(by) or not is_downed(body) or body.zone != by.zone or not can_melee(by.tile, body.tile):
		return false
	if _channels.has(by) or _channels.values().any(func(job: Dictionary) -> bool: return job["body"] == body):
		return false
	_channels[by] = {"body": body, "until": tick + ticks, "from": tick, "tile": by.tile, "exerted": by.last_exertion_tick()}
	by.channel_of = String(body.name)
	by.channel_until = tick + ticks
	_log("channel: %s begins to bring back %s" % [by.name, body.name])
	channel_changed.emit(by, body, &"started")
	return true


## Who [param body] is being brought back by (decision 544); null if nobody.
func channeler_of(body: GridEntity) -> GridEntity:
	for by: GridEntity in _channels:
		if _channels[by]["body"] == body:
			return by
	return null


func _end_channel(by: GridEntity, state: StringName) -> void:
	var job: Dictionary = _channels.get(by, {})
	_channels.erase(by)
	if is_instance_valid(by):
		by.channel_of = ""
		by.channel_until = 0
	if not job.is_empty():
		_log("channel: %s's return of %s %s" % [by.name if is_instance_valid(by) else "?", job["body"].name if is_instance_valid(job["body"]) else "?", state])
		channel_changed.emit(by, job["body"], state)


## Each tick (decision 544): channels go on, are broken off or are done;
## a downed body whose time ran out dies as ever (cause &"bled").
func _tend_downed() -> void:
	for by: GridEntity in _channels.keys():
		var job: Dictionary = _channels[by]
		var body: GridEntity = job["body"]
		if _alive(by) and by.zone != zone.name:
			continue  # Another zone's: its own step tends it.
		var broken := not _alive(by) or not _alive(body) or not is_downed(body) or is_downed(by)
		if not broken:
			broken = by.tile != job["tile"] or by.last_exertion_tick() != job["exerted"] \
					or by.hurt_tick >= int(job["from"]) or not can_melee(by.tile, body.tile)
		if broken:
			_end_channel(by, &"broken")
		elif tick >= int(job["until"]):
			_end_channel(by, &"done")
	for body: GridEntity in _downed.keys():
		if not _alive(body):
			_downed.erase(body)
		elif body.zone == zone.name and not is_downed(body) and body.downed_until > 0:
			_downed.erase(body)
			body.downed_until = 0
			if channeler_of(body) != null:
				_end_channel(channeler_of(body), &"broken")
			_log("downed: %s's time ran out" % body.name)
			damage(body, body.hp, null, &"bled")


## Whether [param entity] lies knocked down (knock_down; decision 343).
func is_down(entity: GridEntity) -> bool:
	return tick < entity.down_until


## Knocks [param target] down for [param ticks] (a giant axe's blow;
## decision 343): it lies (down_until, replicated, for the views), cannot
## act (a stun as long), lowers what it raised, and is pushed as if
## DOWN_MASS_FACTOR of its mass. Not again within down_grace ticks of the
## last knock-down's start (343 amended (2)), but for a [param fall].
func knock_down(target: GridEntity, source: GridEntity, ticks: int, fall := false) -> void:
	if not Net.is_authority() or ticks <= 0 or is_sheltered(target):
		return  # (Arriving, decision 661: not knocked down.)
	if _steady.has(target):
		_log("steadied: %s not knocked down by %s" % [target.name, source.name if is_instance_valid(source) else "?"])
		return  # 843: the blow's push alone.
	if not fall and target.downed_at >= 0 and tick - target.downed_at < down_grace:
		_log("grace: %s not knocked down again by %s" % [target.name, source.name if is_instance_valid(source) else "?"])
		return  # 343 amended (2): the blow's harm and push alone; one follow-up, never a lock.
	target.downed_at = tick
	if target is Monster and (target as Monster).never_lies:
		# Never on the floor (573 amended (4), the draugr; approved by the
		# coordinator, combat's file): a stagger, the stun alone. No
		# knocked_down, so the party log tells no knockdown (Main._narrate_down).
		target.raised = ""
		_wear_bundle(target)
		_stun_for(target, ticks)
		_log("staggered: %s by %s for %d ticks (never lies)" % [target.name, source.name if is_instance_valid(source) else "?", ticks])
		return
	target.down_until = maxi(target.down_until, tick + ticks)
	target.raised = ""
	_wear_bundle(target)
	_stun_for(target, ticks)
	_log("down: %s knocked down by %s for %d ticks" % [target.name, source.name if is_instance_valid(source) else "?", ticks])
	knocked_down.emit(target, source)


## Force of a shove by [param attacker] on [param target], the speed it
## gives it (decision 592): its impulse, strength x the attacker's mass x
## shove_scale, over the target's pushed mass, scaled by how much stamina
## the attacker has left. So pushes fade as the attacker tires, down to
## nothing at 0. A melee attack carries half.
func push_force(attacker: GridEntity, target: GridEntity) -> float:
	if attacker.strength <= 0:
		return 0.0
	return attacker.strength * attacker.mass * shove_scale / maxf(pushed_mass(target), 0.001) \
			* attacker.stamina_fraction()


## [param entity]'s velocity in cells a tick (decision 592): its step's,
## while it steps and momentum_ticks after; ZERO standing. Server only.
func body_velocity(entity: GridEntity) -> Vector2:
	if not is_instance_valid(entity) or tick > entity.step_until + momentum_ticks:
		return Vector2.ZERO
	return entity.step_velocity


## The mass [param entity] is pushed as (pushed_mass), for combat's costs.
func mass_of(entity: GridEntity) -> float:
	return pushed_mass(entity)


## What [param attacker]'s motion adds to a push of [param target] along
## [param way] (decision 592): its momentum over the target's mass, the
## part backward along the way dropped; ZERO standing.
func momentum_push(attacker: GridEntity, target: GridEntity, way: Vector2) -> Vector2:
	var velocity := body_velocity(attacker)
	if velocity == Vector2.ZERO or way == Vector2.ZERO:
		return Vector2.ZERO
	var push := velocity * attacker.mass * momentum_scale / maxf(pushed_mass(target), 0.001)
	var along := push.dot(way.normalized())
	return push - way.normalized() * along if along < 0.0 else push


## Stamina a shove of [param force] on [param target] costs.
func shove_cost(force: float, target: GridEntity) -> int:
	return roundi(shove_cost_base + force * pushed_mass(target) * shove_cost_scale)


func blocks_sight(at: Vector2i) -> bool:
	if _through_bodies:
		return false
	var occupant: GridEntity = _occupancy.get(at)
	return occupant != null and occupant.blocks_sight


## Bresenham walk between two tiles. Sight is stopped by a wall edge or a
## closed door crossed on the way, and by an entity that blocks sight on a
## tile between; the endpoints themselves never block. A diagonal step of
## the walk needs one of its two orthogonal routes open.
func has_line_of_sight(from: Vector2i, to: Vector2i) -> bool:
	_eye = elevation_at(from)
	var seen := _line_of_sight(from, to)
	_eye = -1.0
	return seen


## A line of sight that bodies do not stop: how light and heat travel.
func has_clear_line(from: Vector2i, to: Vector2i) -> bool:
	_through_bodies = true
	var seen := has_line_of_sight(from, to)
	_through_bodies = false
	return seen


## A line a sound carries along for a player's ears (925; Sfx.hearing
## alone, client side): has_clear_line's, over the low solids a person sees
## over (terrain "heard_over") as well as through bodies. Never for sight,
## walking or monsters' hearing (World._hear): those keep has_clear_line.
func has_hearing_line(from: Vector2i, to: Vector2i) -> bool:
	_over_low = true
	var heard := has_clear_line(from, to)
	_over_low = false
	return heard


## What a clear line (has_clear_line) from [param from] to [param to]
## owes to doors: null if the terrain alone stops it, else the keys of the
## doors it crosses, each of which must be open for it to be clear ([] for
## none); LINE_ASK when it passes a door on a diagonal step, where it
## depends on more than one door being open. It reads the terrain's edges,
## not the Door nodes: a door edge's key is listed whether its door has
## arrived or not. Fields keeps each source's lines through a door's
## changes, and makes them again only when the terrain near it changes (a
## felled cell, an edge set: Fields.mark_dirty_near).
const LINE_ASK := -1
func line_doors(from: Vector2i, to: Vector2i) -> Variant:
	var eye := height_at(from)
	var top := maxi(eye, height_at(to))
	var doors: Array[Vector3i] = []
	var d: Vector2i = (to - from).abs()
	var s := Vector2i(1 if from.x < to.x else -1, 1 if from.y < to.y else -1)
	var err: int = d.x - d.y
	var at: Vector2i = from
	while at != to:
		var e2: int = 2 * err
		var step := Vector2i.ZERO
		if e2 > -d.y:
			err -= d.y
			step.x = s.x
		if e2 < d.x:
			err += d.x
			step.y = s.y
		if step.x == 0 or step.y == 0:
			var crossing: Variant = _sight_edge(at, step, eye)
			if crossing == null:
				return null
			if crossing is Vector3i:
				doors.append(crossing)
		else:
			var via_x := Vector2i(step.x, 0)
			var via_y := Vector2i(0, step.y)
			var routes := [[_sight_edge(at, via_x, eye), _sight_edge(at + via_x, via_y, eye)],
				[_sight_edge(at, via_y, eye), _sight_edge(at + via_y, via_x, eye)]]
			var open_route := false
			var door_route := false
			for route: Array in routes:
				if route.has(null):
					continue
				if route[0] is Vector3i or route[1] is Vector3i:
					door_route = true
				else:
					open_route = true
			if not open_route:
				if not door_route:
					return null
				return LINE_ASK
		at += step
		if at != to and (height_at(at) > top or _solid.has(at)):
			return null
	return doors


## An edge as sight (edge_blocks_sight, from an eye at [param eye]) meets
## it, whatever its door is doing: null for a wall, the key for a door,
## true for open.
func _sight_edge(from: Vector2i, direction: Vector2i, eye: int) -> Variant:
	if eye >= 0 and eye > maxi(height_at(from), height_at(from + direction)):
		return true
	match edge_kind(from, direction):
		Terrain.Edge.WALL:
			return true if fields.fences.has(Terrain.edge_key(from, direction)) else null
		Terrain.Edge.DOOR:
			return Terrain.edge_key(from, direction)
	return true


## The walk itself. Ground higher than both ends stops it too, and for
## sight (not light and heat: has_clear_line) ground higher than the eye
## does (decision 513): from under a cliff its lip is seen, nothing behind
## it; from on top, everything below.
func _line_of_sight(from: Vector2i, to: Vector2i) -> bool:
	if _relief_given and not _through_bodies:
		return _line_in_metres(from, to)
	var top := maxi(height_at(from), height_at(to))
	if not _through_bodies:
		top = height_at(from)
	var d: Vector2i = (to - from).abs()
	var s := Vector2i(1 if from.x < to.x else -1, 1 if from.y < to.y else -1)
	var err: int = d.x - d.y
	var at: Vector2i = from
	while at != to:
		var e2: int = 2 * err
		var step := Vector2i.ZERO
		if e2 > -d.y:
			err -= d.y
			step.x = s.x
		if e2 < d.x:
			err += d.x
			step.y = s.y
		if _sight_crosses_edge(at, step):
			return false
		at += step
		if at != to and (blocks_sight(at) or _solid.has(at) and not (_over_low and _heard_over.has(at)) or height_at(at) > top):
			return false
	return true


## Sight over a level's relief (decision 525): a line from Relief.EYE_M
## over the viewer's ground to Relief.AIM_M over the seen cell's, stopped
## by ground above it on the way (a ridge hides the valley behind it; from
## under a cliff its lip is seen, not what stands back from it), and by
## walls, doors and bodies as the walk above.
func _line_in_metres(from: Vector2i, to: Vector2i) -> bool:
	var eye := elevation_at(from) + Relief.EYE_M
	var aim := elevation_at(to) + Relief.AIM_M
	var length := Vector2(from).distance_to(Vector2(to))
	var d: Vector2i = (to - from).abs()
	var s := Vector2i(1 if from.x < to.x else -1, 1 if from.y < to.y else -1)
	var err: int = d.x - d.y
	var at: Vector2i = from
	while at != to:
		var e2: int = 2 * err
		var step := Vector2i.ZERO
		if e2 > -d.y:
			err -= d.y
			step.x = s.x
		if e2 < d.x:
			err += d.x
			step.y = s.y
		if _sight_crosses_edge(at, step):
			return false
		at += step
		if at != to and (blocks_sight(at) or _solid.has(at) or elevation_at(at) > lerpf(eye, aim, Vector2(from).distance_to(Vector2(at)) / length)):
			return false
	return true


func _sight_crosses_edge(from: Vector2i, step: Vector2i) -> bool:
	if step.x == 0 or step.y == 0:
		return edge_blocks_sight(from, step)
	var via_x := Vector2i(step.x, 0)
	var via_y := Vector2i(0, step.y)
	var route_x := edge_blocks_sight(from, via_x) or edge_blocks_sight(from + via_x, via_y)
	var route_y := edge_blocks_sight(from, via_y) or edge_blocks_sight(from + via_y, via_x)
	return route_x and route_y


## A* over the cells, 8-connected, costed in ticks (see
## [constant DIAGONAL_TICK_SCALE]).
## Returns the tiles to step through, excluding [param from] and including
## [param to]; empty if unreachable. Walls are edges; diagonals never cut a
## wall corner. Closed doors are walked through (every pathfinder is a
## creature, and creatures open doors) at the cost of an extra step. Fire is
## walkable but avoided when a short detour exists.
## With [param ignore_goal_occupant] the goal may be occupied (walk up to a
## monster, push a crate), but occupied tiles along the way still block.
## [param ignore] is an entity whose own tile does not count as occupied
## (a client predicting for itself, whose replicated tile lags behind); a
## player's own companion does not either (391 amended): his free body
## passes through her (688) and a grid step swaps them (679), so a route
## never walls him in behind her (playtest: Rhea outside the healer's hut's
## one-cell door shut her player in for minutes; the route was empty).
## [param max_tiles] > 0 gives up (empty) after looking at that many tiles:
## a monster's way to a tile beside its target is short or not worth it.
## With [param nearest], giving up (or no way there) gives the way to the
## tile it looked at that is nearest [param to] instead (the earliest of
## equals; empty if that is [param from]): as far as a walk can get.
## [param walls]: cells it never steps into ({cell: anything}; another
## faction's held ground), the goal among them.
## Without [param opens_doors] a closed door is shut to it (a monster that
## cannot open doors, or will not now: Monster.opens_doors_now); the memo of
## steps (_path_step) is shared and says a door is passable, so that is
## asked here, on door steps only.
## [param fire_extra]: what a burning cell costs beyond a step
## (PATH_FIRE_EXTRA, a short detour; PATH_FIRE_AVOID, decision 707, for
## those that keep off fire).
## [param bodies_within] > 0: a body blocks only within that many cells of
## [param from] (the larger of the two offsets); one farther off is planned
## through, as a crowd moves (a resident, RESIDENT_BODIES_WITHIN; decision
## 818). 0: every body blocks (every other caller).
func find_path(from: Vector2i, to: Vector2i, ignore_goal_occupant := false,
		ignore: GridEntity = null, max_tiles := 0, nearest := false, walls := {}, opens_doors := true,
		fire_extra := PATH_FIRE_EXTRA, bodies_within := 0) -> Array[Vector2i]:
	if not _paths_on:
		return _find_path_core(from, to, ignore_goal_occupant, ignore, max_tiles, nearest, walls, opens_doors, fire_extra, bodies_within)
	# Within the residents part (paths_watch): counted, timed, the longest's goal kept, the body's too.
	var started := Time.get_ticks_usec()
	var found := _find_path_core(from, to, ignore_goal_occupant, ignore, max_tiles, nearest, walls, opens_doors, fire_extra, bodies_within)
	var took := Time.get_ticks_usec() - started
	_paths["count"] = int(_paths["count"]) + 1
	_paths["usec"] = int(_paths["usec"]) + took
	if took > int(_paths["longest"]):
		_paths["longest"] = took
		_paths["to"] = to
	if not _body_paths.is_empty():
		_body_paths["count"] = int(_body_paths["count"]) + 1
		if took > int(_body_paths["longest"]):
			_body_paths["longest"] = took
			_body_paths["to"] = to
	return found


func _find_path_core(from: Vector2i, to: Vector2i, ignore_goal_occupant: bool,
		ignore: GridEntity, max_tiles: int, nearest: bool, walls: Dictionary, opens_doors: bool,
		fire_extra: int, bodies_within: int) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if from == to or not is_walkable(to):
		return path
	if _occupancy.has(to) and not ignore_goal_occupant and _occupancy[to] != ignore:
		return path
	_ensure_grid()
	var origin := _grid_rect.position
	var width := _grid_rect.size.x
	if not _grid_rect.has_point(from):
		return path  # Off the map and its edge: nothing walkable beside it.
	# Search number _search: a cell's entries count only if stamped with it.
	_search += 1
	var stamp := _search
	# Packed arrays are copied when written through a second name: the
	# members are written directly.
	var from_at := (from.y - origin.y) * width + from.x - origin.x
	var to_at := (to.y - origin.y) * width + to.x - origin.x
	_search_opened[from_at] = stamp
	_search_order[from_at] = 0
	_search_cost[from_at] = 0
	var opened_count := 1
	var closed_count := 0
	var best := from_at
	var best_left := _path_heuristic(from, to)
	var heat_carried := _carried_heat()
	var hot: Dictionary = {} if heat_carried else fields.hot_set(self, HEAT_BURN)
	var hot_any := not hot.is_empty()
	# The open cells (indices) in a binary heap keyed by (f, the order each
	# was first opened in): the cheapest, the earliest of equals, comes out
	# first, as a scan of a list in that order would pick it, without the
	# scan. A cell made cheaper is pushed again; its older entry is stale and
	# skipped when it comes up. The cells' state is in flat arrays by index
	# (_search_*), stamped with the search's number, not dictionaries made
	# for each search: a third of the time.
	var heap_keys := PackedInt64Array()
	var heap_cells := PackedInt32Array()
	var walled := not walls.is_empty()
	# A level link's cell is a step for none but as the goal (the link fix, after 875): try_move refuses
	# any body but a player onto one (571), and a player stepping on one travels, so a route across one
	# stalled at it for ever (Rolf stood asleep a night at the Mughouse's door re-finding one).
	var links: Dictionary = fields.link_cells
	var links_any := not links.is_empty()
	# 689 amended (12): a player's own route (a Player as [param ignore]: walk_path, Main's ways round)
	# takes no diagonal past a link cell's corner, the goal's excepted: his free body's centre, off its
	# cell's, cuts that corner into the link's cell and is taken through (playtest's linkpass on
	# v0.1.213: 7 of 9 walks clicked past a way out went through it). Others step cell to cell.
	var link_corners := links_any and link_corner_rule and ignore is Player
	# 935 amended (17): the same player's route takes no diagonal between two bodies either (the squeeze: his free body, a
	# radius wide, cannot pass a gap whose two corner cells are both held; the route planned it, the walk pressed on its first
	# step and was ended by the headway rule, 0.4 s on). Others step cell to cell, as before.
	var body_corners := body_corner_rule and ignore is Player and not _occupancy.is_empty()
	heap_keys.append(best_left << PATH_ORDER_BITS)
	heap_cells.append(from_at)
	var offsets := PackedInt32Array()
	for direction in DIRECTIONS:
		offsets.append(direction.y * width + direction.x)
	# In grid coordinates (from the grid's corner) from here: the heuristic
	# (_path_heuristic) worked out inline, and a cell off the grid's rim
	# only checked for on the rim.
	var to_x := to.x - origin.x
	var to_y := to.y - origin.y
	var last_x := width - 1
	var last_y := _grid_rect.size.y - 1

	while not heap_keys.is_empty():
		# The heap's top taken off and its last sifted down from the top,
		# inline (a call per cell looked at was a good part of the search).
		var key := heap_keys[0]
		var at: int = heap_cells[0]
		var heap_last := heap_keys.size() - 1
		var sift_key := heap_keys[heap_last]
		var sift_cell: int = heap_cells[heap_last]
		heap_keys.resize(heap_last)
		heap_cells.resize(heap_last)
		if heap_last > 0:
			var hole := 0
			while true:
				var child := hole * 2 + 1
				if child >= heap_last:
					break
				if child + 1 < heap_last and heap_keys[child + 1] < heap_keys[child]:
					child += 1
				if heap_keys[child] >= sift_key:
					break
				heap_keys[hole] = heap_keys[child]
				heap_cells[hole] = heap_cells[child]
				hole = child
			heap_keys[hole] = sift_key
			heap_cells[hole] = sift_cell
		var x := at % width
		var y := at / width
		var dx := absi(x - to_x)
		var dy := absi(y - to_y)
		var diagonals := mini(dx, dy)
		var left := diagonals * PATH_DIAGONAL_COST + (maxi(dx, dy) - diagonals) * PATH_STEP_COST
		var cost: int = _search_cost[at]
		if _search_closed[at] == stamp or key >> PATH_ORDER_BITS != cost + left:
			continue  # Stale: closed already, or pushed again since, cheaper.
		if max_tiles > 0 and closed_count >= max_tiles:
			break
		if at == to_at:
			while at != from_at:
				path.append(Vector2i(origin.x + at % width, origin.y + at / width))
				at = _search_from[at]
			path.reverse()
			path_closed += closed_count
			return path
		_search_closed[at] = stamp
		closed_count += 1
		if closed_count == WALLED_CHECK_AT and not nearest and pocket_check \
				and _goal_walled(from, to, ignore, opens_doors, walls, bodies_within, links, link_corners):
			walled_ends += 1
			break  # 985: its goal in a closed pocket without [param from]: no way, the search ends here.
		if nearest and left < best_left:
			best = at
			best_left = left
		var current := Vector2i(origin.x + x, origin.y + y)
		var rim := x == 0 or y == 0 or x == last_x or y == last_y
		var steps_at := at * 8
		for way in 8:
			var direction: Vector2i = DIRECTIONS[way]
			if rim and (x + direction.x < 0 or y + direction.y < 0 or x + direction.x > last_x or y + direction.y > last_y):
				continue  # Off the grid: not floor, so blocked.
			var next_at := at + offsets[way]
			if _search_closed[next_at] == stamp:
				continue
			var step: int = _grid_steps[steps_at + way] - 1
			if step == -1:
				step = _path_step(current, way)
			if step == PATH_STEP_BLOCKED or step == PATH_STEP_ASK and _terrain_blocks_step(current, direction, opens_doors):
				continue
			var shut := step == PATH_STEP_DOOR and _closed_door_across(current, direction) != null
			if shut and not opens_doors:
				continue
			var next := current + direction
			if links_any and next_at != to_at and links.has(next):
				continue
			if link_corners and way >= 4 and _link_corner(current, direction, to):
				continue
			if body_corners and way >= 4 and _body_corner(current, direction, ignore):
				continue
			if next_at != to_at and _occupancy.has(next) and _occupancy[next] != ignore 					and not (ignore != null and _own_companion_of(_occupancy[next], ignore)) 					and (bodies_within <= 0 or maxi(absi(next.x - from.x), absi(next.y - from.y)) <= bodies_within):
				continue
			if walled and walls.has(next):
				continue
			var next_cost := cost
			if way >= 4:
				next_cost += PATH_DIAGONAL_COST + PATH_DIAGONAL_EXTRA
			else:
				next_cost += PATH_STEP_COST
				if shut:
					next_cost += PATH_DOOR_EXTRA
			if is_burning(next) if heat_carried else hot_any and hot.has(next):
				next_cost += fire_extra
			elif way >= 4 and _fire_corner(current, direction, heat_carried, hot_any, hot):
				next_cost += fire_extra  # 707 amended (2): a diagonal past a burning cell's corner grazes it.
			var seen := _search_opened[next_at] == stamp
			if not seen or next_cost < _search_cost[next_at]:
				_search_cost[next_at] = next_cost
				_search_from[next_at] = at
				if not seen:
					_search_opened[next_at] = stamp
					_search_order[next_at] = opened_count
					opened_count += 1
				dx = absi(x + direction.x - to_x)
				dy = absi(y + direction.y - to_y)
				diagonals = mini(dx, dy)
				# Onto the heap, sifted up, inline.
				var push_key := ((next_cost + diagonals * PATH_DIAGONAL_COST
						+ (maxi(dx, dy) - diagonals) * PATH_STEP_COST) << PATH_ORDER_BITS) | _search_order[next_at]
				var hole := heap_keys.size()
				heap_keys.append(push_key)
				heap_cells.append(next_at)
				while hole > 0:
					var parent := (hole - 1) >> 1
					if heap_keys[parent] <= push_key:
						break
					heap_keys[hole] = heap_keys[parent]
					heap_cells[hole] = heap_cells[parent]
					hole = parent
				heap_keys[hole] = push_key
				heap_cells[hole] = next_at
	if nearest:
		var at := best
		while at != from_at:
			path.append(Vector2i(origin.x + at % width, origin.y + at / width))
			at = _search_from[at]
		path.reverse()
	path_closed += closed_count
	return path


## 985: a search not asking "nearest" that has closed this many tiles without its goal asks once whether
## its goal is walled in (_goal_walled), and ends empty if so; her HOLD step to a cell one off, its one way in
## held by a body, closed STEP_SEARCH_TILES (24000) in 454 to 600 ms (playtest's t983_s3, tick 1610).
const WALLED_CHECK_AT := 256
## The most cells _goal_walled looks at: a pocket bigger than this is not judged (the search goes on).
const POCKET_TILES := 64
## The pocket check on (985); tests turn it off to run the same searches both ways.
static var pocket_check := true
## Searches the pocket check ended (985), counted for the tests.
var walled_ends := 0


## Whether [param to] lies in a closed pocket of at most POCKET_TILES cells that [param from] is not in, by
## _find_path_core's own rules (985): no way from [param from] to it. The pocket is grown backward from the
## goal: a cell [code]prev[/code] joins it when the search's own step from [code]prev[/code] INTO a pocket cell
## [code]c[/code] is open: _path_step(prev, way) with DIRECTIONS[way] == c - prev, the ask by
## _terrain_blocks_step(prev, direction), a shut door's opens_doors, the link cells and link corners, the
## bodies on [code]c[/code] (as on [code]next[/code] there: the goal's own excepted, ignore, his own
## companion, bodies_within from [param from]) and the walls. Never the step out of [code]c[/code] reversed:
## a ledge or a corner is one-way, and the forward rule is the one a search keeps. Reaching [param from], or
## more cells than POCKET_TILES, says nothing (false): the search goes on as before.
func _goal_walled(from: Vector2i, to: Vector2i, ignore: GridEntity, opens_doors: bool, walls: Dictionary,
		bodies_within: int, links: Dictionary, link_corners: bool) -> bool:
	var pocket := {to: true}
	var queue: Array[Vector2i] = [to]
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		for way in 8:
			var direction: Vector2i = DIRECTIONS[way]
			var prev := c - direction
			if pocket.has(prev) or not _grid_rect.has_point(prev) or not _grid_rect.has_point(c):
				continue
			var step := _path_step(prev, way)
			if step == PATH_STEP_BLOCKED or step == PATH_STEP_ASK and _terrain_blocks_step(prev, direction, opens_doors):
				continue
			if step == PATH_STEP_DOOR and not opens_doors and _closed_door_across(prev, direction) != null:
				continue
			if c != to and links.has(c):
				continue
			if link_corners and way >= 4 and _link_corner(prev, direction, to):
				continue
			if c != to and _occupancy.has(c) and _occupancy[c] != ignore \
					and not (ignore != null and _own_companion_of(_occupancy[c], ignore)) \
					and (bodies_within <= 0 or maxi(absi(c.x - from.x), absi(c.y - from.y)) <= bodies_within):
				continue
			if walls.has(c):
				continue
			if prev == from:
				return false  # A way in from where the search set off.
			if pocket.size() >= POCKET_TILES:
				return false  # Too big to judge here.
			pocket[prev] = true
			queue.append(prev)
	return true


## A player's own way from [param from] to [param to] (decision 678;
## Jeff: "walking still wants to be on a diagonal and it doesn't fit with
## the new camera"): find_path's way with the string pulled, each run of it
## that a straight line can take replaced by that line (line_cells), so a
## clearing is crossed straight, not as a staircase of diagonals then
## straights. A run grows while the line from its start to the next point
## of the way is all steps the way could take (_line_clear: no wall or
## corner refusal, nobody but [param ignore], its own companion or the
## goal's occupant, no fire); never longer, as a line of n cells is n steps and the same
## diagonals. Players' own routes only (the prediction's plan and
## Player's re-path); monsters keep find_path. [param max_tiles] as
## find_path's (0: no bound); a click's routes pass CLICK_SEARCH_TILES.
## [param nearest] as find_path's: with no way, or the bound reached, the way to the closed cell
## nearest [param to] (the one search, nothing more; empty if that is [param from]); a click's own
## walk asks it (935 amended, ui's side), so a route that does not exist ends where it comes nearest.
func walk_path(from: Vector2i, to: Vector2i, ignore: GridEntity = null, fire_extra := PATH_FIRE_EXTRA, max_tiles := 0, nearest := false) -> Array[Vector2i]:
	var path := find_path(from, to, true, ignore, max_tiles, nearest, {}, true, fire_extra)
	if path.size() < 3:
		return path
	var pulled: Array[Vector2i] = []
	var anchor := from
	var i := 0
	while i < path.size():
		var j := i
		while j + 1 < path.size() and _line_clear(anchor, path[j + 1], to, ignore):
			j += 1
		pulled.append_array(line_cells(anchor, path[j]))
		anchor = path[j]
		i = j + 1
	return pulled


## legs_path's farthest point of a path a run is tried to (a cluttered path stays cheap).
const LEGS_REACH := 24


## [param path] (find_path's, from [param from]) walked as a few long legs (853 amended (6), npc's
## and companions': Jeff's "walking looks like skipping" and "companions don't follow smoothly"; a
## grid stepper faces each step, and an 8-way path's staircase turned 47% of a resident's steps).
## From each point, the longest run of the path that two legs can take instead (a diagonal run then a
## straight one, or a straight run then a diagonal one, whichever is clear: _line_clear for each leg)
## is replaced by them: the same steps and the same diagonals as that run, never more, a turn only
## between legs. [param goal] and [param ignore] as _line_clear takes them. Callers: Resident's
## routes and Heel's; players keep walk_path, monsters find_path.
func legs_path(from: Vector2i, path: Array[Vector2i], goal: Vector2i, ignore: GridEntity = null) -> Array[Vector2i]:
	if path.size() < 3:
		return path
	var out: Array[Vector2i] = []
	var anchor := from
	var way := Vector2i.ZERO  # The last step's: a run that goes on that way is taken first.
	var i := 0
	while i < path.size():
		var best := i
		var best_legs: Array[Vector2i] = [path[i]]
		for j in range(i + 1, mini(path.size(), i + LEGS_REACH)):
			var legs := _two_legs(anchor, path[j], goal, ignore, way)
			if legs.is_empty():
				continue
			if legs.size() <= j - i + 1:
				best = j
				best_legs = legs
		way = best_legs[-1] - (best_legs[-2] if best_legs.size() > 1 else anchor)
		out.append_array(best_legs)
		anchor = path[best]
		i = best + 1
	return out


## The cells of two legs from [param a] to [param b] (b's included, a's not): the diagonal run first,
## else the straight run first, the first whose legs are clear (_line_clear), the one that sets off
## [param way] tried first; [] for neither.
func _two_legs(a: Vector2i, b: Vector2i, goal: Vector2i, ignore: GridEntity, way := Vector2i.ZERO) -> Array[Vector2i]:
	var d := b - a
	var diagonals := mini(absi(d.x), absi(d.y))
	var corner_diagonal := a + Vector2i(signi(d.x), signi(d.y)) * diagonals
	var corner_straight := b - Vector2i(signi(d.x), signi(d.y)) * diagonals
	var corners: Array[Vector2i] = [corner_diagonal, corner_straight]
	if corner_straight != a and way != Vector2i.ZERO and (corner_straight - a).sign() == way:
		corners.reverse()  # Straight on the way it was going: no turn where the runs meet.
	for corner: Vector2i in corners:
		if corner != a and not _line_clear(a, corner, goal, ignore):
			continue
		if corner != b and not _line_clear(corner, b, goal, ignore):
			continue
		var cells: Array[Vector2i] = []
		if corner != a:
			cells.append_array(line_cells(a, corner))
		if corner != b:
			cells.append_array(line_cells(corner, b))
		return cells
	return []


## The cells of the straight line from [param a] to [param b] (decision
## 678), b's included and a's not: one a step, each a king's move, the
## nearest cell to the true line at each of the max(|dx|, |dy|) steps.
static func line_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var delta := b - a
	var n := maxi(absi(delta.x), absi(delta.y))
	for k in range(1, n + 1):
		var t := float(k) / float(n)
		cells.append(a + Vector2i(roundi(delta.x * t), roundi(delta.y * t)))
	return cells


## Whether every step of the line from [param a] to [param b] could be
## walked as find_path walks (decision 678): the terrain lets it (walls,
## corners, heights; doors open), no level link's cell but [param goal] is on it,
## nobody stands in it but [param ignore],
## its own companion (find_path) or whoever holds [param goal], and it is
## not on fire.
func _line_clear(a: Vector2i, b: Vector2i, goal: Vector2i, ignore: GridEntity) -> bool:
	var at := a
	for next in line_cells(a, b):
		if _terrain_blocks_step(at, next - at, true):
			return false
		if next != goal and fields.link_cells.has(next):
			return false  # A link's cell is a step only as the goal (the link fix, as find_path).
		var cut := next - at
		if cut.x != 0 and cut.y != 0 and link_corner_rule and ignore is Player and _link_corner(at, cut, goal):
			return false  # 689 amended (12): a player's line takes no diagonal past a link's corner (find_path).
		if cut.x != 0 and cut.y != 0 and body_corner_rule and ignore is Player and _body_corner(at, cut, ignore):
			return false  # 935 amended (17): nor between two bodies (find_path).
		if next != goal and _occupancy.has(next) and _occupancy[next] != ignore 				and not (ignore != null and _own_companion_of(_occupancy[next], ignore)):
			return false
		if is_burning(next):
			return false
		var step := next - at
		if step.x != 0 and step.y != 0 and (is_burning(at + Vector2i(step.x, 0)) or is_burning(at + Vector2i(0, step.y))):
			return false  # 707 amended (2): never cut a burning cell's corner.
		at = next
	return true


## 689 amended (12)'s corner rule on (find_path, _line_clear); off only for path_bound_test's
## measure of what it costs a walk.
var link_corner_rule := true


## 935 amended (17)'s squeeze rule on (find_path, _line_clear); off only for tests' measure of what it costs a walk.
var body_corner_rule := true


## Whether the diagonal step from [param at] the way [param direction] goes between two bodies: both of the cells it passes
## (the two it goes between) hold one that [param ignore] is not, and not his own companion (his free body passes through her,
## 688). One body at a corner is not a squeeze: the free body slides along it. 935 amended (17).
func _body_corner(at: Vector2i, direction: Vector2i, ignore: GridEntity) -> bool:
	var x_side: Variant = _occupancy.get(at + Vector2i(direction.x, 0))
	if x_side == null or x_side == ignore or ignore != null and _own_companion_of(x_side, ignore):
		return false
	var y_side: Variant = _occupancy.get(at + Vector2i(0, direction.y))
	return y_side != null and y_side != ignore and not (ignore != null and _own_companion_of(y_side, ignore))


## Whether the diagonal step from [param at] the way [param direction]
## passes the corner of a level link's cell (either of the two it goes between)
## other than [param goal] (689 amended (12)).
func _link_corner(at: Vector2i, direction: Vector2i, goal: Vector2i) -> bool:
	var links: Dictionary = fields.link_cells
	var x_side := at + Vector2i(direction.x, 0)
	var y_side := at + Vector2i(0, direction.y)
	return x_side != goal and links.has(x_side) or y_side != goal and links.has(y_side)


## Whether the diagonal step from [param at] the way [param direction]
## passes the corner of a burning cell (either of the two it goes between;
## 707 amended (2): a free body's centre crosses that corner, and its cell
## is the fire's for the moment). [param heat_carried], [param hot_any] and
## [param hot] as find_path reads the fire.
func _fire_corner(at: Vector2i, direction: Vector2i, heat_carried: bool, hot_any: bool, hot: Dictionary) -> bool:
	for side: Vector2i in [at + Vector2i(direction.x, 0), at + Vector2i(0, direction.y)]:
		if is_burning(side) if heat_carried else hot_any and hot.has(side):
			return true
	return false


## What the terrain lets a walker who opens doors do stepping from
## [param from] the way DIRECTIONS[[param way]] points (PATH_STEP_*),
## worked out once a zone's terrain and remembered: walls, heights and
## stairs stay put, and a door edge never blocks one who opens doors going
## straight through; only a diagonal past one depends on the door
## (PATH_STEP_ASK). A cell's eight are worked out together the first time
## one is asked (_fill_path_steps).
func _path_step(from: Vector2i, way: int) -> int:
	_ensure_grid()
	var base := ((from.y - _grid_rect.position.y) * _grid_rect.size.x + from.x - _grid_rect.position.x) * 8
	if _grid_steps[base + way] == 0:
		_fill_path_steps(from, base)
	return _grid_steps[base + way] - 1


## _path_step's eight answers for [param from], into _grid_steps from
## [param base]: what _terrain_blocks_step(from, direction, true) and the
## edges say, each cell, edge and height around it looked up once, not
## once a step (perf: a step at a time was most of a search on ground not
## searched before, 7.6 us a step). A step is BLOCKED onto a cell that is
## not floor, up or down a ledge (a straight step by a stair excepted),
## across a wall, or on a diagonal past a cell that is not floor or a
## height that differs; a diagonal past a door edge is ASK, a straight one
## through a door DOOR.
func _fill_path_steps(from: Vector2i, base: int) -> void:
	var x := from.x
	var y := from.y
	var level := elevation_at(from)
	# The four edges round the cell, by way (DIRECTIONS 0..3: east, south,
	# west, north), and whether each straight neighbour is floor at its height.
	var sides := PackedInt32Array([
		_edges.get(Vector3i(x, y, Terrain.EAST), Terrain.Edge.OPEN),
		_edges.get(Vector3i(x, y, Terrain.SOUTH), Terrain.Edge.OPEN),
		_edges.get(Vector3i(x - 1, y, Terrain.EAST), Terrain.Edge.OPEN),
		_edges.get(Vector3i(x, y - 1, Terrain.SOUTH), Terrain.Edge.OPEN)])
	var level_with := PackedByteArray([0, 0, 0, 0])
	for way in 4:
		var direction: Vector2i = DIRECTIONS[way]
		var to := from + direction
		var step := PATH_STEP_BLOCKED
		if _floor.has(to):
			if not Relief.cliff_between(level, elevation_at(to)):
				level_with[way] = 1
			if sides[way] != Terrain.Edge.WALL and height_step(from, direction) == 0:
				step = PATH_STEP_DOOR if sides[way] == Terrain.Edge.DOOR else PATH_STEP_OPEN
		_grid_steps[base + way] = step + 1
	for way in range(4, 8):
		var direction: Vector2i = DIRECTIONS[way]
		# Its two straight halves' ways: x first, then y.
		var way_x := 0 if direction.x > 0 else 2
		var way_y := 1 if direction.y > 0 else 3
		# The edges past the corner: from the x neighbour going y, from the
		# y neighbour going x.
		var beyond_x: int = _edges.get(Vector3i(x + direction.x, y if direction.y > 0 else y - 1, Terrain.SOUTH), Terrain.Edge.OPEN)
		var beyond_y: int = _edges.get(Vector3i(x if direction.x > 0 else x - 1, y + direction.y, Terrain.EAST), Terrain.Edge.OPEN)
		var step := PATH_STEP_OPEN
		if sides[way_x] == Terrain.Edge.DOOR or sides[way_y] == Terrain.Edge.DOOR \
				or beyond_x == Terrain.Edge.DOOR or beyond_y == Terrain.Edge.DOOR:
			step = PATH_STEP_ASK
		elif not _floor.has(from + direction) or level_with[way_x] == 0 or level_with[way_y] == 0 \
				or height_step(from, direction) != 0 \
				or sides[way_x] == Terrain.Edge.WALL or sides[way_y] == Terrain.Edge.WALL \
				or beyond_x == Terrain.Edge.WALL or beyond_y == Terrain.Edge.WALL:
			step = PATH_STEP_BLOCKED
		_grid_steps[base + way] = step + 1


## _grid_rect and _grid_steps worked out, if not yet, and find_path's own
## arrays as big as this zone's grid.
func _ensure_grid() -> void:
	if _grid_rect.size != Vector2i.ZERO:
		return
	var low := Vector2i.ZERO
	var high := Vector2i.ZERO
	var first := true
	for cell: Vector2i in _floor:
		low = cell if first else low.min(cell)
		high = cell if first else high.max(cell)
		first = false
	_grid_rect = Rect2i(low - Vector2i.ONE, high - low + Vector2i(3, 3))
	var cells := _grid_rect.size.x * _grid_rect.size.y
	_grid_steps = PackedByteArray()
	_grid_steps.resize(cells * 8)
	if _search_opened.size() < cells:
		_search_opened.resize(cells)
		_search_closed.resize(cells)
		_search_cost.resize(cells)
		_search_from.resize(cells)
		_search_order.resize(cells)


## Cheapest possible cost between two tiles on an empty grid.
func _path_heuristic(a: Vector2i, b: Vector2i) -> int:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	var diagonals := mini(dx, dy)
	return diagonals * PATH_DIAGONAL_COST + (maxi(dx, dy) - diagonals) * PATH_STEP_COST


## True if terrain alone forbids stepping from [param from] in [param direction]:
## the destination is not floor, the edge between is a wall (or a closed door
## and the stepper does not open doors), or, for a diagonal, either
## orthogonal neighbour is not floor or any of the four edges around that
## corner is shut: no cutting a wall corner. With [param heights] (walking),
## a ledge up or down too: only a stair joins two heights. Entities
## standing there do not count.
func _terrain_blocks_step(from: Vector2i, direction: Vector2i, opens_doors := false, heights := true) -> bool:
	var to := from + direction
	if not is_walkable(to):
		return true
	if heights and height_step(from, direction) != 0:
		return true
	if direction.x == 0 or direction.y == 0:
		return edge_blocks(from, direction, opens_doors)
	var via_x := Vector2i(direction.x, 0)
	var via_y := Vector2i(0, direction.y)
	if not is_walkable(from + via_x) or not is_walkable(from + via_y):
		return true
	return edge_blocks(from, via_x) or edge_blocks(from + via_x, via_y) \
			or edge_blocks(from, via_y) or edge_blocks(from + via_y, via_x)


## _terrain_blocks_step(from, direction, opens_doors) (heights counted),
## the same answer, read from find_path's step cache (_path_step) where it
## settles it (perf: a monster's step asked it twice, terrain_step_open's
## and _shift's): a step it marks open is open, a straight one it marks
## blocked is blocked, a door edge straight through is open to one who
## opens doors; anything else (a diagonal it blocks, which it may for a
## cliff by a corner the step itself allows, one past a door, a door for
## one who doesn't open them, a cell off its grid) is asked in full.
func _step_blocked(from: Vector2i, direction: Vector2i, opens_doors := false) -> bool:
	var way := DIRECTIONS.find(direction)
	if way >= 0:
		_ensure_grid()
		if _grid_rect.has_point(from) and _grid_rect.has_point(from + direction):
			var step := _path_step(from, way)
			if step == PATH_STEP_OPEN or step == PATH_STEP_DOOR and opens_doors:
				return false
			if step == PATH_STEP_BLOCKED and way < 4:
				return true
	return _terrain_blocks_step(from, direction, opens_doors)


func _alive(entity: Variant) -> bool:
	return is_instance_valid(entity) and entity.spawned


## Whether a door, a dropped hit or a push that moved nothing is logged
## when [param by] does it: a player's or a companion's, yes; a monster's,
## no (a crowd's blows on a player too heavy to shift, its doors, were
## lines a tick on a busy server, slow to write and of no use). A push that
## moves something is logged whoever does it.
func _logs_for(by: GridEntity) -> bool:
	return by is Player or by is Companion


## How many lines _log has written (tests check a fight among monsters
## writes none).
var logged := 0
## The last line _log wrote (544 amended (2): tests read the hurt line).
var last_log := ""
## The last LOG_KEEP lines _log wrote, oldest first (392 amended (9): a test
## reads every line of a step, not only its last).
var recent_logs: Array[String] = []
const LOG_KEEP := 32


func _log(message: String) -> void:
	logged += 1
	last_log = message
	recent_logs.append(message)
	if recent_logs.size() > LOG_KEEP:
		recent_logs.pop_front()
	print("[tick %d] %s" % [tick, masked(message)])


## [param message] as the journal prints it (279 amended (4)): each companion
## of this zone named in it, by her node's name or her label, as a whole word
## ("Ash" never in "Ashen"), becomes her tag, Companion.tag(her player's id), the
## per-boot "#n" 279 amended (3) gives her. Made only as a line is printed:
## last_log and recent_logs keep the line as written, which tests read. The
## names' pattern is made again only when the zone's companions change. Her
## list is the mask's own (_mask_companions), walked from _entities when a
## body comes or goes (_roster_changed): the sim's lazy roster (_take_roster)
## is never filled by a line logged mid-step (the coordinator's condition).
## 284 amended (3) (TASK 9, the coordinator's call of 2026-11-19): each
## companion staying in a town (a worker "companion:<name>" in production,
## in this zone or not) the same way, her name and her worker id's
## "companion:<name>", as Production.log_name gives her (her player's tag),
## the list read again when production's roster moves; then any whole player
## id of Net.new_uuid's form (any case) as Companion.tag of it as held (one
## key, one tag); an id of another shape is not caught here. A backstop
## behind the printers' own tags: a printer handed a player's id tags it
## itself (Stockpile.log_name, Production.log_name, Companion.tag).
func masked(message: String) -> String:
	if not _mask_current:
		_mask_companions = []
		for entity in _entities:
			if entity is Companion:
				_mask_companions.append(entity)
		_mask_current = true
	var tags: Dictionary[String, String] = _staying_tags()
	if not _mask_companions.is_empty():
		tags = tags.duplicate()  # The staying list is kept till the roster moves: added to only in a copy.
	for each in _mask_companions:
		if is_instance_valid(each):
			var tag := Companion.tag((each as Companion).keeper_id)
			for name_of: String in [String(each.name), each.label]:
				if not name_of.is_empty():
					tags[name_of] = tag
	var out := message
	if not tags.is_empty():
		var key := "|".join(tags.keys())
		if key != _mask_key:
			_mask_key = key
			_mask_pattern = mask_pattern(tags)
		out = mask_line(message, tags, _mask_pattern)
	return mask_ids(out)


## [param message] with each whole player id (Net.new_uuid's form, any
## case) as Companion.tag of it as held, never lower-cased: one key, one tag
## (284 amended (3)).
static func mask_ids(message: String) -> String:
	if message.length() < 36:
		return message
	var ids := _PLAYER_ID.search_all(message)
	var out := message
	for i in range(ids.size() - 1, -1, -1):
		out = out.substr(0, ids[i].get_start()) + Companion.tag(ids[i].get_string()) + out.substr(ids[i].get_end())
	return out


## Whether [param text] is a whole player id, Net.new_uuid's form, any case
## (284 amended (3)): Stockpile.log_name's test of a ledger's by.
static func is_player_id(text: String) -> bool:
	return text.length() == 36 and _PLAYER_ID.search(text) != null


## The companions staying in towns, by name, each her tag (284 amended (3)):
## production's workers "companion:<name>", read again when its roster or an
## origin changes (Production.workers_rev).
func _staying_tags() -> Dictionary[String, String]:
	if production == null:
		return {}
	if _staying_at != production.workers_rev or _staying_of != production:
		_staying_at = production.workers_rev
		_staying_of = production
		_staying.clear()
		for id in production.worker_ids():
			if id.begins_with("companion:") and id.length() > 10:
				_staying[id.substr(10)] = production.log_name(id)
	return _staying


var _mask_key := ""
var _mask_pattern: RegEx = null
var _mask_companions: Array[GridEntity] = []
var _mask_current := false
var _staying: Dictionary[String, String] = {}
var _staying_at := -1
var _staying_of: Production = null
## A player's id as Net.new_uuid makes it, as a whole word.
static var _PLAYER_ID := RegEx.create_from_string("(?i)(?<![0-9a-f-])[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}(?![0-9a-f-])")


## The pattern that finds any of [param tags]' names as a whole word.
static func mask_pattern(tags: Dictionary[String, String]) -> RegEx:
	var names: PackedStringArray = []
	for name_of: String in tags:
		names.append(MindLog._escaped(name_of))
	return RegEx.create_from_string("(?<![\\w])(%s)(?![\\w])" % "|".join(names))


## [param message] with each whole-word name of [param tags] (found by
## [param pattern], mask_pattern's) put as its tag.
static func mask_line(message: String, tags: Dictionary[String, String], pattern: RegEx) -> String:
	var out := ""
	var at := 0
	for found in pattern.search_all(message):
		out += message.substr(at, found.get_start() - at) + tags[found.get_string(1)]
		at = found.get_end()
	return message if at == 0 else out + message.substr(at)


## [param entity] as a server line names it (392 amended (9), the
## coordinator's standing rule: a line the box prints never carries a
## player's name or id): "a player", "a companion", a creature by its kind
## word ("a robber", "the old grey"), else "someone".
static func plain_name(entity: GridEntity) -> String:
	if entity is Player:
		return "a player"
	if entity is Companion:
		return "a companion"
	if entity is Monster:
		var word := kind_word(str(entity.spawn_spec.get("kind", "")))
		return word if word.begins_with("the ") else "a " + word
	return "someone"


## How long fire or bleeding on one body is gathered into one hurt line
## (544 amended (2): release's box journal, a line a tick otherwise).
const HURT_FOLD_TICKS := 10
## Fire and bleeding gathered for their hurt line: "<instance id>|<cause>" to
## {target, cause, by, total, began, last} (544 amended (2)).
var _hurt_folds: Dictionary = {}


## A hurt line (544 amended (2)): what [param target], a player or a
## companion, lost and to what, so a downing never comes unexplained
## (playtest's Hollowfell sneak, wind-up 0, wrote nothing). A blow, a shot
## or an impact is told as it lands; fire and bleeding are gathered over
## HURT_FOLD_TICKS into one line. The downed bleeding out (&"bled") is
## the downed line's business, not this.
func _log_hurt(target: GridEntity, lost: int, source: GridEntity, cause: StringName) -> void:
	if lost <= 0 or cause == &"bled" or not _logs_for(target):
		return
	if cause == &"fire" or cause == &"bleed":
		var key := "%d|%s" % [target.get_instance_id(), cause]
		if not _hurt_folds.has(key):
			_hurt_folds[key] = {"target": target, "cause": cause, "by": "", "total": 0, "began": tick, "last": tick}
		var fold: Dictionary = _hurt_folds[key]
		fold["total"] = int(fold["total"]) + lost
		fold["last"] = tick
		if is_instance_valid(source):
			fold["by"] = source.name
		if target.hp == 0:
			_flush_hurts(target)
		return
	var with := ""
	if is_instance_valid(source) and wielded(source) != "":
		with = ", " + wielded(source)
	_log("hurt: %s loses %d to %s (%s%s), hp %d/%d" % [target.name, lost, _cause_label(source, cause), cause, with, target.hp, target.max_hp])


## Who or what a hurt or downed line names as the cause: the source's
## name, else the cause itself ("fire").
func _cause_label(source: GridEntity, cause: StringName) -> String:
	return source.name if is_instance_valid(source) else str(cause)


## The gathered fire and bleeding (544 amended (2)) told: those due
## (HURT_FOLD_TICKS since they began), or all of [param only]'s at once
## (it went down or died).
func _flush_hurts(only: GridEntity = null) -> void:
	if _hurt_folds.is_empty():
		return
	for key: String in _hurt_folds.keys():
		var fold: Dictionary = _hurt_folds[key]
		var target: Variant = fold["target"]
		var gone := not is_instance_valid(target)
		if not gone and only != null and target != only:
			continue
		if not gone and only == null and tick - int(fold["began"]) < HURT_FOLD_TICKS:
			continue
		_hurt_folds.erase(key)
		if gone:
			continue
		var body := target as GridEntity
		var what: String = fold["by"] if str(fold["by"]) != "" else str(fold["cause"])
		var span := float(int(fold["last"]) - int(fold["began"]) + 1) / float(TICK_RATE)
		_log("hurt: %s loses %d to %s over %.1f s, hp %d/%d" % [body.name, int(fold["total"]), what, span, body.hp, body.max_hp])
