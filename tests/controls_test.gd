extends Node
## WASD and the orders behind the hand, against the real room in main.tscn:
## the key-to-direction mapping at every camera yaw (checked against a real
## Camera3D), a click's free route, the swing and the strikes. Run it with tests/run.ps1 or
## tests/run.sh. Prints PASS/FAIL per assertion and quits with exit code 1
## if any assertion failed, 0 otherwise.

const KEYS := {
	"w": Vector2(0, 1), "s": Vector2(0, -1), "a": Vector2(-1, 0), "d": Vector2(1, 0),
	"wd": Vector2(1, 1), "wa": Vector2(-1, 1), "sd": Vector2(1, -1), "sa": Vector2(-1, -1),
}

var _failures := 0
var _main: Node
var _swings: Array[Vector2i] = []


func _ready() -> void:
	World.set_process(false)
	# The grid's steps: free walk is the default (decision 693).
	Net.port = preload("res://tests/test_ports.gd").of(17788)  # Not 7777: the editor may be hosting there.
	Client3D.feel_path = ""  # 673 step 2: the defaults, whatever the tuned file holds.
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	World.entity_swung.connect(func(_entity: GridEntity, direction: Vector2i) -> void: _swings.append(direction))

	_test_wasd_mapping()
	_test_swing()
	_test_scheme_default()
	_test_screen_lean()
	_test_drag_and_freeze()
	_test_diamonds()
	_test_overhead_keys()
	_test_wheel_zoom()
	_test_pitch_peek()
	_test_middle_drag_axis()
	_test_schemes_are_inert_outside()
	_test_click_uses_the_frame_pick()
	_test_held_through_card()
	_test_bow_click_walks()
	await _test_lob_tap_through_main()
	await _test_lob_tap_ring()
	_test_bow_tap_at_a_foe()
	await _test_bow_tap_real_events()
	_test_friend_click()
	_test_peaceable_click()
	_test_bubble_click_goes_through()
	_test_stand_and_signature()
	_test_cursor_bandage()
	_test_telegraph_message()
	_test_item_keys()
	_test_free_click()
	_test_free_onto_centre()
	_test_free_press_once()
	_test_guide_route()
	_test_free_pull()
	_test_free_chase()
	_test_free_chase_hold()
	_test_free_route_own_companion()
	_test_free_pull_round_a_wall()
	_test_free_pull_beside_a_talker()
	_test_free_pull_keeps_off_a_link()
	_test_route_dropped_on_travel()
	_test_link_corner_kept()
	_test_head_judged_after_a_knock()
	_test_free_route_held()
	_test_free_route_passage()
	_test_free_head_on_pulled()
	_test_free_no_headway()
	_test_free_beside_again()
	_test_press_after_long_frame()  # Last: its walk steps World (a later row's respawn falls on a step count).
	_test_free_chase_thrown()  # After it: its throws step World some 250 ticks (an earlier row's downed companion is brought back in them).
	_test_free_chase_wind_up()  # Last too, for the same reason.
	_test_free_chase_bent()  # Last too.
	_test_free_chase_told()  # Last too.
	_test_free_hitch_arrival()  # Last too: its 75 walks step World (the chase rows' imp came on to him in them).

	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_wasd_mapping() -> void:
	print("\n== WASD is screen-relative at every 45 degree yaw ==")
	_check(Main.wasd_direction(KEYS["w"], 0.0) == Vector2i(-1, -1), "yaw 0: W is (-1, -1), up the 2D diamond")
	_check(Iso.project(Vector2(-1, -1)).x == 0.0 and Iso.project(Vector2(-1, -1)).y < 0.0,
			"and (-1, -1) is straight up in the 2D view")
	# A camera rigged as Client3D rigs its own, in a viewport of its own.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = Client3D.CAMERA_SIZE
	viewport.add_child(camera)
	var rig := Client3D.new()
	var all_ok := true
	for step in 8:
		var yaw := step * 45.0
		rig.yaw = yaw
		camera.position = rig._camera_offset()
		camera.look_at(Vector3.ZERO, Vector3.UP)
		var seen: Dictionary[Vector2i, bool] = {}
		for name: String in KEYS:
			var keys: Vector2 = KEYS[name]
			var got := Main.wasd_direction(keys, yaw)
			seen[got] = true
			# The grid direction that looks most like those keys on screen
			# (screen y grows downward, W is up).
			var wanted := Vector2(keys.x, -keys.y).normalized()
			var best := Vector2i.ZERO
			var best_dot := -INF
			for direction in World.DIRECTIONS:
				var on_screen := camera.unproject_position(Vector3(direction.x, 0, direction.y)) \
						- camera.unproject_position(Vector3.ZERO)
				var dot := on_screen.normalized().dot(wanted)
				if dot > best_dot:
					best = direction
					best_dot = dot
			if got != best:
				all_ok = false
				_check(false, "yaw %d, %s: %s, but %s points that way on screen" % [yaw, name, got, best])
		if seen.size() != 8:
			all_ok = false
			_check(false, "yaw %d: the eight key sets give %d directions" % [yaw, seen.size()])
	_check(all_ok, "eight key sets x eight yaws: each key set walks the way it points on screen, all eight distinct")
	_check(Main.wasd_direction(Vector2.ZERO, 45.0) == Vector2i.ZERO, "no keys: no direction")
	rig.free()
	viewport.queue_free()


func _test_swing() -> void:
	print("\n== a swing at air: facing, cooldown, and the lunge, with nothing hit ==")
	var player := _place_player(Vector2i(11, 3))
	_wait_free(player)
	_swings.clear()
	World.order_swing(player, Vector2i(-1, 0))
	World.step()
	_check(_swings.size() == 1 and _swings[0] == Vector2i(-1, 0), "swung west (%s)" % [_swings])
	_check(player.facing == Vector2i(-1, 0) and player.next_attack_tick > World.tick, "faces west, attack cooling down")
	World.order_swing(player, Vector2i(1, 0))
	World.step()
	_check(_swings.size() == 1, "a second swing waits for the cooldown")


func _test_scheme_default() -> void:
	print("\n== click is the default scheme ==")
	_check(Net.controls_from("") == "click" and Net.controls_from("mouse") == "click", "nothing, or anything else: click")
	_check(Net.controls_from("wasd") == "wasd" and Net.controls_from(" WASD ") == "wasd", "wasd: WASD")


func _test_screen_lean() -> void:
	print("\n== the WASD lean comes from the cursor's place on the screen ==")
	var size := Vector2(1920, 1080)
	_check(Main.screen_lean(size * 0.5, size) == Vector2.ZERO, "the middle: no lean")
	_check(Main.screen_lean(size * 0.5 + Vector2(0.14 * 960, 0), size) == Vector2.ZERO,
			"inside the dead zone (14% of half the width out): no lean")
	var edge := Main.screen_lean(Vector2(1920, 540), size)
	_check(edge.is_equal_approx(Vector2(1, 0)), "the right edge: a full lean right (%s)" % edge)
	var corner := Main.screen_lean(Vector2(0, 0), size)
	_check(is_equal_approx(corner.length(), 1.0), "a corner: no more than a full lean (%s)" % corner)
	var right := Main.lean_to_ground(Vector2(1, 0), 0.0)
	_check(Iso.project(right).x > 0.0 and is_zero_approx(Iso.project(right).y),
			"yaw 0: a lean right is right on the 2D screen (%s)" % right)
	var down := Main.lean_to_ground(Vector2(0, 1), 90.0)
	_check(down.is_equal_approx(Main.lean_to_ground(Vector2(0, 1), 0.0).rotated(-PI * 0.5)),
			"and it turns with the yaw (%s)" % down)


func _test_drag_and_freeze() -> void:
	print("\n== WASD: a middle drag turns freely and stays where it is let go (671 amended), never under a held key ==")
	var saved: String = Net.controls
	Net.controls = "wasd"
	var rig := _rig()
	_check(is_equal_approx(rig.yaw, 0.0), "it starts on the saved diamond (%s)" % rig.yaw)
	rig.begin_drag()
	rig.drag(20.0)
	_check(is_equal_approx(rig.yaw, 20.0), "the drag turns it at once (%s)" % rig.yaw)
	rig.end_drag()
	_ease(rig)
	_check(is_equal_approx(rig.yaw, 20.0) and is_equal_approx(Net.camera_yaw, 20.0),
			"let go 20 round: it stays at 20, no snap, and is saved (%s)" % rig.yaw)
	rig.begin_drag()
	rig.drag(5.0)
	rig.end_drag()
	_ease(rig)
	_check(is_equal_approx(rig.yaw, 25.0), "a small drag of 5 stays too (%s)" % rig.yaw)
	rig.begin_drag()
	rig.drag(-100.0)
	rig.end_drag()
	_ease(rig)
	_check(is_equal_approx(rig.yaw, -75.0), "100 the other way, past 0: at -75 (%s)" % rig.yaw)
	rig.begin_drag()
	rig.drag(300.0)
	rig.end_drag()
	_ease(rig)
	_check(is_equal_approx(rig.yaw, 225.0) and is_equal_approx(Net.camera_yaw, 225.0),
			"300 round: at 225, saved (%s)" % rig.yaw)
	var start := rig.yaw
	rig.set_frozen(true)
	rig.begin_drag()
	rig.drag(100.0)
	_ease(rig)
	_check(is_equal_approx(rig.yaw, start), "a key held: the drag does not turn it (%s)" % rig.yaw)
	rig.end_drag()
	_ease(rig)
	_check(is_equal_approx(rig.yaw, start), "nor does letting the button go (%s)" % rig.yaw)
	rig.set_frozen(false)
	_ease(rig)
	_check(is_equal_approx(rig.yaw, start + 100.0), "the keys let go: it goes to where the drag was let go (%s)" % rig.yaw)
	start = rig.yaw
	rig.begin_drag()
	rig.set_frozen(true)
	rig.drag(40.0)
	rig.set_frozen(false)
	_ease(rig)
	_check(is_equal_approx(rig.yaw, start + 40.0), "a drag held through a run applies when the keys are let go (%s)" % rig.yaw)
	rig.end_drag()
	_ease(rig)
	_check(is_equal_approx(rig.yaw, start + 40.0), "and stays there (%s)" % rig.yaw)
	rig.set_frozen(true)
	rig._settle_on(rig._yaw_step + 90.0)
	var held := rig.yaw
	_ease(rig)
	_check(is_equal_approx(rig.yaw, held), "frozen, nothing turns it, not even an ease under way (%s)" % rig.yaw)
	rig.set_frozen(false)
	_ease(rig)
	Net.controls = saved
	_free_rig(rig)


