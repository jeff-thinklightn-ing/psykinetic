class_name Heel
extends RefCounted
## Walking at someone's heel (decision 485): a companion's following (381,
## 391) cut out of Companion, so a body with no mind of hers (npc's escorted
## resident) walks with a player the same way. One per follower: follow()
## once a tick. The leader may go a few cells before she moves; she then
## makes for their heel (cell), the path found afresh every step, and once
## they stand stops there, or within STOP of them and not ahead. In a
## doorway, or across a building's walls from them, she moves however near.
## She keeps out of the cells the leader is walking into (keep_clear), keeps
## her heel cell while it serves rather than picking it again each tick,
## and walks the pulled line (678, companions' side).

## How far the leader gets before she sets off, and how close she comes
## when no heel cell is free.
const START := 3
const CLOSE := 1
## Where a follow stops (381): within this of the leader, behind their
## facing. While they walk (moved within WALKING_TICKS) she keeps on for
## the cell just behind them instead of stopping.
const STOP := 2
const WALKING_TICKS := 12
## How long after a step's end the leader still counts as walking on
## (travel, keep_clear): a held key's next step is due by then.
const WALK_ON_TICKS := 3
## How far ahead along a free leader's velocity his next cells are read
## (free_cells, 688): two cells, about what he walks in the ticks she needs
## to step aside.
const FREE_AHEAD := 2.0
## How long after the leader's last step ends she waits on their
## footsteps before closing in to their heel (a stop, then a turn straight
## back, walked into her as she came up).
const SETTLE_TICKS := 6
## How many of the leader's footsteps are kept (_trail).
const TRAIL_KEPT := 4
## A heel goal found with no way (the leader across water, behind a locked
## door, on a roof): she asks for a way again only after NO_WAY_TICKS, and
## passes that cell over for NO_WAY_KEPT (685 amended): each unanswered
## search walked the whole zone, every tick.
const NO_WAY_TICKS := 20
const NO_WAY_KEPT := 100
const NONE := Vector2i(-1, -1)
## The cells _aside's one-step search closes at most (685): a one-step way
## lies within the 7 by 7 round her.
const ASIDE_SEARCH_TILES := 49

## How far the leader gets before she sets off (START; a companion's bond
## moves it, decision 555).
var start := START
## Her step paced to her leader's (485 amended (2); Jeff, 11-11: "when a
## companion follows they don't follow smoothly"): on, a step onto the
## footstep of his next to her takes the time he takes to cross a cell,
## not her own quicker step's, so she never reaches his footstep early and
## stands a tick (the skip); any other step (catching up, a step aside) her
## own pace. What slows her own step
## (her load, winded, the ground) still does: the pace sets only her
## move_ticks, never under her own (base_ticks). A body whose move_ticks the
## client knows (Companion replicates it) sets paces; npc's escorts keep
## their own.
var paces := false
var base_ticks := -1.0
## Her fall-in (485 amended (7); the coordinator's TASK 13, from the stands
## counted while her player jogs on): on, while he walks on, has come by her
## this walk (_passed; a plain follow is main's, cell for cell) and she is behind
## his centre along his heading, her own cell is no footstep she has arrived
## at; she sets off onto his nearest footstep (the cell a cell back from him)
## when it is a step from her and ahead of her, that one step stretched (_pace)
## so she reaches it as he comes STOP off it. Where none is (on a diagonal pass
## the one ahead of her is the cell level with her he still holds), she still
## stands at "arrived" after K2's stay-put ends, about 0.4 s: not mended here.
## Companion sets it; anything else on a Heel (npc's escorts) follows as before.
var falls_in := false
## Her stretched fall-in step never slower over the ground than this, m/s (the
## client's cell a metre), whatever slows her step (her load, the ground, a
## slant): over every person's jog-to-walk drop (at most 1.64 m/s, client3d's
## gaits at the tallest stature), so the one long step is drawn in her jog, not
## a walk for a cell. A step of hers already slower than it is not stretched.
const FALL_IN_SPEED := 2.0
## Her paced step time against his while she has fallen more than STOP + 1
## behind him (task 4): a little quicker, never under her own (base_ticks).
const CATCH_UP := 0.9
## Her close-in step onto his last cell (TASK 101, _close_step) only while he walks at this share of his
## walk's pace or more: a walk's end slows him (a route's last cell), and stepping then ended her a cell off him.
const CLOSE_IN_PACE := 0.8
## The tick follow last set her pace (Companion._sim_tick unpaces once it is stale).
var paced_tick := -1
## She has set off after the leader and not yet closed in.
var catching_up := false
var _leader_at := NONE
var _leader_moved := -1000
## The heel cell she makes for, kept while it serves (678, companions' side).
var _goal := NONE
## The leader's last cells, newest first, a step apart (their footsteps).
var _trail: Array[Vector2i] = []
## Her goal is one of their footsteps (_footstep), dropped when they stop.
var _on_trail := false
## This tick she falls in (falls_in: he walks on, she behind his centre), and
## the footstep she falls in on (NONE if none), the one step _pace stretches.
var _falling := false
var _fall_goal := NONE
## He has come by her this walk (her fall-in only then): she was level with or
## ahead of his centre while he walked on, kept till he stops walking on. A
## plain follow, she behind him from the start, never falls in: she keeps to
## his footsteps (the coordinator's TASK 13, job 2); at his shoulder (485 amended
## (10)) his last one, and his stop ends her beside it (_stop_side), never on the
## cell straight behind him where she can be beside.
var _passed := false
## Her cell, and the one she held before it (her fall-in never goes straight
## back onto that one within FALL_IN_BACK_TICKS of leaving it, nor ever while
## it is no nearer him than hers).
var _her_at := NONE
var _her_left := NONE
## A step of hers straight back onto the cell she left within this many ticks
## reads as a bounce (678, Jeff: "she catches up into the same tile and bounces
## off"; companion_test's BOUNCE_TICKS): her fall-in leaves that cell be.
const FALL_IN_BACK_TICKS := 6
## Her pace is a fall-in step's stretch, for that one step: her own again once it ends.
var _stretched := false
## Stepped aside for a leader setting off through her cell (678 amended
## (2)): till she is on their trail, or they stop, any footstep of theirs
## (their last too) as near them as she is serves, so she falls in behind
## them as they pass, not a stand till they are START off. It ends too the
## tick their way turns back on the one they set off on (_rejoin_way): one
## coming back at her is in her path again.
var _rejoin := false
var _rejoin_way := Vector2i.ZERO
## He moves on away from her this tick (TASK 101): his last cell, the one a cell back from him, is a
## footstep she may take, so she sets off with his first cell, not standing till his second. Since 485
## amended (10) every step, not her first only: she walks on his last cell, the heel's "cell just behind"
## him (a cell further back, as before, held her two footsteps back the whole walk), and his stop ends her
## on the cell beside it (_stop_side), not straight behind him.
var _close_in := false
## Her side of his way (485 amended (10)): +1 his left, -1 his right, 0 not yet taken. Taken when and as the
## client's ride takes its lane (655 amended (5)), so the stop goes out on the side she is drawn on: at her first
## step after he sets off that heads his way, from the cell she steps from: hers if it lies SIDE_PICK or more
## off his line, else his left (the stop sheet: taken as he set off, from her cell off his line before she
## fell in, it was the other side from the drawn lane and she slid across behind him). His stop ends her on
## the cell beside his last footstep on it (_stop_side); not taken, his left.
var _side := 0
const SIDE_PICK := 0.2
## How long he stands after his last step's end before she takes the cell beside his last footstep
## (_stop_side, 485 amended (10)): longer than a click walk's stands at its route's cells (689 amended
## (15): up to 1.5 s, and a 0.48 s frame on it), so a stand mid-walk leaves her on his footsteps, never
## a step aside and back.
const BESIDE_TICKS := 25
## The cell at his shoulder she is on her way to (_stop_side), kept till she is on it or he walks on:
## from two footsteps back it is two steps, the first onto no footstep of his.
var _beside := Vector2i(-1, -1)
## The tick he last set off from a stand (moving after not moving; TASK 101), and whether he moved last tick.
var _his_start := -1
var _he_moved := false
## Goals found with no way, each to the tick it may be tried again, and the
## tick before which she asks for no way at all (685 amended).
var _no_way: Dictionary[Vector2i, int] = {}
var _no_way_until := -1
## Ways asked for (step's searches), for tests and benches.
## Her player's way kept clear (972, heelway; the coordinator's approval of
## 11-17 and its call of 12-10, TASK 38). A way is a door (a niche's slab
## among them) or a level link; its mouth the cell in front of it on his side
## (a door's edge cell on his side, the cell beside a link he steps from).
## A way is his for WAY_KEPT_S after he opens or closes it, walks through it
## or arrives by it, while he stays within WAY_NEAR of its mouth; and while
## he stands, the first way within WAY_AHEAD cells ahead along his facing.
## She stops on neither the mouth, nor the ring of WAY_RING round it, nor
## (while he stands) the line from him to it: she may cross them, never stand
## there (the press at a way finds the way, not her). First figures (term 3):
## the joined look through ui-design settles them.
const WAY_KEPT_S := 30.0
const WAY_NEAR := 5
const WAY_AHEAD := 4
const WAY_RING := 1
## Whether this follower keeps her player's way clear (a companion's; npc's
## escorted residents walk as before).
var keeps_ways := false
## Whether she is in a fight (Companion.fight_roused: a roused foe within
## COMBAT_RANGE of either of them): the way rule gives way wholly then
## (972's term 1), and she stands where the fight puts her.
var fighting := Callable()
## His way: {"door": edge key} or {"link": cell}, and "until", a tick.
var _way := {}
## The open state of each door within WAY_NEAR + 2 of him last tick.
var _doors_seen: Dictionary[Vector3i, bool] = {}

