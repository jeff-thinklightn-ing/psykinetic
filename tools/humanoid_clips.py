# Authors humanoid clips the Universal Animation Library lacks (a block, a knockdown and
# getting up, a hit from behind, strikes by weapon), on the UAL's own skeleton, so they play
# on every body rigged to it (the human bodies, the goblin) as the UAL's clips do; exported
# beside the pack's own clips as one .glb that tools/extract_clips.gd takes clips from.
#
#   blender -b -P tools/humanoid_clips.py -- <UAL1.glb> <out.glb> [<clip> ...] [--contacts]
#
# A clip is a few keyed poses, eased between (Blender's Bezier keys), or a stretch of a UAL
# clip played again (SEGMENT). A pose is a UAL clip at a moment, its joints then turned
# about their own heads (each turn carries the bones below it along) and the pelvis moved,
# all in the character's own axes, as it stands: it faces -Y, its left is +X, Z is up.
#   LIFT (about -X): the front of a thing rises: arms forward and up, head up, leaning back;
#     negative: leaning forward, arms back.
#   TURN (about +Z): turns toward its left (seen from above, anticlockwise).
#   TILT (about +Y): the top toward its left.
#   (bone, Vector, AIM): the bone pointed along that direction (character axes: up is
#     (0, 0, 1), ahead (0, -1, 0), its left (1, 0, 0)), from wherever it points.
#   ("upperarm_x", (target, pole), REACH): the arm's two bones turned so its wrist (the hand's
#     head) comes to [target], the elbow bent toward [pole] (a direction, or a point given as a
#     target is: the elbow then as near it as the arm lets it be); [target] is
#     [(bone, offset, weight), ...], the weighted sum of those bones' heads (as the pose stands
#     without its reaches; reaches are met in order, each seeing the ones before) plus offsets;
#     a bone named "bone@base" is that bone's head in the base clip as it comes, before any turn.
#   ("hand_x", (length, side), GRASP): the hand turned so a held piece's length (the hand's own +Z;
#     Client3D's socket) lies along [length], its side (the hand's -X) toward [side].
# A strike's contact (the moment it lands, seconds) is measured, not guessed: the moment its
# striking bone (STRIKES) moves fastest forward (and down) relative to the pelvis. The UAL's own strikes are
# measured the same way (--contacts prints them all); the game's tables (Client3D) carry them.
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 24
LIFT = Vector((-1.0, 0.0, 0.0))
TURN = Vector((0.0, 0.0, 1.0))
TILT = Vector((0.0, 1.0, 0.0))
AIM = None
REACH = "reach"
GRASP = "grasp"


def P(base: str, at: float = 0.0, turns: list = (), move: tuple = (0.0, 0.0, 0.0)) -> dict:
	"""A pose: UAL clip [base] at [at] seconds, [turns] [(bone, axis, degrees), ...] after,
	the pelvis moved by [move] metres (character axes)."""
	return {"base": base, "at": at, "turns": list(turns), "move": Vector(move)}


def both(bone: str, axis: Vector, degrees: float, mirror: bool = True) -> list:
	"""The turn on both sides' [bone] (e.g. "thigh"); mirrored (TURN and TILT flip) for the right."""
	right = axis if not mirror or axis == LIFT else -axis
	return [(bone + "_l", axis, degrees), (bone + "_r", right, degrees)]


# The block (451 amended (2), step 3; Jeff: "shield block graphic should be raising shield in front
# of body, not sideways out"): the shield is strapped on the outside of the left forearm (Client3D's
# arm_l: its face out of the forearm's back, the bone's -X, as in Godot), so the forearm is brought
# across in front of the chest, its back to the foe (GRASP on the forearm: the bone's -X toward
# [side], ahead; its +Z along [length], so its +Y, the bone's length, lies across), the elbow out ahead and to the
# left; the weapon arm (right) up and ready; a little crouched forward. Upper body (perf's layer);
# the legs idle.
GUARD_ACROSS = Vector((-1.0, 0.0, 0.25)).normalized()
GUARD_AHEAD = Vector((0.0, -1.0, 0.0))
GUARD = [("upperarm_l", Vector((0.35, -0.75, -0.28)), AIM),
	("lowerarm_l", (tuple(-GUARD_AHEAD.cross(GUARD_ACROSS)), tuple(GUARD_AHEAD)), GRASP),
	("upperarm_r", LIFT, 35.0), ("lowerarm_r", LIFT, 70.0), ("spine_02", LIFT, -8.0), ("Head", LIFT, 8.0)]

# A two-handed hold, weapon up before the body: the stance the axe and spear start from.
HOLD = [("upperarm_l", LIFT, 40.0), ("lowerarm_l", LIFT, 45.0), ("upperarm_l", TURN, -20.0),
	("upperarm_r", LIFT, 30.0), ("lowerarm_r", LIFT, 50.0)]

# Lying on the left side from Death01's lying on the back (head +Y, feet -Y): the pelvis
# rolled about the body's length so the front faces +X, then each part in those same axes.
SIDE_SLEEP = [("pelvis", TILT, 72.0), ("spine_01", TURN, 10.0), ("spine_02", TURN, 14.0), ("spine_02", TILT, -14.0),
	("spine_03", TILT, -8.0), ("Head", TURN, -45.0), ("Head", TILT, -32.0),
	("thigh_l", Vector((0.95, -0.3, -0.05)), AIM), ("calf_l", Vector((-0.6, -0.8, -0.03)), AIM),
	("thigh_r", Vector((0.95, -0.22, -0.15)), AIM), ("calf_r", Vector((-0.55, -0.83, -0.1)), AIM),
	("upperarm_l", Vector((0.6, 0.8, 0.0)), AIM), ("lowerarm_l", Vector((0.45, -0.9, 0.0)), AIM),
	("upperarm_r", Vector((0.85, -0.3, -0.25)), AIM), ("lowerarm_r", Vector((0.45, -0.8, -0.4)), AIM)]
SIDE_LIFT = (0.0, 0.0, 0.15)
# Half rolled onto the side, already curled: between sitting and the curl (no sprawl on the way).
SIDE_HALF = [("pelvis", TILT, 45.0)] + SIDE_SLEEP[1:]
SLEEP_IN = [("spine_02", TURN, 6.0), ("spine_03", TURN, 4.0), ("Head", LIFT, 3.0)] + both("clavicle", LIFT, 4.0, mirror=False)

CLIPS = {
	"Block_Idle_Loop": {"loop": True, "keys": [
		(0.0, P("Idle_Loop", 0.0, GUARD)),
		(1.25, P("Idle_Loop", 1.25, GUARD + [("spine_02", LIFT, -2.0)])),
		(2.5, P("Idle_Loop", 0.0, GUARD)),
	]},
	# Knocked down: Death01's fall, played as it is; then lying, breathing; then up.
	"Knockdown": {"segment": ("Death01", 0.0, 2.4)},
	"Lie_Loop": {"loop": True, "keys": [
		(0.0, P("Death01", 2.4)),
		(1.0, P("Death01", 2.4, [("spine_02", LIFT, 3.0), ("spine_03", LIFT, 2.0)])),
		(2.0, P("Death01", 2.4)),
	]},
	# Asleep on her side (621 amended: a companion asleep by the fire): Death01's lying, rolled
	# onto the left side, front to its left (+X), knees drawn up, the left forearm under the
	# head, the right arm over in front; a slow breath, plainly seen (751: townsfolk asleep "look
	# like they are dead"): 2 s in, the chest swelling forward and the shoulders rising, the head
	# nodding with it; 3 s out (5 s).
	"Sleep_Side_Loop": {"loop": True, "keys": [
		(0.0, P("Death01", 2.4, SIDE_SLEEP, move=SIDE_LIFT)),
		(2.0, P("Death01", 2.4, SIDE_SLEEP + SLEEP_IN, move=SIDE_LIFT)),
		(5.0, P("Death01", 2.4, SIDE_SLEEP, move=SIDE_LIFT)),
	]},
	# Lying down to sleep (751), Get_Up the other way: from standing, down to a crouch, sat, then
	# back and over onto the side, curled; and up again from the curl (Sleep_Up). Played in the
	# lying body's frame (Client3D._lay turns a lying model round): the sleeper stands with its back
	# to where its head will lie and lies back onto it.
	"Sleep_Down": {"keys": [
		(0.0, P("Idle_Loop", 0.0)),
		(0.5, P("Crouch_Idle_Loop", 0.0)),
		(1.0, P("GroundSit_Idle_Loop", 0.0)),
		(1.4, P("Death01", 2.4, SIDE_HALF, move=(0.0, 0.0, 0.12))),
		(1.8, P("Death01", 2.4, SIDE_SLEEP, move=SIDE_LIFT)),
	]},
	"Sleep_Up": {"keys": [
		(0.0, P("Death01", 2.4, SIDE_SLEEP, move=SIDE_LIFT)),
		(0.4, P("Death01", 2.4, SIDE_HALF, move=(0.0, 0.0, 0.12))),
		(0.8, P("GroundSit_Idle_Loop", 0.0)),
		(1.25, P("Crouch_Idle_Loop", 0.0)),
		(1.7, P("Idle_Loop", 0.0)),
	]},
	"Get_Up": {"keys": [
		(0.0, P("Death01", 2.4)),
		(0.45, P("GroundSit_Idle_Loop", 0.0)),
		(0.9, P("Crouch_Idle_Loop", 0.0)),
		(1.4, P("Idle_Loop", 0.0)),
	]},
	# Struck from behind: thrown forward from the hips, the head snapping back, arms flung
	# back; then back to standing.
	"Hit_Back": {"keys": [
		(0.0, P("Idle_Loop", 0.0)),
		(0.12, P("Idle_Loop", 0.12, [("spine_01", LIFT, -18.0), ("spine_02", LIFT, -12.0), ("Head", LIFT, 22.0),
			("upperarm_l", LIFT, -35.0), ("upperarm_r", LIFT, -35.0)], move=(0.0, -0.06, -0.02))),
		(0.5, P("Idle_Loop", 0.5)),
	]},
	# The dagger's stab: CLIPS["Dagger_Stab"] after one_hand (930).
	# The shield bash: from the guard, the left shoulder drawn back, then driven forward
	# behind the shield, a lunge.
	"Shield_Bash": {"keys": [
		(0.0, P("Idle_Loop", 0.0, GUARD)),
		(0.14, P("Idle_Loop", 0.0, GUARD + [("spine_02", TURN, 22.0)], move=(0.0, 0.04, 0.0))),
		(0.27, P("Idle_Loop", 0.0, GUARD + [("spine_02", TURN, -38.0), ("upperarm_l", LIFT, 20.0), ("upperarm_l", TURN, 15.0),
			("spine_01", LIFT, -14.0), ("thigh_l", LIFT, 25.0), ("calf_l", LIFT, -20.0)], move=(0.0, -0.2, -0.05))),
		(0.65, P("Idle_Loop", 0.0, GUARD)),
	]},
}
## Each strike's striking bone, whose reach forward gives its contact.
STRIKES = {"Pick_Swing": "hand_r", "Axe_Sweep": "hand_r", "Sledge_Attack": "hand_r", "Sledge_Sweep": "hand_r", "Sword_Slash_F": "hand_r", "Sword_Slash_B": "hand_r", "Sword_Shield_Slash_F": "hand_r", "Sword_Shield_Slash_B": "hand_r", "Axe_Overhead": "hand_l", "Mace_Overhead": "hand_r", "Dagger_Stab": "hand_r", "Spear_Thrust": "hand_r", "Shield_Bash": "hand_l",
	"Sword_Attack": "hand_r", "Sword_Attack_Standing": "hand_r", "Punch_Jab": "hand_l", "Punch_Cross": "hand_r",
	"Kick": "foot_r"}
CONTACT = {}
# The run's stride, shortened for the human bodies (Jeff on v0.1.149: "the strides seem
# just a little too long for the legs"): the pack's Jog_Fwd and Sprint, their legs' and
# arms' swing narrowed, so the same ground speed plays them faster, in shorter steps.
# Postures (perf's additive layer, decision 390): the rest pose with the bend, so the
# layer adds the bend alone to whatever plays. Stooped: the back bent forward, the head
# held up to look ahead; slouching: the shoulders rounded forward, the head forward.
CLIPS["Posture_Stooped"] = {"keys": [(0.0, P("rest", 0.0, [("spine_01", LIFT, -8.0), ("spine_02", LIFT, -10.0),
	("spine_03", LIFT, -8.0), ("neck_01", LIFT, 12.0), ("Head", LIFT, 10.0)] + both("clavicle", TURN, -6.0)))]}
CLIPS["Posture_Slouch"] = {"keys": [(0.0, P("rest", 0.0, [("spine_02", LIFT, -4.0), ("spine_03", LIFT, -7.0),
	("neck_01", LIFT, -4.0), ("Head", LIFT, 8.0)] + both("clavicle", TURN, -14.0)))]}
CLIPS["Jog_Short_Loop"] = {"loop": True, "segment": ("Jog_Fwd_Loop", 0.0, 0.9333), "stride": {"legs": 0.62, "arms": 0.8, "bounce": 0.7}}
CLIPS["Sprint_Short_Loop"] = {"loop": True, "segment": ("Sprint_Loop", 0.0, 0.6667), "stride": {"legs": 0.72, "arms": 0.85, "bounce": 0.75}}
# The people's jog held up (Jeff, 11-11: "the walk looks like skipping"; the coordinator, 11-16: every player in
# motion plays Jog_Short, HUMAN_GAITS handing over from Walk at 3.63 m/s under a player's 4 tiles a second): the
# pack's Jog_Fwd, and so Jog_Short, pitches the hips-to-head line 24 to 29 degrees forward (Walk 12 to 13, Idle 8 to
# 10), most of it in the upper back (the chest to the neck 37 to 47 against Idle's 14), the head tipped 21; and its
# hips drop and rise 0.25 m each step (0.78 to 1.03 m; Walk 0.06, Sprint_Short 0.13), which Jog_Short's "bounce"
# never touched (it scales the pelvis's own z, not its height: 0.24 m left). The people's copy plays Jog_Short with
# the back bent up at spine_02 and spine_03 by PEOPLE_JOG_UPRIGHT degrees each, the neck down by PEOPLE_JOG_NECK to
# keep the head where it looked, and the hips' rise scaled by PEOPLE_JOG_RISE about its mean. The feet fall where
# Jog_Short's do but never under Walk's floor (Jog_Short's planted toe sinks 5.6 cm for 0.15 s of each step: ui-design's
# jogA_3f76ef27e), and the hands keep their height over the hips (a back held up took the arms up with it, hands at
# the shoulder: the coordinator on jog_strip_ABC); timing is Jog_Short's. Orcs, kobolds and the barrow's dead keep Jog_Short; the
# goblin plays Jog_Fwd. Made from the pack's Jog_Fwd as Jog_Short is, its stride narrowed the same (a clip authored
# in the same run can't be read back as a base: Blender 5.3 poses it wrong, the pelvis 0.8 m off).
PEOPLE_JOG_UPRIGHT = 13.0
PEOPLE_JOG_NECK = 15.0
PEOPLE_JOG_RISE = 0.5
PEOPLE_JOG_TOE_ABOVE = 0.022
CLIPS["People_Jog_Short_Loop"] = dict(CLIPS["Jog_Short_Loop"], rise=PEOPLE_JOG_RISE, floor="Walk_Loop", kept_hands=True,
	turns=[("spine_02", LIFT, PEOPLE_JOG_UPRIGHT), ("spine_03", LIFT, PEOPLE_JOG_UPRIGHT), ("neck_01", LIFT, -PEOPLE_JOG_NECK)])
# The stride row (Jeff, 11-11: "the walk looks like skipping"; the coordinator's (b), 11-16): what read as a skip was
# the hang, 953's runner in the air 263 ms of each 416 ms step where one at 4 m/s is about 100 to 130. Every one of
# Jog_Short's 22 keys kept (a cycle played in 0.86 to 0.90 of them left 3 keys a stance, the planted foot arcing
# between them: the lab's slide 6 to 8%) and the legs' swing narrowed to PEOPLE_JOG_LEGS of it, so the people play it
# at their own pace (client3d's HUMAN_GAITS; the barrow's dead keep Jog_Short's in DEAD_GAITS): 1.5 m steps at a
# player's 4 m/s, was 1.66 (1.25 m glided, Jeff at v0.1.150). Each foot down PEOPLE_JOG_STANCE of a step about its
# stance's middle (stance_plan; 8 keys of 22, was 6), the heel up by as much as PEOPLE_JOG_PUSH degrees over the
# push-off and the toe up PEOPLE_JOG_STRIKE at the strike so the leg reaches, the left foot planned as the right
# one's mirror half a cycle on (the pack's jog is uneven: the left met its last key 3 cm short, 189 ms of stance
# against 236); in the air 158 ms a step. The hips' rise cut to PEOPLE_JOG_STRIDE_RISE, the pelvis where the jog
# has it (option 2's 3 cm lift took the foot off sooner: 192 ms); the swing foot's toe kept PEOPLE_JOG_CLEAR over
# its lowest through the passing pose.
PEOPLE_JOG_LEGS = 0.91
PEOPLE_JOG_STRIDE_RISE = 0.35
PEOPLE_JOG_CLEAR = 0.06
PEOPLE_JOG_STANCE = 0.7
PEOPLE_JOG_PUSH = 60.0
PEOPLE_JOG_STRIKE = 15.0
CLIPS["People_Jog_Short_Loop"] = dict(CLIPS["People_Jog_Short_Loop"], rise=PEOPLE_JOG_STRIDE_RISE, clear=PEOPLE_JOG_CLEAR,
	stride=dict(CLIPS["Jog_Short_Loop"]["stride"], legs=CLIPS["Jog_Short_Loop"]["stride"]["legs"] * PEOPLE_JOG_LEGS),
	stance=PEOPLE_JOG_STANCE, push=PEOPLE_JOG_PUSH, strike=PEOPLE_JOG_STRIKE, mirror="r")
# The people's run arms (Jeff on v0.1.226: "the running animation, the arms swinging left to right together is
# incorrect. it needs a rework stat"; the coordinator's terms, 11-16): the pack's Jog_Fwd twists the shoulders on the
# hips by 81 degrees a cycle (-41 to +40; Walk 16), and its Sprint 55, so both hands swing across the body together
# (each hand's side following the twist, r +0.74 to +0.81); the People_ copy widened it (88, the arms out 40 to 43
# degrees with its kept hands). Measured on both bodies (C:/dev/psykinetic-trees/animation/build/armprobe/probe.gd).
# "untwist": that share of the shoulders' twist on the hips turned back each frame, over spine_01 to spine_03, the neck
# turned on by as much so the head keeps its line. "arms": each hand reached from its own shoulder, the upper arm
# fore and aft in the body's own plane, opposite its own side's thigh (its phase read off the base's legs), CENTER +
# SWING degrees (forward positive), the elbow bent BEND + BEND_SWING (closing on the forward swing), out OUT degrees,
# the forearm turned in INWARD; the stride's arms left whole (the swing is sized here). The legs, the hips and the
# stance plan as they were (953 amended (1)); the foes' Jog_Short and the goblin's Jog_Fwd carry the same twist (80,
# 81 degrees) and keep it until Jeff has seen the people's. The ARMS values are solved for the path's two ends (the
# coordinator's floor, 11-16: the hands astride the hip, not ahead of it), then built and read back: the jog's wrist
# 0.25 m behind the hips' head to 0.26 before it, 0.16 over it at the back and under the ribs in front; the sprint's
# (its shoulders 0.28 m ahead of its hips) 0.22 behind to 0.27 before them square to its trunk (953 amended (2)).
PEOPLE_JOG_UNTWIST = 0.9
PEOPLE_SPRINT_UNTWIST = 0.75
PEOPLE_JOG_ARMS = {"center": -36.4, "swing": 24.6, "bend": 63.3, "bend_swing": 23.2, "out": 12.0, "inward": 4.0}
PEOPLE_SPRINT_ARMS = {"center": -49.3, "swing": 19.8, "bend": 76.0, "bend_swing": 48.4, "out": 13.0, "inward": 4.0}
CLIPS["People_Jog_Short_Loop"] = dict(CLIPS["People_Jog_Short_Loop"], kept_hands=False, untwist=PEOPLE_JOG_UNTWIST, arms=PEOPLE_JOG_ARMS,
	stride=dict(CLIPS["People_Jog_Short_Loop"]["stride"], arms=1.0))
CLIPS["People_Sprint_Short_Loop"] = dict(CLIPS["Sprint_Short_Loop"], untwist=PEOPLE_SPRINT_UNTWIST, arms=PEOPLE_SPRINT_ARMS,
	stride=dict(CLIPS["Sprint_Short_Loop"]["stride"], arms=1.0))
# The run as a body (977; Jeff on v0.1.230: "the arms swing backwards too far, the body sits starkly spine straight
# upright, running adjust the center of gravity forward a little bit, its not just arms and legs moving"; the
# coordinator's terms, 11-17). Measured on both bodies (C:/dev/psykinetic-trees/animation/build/runprobe/probe.gd): the
# jog's trunk 7.7 degrees forward on the cycle's mean (a runner at 3.4 m/s holds 7.3 +- 3.6 by choice, 14.1 asked to
# lean: Teng and Powers), its hips 0.27 m behind the landing foot, the pelvis turning 1 degree, the hips, chest and
# head rising and falling as one; each hand 0.25 m behind the hips' head at the back on an arm near straight (38
# degrees at the elbow). "body" (run_body): the jog's pelvis pitched PEOPLE_JOG_LEAN degrees forward and moved
# PEOPLE_JOG_AHEAD m ahead over the feet, PEOPLE_JOG_HIPS_DOWN m lower (the stance plan's feet are where they were:
# 0.08 m ahead, the lean's own share about the ankle, left the planted leg 9 cm short of its ball at toe-off, and the
# hips 2 cm down give the reach back; the balls on their marks within 1.6 cm, as close as before), the neck back
# PEOPLE_JOG_LEAN_NECK; the pelvis turned PEOPLE_JOG_PELVIS each way with its thigh (a start the look sets,
# not a measure); the shoulders' roll cut by PEOPLE_JOG_UNROLL of it (the sprint's see-saw, 47 degrees, by
# PEOPLE_SPRINT_UNROLL); the upper back settling PEOPLE_RUN_SETTLE degrees and the shoulders PEOPLE_RUN_SHOULDERS as
# the hips sink, a frame behind them. The arms closed in (these ARMS take the place of 953 amended (2)'s above): the
# elbow bent BEND +- BEND_SWING (never near straight), the hand at the back just behind the top of the hip. The sprint keeps its lean and its legs (Sprint_Short's, the foes'),
# so its pelvis too.
# TASK 100 (977 amended (3); Jeff's run report of 11-17 still open on v0.1.265): the jog leaned further (LEAN 5 to 9,
# AHEAD 0.02 to 0.03, the neck back 4 to 7: the trunk's mean 12.3 to 15.9 degrees, his goblin's 19.0), and given at each
# landing alike: the jog's own settle PEOPLE_JOG_SETTLE over spine_01..03 (PEOPLE_JOG_SETTLE_SPREAD) and run_body's
# "even" (the stock trunk's once-a-stride pitch taken out: 4.7 and 2.0 degrees a step before, 5.2 and 5.1 after); the
# arms' center 5.5 further back, the hand kept behind the hip; "unroll" read off the leaned pose and "hold_head", so the
# lean adds no side-to-side roll to the shoulders or turn to the head.
PEOPLE_JOG_LEAN = 9.0
PEOPLE_JOG_LEAN_NECK = 7.0
PEOPLE_JOG_PELVIS = 5.0
PEOPLE_JOG_UNROLL = 0.4
PEOPLE_SPRINT_UNROLL = 0.6
PEOPLE_RUN_SETTLE = 3.0
PEOPLE_JOG_SETTLE = 12.0
PEOPLE_JOG_SETTLE_SPREAD = (0.3, 0.4, 0.3)
PEOPLE_RUN_SHOULDERS = 4.0
PEOPLE_RUN_SETTLE_LAG = 1
PEOPLE_JOG_AHEAD = 0.03
PEOPLE_JOG_HIPS_DOWN = 0.02
PEOPLE_JOG_ARMS = {"center": -48.0, "swing": 22.5, "bend": 90.0, "bend_swing": 15.0, "out": 12.0, "inward": 4.0}
PEOPLE_SPRINT_ARMS = {"center": -53.0, "swing": 19.8, "bend": 90.0, "bend_swing": 35.0, "out": 13.0, "inward": 4.0}
CLIPS["People_Jog_Short_Loop"] = dict(CLIPS["People_Jog_Short_Loop"], arms=PEOPLE_JOG_ARMS, hips_up=-PEOPLE_JOG_HIPS_DOWN, body={
	"lean": PEOPLE_JOG_LEAN, "ahead": PEOPLE_JOG_AHEAD, "neck": PEOPLE_JOG_LEAN_NECK,
	"yaw": PEOPLE_JOG_PELVIS, "unroll": PEOPLE_JOG_UNROLL, "settle": PEOPLE_JOG_SETTLE, "shoulders": PEOPLE_RUN_SHOULDERS,
	"settle_lag": PEOPLE_RUN_SETTLE_LAG, "settle_spread": PEOPLE_JOG_SETTLE_SPREAD, "even": True, "hold_head": True})