func _test_diamonds() -> void:
	print("\n== click: A/D turn freely, all the way round, and lock on the next of the eight views (671) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var rig := _rig()
	_check(is_equal_approx(rig.yaw, 0.0), "it starts on the saved diamond (%s)" % rig.yaw)
	for i in 6:
		rig.turn(1.0, 0.01)
	_check(is_equal_approx(rig.yaw, 10.8), "D held 60 ms: 10.8 degrees at 180 a second (%s)" % rig.yaw)
	var held := rig.yaw
	rig.end_turn()
	_check(is_equal_approx(rig._ease_to, 45.0), "let go 10.8 round: on to the next view, square-on at 45 (%s)" % rig._ease_to)
	rig._ease_yaw(0.01)
	_check(absf(rig.yaw - held - 1.8) < 0.1,
			"the first frame after letting go still moves at the turning speed (%.2f degrees in 10 ms)" % (rig.yaw - held))
	var last := rig.yaw
	var steady := true
	for i in 200:
		rig._ease_yaw(0.01)
		if rig.yaw < last - 0.0001:
			steady = false
		last = rig.yaw
	_check(steady and is_equal_approx(rig.yaw, 45.0), "and slows onto it without stopping first (%s)" % rig.yaw)
	_check(is_equal_approx(Net.camera_yaw, 45.0), "saved as that view (%s)" % Net.camera_yaw)
	for i in 250:
		rig.turn(1.0, 0.01)
	_check(is_equal_approx(rig.yaw, 495.0), "D held 2.5 s: 450 degrees round, no limit (%s)" % rig.yaw)
	rig.end_turn()
	_ease(rig)
	_check(is_equal_approx(rig.yaw, 495.0) and is_equal_approx(Net.camera_yaw, 135.0),
			"let go on a view: it stays, saved as %s" % Net.camera_yaw)
	for i in 5:
		rig.turn(-1.0, 0.01)
	rig.end_turn()
	_check(is_equal_approx(rig._ease_to, 495.0), "A held 50 ms (9 degrees, under 10): back where it set off")
	var furthest := rig.yaw
	for i in 100:
		rig._ease_yaw(0.01)
		furthest = minf(furthest, rig.yaw)
	_check(furthest < 486.0 and is_equal_approx(rig.yaw, 495.0),
			"running on a little the way it went, then back (%.1f at most, ends %s)" % [furthest - 495.0, rig.yaw])
	for i in 30:
		rig.turn(-1.0, 0.01)
	rig.end_turn()
	_ease(rig)
	_check(is_equal_approx(rig.yaw, 405.0), "A held 300 ms (54 degrees, to 441): on to the next view that way (%s)" % rig.yaw)
	_check(is_equal_approx(Client3D.settle_target(0.0, 5.0, 1.0), 0.0) and is_equal_approx(Client3D.settle_target(0.0, 12.0, 1.0), 45.0)
			and is_equal_approx(Client3D.settle_target(0.0, 95.0, 1.0), 135.0) and is_equal_approx(Client3D.settle_target(90.0, 95.0, 1.0), 90.0) and is_equal_approx(Client3D.settle_target(0.0, -12.0, -1.0), -45.0)
			and is_equal_approx(Client3D.settle_target(0.0, 180.0, 1.0), 180.0),
			"settle: under 10 back, else the next view ahead (0 to 95 goes on to 135; 90 to 95 is back), or the one it is on")
	_check(is_equal_approx(Net.saved_yaw("180", -1.0), 180.0) and is_equal_approx(Net.saved_yaw("-90", -1.0), 270.0)
			and is_equal_approx(Net.saved_yaw("45", -1.0), 45.0) and is_equal_approx(Net.saved_yaw("100", -1.0), 100.0) and is_equal_approx(Net.saved_yaw("", 90.0), 90.0),
			"a saved yaw loads as it is (0..360), one between the views too (671 amended); none keeps what it had")
	Net.controls = saved
	_free_rig(rig)


func _test_wheel_zoom() -> void:
	print("\n== the mouse wheel zooms on the player in small eased steps, 0.5x (the low camera 0.8x) to 1.1x, saved; a middle click does nothing ==")
	var saved: String = Net.controls
	var rig := _rig()
	_check(is_equal_approx(rig.zoom, 1.0) and is_equal_approx(rig._camera.size, Client3D.CAMERA_SIZE), "it starts at 1x")
	for scheme: String in ["click", "wasd"]:
		Net.controls = scheme
		rig.zoom = 1.0
		rig._zoom_to = 1.0
		_main._unhandled_input(_wheel(MOUSE_BUTTON_WHEEL_UP))
		_check(is_equal_approx(rig._zoom_to, 1.0 / Client3D.ZOOM_STEP), "%s: a notch up, in by %.1fx (%.3f)" % [scheme, Client3D.ZOOM_STEP, rig._zoom_to])
	rig._ease_zoom(1.0 / 60.0)
	_check(rig.zoom < 1.0 and rig.zoom > rig._zoom_to, "eased, not at once (%.3f a frame in)" % rig.zoom)
	for i in 30:
		rig._ease_zoom(1.0 / 60.0)
	_check(is_equal_approx(rig.zoom, rig._zoom_to) and is_equal_approx(rig._camera.size, Client3D.CAMERA_SIZE * rig.zoom),
			"there within half a second (size %.2f)" % rig._camera.size)
	for i in 10:
		rig.zoom_by(1)
	_check(is_equal_approx(rig._zoom_to, Client3D.ZOOM_MIN) and is_equal_approx(Client3D.ZOOM_MIN, 0.5), "in no nearer than %sx" % rig._zoom_to)
	for i in 20:
		rig.zoom_by(-1)
	_check(is_equal_approx(rig._zoom_to, Client3D.ZOOM_MAX) and is_equal_approx(Net.camera_zoom, Client3D.ZOOM_MAX),
			"out no further than %sx, and saved" % rig._zoom_to)
	for i in 60:
		rig._ease_zoom(1.0 / 60.0)
	var target := rig._camera_target
	_check(rig._camera_target == target and rig._camera.position.is_equal_approx(rig._camera_target + rig._camera_offset()),
			"zooming leaves the camera on the player")
	var yaw := rig.yaw
	var pitch := rig.pitch
	_main._begin_middle_drag(Vector2(500, 500))
	_main._end_middle_drag()
	for i in 60:
		rig._ease_zoom(1.0 / 60.0)
	_check(is_equal_approx(rig.zoom, Client3D.ZOOM_MAX) and is_equal_approx(Net.camera_zoom, Client3D.ZOOM_MAX) and is_equal_approx(rig.yaw, yaw)
			and is_equal_approx(rig.pitch, pitch), "%s: a middle click leaves the zoom (and all else) as it was" % Net.controls)
	_check(is_equal_approx(Net.saved_zoom("1.05", -1.0), 1.05) and is_equal_approx(Net.saved_zoom("2", -1.0), Client3D.ZOOM_MAX)
			and is_equal_approx(Net.saved_zoom("0.6", -1.0), 0.6) and is_equal_approx(Net.saved_zoom("0.3", -1.0), Client3D.LOW_ZOOM_MIN) and is_equal_approx(Net.saved_zoom("0.45", -1.0), 0.45) and is_equal_approx(Net.saved_zoom("", 1.0), 1.0),
			"a saved zoom loads held to the low camera's nearest (0.4)..1.1; none keeps 1x")
	Net.camera_zoom = 1.25
	var again := _rig()
	_free_rig(again)
	Net.camera_zoom = 1.05
	var reload: Client3D = preload("res://client3d/client3d.tscn").instantiate()
	_main.add_child(reload)
	reload.setup(_main._terrain)
	_check(is_equal_approx(reload.zoom, 1.05) and is_equal_approx(reload._camera.size, Client3D.CAMERA_SIZE * 1.05),
			"a saved zoom is where a new view starts (%s)" % reload.zoom)
	reload.queue_free()
	Net.camera_zoom = 1.0
	Net.controls = saved
	_free_rig(rig)


func _wheel(button: MouseButton) -> InputEventMouseButton:
	var wheel := InputEventMouseButton.new()
	wheel.button_index = button
	wheel.pressed = true
	return wheel


func _test_overhead_keys() -> void:
	print("\n== click: W eases overhead and stays, S back to normal (671) ==")
	var rig := _rig()
	var yaw := rig.yaw
	var was: bool = Net.camera_overhead
	_check(is_equal_approx(rig.pitch, Client3D.CAMERA_PITCH) and not rig.overhead, "it starts at 50, not overhead (%s)" % rig.pitch)
	rig.set_overhead(true)
	rig._ease_tilt(Client3D.PITCH_EASE_SECONDS * 0.1)
	var early := rig.pitch - Client3D.CAMERA_PITCH
	rig._ease_tilt(Client3D.PITCH_EASE_SECONDS * 0.4)
	var half := rig.pitch
	_check(early > 0.0 and early < (Client3D.OVERHEAD_PITCH - Client3D.CAMERA_PITCH) * 0.1 and is_equal_approx(half, (Client3D.CAMERA_PITCH + Client3D.OVERHEAD_PITCH) * 0.5),
			"W: easing up, gently at first (%.2f in a tenth), half way at half the time (%.1f)" % [early, half])
	rig._ease_tilt(Client3D.PITCH_EASE_SECONDS * 0.5)
	_check(is_equal_approx(rig.pitch, Client3D.OVERHEAD_PITCH) and rig.overhead and Net.camera_overhead,
			"overhead at %s after %d ms, saved" % [rig.pitch, roundi(Client3D.PITCH_EASE_SECONDS * 1000.0)])
	for i in 20:
		rig._ease_tilt(0.05)
	_check(is_equal_approx(rig.pitch, Client3D.OVERHEAD_PITCH), "and it stays there with no key held (%s)" % rig.pitch)
	_check(is_equal_approx(rig._camera.size, Client3D.CAMERA_SIZE), "the size never changes (%s)" % rig._camera.size)
	rig.set_overhead(false)
	rig._ease_tilt(Client3D.PITCH_EASE_SECONDS * 0.5)
	var going := rig.pitch
	rig.set_overhead(true)
	_check(is_equal_approx(rig.pitch, going), "S, then W half way back: it turns round from where it is, no snap (%.1f)" % rig.pitch)
	rig._ease_tilt(Client3D.PITCH_EASE_SECONDS)
	_check(is_equal_approx(rig.pitch, Client3D.OVERHEAD_PITCH), "and goes on up (%s)" % rig.pitch)
	rig.set_overhead(false)
	rig._ease_tilt(Client3D.PITCH_EASE_SECONDS)
	_check(is_equal_approx(rig.pitch, Client3D.CAMERA_PITCH) and not rig.overhead and not Net.camera_overhead, "S: back at 50 to stay, saved (%s)" % rig.pitch)
	rig.set_overhead(false)
	_check(rig._tilt_t >= 1.0, "S at rest: nothing to ease")
	_check(is_equal_approx(rig.yaw, yaw), "the yaw never moved (%s)" % rig.yaw)
	Net.camera_overhead = was
	_free_rig(rig)


func _test_pitch_peek() -> void:
	print("\n== a vertical middle drag tilts toward the other pitch: springs back, or past a third commits (671) ==")
	var rig := _rig()
	_ease(rig)
	var yaw := rig.yaw
	var saved := Net.camera_yaw
	rig._update_fade(true)
	var fade_before := rig._fade_key
	_check(is_equal_approx(rig.pitch, Client3D.CAMERA_PITCH) and is_equal_approx(rig._camera.size, Client3D.CAMERA_SIZE),
			"at rest: pitch %s, size %s" % [rig.pitch, rig._camera.size])
	rig.begin_pitch_peek()
	rig.pitch_peek(-Client3D.PEEK_DRAG_PX * 0.5)
	_check(is_equal_approx(rig.pitch, (Client3D.CAMERA_PITCH + Client3D.OVERHEAD_PITCH) * 0.5),
			"half the drag: half way up, eased in and out (%s)" % rig.pitch)
	var quarter := rig.pitch
	rig.pitch_peek(-Client3D.PEEK_DRAG_PX * 0.25)
	_check(rig.pitch < quarter and rig.pitch - Client3D.CAMERA_PITCH < (quarter - Client3D.CAMERA_PITCH) * 0.5,
			"a quarter of it: less than half that, the ease starts gently (%s)" % rig.pitch)
	rig.pitch_peek(Client3D.PEEK_DRAG_PX * 0.5)
	_check(is_equal_approx(rig.pitch, Client3D.CAMERA_PITCH), "down the screen from the normal pitch: no tilt (%s)" % rig.pitch)
	rig.pitch_peek(-Client3D.PEEK_DRAG_PX * 2.0)
	_check(is_equal_approx(rig.pitch, Client3D.OVERHEAD_PITCH)
			and is_equal_approx(rig._camera.size, Client3D.CAMERA_SIZE * Client3D.PEEK_PULL_BACK),
			"past the full drag up: overhead at %s and pulled back to %s" % [rig.pitch, rig._camera.size])
	rig.pitch_peek(-Client3D.PEEK_DRAG_PX * Client3D.PEEK_COMMIT * 0.9)
	_check(is_equal_approx(rig.yaw, yaw), "the yaw never moves (%s)" % rig.yaw)
	rig._update_fade()
	_check(rig._fade_key != fade_before, "at the full tilt, what fades is worked out again for that view")
	rig.end_pitch_peek()
	rig._ease_peek(Client3D.PEEK_RETURN_SECONDS * 0.5)
	_check(rig.pitch > Client3D.CAMERA_PITCH and rig.pitch < Client3D.OVERHEAD_PITCH and not rig.overhead,
			"let go under a third of the drag: springing back (%s)" % rig.pitch)
	rig._ease_peek(Client3D.PEEK_RETURN_SECONDS * 0.5)
	_check(is_equal_approx(rig.pitch, Client3D.CAMERA_PITCH) and is_equal_approx(rig._camera.size, Client3D.CAMERA_SIZE),
			"back at rest after %d ms (pitch %s, size %s)" % [roundi(Client3D.PEEK_RETURN_SECONDS * 1000.0), rig.pitch, rig._camera.size])
	_check(is_equal_approx(rig.yaw, yaw) and is_equal_approx(Net.camera_yaw, saved), "yaw and saved yaw as they were")
	var was: bool = Net.camera_overhead
	rig.begin_pitch_peek()
	rig.pitch_peek(-Client3D.PEEK_DRAG_PX * 0.5)
	var at_let_go := rig.pitch
	rig.end_pitch_peek()
	_check(rig.overhead and Net.camera_overhead and is_equal_approx(rig.pitch, at_let_go), "let go past a third: overhead to stay, saved, from where it was (%.1f)" % rig.pitch)
	for i in 10:
		rig._ease_peek(0.05)
		rig._ease_tilt(0.05)
	_check(is_equal_approx(rig.pitch, Client3D.OVERHEAD_PITCH) and is_equal_approx(rig._camera.size, Client3D.CAMERA_SIZE),
			"on up to %s, the pull back gone (size %s)" % [rig.pitch, rig._camera.size])
	rig.begin_pitch_peek()
	rig.pitch_peek(-Client3D.PEEK_DRAG_PX)
	_check(is_equal_approx(rig.pitch, Client3D.OVERHEAD_PITCH), "overhead, up the screen: no tilt (%s)" % rig.pitch)
	rig.pitch_peek(Client3D.PEEK_DRAG_PX * 0.5)
	_check(is_equal_approx(rig.pitch, (Client3D.CAMERA_PITCH + Client3D.OVERHEAD_PITCH) * 0.5), "down the screen: half way back toward 50 (%s)" % rig.pitch)
	rig.end_pitch_peek()
	for i in 10:
		rig._ease_peek(0.05)
		rig._ease_tilt(0.05)
	_check(is_equal_approx(rig.pitch, Client3D.CAMERA_PITCH) and not rig.overhead and not Net.camera_overhead, "let go: back to the normal pitch to stay (%s)" % rig.pitch)
	Net.camera_overhead = was
	_free_rig(rig)


func _test_middle_drag_axis() -> void:
	print("\n== a middle drag is a turn or a tilt by the axis it moves on first ==")
	var rig := _rig()
	_ease(rig)
	var saved: String = Net.controls
	Net.controls = "wasd"
	var yaw := rig.yaw
	_main._begin_middle_drag(Vector2(500, 500))
	_main._middle_drag(Vector2(3, 2))
	_check(not rig._dragging and not rig._peeking, "wasd: under %d px it is not yet either" % Main.DRAG_AXIS_PX)
	_main._middle_drag(Vector2(40, 10))
	_check(rig._dragging and is_equal_approx(rig.yaw, yaw + 40.0 * Main.DRAG_DEGREES_PER_PX), "sideways first: a turn (%s)" % rig.yaw)
	_main._middle_drag(Vector2(40, 300))
	_check(is_equal_approx(rig.pitch, Client3D.CAMERA_PITCH), "and it stays a turn: moving up and down then does not tilt")
	_main._end_middle_drag()
	_ease(rig)
	yaw = rig.yaw
	_main._begin_middle_drag(Vector2(500, 500))
	_main._middle_drag(Vector2(2, -20))
	_check(rig._peeking and not rig._dragging and rig.pitch > Client3D.CAMERA_PITCH, "up and down first: a tilt (%s)" % rig.pitch)
	_main._middle_drag(Vector2(300, -20))
	_check(is_equal_approx(rig.yaw, yaw), "and it stays a tilt: moving sideways then does not turn (%s)" % rig.yaw)
	_main._end_middle_drag()
	for i in 10:
		rig._ease_peek(0.05)
	Net.controls = "click"
	yaw = rig.yaw
	_main._begin_middle_drag(Vector2(500, 500))
	_main._middle_drag(Vector2(60, 5))
	_check(rig._dragging and is_equal_approx(rig.yaw, yaw + 60.0 * Main.DRAG_DEGREES_PER_PX) and rig.pan == Vector3.ZERO,
			"click (671 amended): a sideways middle drag turns too, no pan (%s)" % rig.yaw)
	_main._end_middle_drag()
	_ease(rig)
	_check(is_equal_approx(rig.yaw, yaw + 60.0 * Main.DRAG_DEGREES_PER_PX), "and stays where it is let go (%s)" % rig.yaw)
	rig._settle_on(yaw)
	_ease(rig)
	print("\n== Ctrl with a middle drag pans, the ground under the cursor kept under it, and springs back when let go ==")
	rig._sync_puppets()
	rig._follow(0.0)
	var ground := rig._camera_target
	var at := rig._camera.unproject_position(rig.to_global(ground))
	_main._begin_middle_drag(Vector2(500, 500), true)
	_main._middle_drag(Vector2(3, 2))
	_check(rig.pan == Vector3.ZERO, "under %d px it is not yet a pan" % Main.DRAG_AXIS_PX)
	_main._middle_drag(Vector2(120, 0))
	rig._follow(0.0)
	var moved := rig._camera.unproject_position(rig.to_global(ground)) - at
	_check(moved.distance_to(Vector2(120, 0)) < 1.0, "sideways: the ground goes with the cursor (%s)" % moved)
	_check(is_equal_approx(rig.yaw, yaw) and not rig._dragging, "and it does not turn (%s)" % rig.yaw)
	_main._middle_drag(Vector2(120, -90))
	rig._follow(0.0)
	moved = rig._camera.unproject_position(rig.to_global(ground)) - at
	_check(moved.distance_to(Vector2(120, -90)) < 1.0, "up and down too, through the tilt (%s)" % moved)
	_check(is_equal_approx(rig.pitch, Client3D.CAMERA_PITCH) and not rig._peeking, "and it does not tilt (%s)" % rig.pitch)
	var panned := rig.pan
	_main._end_middle_drag()
	rig._ease_pan(1.0 / 60.0)
	_check(rig.pan != Vector3.ZERO and rig.pan.length() < panned.length(), "let go, it springs back, eased, not at once (%s)" % rig.pan)
	for i in 60:
		rig._ease_pan(1.0 / 60.0)
	rig._follow(0.0)
	_check(rig.pan == Vector3.ZERO and rig._camera_target.is_equal_approx(_player_puppet(rig)), "on the player again within a second")
	_main._begin_middle_drag(Vector2(500, 500), true)
	_main._middle_drag(Vector2(100000, 0))
	_check(rig.pan.length() <= Client3D.PAN_MAX + 0.001, "never more than %d tiles off (%.2f)" % [Client3D.PAN_MAX, rig.pan.length()])
	_main._end_middle_drag()
	for i in 3:
		rig._ease_pan(1.0 / 60.0)
	var easing := rig.pan
	_main._begin_middle_drag(Vector2(500, 500), true)
	_main._middle_drag(Vector2(0, 30))
	rig._ease_pan(1.0 / 60.0)
	_check(easing != Vector3.ZERO and rig.pan.distance_to(easing) < 2.0 and not rig._pan_home,
			"caught on its way back, a new drag holds it from there")
	_main._end_middle_drag()
	for i in 90:
		rig._ease_pan(1.0 / 60.0)
	var before := rig.pitch
	var zoom_to := rig._zoom_to
	_main._begin_middle_drag(Vector2(500, 500), true)
	_main._middle_drag(Vector2(2, 1))
	_main._end_middle_drag()
	_check(is_equal_approx(rig.pitch, before) and rig._tilt_t >= 1.0 and is_equal_approx(rig._zoom_to, zoom_to) and rig.pan == Vector3.ZERO,
			"a middle click does nothing: no tilt, no zoom, no pan")
	Net.controls = saved
	_free_rig(rig)


func _test_schemes_are_inert_outside() -> void:
	print("\n== keys and buttons outside the active scheme do nothing ==")
	var rig := _rig()
	var saved: String = Net.controls
	var step := rig._yaw_step
	Net.controls = "wasd"
	_main._unhandled_input(_key(KEY_Q))
	_check(is_equal_approx(rig._yaw_step, step), "wasd: Q does nothing")
	Net.controls = "click"
	_main._unhandled_input(_key(KEY_Q))
	_main._unhandled_input(_key(KEY_E))
	_check(is_equal_approx(rig._yaw_step, step), "click: a Q or E press steps nothing round")
	_main._unhandled_input(_middle(true))
	_check(not rig._peeking and not rig._dragging, "click: the middle button neither peeks nor turns")
	_main._unhandled_input(_middle(false))
	Net.test_walk = [{"keys": "wqed", "seconds": 5.0}] as Array[Dictionary]
	_main._walk_index = -1
	var pitch := rig.pitch
	var yaw := rig.yaw
	var size := rig._camera.size
	var overhead_was: bool = Net.camera_overhead
	_main._drive_camera_keys(0.1)
	rig._ease_tilt(0.1)
	_check(rig.overhead and rig.pitch > pitch and rig.yaw > yaw and is_equal_approx(rig._camera.size, size),
			"click: W puts the view overhead (671) and D turns the camera; Q and E do nothing")
	rig.set_overhead(false)
	rig._ease_tilt(1.0)
	Net.camera_overhead = overhead_was
	Net.controls = "wasd"
	pitch = rig.pitch
	yaw = rig.yaw
	_main._drive_camera_keys(0.1)
	_check(is_equal_approx(rig.pitch, pitch) and is_equal_approx(rig.yaw, yaw), "wasd: they leave the camera alone")
	Net.test_walk = [] as Array[Dictionary]
	Net.controls = "click"
	_main._drive_camera_keys(0.1)
	Net.controls = "wasd"
	_main._unhandled_input(_middle(true))
	_main._middle_drag(Vector2(20, 0))
	_check(rig._dragging, "wasd: a sideways middle drag turns")
	_main._unhandled_input(_middle(false))
	Net.controls = "click"
	var player := _place_player(Vector2i(11, 3))
	Net.test_walk = [{"keys": "s", "seconds": 5.0}] as Array[Dictionary]
	_main._walk_index = -1
	var own: RefCounted = _main._free_own(player)
	_check(_main._free_intent(player, own) == Vector2.ZERO, "click: a movement key held walks nowhere")
	Net.controls = "wasd"
	_check(_main._free_intent(player, own).length() > 0.99, "wasd: it walks")
	Net.test_walk = [] as Array[Dictionary]
	Net.controls = saved
	_free_rig(rig)


## 947 (Jeff 11-15, the Mughouse): W held out of the tavern the whole way through the
## arrival card walks nothing, under it or after it, till it is let go; a fresh press walks.
func _test_held_through_card() -> void:
	print("
== 947: a key held through the arrival card walks nothing till let go; a fresh press walks ==")
	var saved: String = Net.controls
	var rig := _rig()
	Net.controls = "wasd"
	var player := _place_player(Vector2i(11, 3))
	var own: RefCounted = _main._free_own(player)
	_main.test_keys_held = "w"
	rig.building_room = true
	_check(_main._free_intent(player, own) == Vector2.ZERO, "under the card, W held: he stands")
	rig.building_room = false
	_check(_main._free_intent(player, own) == Vector2.ZERO, "the card lifted, W still held from before it: he stands")
	_check(_main._free_intent(player, own) == Vector2.ZERO, "and the frame after")
	_main.test_keys_held = ""
	_check(_main._free_intent(player, own) == Vector2.ZERO, "let go: still")
	_main.test_keys_held = "w"
	_check(_main._free_intent(player, own).length() > 0.99, "a fresh press walks him")
	_main.test_keys_held = ""
	Net.controls = saved
	_free_rig(rig)


func _test_click_uses_the_frame_pick() -> void:
	print("\n== a click goes to the cell the hover shows ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(11, 3))
	_main._pick_grid = Vector2(9.2, 6.1)
	_check(_main._mouse_tile() == Vector2i(9, 6), "the frame's pick is the hover cell")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_main._unhandled_input(click)
	click.pressed = false
	_main._unhandled_input(click)
	_check(_walking_to(Vector2i(9, 6)),
			"and the click sends the player there (%s)" % [_walk_end()])
	_stop_walk()
	Net.controls = saved



func _test_bow_click_walks() -> void:
	print("\n== a bow in hand: a plain left click walks at once; Shift held draws and stands firm, the left release looses, Shift up lets it down (583 amended (2)) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(11, 3))
	var bow := World.items.mint("bow", "built")
	var arrows := World.items.mint("arrows", "built")
	World.put_item(player, player, Player.RIGHT_HAND, bow)
	World.put_item(player, player, Player.LEFT_HAND, arrows)
	_check(World.off_hand(player) == "draw", "(a bow and arrows in hand)")
	_main._pick_grid = Vector2(9.2, 6.1)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_main._unhandled_input(click)
	_check(_main._stance == "" and player.raised == "" and not _main.aim_drawn and _walking_to(Vector2i(9, 6)),
			"a plain press: no draw, the walk at once (%s)" % [_walk_end()])
	click.pressed = false
	_main._unhandled_input(click)
	_stop_walk()
	var shift := InputEventMouseButton.new()
	shift.button_index = MOUSE_BUTTON_LEFT
	shift.shift_pressed = true
	shift.pressed = true
	_main._unhandled_input(shift)
	_check(_main._stance == "draw" and player.raised == "draw" and not _walking(), "Shift with the press: the bow drawn, no walk, no stand swing")
	_main.drive_stand_draw(false, true)
	_check(_main._stance == "draw" and player.raised == "draw", "Shift up with the left button still down: still drawn (583 amended (2))")
	var again := InputEventMouseButton.new()
	again.button_index = MOUSE_BUTTON_LEFT
	again.pressed = true
	_main._unhandled_input(again)
	_check(_main._stance == "draw" and player.raised == "draw", "a press while drawn: nothing, still drawn (583 amended (2))")
	var let_go := InputEventMouseButton.new()
	let_go.button_index = MOUSE_BUTTON_LEFT
	let_go.pressed = false
	_main._unhandled_input(let_go)
	var held_loose: bool = _main._stance == "" and player.raised == "draw" and is_finite(player.loose_held)
	var ticks := 0
	while player.raised == "draw" and ticks < 8:
		World.step()
		ticks += 1
	_check(held_loose and player.raised == "" and World.tick - player.raised_tick >= 4,
			"the left release while drawn, in the nock: the loose held, loosed at the pull, the bow lowered (583 amended (2); 928: hold_from 0) (%d ticks on)" % ticks)
	World.step()
	World.step()  # 928's loose_recover: the next arrow set 2 ticks after the shot.
	# Shift kept down (ui-design's 928f counts: the Shift path loosed 1 of 32 in the nock): the left release
	# looses; with Shift still read down that frame the client draws again at once, and lets that draw down
	# a frame later as Shift comes up. The loose let go is the shot's: it flies at 4 all the same.
	var flown := []
	var on_loose := func(_by: GridEntity, _angle: float, step: int) -> void: flown.append(step)
	World.loosed.connect(on_loose)
	var kept := []
	for early: int in [1, 2, 3]:
		if World.slot_count(player, Player.LEFT_HAND) <= 0:
			World.put_item(player, player, Player.LEFT_HAND, World.items.mint("arrows", "built"))
		player.bow_ready_tick = World.tick
		_main.drive_stand_draw(true)
		var began := World.tick
		for i in early:
			World.step()
		_main._unhandled_input(let_go)
		_main.drive_stand_draw(true, false)  # The same frame: Shift still read down, drawn again.
		var asked: bool = _main._stance == "draw" and player.draw_queued
		_main.drive_stand_draw(false, false)  # The next frame: Shift up.
		var at := -1
		for i in 8:
			World.step()
			if not flown.is_empty():
				at = World.tick - began
				break
		kept.append([early, asked, at, flown.duplicate(), _main._stance, player.draw_queued])
		flown.clear()
		World.step()
		World.step()
	_check(kept.all(func(k: Array) -> bool: return k[1] and k[2] == 4 and k[3] == [0] and k[4] == "" and not k[5]),
			"Shift up a frame after the left release, let go at 1, 2 or 3: the arrow flies at 4, the draw after it let down (928) (%s)" % [kept])
	# Shift kept down through the shot: the next draw begins as the wait ends, the client's stance and the server's alike.
	if World.slot_count(player, Player.LEFT_HAND) <= 0:
		World.put_item(player, player, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	player.bow_ready_tick = World.tick
	_main.drive_stand_draw(true)
	var drew := World.tick
	World.step()
	_main._unhandled_input(let_go)
	_main.drive_stand_draw(true, false)
	var flew_at := -1
	var redrawn := -1
	for i in 10:
		World.step()
		if flew_at < 0 and not flown.is_empty():
			flew_at = World.tick - drew
		if flew_at > 0 and player.raised == "draw":
			redrawn = World.tick - drew
			break
	_check(flew_at == 4 and redrawn == 6 and flown == [0] and _main._stance == "draw",
			"Shift kept down: let go at 1, flown at 4, the next draw begun at 6, the client still drawn (flew %d, drawn %d, \"%s\")" % [flew_at, redrawn, _main._stance])
	# The shot that spent the last arrow: Shift kept down draws nothing after it, and the client's stance clears.
	_main.drive_stand_draw(false, false)
	World.step()
	World.step()
	flown.clear()
	player.bow_ready_tick = World.tick
	_main.drive_stand_draw(true)
	World.step()
	_main._unhandled_input(let_go)
	_main.drive_stand_draw(true, false)
	for i in 6:
		World.step()
		if not flown.is_empty():
			break
	var last := World.take_item(player, player, Player.LEFT_HAND)  # None left in the hand.
	for i in 4:
		World.step()
		_main.drive_stand_draw(true, false)
	_check(flown == [0] and player.raised == "" and not player.draw_queued and _main._stance == "",
			"Shift kept down, the last arrow flown: no draw begun on the server, none shown on the client (\"%s\", \"%s\")" % [player.raised, _main._stance])
	World.put_item(player, player, Player.LEFT_HAND, last)
	World.loosed.disconnect(on_loose)
	_main.drive_stand_draw(false, false)
	World.step()
	World.step()
	# Shift held, walking: the body stops where it stands and draws.
	_main._move_click(player, Vector2i(5, 3))
	_check(_walking_to(Vector2i(5, 3)), "(walking to 5,3)")
	_main.drive_stand_draw(true)
	_check(_main._stance == "draw" and player.raised == "draw" and World.free_held(player),
			"Shift held while walking: the bow drawn at once, the body held")
	var at := player.free_pos
	World.free_input(player, Vector2.LEFT, 0.5)
	_resolve()
	_check(player.free_pos.is_equal_approx(at), "drawn, the server takes no walk: it stands firm (%s)" % player.free_pos)
	_stop_walk()
	_main.drive_stand_draw(true)
	_check(_main._stance == "draw", "Shift still held: still drawn")
	_main.drive_stand_draw(false)
	_check(_main._stance == "" and player.raised == "" and player.slots[Player.LEFT_HAND] == "arrows",
			"Shift let go: the bow let down, the arrow kept, nothing loosed")
	# The right button with a bow (decision 677): held, the lob at the sky; let go, loosed.
	var outdoor_was := World.fields.outdoor
	World.fields.outdoor = true
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	_main._unhandled_input(right)
	_check(_main._stance == "lob" and player.raised == "draw" and player.lobbing and not _walking(), "RMB held with a bow: drawn at the sky, standing firm")
	_main._unhandled_input(again)
	_main._unhandled_input(let_go)
	_main.drive_stand_draw(true)
	_check(_main._stance == "lob" and player.lobbing, "the left button and Shift leave a lob alone")
	player.raised_tick = World.tick - 40
	var lobs := World._lobs.size()
	right.pressed = false
	_main._unhandled_input(right)
	_check(_main._stance == "" and player.raised == "" and not player.lobbing and World._lobs.size() == lobs + 1, "RMB let go: lobbed at the cursor, the stance ended")
	_main.drive_stand_draw(false)
	World.fields.outdoor = outdoor_was
	_check(not World.free_held(player), "let down: it walks again")
	World.items.end(World.take_item(player, player, Player.RIGHT_HAND), "gone")
	World.items.end(World.take_item(player, player, Player.LEFT_HAND), "gone")
	Net.controls = saved


## 677 amended (4): a quick right click with a bow, through Main's own input with frames between
## (Main._process runs; nothing per frame touches a lob, so the press and release go to Main's
## handler with the frame's pick set): let go at 1, 2, 3 or 4 ticks, the body stays drawn at the
## sky, Main holds the arc on the cell let go at (lob_let_at), and the lob goes up at tick 5 there.
func _test_lob_tap_through_main() -> void:
	print("\n== a quick right click with a bow lobs at its first step, on the cell let go at (677 amended (4)) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	_kill_monsters()
	var player := _place_player(Vector2i(11, 3))
	World.set_slots(player, Items.tidy(["", "", "", "", "", ""], Items.CARRIED))
	World.put_item(player, player, Player.RIGHT_HAND, World.items.mint("bow", "built"))
	World.put_item(player, player, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	var outdoor_was := World.fields.outdoor
	World.fields.outdoor = true
	var cell := Vector2i(7, 3)
	var rows := []
	for early: int in [1, 2, 3, 4]:
		_main._stance = ""
		World.try_stance(player, "")
		player.lob_held = World.NO_CELL
		player.bow_ready_tick = World.tick
		var lobs := World._lobs.size()
		_main._pick_grid = Vector2(cell) + Vector2(0.1, 0.1)
		var right := InputEventMouseButton.new()
		right.button_index = MOUSE_BUTTON_RIGHT
		right.pressed = true
		_main._unhandled_input(right)
		var drew := World.tick
		for i in early:
			await get_tree().process_frame
			World.step()
		_main._pick_grid = Vector2(cell) + Vector2(0.1, 0.1)
		var up := InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_RIGHT
		up.pressed = false
		_main._unhandled_input(up)
		var held: bool = player.raised == "draw" and player.lobbing and player.lob_held == cell and _main.lob_let_at == cell and _main._stance == ""
		var at := -1
		var landed_at := World.NO_CELL
		for i in 8:
			await get_tree().process_frame
			World.step()
			if World._lobs.size() > lobs:
				at = World.tick - drew
				var m := RegEx.create_from_string("^lob: \\S+ at \\((\\d+), (\\d+)\\)").search(World.last_log)
				if m != null:
					landed_at = Vector2i(int(m.get_string(1)), int(m.get_string(2)))
				break
		rows.append([early, held, at, landed_at, player.raised])
		for i in 12:
			World.step()
	print("  right taps: %s" % [rows])
	_check(rows.all(func(r: Array) -> bool: return r[1] and r[2] == 5 and r[3] == cell and r[4] == ""),
			"a quick right click let go at 1, 2, 3 or 4 ticks: drawn at the sky till tick 5, the arc held on the cell let go at, the lob up at 5 there (%s)" % [rows])
	World.fields.outdoor = outdoor_was
	World.set_slots(player, Items.tidy(["", "", "", "", "", ""], Items.CARRIED))
	player.stamina = player.max_stamina  # The lobs' cost paid back, for the rows after.
	_main.lob_let_at = Main.NONE
	for i in 20:
		World.step()  # The last lob down.
	_stop_walk()
	Net.controls = saved


## 677 amended (5) (ui-design; the coordinator's rows): a tap let go before the first step has no
## arc, so the volley's ring stands on the cell it will come down on from the let-go's frame till
## the volley's own ring takes over; a draw dropped in the wait takes it away; a let-go that would
## loose nothing (the sky shut) and an Esc show none; a held lob is as before (its arc, no ring).
func _test_lob_tap_ring() -> void:
	print("
== a tap's lob: the volley's ring on its cell from the let-go till the volley's own (677 amended (5)) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	_kill_monsters()
	var player := _place_player(Vector2i(11, 3))
	World.set_slots(player, Items.tidy(["", "", "", "", "", ""], Items.CARRIED))
	World.put_item(player, player, Player.RIGHT_HAND, World.items.mint("bow", "built"))
	World.put_item(player, player, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	var rig := _rig()
	rig._sync_puppets()
	var outdoor_was := World.fields.outdoor
	World.fields.outdoor = true
	# Its volleys come down where nothing stands within 3 cells (the room's crates and boulder are
	# what the rows after these walk round), 4 cells off her.
	var cell := World.NO_CELL
	for way: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var spot := player.tile + way * 4
		var clear := World.lob_open(spot)
		for entity: GridEntity in World.get_entities():
			if entity != player and entity.zone == player.zone and World.distance(entity.tile, spot) <= 3:
				clear = false
		if clear:
			cell = spot
			break
	_check(cell != World.NO_CELL, "a cell 4 off her open to the sky with nothing within 3 of it (%s)" % cell)
	var near := cell
	var right := func(pressed: bool, at: Vector2i) -> void:  # The cell as an argument: a lambda keeps a local's value.
		_main._pick_grid = Vector2(at) + Vector2(0.1, 0.1)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.pressed = pressed
		_main._unhandled_input(click)
	var reset_bow := func() -> void:
		_main._stance = ""
		World.try_stance(player, "")
		player.lob_held = World.NO_CELL
		player.downed_at = -1  # A row's knockdown never meets the last one's grace (343 amended (2)).
		for i in 12:
			World.step()  # The last lob down.
		player.bow_ready_tick = World.tick
		player.stamina = player.max_stamina
	var tap_shown := func() -> bool:
		return is_instance_valid(rig._lob_tap_ring) and rig._lob_tap_ring.visible
	var tap_on := func() -> Vector2i:
		return Vector2i(roundi(rig._lob_tap_ring.position.x), roundi(rig._lob_tap_ring.position.z))
	var arc_shown := func() -> bool:
		return rig._lob_arc != null and rig._lob_arc.visible
	var volley_rings := func() -> int:
		return rig.get_children().filter(func(node: Node) -> bool: return str(node.name).begins_with("VolleyRing") and not node.is_queued_for_deletion()).size()

	# A tap let go at 2 ticks.
	reset_bow.call()
	var lobs := World._lobs.size()
	right.call(true, cell)
	for i in 2:
		await get_tree().process_frame
		World.step()
	var before_let := [tap_shown.call(), arc_shown.call()]
	right.call(false, cell)
	var fall: Array = _main.lob_tap_fall.duplicate()
	# The cursor goes on after the let-go (the line's "wherever the cursor goes next", voice's): to the
	# cell across from her, which the ring never follows.
	var moved_to := player.tile - (cell - player.tile)
	_main._pick_grid = Vector2(moved_to) + Vector2(0.1, 0.1)
	var frames := []  # [shown, on, arc] each frame from the let-go's to the lob's.
	var at_lob := []
	for i in 8:
		await get_tree().process_frame
		frames.append([tap_shown.call(), tap_on.call() if tap_shown.call() else World.NO_CELL, arc_shown.call()])
		var rings: int = volley_rings.call()
		World.step()
		if World._lobs.size() > lobs:
			at_lob = [volley_rings.call() - rings, tap_shown.call(), World.last_log]
			break
	await get_tree().process_frame
	var after: bool = tap_shown.call()
	print("  tap: before the let-go %s; fall %s; frames %s; at the lob %s; a frame on %s" % [before_let, fall, frames, at_lob, after])
	_check(before_let == [false, false], "drawn at the sky before the first step: no ring of the tap's yet, and no arc (%s)" % [before_let])
	_check(fall.size() == 2 and fall[0] == cell and not frames.is_empty() and frames.all(func(f: Array) -> bool: return f[0] and f[1] == cell and not f[2]),
			"let go, the cursor moved on to %s: from the let-go's frame to the lob's, the volley's ring on the cell let go at and no arc (%s, %s)" % [moved_to, fall, frames])
	var said := "" if at_lob.is_empty() else str(at_lob[2])
	_check(at_lob.size() == 3 and at_lob[0] == 1 and not at_lob[1] and not after,
			"the lob up: its volley's ring appears and the tap's is gone, and stays gone (%s, a frame on %s)" % [at_lob, after])
	_check(fall.size() == 2 and said.contains("at (%d, %d)" % [cell.x, cell.y]) and said.contains("in a circle %.1f " % float(fall[1])),
			"the tap's ring was where it came down and as wide (%s; %s)" % [fall, said])

	# A tap let go beyond the first step's reach: the ring stands where it will come down, drawn in to
	# that reach (where the volley's ring appears, as the tap above shows), never on the cursor. It is
	# knocked out of the draw before it flies, so no volley falls among the room's things.
	reset_bow.call()
	lobs = World._lobs.size()
	var reach := World.reach_at(player, 0)
	var far := World.NO_CELL
	for way: Vector2i in [Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1)]:
		var out := player.tile + way * (reach + 3)
		var inward := player.tile + way * reach
		if World.lob_open(inward) and World.lob_open(player.tile + way * (reach - 1)):
			far = out
			break
	cell = far
	right.call(true, cell)
	for i in 2:
		await get_tree().process_frame
		World.step()
	right.call(false, cell)
	var expect: Vector2i = World.lob_aim(player, far, 0)
	var far_rings := []
	for i in 2:
		await get_tree().process_frame
		far_rings.append(tap_on.call() if tap_shown.call() else World.NO_CELL)
	World.knock_down(player, player, 1)
	await get_tree().process_frame
	var far_gone: bool = not tap_shown.call()
	for i in 8:
		World.step()
	_check(far != World.NO_CELL and far_rings.all(func(c: Vector2i) -> bool: return c == expect) and expect != far
			and World.distance(player.tile, expect) <= reach and far_gone and World._lobs.size() == lobs,
			"a tap let go %d cells off (the first step reaches %d): the ring nearer, on the cell the lob comes down on (%s, let go at %s, comes down at %s)" % [World.distance(player.tile, far), reach, far_rings, far, expect])
	cell = near

	# A tap, then a blow in the wait (a knockdown ends the draw; a let-down alone keeps the lob, 677
	# amended (4)): the ring goes with it.
	reset_bow.call()
	lobs = World._lobs.size()
	right.call(true, cell)
	for i in 2:
		await get_tree().process_frame
		World.step()
	right.call(false, cell)
	await get_tree().process_frame
	var shown_first: bool = tap_shown.call()
	World.knock_down(player, player, 1)  # As combat_test _test_lob_tap's blow before tick 5 (a source: Main's listener names it).
	var dropped := []
	for i in 6:
		await get_tree().process_frame
		dropped.append(tap_shown.call())
		World.step()
	_check(shown_first and not dropped.has(true) and World._lobs.size() == lobs,
			"a tap, then a knockdown in the wait: the ring shown, then gone, and no lob (%s, %s)" % [shown_first, dropped])

	# A tap with the sky shut over the cell: try_lob would loose nothing, so no ring at all.
	reset_bow.call()
	World.fields.outdoor = false
	lobs = World._lobs.size()
	right.call(true, cell)
	for i in 2:
		await get_tree().process_frame
		World.step()
	right.call(false, cell)
	var shut := []
	var shut_arc := []
	for i in 8:
		await get_tree().process_frame
		shut.append(tap_shown.call())
		shut_arc.append(arc_shown.call())
		World.step()
	_check(_main.lob_tap_fall.is_empty() and not shut.has(true) and not shut_arc.has(true) and World._lobs.size() == lobs,
			"a tap under a roof (no lob comes down there): no ring, no arc, no lob (%s, arc %s)" % [shut, shut_arc])
	# The joined frame ui-design's tap2 caught (3a, 3b): the client's body still drawn at the sky with its
	# first step counted and the let-go kept, before the server's word that nothing flew. A let-go under a
	# roof comes down nowhere: no arc for it, never one frame of it.
	reset_bow.call()
	World.try_stance(player, "draw", true)
	player.raised_tick = World.tick - 8  # Its first step counted.
	_main.lob_let_at = cell
	_main.lob_tap_fall = []
	_main._show_lob(player, true)
	var joined_arc: bool = arc_shown.call()
	World.fields.outdoor = true
	_main._show_lob(player, true)
	var open_arc: bool = arc_shown.call()
	_main.lob_let_at = Main.NONE
	_check(player.lobbing and World.draw_step(player) >= 0 and not joined_arc and open_arc,
			"let go, its first step counted, the client not yet told: no arc under a roof, the arc under the sky (%s, %s)" % [joined_arc, open_arc])

	# Esc in the draw: the game menu over it, the let-go never reaches Main; no ring.
	reset_bow.call()
	lobs = World._lobs.size()
	right.call(true, cell)
	await get_tree().process_frame
	World.step()
	_main.escape()
	var escaped := []
	for i in 8:
		await get_tree().process_frame
		escaped.append(tap_shown.call())
		World.step()
	if _main.game_menu != null and _main.game_menu.visible:
		_main.game_menu.open(false)
	_check(not escaped.has(true) and World._lobs.size() == lobs, "Esc in the draw: no ring, no lob (%s)" % [escaped])

	# A held lob: as before, its arc while held and no ring of the tap's, let go or not.
	reset_bow.call()
	lobs = World._lobs.size()
	right.call(true, cell)
	var held := []
	for i in 8:
		await get_tree().process_frame
		World.step()
	await get_tree().process_frame
	held.append([arc_shown.call(), tap_shown.call()])
	right.call(false, cell)
	var held_lobbed := World._lobs.size() > lobs
	for i in 3:
		await get_tree().process_frame
		held.append([arc_shown.call(), tap_shown.call()])
		World.step()
	_check(held[0] == [true, false] and held_lobbed and held.slice(1).all(func(h: Array) -> bool: return not h[1]),
			"a lob held past its first step: its arc as before, loosed at the let-go, no ring of the tap's (%s)" % [held])

	reset_bow.call()
	World.fields.outdoor = outdoor_was
	World.set_slots(player, Items.tidy(["", "", "", "", "", ""], Items.CARRIED))
	_main.lob_let_at = Main.NONE
	_free_rig(rig)
	_stop_walk()
	Net.controls = saved

## 928 (the coordinator's ask after ui-design's bow928n: 48 Shift-click taps on a closing
## Orc's cell loosed nothing, the same press on bare ground 8 of 8): a quick Shift-click
## through Main's own input, on an empty cell and on a hostile's cell 6 off with him in
## sight, the release a frame after the press and in the same frame, and the press with
## Shift read from the keys (the event's own modifier off), shoots at the server's tick 4.
func _test_bow_tap_at_a_foe() -> void:
	print("
== a quick Shift-click shoots, at bare ground and at a foe in sight (928) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	_kill_monsters()
	var player := _place_player(Vector2i(11, 3))
	World.set_slots(player, Items.tidy(["", "", "", "", "", ""], Items.CARRIED))
	World.put_item(player, player, Player.RIGHT_HAND, World.items.mint("bow", "built"))
	World.put_item(player, player, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	var flown := []
	var on_loose := func(by: GridEntity, _angle: float, step: int) -> void:
		if by == player:
			flown.append(step)
	World.loosed.connect(on_loose)
	var foe: Monster = null
	var rows := []
	for case: String in ["empty, a frame between", "foe, a frame between", "foe, the same frame", "foe, Shift from the keys"]:
		if case.begins_with("foe") and (foe == null or not is_instance_valid(foe) or not foe.spawned):
			var occupant := World.get_entity_at(Vector2i(5, 3))
			if occupant != null and occupant != player:
				World.despawn(occupant)
			foe = EntityFactory.build({"script": "res://sim/monster.gd", "shape": "capsule", "name": "TapFoe", "tile": Vector2i(5, 3)}) as Monster
			foe.sight_range = 7
			foe.max_hp = 500
			foe.hp = 500
			_main.add_child(foe)
			World.spawn(foe, Vector2i(5, 3))
		if foe != null and is_instance_valid(foe):
			_main._pick_grid = Vector2(foe.free_pos if World.free_body(foe) else Vector2(foe.tile)) + Vector2(0.1, 0.1)
		else:
			_main._pick_grid = Vector2(5.1, 3.1)
		player.bow_ready_tick = World.tick
		var keyed := case.ends_with("from the keys")
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.shift_pressed = not keyed
		_main._unhandled_input(press)
		var after_press: String = _main._stance
		if not case.ends_with("same frame"):
			_main.drive_stand_draw(true, true)  # The frame between: Shift and the left button held (_process).
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.pressed = false
		release.shift_pressed = not keyed
		_main._unhandled_input(release)
		_main.drive_stand_draw(true, false)  # The release's frame: Shift still down.
		_main.drive_stand_draw(false, false)  # Shift up the frame after.
		var drew := player.raised_tick
		var at := -1
		for i in 10:
			World.step()
			if not flown.is_empty():
				at = World.tick - drew
				break
		rows.append([case, after_press, at, flown.duplicate(), foe != null and is_instance_valid(foe) and foe.spawned])
		flown.clear()
		_stop_walk()
		for i in 3:
			World.step()
	World.loosed.disconnect(on_loose)
	print("  taps: %s" % [rows])
	for row: Array in rows:
		_check(row[2] == 4 and row[3] == [0], "a quick Shift-click, %s: loosed at the server's tick 4, step 0 (%s)" % [row[0], row])
	_kill_monsters()
	World.set_slots(player, Items.tidy(["", "", "", "", "", ""], Items.CARRIED))
	Net.controls = saved


## 928 (the coordinator's ask, the Atlas's 0 of 48 against the Lenovo's 56 of 56): a quick
## Shift-click by real input events (Input.parse_input_event: flushed at a frame's start, Shift's
## state and the button's in Input before Main hears them, Main._process between the frames), in
## every way its four events can fall across frames, with a server tick after each frame and with
## the whole click inside one server tick: the arrow let go at the draw's tick 4. The tour's own
## press (Shift by parse_input_event, the left straight into Main._unhandled_input) is printed
## beside them, not checked: it is the suspect.
func _test_bow_tap_real_events() -> void:
	print("\n== a quick Shift-click by real input events, every frame phase, a tick a frame and one tick for all (928) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	_kill_monsters()
	var player := _place_player(Vector2i(11, 3))
	World.set_slots(player, Items.tidy(["", "", "", "", "", ""], Items.CARRIED))
	World.put_item(player, player, Player.RIGHT_HAND, World.items.mint("bow", "built"))
	World.put_item(player, player, Player.LEFT_HAND, World.items.mint("arrows", "built"))
	var flown := []
	var flown_tick := []
	var on_loose := func(by: GridEntity, _angle: float, step: int) -> void:
		if by == player:
			flown.append(step)
			flown_tick.append(World.tick)
	World.loosed.connect(on_loose)
	var cases: Array = [
		["Shift a frame early, press, release, Shift up, a frame each", [["S+"], ["L+"], ["L-"], ["S-"]]],
		["press and release in one frame", [["S+"], ["L+", "L-"], ["S-"]]],
		["all four in one frame", [["S+", "L+", "L-", "S-"]]],
		["Shift and press together, release, Shift up", [["S+", "L+"], ["L-"], ["S-"]]],
		["Shift up before the release", [["S+", "L+"], ["S-"], ["L-"]]],
		["the tour's: Shift by events, the left straight into Main", [["S+", "D+"], ["D-"], ["S-"]]],
	]
	var rows := []
	for each_tick: bool in [true, false]:
		for case: Array in cases:
			_main._stance = ""
			player.raised = ""
			player.loose_held = NAN
			player.draw_queued = false
			player.bow_ready_tick = World.tick
			await get_tree().process_frame
			var started := World.tick
			var sent := []
			var shift := false
			for frame: Array in case[1]:
				for token: String in frame:
					match token:
						"S+", "S-":
							shift = token == "S+"
							var key := InputEventKey.new()
							key.keycode = KEY_SHIFT
							key.physical_keycode = KEY_SHIFT
							key.pressed = shift
							Input.parse_input_event(key)
						"L+", "L-", "D+", "D-":
							var click := InputEventMouseButton.new()
							click.button_index = MOUSE_BUTTON_LEFT
							click.pressed = token.ends_with("+")
							click.shift_pressed = shift
							click.position = get_viewport().get_visible_rect().size / 2.0
							click.global_position = click.position
							if token.begins_with("L"):
								Input.parse_input_event(click)
							else:
								_main._unhandled_input(click)
				await get_tree().process_frame
				sent.append(_main._stance)
				if each_tick:
					World.step()
			await get_tree().process_frame
			await get_tree().process_frame
			var drew := player.raised_tick
			for i in 10:
				if not flown.is_empty():
					break
				World.step()
			var at: int = int(flown_tick[0]) - drew if not flown_tick.is_empty() else -1
			rows.append([case[0], "a tick a frame" if each_tick else "one tick", at, flown.duplicate(), sent, World.tick - started])
			flown.clear()
			flown_tick.clear()
			World.try_stance(player, "")
			player.loose_held = NAN
			for i in 3:
				World.step()
	World.loosed.disconnect(on_loose)
	for row: Array in rows:
		print("  real-event tap: %s" % [row])
	for row: Array in rows:
		if str(row[0]).begins_with("the tour's"):
			continue
		_check(row[2] == 4 and row[3] == [0], "a quick Shift-click by real events, %s, %s: loosed at the draw's tick 4, step 0 (%s)" % [row[0], row[1], row])
	World.set_slots(player, Items.tidy(["", "", "", "", "", ""], Items.CARRIED))
	_stop_walk()
	Net.controls = saved


func _test_friend_click() -> void:
	print("
== a left click on a friend talks, never attacks; Shift's swing strikes one (decisions 454, 593) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(11, 3))
	var occupant := World.get_entity_at(Vector2i(9, 6))
	if occupant != null:
		World.despawn(occupant)
	while World.tick % Main.RESIDENT_SYNC_TICKS != 1:
		World.step()  # Just past Main's sync, which despawns a body no town wants: Tam stands the whole test.
	var from_tick := World.tick
	var body := Resident.new()
	body.name = "Tam"
	_check(World.spawn(body, Vector2i(9, 6)), "(a resident stands at 9,6)")
	_main._pick_grid = Vector2(9.1, 6.1)
	_left(false)
	_check(player.action_order != GridEntity.Order.ATTACK and _walking_beside(body) and _main._talk_wanted == body,
			"a plain click walks beside them to talk, no attack (%s)" % [_walk_end()])
	var hints_were: bool = Net.hints
	Net.hints = true
	_check(_main.context_hint_for(body) == "LMB  interact", "the hint says interact with hints=on (560; %s)" % _main.context_hint_for(body))
	Net.hints = hints_were
	_check("Shift+LMB	swing where you stand" in _main.hint_lines()
			and "Shift held, bow	stand firm and draw: LMB release looses, let go lowers it (arrow kept), walk keys turn" in _main.hint_lines()
			and "RMB, bow	hold to aim at the sky, let go to lob onto the circle: over walls, knocks down" in _main.hint_lines(),
			"the controls list: Shift+LMB swings where you stand; with a bow, Shift held stands firm and draws, LMB release looses (583 amended (2)); RMB lobs (677)")
	_stop_walk()
	_left(true)
	_check(player.action_order == GridEntity.Order.SWING and not _walking() and _main._talk_wanted == null,
			"Shift+click from afar: a swing where you stand, no walk, no talk")
	var hp := body.hp
	_wait_free(player)
	World.step()
	_check(body.hp == hp and player.tile == Vector2i(11, 3), "out of reach: nothing struck, not a step taken")
	_place_player(Vector2i(10, 5))
	if not body.is_inside_tree():
		_main.add_child(body)  # On screen, for the bar to stand under (the 2D view's anchor).
	_main._pick_grid = Vector2(9.1, 6.1)
	_left(false)
	var window: BarterPanel = _main.barter_panel
	_check(window.is_open() and window.person == body and window.talks and not _main._bar.visible,
		"beside them, a plain click opens their window, its typing line, no talk bar (802)")
	_main._pick_grid = Vector2(11.1, 3.1)
	_left(false)
	_check(not window.is_typing(), "and a click elsewhere takes the keys back from the typing line (802)")
	window.close()
	_place_player(Vector2i(10, 5))
	_main._pick_grid = Vector2(9.1, 6.1)
	_left(true)
	_wait_free(player)
	World.step()
	_resolve()
	_check(body.hp < hp, "beside them, Shift+click strikes the friend that way (%d -> %d)" % [hp, body.hp])
	_check(World.tick - from_tick < Main.RESIDENT_SYNC_TICKS, "(no sync of Main's fell within the test: %d ticks)" % [World.tick - from_tick])
	player.action_order = GridEntity.Order.NONE
	World.despawn(body)
	body.queue_free()
	Net.controls = saved

## A speech bubble takes no clicks (560 amended; Jeff, through the
## coordinator): a click over one goes to what is under it, the ground
## walked to, a monster at war attacked.
func _test_bubble_click_goes_through() -> void:
	print("\n== a click over a speech bubble walks or attacks what is beneath (560 amended) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(11, 3))
	var bubbles: SpeechBubbles = _main.bubbles
	var anchor_was: Callable = bubbles.anchor_of
	var speaker := Resident.new()
	speaker.name = "Wynn"
	_check(World.spawn(speaker, Vector2i(12, 4)), "(a resident speaks at 12,4)")
	var key := speaker.get_instance_id()
	# The speaker is mid-screen: a bubble is held on the screen now (865 amended (10)), so one at a headless mouse's (0, 0) corner is not under it.
	var middle := bubbles.get_viewport_rect().size * 0.5
	bubbles.anchor_of = func(k: int) -> Variant: return middle if k == key else null
	bubbles.show_line(key, "Fine weather for it.")
	bubbles._layout()
	_check(bubbles.key_at(bubbles.rect_of(key).get_center()) == key and bubbles.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"(a point of the bubble is under it, and it takes no mouse)")
	_main._pick_grid = Vector2(9.2, 6.1)
	_left(false)
	_check(_walking_to(Vector2i(9, 6)) and not _main._bar.visible and _main._talk_wanted == null,
			"the ground under the bubble: walked to, no talk bar (%s)" % [_walk_end()])
	_stop_walk()
	var occupant := World.get_entity_at(Vector2i(9, 6))
	if occupant != null:
		World.despawn(occupant)
	var foe := EntityFactory.build({"script": "res://sim/monster.gd", "shape": "capsule", "name": "Foe", "tile": Vector2i(9, 6)}) as Monster
	foe.sight_range = 0
	_main.add_child(foe)
	_check(World.spawn(foe, Vector2i(9, 6)), "(a monster stands under the bubble at 9,6)")
	_left(false)
	_check(player.action_order == GridEntity.Order.ATTACK and not _main._bar.visible, "a monster under it: attacked")
	player.action_order = GridEntity.Order.NONE
	_stop_walk()
	World.despawn(foe)
	foe.queue_free()
	World.despawn(speaker)
	bubbles.anchor_of = anchor_was
	Net.controls = saved


## A plain left click on a talking monster at peace talks, as on a friend
## (decision 648; Jeff: "earlier i struck the draugr because left clicking
## attacked"); Shift's swing still strikes it; at war, a click attacks.
func _test_peaceable_click() -> void:
	print("
== a left click on a peaceable talker talks; Shift's swing strikes it; at war a click attacks (decision 648) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(11, 3))
	var occupant := World.get_entity_at(Vector2i(9, 6))
	if occupant != null:
		World.despawn(occupant)
	var talker := EntityFactory.build({"script": "res://sim/monster.gd", "shape": "capsule", "name": "Talker", "tile": Vector2i(9, 6)}) as Monster
	talker.sight_range = 0
	talker.talks = true
	talker.peaceable = true
	_main.add_child(talker)
	_check(World.spawn(talker, Vector2i(9, 6)), "(a talking monster at peace stands at 9,6)")
	_main._pick_grid = Vector2(9.1, 6.1)
	_left(false)
	_check(player.action_order != GridEntity.Order.ATTACK and _walking_beside(talker) and _main._talk_wanted == talker,
			"a plain click walks beside it to talk, no attack (%s)" % [_walk_end()])
	_stop_walk()
	_main._talk_wanted = null
	_left(true)
	_check(player.action_order == GridEntity.Order.SWING and _main._talk_wanted == null, "Shift+click: a swing where you stand, deliberate")
	player.action_order = GridEntity.Order.NONE
	talker.peaceable = false
	_left(false)
	_check(player.action_order == GridEntity.Order.ATTACK and _main._talk_wanted == null, "at war (peaceable false): a plain click attacks as ever")
	player.action_order = GridEntity.Order.NONE
	_stop_walk()
	talker.talks = false
	talker.peaceable = true
	_left(false)
	_check(player.action_order == GridEntity.Order.ATTACK, "a monster that does not talk: a click attacks, whatever its flag")
	player.action_order = GridEntity.Order.NONE
	_stop_walk()
	World.despawn(talker)
	talker.queue_free()
	Net.controls = saved



func _left(shift: bool, ctrl := false) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.shift_pressed = shift
		click.ctrl_pressed = ctrl
		_main._unhandled_input(click)


## A few ticks, for queued hits to resolve.
func _resolve() -> void:
	for i in 3:
		World.step()


func _test_stand_and_signature() -> void:
	print("
== Shift swings at air where you stand; Ctrl is the shield's bash, a plain click with it up strikes (decision 593) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	_kill_monsters()
	var player := _place_player(Vector2i(11, 3))
	_main._pick_grid = Vector2(13.0, 3.2)
	_swings.clear()
	_left(true)
	_wait_free(player)
	World.step()
	_check(_swings == [Vector2i(1, 0)] and player.tile == Vector2i(11, 3), "Shift on empty ground: a swing east at the air, no step (%s)" % [_swings])
	var imp := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule",
		"name": "BashImp", "tile": Vector2i(12, 3), "props": {"mass": 40.0}}) as Monster
	imp.sight_range = 0
	_main._pick_grid = Vector2(12.1, 3.0)
	_left(false, true)
	_check(player.action_order == GridEntity.Order.NONE, "Ctrl+click with no shield: no signature, nothing ordered")
	var shield := World.items.mint("shield", "built")
	World.put_item(player, player, Player.LEFT_HAND, shield)
	_check(World.signature_of(player) == "bash", "a shield in the left hand: the signature is the bash")
	var bashes := []
	var bashed := func(_by: GridEntity, _target: GridEntity, opened: bool) -> void: bashes.append(opened)
	World.shield_bashed.connect(bashed)
	_wait_free(player)
	_left(false, true)
	_check(player.action_order == GridEntity.Order.SIGNATURE, "Ctrl+click on the imp: a signature order")
	_resolve()
	_check(bashes.size() == 1 and World.is_stunned(imp), "bashed: the imp staggered")
	World.try_stance(player, "block")
	_wait_free(player)
	var hp := imp.hp
	_left(false)
	_check(player.action_order == GridEntity.Order.ATTACK, "a plain click with the shield up: an attack order")
	_wait_free(player)
	_resolve()
	_check(bashes.size() == 1 and imp.hp < hp, "a blow, not a bash (379's left button moved to Ctrl; %d -> %d)" % [hp, imp.hp])
	World.try_stance(player, "")
	_kill_monsters()
	var two := Vector2i(-1, -1)  # Two cells off, the one between free.
	for direction: Vector2i in World.DIRECTIONS:
		if World.is_free(player.tile + direction) and World.is_free(player.tile + direction * 2) 				and World.can_melee(player.tile, player.tile + direction):
			two = player.tile + direction * 2
			break
	var far := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule",
		"name": "FarImp", "tile": two, "props": {"mass": 40.0}}) as Monster
	far.sight_range = 0
	_main._pick_grid = Vector2(two)
	player.next_bash_tick = 0
	_left(false, true)
	_resolve()
	_check(bashes.size() == 1 and player.tile == Vector2i(11, 3), "Ctrl+click two cells off: no walk, no bash")
	World.shield_bashed.disconnect(bashed)
	World.items.end(World.take_item(player, player, Player.LEFT_HAND), "gone")
	_kill_monsters()
	player.action_order = GridEntity.Order.NONE
	Net.controls = saved


func _test_telegraph_message() -> void:
	print("
== a telegraph reaches the zone's players: shown, then over (decision 602) ==")
	var player := _place_player(Vector2i(11, 3))
	var heard := []
	var on_start := func(id: int, data: Dictionary) -> void: heard.append(["start", id, data["cells"].size()])
	var on_end := func(id: int, landed: bool) -> void: heard.append(["end", id, landed])
	_main.telegraph_started.connect(on_start)
	_main.telegraph_ended.connect(on_end)
	var id := World.telegraph(player, "spin", Telegraph.cone(player.tile, Vector2(1, 0), 2.0, 150.0), 15)
	_check(_main.telegraphs.has(id) and heard.size() == 1 and heard[0][0] == "start" and int(heard[0][2]) > 0,
			"the host's own client is told, with its cells (%s)" % [heard])
	World.end_telegraph(id, true)
	_check(not _main.telegraphs.has(id) and heard.back() == ["end", id, true], "and told it landed (%s)" % [heard.back()])
	_main.telegraph_started.disconnect(on_start)
	_main.telegraph_ended.disconnect(on_end)


func _test_cursor_bandage() -> void:
	print("
== B puts a bandage on the cursor; a click applies it, never an attack; Esc puts it back (decision 593) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	_kill_monsters()
	var player := _place_player(Vector2i(11, 3))
	_press(KEY_B)
	_check(_main._cursor_item.is_empty(), "no kit: B puts nothing on the cursor")
	var kit := World.items.mint("bandaging_kit", "built")
	World.put_item(player, player, Player.RIGHT_HAND, kit)
	_press(KEY_B)
	_check(_main._cursor_item.get("kind") == "bandage", "with a kit: a bandage on the cursor")
	_press(KEY_ESCAPE)
	_check(_main._cursor_item.is_empty(), "Esc puts it back")
	var imp := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule",
		"name": "CursorImp", "tile": Vector2i(12, 3), "props": {"mass": 40.0}}) as Monster
	imp.sight_range = 0
	_press(KEY_B)
	_main._pick_grid = Vector2(12.0, 3.0)
	_left(false)
	_check(player.action_order == GridEntity.Order.NONE and not _walking() and _main._cursor_item.is_empty(),
			"a click on a monster with the bandage on the cursor: no attack, no walk; the cursor emptied")
	_kill_monsters()
	player.hp = player.max_hp - 5
	player.hurt_tick = -1000
	_press(KEY_B)
	_main._pick_grid = Vector2(11.0, 3.0)
	_left(false)
	_check(player.mending == 1, "B, then a click on yourself: the bandage goes on")
	World.items.end(World.take_item(player, player, Player.RIGHT_HAND), "gone")
	Net.controls = saved


# --- helpers ------------------------------------------------------------------

## A 3D view on the room, hung on Main as its own would be, for the camera
## and the scheme tests.
func _rig() -> Client3D:
	var rig: Client3D = preload("res://client3d/client3d.tscn").instantiate()
	Net.camera_yaw = 0.0
	Net.camera_zoom = 1.0
	rig.indoor_view = false  # The test room is walled in (671): its pitch checks are the outdoor rules.
	_main.add_child(rig)
	rig.setup(_main._terrain)
	rig.set_process(false)
	_main._client3d = rig
	return rig


func _free_rig(rig: Client3D) -> void:
	_main._client3d = null
	rig.queue_free()


## Long enough for any ease to finish.
## Where the local player's puppet is in [param rig] (its WASD lean aside:
## the click scheme has none).
func _player_puppet(rig: Client3D) -> Vector3:
	var player := rig._local_player()
	return (rig._puppets[player.get_instance_id()] as Node3D).position


func _ease(rig: Client3D) -> void:
	for i in 20:
		rig._ease_yaw(0.05)


func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	return key


func _middle(pressed: bool) -> InputEventMouseButton:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_MIDDLE
	button.pressed = pressed
	return button



func _test_item_keys() -> void:
	print("\n== F picks up, G puts down, T throws, in both schemes, and the list says so ==")
	var was: String = Net.controls
	var player := _player()
	for scheme in ["click", "wasd"]:
		Net.controls = scheme
		var lines := "\n".join(_main.hint_lines())
		_check("F\tpick up" in lines and "G\tput down" in lines and "T\tthrow" in lines, "%s: F, G and T in the controls list" % scheme)
		_check("E hold\tbandage" in lines and "E\topen" in lines and "RMB, shield\tblock" in lines,
				"%s: E opens and, held, bandages; the right button blocks with a shield: in the list" % scheme)
		var uid := World.items.mint("bandaging_kit", "built")
		World.put_item(player, player, Player.RIGHT_HAND, uid)
		_press(KEY_G)
		_check(player.slots[Player.RIGHT_HAND] == "" and World.ground_uids(player.tile).has(uid), "%s: G puts the kit down at the feet" % scheme)
		_press(KEY_F)
		# F sweeps (773): the pack first, the hands last; back to the hand for T.
		var at := Array(player.slot_items).find(uid)
		_check(at >= 0 and World.ground_uids(player.tile).is_empty(), "%s: F picks it up again (slot %d)" % [scheme, at])
		if at >= 0 and at != Player.RIGHT_HAND:
			World.try_transfer(player, player, at, player, Player.RIGHT_HAND)
		var free := Vector2i(-1, -1)
		for direction: Vector2i in World.DIRECTIONS:
			var cell := player.tile + direction * 2
			if World.is_free(player.tile + direction) and World.is_free(cell) and not World._terrain_blocks_step(player.tile, direction, false, false) \
					and not World._terrain_blocks_step(player.tile + direction, direction, false, false):
				free = cell
				break
		World.command(player, "throw", {"cell": [free.x, free.y]})
		_check(World.ground_uids(free).has(uid), "%s: T's command throws it two cells, to %s" % [scheme, free])
		World.items.end(World.take_from_ground(free, World.ground_uids(free).find(uid)), "gone")
	Net.controls = was


func _press(keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.pressed = true
	_main._unhandled_input(key)


func _player() -> Player:
	for entity in World.get_entities():
		if entity is Player and entity.spawned:
			return entity
	return null


## A free body's route (689 amended (5); Jeff: "mouse move directions is
## very unreponsive"): steered straight at the farthest cell in clear line,
## not from centre to centre, so a new click heads its way at once.
func _test_free_pull() -> void:
	print("
== a route's string pulled: straight at the farthest cell in clear line ==")
	var player := _place_player(Vector2i(4, 3))
	_free_start(player)
	var path: Array = []
	for cell: Vector2i in World.walk_path(Vector2i(4, 3), Vector2i(9, 3), player):
		path.append(cell)
	var cells := path.size()
	_main._free_pull(player, path, Vector2(4.4, 3.3))
	_check(cells >= 5 and path.size() == 1 and path[0] == Vector2i(9, 3), "from off its centre: straight at (9, 3) (%d cells to %s)" % [cells, path])


## A route turning round a wall's end through a door (724 amended (2);
## playtest's barrow tour, (15, 27) to (15, 28) to (14, 28): the door's cell
## dropped as passed by a cell short of the next, the body pressed the wall
## between and every re-click planned it back, between (14, 27) and (15, 27)
## for a minute). The test room's west door is south of (4, 12), walled
## beside south of (3, 12): the same turn mirrored.
func _test_free_pull_round_a_wall() -> void:
	print("\n== a route round a wall's end through a door: its door cell kept, walked through ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(4, 12))
	_free_start(player)
	var door := World.door_across(Vector2i(4, 12), Vector2i(0, 1))
	World._set_door(door, false, player)
	var path: Array = [Vector2i(4, 13), Vector2i(3, 13)]
	_main._free_pull(player, path, Vector2(3.6, 12.25))
	_check(path.size() == 2 and path[0] == Vector2i(4, 13),
			"a cell short of (3, 13), the wall between: the door's cell (4, 13) kept (%s)" % [path])
	_place_player(Vector2i(3, 11))
	_free_start(player)
	World._set_door(door, false, player)
	path = []
	for cell: Vector2i in World.walk_path(player.tile, Vector2i(3, 13), player):
		path.append(cell)
	var planned := path.duplicate()
	_main._free["path"] = path
	var cells: Array[Vector2i] = [player.tile]
	for i in 60:
		_free_frames(player, 6)
		if player.tile != cells.back():
			cells.append(player.tile)
		if player.tile == Vector2i(3, 13) and not _walking():
			break
	_check(player.tile == Vector2i(3, 13) and door.is_open() and not _walking(),
			"route %s from (3, 11): the door opened, at (3, 13) by %s" % [planned, cells])
	# 689 amended (8): the body's square stepping across a wall's edge between two walkable cells.
	_check(World._terrain_blocks_step(Vector2i(3, 12), Vector2i(0, 1), true) and World.is_walkable(Vector2i(3, 12))
			and World.is_walkable(Vector2i(3, 13)), "(the wall south of (3, 12), both cells walkable)")
	_check(not Main.body_line_clear(Vector2(3.75, 12.0), Vector2(3.75, 13.0), Vector2i(4, 13), player)
			and Main.body_line_clear(Vector2(4.0, 12.0), Vector2(4.0, 13.0), Vector2i(4, 13), player),
			"a straight way from (3.75, 12.0) south, its square's west half across the wall south of (3, 12): not clear; down the door's middle from (4.0, 12.0): clear")
	_stop_walk()
	World._set_door(door, false, player)
	player.free_view = null
	Net.controls = saved


## Dungeon's crypt walk (maps' d83a5a393): at (40, 10) beside the knight (39, 10), the wall north,
## a click on (30, 8) stood still 20 s. The route went round him (39, 11), but sliding round
## him the body's cell line to the end was clear, the route was pulled to its end, the
## straight way clipped his square and slid it back into the wall's corner, and a route left
## only its end was never planned again. The test room's (3, 11), the wall north at (3, 10),
## a talker who never steps aside at (4, 11): sliding round him at (3.0, 11.6), cell (3, 12),
## the cells' line to (6, 11) is clear but the body's square crosses his (the old pull took
## it in 3666 of 8748 spots and clicks round him); the pull stops short of that now, and
## clicks from there and from the crypt's place, pressed to the wall, walk.
func _test_free_pull_beside_a_talker() -> void:
	print("\n== a click beside one who never makes way, a wall the other side: the body's own way judged ==")
	var saved: String = Net.controls
	Net.controls = "click"
	for entity in World.get_entities():
		if entity.spawned and (entity is Monster or entity is Companion) and World.distance(entity.tile, Vector2i(4, 11)) <= 10:
			World.despawn(entity)
	var player := _place_player(Vector2i(3, 11))
	var talker := EntityFactory.build({"script": "res://sim/monster.gd", "shape": "capsule", "name": "Knight", "tile": Vector2i(4, 11)}) as Monster
	talker.sight_range = 0
	talker.talks = true
	talker.peaceable = true
	talker.acts = false
	_main.add_child(talker)
	_check(World.spawn(talker, Vector2i(4, 11)) and not World.is_walkable(Vector2i(3, 10)),
			"(a talker at peace at (4, 11), the wall north of (3, 11))")
	_check(not Main.body_line_clear(Vector2(3.0, 11.45), Vector2(7.0, 8.0), Vector2i(7, 8), player)
			and Main.body_line_clear(Vector2(4.4, 3.3), Vector2(9.0, 3.0), Vector2i(9, 3), player),
			"body_line_clear: off its centre, the straight way to (7, 8) clips his square; _test_free_pull's open way is clear")
	var sliding := Vector2(3.0, 11.6)
	for goal: Vector2i in [Vector2i(1, 1), Vector2i(6, 1)]:
		var path: Array = World.walk_path(World.free_cell(player, sliding), goal, player)
		var first = path[0] if not path.is_empty() else null
		_main._free_pull(player, path, sliding)
		_check(first == Vector2i(4, 12) and path[0] == first,
				"sliding round him at %s, a click on %s: the route not pulled past %s (the straight way on crosses his square; the route %s)" % [sliding, goal, first, path])
	var pressed := Vector2(3.0, 10.5 + World.FREE_RADIUS)
	for walk: Array in [[pressed, Vector2i(7, 8)], [pressed, Vector2i(3, 3)], [pressed, Vector2i(6, 11)], [sliding, Vector2i(1, 1)], [sliding, Vector2i(6, 1)]]:
		var goal: Vector2i = walk[1]
		_place_player(Vector2i(3, 11))
		_free_start(player)
		player.free_pos = walk[0]
		player.hp = player.max_hp
		_main._free_route(player, goal)
		var start := player.free_pos
		_free_frames(player, 180)
		_check(player.free_pos.distance_to(start) > 1.0 and World.distance(player.tile, goal) < World.distance(Vector2i(3, 11), goal),
				"a click on %s from %s: on its way (at %s, the route %s)" % [goal, start, player.free_pos, _main._free["path"]])
	_stop_walk()
	World.despawn(talker)
	talker.queue_free()
	Net.controls = saved


## 689 amended (12): a player's route takes no diagonal past a link's corner, and a straight way keeps off its square.
func _test_link_corner_kept() -> void:
	print("
== a link's corner: a straight way clipping it is not clear; a player's route takes no diagonal past it (689 amended (12)) ==")
	for entity in World.get_entities():
		if entity.spawned and (entity is Monster or entity is Companion) and World.distance(entity.tile, Vector2i(6, 3)) <= 8:
			World.despawn(entity)
	var player := _place_player(Vector2i(4, 3))
	var link := Vector2i(6, 3)
	var open := true
	for cell: Vector2i in [Vector2i(5, 3), Vector2i(7, 3), Vector2i(8, 3), Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4), Vector2i(8, 4), link]:
		open = open and World.is_walkable(cell) and World.is_free(cell)
	_check(open, "(the cells round (6, 3) open and free)")
	# Under BODY_SAMPLE (0.25) of the square's corner: the samples of 689 amended (11) stepped over it.
	var a := Vector2(4.3, 3.9)
	var b := Vector2(8.0, 3.2)
	_check(Main.body_line_clear(a, b, Vector2i(8, 3), player), "(the way from %s to %s clear with no link)" % [a, b])
	World.fields.link_cells[link] = true
	_check(not Main.body_line_clear(a, b, Vector2i(8, 3), player),
			"a link on (6, 3): the way from %s to %s, clipping its corner, is not clear" % [a, b])
	_check(Main.body_line_clear(Vector2(6.3, 3.2), Vector2(4.0, 4.0), Vector2i(4, 4), player),
			"a body standing on the link (told it is shut) walks off it")
	var mine := World.find_path(Vector2i(5, 3), Vector2i(6, 4), true, player)
	var theirs := World.find_path(Vector2i(5, 3), Vector2i(6, 4), true, null)
	_check(mine.size() == 2 and not mine.has(link),
			"a player's route (5, 3) to (6, 4) goes round the link's corner, not across it: %s" % [mine])
	_check(theirs.size() == 1 and theirs[0] == Vector2i(6, 4), "anyone else's steps the diagonal as before: %s" % [theirs])
	var onto := World.find_path(Vector2i(5, 3), link, true, player)
	_check(onto.size() == 1 and onto[0] == link, "a click on the link still steps onto it: %s" % [onto])
	World.fields.link_cells.erase(link)
	_stop_walk()


## 689 amended (12): a body knocked off its route has the way to the route's head judged too.
func _test_head_judged_after_a_knock() -> void:
	print("\n== a body knocked off its route: the way to the route's head is judged too, never across a link (689 amended (12)) ==")
	for entity in World.get_entities():
		if entity.spawned and (entity is Monster or entity is Companion) and World.distance(entity.tile, Vector2i(6, 3)) <= 8:
			World.despawn(entity)
	var player := _place_player(Vector2i(4, 3))
	var link := Vector2i(6, 3)
	World.fields.link_cells[link] = true
	# Its route west from (5, 3), planned before a knock (a blow, a shove, a throw's landing) set it
	# down at (7.2, 3.3), past the link: straight at (5, 3) from there is straight over (6, 3).
	var at := Vector2(7.2, 3.3)
	var path: Array = [Vector2i(5, 3), Vector2i(4, 3)]
	_main._free_pull(player, path, at)
	var crosses := false
	var leg_from := at
	for cell: Vector2i in path:
		if cell != link and _leg_meets_cell(leg_from, Vector2(cell), link):
			crosses = true
		leg_from = Vector2(cell)
	_check(not path.is_empty() and path.back() == Vector2i(4, 3) and not crosses,
			"its route planned again from where it stands, round the link to (4, 3), no leg over it: %s" % [path])
	var near: Array = [Vector2i(8, 3), Vector2i(9, 3)]
	_main._free_pull(player, near, at)
	_check(near.back() == Vector2i(9, 3) and near.size() <= 2, "a route whose head is beside it is left as it was: %s" % [near])
	World.fields.link_cells.erase(link)
	_stop_walk()


## Whether the centre's straight way from [param a] to [param b] enters [param cell]'s square, looked
## at every 0.01 of a cell (the test's own, so it reads the same with or without the code it judges).
func _leg_meets_cell(a: Vector2, b: Vector2, cell: Vector2i) -> bool:
	var steps := maxi(ceili(a.distance_to(b) / 0.01), 1)
	for t in steps + 1:
		var p := a.lerp(b, float(t) / steps)
		if absf(p.x - cell.x) < 0.5 and absf(p.y - cell.y) < 0.5:
			return true
	return false


## 689 amended (13): a click route is its body's, in its zone; a travel re-making the body drops it.
func _test_route_dropped_on_travel() -> void:
	print("\n== a click route is its body's: a travel (the body re-made) mid-walk leaves no route and no step ==")
	var saved: String = Net.controls
	Net.controls = "click"
	for entity in World.get_entities():
		if entity.spawned and (entity is Monster or entity is Companion) and World.distance(entity.tile, Vector2i(6, 3)) <= 8:
			World.despawn(entity)
	var player := _place_player(Vector2i(4, 3))
	_main._free_route(player, Vector2i(9, 3))
	_free_frames(player, 12)
	_check(_walking() and player.free_pos.x > 4.05, "(walking to (9, 3): at %s, the route %s)" % [player.free_pos, _main._free["path"]])
	var zone := String(player.zone)
	var moved: bool = _main.travel(Net.local_id, zone, "", {}, Vector2i(4, 4))
	var after := _player()
	_check(moved and after != null and after != player and after.tile == Vector2i(4, 4),
			"(moved within %s: a new body at %s)" % [zone, after.tile if after != null else Main.NONE])
	if after == null:
		Net.controls = saved
		return
	var from := after.free_pos
	_free_frames(after, 24)
	_check(not _walking() and after.tile == Vector2i(4, 4) and after.free_pos.distance_to(from) < 0.05,
			"after it, no route and no step: the route %s, the body from %s to %s" % [_main._free["path"], from, after.free_pos])
	_stop_walk()
	Net.controls = saved


## 689 amended (next), with npc's 879 (find_path and World._line_clear never
## step on a level link's cell but as the goal): the free body's own
## straight way (Main.body_line_clear, _free_pull's pulls) keeps off one too,
## or a route stepped round a link was pulled straight back over it and the
## player taken through it mid-walk.
func _test_free_pull_keeps_off_a_link() -> void:
	print("\n== a link beside a straight run: the pulled way keeps off it; a click on the link still reaches it ==")
	var saved: String = Net.controls
	Net.controls = "click"
	for entity in World.get_entities():
		if entity.spawned and (entity is Monster or entity is Companion) and World.distance(entity.tile, Vector2i(6, 3)) <= 8:
			World.despawn(entity)
	# The room's pending respawns held off for this row (put back at its end):
	# a crate broken earlier in the scene came back at (8, 3), on the line,
	# in the steps _place_player waits (maps' landing, 11-16 10:05).
	var pending: Dictionary[int, int] = _main._dead_since.duplicate()
	_main._dead_since.clear()
	var player := _place_player(Vector2i(4, 3))
	for entity in World.get_entities():
		if entity.spawned and entity != player and entity.tile.y in [3, 4] and entity.tile.x >= 4 and entity.tile.x <= 9:
			World.despawn(entity)
	var link := Vector2i(6, 3)
	var from := Vector2(4.4, 3.3)
	var on_line: Array[String] = []
	for entity in World.get_entities():
		if entity.spawned and entity != player and entity.tile.y in [2, 3, 4] and entity.tile.x >= 4 and entity.tile.x <= 9:
			on_line.append("%s at %s" % [entity.name, entity.tile])
	_check(Main.body_line_clear(from, Vector2(9.0, 3.0), Vector2i(9, 3), player),
			"(the open way from %s to (9, 3) clear with no link; bodies near it: %s)" % [from, on_line])
	World.fields.link_cells[link] = true
	_check(not Main.body_line_clear(from, Vector2(9.0, 3.0), Vector2i(9, 3), player),
			"a link on (6, 3): the straight way across it to (9, 3) is not clear")
	_check(Main.body_line_clear(from, Vector2(link), link, player),
			"a click on the link itself: the straight way to it is clear")
	# A route stepped round the link below it, as find_path gives once 879 is in.
	var path: Array = [Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4), Vector2i(8, 3), Vector2i(9, 3)]
	_main._free_pull(player, path, from)
	var crosses := false
	var head: Vector2i = path[0] if not path.is_empty() else Vector2i(9, 3)
	for k in 41:
		crosses = crosses or Vector2i(from.lerp(Vector2(head), k / 40.0).round()) == link
	_check(not path.is_empty() and not crosses and path.back() == Vector2i(9, 3),
			"the route round it pulled no further than its own way allows: the head %s, the straight way on never over (6, 3) (the route %s)" % [head, path])
	World.fields.link_cells.erase(link)
	_stop_walk()
	for slot: int in pending:
		_main._dead_since[slot] = pending[slot]
	Net.controls = saved


## 724 amended (4) (Jeff: "walking around looks like skipping"; physics'
## drawn walk stood 45 s short of a click's end someone held, and 90 s
## against another's square): the server stands the body off a held
## cell's square, 0.8 from its centre head on and farther aslant, where the
## old centre check (under 0.8) never counted him, so the route walked on
## the spot till he moved. Now, with the holder a talker at peace, a foe
## (FOE_GAP) and another player: the route's own end held ends the walk
## beside it at once; a cell on the way held is gone round (another player
## waited for FREE_BLOCKED_SECONDS, standing), never stood against longer.
func _test_free_route_held() -> void:
	print("\n== a click route met by one holding a cell on it: never a walk on the spot ==")
	var saved: String = Net.controls
	Net.controls = "click"
	for entity in World.get_entities():
		if entity.spawned and (entity is Monster or entity is Companion) and World.distance(entity.tile, Vector2i(7, 3)) <= 10:
			World.despawn(entity)
	var pets_out := _own_companion_out(Vector2i(7, 3))  # 705 amended (3): out for the whole row, wherever she is, put back after.
	var player := _place_player(Vector2i(3, 3))
	var holder := _held_body("talker", Vector2i(8, 3))
	_check(_main._free_body_ahead(player, Vector2(7.2, 3.0), Vector2(1, 0)) == holder
			and _main._free_body_ahead(player, Vector2(8.8, 2.74), Vector2(-1, 0)) == holder,
			"pressed on his square head on (7.2, 3.0) and aslant (8.8, 2.74), centres 0.8 and 0.84 apart: he is in the way")
	_check(_main._free_body_ahead(player, Vector2(6.0, 3.0), Vector2(1, 0)) == null
			and _main._free_body_ahead(player, Vector2(7.2, 3.0), Vector2(-1, 0)) == null,
			"a cell short, or walking away from him: not in the way")
	# Brushed in passing (his square beside the route, not on it): walked on, no stand.
	_main._free["path"] = [Vector2i(8, 2), Vector2i(9, 2)]
	_check(not _main._free_blocked(player, Vector2(7.2, 2.0), Vector2(1, 0), _main._free["path"]),
			"walking by along the row beside his: not blocked")
	World.despawn(holder)
	holder.queue_free()
	# 724 amended (6) (voice's landing, net_test phase 3: two head-on on a row
	# both planned round by one side, then both stepped aside): a route pulled
	# to a far point (_free_pull) has no cell between, and another player on
	# the straight way there is in the way, waited for to step his own right.
	holder = _held_body("player", Vector2i(8, 3))
	_main._free["path"] = [Vector2i(11, 3)]
	var met: bool = _main._free_blocked(player, Vector2(7.2, 3.0), Vector2(1, 0), _main._free["path"])
	_check(met and _main._free.get("block_wait", false),
			"a route pulled to (11, 3), another player head on at (8, 3): in the way, waited for (blocked %s)" % met)
	World.despawn(holder)
	holder.queue_free()
	# 724 amended (7) (voice's landing again, net_test phase 3: Fay's walk from
	# (11, 2) to (5, 12) past Chest1 (10, 3) stepped right twice and was given
	# up): one who never steps aside beside a route pulled aslant, on the
	# straight way's first cell but on none of the route's, is not in its way;
	# the backstop has any that truly stops it. (6) went round him.
	_place_player(Vector2i(7, 3))
	_free_start(player)
	holder = _held_body("talker", Vector2i(6, 4))
	_main._free["path"] = [Vector2i(1, 13)]
	var aslant: bool = _main._free_blocked(player, Vector2(6.8, 3.2), Vector2(1, 13) - Vector2(6.8, 3.2), _main._free["path"])
	_check(not aslant and _main._free["path"] == [Vector2i(1, 13)],
			"a route pulled aslant to (1, 13) from (6.8, 3.2), a talker beside it on (6, 4): walked on, the route kept (blocked %s, route %s)" % [aslant, _main._free["path"]])
	World.despawn(holder)
	holder.queue_free()
	for kind in ["talker", "foe", "player"]:
		# The route's own end held (a person stood on the cell clicked).
		_place_player(Vector2i(3, 3))
		_free_start(player)
		_main._free_route(player, Vector2i(8, 3))
		holder = _held_body(kind, Vector2i(8, 3))
		_own_companion_out(Vector2i(7, 3), pets_out)
		var walk := _held_walk(player, 240)
		_check(not _walking() and World.distance(player.tile, Vector2i(8, 3)) == 1 and walk["stall"] <= 0.3,
				"%s on the cell clicked (8, 3): the walk ends beside it at %s, stood against it %.1f s (at most 0.3)" % [kind, player.free_pos, walk["stall"]])
		World.despawn(holder)
		holder.queue_free()
		# A cell on the way held: gone round, on to the end.
		_place_player(Vector2i(3, 3))
		_free_start(player)
		_main._free_route(player, Vector2i(11, 3))
		var planned: Array = (_main._free["path"] as Array).duplicate()
		var on_it: Vector2i = planned[3] if planned.size() > 4 else Main.NONE
		holder = _held_body(kind, on_it)
		_own_companion_out(Vector2i(7, 3), pets_out)
		walk = _held_walk(player, 600, Vector2i(11, 3))
		var most := Main.FREE_BLOCKED_SECONDS + 0.15 if kind == "player" else 0.3
		_check(walk["arrived"] and walk["stall"] <= most and walk["jog"] <= 0.1,
				"%s on %s, the 4th cell of the route %s to (11, 3): gone round, at %s, stood against it %.1f s (at most %.2f), on the spot %.1f s (at most 0.1)" % [kind, on_it, planned, player.free_pos, walk["stall"], most, walk["jog"]])
		World.despawn(holder)
		holder.queue_free()
	_own_companion_back(pets_out)
	_stop_walk()
	Net.controls = saved


## 724 amended (4), the passages (the coordinator's; two-cell passages are
## the map rule): in the test room's dead-end passage, x 20 and 21 from row
## 20 down to 30, one who never steps aside on the route's cell is passed on
## the passage's other cell; with both cells held there is no way round, so
## the body stands at once (never a walk on the spot, nor stepping across
## to press the second and back) and the walk is given up at
## FREE_GIVE_UP_SECONDS.
func _test_free_route_passage() -> void:
	print("\n== a holder in a two-cell passage: passed on its other cell; both cells held: stood at once, given up ==")
	var saved: String = Net.controls
	Net.controls = "click"
	for entity in World.get_entities():
		if entity.spawned and (entity is Monster or entity is Companion) and World.distance(entity.tile, Vector2i(20, 25)) <= 12:
			World.despawn(entity)
	var player := _place_player(Vector2i(20, 19))
	_free_start(player)
	_main._free_route(player, Vector2i(20, 29))
	var planned: Array = (_main._free["path"] as Array).duplicate()
	var on_it := Main.NONE
	for cell: Vector2i in planned:
		if cell.y == 24:
			on_it = cell
	var holder := _held_body("talker", on_it)
	var walk := _held_walk(player, 600, Vector2i(20, 29))
	_check(walk["arrived"] and walk["stall"] <= 0.3 and walk["jog"] <= 0.1,
			"a talker on %s in the passage, the route %s: passed on its other cell, at %s, stood %.1f s (at most 0.3), on the spot %.1f s" % [on_it, planned, player.free_pos, walk["stall"], walk["jog"]])
	World.despawn(holder)
	holder.queue_free()
	_place_player(Vector2i(20, 19))
	_free_start(player)
	_main._free_route(player, Vector2i(20, 29))
	planned = (_main._free["path"] as Array).duplicate()
	for cell: Vector2i in planned:
		if cell.y == 24:
			on_it = cell
	var beside := Vector2i(41 - on_it.x, 24)
	holder = _held_body("talker", on_it)
	var second := _held_body("talker", beside)
	walk = _held_walk(player, 480)
	var given_up := float(walk["ended"]) / World.TICK_RATE
	_check(not _walking() and walk["jog"] <= 0.1 and walk["ended"] > 0 and given_up <= 1.5 + Main.FREE_GIVE_UP_SECONDS
			and player.free_pos.y < 23.5,
			"both cells of the passage held, %s and %s: stood at once at %s (on the spot %.1f s, at most 0.1), the walk given up %.1f s in (the way there and %.1f)" % [on_it, beside, player.free_pos, walk["jog"], given_up, Main.FREE_GIVE_UP_SECONDS])
	World.despawn(holder)
	holder.queue_free()
	World.despawn(second)
	second.queue_free()
	_stop_walk()
	Net.controls = saved


## 724 amended (6) (voice's landing, net_test phase 3): two players head on
## in the two-cell passage (x 20 and 21), each on a route pulled straight to
## the far end of column 20 (_free_pull), the other standing on it between.
## Each client decides alone from where the other stands, so each side is
## walked here in turn against the other held: going south (its right, x 19,
## the wall) the body stands and waits; going north (its right, x 21, open) it
## steps across. One sidestep in all. On 5605063a2 neither counted the other
## in the way (no cell between on a pulled route) and the backstop planned
## both round by x 21: two.
func _test_free_head_on_pulled() -> void:
	print("\n== two players head on, routes pulled straight: one steps its own right, the other waits ==")
	var saved: String = Net.controls
	Net.controls = "click"
	for entity in World.get_entities():
		if entity.spawned and (entity is Monster or entity is Companion) and World.distance(entity.tile, Vector2i(20, 25)) <= 12:
			World.despawn(entity)
	var stepped := 0
	for side: Array in [[Vector2i(20, 21), Vector2i(20, 29), "south"], [Vector2i(20, 27), Vector2i(20, 20), "north"]]:
		var player := _place_player(side[0])
		_free_start(player)
		_main._free_route(player, side[1])
		_main._free["path"] = [side[1]]  # Pulled straight to its end, as _free_pull leaves it.
		var holder := _held_body("player", Vector2i(20, 24))
		var widest := 0.0
		for i in 90:  # 1.5 s
			if i % 6 == 0:
				# The passage holds only the two (his companion, brought back
				# beside him, stood on (21, 25) and shut the right: a first run).
				for cell_y in range(19, 31):
					for cell_x: int in [20, 21]:
						var occupant := World.get_entity_at(Vector2i(cell_x, cell_y))
						if occupant != null and occupant != player and occupant != holder:
							World.despawn(occupant)
			player.free_allowance = World.FREE_COMMANDS_PER_SECOND
			_main._free_drive(1.0 / 60.0)
			if i % 6 == 5:
				World.step()
			widest = maxf(widest, player.free_pos.x - 20.0)
		var across := widest > 0.4
		if across:
			stepped += 1
		var want_across: bool = side[2] == "north"
		_check(across == want_across,
				"going %s from %s on a route pulled to %s, the other on (20, 24): %s (furthest off column 20: %.2f; at %s)" % [side[2], side[0], side[1],
				"stepped across to x 21" if across else "stood, its right the wall", widest, player.free_pos])
		World.despawn(holder)
		holder.queue_free()
	_check(stepped == 1, "head on in the passage: %d of the two stepped aside (want 1)" % stepped)
	_stop_walk()
	Net.controls = saved


## 724 amended (5), a chest clicked from afar (the coordinator's order
## after the stall landing): one steps onto the cell beside it the walk was
## making for; the walk goes on to another free cell beside it, where the
## chest is in reach, never ending a step short beside the one on its cell.
## With the chest's every side held, it ends beside the one in the way.
func _test_free_beside_again() -> void:
	print("\n== a chest clicked from afar, its cell beside it taken on the way: another cell beside it ==")
	var saved: String = Net.controls
	Net.controls = "click"
	for entity in World.get_entities():
		if entity.spawned and (entity is Monster or entity is Companion) and World.distance(entity.tile, Vector2i(9, 3)) <= 10:
			World.despawn(entity)
	var pets_out := _own_companion_out(Vector2i(9, 3))  # 705 amended (3): out for the whole row, wherever she is, put back after.
	var player := _place_player(Vector2i(3, 3))
	_free_start(player)
	var occupant := World.get_entity_at(Vector2i(10, 3))
	if occupant != null:
		World.despawn(occupant)
	var chest := _main._spawn({"script": "res://sim/chest.gd", "name": "BesideChest", "tile": Vector2i(10, 3)}) as Chest
	_main._open_pack(player, chest)
	var planned: Array = (_main._free["path"] as Array).duplicate()
	var end: Vector2i = planned.back() if not planned.is_empty() else Main.NONE
	var holder := _held_body("talker", end)
	_own_companion_out(Vector2i(9, 3), pets_out)
	var walk := _held_walk(player, 480)
	_check(_main._pack_wanted == chest and not _walking() and player.tile != end and World.reaches(player, chest)
			and walk["stall"] <= 0.3 and walk["jog"] <= 0.1,
			"a talker on %s, the route's end beside the chest at (10, 3): walked on to %s (%s), the chest in reach %s, stood %.1f s (at most 0.3), on the spot %.1f s" % [end, player.tile, player.free_pos, World.reaches(player, chest), walk["stall"], walk["jog"]])
	World.despawn(holder)
	holder.queue_free()
	# Every free side of it held but the one walked for: ends beside him.
	_place_player(Vector2i(3, 3))
	_free_start(player)
	_main._open_pack(player, chest)
	planned = (_main._free["path"] as Array).duplicate()
	end = planned.back() if not planned.is_empty() else Main.NONE
	var others: Array = []
	for direction in World.DIRECTIONS:
		var cell: Vector2i = chest.tile + direction
		if cell != end and World.is_free(cell):
			others.append(_held_body("talker", cell))
	holder = _held_body("talker", end)
	_own_companion_out(Vector2i(9, 3), pets_out)
	walk = _held_walk(player, 480)
	_check(not _walking() and World.distance(player.tile, end) == 1 and walk["stall"] <= 0.3 and walk["jog"] <= 0.1,
			"the chest's every side held (%d): the walk ends beside the one on %s at %s, stood %.1f s, on the spot %.1f s" % [others.size() + 1, end, player.free_pos, walk["stall"], walk["jog"]])
	for body: GridEntity in others + [holder]:
		World.despawn(body)
		body.queue_free()
	World.despawn(chest)
	chest.queue_free()
	_main._pack_wanted = null
	_own_companion_back(pets_out)
	_stop_walk()
	Net.controls = saved


## 689 amended (9), the backstop: a route the planner never made, which
## neither 724's body check nor body_line_clear knows is shut (it says its
## next step is open), pressed on the spot no longer than
## FREE_NO_HEADWAY_SECONDS and a tick: planned again from where it stands
## when there is a way (the wall south of (3, 12), the door beside it), else
## ended standing (the cell north of (3, 11) is no floor) within a second.
func _test_free_no_headway() -> void:
	print("\n== a click route making no headway, whatever stops it: planned again once, else ended standing ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(3, 12))
	_free_start(player)
	_main._free.erase("replanned")
	_main._free["path"] = [Vector2i(3, 13)]  # Straight through the wall south of (3, 12).
	var walk := _held_walk(player, 600, Vector2i(3, 13))
	var most := 0.6  # FREE_NO_HEADWAY_SECONDS (0.4) and two ticks; a number, so the old code's run compiles.
	_check(walk["arrived"] and walk["stall"] <= most,
			"a route across the wall south of (3, 12): planned again by the door, at (3, 13) (%s), pressed %.1f s (at most %.1f)" % [player.free_pos, walk["stall"], most])
	player = _place_player(Vector2i(3, 11))
	_free_start(player)
	_main._free.erase("replanned")
	_main._free["path"] = [Vector2i(3, 10)]  # No floor: no plan reaches it.
	walk = _held_walk(player, 60)
	_check(not _walking() and player.free_pos.distance_to(Vector2(3, 11)) < 0.5,
			"a route to (3, 10), no floor: ended within a second, standing at %s (the route %s)" % [player.free_pos, _main._free["path"]])
	_stop_walk()
	Net.controls = saved


## A body holding [param cell] for _test_free_route_held: a talker at
## peace, a foe that stands still, or another player.
func _held_body(kind: String, cell: Vector2i) -> GridEntity:
	var occupant := World.get_entity_at(cell)
	if occupant != null:
		World.despawn(occupant)
	if kind == "player":
		return _main._spawn({"script": "res://sim/player.gd", "shape": "capsule", "name": "Cyl", "tile": cell, "peer": 77, "label": "Cyl"})
	var body := EntityFactory.build({"script": "res://sim/monster.gd", "shape": "capsule", "name": "Holder", "tile": cell}) as Monster
	body.sight_range = 0
	body.acts = false
	if kind == "talker":
		body.talks = true
		body.peaceable = true
	_main.add_child(body)
	World.spawn(body, cell)
	return body


## 705 amended (3) (the coordinator's ruling): the players' companions (Main's own) taken out of a row that walks as
## if none were near, wherever they are: moved 12 cells or more off its walk and held there, not acting, till the row
## ends ([companion, cell, acted] added to [param out], for _own_companion_back). Called again before each of the row's
## walks: one brought back meanwhile (downed in an earlier row, brought back by the healer, set down behind him) is taken
## out too. The rows' own clearing takes one only within 10 cells of their walk at their start; she came back in during
## the row (since she is set down behind him, she came back on his way round). Moved, not despawned: a despawn drops her
## from Main's own records, which later rows read.
func _own_companion_out(walk: Vector2i, out := []) -> Array:
	for value: Variant in _main._companions.values():
		if not value is Companion or not is_instance_valid(value) or not (value as Companion).spawned:
			continue
		var pet: Companion = value
		if out.any(func(each: Array) -> bool: return each[0] == pet):
			continue
		var away := Main.NONE
		for y in range(0, 40):
			for x in range(0, 40):
				var at := Vector2i(x, y)
				if away == Main.NONE and World.distance(at, walk) >= 12 and World.is_walkable(at) and World.is_free(at):
					away = at
		out.append([pet, pet.tile, pet.acts])
		pet.acts = false
		if away != Main.NONE:
			World._relocate(pet, away)
	return out


## The companions _own_companion_out moved, back on their cells (the nearest free if taken) and acting as they did.
func _own_companion_back(out: Array) -> void:
	for each: Array in out:
		var pet: Companion = each[0]
		var cell: Vector2i = each[1]
		if is_instance_valid(pet) and pet.spawned:
			World._relocate(pet, cell if World.is_free(cell) else _main._nearest_free(cell))
			pet.acts = each[2]


## The click route walked up to [param frames] frames (to [param cell], if
## given): {"stall": the longest it stood still with its route still on,
## in seconds, by the sim's ticks; "jog": the longest it sent a way and
## did not move (a walk on the spot), likewise; "arrived": on [param cell]'s
## centre; "ended": the tick its route ended, -1 if it never did}.
func _held_walk(player: Player, frames: int, cell := Main.NONE) -> Dictionary:
	var longest := 0
	var run := 0
	var jog := 0
	var jogging := 0
	var ended := -1
	var start := World.tick
	var last := player.free_pos
	var own: Variant = _main._free_own(player)  # FreeNet.Own (its open way: the walk sent).
	for i in frames:
		player.free_allowance = World.FREE_COMMANDS_PER_SECOND
		_main._free_drive(1.0 / 60.0)
		if i % 6 == 5:
			World.step()
			var still := player.free_pos.distance_to(last) < 0.01
			run = run + 1 if _walking() and still else 0
			longest = maxi(longest, run)
			jogging = jogging + 1 if still and own != null and own.open_intent != Vector2.ZERO else 0
			jog = maxi(jog, jogging)
			if ended < 0 and not _walking():
				ended = World.tick - start
			last = player.free_pos
		if cell != Main.NONE and player.tile == cell and player.free_pos.distance_to(Vector2(cell)) < 0.06:
			return {"stall": float(longest) / World.TICK_RATE, "jog": float(jog) / World.TICK_RATE, "arrived": true, "ended": ended}
	return {"stall": float(longest) / World.TICK_RATE, "jog": float(jog) / World.TICK_RATE, "arrived": false, "ended": ended}


## A click route with his own companion standing on it (playtest's barrow
## tour: 724's step aside took her for a body in the way, walled her, planned
## back, and he paced between two cells for 30 to 90 s): his body passes
## through her (688), so the route walks on through, never stepping aside or
## back.
func _test_free_route_own_companion() -> void:
	print("\n== a click route through his own companion: walked on through, no step aside ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(4, 3))
	_free_start(player)
	for cell in [Vector2i(6, 3), Vector2i(8, 3)]:
		var occupant := World.get_entity_at(cell)
		if occupant != null:
			World.despawn(occupant)
	var pet := EntityFactory.build({"script": "res://sim/companion.gd", "shape": "capsule", "name": "Garrow", "props": {"max_hp": 10}}) as Companion
	pet.acts = false
	add_child(pet)
	World.spawn(pet, Vector2i(6, 3))
	pet.keeper = player
	_check(_main._free_body_ahead(player, Vector2(5.4, 3), Vector2(1, 0)) == null, "she is no body in his way")
	# Stood against her a second, the route's next cell hers (planned before
	# she stepped onto it, as following him she does): 724's count never
	# starts, so no step aside, no plan round her, no giving up.
	var path: Array = [Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3)]
	var planned := path.duplicate()
	_main._free["path"] = path
	var changed := 0
	for i in World.TICK_RATE:
		World.tick += 1
		if _main._free_blocked(player, Vector2(5.4, 3), Vector2(0.6, 0), _main._free["path"]):
			changed += 1
	_check(changed == 0 and _main._free["path"] == planned and not _main._free.has("blocked_since"),
			"a second still against her: the route %s kept, never stepped aside or given up (%d changes)" % [_main._free["path"], changed])
	# And walked: on through her to (8, 3), never stepping back past her.
	_place_player(Vector2i(4, 3))
	_free_start(player)
	path = [Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3)]
	_main._free["path"] = path
	var xs: Array[float] = []
	for i in 40:
		_free_frames(player, 6)
		xs.append(player.free_pos.x)
		if player.tile == Vector2i(8, 3) and not _walking():
			break
	var back := 0
	for i in range(1, xs.size()):
		if xs[i] < xs[i - 1] - 0.01 and xs[i - 1] < 7.5:  # Not the end's settle on (8, 3).
			back += 1
	_check(player.tile == Vector2i(8, 3) and not _walking() and back == 0 and not _main._free.get("sidestepped", false),
			"a route through her at (6, 3) walked to (8, 3), never a step back nor aside (%d; at %s)" % [back, player.free_pos])
	_stop_walk()
	World.despawn(pet)
	pet.queue_free()
	player.free_view = null
	Net.controls = saved


## A click on a creature with a free body (697, ui's side; Jeff: "quite
## choppy"): the order holds (combat's side), the client walks the body a
## cell from it, and the server strikes.
func _test_free_chase() -> void:
	print("
== a click on an imp with a free body: walked to it, then struck ==")
	var player := _place_player(Vector2i(4, 3))
	_free_start(player)
	var occupant := World.get_entity_at(Vector2i(9, 3))
	if occupant != null and occupant != player:
		World.despawn(occupant)  # A crate an earlier walk pushed there (its route round the room's fire, 707 amended (2)).
	var imp := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule",
		"name": "ChaseImp", "tile": Vector2i(9, 3), "props": {"mass": 40.0}}) as Monster
	imp.sight_range = 0
	var hp := imp.hp
	# Whole and standing, whatever an earlier test left (a downing or a stun holds a free body).
	player.hp = player.max_hp
	player.stunned_until_tick = 0
	player.downed_until = 0
	player.down_until = 0
	player.free_halt_until = 0
	_free_frames(player, 2)
	World.command_attack(player, imp)
	_main._free_chase_start(player, imp)
	var frames := 0
	while frames < 400 and imp.hp == hp:
		_free_frames(player, 6)
		frames += 6
	var settle := 0
	while settle < 30 and _main._free["chase"] != null:  # Its view catches up with where it was stopped for the blow.
		_free_frames(player, 2)
		settle += 2
	_check(imp.hp < hp and player.free_pos.distance_to(World.body_centre(imp)) <= World.reach_limit(player) and _main._free["chase"] == null,
			"walked into reach (699: the centres within %.1f) and struck (%d -> %d, at %s, %d frames, the chase over %d after)" % [World.reach_limit(player), hp, imp.hp, player.free_pos, frames, settle])
	_main._free_chase_start(player, imp)
	_main._move_click(player, Vector2i(4, 3))
	_check(_main._free["chase"] == null, "a click elsewhere: the chase given up")
	World.despawn(imp)
	player.free_view = null


## 699 amended (3): a chase holds at the edge of a live told line, never
## walking her into it; spent, it goes on. In the red already, it goes on;
## a plain click-walk is never held.
func _test_free_chase_hold() -> void:
	print("
== a chase holds at a told line's edge, then goes on (699 amended (3)) ==")
	var player := _place_player(Vector2i(4, 3))
	_free_start(player)
	for cell: Vector2i in [Vector2i(9, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3)]:
		var occupant := World.get_entity_at(cell)
		if occupant != null and occupant != player:
			World.despawn(occupant)
	var imp := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule",
		"name": "HoldImp", "tile": Vector2i(9, 3), "props": {"mass": 40.0}}) as Monster
	imp.sight_range = 0
	var hp := imp.hp
	player.hp = player.max_hp
	player.stunned_until_tick = 0
	player.downed_until = 0
	player.down_until = 0
	player.free_halt_until = 0
	_free_frames(player, 2)
	# His told line west of him, between them (as a lunge's "telegraph" message has it).
	var tell := 990001
	_main.telegraphs[tell] = {"id": tell, "source": str(imp.get_path()), "kind": "lunge",
		"cells": [[6, 3], [7, 3], [8, 3]], "lands_tick": World.tick + 9999}
	World.command_attack(player, imp)
	_main._free_chase_start(player, imp)
	var entered := false
	for i in 40:
		_free_frames(player, 6)
		if _main.told_cells().has(World.struck_cell(player)):
			entered = true  # By the strike's own cell (699 amended (5)).
	_check(not entered and _main._free.get("chase_held", false) and imp.hp == hp and _main._free["chase"] != null,
			"chasing, she stops short of his told line and holds (at %s, held %s, the chase on)" % [player.free_pos, _main._free.get("chase_held", false)])
	# At the edge, not a cell short: the line starts at x 5.5 (6.0 less half a
	# cell) by the strike's rule (699 amended (5)); the hold looks 0.3 ahead.
	_check(World.struck_cell(player) == Vector2i(5, 3) and player.free_pos.x > 5.15,
			"held at the line's edge, a route in the open its goal alone (at %s, route %s)" % [player.free_pos, _main._free["path"]])
	_check(player.facing == Vector2i(1, 0), "holding, she faces him (facing %s)" % player.facing)
	print("held: order %s, %d ticks since it was given (FREE_CHASE_TICKS %d)" % [player.action_order, World.tick - player.action_tick, Player.FREE_CHASE_TICKS])
	_main.telegraphs.erase(tell)
	var frames := 0
	while frames < 400 and imp.hp == hp:
		_free_frames(player, 6)
		frames += 6
	_check(imp.hp < hp, "the tell spent, the chase goes on and strikes (%d -> %d, %d frames)" % [hp, imp.hp, frames])
	# In the red already: the chase is never held.
	_place_player(Vector2i(4, 3))
	_free_start(player)
	player.free_halt_until = 0
	_free_frames(player, 2)
	_main.telegraphs[tell] = {"id": tell, "source": str(imp.get_path()), "kind": "lunge",
		"cells": [[4, 3], [5, 3], [6, 3], [7, 3], [8, 3]], "lands_tick": World.tick + 9999}
	var from := player.free_pos
	World.command_attack(player, imp)
	_main._free_chase_start(player, imp)
	_free_frames(player, 60)
	_check(not _main._free.get("chase_held", false) and player.free_pos.x > from.x + 0.5,
			"standing in his told line, the chase walks on, never held (%s -> %s)" % [from, player.free_pos])
	_main._free["chase"] = null
	_main._free["path"] = []
	# 699 amended (5): "outside the red" by the strike's own cell. Her centre at x 5.55 lies in (6, 3)
	# by World.struck_cell's rule and still on her held (5, 3) by free_cell's (0.5 + 0.1 hysteresis):
	# a blow at (6, 3) strikes her there, so she is in the red and never held there; from 5.3, the
	# strike's edge at 5.5 lies 0.2 ahead, so she is held (free_cell's 5.6 is past the look).
	_place_player(Vector2i(5, 3))
	_free_start(player)
	_main.telegraphs[tell] = {"id": tell, "source": str(imp.get_path()), "kind": "lunge",
		"cells": [[6, 3], [7, 3], [8, 3]], "lands_tick": World.tick + 9999}
	World.command_attack(player, imp)
	_main._free_chase_start(player, imp)
	_main._free["chase"] = imp
	_main._free["path"] = [Vector2i(9, 3)]
	var between := Vector2(5.55, 3.0)
	var in_red: bool = World.free_cell(player, between) == Vector2i(5, 3) and World.struck_cell_at(between) == Vector2i(6, 3) and not _main._free_chase_holds(player, between)
	_check(in_red, "her centre at 5.55: in his told cell by the strike's rule (free_cell still (5, 3)): in the red, never held there (699 amended (5))")
	_check(_main._free_chase_holds(player, Vector2(5.3, 3.0)), "at 5.3, the strike's edge 0.2 ahead: held (699 amended (5))")
	_main.telegraphs.erase(tell)
	_main._free["chase"] = null
	_main._free["path"] = []
	_main._free["chase_held"] = false
	# A plain click-walk onto a told cell: walked, never held.
	_place_player(Vector2i(4, 5))
	_free_start(player)
	_main.telegraphs[tell] = {"id": tell, "source": str(imp.get_path()), "kind": "lunge",
		"cells": [[6, 5], [7, 5]], "lands_tick": World.tick + 9999}
	_main._move_click(player, Vector2i(6, 5))
	var reached := _free_frames(player, 240, Vector2i(6, 5))
	_check(reached, "a click-walk onto a told cell walks there, never held (at %s)" % player.free_pos)
	_main.telegraphs.erase(tell)
	_stop_walk()
	World.despawn(imp)
	player.free_view = null


## 697 amended (1) (TASK 36): a strike's chase stays armed in reach till her blow is seen. Thrown out
## of reach before it (a charge that lands: the playtest tour's great bear), it waits while she is
## held, then goes back and strikes, once; her own click, the foe gone or her downing ends it. Its
## order is sent again two cells off or nearer before the server's give-up, and a route given up
## behind a body is planned again.
func _test_free_chase_thrown() -> void:
	print("\n== 697 amended (1): thrown before her blow, the chase waits, goes back and strikes once ==")
	var player := _player()
	var tally := {"hits": 0}
	var on_damaged := func(_entity: GridEntity, _amount: int, source: GridEntity, cause: StringName) -> void:
		if source == player and cause == &"attack":
			tally["hits"] += 1
	World.entity_damaged.connect(on_damaged)
	# Thrown before her blow is ready (the tour's case): the charge lands as it comes into her reach.
	var imp := _chase_thrown_setup("ThrownImp")
	player.next_attack_tick = World.tick + 12
	World.rush(imp, Vector2(-1, 0), 6, {"blow": {"impulse": 140.0}})
	var landed := -1
	var landed_on := Main.NONE
	var dropped := -1
	var oldest := 0
	var struck_at := -1
	for frame in 600:
		_free_frames(player, 1)
		if frame % 6 == 5:
			World.step()
		if landed < 0 and player.tile.x <= 2:
			landed = World.tick
			landed_on = player.tile
		if tally["hits"] == 0 and _main._free["chase"] == null and dropped < 0:
			dropped = World.tick
		if player.action_order == GridEntity.Order.ATTACK:
			oldest = maxi(oldest, World.tick - player.action_tick)
		if tally["hits"] > 0 and struck_at < 0:
			struck_at = World.tick
		if struck_at >= 0 and World.tick > struck_at + 20:
			break
	_check(landed >= 0 and dropped < 0 and struck_at >= 0 and struck_at - landed <= 4 * World.TICK_RATE,
			"thrown to %s at tick %d, the chase on through it (dropped %d), back and struck at tick %d (%.1f s after)" % [
			landed_on, landed, dropped, struck_at, (struck_at - landed) / float(World.TICK_RATE)])
	_check(oldest <= Player.FREE_CHASE_TICKS and tally["hits"] == 1 and _main._free["chase"] == null and player.action_order == GridEntity.Order.NONE,
			"its order never older than the server's give-up (%d of %d ticks); one blow (%d), the chase over after it" % [oldest, Player.FREE_CHASE_TICKS, tally["hits"]])
	_chase_thrown_clear(imp)
	# Thrown, then her own click elsewhere: given up, no blow.
	tally["hits"] = 0
	imp = _chase_thrown_setup("ClickedAwayImp")
	player.next_attack_tick = World.tick + 12
	World.rush(imp, Vector2(-1, 0), 6, {"blow": {"impulse": 140.0}})
	while World.tick < 200000 and player.tile.x > 2:
		_free_frames(player, 6)
	_main._move_click(player, player.tile + Vector2i(0, 1))
	_free_frames(player, 300)
	_check(_main._free["chase"] == null and tally["hits"] == 0, "thrown, then a click of hers elsewhere: the chase given up, no blow (%d)" % tally["hits"])
	_chase_thrown_clear(imp)
	# Her blow first, then thrown: the chase over at her blow, nothing after the throw.
	tally["hits"] = 0
	imp = _chase_thrown_setup("StruckFirstImp")
	World.rush(imp, Vector2(-1, 0), 6, {"blow": {"impulse": 140.0}})
	_free_frames(player, 360)
	_check(tally["hits"] == 1 and _main._free["chase"] == null and player.tile.x <= 2,
			"her blow first, then thrown to %s: one blow (%d), no chase after it" % [player.tile, tally["hits"]])
	_chase_thrown_clear(imp)
	# Thrown, the foe gone while she is held: over.
	tally["hits"] = 0
	imp = _chase_thrown_setup("GoneImp")
	player.next_attack_tick = World.tick + 12
	World.rush(imp, Vector2(-1, 0), 6, {"blow": {"impulse": 140.0}})
	while World.tick < 200000 and player.tile.x > 2:
		_free_frames(player, 6)
	World.despawn(imp)
	_free_frames(player, 2)
	_check(_main._free["chase"] == null, "thrown, the foe gone while she is held: the chase over")
	_main._free["chase"] = null
	player.free_view = null
	# Armed in reach, her blow not ready: it stands armed, then strikes once; downed while armed: over.
	tally["hits"] = 0
	imp = _chase_thrown_setup("ArmedImp", Vector2i(6, 3), 30)
	var armed_on := false
	for i in 120:
		_free_frames(player, 1)
		if i % 6 == 5:
			World.step()
		armed_on = armed_on or (_main._free.get("chase_armed", false) and _main._free["chase"] != null and tally["hits"] == 0)
	_free_frames(player, 300)
	_check(armed_on and tally["hits"] == 1 and _main._free["chase"] == null,
			"in reach before her blow is ready: armed, standing (%s), then one blow (%d), the chase over" % [armed_on, tally["hits"]])
	_chase_thrown_clear(imp)
	imp = _chase_thrown_setup("DownedImp", Vector2i(6, 3), 200)
	for i in 120:
		_free_frames(player, 1)
		if i % 6 == 5:
			World.step()
	var was_armed: bool = _main._free.get("chase_armed", false) and _main._free["chase"] != null
	player.downed_until = World.tick + 50
	_free_frames(player, 2)
	_check(was_armed and _main._free["chase"] == null, "armed in reach, then downed: the chase over (armed before: %s)" % was_armed)
	player.downed_until = 0
	_chase_thrown_clear(imp)
	# Two cells off and out of reach (a hold at a told line's edge, a body between): its order sent again
	# before the server's give-up, never sooner than FREE_CHASE_KEEP_TICKS.
	imp = _chase_thrown_setup("KeptImp", Vector2i(6, 3), 200)
	var at := Vector2(6.0 - (World.reach_limit(player) + 0.3), 3.0)
	var apart := World.distance(World.free_cell(player, at), imp.tile)
	_main._free["chase_armed"] = false
	_main._free["chase_sent_tick"] = World.tick - 5
	player.action_tick = World.tick - 5
	_main._free_chase(player, at)
	var early := player.action_tick
	_main._free["chase_sent_tick"] = World.tick - Main.FREE_CHASE_KEEP_TICKS
	_main._free_chase(player, at)
	_check(apart <= 2 and early == World.tick - 5 and player.action_tick == World.tick and player.action_order == GridEntity.Order.ATTACK,
			"%d cells off, out of reach: not sent again at 5 ticks, sent again at %d (inside the server's %d)" % [apart, Main.FREE_CHASE_KEEP_TICKS, Player.FREE_CHASE_TICKS])
	# A route given up behind a body (_free_blocked empties it, the foe still): planned again.
	_main._free["path"] = []
	_main._free["chase_tile"] = imp.tile
	_main._free["chase_planned"] = World.tick
	_main._free_chase(player, at)
	var kept_empty := (_main._free["path"] as Array).is_empty()
	_main._free["chase_planned"] = World.tick - Main.FREE_CHASE_REPLAN_TICKS
	_main._free_chase(player, at)
	_check(kept_empty and not (_main._free["path"] as Array).is_empty(),
			"a route given up behind a body: planned again after %d ticks, not at once (%s)" % [Main.FREE_CHASE_REPLAN_TICKS, _main._free["path"]])
	_chase_thrown_clear(imp)
	World.entity_damaged.disconnect(on_damaged)


## 697 amended (1), the coordinator's mends (A) and (B), with a winding weapon (the battle axe, 6
## ticks): a wind-up begun does not end the chase, her swing does (landed or at the air, both
## raising GridEntity.swung, relayed to her peer by _net_swung); one given up by a knock, a throw or
## a stagger leaves the blow owed, struck once she can act. In reach no order is sent while a told
## cell is on her or her body is held, nor for FREE_CHASE_GRACE_TICKS after.
func _test_free_chase_wind_up() -> void:
	print("\n== 697 amended (1): a wind-up given up leaves the blow owed; in reach, no order inside the grace ==")
	var player := _player()
	var kept_uid := World.take_item(player, player, Player.RIGHT_HAND) if not str(player.slots[Player.RIGHT_HAND]).is_empty() else 0
	World.put_item(player, player, Player.RIGHT_HAND, World.items.mint("battle_axe", "built"))
	var tally := {"hits": 0, "swings": 0, "winds": 0, "sends": []}
	var on_damaged := func(_entity: GridEntity, _amount: int, source: GridEntity, cause: StringName) -> void:
		if source == player and cause == &"attack":
			tally["hits"] += 1
	var on_swung := func(_direction: Vector2i) -> void:
		tally["swings"] += 1
	var on_winding := func(_direction: Vector2i, ticks: int) -> void:
		if ticks > 0:
			tally["winds"] += 1
	World.entity_damaged.connect(on_damaged)
	player.swung.connect(on_swung)
	player.winding.connect(on_winding)
	# In reach: one wind-up, one blow, the chase over at its landing, nothing sent after.
	var imp := _chase_wind_up_begin(tally, "WoundImp")
	var swung_at := _chase_watch(player, tally, 300)
	var after := (tally["sends"] as Array).filter(func(t: int) -> bool: return t > swung_at)
	_check(tally["winds"] == 1 and tally["swings"] == 1 and tally["hits"] == 1 and _main._free["chase"] == null and after.is_empty(),
			"in reach with the axe: %d wind-up, %d swing, %d blow, the chase over at it (tick %d), sent after it: %s" % [tally["winds"], tally["swings"], tally["hits"], swung_at, after])
	_chase_thrown_clear(imp)
	# Wound up, the foe gone out of reach before it lands: a swing at the air, swung raised, over.
	imp = _chase_wind_up_begin(tally, "WhiffImp")
	_chase_watch_till(player, tally, func() -> bool: return tally["winds"] > 0, 120)
	World._relocate(imp, Vector2i(9, 3))
	swung_at = _chase_watch(player, tally, 120)
	after = (tally["sends"] as Array).filter(func(t: int) -> bool: return t > swung_at)
	_check(tally["winds"] == 1 and tally["swings"] == 1 and tally["hits"] == 0 and _main._free["chase"] == null and after.is_empty(),
			"wound up, the foe stepped off: whiffed, %d swing raised, %d blow, the chase over, sent after it: %s" % [tally["swings"], tally["hits"], after])
	_chase_thrown_clear(imp)
	# Thrown mid wind-up: given up, owed; back in and struck once.
	imp = _chase_wind_up_begin(tally, "ThrownWindImp")
	_chase_watch_till(player, tally, func() -> bool: return tally["winds"] > 0, 120)
	World.rush(imp, Vector2(-1, 0), 6, {"blow": {"impulse": 140.0}})
	var thrown_to := Main.NONE
	for i in 100:
		_chase_watch(player, tally, 6)
		if thrown_to == Main.NONE and player.tile.x <= 3:
			thrown_to = player.tile
		if tally["hits"] > 0:
			break
	_chase_watch(player, tally, 60)
	_check(thrown_to != Main.NONE and tally["hits"] >= 1 and tally["winds"] == 2 and tally["swings"] == 1 and _main._free["chase"] == null,
			"thrown mid wind-up to %s: given up, back in, wound up again (%d) and struck once (%d blow, %d swing)" % [thrown_to, tally["winds"], tally["hits"], tally["swings"]])
	_chase_thrown_clear(imp)
	# Staggered in reach mid wind-up: given up, owed; struck once after the stagger and the grace.
	imp = _chase_wind_up_begin(tally, "StaggeredImp")
	_chase_watch_till(player, tally, func() -> bool: return tally["winds"] > 0, 120)
	var stun_at := World.tick
	tally["sends"] = []
	World._stun_for(player, 10)
	var stun_end := player.stunned_until_tick
	_chase_watch(player, tally, 360)
	var early := (tally["sends"] as Array).filter(func(t: int) -> bool: return t >= stun_at and t < stun_end + Main.FREE_CHASE_GRACE_TICKS)
	_check(tally["swings"] == 1 and tally["hits"] >= 1 and tally["winds"] == 2 and _main._free["chase"] == null and early.is_empty(),
			"staggered in reach mid wind-up: struck once (%d), wound up again (%d), nothing sent before the stagger's end and the grace (%s, end %d)" % [tally["hits"], tally["winds"], early, stun_end])
	_chase_thrown_clear(imp)
	# Armed under a told cell past FREE_CHASE_KEEP_TICKS (her blow held, as 942's hold holds it): nothing
	# sent under it; the tell ends and her blow goes the same tick; nothing sent inside the grace; one blow.
	imp = _chase_wind_up_begin(tally, "ToldImp", 400)
	var tell := 990002
	_chase_watch_till(player, tally, func() -> bool: return _main._free.get("chase_armed", false), 120)
	var cell := World.struck_cell(player)
	_main.telegraphs[tell] = {"id": tell, "source": str(imp.get_path()), "kind": "lunge", "cells": [[cell.x, cell.y]], "lands_tick": World.tick + 9999}
	tally["sends"] = []
	_chase_watch(player, tally, (Main.FREE_CHASE_KEEP_TICKS + 10) * 6)
	var under := (tally["sends"] as Array).duplicate()
	_main.telegraphs.erase(tell)
	var ended := World.tick
	player.next_attack_tick = World.tick
	_chase_watch(player, tally, 180)
	var inside := (tally["sends"] as Array).filter(func(t: int) -> bool: return t < ended + Main.FREE_CHASE_GRACE_TICKS)
	_check(under.is_empty() and inside.is_empty() and tally["swings"] == 1 and tally["hits"] >= 1 and _main._free["chase"] == null,
			"armed under a told cell %d ticks: sent under it %s, inside the grace %s, %d blow" % [Main.FREE_CHASE_KEEP_TICKS + 10, under, inside, tally["hits"]])
	_chase_thrown_clear(imp)
	# Held in reach past FREE_CHASE_KEEP_TICKS (a stagger): nothing sent while held nor inside the grace,
	# and one blow (the server keeps her order through the stagger and lets it go after: none is needed).
	# Its keep then passed, a resend after the grace would be the order's second: none while her blow is seen.
	imp = _chase_wind_up_begin(tally, "HeldImp", 400)
	_chase_watch_till(player, tally, func() -> bool: return _main._free.get("chase_armed", false), 120)
	World._stun_for(player, Main.FREE_CHASE_KEEP_TICKS + 10)
	stun_end = player.stunned_until_tick
	player.next_attack_tick = World.tick
	tally["sends"] = []
	_chase_watch(player, tally, (Main.FREE_CHASE_KEEP_TICKS + 40) * 6)
	early = (tally["sends"] as Array).filter(func(t: int) -> bool: return t < stun_end + Main.FREE_CHASE_GRACE_TICKS)
	_check(early.is_empty() and (tally["sends"] as Array).size() <= 1 and tally["swings"] == 1 and tally["hits"] >= 1 and _main._free["chase"] == null,
			"held in reach %d ticks: sent while held or inside the grace %s, sent in all %s, %d swing, the chase over" % [Main.FREE_CHASE_KEEP_TICKS + 10, early, tally["sends"], tally["swings"]])
	_chase_thrown_clear(imp)
	World.entity_damaged.disconnect(on_damaged)
	player.swung.disconnect(on_swung)
	player.winding.disconnect(on_winding)
	World.items.end(World.take_item(player, player, Player.RIGHT_HAND), "gone")
	if kept_uid != 0:
		World.put_item(player, player, Player.RIGHT_HAND, kept_uid)


func _test_free_chase_bent() -> void:
	print("
== 697 amended (1): a chase whose own step the server drops its order on strikes once in reach, after the grace ==")
	# A still body in her way bends the route more than World.WIND_UP_KEEP_ANGLE off the way to the foe: the
	# server drops her order on that step (World._free_drop_order), as playtest's chase699 runs did beside the
	# great bear. Before this the chase stood armed in reach till FREE_CHASE_KEEP_TICKS (main: no blow at all).
	var player := _player()
	for blocker: Vector2i in [Vector2i(8, 3), Vector2i(7, 3)]:
		player = _place_player(Vector2i(4, 3))
		_main._own_wind["until"] = 0
		_free_start(player)
		for cell: Vector2i in [Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3), Vector2i(9, 3), Vector2i(6, 2), Vector2i(7, 2),
				Vector2i(8, 2), Vector2i(6, 4), Vector2i(7, 4), Vector2i(8, 4)]:
			var occupant := World.get_entity_at(cell)
			if occupant != null and occupant != player:
				World.despawn(occupant)
		var imp := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "BentImp", "tile": Vector2i(9, 3),
			"props": {"mass": 400.0}}) as Monster
		var block := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "BlockImp", "tile": blocker,
			"props": {"mass": 400.0}}) as Monster
		imp.sight_range = 0
		block.sight_range = 0
		player.hp = player.max_hp
		player.stamina = player.max_stamina
		player.stunned_until_tick = 0
		player.free_halt_until = 0
		player.next_attack_tick = 0
		var swings := [0]
		var on_swung := func(_d: Vector2i) -> void:
			swings[0] += 1
		player.swung.connect(on_swung)
		_free_frames(player, 2)
		World.command_attack(player, imp)
		_main._free_chase_start(player, imp)
		var gone := -1
		var owed := false
		var armed := -1
		var struck := -1
		var sent := int(_main._free.get("chase_sent_tick", -1))
		var sends: Array = []
		for frame in 600:
			_free_frames(player, 1)
			if frame % 6 == 5:
				World.step()
			if gone < 0 and swings[0] == 0 and player.action_order == GridEntity.Order.NONE and player.wind_up.is_empty():
				gone = World.tick
			owed = owed or _main._free.get("chase_owed", false)
			if armed < 0 and _main._free.get("chase_armed", false):
				armed = World.tick
			if struck < 0 and swings[0] > 0:
				struck = World.tick
			if _main._free.get("chase") != null and int(_main._free.get("chase_sent_tick", -1)) != sent:
				sent = int(_main._free["chase_sent_tick"])
				sends.append(sent)
			if struck >= 0 and World.tick > struck + 40:
				break
		player.swung.disconnect(on_swung)
		if blocker == Vector2i(8, 3):
			# Her step 25 degrees off the way to the foe by her client's measure, over 30 by the server's (her place
			# there behind): dropped on the server; owed, and sent again in reach after the grace.
			_check(gone >= 0 and owed and armed >= 0 and struck >= 0 and struck - armed <= Main.FREE_CHASE_GRACE_TICKS + 4 and swings[0] == 1 and _main._free["chase"] == null,
					"a body at %s in her way: her order dropped on her own step (tick %d), owed %s, armed at %d, struck at %d (%d ticks after), %d swing, the chase over" % [
					blocker, gone, owed, armed, struck, struck - armed, swings[0]])
		else:
			# Her step 27 degrees off by her client's measure, under 30 by the server's: taken as dropped (inside
			# FREE_CHASE_DROP_MARGIN), but the server kept it and struck; nothing was sent, her blow seen first: one swing.
			_check(gone < 0 and owed and struck >= 0 and sends.is_empty() and swings[0] == 1 and _main._free["chase"] == null,
					"a body at %s in her way, her step inside the margin: owed %s, the server kept its order (dropped %d), struck at %d, sent %s, %d swing, the chase over" % [
					blocker, owed, gone, struck, sends, swings[0]])
		for each: Monster in [imp, block]:
			if is_instance_valid(each) and each.spawned:
				World.despawn(each)
		_main._free["chase"] = null
		_main._free["path"] = []
		player.action_order = GridEntity.Order.NONE
		player.free_view = null
		_wait_free(player)


## 697 amended (2): armed in reach with her order dropped unseen, under a foe's tells laid on her cell 10
## ticks of every 14 (the digger's stab, combat's fight-endings probe): with fists, a blow 942 never holds,
## the order goes again after FREE_CHASE_KEEP_TICKS and strikes once. Before, every tell put the resend off
## FREE_CHASE_GRACE_TICKS more, and no blow came while the tells went on.
func _test_free_chase_told() -> void:
	print("\n== 697 amended (2): a dropped order under a foe's steady tells is sent again, with fists ==")
	var player := _place_player(Vector2i(4, 3))
	_main._own_wind["until"] = 0
	_free_start(player)
	for cell: Vector2i in [Vector2i(5, 3), Vector2i(6, 3), Vector2i(5, 2), Vector2i(5, 4)]:
		var occupant := World.get_entity_at(cell)
		if occupant != null and occupant != player:
			World.despawn(occupant)
	var imp := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "ToldImp", "tile": Vector2i(5, 3),
		"props": {"mass": 400.0}}) as Monster
	imp.sight_range = 0
	player.hp = player.max_hp
	player.stamina = player.max_stamina
	player.stunned_until_tick = 0
	player.free_halt_until = 0
	player.next_attack_tick = 0
	var swings := [0]
	var on_swung := func(_d: Vector2i) -> void:
		swings[0] += 1
	player.swung.connect(on_swung)
	_free_frames(player, 2)
	World.command_attack(player, imp)
	_main._free_chase_start(player, imp)
	player._clear_action()  # Dropped unseen (as her keys' last step or a bent route's drops it on the server).
	var start := World.tick
	var told_at := -100
	var tells := 0
	var on_her := 0
	var struck := -1
	for frame in 720:
		if frame % 6 == 0 and World.tick - told_at >= 14:
			told_at = World.tick
			if World.telegraph(imp, "stab", Telegraph.line(imp.tile, Vector2(-1, 0), 2.0), 10) > 0:
				tells += 1
		_free_frames(player, 1)
		if frame % 6 == 5:
			World.step()
			if _main.told_cells().has(World.struck_cell(player)):
				on_her += 1
		if struck < 0 and swings[0] > 0:
			struck = World.tick
		if struck >= 0 and World.tick > struck + 20:
			break
	player.swung.disconnect(on_swung)
	_check(tells >= 3 and on_her >= 20 and struck >= 0 and struck - start <= Main.FREE_CHASE_KEEP_TICKS + Main.FREE_CHASE_GRACE_TICKS + 4
			and swings[0] == 1 and _main._free["chase"] == null,
			"armed in reach, her order dropped, %d tells on her cell (%d ticks told of %d): struck at %d ticks (%d swing), the chase over" % [
			tells, on_her, World.tick - start, struck - start if struck >= 0 else -1, swings[0]])
	if is_instance_valid(imp) and imp.spawned:
		World.despawn(imp)
	_main._free["chase"] = null
	_main._free["path"] = []
	player.action_order = GridEntity.Order.NONE
	player.free_view = null
	_wait_free(player)


## A chase with the axe on a heavy foe at (6, 3), in reach after a step; [param ready_in] ticks
## before her blow may begin. The tally zeroed.
func _chase_wind_up_begin(tally: Dictionary, name: String, ready_in := 0) -> Monster:
	tally["hits"] = 0
	tally["swings"] = 0
	tally["winds"] = 0
	tally["sends"] = []
	var imp := _chase_thrown_setup(name, Vector2i(6, 3), ready_in)
	var player := _player()
	print("%s: me at %s (%s), stamina %d, move %d attack %d halt %d tick %d, order %s" % [name, player.free_pos, player.tile, player.stamina,
			player.next_move_tick, player.next_attack_tick, player.free_halt_until, World.tick, player.action_order])
	_main._free["chase_sent_tick"] = World.tick
	(tally["sends"] as Array).append(World.tick)
	tally["sent"] = World.tick
	return imp


## [param frames] frames of the chase, World stepped each sixth; each order the chase sends noted
## (its tick) in [param tally]'s sends. The tick of her first swing seen, or -1.
func _chase_watch(player: Player, tally: Dictionary, frames: int) -> int:
	var swung_at := -1
	var swings: int = tally["swings"]
	for i in frames:
		_free_frames(player, 1)
		if i % 6 == 5:
			World.step()
		var sent := int(_main._free.get("chase_sent_tick", -1))
		if _main._free.get("chase") != null and sent != int(tally.get("sent", -1)):
			tally["sent"] = sent
			(tally["sends"] as Array).append(sent)
		if swung_at < 0 and int(tally["swings"]) > swings:
			swung_at = World.tick
	return swung_at


func _chase_watch_till(player: Player, tally: Dictionary, done: Callable, frames: int) -> void:
	for i in frames:
		if done.call():
			return
		_chase_watch(player, tally, 1)
		if i % 6 == 5:
			World.step()


## A chase on a heavy foe ([param at], 400 kg, still) begun from (4, 3), two frames' walk under way.
func _chase_thrown_setup(name: String, at := Vector2i(9, 3), ready_in := 0) -> Monster:
	var player := _place_player(Vector2i(4, 3))
	# The view's hold on a walk toward her own wind-up's foe (Main._wind_up_held) runs on the wall clock, and the
	# test outruns it: a wind-up a row ago would hold this row's walk to the foe.
	_main._own_wind["until"] = 0
	_free_start(player)
	for cell: Vector2i in [Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3), Vector2i(9, 3)]:
		var occupant := World.get_entity_at(cell)
		if occupant != null and occupant != player:
			World.despawn(occupant)
	var imp := _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule",
		"name": name, "tile": at, "props": {"mass": 400.0}}) as Monster
	imp.sight_range = 0
	player.hp = player.max_hp
	player.stamina = player.max_stamina
	player.stunned_until_tick = 0
	player.downed_until = 0
	player.down_until = 0
	player.free_halt_until = 0
	player.next_attack_tick = World.tick + ready_in
	_free_frames(player, 2)
	World.command_attack(player, imp)
	_main._free_chase_start(player, imp)
	_free_frames(player, 12)
	return imp


func _chase_thrown_clear(imp: Monster) -> void:
	var player := _player()
	if is_instance_valid(imp) and imp.spawned:
		World.despawn(imp)
	_main._free["chase"] = null
	_main._free["path"] = []
	player.action_order = GridEntity.Order.NONE
	player.next_attack_tick = 0
	player.free_view = null
	_wait_free(player)


## Guide under free walk (695, ui's side): her route ("guide_route" in the
## world message) is walked as a click's; his own click takes over and tells
## the server once (the "guide" command's stop "moved"); an empty path ends
## it; another zone's is not ours.
func _test_guide_route() -> void:
	print("
== she leads a free body: her route walked, his click takes over and says so once ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(4, 3))
	_free_start(player)
	var stops := {"n": 0}
	var on_command := func(_entity: GridEntity, command_name: String, args: Dictionary) -> void:
		if command_name == "guide" and args.get("stop") == "moved":
			stops["n"] += 1
	World.command_received.connect(on_command)
	_free_frames(player, 2)
	var zone := String(player.zone)
	_main._on_message("world", {"full": false, "guide_route": {"companion": "Pip", "zone": "elsewhere", "path": [[5, 3]]}})
	_check(not _main._free.get("guided", false), "another zone's route: not taken")
	var path: Array = []
	for at: Vector2i in World.walk_path(player.tile, Vector2i(8, 3), player):
		path.append([at.x, at.y])
	_main._on_message("world", {"full": false, "guide_route": {"companion": "Pip", "zone": zone, "path": path}})
	var arrived := _free_frames(player, 300, Vector2i(8, 3))
	_check(arrived and _main._free.get("guided", false), "her route walked to her heel, (8, 3) (at %s)" % player.free_pos)
	_main._on_message("world", {"full": false, "guide_route": {"companion": "Pip", "zone": zone, "path": [[7, 3], [6, 3]]}})
	_main._test_holding = true
	_main._move_click(player, Vector2i(8, 5))
	_main._test_holding = false
	_main._move_click(player, Vector2i(8, 6))
	_check(stops["n"] == 1 and not _main._free.get("guided", false), "his click took over: the server told once (%d)" % stops["n"])
	_free_frames(player, 300, Vector2i(8, 6))
	_main._on_message("world", {"full": false, "guide_route": {"companion": "Pip", "zone": zone, "path": [[7, 6]]}})
	_main._on_message("world", {"full": false, "guide_route": {"companion": "Pip", "zone": zone, "path": []}})
	_check(not _main._free.get("guided", false) and (_main._free["path"] as Array).is_empty(), "an empty path: her lead over, nothing left to walk")
	World.command_received.disconnect(on_command)
	player.free_view = null
	Net.controls = saved


## The host's player, moved to [param tile] with nothing queued.
## Free movement (decision 689; Jeff on the prototype: "left click has to
## be held down to move. wasn't one click enough before?"): one click and
## let go walks the whole route to its cell; a new click on the way goes
## there instead.
func _test_free_click() -> void:
	print("
== a free body: one click let go walks to its cell; a new click redirects ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(4, 3))
	_free_start(player)
	_main._test_holding = true
	_main._move_click(player, Vector2i(9, 6))
	_free_frames(player, 3)
	_main._test_holding = false  # Let go at once: a click, not a hold.
	var arrived := _free_frames(player, 300, Vector2i(9, 6))
	_check(arrived, "one click let go: walked to (9, 6) (at %s, %s)" % [player.tile, player.free_pos])
	_main._test_holding = true
	_main._move_click(player, Vector2i(4, 3))
	_free_frames(player, 3)
	_main._test_holding = false
	_free_frames(player, 30)
	var midway := player.free_pos
	_main._move_click(player, Vector2i(9, 3))
	arrived = _free_frames(player, 300, Vector2i(9, 3))
	_check(midway.distance_to(Vector2(9, 6)) > 0.5 and arrived,
			"a new click on the way (left (9, 6) for %s): went to (9, 3) instead (at %s)" % [midway, player.free_pos])
	_main._move_click(player, Vector2i(4, 3))
	_free_frames(player, 20)
	var own: Variant = player.free_view
	var was: Vector2 = own.shown(player)
	_main._move_click(player, Vector2i(was.round()))  # The cell it is drawn in, as a player clicks it.
	_free_frames(player, 2)
	var stopped_at: Vector2 = own.shown(player)
	_free_frames(player, 30)
	_check(stopped_at.distance_to(was) < 0.15 and own.shown(player).distance_to(stopped_at) < 0.01,
			"a click on its own cell mid-walk: stopped where it stood (from %s: went on %.2f, then %.3f)" % [
			was, stopped_at.distance_to(was), own.shown(player).distance_to(stopped_at)])
	player.free_view = null
	Net.controls = saved


## 689 amended (15) (TASK 41): a click's last cell never passes its
## centre in one frame. Four cells east by click on a clear strip, the client's own frames of 1/60 to 0.48 s (each command held
## min(dt, 0.1) s, as Main._free_drive holds it), at a walk, a run (a speed buff of 0.5) and a crouch: with the
## frame given (_free_onto_centre) and without it (main's slowing, clampf(d * 4, 0.2, 1) alone). Main's passed
## the centre in every frame of 0.1 s and over and walked back (and turned round: World._free_glide faces any
## intent). Now: no step back, no turn, on the centre (within the route's own 0.05) and the route ended, the
## last cell's frames beside main's; at 1/60 s frames the last cell's intents are main's, number for number;
## and Main._free_drive gives _free_intent its frame (a 0.25 s run through it steps back none).
func _test_free_onto_centre() -> void:
	print("\n== a click's last cell: on its centre, never past it, at any frame length (689 amended (15)) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var rows: Array[String] = []
	var faults: Array[String] = []
	for pace: String in ["walk", "run", "crouch"]:
		for dt: float in [1.0 / 60.0, 0.05, 0.1, 0.25, 0.48]:
			var now := _onto_centre_walk(pace, dt, true)
			var was := _onto_centre_walk(pace, dt, false)
			rows.append("%s %.3f: last cell %d frames (main %d), off %.3f (main %.3f), back %d turned %d (main %d, %d)" % [pace, dt,
				now["last"], was["last"], now["off"], was["off"], now["backs"], now["turns"], was["backs"], was["turns"]])
			if not now["ended"] or float(now["off"]) > 0.05 or int(now["backs"]) > 0 or int(now["turns"]) > 0:
				faults.append("%s %.3f: ended %s off %.3f back %d turned %d" % [pace, dt, now["ended"], now["off"], now["backs"], now["turns"]])
			if dt < 0.02 and now["intents"] != was["intents"]:
				faults.append("%s at 1/60 s: the last cell's intents %s, main's %s" % [pace, now["intents"], was["intents"]])
	var driven := _onto_centre_walk("walk", 0.25, true, true)
	print("  (from %s: %s; through _free_drive at 0.25 s: back %d, turned %d, off %.3f)" % [driven["from"], "; ".join(rows), driven["backs"], driven["turns"], driven["off"]])
	_check(driven["from"] != Main.NONE and faults.is_empty(), "every pace and frame: on the centre, the route ended, never a step back nor a turn; at 1/60 s main's own intents (%s)" % [
		"; ".join(faults) if not faults.is_empty() else "all"])
	_check(driven["ended"] and int(driven["backs"]) == 0 and int(driven["turns"]) == 0 and float(driven["off"]) <= 0.05,
		"Main._free_drive gives _free_intent its frame: at 0.25 s frames no step back (%d), no turn (%d)" % [driven["backs"], driven["turns"]])
	Net.controls = saved


## One of _test_free_onto_centre's walks: four cells east by click on _onto_centre_from's strip at [param pace], frames of
## [param dt] s, the frame given to _free_intent when [param capped] (else main's slowing), or the whole of
## Main._free_drive when [param drive]. {from: the strip's start (_onto_centre_from), last: the frames the last cell took, off: how far off its centre he
## ended, ended: the route empty, backs: ticks his centre went back west, turns: ticks he faced other than
## east, intents: the last cell's intents, each to 1/1000}.
func _onto_centre_walk(pace: String, dt: float, capped: bool, drive := false) -> Dictionary:
	var out := {"last": 0, "off": 0.0, "ended": false, "backs": 0, "turns": 0, "intents": [], "from": _onto_centre_from()}
	if out["from"] == Main.NONE:
		return out
	var from: Vector2i = out["from"]
	var to := from + Vector2i(4, 0)
	var player := _place_player(from)
	_kill_monsters()
	_free_start(player)
	player.free_view = null
	player.facing = Vector2i(1, 0)
	player.crouched = pace == "crouch"
	player.buffs.erase("speed")
	if pace == "run":
		World.add_buff(player, "speed", 0.5, 100000)
	var own: Variant = _main._free_own(player)
	_main._free_route(player, to)
	_main._free["held"] = false
	var clock := 0.0
	var next_tick := World.TICK_DT
	var last_x := player.free_pos.x
	for i in 1200:
		var path: Array = _main._free["path"]
		if path.is_empty() and own.pending.is_empty():
			out["ended"] = true
			break
		var held := minf(dt, 0.1)
		player.free_allowance = World.FREE_COMMANDS_PER_SECOND
		if path.size() == 1:
			out["last"] += 1
		if drive:
			_main._free_drive(dt)
		else:
			var intent: Vector2 = _main._wind_up_held(player, _main._free_intent(player, own, held if capped else 0.0))
			if path.size() == 1 and not (_main._free["path"] as Array).is_empty():
				(out["intents"] as Array).append(Vector2(snappedf(intent.x, 0.001), snappedf(intent.y, 0.001)))
			var commands: Array[Dictionary] = own.hold(player, intent, held)
			if not commands.is_empty():
				World.take_free(player, commands)
		clock += dt
		while clock >= next_tick:
			World.step()
			next_tick += World.TICK_DT
			if player.free_pos.x < last_x - 0.0005:
				out["backs"] += 1
			if player.facing != Vector2i(1, 0):
				out["turns"] += 1
			last_x = player.free_pos.x
	for i in 5:
		World.step()
		if player.free_pos.x < last_x - 0.0005:
			out["backs"] += 1
		last_x = player.free_pos.x
	out["off"] = player.free_pos.distance_to(Vector2(to))
	player.crouched = false
	player.buffs.erase("speed")
	player.free_view = null
	_stop_walk()
	return out


## 689 amended (16) (TASK 41): a click's last cell judged where his commands put him, not where he is drawn. A
## player's own 12 ms frames with one long frame in 25 (0.1, 0.25 and 0.48 s, at each of 25 places in the walk, so one
## falls at every point of it), four cells east by click on a clear strip, through Main._free_drive: the long frame is
## a hitch (FreeNet.Own.hold, 688 amended (15)), drawn out behind his commanded body. On 689 amended (15) alone the route,
## judged at the drawn point, walked on with base on the centre, and its cut made a back intent of 1/127: back commands
## in 15, 11 and 15 of 25 walks, the server turning him in 15, 11 and 10. Now: no back command, no turn, the server's
## body never past the centre, and every walk ends.
func _test_free_hitch_arrival() -> void:
	print("\n== a hitch as he comes onto a click's last cell: no command back, no turn, never past the centre (689 amended (16)) ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var rows: Array[String] = []
	var bad := 0
	for long_s: float in [0.1, 0.25, 0.48]:
		var sum := {"back_cmds": 0, "turns": 0, "past": 0.0, "not_ended": 0, "walks": 0}
		for phase in 25:
			var r := _hitch_walk(long_s, phase)
			sum["walks"] += 1
			sum["back_cmds"] += 1 if int(r["back_cmds"]) > 0 else 0
			sum["turns"] += 1 if int(r["turns"]) > 0 else 0
			sum["past"] = maxf(float(sum["past"]), float(r["past"]))
			sum["not_ended"] += 0 if r["ended"] else 1
		rows.append("%.2f s: back commands in %d of %d walks, turned in %d, the server's body at most %.3f past the centre, %d not ended" % [
			long_s, sum["back_cmds"], sum["walks"], sum["turns"], sum["past"], sum["not_ended"]])
		if int(sum["back_cmds"]) > 0 or int(sum["turns"]) > 0 or float(sum["past"]) > 0.002 or int(sum["not_ended"]) > 0 or int(sum["walks"]) != 25:
			bad += 1
	print("  (%s)" % ["; ".join(rows)])
	_check(bad == 0, "a hitch of 0.1, 0.25 or 0.48 s anywhere in a click walk: no command back, no turn, the server never past the centre, every walk ended (%s)" % ["; ".join(rows)])
	Net.controls = saved


## One walk of _test_free_hitch_arrival: 12 ms frames through Main._free_drive, frame [param phase] of every 25 lasting
## [param long_s] s, the commands taken at once. {back_cmds, turns, past (the server's body past the centre), ended}.
func _hitch_walk(long_s: float, phase: int) -> Dictionary:
	var out := {"back_cmds": 0, "turns": 0, "past": 0.0, "ended": false}
	var from := _onto_centre_from()
	if from == Main.NONE:
		return out
	var to := from + Vector2i(4, 0)
	var player := _place_player(from)
	_kill_monsters()
	_free_start(player)
	player.free_view = null
	player.facing = Vector2i(1, 0)
	player.buffs.erase("speed")
	var own: Variant = _main._free_own(player)
	_main._free_route(player, to)
	_main._free["held"] = false
	var clock := 0.0
	var next_tick := World.TICK_DT
	for i in 2400:
		if (_main._free["path"] as Array).is_empty() and own.pending.is_empty():
			out["ended"] = true
			break
		var dt := long_s if i % 25 == phase else 0.012
		player.free_allowance = World.FREE_COMMANDS_PER_SECOND
		var before := player.free_inputs.size()
		_main._free_drive(dt)
		for k in range(before, player.free_inputs.size()):
			if (player.free_inputs[k]["intent"] as Vector2).x < -0.001:
				out["back_cmds"] += 1
		clock += dt
		while clock >= next_tick:
			World.step()
			next_tick += World.TICK_DT
			if player.facing != Vector2i(1, 0):
				out["turns"] += 1
			out["past"] = maxf(float(out["past"]), player.free_pos.x - float(to.x))
	for k in 5:
		World.step()
		if player.facing != Vector2i(1, 0):
			out["turns"] += 1
	player.free_view = null
	_stop_walk()
	return out


## A clear strip for _onto_centre_walk: the west end of 5 cells east by 3 rows, every cell walkable and free
## (but for the player and his companion, whom he walks through), no door's: nothing to press or go round.
## Main.NONE if the room has none.
func _onto_centre_from() -> Vector2i:
	var doors := Companion.door_cells()
	for y in range(-2, 40):
		for x in range(-2, 40):
			var ok := true
			for dx in 5:
				for dy in range(-1, 2):
					var at := Vector2i(x + dx, y + dy)
					var there := World.get_entity_at(at)
					if not World.is_walkable(at) or doors.has(at) or World.is_burning(at) or not (there == null or there is Player or there is Companion):
						ok = false
			if ok:
				return Vector2i(x, y)
	return Main.NONE

## A click route into a crate presses only with the walk that touches it,
## then waits to see it move (while commands are pending, and
## Main.FREE_PRESS_WAIT_SECONDS), so no way sent while the shift is on its
## way shoves it again (net_test under load: Crate1 pushed twice, ticks 9
## and 12). Here the host's shift is seen at once: one click on the crate's
## cell, shifted one cell, the body on its old cell. And, the shift not
## heard (lag): a wait from the touch, however long, then one frame's press.
func _test_free_press_once() -> void:
	print("\n== a click route into a crate presses once, then waits to see it move ==")
	var saved: String = Net.controls
	Net.controls = "click"
	var player := _place_player(Vector2i(4, 3))
	_free_start(player)
	for cell in [Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3)]:
		var occupant := World.get_entity_at(cell)
		if occupant != null:
			World.despawn(occupant)
	var crate := EntityFactory.build(Level.CRATE.duplicate(true).merged({"name": "PressCrate"}))
	add_child(crate)
	World.spawn(crate, Vector2i(6, 3))
	var moves: Array[Vector2i] = []
	var on_moved := func(entity: GridEntity, _from: Vector2i, to: Vector2i) -> void:
		if entity == crate:
			moves.append(to)
	World.entity_moved.connect(on_moved)
	_main._move_click(player, Vector2i(6, 3))
	var arrived := _free_frames(player, 300, Vector2i(6, 3))
	_free_frames(player, 60)
	World.entity_moved.disconnect(on_moved)
	_check(arrived and moves == [Vector2i(7, 3)] and crate.tile == Vector2i(7, 3),
			"one click on the crate's cell: shifted once, to (7, 3), the body on (6, 3) (moves %s, at %s)" % [moves, player.free_pos])
	# Unheard: against it on (7, 3), the route's next cell its cell. Wall
	# time (a held server holds the client's ticks).
	_stop_walk()
	_main._free.erase("pressed")
	var against := Vector2(7, 3) - Vector2(0.5 + World.FREE_RADIUS, 0.0)
	var wait_ms := int(Main.FREE_PRESS_WAIT_SECONDS * 1000.0)
	var t := 1000
	var seen: Array[String] = []
	var at_ms := func(ms: int, pending: bool, where := against) -> void:
		seen.append("%d%s:%s" % [ms - t, "p" if pending else "", "wait" if _main._free_press_waits(where, Vector2i(7, 3), pending, ms) else "go"])
	at_ms.call(t, true, against + Vector2(-0.05, 0.0))  # Not touching yet: walks on.
	at_ms.call(t + 16, true)  # Touched: the walk here was the press; waits at once.
	at_ms.call(t + 5000, true)  # A held server: still pending, still waits.
	at_ms.call(t + 5001, false)  # All heard, the crate still there: the grace begins.
	at_ms.call(t + 5001 + wait_ms - 1, false)
	at_ms.call(t + 5001 + wait_ms, false)  # Past it: one frame's press.
	at_ms.call(t + 5017 + wait_ms, true)  # Its command closed, pending: waits again.
	var want: Array[String] = ["0p:go", "16p:wait", "5000p:wait", "5001:wait", "%d:wait" % (5000 + wait_ms), "%d:go" % (5001 + wait_ms), "%dp:wait" % (5017 + wait_ms)]
	_check(seen == want, "the shift unheard: a wait from the touch however long the server holds, then once heard and %d ms on, one frame's press (%s)" % [wait_ms, seen])
	_check(not _main._free_press_waits(against, Vector2i(8, 3), true) and not _main._free_press_waits(Vector2(5, 3), Vector2i(7, 3), true),
			"no wait where no pushable stands, nor when not against it")
	World.despawn(crate)
	crate.queue_free()
	player.free_view = null
	Net.controls = saved


## net_test's crate (the v0.1.233 cut's full run: pushed at ticks 9 and 12):
## a click route onto a crate's cell, its commands heard by the server
## [code]delay[/code] seconds late (a loaded server), and one 0.1 s frame of
## the client's just before its body touches the crate. The hitch's lag
## (688 amended (15)) draws the body behind where it walks; the press is
## judged where it walks, so the route sends no way on past the touch and the
## server's body is not carried on into the freed cell to shove it twice.
## The same walk without the long frame is the control.
func _test_press_after_long_frame() -> void:
	print("\n== a click route into a crate presses once after a long frame just before the touch ==")
	var saved: String = Net.controls
	Net.controls = "click"
	for long_frame in [false, true]:
		var player := _place_player(Vector2i(4, 3))
		_free_start(player)
		player.free_view = null
		for cell in [Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3), Vector2i(9, 3)]:
			var occupant := World.get_entity_at(cell)
			if occupant != null:
				World.despawn(occupant)
		var crate := EntityFactory.build(Level.CRATE.duplicate(true).merged({"name": "LagCrate"}))
		add_child(crate)
		World.spawn(crate, Vector2i(6, 3))
		var moves: Array[Vector2i] = []
		var on_moved := func(entity: GridEntity, _from: Vector2i, to: Vector2i) -> void:
			if entity == crate:
				moves.append(to)
		World.entity_moved.connect(on_moved)
		_main._free.erase("pressed")
		_main._move_click(player, Vector2i(6, 3))
		var own: Variant = _main._free_own(player)  # FreeNet.Own
		var touch_x := 6.0 - 0.5 - World.FREE_RADIUS
		var delay := 0.4
		var queue: Array = []  # [due, commands]
		var clock := 0.0
		var next_tick := World.TICK_DT
		var stalled := false
		var lag_at_stall := 0.0
		for i in 150:
			var delta := 1.0 / 60.0
			if long_frame and not stalled and own != null and own.shown(player).x >= touch_x - 0.45:
				delta = 0.1
				stalled = true
			clock += delta
			var intent: Vector2 = _main._free_intent(player, own)
			var commands: Array[Dictionary] = own.hold(player, intent, delta)
			if delta > 0.05:
				lag_at_stall = own.lag.length()
			if not commands.is_empty():
				queue.append([clock + delay, commands])
			while not queue.is_empty() and float(queue[0][0]) <= clock:
				player.free_allowance = World.FREE_COMMANDS_PER_SECOND
				var due: Array[Dictionary] = queue.pop_front()[1]
				World.take_free(player, due)
			while clock >= next_tick:
				World.step()
				next_tick += World.TICK_DT
		World.entity_moved.disconnect(on_moved)
		_check(moves == [Vector2i(7, 3)] and crate.tile == Vector2i(7, 3),
				"%s: the crate shifted once, to (7, 3) (moves %s, crate %s, body %s, lag at the long frame %.3f)" % [
					"a 0.1 s frame just before the touch" if long_frame else "every frame 1/60 s (the control)",
					moves, crate.tile, player.free_pos, lag_at_stall])
		World.despawn(crate)
		crate.queue_free()
		_stop_walk()
		player.free_view = null
	Net.controls = saved


## [param frames] sixtieths of a second of the free drive, World a tick
## every six: true once the body stands on [param cell]'s centre.
func _free_frames(player: Player, frames: int, cell := Main.NONE) -> bool:
	for i in frames:
		player.free_allowance = World.FREE_COMMANDS_PER_SECOND  # The test runs faster than the clock.
		_main._free_drive(1.0 / 60.0)
		if i % 6 == 5:
			World.step()
		if cell != Main.NONE and player.tile == cell and player.free_pos.distance_to(Vector2(cell)) < 0.06:
			return true
	return false


func _place_player(tile: Vector2i) -> Player:
	var player := _player()
	_stop_walk()
	player.action_order = GridEntity.Order.NONE
	if player.tile != tile:
		var occupant := World.get_entity_at(tile)
		if occupant != null and occupant != player:
			World.despawn(occupant)
		World._relocate(player, tile)
	_wait_free(player)
	return player


## 703: a click's walk is the own body's free route (Main._free["path"]).
func _walking() -> bool:
	return not (_main._free["path"] as Array).is_empty()


## The cell the route ends on, NONE for none.
func _walk_end() -> Vector2i:
	var path: Array = _main._free["path"]
	return path.back() if not path.is_empty() else Main.NONE


func _walking_to(cell: Vector2i) -> bool:
	return _walk_end() == cell


## Walking to a cell beside [param body].
func _walking_beside(body: GridEntity) -> bool:
	return _walking() and World.distance(_walk_end(), body.tile) == 1


func _stop_walk() -> void:
	_main._free["path"] = []


## The body set off from its cell's centre, nothing pending (as the old
## free_walk switch's turning on did, 689).
func _free_start(player: Player) -> void:
	World.free_drop(player)
	player.free_pos = Vector2(player.tile)
	player.free_way = Vector2.ZERO
	player.free_seen = -1
	player.free_acked = -1
	player.pack_free()


func _wait_free(entity: GridEntity) -> void:
	while World.tick < maxf(entity.next_move_tick, entity.next_attack_tick):
		World.step()


func _kill_monsters() -> void:
	for entity in World.get_entities():
		if entity is Monster or entity is Companion:
			World.damage(entity, 999)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])