static var searches := 0
## A goal this far or farther is walked on a kept route (step): the box
## spent 55 to 507 ms a tick searching the whole way afresh each step as
## Pip walked 130 cells back across the wilds (decision 704).
const FAR := 12
## A failed search is not asked again for this long while neither the
## body nor its goal has moved (704).
const NO_ROUTE_TICKS := 20
## The cells step's search closes at most (818 amended, perf's bound for
## residents applied to her): unbounded, a goal walled off from her searched
## the whole zone (about 1.5 s on the wilds) before giving up. Sized from her
## walks across whole maps (path_bound_test _test_companion_walks): the
## winding wilds and hills need up to 24000 for their longest (over 120 cells
## apart), Umbrage, the forest and the foothills 8000, the castle 2000.
const STEP_SEARCH_TILES := 24000
## The cells follow's search closes at most for a goal nearer than FAR
## (step's near; 818 amended (2)): her heel cell is a few cells off, and
## one walled off from her (a cell in the house her player stands in the
## door of) was searched to STEP_SEARCH_TILES before giving up, 660 to 760
## ms a tick on a desktop and 1020 on a laptop, every player's tick stalled.
## A way round a house closes a few hundred; past this she steps toward
## him instead, and a goal FAR off is searched in full.
const FOLLOW_SEARCH_TILES := 1000
## Kept routes by body (instance id): {goal, at, path (the cells still to
## walk)}; failed searches: {from, goal, until}.
static var _routes := {}
static var _failed := {}