CLIPS["People_Sprint_Short_Loop"] = dict(CLIPS["People_Sprint_Short_Loop"], arms=PEOPLE_SPRINT_ARMS, body={
	"unroll": PEOPLE_SPRINT_UNROLL, "settle": PEOPLE_RUN_SETTLE, "shoulders": PEOPLE_RUN_SHOULDERS, "settle_lag": PEOPLE_RUN_SETTLE_LAG})
# The run's variation (977; Jeff, 11-17: "throwing in a some slight variation into movement so it's not just a strict
# loop"): delta poses (the rest with a small bend, added as a posture is) that AnimRig's people rigs weigh -1 to +1,
# re-drawn at each footfall; the legs never touched. "Carry": the spine bent VARY_LEAN degrees more over its three
# bones (about 1.35 on the trunk's line, the hips to the shoulders, under the cap of 1.5: the bones turn above the
# hips, 1.5 there read 0.64; the neck giving it back so the gaze stays), the elbows bent VARY_ELBOW more, the
# shoulders carried VARY_SHOULDERS higher. "Look": the head turned VARY_LOOK_YAW to its left (4 there read 4.04 on
# the woman's head, over the cap of 4) and VARY_LOOK_PITCH down (over the neck and the head). Each has its _Minus, the
# same bend the other way (AnimationNodeAdd3's "-" input).
VARY_LEAN = 3.2
VARY_ELBOW = 6.0
VARY_SHOULDERS = 2.0
VARY_LOOK_YAW = 3.7
VARY_LOOK_PITCH = 2.0
def vary_carry(way: float) -> list:
	return [("spine_01", LIFT, -VARY_LEAN * 0.3 * way), ("spine_02", LIFT, -VARY_LEAN * 0.35 * way),
		("spine_03", LIFT, -VARY_LEAN * 0.35 * way), ("neck_01", LIFT, VARY_LEAN * way),
		("clavicle_l", TILT, VARY_SHOULDERS * way), ("clavicle_r", TILT, -VARY_SHOULDERS * way)] + both(
		"lowerarm", TURN, -VARY_ELBOW * way)  # The rest is a T: the forearm bends forward about the vertical.
def vary_look(way: float) -> list:
	return [("neck_01", TURN, VARY_LOOK_YAW * 0.5 * way), ("Head", TURN, VARY_LOOK_YAW * 0.5 * way),
		("Head", LIFT, -VARY_LOOK_PITCH * way)]
CLIPS["Vary_Carry_Plus"] = {"keys": [(0.0, P("rest", 0.0, vary_carry(1.0)))]}
CLIPS["Vary_Carry_Minus"] = {"keys": [(0.0, P("rest", 0.0, vary_carry(-1.0)))]}
CLIPS["Vary_Look_Plus"] = {"keys": [(0.0, P("rest", 0.0, vary_look(1.0)))]}
CLIPS["Vary_Look_Minus"] = {"keys": [(0.0, P("rest", 0.0, vary_look(-1.0)))]}
# The wade (775; Jeff: wading the hills' streams): the pack's walk with each knee lifted high out
# of the water over its swing (the walk's swing windows, measured on its feet: the right foot off
# the ground from 0.11 s to 0.67 s of its 1.33 s, the left half a cycle on), the arms held a little
# out for balance, elbows bent, the body leaning in a touch and a little lower.
WALK_CYCLE = 1.3333
WADE_SWING = 0.555
def wade_keys() -> list:
	keys = []
	steps = 16
	for i in range(steps + 1):
		t = WALK_CYCLE * i / steps
		def lift(start: float) -> float:
			u = ((t - start) % WALK_CYCLE) / WADE_SWING
			return math.sin(math.pi * u) if u <= 1.0 else 0.0
		right, left = lift(0.111), lift(0.778)
		turns = [("thigh_r", LIFT, 32.0 * right), ("calf_r", LIFT, -48.0 * right), ("thigh_l", LIFT, 32.0 * left),
			("calf_l", LIFT, -48.0 * left), ("spine_01", LIFT, -5.0)] + both("upperarm", TILT, -14.0) + both("lowerarm", LIFT, 20.0)
		keys.append((t, P("Walk_Loop", t, turns, move=(0.0, 0.0, -0.03))))
	return keys
CLIPS["Wade_Loop"] = {"loop": True, "keys": wade_keys()}


# Teetering on a rim (783 amended: a body stopped at the lip of a drop, Client3D turning it to
# face the drop and rocking it toward it): both arms windmilling forward round a circle out to
# the sides (pointed, a key a quarter turn), the trunk arched back away from the drop, the head
# bowed to look down over the edge, the knees bent; the trunk swaying a little side to side.
TEETER_CYCLE = 0.6
def teeter_keys() -> list:
	keys = []
	for i in range(9):
		t = TEETER_CYCLE * i / 8
		a = 2.0 * math.pi * i / 8
		# Up, ahead, down, behind: the top of the circle going forward. Its middle out and a little high.
		arm = Vector((0.55, -math.sin(a), 0.35 + math.cos(a))).normalized()
		turns = [("upperarm_l", arm, AIM), ("upperarm_r", Vector((-arm.x, arm.y, arm.z)), AIM)] + both("lowerarm", LIFT, 15.0)
		turns += [("spine_01", LIFT, 10.0), ("spine_02", LIFT, 8.0), ("spine_02", TILT, 6.0 * math.sin(a)), ("Head", LIFT, -40.0)]
		turns += both("thigh", LIFT, 18.0) + both("calf", LIFT, -30.0)
		keys.append((t, P("Idle_Loop", 0.0, turns, move=(0.0, 0.03, -0.04))))
	return keys
CLIPS["Teeter_Loop"] = {"loop": True, "keys": teeter_keys()}


# The bow (Jeff: archery wants playtesting): a right-handed archer, the bow in the left hand
# (Client3D draws a held bow there, the arrows in the right), side on to the shot: the trunk
# turned to its right so the left shoulder leads, the head turned back to look ahead.
# BOW_LOW: the bow carried at the left thigh, an arrow's bundle at the right hip. NOCK: the bow
# low before the belly, the trunk half turned, the string hand at the string. DRAWN: the bow arm
# out at the target, its elbow soft; the string hand's wrist at the right jaw, below the ear, the
# elbow out to the right and level behind it. The draw's contact is full draw.
# The arms are reached (REACH), not aimed bone by bone (462 amended; Jeff on v0.1.160: "the bow
# draw back arm is all wrong, it clips through the body then is held as if the arm is behind
# wrapping behind the head", "bow arm is too long, bow is held out too far away from body"): the
# wrists placed against the shoulder, the head and the bow hand, so the pull runs before the face
# and back along the jaw, never behind the head nor through the chest.
AHEAD = Vector((0.0, -1.0, 0.0))
SIDE_ON = [("spine_01", TURN, -18.0), ("spine_02", TURN, -22.0), ("spine_03", TURN, -20.0),
	("neck_01", TURN, 30.0), ("Head", TURN, 28.0)]


def side_on(share: float) -> list:
	"""SIDE_ON [share] of the way."""
	return [(bone, axis, degrees * share) for bone, axis, degrees in SIDE_ON]


def bow_arm(ahead: float, out: float, up: float, length: tuple, side: tuple = (1.0, 0.0, 0.1), pole: tuple = (1.0, 0.1, -0.5)) -> list:
	"""The bow arm: its wrist [ahead], [out] (to its left) and [up] of the shoulder, the elbow
	toward [pole]; the bow's length along [length], its flat to [side]."""
	return [("upperarm_l", ([("upperarm_l", (out, -ahead, up), 1.0)], pole), REACH), ("hand_l", (length, side), GRASP)]


def string_arm(nock: float, pole: tuple, back: float = 0.0, out: float = 0.0) -> list:
	"""The string arm: its wrist [nock] of the way from the string at the bow (0) to the anchor
	at the jaw (1); [back] moves the anchor back past the ear (the release), [out] the wrist out to
	its right (clear of the chin on the way); the elbow toward [pole]."""
	string = (-0.04 - out, 0.13, 0.0)
	anchor = (-0.14 - out, 0.03 + back, -0.04)
	return [("upperarm_r", ([("hand_l", string, 1.0 - nock), ("Head", anchor, nock)], pole), REACH),
		("hand_r", Vector((0.1, -1.0, 0.0)), AIM)]


BOW_UP = (-0.12, 0.15, 1.0)
DRAWN_ARM = (0.49, -0.16, 0.05)
# BOW_LOW (462 amended; Jeff: "arm and bow clipping body", then "held out too far away from
# body"): the arm hanging at the side, the wrist by the thigh, the bow upright beside the leg, its
# top a little forward.
BOW_LOW = bow_arm(0.0, 0.16, -0.46, (0.2, -0.45, 1.0), (1.0, 0.0, 0.0), (0.3, 1.0, 0.0)) + [
	# The bundle's arm hanging at its side, the hand by the hip (it was lifted, the bundle at the
	# chest; the coordinator on the bow check).
	("upperarm_r", Vector((-0.4, 0.02, -1.0)), AIM), ("lowerarm_r", Vector((-0.3, -0.3, -1.0)), AIM)]
NOCK = side_on(0.2) + [("clavicle_r", TURN, 20.0)] + bow_arm(0.36, -0.14, -0.2, (0.15, 0.0, 1.0), pole=(1.0, 0.3, -0.6)) + string_arm(0.0, (-1.0, -0.2, 0.1))
# Between the thigh and the nock, the bow swung out before the leg.
LIFTING = side_on(0.1) + bow_arm(0.32, 0.12, -0.32, (-0.1, -0.6, 1.0), (1.0, 0.0, 0.0), (0.6, 0.6, -0.3)) + [
	("upperarm_r", Vector((-0.4, -0.05, -1.0)), AIM), ("lowerarm_r", Vector((-0.3, -0.6, -0.8)), AIM)]
# Fidgets (Jeff: "the idle need variability and same scratch is very predictable"): short
# things a person does standing about, each from Idle and back to it, so any may follow any.
# Shift: the weight onto one leg, the hip out and the shoulders tilting against it.
SHIFT = [("spine_01", TILT, -4.0), ("spine_02", TILT, 3.0), ("spine_03", TILT, 2.0), ("Head", TILT, 2.0),
	("thigh_r", TILT, -3.0), ("calf_r", LIFT, -10.0), ("thigh_r", LIFT, 6.0)]
# Look back: over the right shoulder, the trunk turning with the head.
LOOK_BACK = [("spine_01", TURN, -8.0), ("spine_02", TURN, -12.0), ("spine_03", TURN, -14.0), ("neck_01", TURN, -25.0),
	("Head", TURN, -30.0)]
# Shoulders: both clavicles up (a shrug, a roll), the chest a little back.
SHRUG = [("clavicle_l", TILT, 14.0), ("clavicle_r", TILT, -14.0), ("spine_03", LIFT, 4.0), ("Head", LIFT, -4.0)]
# Brush the sleeve: the left forearm before the waist, the right hand across it, eyes down.
SLEEVE = [("upperarm_l", Vector((0.15, -0.35, -1.0)), AIM), ("lowerarm_l", Vector((-0.75, -0.6, 0.1)), AIM),
	("upperarm_r", Vector((-0.1, -0.45, -1.0)), AIM), ("lowerarm_r", Vector((0.85, -0.5, 0.2)), AIM),
	("Head", LIFT, -18.0), ("neck_01", LIFT, -8.0)]
# Arms crossed: both forearms folded across the chest.
CROSSED = [("upperarm_l", Vector((0.12, -0.3, -1.0)), AIM), ("lowerarm_l", Vector((-1.0, -0.3, 0.25)), AIM),
	("upperarm_r", Vector((-0.12, -0.32, -1.0)), AIM), ("lowerarm_r", Vector((1.0, -0.35, 0.3)), AIM),
	("spine_03", LIFT, 3.0)]
CLIPS["Fidget_Shift"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0)), (0.7, P("Idle_Loop", 0.7, SHIFT, move=(-0.035, 0.0, -0.01))),
	(2.2, P("Idle_Loop", 2.2, SHIFT, move=(-0.035, 0.0, -0.01))), (3.0, P("Idle_Loop", 0.0)),
]}
CLIPS["Fidget_LookBack"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0)), (0.8, P("Idle_Loop", 0.8, LOOK_BACK)), (1.8, P("Idle_Loop", 1.8, LOOK_BACK)),
	(2.6, P("Idle_Loop", 0.0)),
]}
CLIPS["Fidget_Shoulders"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0)), (0.45, P("Idle_Loop", 0.45, SHRUG)), (0.9, P("Idle_Loop", 0.9)),
	(1.35, P("Idle_Loop", 1.35, SHRUG)), (2.0, P("Idle_Loop", 0.0)),
]}
CLIPS["Fidget_Sleeve"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0)), (0.6, P("Idle_Loop", 0.6, SLEEVE)),
	(1.0, P("Idle_Loop", 1.0, SLEEVE + [("lowerarm_r", LIFT, 12.0)])), (1.4, P("Idle_Loop", 1.4, SLEEVE)),
	(1.8, P("Idle_Loop", 1.8, SLEEVE + [("lowerarm_r", LIFT, 12.0)])), (2.5, P("Idle_Loop", 0.0)),
]}
CLIPS["Fidget_ArmsCrossed"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0)), (0.7, P("Idle_Loop", 0.7, CROSSED)),
	(2.6, P("Idle_Loop", 2.6, CROSSED + [("Head", TURN, 8.0)])), (3.4, P("Idle_Loop", 0.0)),
]}
# Full draw in form (Jeff on the lob still: "look at the shoulders, theres some joint there that should
# be a continous T from arm across back, the back should be tilted, the back elbow angle dropped to be
# a line with the arrow, the arrow notch fairly close to eye level"), flat and at the sky alike:
# the trunk turned side-on (FORM_TURN) and leaned back from the waist [lean] degrees (the lean, not the
# arms, raising the aim); the bow wrist reached out along the shoulder line carried on (FORM_REACH of it
# past the left shoulder, [raise] up), so bow arm, shoulders and the draw shoulder make one T; the
# string hand at the anchor ([anchor_up] from the jaw, toward the eye), its elbow pole back along the
# arrow so the elbow lies on its line (its pole moved [elbow_x] along the body's left, to keep it there
# when the shoulders shrug); the head turned back to the target and pitched [look] more.
FORM_TURN = [("spine_01", TURN, -24.0), ("spine_02", TURN, -28.0), ("spine_03", TURN, -28.0)]
# The neck and head turned back to the target about their own leaned up (each turn is about the
# character's axes: turned about the plain up after the lean, the head rolled over onto its right
# side, where the string hand anchors).
FORM_LOOK = [("neck_01", 40.0), ("Head", 38.0)]
FORM_REACH = 1.5
FORM_FOREARM = 0.27


def form(pitch: float, lean: float, raise_: float = 0.0, anchor_up: float = 0.0, look: float = 0.0, nock: float = 1.0,
		back: float = 0.0, out: float = 0.0, girdle: float = 0.0, shrug: float = 0.0, elbow_x: float = 0.0, yaw: float = 0.0) -> list:
	"""Drawn [nock] of the way at an aim [pitch] degrees up (see above)."""
	t = math.radians(pitch)
	x, y, z = BOW_UP
	length = (x, y * math.cos(t) + z * math.sin(t), -y * math.sin(t) + z * math.cos(t))
	string = (-0.04 - out, 0.13, 0.0)
	# The anchor turned with the head (the lean and the look tip it back): by the cheek in its frame,
	# not inside the back of the skull.
	anchor = tuple(Quaternion(LIFT, math.radians(lean + look)) @ Vector((-0.14 - out, 0.03 + back, -0.04 + anchor_up)))
	# The elbow toward the arrow's line a forearm (FORM_FOREARM) back from the string hand.
	behind = (elbow_x, FORM_FOREARM * math.cos(t), -FORM_FOREARM * math.sin(t))
	pole = [("hand_l", tuple(Vector(string) + Vector(behind)), 1.0 - nock), ("Head", tuple(Vector(anchor) + Vector(behind)), nock)]
	looks = [turn for bone, degrees in FORM_LOOK for turn in ((bone, LIFT, -lean), (bone, TURN, degrees - (yaw if bone == "neck_01" else 0.0)), (bone, LIFT, lean))]
	turned = [(bone, TURN, degrees + yaw * share) for (bone, _, degrees), share in zip(FORM_TURN, (0.3, 0.35, 0.35))]
	return turned + [("clavicle_r", TURN, girdle), ("clavicle_l", LIFT, shrug), ("clavicle_r", LIFT, shrug), ("spine_01", LIFT, lean * 0.3), ("spine_02", LIFT, lean * 0.35), ("spine_03", LIFT, lean * 0.35)] + looks + [
		("Head", LIFT, look),
		("upperarm_l", ([("upperarm_l", (0.0, 0.0, raise_), 1.0 + FORM_REACH), ("upperarm_r", (0.0, 0.0, 0.0), -FORM_REACH)],
			(1.0, 0.1, -0.5)), REACH), ("hand_l", (length, (1.0, 0.0, 0.1)), GRASP),
		("upperarm_r", ([("hand_l", string, 1.0 - nock), ("Head", anchor, nock)], pole), REACH),
		("hand_r", Vector((0.1, -1.0, 0.0)), AIM)]


FLAT_FORM = {"pitch": 0.0, "lean": 1.0, "raise_": 0.03, "out": 0.0}
# The lob's volley (677 amended (2); Jeff picked B, the shoulders shrugged into the T): drawn at a
# fixed LOB_PITCH (Client3D, 70 degrees: the arrow's line, nock to bow hand) for every lob, B's lean and
# shrug taken further for the steeper aim and the elbow's pole moved to keep it on the line.
SKY_FORM = {"pitch": 70.0, "lean": 38.0, "shrug": 45.0, "raise_": 0.19, "anchor_up": 0.12, "out": 0.02, "look": 8.0, "girdle": 15.0, "elbow_x": -0.12, "yaw": -16.0}
SKY_DRAWN = form(**SKY_FORM)
FLAT_DRAWN = form(**FLAT_FORM)


# The guide's beckon (companions' guide_wait 2: she waits at a corner, a door or an exit for the
# one she leads, turned to him by the server): one arm up before her, its forearm scooping in
# toward her twice ("come on"), the chest a little forward, the head tipped toward the arm. On
# the right arm (Beckon_R), or the left (Beckon_L) when the right hand holds something.
def beckon(side: str, scoop: float) -> list:
	"""The beckoning arm up, its hand [scoop] of the way in (0 fingers up, the palm to him; 1 tipped
	back toward her, the palm up and ahead)."""
	x = -1.0 if side == "r" else 1.0
	fingers_way = Vector((0.0, -0.2 + 0.8 * scoop, 1.0 - 0.2 * scoop)).normalized()
	# Ahead, square to the fingers; turned out toward its own side as much as the hand's roll turns it
	# in (measured: 40 degrees toward her middle without it).
	palm = Vector((0.8 * x, -fingers_way.z, fingers_way.y)).normalized()
	# The hand open (the coordinator: a fist reads as a cheer), its fingers straight; its own +Y the
	# fingers, its palm its -Z: so held (GRASP) with its length (+Z) away from the palm.
	fingers = [(f"{finger}_0{joint}_{side}", fingers_way, AIM) for finger in ("index", "middle", "ring", "pinky") for joint in (1, 2, 3)]
	return [("upperarm_" + side, Vector((0.45 * x, -0.75, 0.42)), AIM),
		("lowerarm_" + side, Vector((0.3 * x, -0.62 + 0.72 * scoop, 0.72 + 0.25 * scoop)), AIM),
		("hand_" + side, (tuple(-palm), tuple(fingers_way.cross(palm))), GRASP)] + fingers + [
		("spine_03", LIFT, -4.0), ("Head", TILT, 6.0 * x), ("Head", LIFT, -4.0 * scoop)]


for side, name in (("r", "Beckon_R"), ("l", "Beckon_L")):
	CLIPS[name] = {"keys": [
		(0.0, P("Idle_Loop", 0.0)), (0.2, P("Idle_Loop", 0.2, beckon(side, 0.0))), (0.36, P("Idle_Loop", 0.36, beckon(side, 1.0))),
		(0.5, P("Idle_Loop", 0.5, beckon(side, 0.1))), (0.64, P("Idle_Loop", 0.64, beckon(side, 1.0))), (0.9, P("Idle_Loop", 0.9)),
	]}
CLIPS["Bow_Idle_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, BOW_LOW)),
	(1.25, P("Idle_Loop", 1.25, BOW_LOW + [("spine_02", LIFT, -2.0)])),
	(2.5, P("Idle_Loop", 0.0, BOW_LOW)),
]}
# The draw: nocked low, the bow raised to the target as the string hand comes up before the
# chest, then drawn back along the arrow's line to the jaw.
CLIPS["Bow_Draw"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, BOW_LOW)),
	(0.15, P("Idle_Loop", 0.15, LIFTING)),
	(0.3, P("Idle_Loop", 0.3, NOCK)),
	(0.42, P("Idle_Loop", 0.4, side_on(0.35) + [("clavicle_r", TURN, 20.0)] + bow_arm(0.4, -0.14, -0.12, (-0.05, 0.0, 1.0))
		+ string_arm(0.12, (-1.0, -0.2, 0.1), out=0.1))),
	(0.55, P("Idle_Loop", 0.5, side_on(0.6) + [("clavicle_r", TURN, 15.0)] + bow_arm(0.45, -0.13, 0.0, BOW_UP) + string_arm(0.25, (-1.0, -0.1, 0.0), out=0.1))),
	(0.68, P("Idle_Loop", 0.6, side_on(0.95) + bow_arm(0.48, -0.15, 0.04, BOW_UP) + string_arm(0.5, (-1.0, 0.3, -0.3), out=0.08))),
	(0.8, P("Idle_Loop", 0.7, form(**FLAT_FORM, nock=0.7))),
	(1.0, P("Idle_Loop", 0.9, FLAT_DRAWN)),
]}
CLIPS["Bow_Hold_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, FLAT_DRAWN)),
	(0.75, P("Idle_Loop", 0.75, [("spine_02", LIFT, 1.0)] + FLAT_DRAWN)),
	(1.5, P("Idle_Loop", 0.0, FLAT_DRAWN)),
]}
CLIPS["Bow_Loose"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, FLAT_DRAWN)),
	# The release (Jeff: "firing animation is awkward"): the string hand slides back along the
	# jaw past the ear, the bow arm dropping a touch with the string's kick; held a moment; then
	# the hand back to the nock and the bow down.
	(0.08, P("Idle_Loop", 0.08, form(**{**FLAT_FORM, "raise_": FLAT_FORM["raise_"] - 0.02}, back=0.09))),
	(0.3, P("Idle_Loop", 0.3, form(**{**FLAT_FORM, "raise_": FLAT_FORM["raise_"] - 0.04}, back=0.1))),
	(0.6, P("Idle_Loop", 0.6, NOCK)),
	(0.8, P("Idle_Loop", 0.8, LIFTING)),
	(1.0, P("Idle_Loop", 1.0, BOW_LOW)),
]}
# The arrow set again with the bow kept up (928 amended (1); the coordinator on ui-design's cycle strip:
# drawn again through Bow_Loose's NOCK the bow dropped to the chest and came back up between two quick
# shots): from Bow_Loose's 0.3 key, the bow on the line and the string hand back past the ear, the
# string hand comes forward to the string at the bow, the bow arm held on the line (the drawn form at
# nock 0), and ends on Bow_Draw's 0.55 key, from which Client3D's pull goes on. Key for key with
# Bow_Renock_Sky.
BOW_RENOCK = 0.25
CLIPS["Bow_Renock"] = {"keys": [
	(0.0, P("Idle_Loop", 0.3, form(**{**FLAT_FORM, "raise_": FLAT_FORM["raise_"] - 0.04}, back=0.1))),
	(0.13, P("Idle_Loop", 0.4, form(**FLAT_FORM, nock=0.0))),
	(BOW_RENOCK, P("Idle_Loop", 0.5, side_on(0.6) + [("clavicle_r", TURN, 15.0)] + bow_arm(0.45, -0.13, 0.0, BOW_UP)
		+ string_arm(0.25, (-1.0, -0.1, 0.0), out=0.1))),
]}

# The lob (677, pc-character's side; combat's lob, the bow aimed at the sky): the draw, the hold
# and the release key for key with Bow_Draw, Bow_Hold and Bow_Loose (so Client3D scrubs and
# crossfades them alike), from the raise on the bow arm turned up SKY_PITCH about its shoulder,
# the bow's length turned back with it, the trunk leaning back and the head lifted to look along
# the arrow, the string hand still anchored at the jaw. Every lob is drawn at Client3D.LOB_PITCH,
# 70 degrees (677 amended (2): the volley leaves steep, whatever its reach).
SKY_PITCH = 64.0
# The bow's length turned back less than the arm (the trunk's lean carries it the rest), so it
# stands to the arrow as the flat draw's does (at the full pitch it lay 6 degrees farther back).
SKY_BOW_TILT = 58.0
SKY_LEAN = [("spine_01", LIFT, 9.0), ("spine_02", LIFT, 11.0), ("spine_03", LIFT, 9.0), ("Head", LIFT, 18.0)]