## One tick of [param body] following [param leader]: still, or one step
## for their heel. A leader gone stops it.
func follow(body: GridEntity, leader: GridEntity) -> void:
	if leader == null or not is_instance_valid(leader) or not leader.spawned:
		catching_up = false
		return
	if _stretched and World.tick >= body.step_until:
		_stretched = false
		unpace(body)
	if body.tile != _her_at:
		_her_left = _her_at
		_her_at = body.tile
		if _side == 0 and _he_moved and _her_left != NONE and Vector2(body.tile - _her_left).dot(_heading(leader)) > 0.001:
			_side = side_of(_her_left, leader)
	var distance := World.distance(body.tile, leader.tile)
	if distance >= start and not catching_up:
		catching_up = true
	if paces:
		paced_tick = World.tick
	if keeps_ways:
		_note_way(leader, _leader_at)
	if leader.tile != _leader_at:
		if _leader_at != NONE and World.distance(_leader_at, leader.tile) == 1:
			_trail.push_front(_leader_at)
			_trail.resize(mini(_trail.size(), TRAIL_KEPT))
		else:
			_trail.clear()  # A jump (a link, a respawn): no footsteps to follow.
		_leader_at = leader.tile
		_leader_moved = World.tick
	var he_moves := moving(leader)
	if he_moves and not _he_moved:
		_his_start = World.tick
		_side = 0
	_he_moved = he_moves
	if not catching_up and sets_off_with(body, leader):
		catching_up = true
	# In a doorway, or on the other side of a building's walls from the
	# leader (they went in, or out): she moves, however near (391).
	var astray := Companion.door_cells().has(body.tile) or Companion._inside_of(body.tile) != Companion._inside_of(leader.tile)
	if astray:
		catching_up = true
	# He has come by her (her fall-in's only case): walking on, he had her
	# level with or ahead of his centre; held till he stops walking on.
	if not falls_in or astray or not walking_on(leader):
		_passed = false
	elif moving(leader) and (Vector2(body.tile) - World.body_centre(leader)).dot(_heading(leader).normalized()) >= -0.001:
		_passed = true
	if not catching_up:
		_goal = NONE
		# Settled, and his held line or order runs through her cell: she steps
		# aside at once, else stays and his step swaps them (678, companions'
		# side, amended; ui's bench: his straight line fell to a route round her).
		var clear := keep_clear(leader)
		var off_ways := _with_ways(clear, leader)
		if clear.has(body.tile):
			# Setting off through her, a cell within 90 degrees of his way (678
			# amended (3)): stepped aside behind him she walked back to the cell he
			# set off from to rejoin; walled round, any cell out of his way.
			# Off his way's mouth too where she can (972).
			var aside := _aside(body, leader, off_ways, walking_on(leader))
			if aside == NONE:
				aside = _aside(body, leader, off_ways)
			if aside == NONE:
				aside = _aside(body, leader, clear, walking_on(leader))
			if aside == NONE:
				aside = _aside(body, leader, clear)
			if aside != NONE:
				_pace(body, leader, NONE)
				step(body, aside, false, leader)
				# Out of the way of a player setting off through her cell, she is
				# following: she lets him by (the stay-put rule below) and falls in on
				# his footsteps, no stand till he is the start band off (678 amended
				# (2); ui-design's jog takes stood her 0.6 s at the start). He is
				# walking from now, though his cell is still the one he set off
				# from: else, not walking, she settled again on her first heel cell.
				if walking_on(leader):
					catching_up = true
					_leader_moved = World.tick
					_rejoin = true
					_rejoin_way = travel(leader)
			return
		# Settled on his way's mouth, its ring or his line to it (972): he opened
		# a door beside her, turned to face one, came through one by her. She
		# sets off for a heel cell off it at once (below), not a stand there.
		# Settled on a footstep of his at his shoulder (485 amended (10); at 2:1 often two back): once he has
		# stood BESIDE_TICKS, she sets off for the cell beside his last (below), not a stand behind him.
		var to_side := falls_in and (_trail.has(body.tile) or _beside != NONE) and World.tick > leader.step_until + BESIDE_TICKS \
				and not [NONE, body.tile].has(_stop_side(body, leader, off_ways))
		if not to_side and (off_ways.size() == clear.size() or not off_ways.has(body.tile)):
			return
		catching_up = true
	var walking := World.tick - _leader_moved <= WALKING_TICKS
	if _rejoin and (not walking_on(leader) or _trail.has(body.tile) or Vector2(travel(leader)).dot(Vector2(_rejoin_way)) < 0.0):
		_rejoin = false
	var way := travel(leader)
	var clear := keep_clear(leader)
	var ways := way_cells(leader)
	# Cells found with no way lately are passed over as goals (685 amended),
	# and his way's (972): never a goal, though she may cross them.
	var avoid := _with_ways(clear, leader)
	if not _no_way.is_empty():
		avoid = avoid.duplicate()
		for at: Vector2i in _no_way.keys():
			if World.tick >= _no_way[at]:
				_no_way.erase(at)
			else:
				avoid[at] = true
	# Beside her walking leader and out of their way she stays put while
	# they go by (a turn back toward her): no step round to their new back
	# and straight back again (678, companions' side). Only while they come
	# toward or past her (485 amended (2)): one walking away from her she
	# follows on their footsteps.
	if walking and not astray and distance <= CLOSE and not clear.has(body.tile) and not ways.has(body.tile) and ahead_of(body.tile - leader.tile, way) >= 0:
		return
	# Walking on, she makes for their footsteps, so she goes along the line
	# they walk (Jeff on v0.1.179: "Pip now does zig zag run behind me");
	# else a heel cell, kept while it serves.
	_falling = falls_in and _passed and not astray and moving(leader) \
			and (Vector2(body.tile) - World.body_centre(leader)).dot(_heading(leader).normalized()) < -0.001
	_close_in = falls_in and moving(leader) and (Vector2(body.tile) - World.body_centre(leader)).dot(_heading(leader).normalized()) < -0.001
	var footstep := _footstep(body, leader, avoid) if walking_on(leader) else NONE
	_fall_goal = footstep if _falling else NONE
	# He stopped with her on his footsteps (485 amended (10), Companion's Heel only): once he has stood
	# BESIDE_TICKS, the cell beside his last one on her side, at his shoulder, not straight behind him;
	# where it is shut, as before. (A free body's footstep she stands on is kept with _on_trail off, and a
	# settled one sets off again for this, above.)
	if walking_on(leader) or body.tile == _beside:
		_beside = NONE
	var beside := _stop_side(body, leader, avoid) if falls_in and footstep == NONE and (_on_trail or _trail.has(body.tile) or _beside != NONE) and World.tick > leader.step_until + BESIDE_TICKS and not clear.has(body.tile) else NONE
	if footstep != NONE:
		_goal = footstep
		_on_trail = true
	elif clear.has(body.tile):
		_goal = _aside(body, leader, clear, _rejoin)  # In their way: a step aside, not round them.
		if _goal == NONE and _rejoin:
			_goal = _aside(body, leader, clear)
		_on_trail = false
	elif beside != NONE:
		_goal = beside
		_beside = beside
		_on_trail = false
	elif _on_trail and World.tick <= leader.step_until + SETTLE_TICKS and _serves(_goal, body, leader, way, avoid):
		pass  # Stopped a moment ago: a turn straight back may come; she waits a cell back.
	elif _on_trail and World.free_body(leader) and _serves(_goal, body, leader, way, avoid):
		# A free body sets off any way at any tick (688): a footstep that
		# serves is kept, not left for a cell nearer he may walk into.
		_on_trail = false
	elif _on_trail or not _serves(_goal, body, leader, way, avoid):
		# They stopped (or a footstep went): their heel, a cell nearer.
		_goal = cell(body, leader, avoid, way)
		if _goal == NONE and not ways.is_empty():
			_goal = cell(body, leader, avoid, way, STOP + 1)  # His way's ring fills his heel: a cell further (972).
		if _goal == NONE and ways.has(body.tile) and not walking_on(leader):
			_goal = _off_ways(body, leader, avoid)  # A 1-wide passage (every cell a gap): the nearest off it.
		_on_trail = false
		# Rejoining, no heel cell back toward where he set off from (678 amended
		# (3)): she waits for a footstep of his ahead of her. Nor a cell he has
		# yet to cross: aside, she stays clear till he is past.
		if _rejoin and _goal != NONE and (not _with(body, leader, _goal) or _yet_to_cross(leader, _goal)):
			_goal = NONE
	var heel := _goal
	if _rejoin and heel == NONE and not astray:
		return
	var ahead := ahead_of(body.tile - leader.tile, way) > 0
	if body.tile == heel:
		if not walking:
			catching_up = false
		return
	# Within STOP and not ahead she stands where she is, but for the cell at his shoulder (485 amended (10)).
	if not walking and not astray and not ways.has(body.tile) and (distance <= STOP and not ahead or heel == NONE and distance <= STOP) \
			and (beside == NONE or heel != beside):
		catching_up = false
		return
	if World.tick < _no_way_until:
		return  # No way a moment ago: she waits before asking again (685 amended).
	_pace(body, leader, heel)
	var went := true
	if heel != NONE:
		went = step(body, heel, false, leader, true)
	elif distance > CLOSE and (ways.is_empty() or ways.has(body.tile) or walking_on(leader)):
		# None free: as close as she can get; one that cannot get closer waits.
		# Off his way's cells with none free while he stands, she waits where
		# she is (972); he walking on, she follows as ever (its term 2).
		went = step(body, leader.tile, true, leader, true)
	if not went and heel != NONE and distance > CLOSE:
		# No way to that cell (one in the house he stands in the door of):
		# passed over, and this tick a step toward him, not a pause (818
		# amended (2)).
		_no_way[heel] = World.tick + NO_WAY_KEPT
		_goal = NONE
		_pace(body, leader, NONE)
		if step(body, leader.tile, true, leader, true):
			return
	if not went:
		_no_way_until = World.tick + NO_WAY_TICKS
		if heel != NONE:
			_no_way[heel] = World.tick + NO_WAY_KEPT  # Next time the next-best heel cell.
		_goal = NONE