def pitched(ahead: float, up: float, share: float) -> tuple:
	"""(ahead, up) turned up SKY_PITCH x [share] about the shoulder."""
	a = math.radians(SKY_PITCH * share)
	return ahead * math.cos(a) - up * math.sin(a), ahead * math.sin(a) + up * math.cos(a)


def sky_bow(ahead: float, out: float, up: float, length: tuple, share: float = 1.0) -> list:
	"""bow_arm aimed up SKY_PITCH x [share], the bow's length turned back SKY_BOW_TILT x [share]."""
	a, u = pitched(ahead, up, share)
	t = math.radians(SKY_BOW_TILT * share)
	x, y, z = length
	return bow_arm(a, out, u, (x, y * math.cos(t) + z * math.sin(t), -y * math.sin(t) + z * math.cos(t)))


def sky_lean(share: float = 1.0, head: float = 1.0) -> list:
	"""SKY_LEAN [share] of the way, the head's [head] of it (lifted only once the string hand has
	passed the chin: lifted early, the hand came up through the jaw)."""
	return [(bone, axis, degrees * share * (head if bone == "Head" else 1.0)) for bone, axis, degrees in SKY_LEAN]


CLIPS["Bow_Draw_Sky"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, BOW_LOW)),
	(0.15, P("Idle_Loop", 0.15, LIFTING)),
	(0.3, P("Idle_Loop", 0.3, NOCK)),
	(0.42, P("Idle_Loop", 0.4, side_on(0.35) + [("clavicle_r", TURN, 20.0)] + sky_bow(0.4, -0.14, -0.12, (-0.05, 0.0, 1.0), 0.5)
		+ string_arm(0.12, (-1.0, -0.2, 0.1), out=0.12) + sky_lean(0.5, 0.0))),
	(0.55, P("Idle_Loop", 0.5, side_on(0.6) + [("clavicle_r", TURN, 15.0)] + sky_bow(0.45, -0.13, 0.0, BOW_UP, 0.85)
		+ string_arm(0.25, (-1.0, -0.1, 0.0), out=0.16) + sky_lean(0.85, 0.0))),
	(0.68, P("Idle_Loop", 0.6, side_on(0.95) + sky_bow(0.48, -0.15, 0.04, BOW_UP) + string_arm(0.5, (-0.8, 0.5, 0.6), out=0.24) + sky_lean(1.0, 0.3))),
	(0.8, P("Idle_Loop", 0.7, form(**SKY_FORM, nock=0.7))),
	(1.0, P("Idle_Loop", 0.9, SKY_DRAWN)),
]}
CLIPS["Bow_Hold_Sky_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, SKY_DRAWN)),
	(0.75, P("Idle_Loop", 0.75, [("spine_02", LIFT, 1.0)] + SKY_DRAWN)),
	(1.5, P("Idle_Loop", 0.0, SKY_DRAWN)),
]}
CLIPS["Bow_Loose_Sky"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, SKY_DRAWN)),
	(0.08, P("Idle_Loop", 0.08, form(**{**SKY_FORM, "raise_": SKY_FORM["raise_"] - 0.02}, back=0.09))),
	(0.3, P("Idle_Loop", 0.3, form(**{**SKY_FORM, "raise_": SKY_FORM["raise_"] - 0.04}, back=0.1))),
	(0.6, P("Idle_Loop", 0.6, NOCK)),
	(0.8, P("Idle_Loop", 0.8, LIFTING)),
	(1.0, P("Idle_Loop", 1.0, BOW_LOW)),
]}
CLIPS["Bow_Renock_Sky"] = {"keys": [
	(0.0, P("Idle_Loop", 0.3, form(**{**SKY_FORM, "raise_": SKY_FORM["raise_"] - 0.04}, back=0.1))),
	(0.13, P("Idle_Loop", 0.4, form(**SKY_FORM, nock=0.0))),
	(BOW_RENOCK, P("Idle_Loop", 0.5, side_on(0.6) + [("clavicle_r", TURN, 15.0)] + sky_bow(0.45, -0.13, 0.0, BOW_UP, 0.85)
		+ string_arm(0.25, (-1.0, -0.1, 0.0), out=0.16) + sky_lean(0.85, 0.0))),
]}

# Visible work (566, pc-character's side; Jeff: "town people need to be doing activities to better
# the town, chopping wood ... building a half constructed building"): the work a resident shows,
# looped, a tool in the right hand (art-kit's tool.*: the grip at the origin, the length +y, the
# edge or face +x, so GRASP's length and side are the tool's).


def right_arm(ahead: float, out: float, up: float, pole: tuple) -> list:
	"""The right wrist [ahead], [out] (to its right) and [up] of its shoulder, the elbow toward [pole]."""
	return [("upperarm_r", ([("upperarm_r", (-out, -ahead, up), 1.0)], pole), REACH)]


def left_arm(ahead: float, out: float, up: float, pole: tuple) -> list:
	"""The left wrist [ahead], [out] (to its left) and [up] of its shoulder, the elbow toward [pole]."""
	return [("upperarm_l", ([("upperarm_l", (out, -ahead, up), 1.0)], pole), REACH)]


# Chopping: both hands on the haft, each placed (REACH) so neither forearm crosses the chest
# (Axe_Overhead's hold did, for the brute): ready, the head resting toward the block ahead and
# low; raised over the right shoulder, the head up behind; brought down ahead into the block,
# the trunk bowing into it; a breath, again. The right wrist within reach of its shoulder (0.46 m:
# farther, the arm stops short and the left hand missed the haft by 0.33 m); the haft along
# [haft] from the left hand, at its butt, through the right, CHOP_GRIP between them (Client3D
# slides tool.axe, its origin at the butt, that far and a little over down the right hand); its
# edge toward [edge] made square to it.
CHOP_GRIP = 0.18
# The trunk turned, the right shoulder brought forward (the base holds it 0.12 m back): the axe
# out in front, the left forearm clear of the chest.
SQUARED = [("spine_02", TURN, 18.0), ("spine_03", TURN, 14.0)]
# Where a hand holds a thing, from its wrist in its own bone's axes here: Client3D's hand socket,
# (0, HAND_GRIP, HAND_PALM) in Godot's, whose bone axes are these turned (x there is z here, z there
# is -x here); a thing held lies along the socket's +y, the right bone's +z here, the left's -z.
# Chop_Loop was authored with the socket at (0, 0.10, 0.03), as here. The socket moved into the
# mitten's middle, (0, 0.07, 0.005) (451 amended (2)), and the shipped clip still keeps the left hand
# on the haft by anim_rig_test's measure. Authored again with the new hold, the left forearm went 6 cm
# into the chest at 0.55 s, so a new hold here needs CHOP_* re-posed too.
HOLD_AT = (-0.03, 0.10, 0.0)


def grasped(length: Vector, side: Vector) -> tuple:
	"""The hand's axes (x, y, z) here as GRASP turns it to [length] and [side]."""
	z = length.normalized()
	x = -(side - z * side.dot(z)).normalized()
	return x, z.cross(x), z


def holding(length: Vector, side: Vector) -> Vector:
	"""From the wrist to where the hand holds, the hand GRASPed to [length] and [side]."""
	x, y, _z = grasped(length, side)
	return x * HOLD_AT[0] + y * HOLD_AT[1]


def chop(right: tuple, haft: tuple, edge: tuple, poles: tuple = ((-1.0, 0.3, -0.5), (0.8, -0.6, -0.4)), grip: float = -CHOP_GRIP) -> list:
	"""The right wrist at [right] = (ahead, out to its right, up) of the right shoulder; the haft
	along [haft] = (ahead, to the right, up) from the butt toward the head, the left hand's hold
	[grip] up it from the right's (CHOP_GRIP back down it, a woodcutter's), each hand turned along
	it (GRASP), the left wrist placed for its hold from the right wrist as posed (the base turns the
	shoulders: the right one sat 0.12 m back of the left)."""
	length = Vector((-haft[1], -haft[0], haft[2])).normalized()
	e = Vector(edge)
	e = (e - length * e.dot(length)).normalized()
	# Both hands wrapping the haft from the same side (the left's turned end for end, its side too).
	left = holding(length, e) + length * grip - holding(-length, -e)
	return SQUARED + right_arm(right[0], right[1], right[2], poles[0]) + [
		("upperarm_l", ([("hand_r", tuple(left), 1.0)], poles[1]), REACH),
		("hand_r", (tuple(length), tuple(e)), GRASP), ("hand_l", (tuple(-length), tuple(-e)), GRASP)]


CHOP_READY = chop((0.45, 0.04, 0.0), (0.85, 0.0, -0.5), (0.0, 0.0, -1.0), ((-1.0, 0.3, -0.5), (1.0, -0.6, -0.1))) + [
	("spine_02", LIFT, -2.0)]
CHOP_UP = chop((0.16, 0.06, 0.38), (-0.4, 0.1, 0.9), (0.0, -1.0, 0.45)) + [("spine_02", LIFT, 8.0), ("spine_03", LIFT, 4.0)]
# Halfway down, the head high ahead (between the raise and the strike, each hand solved, not
# their blend: blended, the left left the haft and the head dipped into the body).
CHOP_SWING = chop((0.34, 0.02, 0.22), (0.45, 0.05, 0.9), (0.0, -1.0, 0.0)) + [("spine_02", LIFT, 2.0)]
CHOP_DOWN = chop((0.44, -0.16, -0.2), (0.8, -0.1, -0.55), (0.0, 0.0, -1.0)) + [
	("spine_01", LIFT, -14.0), ("spine_02", LIFT, -10.0), ("Head", LIFT, 10.0)]
CLIPS["Chop_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, CHOP_READY)),
	(0.45, P("Idle_Loop", 0.45, CHOP_UP)),
	(0.54, P("Idle_Loop", 0.54, CHOP_SWING)),
	(0.62, P("Idle_Loop", 0.62, CHOP_DOWN, move=(0.0, -0.04, -0.05))),
	(0.8, P("Idle_Loop", 0.8, CHOP_DOWN)),
	(1.3, P("Idle_Loop", 1.3, CHOP_READY + [("spine_02", LIFT, 2.0)])),
	(1.6, P("Idle_Loop", 0.0, CHOP_READY)),
]}
# The axe overhead, both hands (451 amended (2), step 4; Jeff: "great axe model attachment needs
# fixing, it held sideways by player and draugr"): each hand turned along the haft (GRASP), the
# left one GREAT_GRIP up it from the right, at the giant axe's grip_2 (art-kit's), so Client3D's
# HandReach has only a little left to bring it onto the haft; ready with the head up before the
# body, raised over the right shoulder, swung through high ahead, brought down ahead and low, the
# trunk bowing into it. Every hold keeps the left wrist within reach of its shoulder (0.52 m).
GREAT_GRIP = 0.45
# Swung over and down, the edge leads (451 amended (3)): the game lays a held weapon's edge along the fingers
# (HELD_EDGE_TURN), edge x haft of what chop() is given, so a blow in the body's own upright plane takes the side,
# as the pick's does (PICK_SIDE). Given ahead or down, as before, the head swung flat. The ready keeps its own.
AXE_SIDE = (1.0, 0.0, 0.0)


def rolled(haft: tuple, edge: tuple, degrees: float) -> tuple:
	"""chop()'s [edge] (Blender's own axes) turned [degrees] round the haft [haft] = (ahead, to the right, up)."""
	length = Vector((-haft[1], -haft[0], haft[2])).normalized()
	e = Vector(edge)
	e = (e - length * e.dot(length)).normalized()
	return tuple(Quaternion(length, math.radians(degrees)) @ e)


# Ready to fight with a two-hander (451 amended (6), Jeff's picks on C:/dev/review/decisions/axe-stance.md,
# 11-12: A, "the stance turned", the edge out ahead and down, not up at her face). The right hand turned a
# quarter round the haft (READY_ROLL) from the first ready, the grip point and the haft's line held where Jeff
# approved them, so the head's place and the edge are his (the game then turned the drawn piece the same
# quarter, Client3D.HAFT_TURN, now gone); the right elbow out to her side instead of back and down. The grip held
# is the game's own: Client3D's hand_r socket, (-0.005, 0.07, 0) in this hand's frame, not HOLD_AT (3 cm farther
# along the fingers), whose turn about the haft moved the game's grip 5 cm (the first take of this mend, measured
# in game); here within 1 mm in Blender, the haft to 0.01 degree. The first ready bent the right wrist 148
# degrees back on the forearm (C:/dev/review/animation/wrists_blender.png; Jeff's v0.1.213 report, "wrist bends
# at non anatomic angle"), here 20 bent and 22 twisted (anim_rig_test's _wrist_turn, its bars 60 and 45).
# Every two-hander the left hand reaches for (both axes, the Tomb Sledge, the Chief's pick-hammer, the pick)
# plays it, so each is held so turned in its ready; the axes' blows (Axe_Sweep, Axe_Overhead) start and end on it.
READY_HAFT = (0.57, -0.4, 0.66)
READY_ROLL = 90.0
AXE_READY = chop((0.108, -0.016, -0.358), READY_HAFT, rolled(READY_HAFT, (0.0, -1.0, 0.0), READY_ROLL),
	((0.0, 1.0, 0.0), (0.8, -0.6, -0.4)), grip=GREAT_GRIP)
AXE_UP = chop((0.2, 0.0, 0.0), (-0.3, -0.3, 0.9), AXE_SIDE, grip=GREAT_GRIP) + [
	("spine_02", LIFT, 10.0), ("spine_03", LIFT, 5.0)]
AXE_SWING = chop((0.22, 0.0, -0.12), (0.4, -0.35, 0.85), AXE_SIDE, grip=GREAT_GRIP) + [("spine_02", LIFT, 2.0)]
AXE_DOWN = chop((0.0, -0.05, 0.02), (0.6, -0.4, -0.55), AXE_SIDE, grip=GREAT_GRIP) + [
	("spine_01", LIFT, -16.0), ("spine_02", LIFT, -12.0), ("Head", LIFT, 14.0)]
# Standing ready with it, both hands on the haft (Client3D plays it on the upper layer while
# HandReach holds the left hand there, so the left arm isn't stretched for it).
CLIPS["Axe_Ready_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, AXE_READY)),
	(1.25, P("Idle_Loop", 1.25, AXE_READY + [("spine_02", LIFT, -2.0)])),
	(2.5, P("Idle_Loop", 0.0, AXE_READY)),
]}
# Running with a two-hander (TASK 16; Jeff's v0.1.213 report, "running with axe, chars left arm clips into head, and
# wrist bends at non anatomic angle"): the run's own arm swing carried the haft across the face with the left hand
# pinned to it (grip_2 2.2 to 3.4 cm from the face; C:/dev/review/animation/axe_run/table.md). Carried low across the
# body (the coordinator, 11-25 04:23, and its rework call on the Lenovo strip of 1d3acca3f, where the first carry's
# head stood level with the face side on): the right hand ahead of the right hip, the haft across the body nearly
# level (0.91 of it to the left), the left hand on it GREAT_GRIP up, the weapon's head out past the left hip and under
# the shoulder line. Its edge between the haft's rule (the length crossed with ahead) and the body's left,
# CARRY_EDGE_LEFT parts left to one of the rule: the rule alone turned the right wrist 63 to 68 degrees, the left alone
# bent it 73 to 84. Only the arms are taken (AnimRig's carry layer: the clavicles down), so it is posed without
# SQUARED, the trunk left to the run. Of twenty placings measured on both bodies with the five two-handers
# (C:/dev/review/animation/axe_run/carry_view_table.md: the whole piece against the head's mesh through the low
# camera from each side, quarter, the front and the back), this one cleared the head in every view (13 cm or more
# at the nearest zoom, 4.5 at the playing zoom's sides), kept the weapon's head 1 cm or more under the shoulder line
# and the top 9.8 cm under the chin,
# both wrists within 52 degrees (twist 44), and the haft off the thighs at the sprint's knee lift (4.8 cm).
CARRY_HAFT = (0.58, -0.77, 0.06)
CARRY_RIGHT = (0.33, 0.06, -0.28)
CARRY_EDGE_LEFT = 1.5
_carry_length = Vector((-CARRY_HAFT[1], -CARRY_HAFT[0], CARRY_HAFT[2])).normalized()
AXE_CARRY = chop(CARRY_RIGHT, CARRY_HAFT,
	tuple((_carry_length.cross(Vector((0.0, -1.0, 0.0))).normalized() + Vector((CARRY_EDGE_LEFT, 0.0, 0.0))).normalized()),
	((-0.6, 0.6, -0.5), (1.0, -0.3, -0.6)), grip=GREAT_GRIP)[len(SQUARED):]
CLIPS["Axe_Carry_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, AXE_CARRY)),
	(1.0, P("Idle_Loop", 0.0, AXE_CARRY)),
]}
# The war hammer's blow, one-handed (the coordinator, on 451 amended (2)'s cut: Axe_Overhead put
# the left hand up beside a one-handed haft, holding nothing): the right arm alone raises it over
# the right shoulder and brings it down ahead, its face (an item's +x, turned to the fingers,
# Client3D's HELD_EDGE_TURN) leading; the left forearm kept forward at the waist, out of its way.


def one_hand(right: tuple, length: tuple, face: tuple, pole: tuple = (-1.0, 0.3, -0.5)) -> list:
	"""The right wrist at [right] = (ahead, out to its right, up) of the shoulder, the held piece's
	length along [length] and its face (toward the fingers) along [face], both in the body's axes."""
	l = Vector(length).normalized()
	f = Vector(face)
	f = (f - l * f.dot(l)).normalized()
	return right_arm(right[0], right[1], right[2], pole) + [("hand_r", (tuple(l), tuple(l.cross(f))), GRASP)]


GUARDING_LEFT = [("upperarm_l", LIFT, 15.0), ("lowerarm_l", LIFT, 70.0), ("upperarm_l", TURN, -10.0)]
MACE_READY = one_hand((0.22, 0.12, -0.32), (0.0, -0.5, 0.85), (0.0, -1.0, 0.0)) + GUARDING_LEFT
MACE_UP = one_hand((0.02, 0.14, 0.32), (0.0, 0.55, 0.85), (0.0, 0.0, 1.0)) + GUARDING_LEFT + [
	("spine_02", TURN, 14.0), ("spine_02", LIFT, 6.0)]
MACE_SWING = one_hand((0.32, 0.1, 0.22), (0.0, -0.75, 0.65), (0.0, -0.65, -0.75)) + GUARDING_LEFT + [("spine_02", TURN, -4.0)]
MACE_DOWN = one_hand((0.46, 0.06, -0.12), (0.0, -0.95, -0.3), (0.0, 0.3, -1.0)) + GUARDING_LEFT + [
	("spine_02", TURN, -14.0), ("spine_01", LIFT, -10.0), ("spine_02", LIFT, -6.0)]
CLIPS["Mace_Overhead"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, MACE_READY)),
	(0.3, P("Idle_Loop", 0.0, MACE_UP)),
	(0.4, P("Idle_Loop", 0.0, MACE_SWING)),
	(0.48, P("Idle_Loop", 0.0, MACE_DOWN, move=(0.0, -0.05, -0.03))),
	(0.62, P("Idle_Loop", 0.0, MACE_DOWN, move=(0.0, -0.05, -0.03))),
	(1.0, P("Idle_Loop", 0.0, MACE_READY)),
]}
# The spear's jab (Jeff on v0.1.187: "spear needs a jabbing animation instead of slash"): the
# right hand at the waist, the shaft level along the facing (one_hand), drawn back with the right
# shoulder, then driven straight ahead, the trunk turning in behind it and a half step forward, the
# point running out along the line it lies on; held there a moment, then brought back. The left
# hand kept forward at the waist (a shield's arm, GUARDING_LEFT). The shaft dips a little so the
# point comes in at a body's chest from two cells off.
SPEAR_AHEAD = (0.0, -1.0, 0.04)
SPEAR_FACE = (0.0, 0.0, 1.0)
SPEAR_POLE = (-1.0, 0.6, -0.4)
SPEAR_READY = one_hand((0.24, 0.14, -0.28), SPEAR_AHEAD, SPEAR_FACE, SPEAR_POLE) + GUARDING_LEFT
SPEAR_DRAWN = one_hand((-0.02, 0.18, -0.3), SPEAR_AHEAD, SPEAR_FACE, SPEAR_POLE) + GUARDING_LEFT + [
	("spine_02", TURN, -16.0), ("spine_03", TURN, -8.0)]
SPEAR_OUT = one_hand((0.46, 0.06, -0.24), SPEAR_AHEAD, SPEAR_FACE, SPEAR_POLE) + GUARDING_LEFT + [
	("spine_02", TURN, 14.0), ("spine_03", TURN, 8.0), ("spine_01", LIFT, -6.0)]
CLIPS["Spear_Thrust"] = {"keys": [
	(0.0, P("Sword_Idle", 0.0, SPEAR_READY)),
	(0.2, P("Sword_Idle", 0.0, SPEAR_DRAWN, move=(0.0, 0.04, 0.0))),
	(0.32, P("Sword_Idle", 0.0, SPEAR_OUT, move=(0.0, -0.12, -0.02))),
	(0.44, P("Sword_Idle", 0.0, SPEAR_OUT, move=(0.0, -0.12, -0.02))),
	(0.8, P("Sword_Idle", 0.0, SPEAR_READY)),
]}
# The dagger's stab (930; the coordinator's line from ui-design's dagger4/5 reads: the free left hand, never
# keyed, swung out ahead on the trunk's counter-turn, 0.46 m before the blade came, and read as the stab at
# 8 m, the blade landing low at the belly): the free hand held in a fist guard at the chest throughout
# (DAGGER_GUARD, keyed against the counter-turn so it never swings out), the blade drawn back to the hip
# with the right shoulder turned away, then thrust straight ahead at chest height (one_hand), the right
# shoulder turned in behind it and a half step in; home by 0.55. Keys and timing as before (contact 0.17).
DAGGER_AHEAD = (0.0, -1.0, 0.06)
DAGGER_FACE = (0.0, 0.0, 1.0)
DAGGER_POLE = (-1.0, 0.6, -0.4)
DAGGER_GUARD = left_arm(-0.06, -0.02, -0.24, (1.0, 0.3, -0.6))
# Against the counter-turn (the left shoulder comes forward with it), the guard's wrist held back by as much.
DAGGER_GUARD_TURNED = left_arm(-0.09, -0.02, -0.24, (1.0, 0.3, -0.6))
DAGGER_GUARD_TURNED_FAR = left_arm(-0.17, -0.02, -0.24, (1.0, 0.3, -0.6))
DAGGER_DRAWN = one_hand((-0.04, 0.18, -0.28), DAGGER_AHEAD, DAGGER_FACE, DAGGER_POLE) + DAGGER_GUARD_TURNED + [("spine_02", TURN, -12.0)]
DAGGER_OUT = one_hand((0.5, 0.02, -0.18), DAGGER_AHEAD, DAGGER_FACE, DAGGER_POLE) + DAGGER_GUARD + [
	("spine_02", TURN, 18.0), ("spine_01", LIFT, -6.0)]