## [param body]'s step time for a step toward [param goal] (paces, 485
## amended (2), every step on his trail since task 4): any step of hers toward a footstep
## of his (_trail) while [param leader] walks on, the time he takes to cross a cell
## (CATCH_UP of it while she is more than STOP + 1 behind him)
## (World.step_ticks his way, a free body's slant at root two, not the
## grid's DIAGONAL_TICK_SCALE), as her move_ticks for her step's way
## (over what her own load, state and ground make of it), never under her
## base_ticks; else her base_ticks. A cell of his trail a step of hers:
## by ground speed instead, a slant step of hers onto his straight line
## lagged (companion_test's following, 4 behind).
func _pace(body: GridEntity, leader: GridEntity, goal: Vector2i) -> void:
	if not paces:
		return
	if base_ticks < 0.0:
		base_ticks = body.move_ticks
	var want := base_ticks
	_stretched = false
	var way := Vector2i(signi(goal.x - body.tile.x), signi(goal.y - body.tile.y))
	# Every step for one of his footsteps while he walks on, not only the one
	# onto a footstep next to her (task 4, Jeff 11-17: "companion trails you
	# still in a zig zag"): a step for one two cells off went at her own
	# quicker pace, and she ran, then stood.
	if goal != NONE and _on_trail and walking_on(leader) and goal != body.tile:
		var his_way := travel(leader)
		var his := World.step_ticks(leader, his_way, leader.tile)
		if World.free_body(leader) and his_way.x != 0 and his_way.y != 0:
			his = his / World.DIAGONAL_TICK_SCALE * sqrt(2.0)  # A free body's slant crosses a cell in its straight time times root two.
		var hers := World.step_ticks(body, way, body.tile) / maxf(body.move_ticks, 0.0001)
		if goal == _fall_goal and World.distance(body.tile, goal) == 1 and World.distance(body.tile, leader.tile) <= STOP + 1:
			# Her fall-in (falls_in): the one step onto his nearest footstep ends on
			# the tick he is STOP off it, counted from where World.try_move starts it
			# (her last step's end, if under a tick ago): stretched only, never under
			# his pace (the trail's step below), never slower over the ground than FALL_IN_SPEED.
			var paced := maxf(base_ticks, his / maxf(hers, 0.01))
			var step_from := body.next_move_tick if World.tick - body.next_move_tick < 1.0 else float(World.tick)
			var step_end := ceilf(World.tick + _off_in(leader, goal, his) - 0.001)
			var slowest := Vector2(way).length() / (FALL_IN_SPEED * World.TICK_DT) / maxf(hers, 0.01)
			# At his shoulder (485 amended (10)) quicker too, to CATCH_UP of his pace: every step of a
			# walk he passed her on is a fall-in, and stretched only it held her two back.
			var quickest := paced * CATCH_UP if shoulder() else paced
			want = clampf((step_end - step_from) / maxf(hers, 0.01), quickest, maxf(paced, slowest))
			_stretched = want > paced + 0.001
		elif shoulder() and not _trail.is_empty() and goal == _trail[0] and World.distance(body.tile, goal) == 1:
			# At his shoulder (485 amended (10)): her step onto his last cell ends on the tick he
			# leaves his own (_off_in: his next footstep is hers then), within CATCH_UP of his pace
			# either way, so she walks a footstep back with no stand between steps, and a late
			# set-off's lag closes a step at a time (at his pace alone it held: heel_test's
			# shoulder row). Counted from where World.try_move starts it, as the fall-in's.
			var paced := maxf(base_ticks, his / maxf(hers, 0.01))
			var step_from := body.next_move_tick if World.tick - body.next_move_tick < 1.0 else float(World.tick)
			var step_end := ceilf(World.tick + _off_in(leader, goal, his) - 0.001)
			want = maxf(base_ticks, clampf((step_end - step_from) / maxf(hers, 0.01), paced * CATCH_UP, paced / CATCH_UP))
		else:
			# Fallen behind (more than STOP + 1 off him): a little quicker than he
			# goes, so the gap closes evenly instead of a run and a stand. At his
			# shoulder (485 amended (10)) too whenever her goal is a footstep further
			# back than his last cell: so she closes onto it, never a run and a stand.
			if World.distance(body.tile, leader.tile) > STOP + 1 or shoulder() and _trail.find(goal) >= 1:
				his *= CATCH_UP
			want = maxf(base_ticks, his / maxf(hers, 0.01))
	if absf(body.move_ticks - want) > 0.001:
		body.move_ticks = want


## The ticks till [param leader], crossing a cell in [param his], is STOP off
## [param at] (her fall-in, falls_in): till he leaves the cell he holds (a free
## body's centre to FREE_HYSTERESIS past its cell's edge along his way, where
## World.free_cell gives him the next; a grid body's step to its next), then
## a cell's time each; 0 once he is. At his shoulder (485 amended (10)) her
## step onto his last cell (one off him) ends so: on the tick he leaves his own.
static func _off_in(leader: GridEntity, at: Vector2i, his: float) -> float:
	var d := World.distance(at, leader.tile)
	if d >= STOP:
		return 0.0
	var left := float(STOP - d - 1) * his
	if World.free_body(leader):
		var off := World.body_centre(leader) - Vector2(leader.tile)
		var way := travel(leader)
		var gone := -0.5
		if way.x != 0:
			gone = maxf(gone, off.x * signf(way.x))
		if way.y != 0:
			gone = maxf(gone, off.y * signf(way.y))
		return left + clampf(0.5 + World.FREE_HYSTERESIS - gone, 0.0, 1.0 + World.FREE_HYSTERESIS) * his
	return left + maxf(leader.next_move_tick - World.tick, 0.0)


## Whether [param leader] is moving now (her fall-in, falls_in): a step of
## his not ended a tick ago, not walking_on's WALK_ON_TICKS after it, so a
## stop is a stand at once.
static func moving(leader: GridEntity) -> bool:
	return World.tick <= leader.step_until + 1.0 and leader.step_velocity != Vector2.ZERO


## Whether [param body], settled within her start band, sets off with [param leader] now
## (TASK 101): a band no wider than START (a bond cooling or warmer: heel_start names only devoted, 2, and wary or colder, 5) and he moving on away from her
## (she behind his centre along his heading), once a footstep of his is hers to take (_footstep,
## his last cell a step ahead of her among them: settled beside him, she is still a cell off him after
## his first). The band alone stood her 0.3 to 0.8 s at each start while he walked off, two thirds of
## her stands while he moved (physics' follow101 tour, joined on v0.1.265); a wider band (wary or
## colder, 555) keeps it.
func sets_off_with(body: GridEntity, leader: GridEntity) -> bool:
	if not falls_in or start > START or not moving(leader) or (Vector2(body.tile) - World.body_centre(leader)).dot(_heading(leader).normalized()) >= -0.001:
		return false
	# Only to a footstep of his (_footstep, his last cell among them): set off with none, she made for a
	# heel cell off his line (companion_test's travel back, 4 ticks off it).
	_close_in = true
	var at := _footstep(body, leader, _with_ways(keep_clear(leader), leader))
	return at != NONE and at != body.tile