CLIPS["Dagger_Stab"] = {"keys": [
	(0.0, P("Sword_Idle", 0.0, DAGGER_GUARD)),
	(0.12, P("Sword_Idle", 0.0, DAGGER_DRAWN)),
	(0.24, P("Sword_Idle", 0.0, DAGGER_OUT, move=(0.0, -0.06, 0.0))),
	(0.55, P("Sword_Idle", 0.0, DAGGER_GUARD)),
]}
# The sword's slashes (338 amended, pc-character's side; Jeff: "sword swings a little too fast",
# "a small reset to guard between slashes"): from a guard (the hand before the right shoulder, the
# blade up and back past it, clear of the face; the coordinator on the strip), a short wind-up, the
# cut across the front, a follow-through, and back to the guard by the clip's end, so a string of
# blows settles to it between each. Forehand (right to left) and backhand (left to right); Client3D
# picks one not the last, so they alternate; a wind-up (the sword's 2 ticks) stretches the lead.
# one_hand: the wrist (ahead, out to its right, up) of the shoulder, the blade's length and its edge
# (face) in the body's axes (left +X, ahead -Y, up +Z). About 0.7 s natural, a blow every 7 ticks.
SWORD_GUARD = one_hand((0.2, 0.12, -0.22), (-0.25, 0.3, 0.92), (0.0, -1.0, 0.3)) + GUARDING_LEFT
SLASH_KEYS = (0.0, 0.18, 0.27, 0.36, 0.44, 0.7)
# 338 amended (3) (Jeff on v0.1.198: "it feels like im just punching with a sword in my hand"): the
# arm alone swung, the trunk square and upright, so the cut read as a thrust from the shoulder. Now
# the body is in it: the wind-up coils the hips and shoulders away, the blade raised high over the
# shoulder it starts from; the cut runs high to low on a diagonal across the front, the trunk
# unwinding through it, leaning in on a half-step lunge; the follow-through carries it low past the
# far hip, the trunk turned after it; then back to the guard. Same keys, same 0.7 s.
# The shield works through the cut (Jeff, 2026-11-07: "sword attacks with a shield in one hand seem
# like the shield is just along for the ride"; the coordinator's approval): the plain slashes held
# the left arm in one bend (GUARDING_LEFT) at every key. With a shield on the left forearm (its face
# out of the forearm's back, the bone's -X, as GUARD has it) its arm keys its own path, the sword arm,
# trunk, steps and timing the plain slash's: at guard and on the forehand's wind-up the shield faces
# SHIELD_FRONT_LEFT, 45 degrees round to the left of ahead, the front edge of what a lowered shield
# guards (combat's World.lowered_guard: the holder's left, 45 to 135 degrees, at half; ahead only a
# raised one), pushed out toward the foe as the sword goes back; the backhand's wind-up has it low
# and out to the left, clear under the sword coming over the left shoulder; on the cut and the
# follow-through it is drawn back to the left flank, facing SHIELD_FLANK (90 degrees, the middle of
# that arc; the forehand's higher and wider, its blade passing low on that side), never behind the
# body nor across to the right; then back to guard. Nothing in a swing
# lowers it on the server (combat), so none is shown.
SHIELD_FRONT_LEFT = (0.71, -0.71, 0.0)
SHIELD_FLANK = (1.0, -0.05, 0.0)
def shield_pose(upper: tuple, fore: tuple, face: tuple) -> list:
	"""The shield arm: the upper arm along [upper], the forearm along [fore], the shield's face (the
	forearm's back, its -X) toward [face] (body axes: +X left, -Y ahead, +Z up), made square to it."""
	y = Vector(fore).normalized()
	f = Vector(face)
	f = (f - y * f.dot(y)).normalized()
	z = (-f).cross(y)
	return [("upperarm_l", Vector(upper).normalized(), AIM), ("lowerarm_l", (tuple(z), tuple(f)), GRASP)]
SHIELD_GUARD = shield_pose((0.35, -0.45, -0.82), (-0.35, -0.55, 0.75), SHIELD_FRONT_LEFT)
SHIELD_OUT = shield_pose((0.45, -0.75, -0.45), (-0.2, -0.55, 0.8), SHIELD_FRONT_LEFT)
SHIELD_LOW_OUT = shield_pose((0.55, -0.25, -0.8), (0.35, -0.85, 0.15), (0.45, -0.9, 0.0))
SHIELD_DRAWN = shield_pose((0.55, 0.15, -0.82), (0.22, -0.88, 0.4), SHIELD_FLANK)
# The forehand's cut runs down to the low left, through where SHIELD_DRAWN sits: its shield drawn
# back higher and out to the side, off the blade's path.
SHIELD_DRAWN_HIGH = shield_pose((0.8, 0.15, -0.55), (0.2, -0.75, 0.6), SHIELD_FLANK)
SWORD_ARM_GUARD = one_hand((0.2, 0.12, -0.22), (-0.25, 0.3, 0.92), (0.0, -1.0, 0.3))
def slash(way: float, shield: bool = False) -> list:
	"""A slash's keys: [way] 1 forehand (high right to low left), -1 backhand (high left to low right);
	[shield]: the left arm working a shield (above), else held in GUARDING_LEFT."""
	left_guard = SHIELD_GUARD if shield else GUARDING_LEFT
	left_wind = (SHIELD_OUT if way > 0.0 else SHIELD_LOW_OUT) if shield else GUARDING_LEFT
	left_drawn = (SHIELD_DRAWN_HIGH if way > 0.0 else SHIELD_DRAWN) if shield else GUARDING_LEFT
	# Kept clear of the wielder (Jeff on the strip: "check for collisions with the body"; anim_rig_test
	# _test_sword_clear): the wound-up hand out from the head and ahead of it, the blade upright so the
	# pommel points down, not across the face; the backhand's elbow forward, so its forearm crosses in
	# front of the face, not through it.
	if way > 0.0:
		wind_arm = one_hand((0.24, 0.47, 0.16), (-0.15, 0.45, 0.88), (1.0, -0.3, 0.0))
	else:  # The backhand winds up over the far (left) shoulder.
		wind_arm = one_hand((0.46, -0.3, 0.26), (0.3, 0.05, 0.95), (-1.0, -0.3, 0.0), (-0.4, -1.0, -0.6))
	wind = wind_arm + left_wind + [
		("spine_01", TURN, -14.0 * way), ("spine_02", TURN, -24.0 * way), ("spine_03", TURN, -10.0 * way),
		("spine_02", LIFT, 4.0)]
	if way > 0.0:
		cut_arm = one_hand((0.56, 0.0, -0.2), (0.5, -0.75, -0.4), (1.0, 0.2, -0.2))
	else:
		cut_arm = one_hand((0.62, 0.16, -0.2), (-0.5, -0.75, -0.4), (-1.0, 0.2, -0.2), (-1.0, -0.4, -0.3))
	cut = cut_arm + left_drawn + [
		("spine_01", TURN, 6.0 * way), ("spine_02", TURN, 10.0 * way), ("spine_01", LIFT, -10.0)]
	# The forehand's follow-through well out ahead, its forearm off the belly; the backhand's out to
	# the right, its elbow out and ahead of the flank.
	if way > 0.0:
		follow_arm = one_hand((0.46, -0.36, -0.38), (0.85, 0.1, -0.5), (0.2, 1.0, 0.0))
	else:
		follow_arm = one_hand((0.44, 0.56, -0.18), (-0.85, 0.1, -0.5), (-0.2, 1.0, 0.0), (-1.0, -0.4, -0.3))
	follow = follow_arm + left_drawn + [
		("spine_01", TURN, 14.0 * way), ("spine_02", TURN, 26.0 * way), ("spine_03", TURN, 10.0 * way),
		("spine_01", LIFT, -12.0)]
	guard = SWORD_ARM_GUARD + left_guard
	poses = (guard, wind, cut, follow, follow, guard)
	steps = ((0, 0, 0), (0, 0.05, 0), (0, -0.14, -0.04), (0, -0.14, -0.05), (0, -0.12, -0.04), (0, 0, 0))
	return [(t, P("Sword_Idle", 0.0, pose, move=step)) for t, pose, step in zip(SLASH_KEYS, poses, steps)]
CLIPS["Sword_Slash_F"] = {"keys": slash(1.0)}
CLIPS["Sword_Slash_B"] = {"keys": slash(-1.0)}
CLIPS["Sword_Shield_Slash_F"] = {"keys": slash(1.0, True)}
CLIPS["Sword_Shield_Slash_B"] = {"keys": slash(-1.0, True)}
# Monster draw-backs (338 amended (6); Jeff: "enemies tend to look like they are
# sliding into you and then no visible swing"): a monster's plain blow is told 3 ticks ahead (its
# lead) and its strike plays over them, but the jab, the cross and the dagger's stab land 0.17 to
# 0.21 s in with next to no pull-back, so the lead read as a stand and a flick. Each drawn clip
# gathers first: weight onto the back foot, the striking shoulder turned away and the fist (or
# blade) cocked back by the ear (the hip, for the stab), the head kept on the foe; then the blow
# from early in its own clip, landing about 0.3 s in, so at the lead (0.225 s with the drawn
# delay) it plays about 1.4x and the gather shows. Client3D's HUMANOID_MOVES "drawn" plays them for
# a monster's led blow; a player's blows keep the plain clips.
DRAW_AT = 0.2
## The gather, for the striking side ("l" or "r"): trunk turned away from it, its arm drawn back
## and bent, the head turned back toward the foe, a little back and down.
def gather(side: str) -> list:
	way = 1.0 if side == "l" else -1.0  # TURN toward its left draws the left shoulder back.
	return [("spine_01", TURN, 10.0 * way), ("spine_02", TURN, 18.0 * way), ("spine_03", TURN, 10.0 * way),
		("spine_01", LIFT, 5.0), ("neck_01", TURN, -16.0 * way), ("Head", TURN, -12.0 * way),
		("upperarm_" + side, LIFT, -28.0), ("lowerarm_" + side, LIFT, 35.0), ("clavicle_" + side, TURN, 8.0 * way),
		("thigh_" + ("r" if side == "l" else "l"), LIFT, -6.0), ("calf_" + ("r" if side == "l" else "l"), LIFT, 10.0)]
DRAW_BACK = (0.0, 0.06, -0.03)  # Weight back (+Y is behind it) and a little down.
def drawn_ual(base: str, side: str, start: float, length: float) -> list:
	"""[base] (a UAL strike) gathered first: its first pose, the gather at DRAW_AT, then the clip
	from [start] seconds to its [length], a key a frame."""
	keys = [(0.0, P(base, 0.0)), (DRAW_AT, P(base, 0.0, gather(side), move=DRAW_BACK))]
	frames = round((length - start) * FPS)
	for f in range(1, frames + 1):
		keys.append((DRAW_AT + f / FPS, P(base, start + f / FPS)))
	return keys
CLIPS["Punch_Jab_Drawn"] = {"keys": drawn_ual("Punch_Jab", "l", 0.04, 0.87)}
CLIPS["Punch_Cross_Drawn"] = {"keys": drawn_ual("Punch_Cross", "r", 0.05, 1.0)}
CLIPS["Dagger_Stab_Drawn"] = {"keys": [
	(0.0, P("Sword_Idle", 0.0, DAGGER_GUARD)),
	# Drawn back to the hip, deeper than the plain stab's, the shoulders turned well away; the free hand kept
	# in its guard at the chest (930), the blade thrust at chest height as the plain stab's.
	(DRAW_AT, P("Sword_Idle", 0.0, one_hand((-0.1, 0.2, -0.28), DAGGER_AHEAD, DAGGER_FACE, DAGGER_POLE) + DAGGER_GUARD_TURNED_FAR + [
		("spine_01", TURN, -10.0), ("spine_02", TURN, -24.0), ("spine_03", TURN, -10.0), ("spine_01", LIFT, 5.0), ("neck_01", TURN, 16.0),
		("Head", TURN, 12.0), ("thigh_l", LIFT, -6.0), ("calf_l", LIFT, 10.0)], move=DRAW_BACK)),
	(DRAW_AT + 0.12, P("Sword_Idle", 0.0, DAGGER_OUT, move=(0.0, -0.08, 0.0))),
	(DRAW_AT + 0.45, P("Sword_Idle", 0.0, DAGGER_GUARD)),
]}
# Thrown back off a raised shield (340 amended, animation's side; combat's 4-tick recoil, stun_cause
# "guarded"): the striking arm flung up and back off the shield, the trunk rocked back and turned
# aside, the head turned away, a half step back; held a moment (the stun), then back to standing.
RECOIL_BACK = [("spine_01", LIFT, 10.0), ("spine_02", LIFT, 8.0), ("spine_02", TURN, -14.0), ("spine_03", TURN, -8.0),
	("neck_01", TURN, 18.0), ("Head", LIFT, 10.0), ("upperarm_r", LIFT, 55.0), ("upperarm_r", TURN, 25.0),
	("lowerarm_r", LIFT, -25.0), ("upperarm_l", LIFT, -18.0), ("lowerarm_l", LIFT, 20.0),
	("thigh_l", LIFT, 14.0), ("calf_l", LIFT, -10.0), ("thigh_r", LIFT, -10.0), ("calf_r", LIFT, 16.0)]
CLIPS["Recoil"] = {"keys": [
	(0.0, P("Sword_Idle", 0.0)),
	(0.1, P("Sword_Idle", 0.0, RECOIL_BACK, move=(0.0, 0.12, -0.02))),
	(0.3, P("Sword_Idle", 0.0, RECOIL_BACK[:6] + [("upperarm_r", LIFT, 30.0), ("lowerarm_r", LIFT, -10.0)], move=(0.0, 0.14, -0.03))),
	(0.6, P("Sword_Idle", 0.0)),
]}
for _name, _bone in (("Punch_Jab_Drawn", "hand_l"), ("Punch_Cross_Drawn", "hand_r"), ("Dagger_Stab_Drawn", "hand_r")):
	STRIKES[_name] = _bone
# The fallen knight's vigil (747; his astral projection stands still in the barrow's Altar Room and
# talks): head bowed, his right hand across to rest on the hilt at his left hip, the left on the
# scabbard below it, a slow breath (the chest and shoulders up and back), 4 s.
VIGIL = right_arm(0.22, -0.38, -0.36, (-1.0, 0.3, -0.3)) + left_arm(0.02, 0.04, -0.48, (1.0, 0.3, -0.5)) + [
	("neck_01", LIFT, -10.0), ("Head", LIFT, -12.0), ("spine_03", LIFT, -2.0)]
VIGIL_IN = [("spine_03", LIFT, 3.0), ("neck_01", LIFT, 2.0)] + both("clavicle", LIFT, 4.0, mirror=False)
CLIPS["Knight_Vigil_Loop"] = {"loop": True, "keys": [
	(t, P("Idle_Loop", 0.0, VIGIL + (VIGIL_IN if breath else []))) for t, breath in ((0.0, 0), (2.0, 1), (4.0, 0))]}
# A resident watching a player fish (916, the taught fisher's "watch"): the left forearm folded across the
# body (CROSSED's left arm), the right at its side where it holds the rod it was given, leant a little
# toward the water from the waist and the neck, easing with a slow breath, 4 s. Its head is turned to the
# float by the game (Client3D's watch look), not here.
WATCH = CROSSED[:2] + [("spine_01", LIFT, -4.0), ("spine_02", LIFT, -3.0), ("neck_01", LIFT, -6.0), ("Head", LIFT, -6.0)]
WATCH_EASE = [("spine_01", TILT, 2.0), ("spine_03", LIFT, 2.0), ("Head", TILT, -3.0)]
CLIPS["Watch_Loop"] = {"loop": True, "keys": [
	(t, P("Idle_Loop", 0.0, WATCH + (WATCH_EASE if eased else []))) for t, eased in ((0.0, 0), (2.0, 1), (4.0, 0))]}
CLIPS["Axe_Overhead"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, AXE_READY)),
	(0.3, P("Idle_Loop", 0.0, AXE_UP)),
	(0.4, P("Idle_Loop", 0.0, AXE_SWING)),
	(0.48, P("Idle_Loop", 0.0, AXE_DOWN, move=(0.0, -0.06, -0.06))),
	(0.62, P("Idle_Loop", 0.0, AXE_DOWN, move=(0.0, -0.06, -0.06))),
	(1.0, P("Idle_Loop", 0.0, AXE_READY)),
]}
# The pick's strike pose (tuned by build/mining/probe.py against the seam's face; 0.16 further ahead since
# 451 amended (5), the hands up the haft): the right wrist
# (ahead, out, up) of the right shoulder, the haft and the point's ways.
PICK_AT = (0.04, -0.05, -0.46)
PICK_HAFT = (0.64, 0.0, 0.77)
# The edge chop() is given: a held weapon's striking side (+x) lies along the fingers in the game
# (Client3D's HELD_EDGE_TURN), the hand bone's +y here, so for the point to lead, ahead and down the
# swing, the edge given is the haft crossed with it: (1, 0, 0), the left, for a haft in the swing's plane.
PICK_SIDE = (1.0, 0.0, 0.0)
# A miner's swing (769 amended (9); Jeff on v0.1.202: "mining animation needs work"): the pick, both
# hands, the right at its grip and the left PICK_GRIP up the haft (art-kit's grip_2; 0.2 and 0.55 up from
# its butt since 451 amended (5), from the butt and 0.54), at a seam's face
# in the next cell (0.61 m ahead of the body's middle, 1.6 m tall; view_test measures it in the game).
# From the ready, lifted two-handed over the right shoulder, the weight up (to 0.24 s); swung down in
# an arc, the head leading, the hips sinking back and the knees bending into it (to 0.4, the contact
# on the pick's 4-tick lead), the point driven into the face 1.3 m up, the haft at 50 degrees; a small
# recoil off the rock (0.48), held a beat, and back to the ready (1.0).
PICK_GRIP = 0.35
PICK_READY = chop((0.16, -0.06, -0.43), (0.57, -0.4, 0.66), PICK_SIDE, grip=PICK_GRIP)
PICK_UP = chop((0.14, 0.04, 0.06), (-0.35, -0.25, 0.9), PICK_SIDE, grip=PICK_GRIP) + [
	("spine_01", LIFT, 6.0), ("spine_02", LIFT, 10.0), ("spine_03", LIFT, 5.0)]
PICK_SWING = chop((0.3, 0.0, -0.1), (0.45, -0.25, 0.85), PICK_SIDE, grip=PICK_GRIP) + [("spine_02", LIFT, 2.0)]
# Halfway down, the head falling onto the face, the hands pulled down to the belly after it.
PICK_FALL = chop((0.12, -0.02, -0.28), (0.5, -0.12, 0.86), PICK_SIDE, grip=PICK_GRIP) + [
	("spine_02", LIFT, -2.0)] + both("thigh", LIFT, 10.0) + both("calf", LIFT, -18.0) + both("foot", LIFT, 8.0)
PICK_SINK = both("thigh", LIFT, 22.0) + both("calf", LIFT, -38.0) + both("foot", LIFT, 16.0)
PICK_STRIKE = chop(PICK_AT, PICK_HAFT, PICK_SIDE, grip=PICK_GRIP) + PICK_SINK + [
	("spine_01", LIFT, -8.0), ("spine_02", LIFT, -6.0), ("Head", LIFT, 6.0)]
PICK_RECOIL = chop((PICK_AT[0] - 0.07, PICK_AT[1], PICK_AT[2] + 0.06), (PICK_HAFT[0], PICK_HAFT[1], PICK_HAFT[2] + 0.18),
	PICK_SIDE, grip=PICK_GRIP) + PICK_SINK + [("spine_01", LIFT, -5.0), ("spine_02", LIFT, -4.0)]
PICK_SUNK = (0.0, 0.04, -0.06)
CLIPS["Pick_Swing"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, PICK_READY)),
	(0.24, P("Idle_Loop", 0.0, PICK_UP)),
	(0.33, P("Idle_Loop", 0.0, PICK_SWING, move=(0.0, 0.02, -0.01))),
	(0.37, P("Idle_Loop", 0.0, PICK_FALL, move=(0.0, 0.03, -0.02))),
	(0.4, P("Idle_Loop", 0.0, PICK_STRIKE, move=PICK_SUNK)),
	(0.48, P("Idle_Loop", 0.0, PICK_RECOIL, move=PICK_SUNK)),
	(0.62, P("Idle_Loop", 0.0, PICK_RECOIL, move=PICK_SUNK)),
	(1.0, P("Idle_Loop", 0.0, PICK_READY)),
]}
# The Tomb Sledge's blow, with weight (Jeff: "it also needs to move like it has mass, slow at
# first, then faster with inertia"; combat's times, the sim's wind-up and recovery, so it plays at
# speed 1): heaved up slowly over the right shoulder, the weight back (0 to 0.45 s); hung there,
# nearly still, the tell (to 0.6); fallen, gathering speed, most of the way in the last 0.15 s, the
# trunk folding and the hips driving (to 0.9, the contact), the head into the ground before him; held
# down there, carried a little on (to 1.3); dragged back up to the guard (1.7). The right hand on
# the haft at its grip (Client3D holds the sledge there: 0.35 m up from its butt since 451 amended (5),
# Jeff: "it shouldn't be held at the very end of the shaft"), the left SLEDGE_GRIP up it at grip_2
# (0.85), sliding down to meet the right on the fall (Client3D's HandReach follows it, REACH_SLIDES).
def sledge(right: tuple, haft: tuple, grip: float, trunk: list = (), poles: tuple = ((-1.0, 0.3, -0.5), (0.8, -0.6, -0.4))) -> list:
	return chop(right, haft, (0.0, -1.0, 0.0) if haft[2] > 0.3 else (0.0, 0.0, -1.0), poles, grip=grip) + list(trunk)


SLEDGE_GRIP = 0.5
SLEDGE_READY = sledge((0.16, -0.06, -0.43), (0.57, -0.4, 0.66), SLEDGE_GRIP)
SLEDGE_LIFTING = sledge((0.2, -0.2, -0.12), (0.1, -0.1, 1.0), 0.4, [("spine_02", LIFT, 5.0), ("spine_03", LIFT, 2.0)])
SLEDGE_UP = sledge((0.08, -0.14, 0.1), (-0.8, 0.3, 0.55), 0.38, [("spine_02", LIFT, 12.0), ("spine_03", LIFT, 6.0),
	("spine_02", TURN, -10.0)])
SLEDGE_HANG = sledge((0.07, -0.14, 0.12), (-0.85, 0.3, 0.5), 0.38, [("spine_02", LIFT, 13.0), ("spine_03", LIFT, 7.0),
	("spine_02", TURN, -11.0)])
SLEDGE_HIGH = sledge((0.16, -0.24, 0.12), (0.15, 0.1, 1.0), 0.32, [("spine_02", LIFT, 6.0)])
SLEDGE_FALLING = sledge((0.28, -0.3, -0.06), (0.9, 0.0, 0.3), 0.2, [("spine_01", LIFT, -6.0), ("spine_02", LIFT, -4.0)])
# Held 0.35 m up the haft (451 amended (5)) the head came down 0.23 m nearer the hands: the hands lower
# and the haft steeper, the trunk bowed and the knees bent further, so the head still meets the ground.
SLEDGE_DOWN = sledge((0.25, -0.31, -0.39), (0.55, -0.05, -0.82), 0.12, [("spine_01", LIFT, -21.0), ("spine_02", LIFT, -14.0),
	("Head", LIFT, 16.0), ("thigh_l", LIFT, 13.0), ("calf_l", LIFT, -18.0), ("thigh_r", LIFT, 8.0), ("calf_r", LIFT, -13.0)])
SLEDGE_RISING = sledge((0.26, -0.26, -0.14), (0.85, -0.2, 0.3), 0.25, [("spine_01", LIFT, -6.0), ("spine_02", LIFT, -4.0)])
# Halfway back to the guard, solved (blended, the left hand left the haft by 0.12 m at 1.6 s once the hands
# were held 0.5 apart, 451 amended (5)).
SLEDGE_RETURN = sledge((0.21, -0.16, -0.29), (0.71, -0.3, 0.48), 0.375, [("spine_01", LIFT, -3.0), ("spine_02", LIFT, -2.0)])
CLIPS["Sledge_Attack"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, SLEDGE_READY)),
	(0.2, P("Idle_Loop", 0.0, SLEDGE_LIFTING, move=(0.0, 0.01, 0.0))),
	(0.45, P("Idle_Loop", 0.0, SLEDGE_UP, move=(0.0, 0.04, 0.0))),
	(0.6, P("Idle_Loop", 0.0, SLEDGE_HANG, move=(0.0, 0.045, 0.0))),
	(0.75, P("Idle_Loop", 0.0, SLEDGE_HIGH, move=(0.0, 0.02, 0.0))),
	(0.84, P("Idle_Loop", 0.0, SLEDGE_FALLING, move=(0.0, -0.04, -0.03))),
	# Down by 0.88, a breath before the sim's contact at 0.9: baked, a key on 0.9 itself still stood 0.16 m
	# short of the ground there.
	(0.88, P("Idle_Loop", 0.0, SLEDGE_DOWN, move=(0.0, -0.1, -0.14))),
	(1.05, P("Idle_Loop", 0.0, SLEDGE_DOWN, move=(0.0, -0.13, -0.14))),
	(1.3, P("Idle_Loop", 0.0, SLEDGE_DOWN, move=(0.0, -0.13, -0.14))),
	(1.5, P("Idle_Loop", 0.0, SLEDGE_RISING, move=(0.0, -0.05, -0.03))),
	(1.6, P("Idle_Loop", 0.0, SLEDGE_RETURN, move=(0.0, -0.025, -0.015))),
	(1.7, P("Idle_Loop", 0.0, SLEDGE_READY)),
]}
# The heavy axes' sweep (combat's times, the sim's 8-tick wind-up, contact 0.8; giant_axe and battle_axe,
# lighter than the sledge, the weight carried through, not buried): coiled back low past the right hip,
# the trunk turned away, the weight back (0 to 0.4 s); hung there, nearly still, the tell (to 0.55); swept
# flat across the front at the waist, right to left, gathering speed, most of it in the last 0.12 s
# (to 0.8, the contact dead ahead, the head mid-arc: the blow strikes the cell ahead and both diagonals);
# carried on past to the left, the trunk wound round, half a step on (to 1.05); drawn back up to the
# guard (1.3). The edge leads the head along the arc.
# The sweep's edge leads it (451 amended (3)): the game lays a held weapon's edge along the
# fingers (Client3D's HELD_EDGE_TURN), edge x haft of what chop() is given, so a level swing round to the left takes
# SWEEP_UP, which puts the edge along up x haft, the way the head travels. Given ahead or down, as before, the blade
# hung flat across the swing (edge against its travel 0.0-0.2 through the blow, measured).
SWEEP_UP = (0.0, 0.0, 1.0)


def sweep(right: tuple, haft: tuple, edge: tuple, grip: float, trunk: list = (), poles: tuple = ((-1.0, 0.3, -0.5), (0.8, -0.6, -0.4))) -> list:
	return chop(right, haft, edge, poles, grip=grip) + list(trunk)


# The left hand slides down the haft toward the right for the swing (Client3D's REACH_SLIDES, GREAT_GRIP - grip),
# and back up to grip_2 for the guard.
# The legs and hips carry it (the coordinator: "the sweep reads as arms only"): coiled, the hips turned
# away and the weight sunk on the bent back (right) knee; through the sweep a step onto the lead (left)
# foot, the hips driving round ahead of the shoulders; carried a touch past balance, then recovered. The
# feet stay planted where they don't step (each thigh turned back against the pelvis); the shoulders'
# whole turn is the pelvis's and the spine's together, kept so the left hand reaches the haft.
SWEEP_COIL = sweep((0.04, -0.02, -0.44), (-0.62, 0.72, 0.3), SWEEP_UP, 0.2, [("pelvis", TURN, -18.0),
	("thigh_l", TURN, 18.0), ("thigh_r", TURN, 18.0), ("thigh_r", LIFT, 12.0), ("calf_r", LIFT, -18.0), ("thigh_l", LIFT, -4.0),
	("spine_01", TURN, -8.0), ("spine_02", TURN, -10.0), ("spine_03", TURN, -6.0), ("Head", TURN, 28.0), ("spine_02", LIFT, -4.0)])
SWEEP_HANG = sweep((0.02, -0.01, -0.43), (-0.66, 0.68, 0.3), SWEEP_UP, 0.2, [("pelvis", TURN, -19.0),
	("thigh_l", TURN, 19.0), ("thigh_r", TURN, 19.0), ("thigh_r", LIFT, 14.0), ("calf_r", LIFT, -20.0), ("thigh_l", LIFT, -4.0),
	("spine_01", TURN, -8.0), ("spine_02", TURN, -11.0), ("spine_03", TURN, -7.0), ("Head", TURN, 32.0), ("spine_02", LIFT, -4.0)])
SWEEP_OUT = sweep((0.2, -0.04, -0.4), (0.0, 1.0, 0.1), SWEEP_UP, 0.1, [("pelvis", TURN, 6.0),
	("thigh_r", TURN, -6.0), ("thigh_l", LIFT, 20.0), ("calf_l", LIFT, -28.0), ("thigh_r", LIFT, 4.0), ("calf_r", LIFT, -8.0),
	("spine_01", TURN, -11.0), ("spine_02", TURN, -11.0), ("Head", TURN, 10.0)])
SWEEP_HIT = sweep((0.24, -0.2, -0.34), (1.0, 0.05, 0.05), SWEEP_UP, 0.12, [("pelvis", TURN, 18.0),
	("thigh_r", TURN, -18.0), ("thigh_l", TURN, -10.0), ("thigh_l", LIFT, 24.0), ("calf_l", LIFT, -14.0), ("thigh_r", LIFT, -10.0),
	("spine_01", TURN, -8.0), ("spine_02", TURN, -8.0), ("spine_02", LIFT, -6.0), ("Head", TURN, -14.0)])
SWEEP_PAST = sweep((0.12, -0.36, -0.3), (0.15, -0.95, 0.2), SWEEP_UP, 0.15, [("pelvis", TURN, 26.0),
	("thigh_r", TURN, -26.0), ("thigh_l", TURN, -14.0), ("thigh_l", LIFT, 28.0), ("calf_l", LIFT, -24.0), ("thigh_r", LIFT, -16.0),
	("spine_01", TURN, 4.0), ("spine_02", TURN, 4.0), ("spine_03", TURN, 4.0), ("spine_01", LIFT, -6.0), ("spine_02", LIFT, -8.0),
	("Head", TURN, -28.0)])
CLIPS["Axe_Sweep"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, AXE_READY)),
	(0.4, P("Idle_Loop", 0.0, SWEEP_COIL, move=(0.0, 0.07, -0.04))),
	(0.55, P("Idle_Loop", 0.0, SWEEP_HANG, move=(0.0, 0.075, -0.045))),
	(0.68, P("Idle_Loop", 0.0, SWEEP_OUT, move=(0.0, 0.0, -0.03))),
	(0.8, P("Idle_Loop", 0.0, SWEEP_HIT, move=(0.0, -0.12, -0.06))),
	(1.05, P("Idle_Loop", 0.0, SWEEP_PAST, move=(0.0, -0.2, -0.08))),
	(1.3, P("Idle_Loop", 0.0, AXE_READY)),
]}
# Brand the Ox's told sweep with the Tomb Sledge (the coordinator's yes to animation's design, 11-15, on enemy-ai's ask:
# his wound-up heavy told over three cells, the front and both front corners): from the sledge's ready, coiled back
# low past the right hip, the trunk turned away and the weight sunk on the back knee (to SSWEEP_GATHER, where the told
# strike holds it through the tell: AnimRig.strike_held), then carried flat across his front at knee to waist height,
# right to left, through all three told cells, a step onto the lead foot; the head crossing his front at the contact
# (the middle cell: the sim strikes all three at once); carried on past his left and dragged back to the ready. The
# axes' sweep's legs and hips (the coordinator on Axe_Sweep: "the sweep reads as arms only"), lower, the sledge's
# grips (the left hand slid down toward the right for the swing, Client3D's REACH_SLIDES, 0.5 - grip), and its face
# set along the head's travel at each key (edge = the swing's tangent, (haft right, -haft ahead, 0): chop() turns
# the hands so, and the sledge's head lies across the haft along it, as Sledge_Attack's face leads its fall).
# The coil differs from Sledge_Attack's wind-up from its first frames (the coordinator's condition): the head goes
# down and back past the hip, never up over the shoulder.
def ssweep(right: tuple, haft: tuple, grip: float, trunk: list) -> list:
	return sweep(right, haft, (haft[1], -haft[0], 0.0), grip, trunk)


SSWEEP_COILED = [("pelvis", TURN, -20.0), ("thigh_l", TURN, 20.0), ("thigh_r", TURN, 20.0), ("thigh_r", LIFT, 16.0),
	("calf_r", LIFT, -24.0), ("thigh_l", LIFT, 2.0), ("calf_l", LIFT, -6.0), ("spine_01", TURN, -8.0), ("spine_02", TURN, -11.0),
	("spine_03", TURN, -7.0), ("Head", TURN, 30.0), ("spine_01", LIFT, -6.0), ("spine_02", LIFT, -6.0)]
# Between the ready and the coil, each hand solved (CHOP_SWING's way: blended, the left hand left the haft by
# 0.18 m and the face turned off its travel): the head let fall ahead of his right knee, most of the way coiled,
# the hands short on the haft in front of him where the left reaches (swung out level to his right, or half
# coiled, or the hands the coil's 0.4 apart, the left hand's hold lay past its reach).
SSWEEP_DROP = ssweep((0.2, -0.12, -0.46), (0.55, 0.65, -0.18), 0.2, [(bone, axis, angle * 0.75) for bone, axis, angle in SSWEEP_COILED])
SSWEEP_COIL = ssweep((0.04, -0.02, -0.48), (-0.6, 0.74, 0.05), 0.15, SSWEEP_COILED)
SSWEEP_GATHER = ssweep((0.02, -0.01, -0.48), (-0.64, 0.7, 0.04), 0.15, [(bone, axis, angle * 1.06) for bone, axis, angle in SSWEEP_COILED])
SSWEEP_OUT = ssweep((0.2, -0.04, -0.44), (0.0, 1.0, -0.12), 0.15, [("pelvis", TURN, 6.0), ("thigh_r", TURN, -6.0),
	("thigh_l", LIFT, 22.0), ("calf_l", LIFT, -30.0), ("thigh_r", LIFT, 6.0), ("calf_r", LIFT, -12.0), ("spine_01", TURN, -11.0),
	("spine_02", TURN, -11.0), ("spine_01", LIFT, -6.0), ("Head", TURN, 10.0)])
SSWEEP_HIT = ssweep((0.2, -0.28, -0.4), (1.0, 0.05, -0.26), 0.2, [("pelvis", TURN, 18.0), ("thigh_r", TURN, -18.0),
	("thigh_l", TURN, -10.0), ("thigh_l", LIFT, 26.0), ("calf_l", LIFT, -18.0), ("thigh_r", LIFT, -8.0), ("calf_r", LIFT, -6.0),
	("spine_01", TURN, -11.0), ("spine_02", TURN, -11.0), ("spine_01", LIFT, -8.0), ("spine_02", LIFT, -8.0), ("Head", TURN, -14.0)])
SSWEEP_PAST = ssweep((0.12, -0.36, -0.36), (0.15, -0.95, -0.05), 0.12, [("pelvis", TURN, 26.0), ("thigh_r", TURN, -26.0),
	("thigh_l", TURN, -14.0), ("thigh_l", LIFT, 28.0), ("calf_l", LIFT, -24.0), ("thigh_r", LIFT, -16.0), ("spine_01", TURN, 4.0),
	("spine_02", TURN, 4.0), ("spine_03", TURN, 4.0), ("spine_01", LIFT, -8.0), ("spine_02", LIFT, -8.0), ("Head", TURN, -28.0)])
# Between the out and the contact, the same: the head out at his right front corner, the hips half round.
SSWEEP_CROSS = ssweep((0.2, -0.2, -0.42), (0.7, 0.7, -0.19), 0.2, [("pelvis", TURN, 12.0), ("thigh_r", TURN, -12.0),
	("thigh_l", TURN, -5.0), ("thigh_l", LIFT, 24.0), ("calf_l", LIFT, -24.0), ("thigh_r", LIFT, -1.0), ("calf_r", LIFT, -9.0),
	("spine_01", TURN, -9.5), ("spine_02", TURN, -9.5), ("spine_01", LIFT, -7.0), ("spine_02", LIFT, -4.0), ("Head", TURN, -2.0)])
CLIPS["Sledge_Sweep"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, SLEDGE_READY)),
	(0.2, P("Idle_Loop", 0.0, SSWEEP_DROP, move=(0.0, 0.035, -0.03))),
	(0.45, P("Idle_Loop", 0.0, SSWEEP_COIL, move=(0.0, 0.07, -0.06))),
	(0.6, P("Idle_Loop", 0.0, SSWEEP_GATHER, move=(0.0, 0.075, -0.065))),
	(0.75, P("Idle_Loop", 0.0, SSWEEP_OUT, move=(0.0, 0.0, -0.05))),
	(0.825, P("Idle_Loop", 0.0, SSWEEP_CROSS, move=(0.0, -0.06, -0.065))),
	(0.9, P("Idle_Loop", 0.0, SSWEEP_HIT, move=(0.0, -0.12, -0.08))),
	(1.2, P("Idle_Loop", 0.0, SSWEEP_PAST, move=(0.0, -0.2, -0.1))),
	(1.5, P("Idle_Loop", 0.0, SLEDGE_RETURN, move=(0.0, -0.08, -0.03))),
	(1.75, P("Idle_Loop", 0.0, SLEDGE_READY)),
]}
# Sawing at the woodpile: bent over the log, the left hand pressing it down ahead to the left,
# the saw in the right hand pushed and drawn ahead and down, the blade sloping into the cut, the
# teeth below; the trunk rocking a little with each stroke.
BENT = [("spine_01", LIFT, -14.0), ("spine_02", LIFT, -12.0), ("Head", LIFT, -10.0), ("thigh_l", LIFT, 8.0),
	("calf_l", LIFT, -12.0), ("thigh_r", LIFT, 4.0), ("calf_r", LIFT, -8.0)]
SAW_HOLD = left_arm(0.42, 0.18, -0.52, (1.0, 0.4, 0.2)) + [("hand_l", Vector((0.1, -0.4, -1.0)), AIM)]
CLIPS["Saw_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, BENT + SAW_HOLD + right_arm(0.24, 0.14, -0.36, (-1.0, 0.6, -0.2))
		+ [("hand_r", ((0.0, -1.0, -0.55), (0.0, 0.55, -1.0)), GRASP)])),
	(0.4, P("Idle_Loop", 0.4, BENT + [("spine_02", LIFT, -4.0)] + SAW_HOLD + right_arm(0.58, 0.12, -0.5, (-1.0, 0.4, -0.3))
		+ [("hand_r", ((0.0, -1.0, -0.6), (0.0, 0.6, -1.0)), GRASP)], move=(0.0, -0.02, -0.01))),
	(0.8, P("Idle_Loop", 0.0, BENT + SAW_HOLD + right_arm(0.24, 0.14, -0.36, (-1.0, 0.6, -0.2))
		+ [("hand_r", ((0.0, -1.0, -0.55), (0.0, 0.55, -1.0)), GRASP)])),
]}
# Hammering at the frame: standing to it, the left hand braced on the timber ahead, the hammer
# raised by the head, its face toward the work, then struck at chest height, the face square on.
BRACE = left_arm(0.42, 0.12, 0.02, (1.0, 0.3, -0.4)) + [("hand_l", Vector((0.0, -1.0, 0.1)), AIM)]
HAMMER_UP = right_arm(0.12, 0.14, 0.26, (-1.0, 0.3, -0.3)) + [("hand_r", ((0.0, 0.4, 1.0), (0.0, -1.0, 0.4)), GRASP)]
HAMMER_DOWN = right_arm(0.44, 0.1, -0.04, (-1.0, 0.2, -0.6)) + [("hand_r", ((0.0, -1.0, 0.25), (0.0, -0.25, -1.0)), GRASP)]
CLIPS["Hammer_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, BRACE + HAMMER_UP + [("spine_02", LIFT, 3.0)])),
	(0.22, P("Idle_Loop", 0.22, BRACE + HAMMER_DOWN + [("spine_02", LIFT, -5.0)], move=(0.0, -0.01, 0.0))),
	(0.32, P("Idle_Loop", 0.32, BRACE + HAMMER_DOWN + [("spine_02", LIFT, -4.0)])),
	(0.7, P("Idle_Loop", 0.7, BRACE + HAMMER_UP + [("spine_02", LIFT, 3.0)])),
]}
# Carrying on the shoulder (the upper layer, over the walk or standing): the right hand up on the
# load's outer side ahead of the shoulder (Client3D's socket puts it out past the joint, its
# thickness clear of the head), the elbow forward and down, the head tilted away from it.
SHOULDERED = right_arm(0.14, 0.12, 0.06, (0.0, -1.0, -0.6)) + [("hand_r", Vector((0.0, -0.3, 1.0)), AIM),
	("neck_01", TILT, 5.0), ("Head", TILT, 7.0), ("clavicle_r", TILT, -6.0)]
CLIPS["Carry_Shoulder_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, SHOULDERED)),
	(1.0, P("Idle_Loop", 1.0, SHOULDERED + [("spine_02", LIFT, -2.0)])),
	(2.0, P("Idle_Loop", 0.0, SHOULDERED)),
]}

# Townsfolk at their work (566 amended, pc-character's side; npc's activities: hoe, herd,
# carry_game; the coordinator's approval). Hoeing a row (the upper layer, so it walks the row
# too): both hands on art-kit's tool.hoe (its origin at the butt, the blade at the top, 1.45 m up,
# reaching toward the piece's +x), the right HOE_GRIP up it (Client3D's "grip"), the left HOE_BACK
# below it near the butt, both well ahead of the trunk, the haft across the body (its butt
# outside the left hip); the blade raised ahead to chest height, then struck ahead and low, the
# trunk bowing into it, its low point kept clear of the ground (a field's edge runs higher, 653).
HOE_BACK = 0.42
HOE_UP = chop((0.48, -0.08, 0.0), (0.55, 0.6, 0.6), (0.0, -1.0, -0.4), grip=-HOE_BACK) + [("spine_02", LIFT, 4.0)]
HOE_DOWN = chop((0.55, -0.08, -0.6), (0.5, 0.4, -0.85), (0.0, 0.3, -1.0), ((-1.0, 0.3, -0.5), (0.5, -1.0, -0.3)), grip=-HOE_BACK) + [
	("spine_01", LIFT, -20.0), ("spine_02", LIFT, -12.0), ("Head", LIFT, 12.0)]
# Between them, each hand solved (blended, the butt swung into the hip and the left left the haft).
HOE_LEVEL = chop((0.52, -0.08, -0.22), (0.62, 0.6, 0.05), (0.0, -0.3, -1.0), grip=-HOE_BACK) + [("spine_01", LIFT, -5.0)]
CLIPS["Hoe_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, HOE_UP)),
	(0.25, P("Idle_Loop", 0.25, HOE_LEVEL)),
	(0.45, P("Idle_Loop", 0.45, HOE_DOWN, move=(0.0, -0.02, -0.02))),
	(0.7, P("Idle_Loop", 0.7, HOE_DOWN)),
	(0.95, P("Idle_Loop", 0.95, HOE_LEVEL)),
	(1.2, P("Idle_Loop", 0.0, HOE_UP)),
]}
# Herding: leaning on art-kit's tool.crook (its origin the grip, 1.0 m up from its foot, the hook
# at the top toward +x) planted ahead and to the right, the right hand on it, the left resting over
# the right, a little weight forward onto it; the head looking slowly about the flock.
LEANED = right_arm(0.3, 0.1, -0.32, (-0.3, 0.2, -1.0)) + [("hand_r", ((0.0, -0.15, 1.0), (0.0, -1.0, 0.0)), GRASP),
	("upperarm_l", ([("hand_r", (0.0, 0.0, 0.07), 1.0)], (1.0, 0.2, -0.6)), REACH), ("hand_l", Vector((-0.6, -0.3, -0.7)), AIM),
	("spine_01", LIFT, -5.0), ("spine_02", TURN, -6.0)]
CLIPS["Herd_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, LEANED + [("Head", TURN, 18.0)])),
	(2.0, P("Idle_Loop", 2.0, LEANED + [("Head", TURN, -14.0), ("Head", LIFT, -4.0)])),
	(4.0, P("Idle_Loop", 0.0, LEANED + [("Head", TURN, 18.0)])),
]}
# Leaning at the well (Umbrage's townsfolk, npc's "lean" spots; the coordinator's Umbrage focus,
# Jeff: "townspeople frozen"): facing the well from the next cell, the forearms laid across its
# coping (the town well's top 0.82 m up, its ring's outside 0.3 m before the feet), the wrists
# LEAN_RIM ahead of the pelvis and LEAN_UP above it, the hands crossed one over the other, the
# elbows out; the trunk leant in over them, the weight on the left leg, the right knee easy; the
# head looking slowly about the square.
LEAN_RIM = 0.46
LEAN_UP = -0.02
LEANT_IN = [("upperarm_l", ([("pelvis", (0.07, -LEAN_RIM, LEAN_UP), 1.0)], (1.0, -0.3, -0.2)), REACH),
	("upperarm_r", ([("pelvis", (-0.06, -LEAN_RIM + 0.02, LEAN_UP + 0.03), 1.0)], (-1.0, -0.3, -0.2)), REACH),
	("hand_l", Vector((-1.0, -0.25, -0.1)), AIM), ("hand_r", Vector((1.0, -0.25, 0.0)), AIM),
	("spine_01", LIFT, -18.0), ("spine_02", LIFT, -12.0), ("spine_03", LIFT, -4.0), ("Head", LIFT, 16.0),
	("thigh_r", LIFT, 14.0), ("calf_r", LIFT, -24.0)]
CLIPS["Lean_Rail_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, LEANT_IN + [("Head", TURN, 10.0)], move=(0.0, 0.03, 0.0))),
	(2.2, P("Idle_Loop", 1.1, LEANT_IN + [("Head", TURN, -18.0), ("spine_02", LIFT, -2.0)], move=(0.0, 0.03, 0.0))),
	(4.4, P("Idle_Loop", 0.0, LEANT_IN + [("Head", TURN, 10.0)], move=(0.0, 0.03, 0.0))),
]}
# The keeper at a market stall (566 amended (2), npc's "tend"; art-kit's stall top 0.88 m, its back
# edge 0.4 m before the keeper's feet): the UAL's counter clips are a bar's (their wrists 1.08 m up,
# the Mughouse's bar top 1.06), so the stall's are the same clips bent over it, every frame of the
# stock clip with the trunk let forward from the hips and the head brought back up to look out
# over the stall, which brings the far (left) hand down onto the top; the near (right) hand, close
# in by the hip where the bend hardly moves it, let down COUNTER_RIGHT_DOWN from wherever the clip
# has it (its show and its give kept), so the resting wrists lie at 0.92 m over the 0.88 top and
# the give's lowest over it at 0.89; the share eased in over the step up (Counter_Enter) and out
# over the step back (Counter_Exit), as the stock clips come to the counter and leave it.
COUNTER_BEND = [("spine_01", LIFT, -11.0), ("spine_02", LIFT, -8.0), ("spine_03", LIFT, -3.0),
	("neck_01", LIFT, 9.0), ("Head", LIFT, 8.0)]
COUNTER_RIGHT_DOWN = 0.13
def bent_over(base: str, length: float, ease: str = "") -> list:
	"""[base] (a UAL counter clip, [length] seconds) a key a frame with COUNTER_BEND; its share 1
	throughout, or eased "in" from 0 or "out" to 0 over the clip."""
	frames = round(length * FPS)
	keys = []
	for f in range(frames + 1):
		t = min(f / FPS, length)
		share = 1.0 if ease == "" else (t / length if ease == "in" else 1.0 - t / length)
		share = share * share * (3.0 - 2.0 * share)
		right = ("upperarm_r", ([("hand_r", (0.0, 0.0, -COUNTER_RIGHT_DOWN * share), 1.0)], (-1.0, -0.3, -0.2)), REACH)
		keys.append((t, P(base, t, [(bone, axis, degrees * share) for bone, axis, degrees in COUNTER_BEND] + [right])))
	return keys
CLIPS["Counter_Low_Idle_Loop"] = {"loop": True, "keys": bent_over("Counter_Idle_Loop", 2.6667)}
CLIPS["Counter_Low_Show"] = {"keys": bent_over("Counter_Show", 4.6667)}
CLIPS["Counter_Low_Give"] = {"keys": bent_over("Counter_Give", 4.3667)}
CLIPS["Counter_Low_Enter"] = {"keys": bent_over("Counter_Enter", 1.1667, "in")}
CLIPS["Counter_Low_Exit"] = {"keys": bent_over("Counter_Exit", 1.1667, "out")}
# Carrying game: a doe across the shoulders (art-kit's carry.game on the "shoulder" socket), both
# hands up before the upper chest holding its feet, the head a little forward under it (the upper
# layer, so it walks).
GAME_HELD = right_arm(0.24, -0.1, -0.12, (0.2, 0.0, -1.0)) + left_arm(0.24, -0.1, -0.12, (-0.2, 0.0, -1.0)) + [
	("hand_r", Vector((-0.3, -0.2, 1.0)), AIM), ("hand_l", Vector((0.3, -0.2, 1.0)), AIM), ("Head", LIFT, 6.0)]
CLIPS["Carry_Game_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, GAME_HELD)),
	(1.0, P("Idle_Loop", 1.0, GAME_HELD + [("spine_02", LIFT, -2.0)])),
	(2.0, P("Idle_Loop", 0.0, GAME_HELD)),
]}

# Held weapons at rest, out of a fight (662 (b); Jeff: "hold weapons should have different resting
# animations ... definitely not scratching head or anything that sword goes near body"; the upper
# layer, standing). Each loop looks slowly about, the head alone, so the rest is no statue and no
# hand comes up. Client3D's RESTS slides each piece in the hand ("grip") so its end meets the
# ground. A two-hander's haft head down: the right hand on its butt before the belly, the head
# on the ground ahead, the left hand over the right (the coordinator: not on the shoulder, which
# keeps the blade off the head).
def haft_rested(up: float) -> list:
	"""The right wrist [up] of its shoulder, the haft from it down to the ground ahead at 60°."""
	return right_arm(0.4, -0.04, up, (-0.3, 0.3, -1.0)) + [("hand_r", ((0.0, -0.58, -1.0), (0.0, -1.0, 0.3)), GRASP),
		("upperarm_l", ([("hand_r", (0.0, 0.0, 0.07), 1.0)], (1.0, 0.2, -0.6)), REACH), ("hand_l", Vector((-0.6, -0.3, -0.7)), AIM)]


# The battle axe (1.6 m) held higher, at the upper chest, so its butt stays at the hands and its
# head on the ground (slid up it, the butt came up into the chest).
RESTS = {"Haft_Rest_Loop": haft_rested(-0.22), "Haft_Rest_High_Loop": haft_rested(-0.12),
	# A spear grounded upright beside the right foot, the right hand on it at the chest's height.
	"Spear_Rest_Loop": right_arm(0.12, 0.14, -0.3, (-0.3, 0.3, -1.0)) + [("hand_r", ((0.0, 0.0, 1.0), (0.0, -1.0, 0.0)), GRASP)],
	# A hammer or a pick hanging at the side in the right hand, its head down, out from the leg.
	"Hang_Rest_Loop": right_arm(0.1, 0.22, -0.55, (-0.3, 0.4, -0.2)) + [("hand_r", ((-0.28, -0.25, -1.0), (1.0, 0.0, -0.28)), GRASP)]}