## Whether [param at], [param leader]'s last cell, is a step for [param body] closing in (TASK 101):
## one step ahead of her (_with), not one he has yet to cross, and he past his own cell's centre along
## his heading, leaving it, at CLOSE_IN_PACE of his walk or more (not slowing to a stop). Her first since
## he set off (_his_start) only, unless she walks at his shoulder (485 amended (10), shoulder()): then every
## step, so she walks on his last cell, the heel's "cell just behind" him, and his stop ends her beside it
## (_stop_side). (Before, every later step was his footsteps a cell further back, two behind him the
## whole walk, and a stop on any tick ended her STOP off him straight behind.)
func _close_step(body: GridEntity, leader: GridEntity, at: Vector2i) -> bool:
	var heading := _heading(leader).normalized()
	var later := body.last_step_tick >= _his_start
	if later and not shoulder() or at == body.tile or World.distance(at, body.tile) != 1 or not _with(body, leader, at) or _yet_to_cross(leader, at) \
			or not later and (World.body_centre(leader) - Vector2(leader.tile)).dot(heading) <= 0.0:
		return false
	var way := travel(leader)
	var straight := Vector2i(way.x, 0) if way.x != 0 else Vector2i(0, way.y)
	if straight == Vector2i.ZERO:
		return false
	return leader.step_velocity.length() * World.step_ticks(leader, straight, leader.tile) >= CLOSE_IN_PACE


## Whether she walks at his shoulder (485 amended (10); the coordinator's TASK 101 (1), companions' terms): a
## Companion's Heel (falls_in) with a start band no wider than START, sets_off_with's own gate (a bond cooling
## or warmer). Wary, sullen and apart (heel_start 5, 555) keep the trail and stop as before.
func shoulder() -> bool:
	return falls_in and start <= START


## The side of [param leader]'s way [param at] lies on (485 amended (10)), as the client's ride picks its lane
## (655 amended (5)): +1 his left, -1 his right; at's if it lies SIDE_PICK or more off his line, else his left.
static func side_of(at: Vector2i, leader: GridEntity) -> int:
	var heading := _heading(leader)
	if heading.length() < 0.001:
		return 1
	heading = heading.normalized()
	var off := (Vector2(at) - World.body_centre(leader)).dot(Vector2(heading.y, -heading.x))
	return -1 if off <= -SIDE_PICK else 1


## The cell she stops on beside [param leader]'s last footstep (485 amended (10), at his shoulder): the
## footstep's neighbour off his line on her side (_side): straight beside it for a straight last step, a
## cell behind him corner-wise; of a slant's two straight neighbours, hers, beside him. On that footstep
## herself after a straight last step, the cell beside him instead: a step forward and out, not one
## straight sideways (the stop sheet: a sidestep at the stop reads). NONE where it is
## shut (side_shut's rule, server side: not walkable, water, burning, a body's, a door's or a one-cell
## gap's (shut_cell), across a wall or door edge from the footstep, in [param avoid] (his way kept
## clear), on the other side of a building's walls from him), and when she does not walk at his
## shoulder or his last cell is no footstep a step from him: then the stop as before.
func _stop_side(body: GridEntity, leader: GridEntity, avoid: Dictionary) -> Vector2i:
	if not shoulder() or _trail.is_empty() or World.distance(_trail[0], leader.tile) != 1:
		return NONE
	var foot := _trail[0]
	var w := leader.tile - foot
	var left := Vector2i(w.y, -w.x) * (_side if _side != 0 else 1)
	var off := left
	if w.x != 0 and w.y != 0:
		off = Vector2i(w.x, 0) if w.x * left.x > 0 else Vector2i(0, w.y)
	var from := foot
	if off == left and body.tile == foot:
		from = leader.tile
	var at := from + off
	if at == leader.tile or avoid.has(at) or shut_cell(at) or World.is_burning(at) or World.is_water(at):
		return NONE
	if at != body.tile and not (World.is_walkable(at) and World.is_free(at)):
		return NONE
	if World.edge_kind(from, off) != Terrain.Edge.OPEN or Companion._inside_of(at) != Companion._inside_of(leader.tile):
		return NONE
	return at


## [param body] back on her own pace (485 amended (2)): she is not following.
func unpace(body: GridEntity) -> void:
	if base_ticks >= 0.0 and absf(body.move_ticks - base_ticks) > 0.001:
		body.move_ticks = base_ticks


## The nearest of [param leader]'s last cells (their footsteps) a cell back
## from them and within STOP that she may make for: out of their way
## ([param clear]), not a door's nor a gap's (shut_cell), on their side of a building's walls, and
## free or hers, nearer them than she is; NONE if none. A cell back, so a
## turn straight back does not walk into her. Their step due this tick and
## not yet taken counts as taken: she sets off with it, not a tick behind.
func _footstep(body: GridEntity, leader: GridEntity, clear: Dictionary) -> Vector2i:
	var lead := leader.tile
	var steps: Array[Vector2i] = _trail.duplicate()
	var next := next_cells(leader)
	var due := World.tick >= leader.next_move_tick and leader.last_step_tick != World.tick
	if due and not next.is_empty() and World.distance(next[0], leader.tile) == 1 and World.is_free(next[0]):
		lead = next[0]
		steps.push_front(leader.tile)
	# Falling in (falls_in), his nearest footstep too, and her own cell no
	# arrival: she goes on to his nearest, a cell back from him. Only in one
	# step (two off, a path to it starts off his line, so the one before it), and
	# never straight back onto the cell she has just left (a bounce).
	var open := _rejoin or _falling
	var fall_only := _falling and not _rejoin
	for i in range(0 if open or _close_in else 1, steps.size()):
		var at := steps[i]
		if World.distance(at, lead) > STOP:
			break
		if i == 0 and not open and not (shoulder() and at == body.tile) and not _close_step(body, leader, at):
			continue  # Closing in (TASK 101): his last cell only as one step ahead of her, never a goal two off (at his shoulder, hers once on it).
		if clear.has(at) or shut_cell(at) or Companion._inside_of(at) != Companion._inside_of(leader.tile):
			continue
		if fall_only and (i == 0 and World.distance(at, body.tile) > 1
				or at == _her_left and World.tick - body.last_step_tick <= FALL_IN_BACK_TICKS):
			continue
		# At his shoulder (485 amended (10)), falling in, not onto his line where his next footstep is a
		# cell she never stops on (a door's, a one-cell gap's) while he walks on: she would step off it
		# again for a heel cell beside the gap (companions' turn straight back past her at a gap).
		if fall_only and shoulder() and walking_on(leader) and shut_cell(steps[i - 1] if i > 0 else lead):
			continue
		if at == body.tile:
			if _falling:
				continue
			return at
		# Rejoining or falling in, only a footstep ahead of her (678 amended (3)):
		# not the cell he set off from, behind her once she stepped aside; nor one
		# he has yet to cross, an old footstep he walks back over (a tap back past her).
		if open and (not _with(body, leader, at) or _yet_to_cross(leader, at)):
			continue
		# Only one that brings her nearer them: none back onto their line
		# after a step aside, a cell no nearer. Falling in, never a cell no nearer
		# that she stepped aside from (on his line and off it again the next step).
		if World.is_walkable(at) and World.is_free(at) and (World.distance(at, lead) < World.distance(body.tile, lead)
				or _close_in and i == 0 and _close_step(body, leader, at)
				or open and World.distance(at, lead) <= World.distance(body.tile, lead) and not (fall_only and at == _her_left)):
			return at
	return NONE