for _name, _held in RESTS.items():
	CLIPS[_name] = {"loop": True, "keys": [
		(0.0, P("Idle_Loop", 0.0, _held + [("Head", TURN, 12.0)])),
		(2.5, P("Idle_Loop", 2.5, _held + [("Head", TURN, -10.0), ("Head", LIFT, -3.0), ("spine_02", LIFT, -1.5)])),
		(5.0, P("Idle_Loop", 0.0, _held + [("Head", TURN, 12.0)])),
	]}

# A blade sheathed and drawn (662 (c); the upper layer, once): the right hand across the belly to
# the left hip's sheath, the chest turned to it and the head down at it, the blade held along the
# sheath (down its sleeve, the flat to the body) so it slides home; Client3D moves the blade from
# hand to sheath at SHEATHE_CONTACT, from sheath to hand at DRAW_GRIP. Each sheath's mouth from the
# pelvis and its sleeve, here's axes, as Client3D's hip_l socket puts them on the man standing
# (build/draw/mouth.gd): the sword's scabbard, and the dagger's and knife's shorter sheath, less
# where the first authoring's grip fell from it (build/draw/check.gd: 5 and 8 cm off, the arm's
# reach solved to the wrist), so the grip meets the mouth. [1] is how far up the sleeve a draw
# pulls the blade before turning its tip out ahead (the tip clear of the mouth); [2] the trunk bent
# farther down to the short sheath's lower mouth.
SHEATH_MOUTHS = {"": [Vector((0.299, -0.140, 0.143)), 0.6, []],
	"_Short": [Vector((0.325, -0.083, -0.018)), 0.25, [("spine_01", LIFT, -13.0), ("spine_01", TILT, 6.0), ("spine_02", TILT, 4.0)]]}
SHEATH_DOWN = Vector((0.078, 0.327, -0.942))
SHEATH_FLAT = Vector((-0.973, 0.230, 0.0))
# The chest turned and leant to the left hip, the right shoulder brought to it (the arm alone fell
# 4 to 7 cm short, at full stretch).
TURNED_TO_HIP = [("spine_02", TURN, 18.0), ("spine_03", TURN, 14.0), ("spine_02", LIFT, -8.0), ("spine_02", TILT, 7.0),
	("Head", TURN, 16.0), ("Head", LIFT, -14.0)]
# Pulling it out: the chest still turned, the head up and back from the hilt rising past it.
PULLING = [("spine_02", TURN, 14.0), ("spine_03", TURN, 8.0), ("spine_02", TILT, 5.0), ("Head", TURN, -10.0), ("Head", LIFT, 6.0)]
# The shield's forearm out to the left and ahead, clear of the hip, while the right hand works there.
SHIELD_ASIDE = left_arm(0.35, 0.35, -0.3, (1.0, 0.3, -0.5))


def at_sheath(mouth: Vector, up: float, ahead: float = 0.0, bent: list = (), turned: list = TURNED_TO_HIP) -> list:
	"""The right hand holding the blade's grip [up] the sleeve's line from the sheath's mouth (and
	[ahead] of it), the blade along the sleeve, the elbow out to the right and back."""
	wrist = mouth - SHEATH_DOWN * up + Vector((0.0, -ahead, 0.0)) - holding(SHEATH_DOWN, SHEATH_FLAT)
	return turned + list(bent) + SHIELD_ASIDE + [("upperarm_r", ([("pelvis", tuple(wrist), 1.0)], (-1.0, 0.4, -0.2)), REACH),
		("hand_r", (tuple(SHEATH_DOWN), tuple(SHEATH_FLAT)), GRASP)]


def blade_ahead(ahead: float, out: float, up: float, length: tuple) -> list:
	"""The right wrist [ahead], [out] and [up] of its shoulder, the blade along [length], its flat
	upright (the edge down the swing): carried out before the body, so turning it never sweeps it
	through the body."""
	return right_arm(ahead, out, up, (-1.0, 0.3, -0.4)) + [("hand_r", (length, (-1.0, 0.0, 0.0)), GRASP)]


for _kind, (_mouth, _pull, _bent) in SHEATH_MOUTHS.items():
	# Sheathing: the blade lifted out ahead (the heavier bellies), its tip turned down ahead and
	# the shield's forearm swung out, the tip down the sleeve's line from above and ahead of the
	# mouth (tipped straight across, it swept through the thighs), home at 0.5 s, a beat, back.
	CLIPS["Sheathe" + _kind] = {"keys": [
		(0.0, P("Idle_Loop", 0.0)),
		(0.07, P("Idle_Loop", 0.07, blade_ahead(0.42, 0.15, -0.22, (0.0, -1.0, 0.2)))),
		(0.15, P("Idle_Loop", 0.15, TURNED_TO_HIP + SHIELD_ASIDE + blade_ahead(0.35, 0.12, -0.3, (0.1, -0.75, -0.6)))),
		(0.25, P("Idle_Loop", 0.25, at_sheath(_mouth, 0.3, 0.2, _bent))),
		(0.35, P("Idle_Loop", 0.35, at_sheath(_mouth, 0.12, 0.05, _bent))),
		(0.5, P("Idle_Loop", 0.5, at_sheath(_mouth, 0.0, 0.0, _bent))),
		(0.6, P("Idle_Loop", 0.6, at_sheath(_mouth, 0.0, 0.0, _bent))),
		(0.95, P("Idle_Loop", 0.95)),
	]}
	# Drawing: across to the grip by 0.25 s, pulled up along the sleeve and out ahead, the head up
	# and away from the hilt (pulled straight up, it crossed the face), its tip out ahead and the
	# hand to the right side (the idle holds it ahead and a little up, the wrist at the side), as held.
	CLIPS["Draw" + _kind] = {"keys": [
		(0.0, P("Idle_Loop", 0.0)),
		(0.25, P("Idle_Loop", 0.25, at_sheath(_mouth, 0.0, 0.0, _bent))),
		(0.42, P("Idle_Loop", 0.42, at_sheath(_mouth, _pull, 0.18, _bent, PULLING))),
		(0.6, P("Idle_Loop", 0.6, SHIELD_ASIDE + blade_ahead(0.38, 0.12, -0.27, (0.0, -1.0, 0.25)))),
		(0.8, P("Idle_Loop", 0.0, [("upperarm_r", LIFT, 30.0), ("upperarm_r", TILT, 18.0), ("lowerarm_r", LIFT, 15.0)])),
		(0.9, P("Idle_Loop", 0.0, [("upperarm_r", LIFT, 12.0), ("upperarm_r", TILT, 12.0), ("lowerarm_r", LIFT, 6.0)])),
		(1.0, P("Idle_Loop", 0.0)),
	]}
# Fishing (805 amended (6)): the rod (items' item.fishing_rod, 1.8 m, one hand, held 0.25 m up from
# its butt) in the right hand, its length along one_hand's [length] (left +X, ahead -Y, up +Z), the
# left hand forward at the waist by the line. Client3D plays them by GridEntity.fishing's state: the
# cast once (Fish_Cast, World.FISH_CAST_TICKS' 1.5 s: drawn back over the shoulder, whipped forward,
# the float flying from the tip, and settled to the hold), waiting (Fish_Hold_Loop: the rod out ahead
# and up, a slow sway), the bite (Fish_Bite_Loop: the tip pulled down in tugs), landed (Fish_Reel,
# 0.8 s: the rod swept up high, leaning back) and missed (Fish_Miss, 0.8 s: a late lift, then the rod
# sagging as the line goes slack).
FISH_FACE = (0.0, 0.0, 1.0)
FISH_POLE = (-1.0, 0.4, -0.5)
# The left hand before the belly, under the rod, by the line (a reach: turned, the arm stood out stiffly
# from the side, its elbow 10 cm out past the shoulder; the fishing film, 11-11, C:/dev/review/fishing_cast).
FISH_LEFT = left_arm(0.25, -0.11, -0.34, (0.5, 0.4, -1.0))
FISH_ROD = (0.0, -0.87, 0.5)


def rod(right: tuple, length: tuple, trunk: list = ()) -> list:
	"""The rod in the right hand at [right] (one_hand's), along [length], the left hand by the line."""
	return one_hand(right, length, FISH_FACE, FISH_POLE) + FISH_LEFT + list(trunk)


FISH_HOLD = rod((0.3, 0.12, -0.3), FISH_ROD)
FISH_HOLD_SWAY = rod((0.3, 0.11, -0.28), (0.04, -0.86, 0.51), [("spine_02", TURN, 2.0)])
FISH_BACK = rod((0.04, 0.16, 0.14), (0.0, 0.5, 0.87), [("spine_02", TURN, -16.0), ("spine_03", TURN, -6.0), ("spine_02", LIFT, 6.0)])
FISH_HUNG = rod((0.03, 0.16, 0.15), (0.0, 0.58, 0.82), [("spine_02", TURN, -17.0), ("spine_03", TURN, -7.0), ("spine_02", LIFT, 7.0)])
FISH_WHIP = rod((0.38, 0.1, 0.06), (0.0, -0.66, 0.75), [("spine_02", TURN, 8.0), ("spine_01", LIFT, -5.0)])
FISH_THROUGH = rod((0.42, 0.08, -0.2), (0.0, -0.97, 0.22), [("spine_02", TURN, 6.0), ("spine_01", LIFT, -8.0), ("spine_02", LIFT, -4.0)])
FISH_UP = rod((0.18, 0.1, 0.1), (0.0, -0.2, 0.98), [("spine_01", LIFT, 7.0), ("spine_02", LIFT, 5.0)])
FISH_LATE = rod((0.24, 0.11, -0.18), (0.0, -0.5, 0.87))
FISH_SLACK = rod((0.32, 0.12, -0.42), (0.0, -0.99, -0.12), [("spine_02", LIFT, -5.0), ("Head", LIFT, -10.0)] + both("clavicle", LIFT, -4.0, mirror=False))
CLIPS["Fish_Cast"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, FISH_HOLD)),
	(0.35, P("Idle_Loop", 0.0, FISH_BACK, move=(0.0, 0.03, 0.0))),
	(0.48, P("Idle_Loop", 0.0, FISH_HUNG, move=(0.0, 0.035, 0.0))),
	(0.6, P("Idle_Loop", 0.0, FISH_WHIP, move=(0.0, -0.03, 0.0))),
	(0.72, P("Idle_Loop", 0.0, FISH_THROUGH, move=(0.0, -0.05, -0.01))),
	(1.0, P("Idle_Loop", 0.0, FISH_THROUGH, move=(0.0, -0.04, -0.01))),
	(1.5, P("Idle_Loop", 0.0, FISH_HOLD)),
]}
CLIPS["Fish_Hold_Loop"] = {"loop": True, "keys": [
	(0.0, P("Idle_Loop", 0.0, FISH_HOLD)),
	(1.5, P("Idle_Loop", 1.5, FISH_HOLD_SWAY)),
	(3.0, P("Idle_Loop", 0.0, FISH_HOLD)),
]}
# The people's stance (877; Jeff, 2026-11-11: the people look like "bad claymation place holders"):
# the UAL's standing clips keep the feet a full pace apart (the left 0.21 m ahead of the pelvis and
# 0.20 out, the right 0.18 behind and 0.16 out), which on a townsman at rest reads as a lunge held.
# PEOPLE_FEET reaches each foot from there to under the hips: hip width (0.11 out each side) and
# 0.12 m between them fore and aft, the pelvis over their middle; the knees bend to take the
# shorter reach (soft), the feet turned as the clip has them. Offsets in the armature's own axes
# (+x the left side, -y ahead), from where the UAL's stance puts each foot.
PEOPLE_FOOT_L = (-0.085, 0.157, 0.0)
PEOPLE_FOOT_R = (0.052, -0.117, 0.0)
PEOPLE_LIFT = 0.03  # The hips raised so much over the nearer feet: the knees soft, not crouched.
PEOPLE_TOE = (14.0, 29.0)  # The left toe turned out from the UAL's 6 degrees in, the right in from its 44 out.
def people_feet(share: float = 1.0, moved: tuple = (0.0, 0.0, 0.0)) -> list:
	"""Both feet reached [share] of the way from the UAL's stance to the people's (the hips raised
	PEOPLE_LIFT * share: give the same share to the key's move, people_move), kept where they stand
	under a key's own further move of the hips, [moved]."""
	off = lambda foot: tuple(v * share - m for v, m in zip((foot[0], foot[1], foot[2] - PEOPLE_LIFT), moved))
	return [("thigh_l", ([("foot_l", off(PEOPLE_FOOT_L), 1.0)], (0.2, -1.0, 0.0), PEOPLE_TOE[0] * share), REACH),
		("thigh_r", ([("foot_r", off(PEOPLE_FOOT_R), 1.0)], (-0.2, -1.0, 0.0), PEOPLE_TOE[1] * share), REACH)]
def people_move(share: float = 1.0) -> tuple:
	return (0.0, 0.0, PEOPLE_LIFT * share)
def people_stood(base: str, length: float, step: float = 0.25) -> dict:
	"""A standing UAL loop [base] with the people's feet, keyed every [step] s so they stay put."""
	n = max(2, round(length / step))
	return {"loop": True, "keys": [(length * k / n, P(base, length * k / n, people_feet(), move=people_move())) for k in range(n + 1)]}
CLIPS["People_Idle_Loop"] = people_stood("Idle_Loop", 2.5)
def people_copy(name: str) -> dict:
	"""CLIPS[name] with the people's feet at every key (its own turns kept, the hips raised as the
	idle's): a clip a person plays from People_Idle and back to it."""
	spec = dict(CLIPS[name])
	spec["keys"] = [(t, dict(p, turns=list(p["turns"]) + people_feet(1.0, tuple(p["move"])), move=Vector(p["move"]) + Vector(people_move())))
		for t, p in CLIPS[name]["keys"]]
	return spec
# A person's fidgets, talk and tiredness (HUMAN_FIDGETS, "talk", CLIP_TIRED's people): the same,
# stood as People_Idle stands. The orc's, the kobold's and the dead's keep the UAL's stance.
# The fallen knight's vigil too (747 amended (12)): keyed on Idle_Loop, its feet were the UAL's pace
# apart, which under his floor-length cloth read from above as a man down on one knee.
for _name in ("Fidget_LookBack", "Fidget_Shoulders", "Fidget_Sleeve", "Fidget_ArmsCrossed", "Knight_Vigil_Loop"):
	CLIPS["People_" + _name] = people_copy(_name)
CLIPS["People_Watch_Loop"] = people_copy("Watch_Loop")  # 916's watcher, stood as a person stands.
# The shift's hips go 3.5 cm aside: keyed every 0.1 s on the way over and back, so the planted feet
# stay put between keys (a key at each end only let the left one drift 3.5 cm).
def smooth(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)
def people_shift(share: float) -> list:
	# Its right-leg turns left out: they would move where the reach aims from; the lowered hips bend the knee.
	return [(bone, axis, degrees * share) for bone, axis, degrees in SHIFT if not bone.endswith("_r") or bone.startswith("spine")]
_SHIFT_AT = [(0.1 * k, k / 7.0) for k in range(8)] + [(2.2 + 0.1 * k, 1.0 - k / 8.0) for k in range(1, 9)]
CLIPS["People_Fidget_Shift"] = {"keys": [(t, P("Idle_Loop", t if t < 2.5 else (0.0 if t > 2.95 else t - 2.5), people_shift(smooth(w)) + people_feet(1.0, (-0.035 * smooth(w), 0.0, -0.01 * smooth(w))),
	move=Vector((-0.035 * smooth(w), 0.0, -0.01 * smooth(w))) + Vector(people_move()))) for t, w in _SHIFT_AT]}
CLIPS["People_Idle_LookAround_Loop"] = people_stood("Idle_LookAround_Loop", 4.6)
CLIPS["People_Idle_Talking_Loop"] = people_stood("Idle_Talking_Loop", 2.93)
CLIPS["People_Idle_Tired_Loop"] = people_stood("Idle_Tired_Loop", 2.3)

# The clips a person plays from People_Idle and back (877), stood as it stands. Each foot is in a
# stance: "idle" (PEOPLE_FOOT_*: the people's, from the UAL's idle stance), "own" (where the clip
# puts it) or "counter" (COUNTER_FOOT_*: hip width at a counter, from the UAL's counter stance), and
# goes from one to another over a window of the clip, carried with a lift (PEOPLE_STEP_LIFT, a step,
# not a slide), on its own while the clip has it planted or over the clip's own step. The hips are raised
# PEOPLE_LIFT only so far as both feet stand the people's idle stance (never in a kneel or a seat,
# where it would lift a knee or the seat off), and a work whose hands touch something takes no lift
# at all (lift 0: nothing above the pelvis moves, its hands where they were).
PEOPLE_STEP_LIFT = 0.06
COUNTER_FOOT_L = (-0.085, -0.008, 0.0)  # The UAL's counter stance (feet level, 0.36 m across) to hip width.
COUNTER_FOOT_R = (0.053, 0.013, 0.0)
PEOPLE_STANCES = {"idle": (PEOPLE_FOOT_L, PEOPLE_FOOT_R, PEOPLE_TOE), "own": ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (0.0, 0.0)),
	"counter": (COUNTER_FOOT_L, COUNTER_FOOT_R, (0.0, 0.0))}
def _people_foot(plan: list, t: float) -> tuple:
	"""A foot's [plan] ([stance] alone, or [(t0, t1, from, to, lifted), ...]) at [t]: (stance weights
	{name: w}, the lift off the ground)."""
	if isinstance(plan, str):
		return {plan: 1.0}, 0.0
	at = {plan[0][2]: 1.0}
	for t0, t1, a, b, lifted in plan:
		if t < t0:
			break
		u = 1.0 if t >= t1 else smooth((t - t0) / (t1 - t0))
		at = {a: 1.0 - u}
		at[b] = at.get(b, 0.0) + u
		if t < t1 and lifted:
			return at, PEOPLE_STEP_LIFT * math.sin(math.pi * u)
	return at, 0.0
def people_over(keys: list, left="idle", right="idle", lift: float = PEOPLE_LIFT) -> list:
	"""[keys] ([(t, P)]) with the people's legs: each foot by its plan (_people_foot), the hips
	raised [lift] while both stand the idle stance."""
	out = []
	for t, p in keys:
		legs = []
		weights = []
		for side, plan in ((0, left), (1, right)):
			at, up = _people_foot(plan, t)
			off = Vector()
			toe = 0.0
			for name, w in at.items():
				off += Vector(PEOPLE_STANCES[name][side]) * w
				toe += PEOPLE_STANCES[name][2][side] * w
			weights.append(at.get("idle", 0.0))
			legs.append((off, toe, up))
		hips = Vector(p["move"]) + Vector((0.0, 0.0, lift * min(weights)))
		turns = list(p["turns"])
		for (off, toe, up), thigh, foot, pole in ((legs[0], "thigh_l", "foot_l", (0.2, -1.0, 0.0)), (legs[1], "thigh_r", "foot_r", (-0.2, -1.0, 0.0))):
			if off.length < 1e-6 and up == 0.0 and abs(toe) < 1e-6 and hips == Vector(p["move"]):
				continue  # Wholly the clip's own (sat, knelt): its leg as it has it, the knee where it puts it.
			turns = [x for x in turns if not (x[2] == REACH and x[0] == thigh)]
			turns.append((thigh, ([(foot, tuple(off + Vector((0.0, 0.0, up)) - hips), 1.0)], pole, toe), REACH))
		out.append((t, dict(p, turns=turns, move=hips)))
	return out
def ual_keys(base: str, length: float) -> list:
	"""A UAL clip keyed every frame, as it is."""
	frames = round(length * FPS)
	return [(min(f / FPS, length), P(base, min(f / FPS, length))) for f in range(frames + 1)]



# The bite (805 amended (18); the coordinator, 11-11, after the fishing film at Jeff's pond: the float
# can't be seen at the play camera, so the bite reads on him): the rod tip yanked down at the water in
# a sharp tug (0.07 s), the arms dragged out and down after it and the trunk pulled over (the feet
# kept), held to 0.25 s, given back by 0.6 s. Two tugs in the 3 s bite (World's FISH_BITE_TICKS), at 0
# and 1.2 s, with items' float going under and its second splash (BITE_SPLASH_AGAIN); Client3D starts
# it from its first frame as the bite comes, so the first tug is the bite's first moment.
def planted(side: str, move: tuple) -> list:
	"""The [side] ("l" or "r") foot kept where its base stands it with the pelvis moved by [move]
	(the knee bending forward over it, the foot flat as the base has it)."""
	out = 1.0 if side == "l" else -1.0
	return [("thigh_" + side, ([("foot_" + side, tuple(-m for m in move), 1.0)], (0.2 * out, -1.0, 0.0)), REACH)]
def fish_tug(share: float) -> list:
	"""The rod pulled down [share] of the way from the hold toward the water."""
	lerp = lambda a, b: tuple(x + (y - x) * share for x, y in zip(a, b))
	return (one_hand(lerp((0.3, 0.12, -0.3), (0.48, 0.08, -0.52)), lerp(FISH_ROD, (0.0, -0.9, -0.42)), FISH_FACE, FISH_POLE)
		+ left_arm(*lerp((0.25, -0.11, -0.34), (0.4, -0.16, -0.5)), (0.5, 0.4, -1.0))
		+ [("spine_01", LIFT, -12.0 * share), ("spine_02", LIFT, -6.0 * share), ("Head", LIFT, -8.0 * share)])
def fish_tugged(at: float) -> list:
	"""One tug from [at] s: yanked down (0.07 s), held to the bottom (0.25 s), given back (0.6 s)."""
	keys = []
	for t, share, move in ((0.07, 0.9, (0.0, -0.035, -0.01)), (0.25, 1.0, (0.0, -0.045, -0.015)), (0.6, 0.15, (0.0, -0.005, 0.0))):
		keys.append((at + t, P("Idle_Loop", 0.0, fish_tug(share) + planted("l", move) + planted("r", move), move=move)))
	return keys
CLIPS["Fish_Bite_Loop"] = {"loop": True, "keys": [(0.0, P("Idle_Loop", 0.0, FISH_HOLD))] + fish_tugged(0.0)
	+ [(1.2, P("Idle_Loop", 0.0, FISH_HOLD))] + fish_tugged(1.2) + [(3.0, P("Idle_Loop", 0.0, FISH_HOLD))]}
CLIPS["Fish_Reel"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, FISH_HOLD)),
	(0.2, P("Idle_Loop", 0.0, FISH_UP, move=(0.0, 0.05, 0.0))),
	(0.5, P("Idle_Loop", 0.0, FISH_UP, move=(0.0, 0.05, 0.0))),
	(0.8, P("Idle_Loop", 0.0, FISH_HOLD)),
]}
CLIPS["Fish_Miss"] = {"keys": [
	(0.0, P("Idle_Loop", 0.0, FISH_HOLD)),
	(0.15, P("Idle_Loop", 0.0, FISH_LATE)),
	(0.45, P("Idle_Loop", 0.0, FISH_SLACK)),
	(0.8, P("Idle_Loop", 0.0, FISH_SLACK)),
]}


def args() -> list:
	return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def action_named(name: str):
	for action in bpy.data.actions:
		if action.name.split("|")[-1] == name:
			return action
	raise SystemExit("no clip %s in the pack" % name)


def depth(bone) -> int:
	return 0 if bone.parent is None else 1 + depth(bone.parent)


# The works, stood as people stand. Those whose hands meet a thing (the axe and the log, the saw,
# the hammer, the hoe's blade on the ground, forearms on the well's coping) lift nothing.
for _name, _lift in (("Chop_Loop", 0.0), ("Saw_Loop", 0.0), ("Hammer_Loop", 0.0), ("Hoe_Loop", 0.0), ("Lean_Rail_Loop", 0.0),
		("Herd_Loop", PEOPLE_LIFT), ("Carry_Game_Loop", PEOPLE_LIFT), ("Carry_Shoulder_Loop", PEOPLE_LIFT),
		("Fish_Hold_Loop", PEOPLE_LIFT), ("Fish_Bite_Loop", PEOPLE_LIFT), ("Fish_Cast", PEOPLE_LIFT), ("Fish_Reel", PEOPLE_LIFT),
		("Fish_Miss", PEOPLE_LIFT)):
	CLIPS["People_" + _name] = dict(CLIPS[_name], keys=people_over(CLIPS[_name]["keys"], lift=_lift))
# The keeper at the stall: hip width at the counter; stepping up, the clip's right foot steps
# (0.1 to 0.65 s) and the left is carried after it; stepping back, the left first, then the right.
for _name in ("Counter_Low_Idle_Loop", "Counter_Low_Show", "Counter_Low_Give"):
	CLIPS["People_" + _name] = dict(CLIPS[_name], keys=people_over(CLIPS[_name]["keys"], "counter", "counter", 0.0))
CLIPS["People_Counter_Low_Enter"] = {"keys": people_over(CLIPS["Counter_Low_Enter"]["keys"],
	[(0.65, 1.05, "idle", "counter", True)], [(0.1, 0.65, "idle", "counter", True)])}
CLIPS["People_Counter_Low_Exit"] = {"keys": people_over(CLIPS["Counter_Low_Exit"]["keys"],
	[(0.1, 0.5, "counter", "idle", True)], [(0.55, 1.1, "counter", "idle", True)])}
# The keeper at a bar (877, the coordinator's "tend_bar": the Mughouse's bar top 1.06 m): the UAL's
# counter clips (their wrists 1.08 m up) under Counter_Bar_* names, a key a frame, the chest lifted
# out of their lean (BAR_UPRIGHT; the coordinator, from the Mughouse's still: from the customers'
# side the stock lean showed the top of a head, slumped over the bar) with each wrist reached back
# to where the stock clip has it ("@base"), so the hands stay on the top, its show and give kept;
# the lift eased in over the step up and out over the step back. The people's copies stood and
# stepped as at the stall.
BAR_UPRIGHT = [("spine_01", LIFT, 8.0), ("spine_02", LIFT, 8.0), ("spine_03", LIFT, 4.0)]
def bar_upright(base: str, length: float, ease: str = "") -> list:
	"""[base] (a UAL counter clip, [length] seconds) a key a frame with BAR_UPRIGHT, the wrists
	kept at the stock clip's; its share 1 throughout, or eased "in" from 0 or "out" to 0."""
	frames = round(length * FPS)
	keys = []
	for f in range(frames + 1):
		t = min(f / FPS, length)
		share = 1.0 if ease == "" else (t / length if ease == "in" else 1.0 - t / length)
		share = share * share * (3.0 - 2.0 * share)
		kept = [("upperarm_l", ([("hand_l@base", (0.0, 0.0, 0.0), 1.0)], (1.0, -0.3, -0.2)), REACH),
			("upperarm_r", ([("hand_r@base", (0.0, 0.0, 0.0), 1.0)], (-1.0, -0.3, -0.2)), REACH)]
		keys.append((t, P(base, t, [(bone, axis, degrees * share) for bone, axis, degrees in BAR_UPRIGHT] + kept)))
	return keys
for _name, _base, _length, _ease in (("Counter_Bar_Idle_Loop", "Counter_Idle_Loop", 2.6667, ""), ("Counter_Bar_Show", "Counter_Show", 4.6667, ""),
		("Counter_Bar_Give", "Counter_Give", 4.3667, ""), ("Counter_Bar_Enter", "Counter_Enter", 1.1667, "in"),
		("Counter_Bar_Exit", "Counter_Exit", 1.1667, "out")):
	CLIPS[_name] = {"loop": _name.endswith("_Loop"), "keys": bar_upright(_base, _length, _ease)}
for _name in ("Counter_Bar_Idle_Loop", "Counter_Bar_Show", "Counter_Bar_Give"):
	CLIPS["People_" + _name] = dict(CLIPS[_name], keys=people_over(CLIPS[_name]["keys"], "counter", "counter", 0.0))
CLIPS["People_Counter_Bar_Enter"] = {"keys": people_over(CLIPS["Counter_Bar_Enter"]["keys"],
	[(0.65, 1.05, "idle", "counter", True)], [(0.1, 0.65, "idle", "counter", True)])}
CLIPS["People_Counter_Bar_Exit"] = {"keys": people_over(CLIPS["Counter_Bar_Exit"]["keys"],
	[(0.1, 0.5, "counter", "idle", True)], [(0.55, 1.1, "counter", "idle", True)])}
# The goblin keeper at a shop counter (TASK 79, the coordinator's go: Snagfin at Umbrage's prop.shop_counter, its top
# 0.58 m and its back edge 0.63 m before the middle of his cell; he is drawn 1.00 m, the goblin's rig 1.20 m at rest):
# the UAL's counter clips, a key a frame, the trunk stood up as at the bar (BAR_UPRIGHT) and let a little forward over
# the top (GOBLIN_COUNTER_LEAN), the shoulders brought forward, and both wrists reached to the top's back edge at his
# shoulder's height (GOBLIN_COUNTER_LEFT, _RIGHT: from the shoulder, in the mannequin's metres, the goblin's arm 0.353
# m to the mannequin's 0.547, so 1.55 times what the goblin's wrist is to take), the stock clip's own moves (its
# breath, its show, its give) kept at GOBLIN_COUNTER_MOVES of their size about where it rests (COUNTER_REST_LEFT,
# _RIGHT: the stock idle's wrists from its shoulders); eased in over the step up and out over the step back, as the
# bar's are. He steps up to the counter's open back in them (GOBLIN_COUNTER_STEP, the hips carried that far ahead
# and each foot stepped after them, lifted, over the stock step's windows: the right then the left going in, the left
# then the right coming back; held there through the idle, the show and the give), so his feet are stepped, not slid;
# Client3D plays these for the goblin's body at a shop counter alone (its COUNTER_TEND).
GOBLIN_COUNTER_LEAN = [("spine_01", LIFT, -4.0), ("spine_02", LIFT, -3.0), ("spine_03", LIFT, -1.0), ("Head", LIFT, 5.0)]
GOBLIN_COUNTER_SHOULDERS = both("clavicle", TURN, -8.0)
GOBLIN_COUNTER_LEFT = (-0.05, -0.41, 0.03)
GOBLIN_COUNTER_RIGHT = (-0.09, -0.485, -0.06)
GOBLIN_COUNTER_MOVES = 0.6
COUNTER_REST_LEFT = (0.114, -0.353, -0.253)
COUNTER_REST_RIGHT = (-0.209, -0.033, -0.368)
GOBLIN_COUNTER_STEP = 0.79
GOBLIN_STEP_IN = {"hips": (0.1, 1.05), "r": (0.1, 0.65), "l": (0.65, 1.05)}
GOBLIN_STEP_OUT = {"hips": (0.1, 1.1), "l": (0.1, 0.5), "r": (0.55, 1.1)}
def _stepped(window: tuple, t: float) -> float:
	return 0.0 if t <= window[0] else 1.0 if t >= window[1] else smooth((t - window[0]) / (window[1] - window[0]))
def goblin_counter(base: str, length: float, ease: str = "") -> list:
	"""[base] (a UAL counter clip, [length] seconds) a key a frame for the goblin at a shop counter; its share 1
	throughout, or eased "in" from 0 or "out" to 0 (the wrists from the stock clip's to the counter's)."""
	frames = round(length * FPS)
	keys = []
	for f in range(frames + 1):
		t = min(f / FPS, length)
		share = 1.0 if ease == "" else (t / length if ease == "in" else 1.0 - t / length)
		share = share * share * (3.0 - 2.0 * share)
		m = GOBLIN_COUNTER_MOVES
		# How far he has stepped: the hips and each foot (0 at the stock stance, 1 at the counter's open back).
		plan = GOBLIN_STEP_IN if ease == "in" else GOBLIN_STEP_OUT if ease == "out" else None
		went = {k: (1.0 if plan is None else _stepped(plan[k], t) if ease == "in" else 1.0 - _stepped(plan[k], t)) for k in ("hips", "l", "r")}
		move = (0.0, -GOBLIN_COUNTER_STEP * went["hips"], 0.0)
		legs = []
		if plan is not None:
			for side, pole in (("l", (0.2, -1.0, 0.0)), ("r", (-0.2, -1.0, 0.0))):
				u = _stepped(plan[side], t)
				lift = PEOPLE_STEP_LIFT * math.sin(math.pi * u) if 0.0 < u < 1.0 else 0.0
				legs.append(("thigh_" + side, ([("foot_" + side, (0.0, -GOBLIN_COUNTER_STEP * went[side] - move[1], lift), 1.0)], pole), REACH))
		reaches = []
		for side, there, rest, pole in (("l", GOBLIN_COUNTER_LEFT, COUNTER_REST_LEFT, (1.0, -0.3, -0.4)),
				("r", GOBLIN_COUNTER_RIGHT, COUNTER_REST_RIGHT, (-1.0, -0.3, -0.4))):
			# share x (the shoulder + there + m x (the stock wrist from its shoulder - rest)) + (1 - share) x the stock wrist.
			off = tuple(there[i] - m * rest[i] for i in range(3))
			reaches.append(("upperarm_" + side, ([("hand_%s@base" % side, move, 1.0 - share + share * m),
				("upperarm_" + side, off, share), ("upperarm_%s@base" % side, move, -share * m)], pole), REACH))
		turns = [(bone, axis, degrees * share) for bone, axis, degrees in BAR_UPRIGHT + GOBLIN_COUNTER_LEAN + GOBLIN_COUNTER_SHOULDERS]
		keys.append((t, P(base, t, turns + legs + reaches, move=move)))
	return keys
for _name, _base, _length, _ease in (("Goblin_Counter_Idle_Loop", "Counter_Idle_Loop", 2.6667, ""),
		("Goblin_Counter_Show", "Counter_Show", 4.6667, ""), ("Goblin_Counter_Give", "Counter_Give", 4.3667, ""),
		("Goblin_Counter_Enter", "Counter_Enter", 1.1667, "in"), ("Goblin_Counter_Exit", "Counter_Exit", 1.1667, "out")):
	CLIPS[_name] = {"loop": _name.endswith("_Loop"), "keys": goblin_counter(_base, _length, _ease)}
# Down and up: sat on a seat (the right foot steps with the clip's own, the left carried to the
# seat's), sat on the ground, a kneel (the left foot, planted before the knee, kept at the people's;
# the knelt right leg the clip's own).
CLIPS["People_Sitting_Enter"] = {"keys": people_over(ual_keys("Sitting_Enter", 1.3),
	[(0.5, 0.85, "idle", "own", True)], [(0.05, 0.5, "idle", "own", True)])}
CLIPS["People_Sitting_Exit"] = {"keys": people_over(ual_keys("Sitting_Exit", 1.0333),
	[(0.0, 0.35, "own", "idle", True)], [(0.75, 1.0333, "own", "idle", True)])}
CLIPS["People_GroundSit_Enter"] = {"keys": people_over(ual_keys("GroundSit_Enter", 2.5),
	[(0.8, 1.2, "idle", "own", True)], [(0.1, 0.75, "idle", "own", True)])}
CLIPS["People_GroundSit_Exit"] = {"keys": people_over(ual_keys("GroundSit_Exit", 2.1667),
	[(1.2, 1.5, "own", "idle", True)], [(1.55, 1.9, "own", "idle", True)])}
CLIPS["People_Fixing_Kneeling"] = {"keys": people_over(ual_keys("Fixing_Kneeling", 5.2),
	"idle", [(0.1, 0.6, "idle", "own", True), (4.45, 5.0, "own", "idle", True)])}
# The kneel at work as a loop (the coordinator, 11-12, from maps' stills on main: the hunter at his
# work stood on straight legs). Fixing_Kneeling goes down, works and gets up again in its 5.2 s and
# plays once, so a work word that looped it held its last frame: standing. Now its three parts: down
# (to KNEEL_FROM), the knelt work looped (KNEEL_FROM to KNEEL_TO, its last KNEEL_EASE eased back to
# its start: there the hands meet within 7 mm, the wrists and fingers turn back) and up (from
# KNEEL_TO); a work's "enter" and "exit" play the down and the up. The people's copies keep its
# feet as People_Fixing_Kneeling has them.
KNEEL_FROM = 26 / FPS
KNEEL_TO = 90 / FPS
KNEEL_EASE = 0.4
KNEEL_LENGTH = 5.2
def ual_slice(base: str, start: float, end: float) -> list:
	"""A UAL clip from [start] to [end] keyed every frame, its time from 0."""
	return [(f / FPS - start, P(base, min(f / FPS, end))) for f in range(round(start * FPS), round(end * FPS) + 1)]
def kneel_work_keys() -> list:
	keys = [(t, p) for t, p in ual_slice("Fixing_Kneeling", KNEEL_FROM, KNEEL_TO) if t <= KNEEL_TO - KNEEL_FROM - KNEEL_EASE + 1e-6]
	return keys + [(KNEEL_TO - KNEEL_FROM, P("Fixing_Kneeling", KNEEL_FROM))]
CLIPS["Kneel_Down"] = {"keys": ual_slice("Fixing_Kneeling", 0.0, KNEEL_FROM)}
CLIPS["Kneel_Work_Loop"] = {"loop": True, "keys": kneel_work_keys()}
CLIPS["Kneel_Up"] = {"keys": ual_slice("Fixing_Kneeling", KNEEL_TO, KNEEL_LENGTH)}
CLIPS["People_Kneel_Down"] = {"keys": people_over(ual_slice("Fixing_Kneeling", 0.0, KNEEL_FROM),
	"idle", [(0.1, 0.6, "idle", "own", True)])}
CLIPS["People_Kneel_Work_Loop"] = {"loop": True, "keys": people_over(kneel_work_keys(), "idle", "own")}
CLIPS["People_Kneel_Up"] = {"keys": people_over(ual_slice("Fixing_Kneeling", KNEEL_TO, KNEEL_LENGTH),
	"idle", [(4.45 - KNEEL_TO, 5.0 - KNEEL_TO, "own", "idle", True)])}


class Rig:
	def __init__(self, arm):
		self.arm = arm
		self.bones = sorted(arm.data.bones, key=depth)  # Parents first.
		if arm.animation_data is None:
			arm.animation_data_create()

	def posed(self, base: str, at: float) -> dict:
		"""Each bone's armature-space matrix in [base] at [at] seconds ("rest": the rest pose)."""
		if base == "rest":
			return {b.name: b.matrix_local.copy() for b in self.bones}
		self.arm.animation_data.action = action_named(base)
		frame = at * FPS
		bpy.context.scene.frame_set(int(math.floor(frame)), subframe=frame - math.floor(frame))
		bpy.context.view_layer.update()
		return {b.name: self.arm.pose.bones[b.name].matrix.copy() for b in self.bones}

	def pose(self, spec: dict) -> dict:
		"""[spec]'s matrices: its base's, each bone turned about its own head after its parents'
		turns carried it, the pelvis moved; its reaches met in order."""
		turns = [t for t in spec["turns"] if t[2] != REACH]
		for bone, reach, _reach in [t for t in spec["turns"] if t[2] == REACH]:
			target, pole = reach[0], reach[1]
			now = self.turned(spec, turns)
			leg = bone.startswith("thigh")
			if leg:  # A leg's reach (planted()): thigh, calf, the ankle to [target], the foot kept as its base has it.
				fore, hand = bone.replace("thigh", "calf"), bone.replace("thigh", "foot")
			else:
				fore, hand = bone.replace("upperarm", "lowerarm"), bone.replace("upperarm", "hand")
			# "bone@base": that bone's head as the base clip has it at [at], before any turn (a wrist kept
			# where the stock clip puts it while the trunk above it moves: the bar's upright keeper).
			stock = self.posed(spec["base"], spec["at"]) if any(b.endswith("@base") for b, _o, _w in target) else None
			at = sum((((stock[b[:-5]] if b.endswith("@base") else now[b]).translation + Vector(off)) * w
				for b, off, w in target), Vector())
			if isinstance(pole, list):  # A point: toward it from the shoulder.
				pole = sum(((now[b].translation + Vector(off)) * w for b, off, w in pole), Vector()) - now[bone].translation
			upper, lower = solve(now[bone].translation, now[fore].translation, now[hand].translation, at, Vector(pole))
			turns = turns + [(bone, upper, AIM), (fore, lower, AIM)]
			if leg:  # A third item turns the foot that many degrees about the vertical (toward its outside at +).
				toe = self.posed(spec["base"], spec["at"])[hand].col[1].xyz.copy()
				if len(reach) > 2:
					toe.rotate(Quaternion((0.0, 0.0, 1.0), math.radians(reach[2])))
				if len(reach) > 3 and reach[3]:  # A fourth tips the toe down that many degrees (the heel up).
					toe.rotate(Quaternion(toe.cross(Vector((0.0, 0.0, 1.0))).normalized(), math.radians(reach[3])))
				turns.append((hand, toe, AIM))
		return self.turned(spec, turns)

	def turned(self, spec: dict, listed: list) -> dict:
		base = self.posed(spec["base"], spec["at"])
		turns = {}
		for bone, axis, degrees in listed:
			turns.setdefault(bone, []).append((axis, degrees))
		out = {}
		for b in self.bones:
			carried = base[b.name]
			if b.parent is not None:
				carried = out[b.parent.name] @ base[b.parent.name].inverted() @ base[b.name]
			if b.name == "pelvis" and spec["move"].length > 0.0:
				carried = Matrix.Translation(spec["move"]) @ carried
			for axis, degrees in turns.get(b.name, []):
				if degrees is None:
					# AIM: pointed along [axis], from wherever it points now.
					turn = carried.col[1].xyz.normalized().rotation_difference(axis.normalized())
				elif degrees == GRASP:
					length, side = (Vector(v).normalized() for v in axis)
					z = length
					x = -(side - z * side.dot(z)).normalized()
					want = Matrix((x, z.cross(x), z)).transposed()
					turn = (want @ carried.to_3x3().normalized().inverted()).to_quaternion()
				else:
					turn = Quaternion(axis, math.radians(degrees))
				head = carried.translation.copy()
				carried = Matrix.Translation(head) @ turn.to_matrix().to_4x4() @ Matrix.Translation(-head) @ carried
			out[b.name] = carried
		return out

	def basis(self, matrices: dict) -> dict:
		"""The pose-space (local) transform of each bone that gives [matrices]."""
		out = {}
		for b in self.bones:
			rest = b.matrix_local
			if b.parent is None:
				out[b.name] = rest.inverted() @ matrices[b.name]
			else:
				rest_in_parent = b.parent.matrix_local.inverted() @ rest
				out[b.name] = (matrices[b.parent.name] @ rest_in_parent).inverted() @ matrices[b.name]
		return out

	def key(self, action, frame: float, matrices: dict, last: dict) -> None:
		self.arm.animation_data.action = action
		for b in self.bones:
			pb = self.arm.pose.bones[b.name]
			pb.rotation_mode = "QUATERNION"
			local = self.basis_cache[b.name]
			loc, rot, _scale = local.decompose()
			if b.name in last and last[b.name].dot(rot) < 0.0:
				rot = -rot  # The short way from the last key.
			last[b.name] = rot
			pb.location = loc
			pb.rotation_quaternion = rot
			pb.keyframe_insert("location", frame=frame)
			pb.keyframe_insert("rotation_quaternion", frame=frame)

	def segment_poses(self, clip: dict, base: str, times: list, extra: list = None) -> list:
		"""A segment's armature-space matrices at [times]: the base's, or with the clip's own "turns" on every
		frame after its parents' (People_Jog_Short's trunk); its "rise" scales the pelvis's height about its
		mean over the segment (character axes, z up); "floor" (a clip) holds each foot where the base puts it
		but no lower than that clip's lowest ball of the foot ("kept feet"), and "kept_hands" each hand where
		the base puts it, carried with the hips' rise (so a trunk turned up leaves the arms as they swung)."""
		rise = clip.get("rise", 1.0)
		turns = list(clip.get("turns", ()))
		if not turns and rise == 1.0 and "floor" not in clip and not clip.get("untwist") and not clip.get("arms") and not clip.get("body"):
			return [self.posed(base, t) for t in times]
		arms = run_arms(self, clip, base, times) if clip.get("arms") else None
		heights = [self.posed(base, t)["pelvis"].translation.z for t in times]
		mean = sum(heights) / len(heights)
		body = run_body(self, clip, base, times, heights) if clip.get("body") else None
		ahead = clip["body"].get("ahead", 0.0) if body else 0.0
		floor = self.floor_of(clip["floor"]) if "floor" in clip else None
		out = []
		specs = []
		for i, (t, z) in enumerate(zip(times, heights)):
			# "hips_up" (m): the pelvis raised by that much on every frame, the feet held where they were (the
			# knees opened: less fold at the passing pose).
			move = (0.0, -ahead, (mean - z) * (1.0 - rise) + clip.get("hips_up", 0.0))
			frame_turns = list(turns)
			stock = self.posed(base, t)
			if clip.get("untwist"):
				frame_turns += untwisted(stock, clip["untwist"])
			if body:
				frame_turns += body[i][0]
				if body[i][1]:
					# The roll taken back on a spine the untwist and the pelvis have yawed: the neck turned by
					# exactly what the spine's tilts gave it, so the head keeps the bearing and pitch it had.
					plain = self.pose(P(base, t, frame_turns, move=move))["neck_01"].to_3x3().normalized().to_quaternion()
					frame_turns += body[i][1]
					rolled = self.pose(P(base, t, frame_turns, move=move))["neck_01"].to_3x3().normalized().to_quaternion()
					axis, angle = (plain @ rolled.inverted()).to_axis_angle()
					frame_turns.append(("neck_01", Vector(axis), math.degrees(angle)))
				if clip["body"].get("hold_head"):
					# TASK 100: the head's bearing held to the stock's: the jog's lean and settle, pitched on a trunk
					# that yaws with the stride, turned the head's facing 3.3 degrees side to side against the pack's
					# 2.1; the neck turned back about the vertical by what they added (its pitch untouched).
					now = self.pose(P(base, t, frame_turns, move=move))["Head"]
					was = stock["Head"]
					ahead_v = Vector((0.0, -1.0, 0.0))
					c = max(range(3), key=lambda k: abs(was.col[k].xyz.dot(ahead_v)))
					sign = 1.0 if was.col[c].xyz.dot(ahead_v) >= 0.0 else -1.0
					facing = lambda m: math.atan2(m.col[c].xyz.x * sign, -m.col[c].xyz.y * sign)
					frame_turns.append(("neck_01", TURN, -math.degrees(facing(now) - facing(was))))
			if rise != 1.0 or floor is not None:
				for side, sign in (("l", 1.0), ("r", -1.0)):
					lift = max(0.0, floor - stock["ball_" + side].translation.z) if floor is not None else 0.0
					lift += extra[i][side] if extra else 0.0
					along = extra[i].get(side + "_h", (0.0, 0.0)) if extra else (0.0, 0.0)  # "stance": the foot moved over the ground.
					pitch = extra[i].get(side + "_pitch", 0.0) if extra else 0.0  # "push": the heel up, the toe down.
					frame_turns.append(("thigh_" + side, ([("foot_%s@base" % side, (along[0], along[1], lift), 1.0)], (0.2 * sign, -1.0, 0.0), 0.0, pitch), REACH))
			if clip.get("kept_hands"):
				for side in ("l", "r"):
					frame_turns.append(("upperarm_" + side, ([("hand_%s@base" % side, move, 1.0)], [("lowerarm_" + side, (0.0, 0.0, 0.0), 1.0)]), REACH))
			specs.append((t, frame_turns, move))
		if arms is not None:
			# Each wrist from the hips (the pelvis's head): its shoulder's place from the pelvis as the trunk now
			# stands (its turns met), across and fore-aft its mean over the cycle, its height this frame's, and the
			# arm's swing on that; the elbow takes up the shoulders' own sway (a trunk leant into the jog carries
			# them across together on what twist is left: 0.13 m a hand, placed from the shoulders).
			rel = []
			for t, frame_turns, move in specs:
				stood = self.pose(P(base, t, frame_turns, move=move))
				rel.append({s: stood["upperarm_" + s].translation - stood["pelvis"].translation for s in ("l", "r")})
			mean = {s: sum((r[s] for r in rel), Vector()) / len(rel) for s in ("l", "r")}
			for i, (t, frame_turns, move) in enumerate(specs):
				for side, sign in (("l", 1.0), ("r", -1.0)):
					at = Vector((mean[side].x, mean[side].y, rel[i][side].z)) + arms[i][side]
					frame_turns = frame_turns + [("upperarm_" + side, ([("pelvis", tuple(at), 1.0)], (0.3 * sign, 1.0, -0.3)), REACH)]
				specs[i] = (t, frame_turns, move)
		for t, frame_turns, move in specs:
			out.append(self.pose(P(base, t, frame_turns, move=move)))
		return out

	def floor_of(self, clip: str) -> float:
		"""[clip]'s lowest ball of the foot (armature z), over its frames, and PEOPLE_JOG_TOE_ABOVE over it: the
		toe bone as Godot's retarget places it reads 2 cm under the ball's head where the jog tips the foot."""
		first, last = (int(f) for f in action_named(clip).frame_range)
		return PEOPLE_JOG_TOE_ABOVE + min(self.posed(clip, f / FPS)[b].translation.z for f in range(first, last + 1) for b in ("ball_l", "ball_r"))

	def armature(self, basis: dict) -> dict:
		"""basis()'s inverse: each bone's armature-space matrix from its pose-space one."""
		out = {}
		for b in self.bones:
			if b.parent is None:
				out[b.name] = b.matrix_local @ basis[b.name]
			else:
				out[b.name] = out[b.parent.name] @ (b.parent.matrix_local.inverted() @ b.matrix_local) @ basis[b.name]
		return out

	def author(self, name: str, clip: dict):
		action = bpy.data.actions.new(name)
		action.use_fake_user = True
		last = {}
		if "segment" in clip:
			base, start, end = clip["segment"]
			times = [start + f / FPS for f in range(round((end - start) * FPS) + 1)]
			if "time" in clip:
				# The segment played in that share of its length, in whole frames, its ends the segment's own
				# (a quicker cadence over the same ground).
				span = round((end - start) * FPS) / FPS
				n = round(span * clip["time"] * FPS)
				times = [start + span * f / n for f in range(n + 1)]
			frames = [self.basis(m) for m in self.segment_poses(clip, base, times)]
			if "stride" in clip:
				frames = narrowed(frames, clip["stride"])
			if "floor" in clip:
				# The legs' narrowing moves the feet after their reach: each ball of the foot found under the floor
				# is lifted by as much again and the frames made anew, until none is under by more than 2 mm.
				# "clear" (m): over each foot's swing (the frames it moves forward, as the narrowed frames first
				# have it), its toe's end at least that high over its lowest (swing_arcs: up over the swing's first
				# sixth, held through the passing pose, down over its last); the planted foot as it was (the
				# narrowed legs lowered the swing: the toe 2 cm over the cobbles at the passing pose).
				floor = self.floor_of(clip["floor"])
				extra = [{"l": 0.0, "r": 0.0} for _t in times]
				toe = {s: next(b.length for b in self.bones if b.name == "ball_" + s) for s in ("l", "r")}
				tip = lambda arm, side: arm["ball_" + side] @ Vector((0.0, toe[side], 0.0))  # The toe's end.
				arc = swing_arcs([self.armature(b) for b in frames], clip["clear"], tip) if "clear" in clip else None
				for _pass in range(6 if arc else 4):
					under = 0.0
					for i, basis in enumerate(frames):
						arm = self.armature(basis)
						for side in ("l", "r"):
							short = floor - arm["ball_" + side].translation.z
							if arc:
								short = max(short, arc[side][i] - (tip(arm, side).z - arc["low"][side]))
							if short > 0.0:
								extra[i][side] += short
								under = max(under, short)
					print("floor %s pass %d: under by %.3f m at most" % (name, _pass, under))
					if under <= 0.002:
						break
					frames = [self.basis(m) for m in self.segment_poses(clip, base, times, extra)]
					if "stride" in clip:
						frames = narrowed(frames, clip["stride"])
				if "stance" in clip:
					# "stance" (a share of a step): each foot down that share of a step (the lower of its heel and
					# its ball as deep as at the middle of its stance, the ball on a line at the planted speed), the
					# stance grown about its middle frame, its swing the floored swing played in the frames left
					# (stance_plan); the hips as they were. Driven by the feet's reach as the floor is, until no ball
					# is off its mark by more than 2 mm or the passes run out.
					rest = {b.name: b.matrix_local.translation.z for b in self.bones if b.name.startswith(("foot_", "ball_"))}
					plan = stance_plan([self.armature(b) for b in frames], clip["stance"], rest, clip.get("stance_ahead", 0.5), clip.get("push", 0.0), clip.get("strike", 0.0), clip.get("mirror", ""))
					ball = lambda arm, side: arm["ball_" + side].translation
					if clip.get("push", 0.0) or clip.get("strike", 0.0):
						for i in range(len(frames)):
							for side in ("l", "r"):
								extra[i][side + "_pitch"] = plan[side + "_pitch"][i]
						frames = [self.basis(m) for m in self.segment_poses(clip, base, times, extra)]
						if "stride" in clip:
							frames = narrowed(frames, clip["stride"])
					for side in ("l", "r"):
						print("STANCE %s %s: %d frames down, was %d; swing %d frames, was %d" % ((name, side) + plan["counts"][side]))
					for _pass in range(12):
						arms = [self.armature(b) for b in frames]
						off_most = 0.0
						for i in range(len(frames) - 1):
							for side in ("l", "r"):
								off = plan[side][i] - ball(arms[i], side)
								if i in plan[side + "_sole"]:
									now = min(arms[i]["foot_" + side].translation.z - rest["foot_" + side], ball(arms[i], side).z - rest["ball_" + side])
									off.z = plan[side + "_sole"][i] - now
								h = extra[i].get(side + "_h", (0.0, 0.0))
								extra[i][side + "_h"] = (h[0] + off.x, h[1] + off.y)
								extra[i][side] += off.z
								if off.length > off_most:
									worst = (i, side, tuple(round(c, 3) for c in off))
								off_most = max(off_most, off.length)
						extra[len(frames) - 1] = dict(extra[0])
						print("stance %s pass %d: a ball off its mark by %.3f m at most (%s)" % (name, _pass, off_most, worst))
						if off_most <= 0.002:
							break
						frames = [self.basis(m) for m in self.segment_poses(clip, base, times, extra)]
						if "stride" in clip:
							frames = narrowed(frames, clip["stride"])
					# The loop closed on its first frame (977): the last is the base's own end pose with the first's
					# feet, which the passes never meet (they meet frames 0 to n-1), and the pack's jog does not close
					# (its left foot 17 mm higher there than at the start). The left lands across the seam: keyed so,
					# it hovered 2 cm for a key and planted a key late, where the right comes straight down.
					frames[-1] = frames[0]
			for f, basis in enumerate(frames):
				self.basis_cache = basis
				self.key(action, f, None, last)
		else:
			for at, spec in clip["keys"]:
				self.basis_cache = self.basis(self.pose(spec))
				self.key(action, round(at * FPS), None, last)
		if name in STRIKES:
			CONTACT[name] = self.contact(action, STRIKES[name])
		self.arm.animation_data.action = None
		frames = action.frame_range
		print("clip %-12s %.2f s%s%s" % (name, (frames[1] - frames[0]) / FPS, ", loops" if clip.get("loop") else "",
			", contact %.2f s" % CONTACT[name] if name in CONTACT else ""))
		return action