## A step out of [param leader]'s way for [param body] standing in it: the
## free walkable cell next to her, within STOP of them and out of their way
## ([param clear]), never a door's nor a gap's (shut_cell), nearest them; NONE if none.
## [param forward] (678 amended (3), a leader setting off through her): only a step
## within 90 degrees of his way (_with), and of two as near him the one more along it.
static func _aside(body: GridEntity, leader: GridEntity, clear: Dictionary, forward := false) -> Vector2i:
	var best := NONE
	var heading := _heading(leader)
	for way: Vector2i in World.DIRECTIONS:
		var at := body.tile + way
		if clear.has(at) or World.distance(at, leader.tile) > STOP or shut_cell(at):
			continue
		if forward and not _with(body, leader, at):
			continue
		if not (World.is_walkable(at) and World.is_free(at)) or World.find_path(body.tile, at, false, null, ASIDE_SEARCH_TILES).size() != 1:
			continue
		var near := World.distance(at, leader.tile)
		if best == NONE or near < World.distance(best, leader.tile) \
				or forward and near == World.distance(best, leader.tile) and Vector2(way).dot(heading) > Vector2(best - body.tile).dot(heading) + 0.001:
			best = at
	return best


## Where [param leader] is heading (678 amended (3)): his step's own way while he
## walks on (a free body's slant as it is, not travel's rounding to a grid way),
## else the way he is pressed, else his facing.
static func _heading(leader: GridEntity) -> Vector2:
	if walking_on(leader):
		return leader.step_velocity
	if leader.free_way.length() > 0.001:
		return leader.free_way
	return Vector2(leader.facing)


## Whether [param body]'s step from her cell to [param at] heads within 90 degrees
## of where [param leader] is heading (678 amended (3); task 4: set off through, she
## stepped aside behind him and back onto the cell he set off from).
static func _with(body: GridEntity, leader: GridEntity, at: Vector2i) -> bool:
	return Vector2(at - body.tile).dot(_heading(leader).normalized()) >= -0.001


## Whether [param at] lies ahead of [param leader]'s centre along where he is
## heading while he walks on (678 amended (3); the second look: tapped back past
## her, she stepped aside and back onto an old footstep of his, his way ahead).
static func _yet_to_cross(leader: GridEntity, at: Vector2i) -> bool:
	return walking_on(leader) and (Vector2(at) - World.body_centre(leader)).dot(_heading(leader).normalized()) > 0.001


## Whether [param at] is a cell she never stops on of her own accord: a
## door's (Companion.door_cells) or a one-cell gap's (pinch).
static func shut_cell(at: Vector2i) -> bool:
	return Companion.door_cells().has(at) or pinch(at)


## Whether [param at] is a one-cell gap (391 amended; playtest: Rhea stood
## in the healer's hut's one-cell entry, outside its door, and shut her
## player in): the cells a step from it, by the terrain alone (doors open),
## fall into two or more groups not joined but through it, so a body on it
## stops the way past: a doorway's passage, the cells either side of a
## one-cell door, a gap between two trees. A dead end is none.
static func pinch(at: Vector2i) -> bool:
	if not World.is_walkable(at):
		return false
	var round: Array[Vector2i] = []
	for way: Vector2i in World.DIRECTIONS:
		if not World._terrain_blocks_step(at, way, true):
			round.append(at + way)
	if round.size() < 2:
		return false
	var reached: Array[Vector2i] = [round[0]]
	var i := 0
	while i < reached.size():
		var from := reached[i]
		i += 1
		for other in round:
			if not reached.has(other) and World.distance(from, other) == 1 					and not World._terrain_blocks_step(from, other - from, true):
				reached.append(other)
	return reached.size() < round.size()


## Whether her kept heel cell [param goal] still serves: within STOP of
## [param leader], walkable and free (or hers), out of their way
## ([param clear]), not a door's nor a gap's (shut_cell), and not ahead of where they go ([param way]).
static func _serves(goal: Vector2i, body: GridEntity, leader: GridEntity, way: Vector2i, clear: Dictionary) -> bool:
	if goal == NONE or clear.has(goal) or World.distance(goal, leader.tile) > STOP or shut_cell(goal):
		return false
	if goal != body.tile and not (World.is_walkable(goal) and World.is_free(goal)):
		return false
	return Companion._inside_of(goal) == Companion._inside_of(leader.tile) and ahead_of(goal - leader.tile, way) <= 0


## The next cells of [param leader]'s way, a player's: where his free body
## is heading (free_cells; 703: a player walks free, no grid steps to
## read); not a player's, empty.
static func next_cells(leader: GridEntity) -> Array[Vector2i]:
	if leader is not Player:
		return []
	return free_cells(leader)


## A free-walking leader's next cells (688; 689 sends no route, only the
## way he is pressed): the cells his centre crosses within FREE_AHEAD cells
## along his velocity, as World.free_cell would hold them, read every
## FREE_HYSTERESIS so the corner of a cell his slant grazes counts (his
## claim bumps her there), three at most so a graze keeps the cell after.
static func free_cells(leader: GridEntity) -> Array[Vector2i]:
	var next: Array[Vector2i] = []
	if leader.free_way.length() < 0.001:
		return next
	var way := leader.free_way.normalized()
	var d := World.FREE_HYSTERESIS
	while d <= FREE_AHEAD and next.size() < 3:
		var at := World.free_cell(leader, leader.free_pos + way * d)
		if at != leader.tile and not next.has(at):
			next.append(at)
		d += World.FREE_HYSTERESIS
	return next


## Whether [param leader] is still walking on: within WALK_ON_TICKS of
## their last step's end (a held key's next step is due by then).
static func walking_on(leader: GridEntity) -> bool:
	return World.tick <= leader.step_until + WALK_ON_TICKS and leader.step_velocity != Vector2.ZERO


## Where [param leader] is going: the way of their last step while they
## walk on, else their facing.
static func travel(leader: GridEntity) -> Vector2i:
	if walking_on(leader):
		# A free body's slant counts as a diagonal only past half way to one
		# (688): a shallow slant is the straight it mostly goes.
		var v := leader.step_velocity.normalized()
		var lean := 0.38 if World.free_body(leader) else 0.001
		# signf, not signi: signi truncates a part under one to 0, so a slant or a
		# free body's way read as no way at all (485 amended (2)).
		return Vector2i(int(signf(v.x)) if absf(v.x) > lean else 0, int(signf(v.y)) if absf(v.y) > lean else 0)
	return leader.facing