def cyclic_runs(flags: list) -> list:
	"""The runs of True in a looping [flags], as lists of indices (a run over the end goes on from the start)."""
	n = len(flags)
	if all(flags) or not any(flags):
		return [list(range(n))] if all(flags) else []
	start = next(i for i in range(n) if flags[i] and not flags[i - 1])
	runs, run = [], []
	for k in range(n):
		i = (start + k) % n
		if flags[i]:
			run.append(i)
		elif run:
			runs.append(run)
			run = []
	if run:
		runs.append(run)
	return runs


def stance_plan(arms: list, share: float, rest: dict, ahead: float = 0.5, push: float = 0.0, strike: float = 0.0, mirror: str = "") -> dict:
	"""Each foot's ball of the foot (armature xyz) per frame of a looping segment's [arms] with its stance grown to
	[share] of a step: its sole (the lower of the foot bone's and the ball's height over their [rest] heights) is
	down within 2 cm of its lowest; the new stance, round(share * n / 2) frames about the old one's middle frame m,
	moves the whole foot (its own turn kept) so its sole is as deep as at m and its ball on the line through m's at
	the planted speed (stance_lines' median); the swing left, the old swing's balls played over its frames by its
	share (a straight blend between the two ends' gaps added, so it leaves where the stance ends and lands where the
	next begins). {"l": [Vector xyz per frame, the last the first], "r": ..., "counts": {side: (down, was, swing,
	was)}}."""
	n = len(arms) - 1
	out = {"counts": {}}
	for side in ("l", "r"):
		ball = [arms[i]["ball_" + side].translation.copy() for i in range(n)]
		sole = [min(arms[i]["foot_" + side].translation.z - rest["foot_" + side], ball[i].z - rest["ball_" + side]) for i in range(n)]
		low = min(sole)
		runs = cyclic_runs([s <= low + 0.02 for s in sole])
		old = max(runs, key=len)
		m = old[len(old) // 2]
		firm = [i for i in range(n) if sole[i] <= low + 0.005]
		vel = [((ball[(i + 1) % n] - ball[i - 1]) / 2.0).xy for i in firm]
		v = Vector((sorted(s.x for s in vel)[len(vel) // 2], sorted(s.y for s in vel)[len(vel) // 2]))
		count = max(len(old), round(share * n / 2.0))
		before = round((count - 1) * ahead)  # The frames of it before the middle one ([ahead] of them).
		down = [(m - before + k) % n for k in range(count)]
		want = [None] * n
		pitch = [0.0] * n
		for k, f in enumerate(down):
			if k > before:
				pitch[f] = push * (k - before) / max(1, count - 1 - before)
			elif k < before:
				pitch[f] = -strike * (before - k) / max(1, before)
			d = k - before
			at = ball[f].copy()
			at.x, at.y = ball[m].x + v.x * d, ball[m].y + v.y * d
			at.z = ball[f].z + (sole[m] - sole[f])
			want[f] = at
		out[side + "_sole"] = {f: sole[m] for f in down}  # Over the stance the sole's depth, not the ball's, is met.
		# The swing: the old one (from the frame after the old stance to the frame before it) over the new one's.
		old_swing = [(old[-1] + 1 + k) % n for k in range(n - len(old))]
		new_swing = [(down[-1] + 1 + k) % n for k in range(n - count)]
		if new_swing:
			path = [ball[old[-1]]] + [ball[i] for i in old_swing] + [ball[old[0]]]
			sample = lambda u: path[min(int(u), len(path) - 2)].lerp(path[min(int(u), len(path) - 2) + 1], u - min(int(u), len(path) - 2))
			last = len(new_swing) + 1
			gap_from = want[down[-1]] - ball[old[-1]]
			gap_to = want[down[0]] - ball[old[0]]
			for j, f in enumerate(new_swing):
				u = (j + 1) / last
				blend = gap_from.lerp(gap_to, u)
				want[f] = sample(u * (len(path) - 1)) + Vector((blend.x, blend.y, max(0.0, blend.z)))
		out[side] = want + want[:1]
		out[side + "_pitch"] = pitch + pitch[:1]
		out["counts"][side] = (count, len(old), n - count, n - len(old))
	if mirror:
		# The other foot as [mirror]'s, half a cycle on, across the middle (x): the two feet alike (the pack's jog
		# is uneven, and the left foot met its stance's last key 3 cm short where the right met its own).
		other = "l" if mirror == "r" else "r"
		half = n // 2
		want = []
		for i in range(n):
			v = out[mirror][(i + half) % n].copy()
			v.x = -v.x
			want.append(v)
		out[other] = want + want[:1]
		out[other + "_pitch"] = [out[mirror + "_pitch"][(i + half) % n] for i in range(n)] + [out[mirror + "_pitch"][half % n]]
		out[other + "_sole"] = {(f - half) % n: d for f, d in out[mirror + "_sole"].items()}
		out["counts"][other] = out["counts"][mirror]
	return out


def swing_arcs(arms: list, clear: float, tip) -> dict:
	"""Each foot's wanted toe-end height ([tip](arm, side)) over its lowest per frame (a looping segment's
	[arms]): over its swing (the frames its toe moves forward, against the way its planted frames move),
	[clear] * min(1, 2 sin(pi u)) of the swing's share u (up over its first sixth, held, down over its last);
	0 elsewhere. {"l": [...], "r": [...], "low": {"l": z, "r": z}}."""
	out = {"low": {}}
	n = len(arms) - 1  # The last frame is the first again.
	for side in ("l", "r"):
		pos = [tip(arms[i], side) for i in range(n)]
		low = min(p.z for p in pos)
		out["low"][side] = low
		axis = 0 if max(p.x for p in pos) - min(p.x for p in pos) > max(p.y for p in pos) - min(p.y for p in pos) else 1
		vel = [pos[(i + 1) % n][axis] - pos[i - 1][axis] for i in range(n)]
		planted = [vel[i] for i in range(n) if pos[i].z <= low + 0.01]
		back = 1.0 if sum(planted) > 0.0 else -1.0  # The planted foot's way, in the segment's axis.
		swing = [vel[i] * back < 0.0 for i in range(n)]
		want = [0.0] * n
		if all(swing) or not any(swing):
			out[side] = want + want[:1]
			continue
		start = next(i for i in range(n) if swing[i] and not swing[i - 1])
		i = start
		while True:
			run = []
			while swing[i % n] and len(run) < n:
				run.append(i % n)
				i += 1
			for k, f in enumerate(run):
				want[f] = clear * min(1.0, 2.0 * math.sin(math.pi * (k + 1) / (len(run) + 1)))
			while not swing[i % n]:
				i += 1
			if i % n == start:
				break
		out[side] = want + want[:1]
	return out


def solve(shoulder: Vector, elbow: Vector, wrist: Vector, target: Vector, pole: Vector) -> tuple:
	"""The upper arm's and forearm's directions that bring the wrist to [target], the elbow
	toward [pole]; a target past the arm's reach is met as far as the straight arm goes."""
	upper, fore = (elbow - shoulder).length, (wrist - elbow).length
	to = target - shoulder
	d = min(max(to.length, abs(upper - fore) + 1e-4), (upper + fore) * 0.9999)
	u = to.normalized()
	v = (pole - u * pole.dot(u)).normalized()
	cos = (upper * upper + d * d - fore * fore) / (2.0 * upper * d)
	bend = shoulder + (u * cos + v * math.sqrt(max(0.0, 1.0 - cos * cos))) * upper
	return (bend - shoulder).normalized(), (shoulder + u * d - bend).normalized()


def untwisted(stock: dict, share: float) -> list:
	"""The turns taking [share] of the shoulders' twist on the hips (the upper arms' heads' line against the thighs',
	seen from above) back out over spine_01 to spine_03, and the neck turned on by as much (the head as it looked)."""
	sh = stock["upperarm_l"].translation - stock["upperarm_r"].translation
	hp = stock["thigh_l"].translation - stock["thigh_r"].translation
	twist = math.degrees(math.atan2(math.sin(math.atan2(sh.y, sh.x) - math.atan2(hp.y, hp.x)), math.cos(math.atan2(sh.y, sh.x) - math.atan2(hp.y, hp.x))))
	back = -share * twist
	return [("spine_01", TURN, back / 3.0), ("spine_02", TURN, back / 3.0), ("spine_03", TURN, back / 3.0), ("neck_01", TURN, -back)]


def thigh_phase(rig, base: str, times: list) -> list:
	"""The right thigh's fore-aft swing over [base]'s frames as a sine at its own phase (its cycle's fundamental), 1
	where it is most forward, -1 most back; the left thigh's is its opposite."""
	cycle = len(times) - 1  # The last frame is the first again.
	angles = []
	for t in times[:cycle]:
		stock = rig.posed(base, t)
		d = stock["calf_r"].translation - stock["thigh_r"].translation
		angles.append(math.atan2(-d.y, -d.z))  # Forward (-Y) positive.
	c = sum(a * math.cos(2.0 * math.pi * i / cycle) for i, a in enumerate(angles))
	s = sum(a * math.sin(2.0 * math.pi * i / cycle) for i, a in enumerate(angles))
	at = math.atan2(s, c)  # The thigh most forward at this share of the cycle.
	return [math.cos(2.0 * math.pi * i / cycle - at) for i in range(len(times))]


def run_body(rig, clip: dict, base: str, times: list, heights: list) -> list:
	"""Each frame's turns and the hips' move forward for "body" (977; People_Jog_Short's, People_Sprint_Short's), the
	run as a body rather than legs and arms on a post: "lean" degrees of the pelvis pitched forward with the hips moved
	"ahead" m over the feet (the line from the planted ankle through the hips to the shoulders tipped as one, the
	feet kept where the base and the stance plan put them), the neck back by "neck"; the pelvis turned "yaw" degrees
	each way about the vertical with its own thigh (the right hip forward as the right thigh is), the spine taking it
	back so the shoulders keep their line; "unroll" that share of the shoulders' side-to-side roll (the stock's as
	leaned by "lean", about its mean) taken back over spine_01 to spine_03, the neck turning by exactly what that gave it so the head keeps
	its bearing and pitch (segment_poses); and the settle: the
	upper back pitched "settle" degrees further forward and the clavicles let down "shoulders" degrees as the hips
	sink to their lowest (mid-stance), "settle_lag" frames behind them, the neck taking the pitch back."""
	body = clip["body"]
	cycle = len(times) - 1
	right = thigh_phase(rig, base, times)
	low, high = min(heights), max(heights)
	middle = (low + high) * 0.5
	lag = body.get("settle_lag", 0)
	sink = [(middle - heights[(i - lag) % cycle]) / (high - low) * 2.0 if high > low else 0.0 for i in range(len(times))]
	rolls = []
	for t in times:
		# The roll "unroll" takes back is read off the pose leaned as this body leans it (TASK 100): the pack's
		# shoulders yawing on a trunk tipped 9 degrees roll more than the stock's upright one (15.3 degrees about
		# the mean against 11.6 when read off the stock), and the stock's roll alone left that unmet.
		stock = rig.pose(P(base, t, [("pelvis", LIFT, -body.get("lean", 0.0))])) if body.get("lean") else rig.posed(base, t)
		sh = stock["upperarm_l"].translation - stock["upperarm_r"].translation
		rolls.append(math.degrees(math.atan2(sh.z, math.hypot(sh.x, sh.y))))
	roll_mean = sum(rolls[:cycle]) / cycle
	# "even" (TASK 100): the stock trunk's pitch (the pelvis to the neck, forward of upright) once a stride taken out, its
	# first harmonic over the cycle, so the two steps give alike (the pack's jog dips on one step only: 4.8 degrees
	# against 3.0); its twice-a-stride part, the give at each landing, kept.
	even = [0.0] * len(times)
	if body.get("even"):
		pitches = []
		for t in times[:cycle]:
			stock = rig.posed(base, t)
			line = stock["neck_01"].translation - stock["pelvis"].translation
			pitches.append(math.degrees(math.atan2(-line.y, line.z)))
		c = sum(p * math.cos(2.0 * math.pi * k / cycle) for k, p in enumerate(pitches)) * 2.0 / cycle
		d = sum(p * math.sin(2.0 * math.pi * k / cycle) for k, p in enumerate(pitches)) * 2.0 / cycle
		even = [c * math.cos(2.0 * math.pi * k / cycle) + d * math.sin(2.0 * math.pi * k / cycle) for k in range(len(times))]
		print("EVEN %s: the stock trunk's once-a-stride pitch %.2f degrees each way, taken out" % (base, math.hypot(c, d)))
	out = []
	for i in range(len(times)):
		yaw = body.get("yaw", 0.0) * right[i]
		roll = body.get("unroll", 0.0) * (rolls[i] - roll_mean)
		pitch = body.get("settle", 0.0) * 0.5 * sink[i]
		drop = body.get("shoulders", 0.0) * 0.5 * sink[i]
		turns = [("pelvis", LIFT, -body.get("lean", 0.0)), ("pelvis", TURN, yaw)]
		for k in (1, 2, 3):
			turns.append(("spine_0%d" % k, TURN, -yaw / 3.0))
		spread = body.get("settle_spread", (0.0, 1.0, 0.0))  # The settle's share on spine_01..03 (the sprint's all on spine_02).
		turns += [("spine_0%d" % (k + 1), LIFT, (even[i] - pitch) * spread[k]) for k in range(3) if spread[k]]
		turns += [("neck_01", LIFT, body.get("neck", 0.0) + pitch), ("clavicle_l", TILT, drop), ("clavicle_r", TILT, -drop)]
		out.append((turns, [("spine_0%d" % k, TILT, roll / 3.0) for k in (1, 2, 3)] if roll else []))
	return out


def run_arms(rig, clip: dict, base: str, times: list) -> list:
	"""Each frame's arm for "arms" (People_Jog_Short's, People_Sprint_Short's), {side: the wrist from its shoulder}: the
	upper arm's swing fore and aft, opposite its own side's thigh (the thigh's fore-aft angle over the base's frames,
	scaled to -1..1), out from the body, the elbow bent; segment_poses reaches each wrist there from the hips."""
	spec = clip["arms"]
	length = {b.name: b.length for b in rig.bones}
	# The right thigh's swing as a sine at its own phase (its cycle's fundamental), the left's its opposite: the pack's
	# two thighs are not half a cycle apart and the swing is not symmetric (arms taken from each thigh read -0.81
	# against each other, from the right one half a cycle on -0.89).
	right = thigh_phase(rig, base, times)
	phase = {"r": right, "l": [-x for x in right]}
	ahead, up = Vector((0.0, -1.0, 0.0)), Vector((0.0, 0.0, 1.0))
	out = []
	for i in range(len(times)):
		frame = {}
		for side, sign in (("l", 1.0), ("r", -1.0)):
			swing = -phase[side][i]  # The thigh forward, the arm back.
			a = math.radians(spec["center"] + spec["swing"] * swing)
			bend = math.radians(spec["bend"] + spec["bend_swing"] * swing)
			o, inward = math.radians(spec["out"]), math.radians(spec["inward"])
			side_out = Vector((sign, 0.0, 0.0))
			upper = (ahead * math.sin(a) - up * math.cos(a)) * math.cos(o) + side_out * math.sin(o)
			fore = (ahead * math.sin(a + bend) - up * math.cos(a + bend)) * math.cos(inward) - side_out * math.sin(inward)
			frame[side] = upper * length["upperarm_" + side] + fore * length["lowerarm_" + side]
		out.append(frame)
	return out


## Which bones each part of "stride" scales.
GROUPS = {"legs": ("thigh", "calf", "foot", "ball"), "arms": ("clavicle", "upperarm", "lowerarm", "hand"),
	"body": ("pelvis", "spine")}


def narrowed(frames: list, stride: dict) -> list:
	"""A cycle's frames with its swing narrowed: each bone in a group of [stride]
	({"legs": 0.55, ...}) turned only that share of the way from its mean over the cycle;
	"bounce" the same for the pelvis's height."""
	names = list(frames[0])
	means = {}
	for name in names:
		total = Quaternion((0.0, 0.0, 0.0, 0.0))
		first = frames[0][name].to_quaternion()
		for basis in frames:
			q = basis[name].to_quaternion()
			total = total + (q if q.dot(first) >= 0.0 else -q)
		means[name] = total.normalized()
	heights = [basis["pelvis"].translation.z for basis in frames]
	mean_height = sum(heights) / len(heights)
	out = []
	for basis in frames:
		new = {}
		for name in names:
			share = 1.0
			for group, prefixes in GROUPS.items():
				if group in stride and name.startswith(prefixes):
					share = stride[group]
			loc, rot, scale = basis[name].decompose()
			if name == "pelvis" and "bounce" in stride:
				loc.z = mean_height + (loc.z - mean_height) * stride["bounce"]
			if rot.dot(means[name]) < 0.0:
				rot = -rot
			rot = means[name].slerp(rot, share)
			new[name] = Matrix.Translation(loc) @ rot.to_matrix().to_4x4() @ Matrix.Diagonal(scale.to_4d())
		out.append(new)
	return out


def reach(rig: Rig, action, bone: str) -> float:
	"""The moment (seconds) [bone] moves fastest forward (and down) relative to the pelvis in [action]: a blow
	lands as the hand is at its fastest (the goblin's Sword_Attack: 0.45 s, as
	Client3D.CLIP_HEAVY_CONTACT was measured)."""
	rig.arm.animation_data.action = action
	start, end = (int(f) for f in action.frame_range)
	places = []
	for f in range(start, end + 1):
		bpy.context.scene.frame_set(f)
		bpy.context.view_layer.update()
		pose = rig.arm.pose.bones
		places.append(pose[bone].head - pose["pelvis"].head)
	# Forward (-Y) and down count, as a blow moves; a draw-back does not.
	speeds = [max(0.0, -(places[i + 1] - places[i - 1]).y) + max(0.0, -(places[i + 1] - places[i - 1]).z) * 0.5
		for i in range(1, len(places) - 1)]
	return (speeds.index(max(speeds)) + 1) / FPS if speeds else 0.0


Rig.contact = reach


def main() -> None:
	a = args()
	if len(a) < 2:
		raise SystemExit("usage: -- <UAL1.glb> <out.glb> [<clip> ...]")
	source, out = (os.path.abspath(p) for p in a[:2])
	contacts = "--contacts" in a
	wanted = [n for n in a[2:] if n != "--contacts"] or list(CLIPS)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	bpy.context.scene.render.fps = FPS
	bpy.ops.import_scene.gltf(filepath=source)
	arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
	rig = Rig(arm)
	if contacts:
		# The pack's own strikes, measured as ours are.
		for name, bone in STRIKES.items():
			if name not in CLIPS:
				action = action_named(name)
				print("contact %-22s %.2f s of %.2f s" % (name, reach(rig, action, bone), (action.frame_range[1] - action.frame_range[0]) / FPS))
	made = [rig.author(name, CLIPS[name]) for name in wanted]
	# Only the new clips go out (the pack's are taken from the pack).
	for action in list(bpy.data.actions):
		if action not in made:
			bpy.data.actions.remove(action)
	for obj in list(bpy.data.objects):
		if obj.type == "MESH" and obj.name.startswith("Icosphere"):
			bpy.data.objects.remove(obj)
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_yup=True,
		export_skins=True, export_animations=True, export_animation_mode="ACTIONS", export_extras=True)
	print("wrote %s: %s" % (out, ", ".join(a.name for a in made)))


if __name__ == "__main__":
	main()