## The cells a follower keeps out of (678, companions' side; Jeff: "she
## catches up into the same tile and bounces off"): [param leader]'s own,
## the next two of a player's way (WASD steps queued, the via cells, else
## the line to their move order), and while they walk on two along their
## last step. Her step into the cell he stepped into on the same tick was a
## swap (679) drawn as her sliding in and straight back out.
static func keep_clear(leader: GridEntity) -> Dictionary:
	var clear := {leader.tile: true}
	for each in next_cells(leader):
		clear[each] = true
	if walking_on(leader):
		var way := travel(leader)
		clear[leader.tile + way] = true
		clear[leader.tile + way * 2] = true
	return clear


## [param clear] with his way's cells (way_cells) beside it, a copy; [param
## clear] itself when there are none.
func _with_ways(clear: Dictionary, leader: GridEntity) -> Dictionary:
	var ways := way_cells(leader)
	if ways.is_empty():
		return clear
	var out := clear.duplicate()
	out.merge(ways)
	return out


## The cells of [param leader]'s way she does not stop on (972): its mouth
## and the ring of WAY_RING round it, and while he stands the line from him
## to it. Empty for a follower that keeps no way (keeps_ways), in a fight
## (fighting), and with no way of his (his_way).
func way_cells(leader: GridEntity) -> Dictionary:
	var out := {}
	if not keeps_ways:
		return out
	var mouth := his_way(leader)
	if mouth == NONE or fighting.is_valid() and bool(fighting.call()):
		return out
	for dy in range(-WAY_RING, WAY_RING + 1):
		for dx in range(-WAY_RING, WAY_RING + 1):
			out[mouth + Vector2i(dx, dy)] = true
	if not walking_on(leader):
		var at := leader.tile
		while at != mouth:
			at += Vector2i(signi(mouth.x - at.x), signi(mouth.y - at.y))
			out[at] = true
	# A door his way: no heel cell across a door from him (the room behind
	# the shut door he faces at a corridor's end: no way there, a search for
	# each). Through it, he is on its other side, and she follows him there.
	if Companion.door_cells().has(mouth):
		var reach := STOP + 1
		var near := {leader.tile: true}
		var queue: Array[Vector2i] = [leader.tile]
		var i := 0
		while i < queue.size():
			var from := queue[i]
			i += 1
			for direction: Vector2i in World.DIRECTIONS:
				var next := from + direction
				if near.has(next) or World.distance(next, leader.tile) > reach or _crosses_door(from, direction) 						or World._terrain_blocks_step(from, direction, true):
					continue
				near[next] = true
				queue.append(next)
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var spot := leader.tile + Vector2i(dx, dy)
				if not near.has(spot):
					out[spot] = true
	return out


## Whether a step from [param from] the way [param direction] points crosses
## a door edge, open or shut: straight across one, or a diagonal past a
## corner of one (Main.crosses_door's, 705 amended (2)).
static func _crosses_door(from: Vector2i, direction: Vector2i) -> bool:
	if direction.x == 0 or direction.y == 0:
		return World.edge_kind(from, direction) == Terrain.Edge.DOOR
	var via_x := Vector2i(direction.x, 0)
	var via_y := Vector2i(0, direction.y)
	return [World.edge_kind(from, via_x), World.edge_kind(from + via_x, via_y), World.edge_kind(from, via_y),
		World.edge_kind(from + via_y, via_x)].has(Terrain.Edge.DOOR)


## The mouth of [param leader]'s way (972), NONE if he has none: the way he
## last used (_way) while WAY_KEPT_S has not run out and he is within
## WAY_NEAR of its mouth; else, while he stands, the first door's or link's
## cell within WAY_AHEAD along his facing.
func his_way(leader: GridEntity) -> Vector2i:
	if not _way.is_empty():
		var mouth := _mouth_of(_way, leader.tile)
		if World.tick < int(_way["until"]) and mouth != NONE and World.distance(mouth, leader.tile) <= WAY_NEAR:
			return mouth
	if walking_on(leader) or leader.facing == Vector2i.ZERO:
		return NONE
	var doors := Companion.door_cells()
	var before := leader.tile
	var straight := leader.facing.x == 0 or leader.facing.y == 0
	for k in range(1, WAY_AHEAD + 1):
		var at := leader.tile + leader.facing * k
		if straight and World.edge_kind(before, leader.facing) == Terrain.Edge.DOOR:
			return before  # A door's edge cell on his side (his own, on it).
		if not straight and doors.has(at):
			return at
		if World.is_link_cell(at):
			return before  # The cell he steps from onto it.
		if not World.is_walkable(at) or World._terrain_blocks_step(before, at - before, true):
			return NONE  # A wall first: no way ahead of him.
		before = at
	return NONE


## The mouth of [param way] ({"door": key} or {"link": cell}) on the side of
## [param from]: a door's edge cell nearer it, as the crow flies (the one on its side of a
## building's walls when both are as near); the walkable cell beside a link,
## not a link's own, nearest it. NONE if the way is gone.
static func _mouth_of(way: Dictionary, from: Vector2i) -> Vector2i:
	if way.has("door"):
		var cells := Terrain.edge_cells(way["door"])
		var a: Vector2i = cells[0]
		var b: Vector2i = cells[1]
		var da := Vector2(a).distance_squared_to(Vector2(from))
		var db := Vector2(b).distance_squared_to(Vector2(from))
		if absf(da - db) > 0.001:
			return a if da < db else b
		return b if Companion._inside_of(b) == Companion._inside_of(from) and Companion._inside_of(a) != Companion._inside_of(from) else a
	var link: Vector2i = way.get("link", NONE)
	if link == NONE or not World.is_link_cell(link):
		return NONE
	var best := NONE
	for direction: Vector2i in World.DIRECTIONS:
		var at := link + direction
		if World.is_link_cell(at) or not World.is_walkable(at):
			continue
		if best == NONE or World.distance(at, from) < World.distance(best, from):
			best = at
	return best


## Each tick (follow), before his footsteps are taken: what makes a way his
## (972). A door within 2 of him opened or shut since last tick (by him, or
## by anyone with him standing by it: who swung it is not asked); a door he
## stepped across ([param was], his cell last tick); a link beside the cell
## he arrived on by a jump (a link, a stair: no step from [param was]).
func _note_way(leader: GridEntity, was: Vector2i) -> void:
	var until := World.tick + int(WAY_KEPT_S * World.TICK_RATE)
	var seen: Dictionary[Vector3i, bool] = {}
	for door: Door in World.get_doors():
		var cells := Terrain.edge_cells(door.key)
		var near := mini(World.distance(cells[0], leader.tile), World.distance(cells[1], leader.tile))
		if near > WAY_NEAR + 2:
			continue
		var open := door.is_open()
		if near <= 2 and _doors_seen.has(door.key) and _doors_seen[door.key] != open:
			_way = {"door": door.key, "until": until}
		seen[door.key] = open
	_doors_seen = seen
	if leader.tile == was:
		return
	var step := leader.tile - was
	if was != NONE and World.distance(was, leader.tile) == 1:
		if (step.x == 0 or step.y == 0) and World.edge_kind(was, step) == Terrain.Edge.DOOR:
			_way = {"door": Terrain.edge_key(was, step), "until": until}
		return
	for direction: Vector2i in World.DIRECTIONS:
		if World.is_link_cell(leader.tile + direction):
			_way = {"link": leader.tile + direction, "until": until}
			return


## The cell nearest [param leader] within START of him, then nearest her, off
## [param avoid] (his way's cells among them, 972) and off doors' cells: free
## and walkable (or hers), on his side of a building's walls, a gap's cell
## allowed (cell's pinch is not asked: in a 1-wide passage every cell is
## one). NONE if none.
static func _off_ways(body: GridEntity, leader: GridEntity, avoid: Dictionary) -> Vector2i:
	var best := NONE
	var best_key := Vector2i(1 << 20, 1 << 20)
	var doors := Companion.door_cells()
	var theirs := Companion._inside_of(leader.tile)
	for dy in range(-START, START + 1):
		for dx in range(-START, START + 1):
			var at := leader.tile + Vector2i(dx, dy)
			if at == leader.tile or avoid.has(at) or doors.has(at) or Companion._inside_of(at) != theirs or World.is_burning(at):
				continue
			if at != body.tile and not (World.is_walkable(at) and World.is_free(at)):
				continue
			var key := Vector2i(World.distance(at, leader.tile), World.distance(at, body.tile))
			if key.x < best_key.x or key.x == best_key.x and key.y < best_key.y:
				best_key = key
				best = at
	return best


## Where a companion is not set down beside her player arriving at [param at]
## (972; the barrow_deep arrival): when a level link lies beside his cell
## (he came by it, its way back), the links' cells within 2 and the ring of
## WAY_RING round his cell, its mouth. Empty when no link is beside him.
static func arrival_kept(at: Vector2i) -> Dictionary:
	var out := {}
	var by_link := false
	for direction: Vector2i in World.DIRECTIONS:
		if World.is_link_cell(at + direction):
			by_link = true
	if not by_link:
		return out
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var spot := at + Vector2i(dx, dy)
			if World.is_link_cell(spot) or World.distance(spot, at) <= WAY_RING:
				out[spot] = true
	return out


## The cell at [param leader]'s heel for [param body]: of the free walkable
## cells within STOP of them (hers among them), never a door's
## (Companion.door_cells) nor a one-cell gap (pinch) nor one of [param clear] (keep_clear) nor one
## burning (707), one on
## their side of a building's walls (inside with them, or outside), then one
## behind [param way] (their facing by default; not ahead, nor beside if any
## behind is free), the nearest to them, then to her; NONE if none.
static func cell(body: GridEntity, leader: GridEntity, clear := {}, way := NONE, reach := STOP) -> Vector2i:
	if way == NONE:
		way = leader.facing
	var best := NONE
	var best_key := Vector2i(1 << 20, 1 << 20)
	var doors := Companion.door_cells()
	var theirs := Companion._inside_of(leader.tile)
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var at := leader.tile + Vector2i(dx, dy)
			if at == leader.tile or World.distance(at, leader.tile) > reach or doors.has(at) or clear.has(at) or pinch(at):
				continue
			if at != body.tile and not (World.is_walkable(at) and World.is_free(at)) or World.is_burning(at):
				continue  # (Never a burning one, hers or not: 707.)
			var along := ahead_of(Vector2i(dx, dy), way)
			var apart := 0 if Companion._inside_of(at) == theirs else 10
			var key := Vector2i(apart + (0 if along < 0 else 1 + along), World.distance(at, leader.tile) * 100 + World.distance(body.tile, at))
			if key.x < best_key.x or key.x == best_key.x and key.y < best_key.y:
				best_key = key
				best = at
	return best


## One step of [param body] toward [param goal], when its next move is
## due: on the pulled line (World.walk_path, 678) where the way is 3 cells
## or more and its goal may be stood on, else find_path's. A step into a
## cell [param leader] is walking into (keep_clear) waits instead: she
## stops short rather than bump (678, companions' side). False if there is
## no way there. [param near]: follow's own goals, a way to one nearer
## than FAR searched only to FOLLOW_SEARCH_TILES (818 amended (2)).
static func step(body: GridEntity, goal: Vector2i, occupied_goal_ok: bool, leader: GridEntity = null, near := false) -> bool:
	if World.tick < body.next_move_tick:
		return true
	var id := body.get_instance_id()
	var failed: Dictionary = _failed.get(id, {})
	if not failed.is_empty() and failed["from"] == body.tile and failed["goal"] == goal and World.tick < int(failed["until"]):
		return false  # No way a moment ago, and nothing has moved (704).
	var far := World.distance(body.tile, goal)
	var path: Array[Vector2i] = []
	var route: Dictionary = _routes.get(id, {})
	# Far off: the kept route while it holds (704): she is where it left
	# her, its next cell is open, the goal has moved less than a quarter of
	# the way since it was found, and no cell still on it has caught fire
	# since (707: find_path's way keeps off fire; a kept one must too).
	if far >= FAR and not route.is_empty() and route["at"] == body.tile and not (route["path"] as Array).is_empty() \
			and World.distance(route["goal"], goal) <= maxi(2, far / 4) and World.is_free(route["path"][0]) 			and not (route["path"] as Array).any(World.is_burning):
		path.assign(route["path"])
	else:
		searches += 1
		var bound := FOLLOW_SEARCH_TILES if near and far < FAR else STEP_SEARCH_TILES
		path = World.find_path(body.tile, goal, occupied_goal_ok, null, bound, false, {}, true, World.PATH_FIRE_AVOID)  # Off fire (707); bounded (818 amended, and its (2)).
		if path.is_empty():
			_failed[id] = {"from": body.tile, "goal": goal, "until": World.tick + NO_ROUTE_TICKS}
			_routes.erase(id)
			return false
		_failed.erase(id)
		path = World.legs_path(body.tile, path, goal, body)  # A few long legs, not a staircase (853 amended (6), npc's; 485 amended (2)).
		if far >= FAR:
			route = {"goal": goal}
		else:
			route = {}
			if path.size() >= 3 and (occupied_goal_ok or World.is_free(goal)):
				var pulled := World.walk_path(body.tile, goal, body, World.PATH_FIRE_AVOID)
				if not pulled.is_empty():
					path = pulled
	if leader != null and is_instance_valid(leader) and leader.spawned and path[0] != goal and keep_clear(leader).has(path[0]):
		return true
	if body.has_method("shuns") and bool(body.call("shuns", path[0])):
		return true  # Not into a calm apex's berth (780 amended (5)): she waits.
	World.try_move(body, path[0] - body.tile)
	if not route.is_empty() and body.tile == path[0]:
		_routes[id] = {"goal": route["goal"], "at": body.tile, "path": path.slice(1)}
	else:
		_routes.erase(id)
	return true


## How far [param offset] lies along [param facing] (a dot product).
static func ahead_of(offset: Vector2i, facing: Vector2i) -> int:
	return offset.x * facing.x + offset.y * facing.y
