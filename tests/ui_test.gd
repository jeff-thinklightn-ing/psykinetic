extends Node
## The core screens (ui's step 2): the main menu's buttons, the connect
## screen's fields, states and buttons, the pause panel, Esc's order
## (what is open closes first, then the pause), and the options' Window,
## Resolution, Controls and hints choices writing to Net and settings.cfg.
## The in-game panels (step 3): the item tip's lines from a slot note, the
## talk panel's pin, fade and channel, the context hint and the place.
## Run it with tests/run.ps1 or run.sh. Prints PASS/FAIL per assertion and
## quits with exit code 1 if any assertion failed, 0 otherwise.

var _failures := 0
var _main: Node


## 705 amended (3) sets her down behind him, (11, 1); this file's rows' timings and ways were written with her on (12, 2) (the arrival's own rows are companion_test's).
func _pin_companion(cell: Vector2i) -> void:
	var pet: Companion = _main._companions.get(Net.player_id)
	if pet != null and is_instance_valid(pet) and pet.spawned and pet.tile != cell and World.is_free(cell):
		World._relocate(pet, cell)
	print("[ui_test] her first cell %s" % [pet.tile if pet != null and is_instance_valid(pet) else "none"])


func _ready() -> void:
	World.set_process(false)
	Net.port = preload("res://tests/test_ports.gd").of(17840)  # Its own, beside the other tests'.
	Client3D.feel_path = ""  # 673 step 2: the defaults, whatever the tuned file holds.
	_test_menu()
	_test_connect_screen()
	_test_game_menu()
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	_pin_companion(Vector2i(12, 2))
	await _test_escape()
	_test_options_choices()
	_test_look_rows()
	_test_item_tip()
	_test_stacks_ui()
	await _test_talk_panel()
	_test_ask_words()
	_test_context_and_place()
	_test_talk_no_panel()
	_test_sim_reads()
	_test_minimap_turn()
	_test_bubbles_keep_off_the_map()
	_test_revive_reads()
	_test_screenshot_key()
	_test_aim()
	_test_down_screen()
	_test_card_page()
	_test_counter_panel()
	_test_merchant_counter()
	_test_remake_section()
	_test_remake_tab_caption()
	await _test_docked_remake()
	await _test_unattended_counter()
	await _test_world_map()
	_test_town_sheet()  # After the map's test: the sheet's names build the map's graph (place_words).
	_test_town_window()
	await _test_deal_window()
	await _test_boss_marks()
	await _test_quest_tracker()
	_test_door_note()
	_test_arrival_card()
	_test_room_names()
	_test_admin_panel()
	_test_tuning_panel()
	_test_access()
	_test_keys()
	_test_options_tabs()
	_test_inventory_panel()
	_test_barter()
	await _test_resident_asks()
	await _test_window_clicks()
	await _test_window_body_clicks()
	await _test_store_face_clicks()
	await _test_amulet_equips()
	await _test_fight_clears_readings()
	_test_sweep_key()
	_test_crouch_key()
	_test_practice_bars()
	await _test_gains()
	await _test_store_chips()
	await _test_temple_bare()
	await _test_store_empty_shelf()
	await _test_trade_float()
	_test_find_window()
	_test_seam_click()
	_test_fire_click()
	await _test_person_window()
	await _test_person_dock()
	await _test_open_window_rects()
	await _test_person_give()
	await _test_refused_rows()  # After the un-awaited inventory rows have run out: their test locker opened in the pack shuts a window in the middle of ours.
	_test_taker_hint()
	await _test_talk_follows_last_line()
	await _test_talk_follows_growth()
	_test_held_yes()  # Last: its "yes" is a line said in the room, which the imps hear.
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_menu() -> void:
	print("== the main menu: Play, Options, Quit, the version ==")
	var menu := MainMenu.new()
	add_child(menu)
	var played := [false]
	menu.play_pressed.connect(func() -> void: played[0] = true)
	menu.play.pressed.emit()
	_check(played[0], "Play asks Main to play")
	_check(menu.options.text == "Options" and menu.quit.text == "Quit", "Options and Quit are there")
	_check(menu.version.text == "v%s" % Net.version, "the version in the corner (%s)" % menu.version.text)
	menu.set_status("no answer")
	_check(menu.status.visible and menu.status.text == "no answer", "the server's status under the buttons")
	menu.queue_free()


func _test_connect_screen() -> void:
	print("== the connect screen: states, failures, the fields ==")
	var screen := ConnectScreen.new()
	add_child(screen)
	screen.set_state("connecting to 10.0.0.1:7777")
	_check(screen.state_shown() == "connecting to 10.0.0.1:7777" and screen.buttons_shown().is_empty(),
		"while connecting: the words, no buttons")
	screen.set_state("the server did not answer", true)
	_check(screen.failed and screen.buttons_shown() == ["Change server", "Retry"],
		"a failure offers Change server and Retry (%s)" % [screen.buttons_shown()])
	screen.has_menu = true
	screen.set_state("the server is gone", true)
	_check(screen.buttons_shown() == ["Back", "Change server", "Retry"], "and Back when there is a menu")
	var retried := [false]
	screen.retry_pressed.connect(func() -> void: retried[0] = true)
	screen._retry.pressed.emit()
	_check(retried[0], "Retry asks Main to try again")
	screen.edit()
	_check(screen.editing and screen.buttons_shown() == ["Back", "Connect"] and screen.state_shown() == "",
		"Change server: the fields, Connect and Back")
	var got := []
	screen.submitted.connect(func(address: String, port: int, token: String, player_name: String) -> void:
		got.assign([address, port, token, player_name]))
	screen._address.text = ""
	screen._submit()
	_check(got.is_empty() and screen._error.text != "", "an empty address is refused in words (%s)" % screen._error.text)
	screen._address.text = "10.0.0.2"
	screen._port.text = "7778"
	screen._token.text = "secret"
	screen._name.text = "  Tester "
	screen._submit()
	_check(got == ["10.0.0.2", 7778, "secret", "Tester"], "filled in: submitted trimmed (%s)" % [got])
	screen.set_progress(0.3, "downloading v0.1.150: 34 of 112 MB")
	_check(screen.progressing and screen.buttons_shown() == ["Cancel"] and is_equal_approx(screen.progress_shown(), 0.3),
		"an update's progress: the bar at 0.3, Cancel alone (%s)" % [screen.buttons_shown()])
	screen.set_progress(-1.0, "unpacking v0.1.150")
	_check(screen.progress_shown() < 0.0 and screen.state_shown() == "unpacking v0.1.150", "unknown progress: the words, no bar")
	var cancelled := [false]
	screen.cancel_pressed.connect(func() -> void: cancelled[0] = true)
	screen._cancel.pressed.emit()
	_check(cancelled[0], "Cancel asks Main to stop it")
	screen.set_state("the download stopped", true)
	_check(not screen.progressing and "Cancel" not in screen.buttons_shown(), "a state after it: Cancel gone")
	screen.set_progress(0.9, "unpacking v0.1.150")
	screen.set_progress(-1.0, "")
	_check(not screen.progressing and "Cancel" not in screen.buttons_shown() and screen.progress_shown() < 0.0
			and screen.state_shown() == "unpacking v0.1.150",
		"progress over (maps' end call): the bar and Cancel go, the last words stay")
	screen.set_status("online, v0.1.150, 3 players")
	_check(screen.status_shown() == "online, v0.1.150, 3 players", "the server's status shown under the fields")
	var dot := " · "
	_check(Main.server_status_words({"ok": true, "version": "0.1.150", "players": 3, "accepting": true, "compatible": true})
			== "online%sv0.1.150%s3 players" % [dot, dot]
			and Main.server_status_words({"ok": true, "version": "0.1.151", "players": 1, "accepting": true, "compatible": false})
			== "online%sv0.1.151%s1 player%sout of date: updates when you join" % [dot, dot, dot]
			and Main.server_status_words({"ok": false, "why": "no answer"}) == "status unknown"
			and Main.server_status_words({"ok": false, "why": "bad address"}) == "bad address",
		"the status in words from maps' answer")
	screen.queue_free()


func _test_game_menu() -> void:
	print("== the game menu (no pause: the world goes on) ==")
	var menu := GameMenu.new()
	add_child(menu)
	_check(not menu.visible, "hidden until Esc")
	menu.open(true, "The Castle")
	_check(menu.visible and menu.close.has_focus() and menu.title_shown() == "The Castle", "open: the zone's name, Close focused")
	menu.open(true)
	_check(menu.title_shown() == "Menu", "no name: Menu")
	var closed := [false]
	menu.close_pressed.connect(func() -> void: closed[0] = true)
	menu.close.pressed.emit()
	_check(closed[0], "Close asks Main to close it")
	_check(menu.close.text == "Close" and menu.leave.text == "Leave" and menu.quit.text == "Quit", "nothing says pause or resume")
	_check(GameMenu.NOTE_WORDS == "The world doesn't stop.", "the warning under the title: the world doesn't stop")
	menu.queue_free()


func _test_escape() -> void:
	await get_tree().process_frame
	print("== Esc: what is open closes first, then the pause ==")
	_check(_main.game_menu == null, "no game menu before the first Esc")
	# 845: the controls list and the pack close on Esc too, the pack (the Dock) last, before the menu.
	var settings_was: String = Net._settings_override
	var hints_was: bool = Net.hints
	var pack_was: bool = _main.pack_panel.shown
	# 787 amended (3), the window rules' rule 7: the pack is closed at join (I, or a chest, opens it).
	var fresh_pack := PackPanel.new()
	_check(not fresh_pack.shown and not pack_was, "the pack is closed at join (%s, %s)" % [fresh_pack.shown, pack_was])
	fresh_pack.free()
	Net._settings_override = preload("res://tests/test_ports.gd").scratch_path("ui_test.cfg")
	Net.hints = true
	_main.hint_panel.visible = true
	_main.pack_panel.shown = true
	_main.escape()
	_check(not _main.hint_panel.visible and not Net.hints and _main.pack_panel.shown and _main.game_menu == null,
		"Esc closes the controls list first (it covers the world), the pack stays")
	_main.escape()
	_check(not _main.pack_panel.shown and _main.game_menu == null, "Esc closes the pack, not the game menu")
	Net.hints = hints_was
	_main.hint_panel.visible = hints_was
	Net._settings_override = settings_was
	_main.escape()
	_check(_main.game_menu != null and _main.game_menu.visible, "Esc with nothing open: the game menu")
	await get_tree().process_frame
	var rect: Rect2 = _main.game_menu.get_global_rect()
	var middle := get_viewport().get_visible_rect().get_center()
	_check(rect.get_center().distance_to(middle) < 4.0 and rect.size.y > 100.0,
		"in the middle of the screen (%s, middle %s)" % [rect, middle])
	_main.escape()
	_check(not _main.game_menu.visible, "Esc again: closed")
	_main.toggle_options()
	_check(_main.options_panel.visible, "O: the options open")
	_main.escape()
	_check(not _main.options_panel.visible and not _main.game_menu.visible, "Esc closes the options, not the menu")
	_main.escape()
	_check(_main.game_menu.visible, "then the menu")
	_main.game_menu.options.pressed.emit()
	_check(_main.options_panel.visible, "the menu's Options opens them")
	_main.escape()
	_main.escape()
	_check(not _main.options_panel.visible and not _main.game_menu.visible, "and two Escs close both")
	_main.pack_panel.shown = pack_was  # The later tests look at the pack.


func _test_options_choices() -> void:
	print("== the options' Window, Resolution, Controls and hints ==")
	var panel: OptionsPanel = _main.options_panel
	var kept: Array = [Net._settings_override, Net.player_id, Net.player_name, Net.controls, Net.hints, Net.window_size]
	Net._settings_override = preload("res://tests/test_ports.gd").scratch_path("ui_test.cfg")
	Net.save_settings("127.0.0.1", 17841, "", Net.player_name)  # A file to rewrite, as a client has.
	_check(panel.choices.has("window") and panel.choices.has("controls") and panel.choices.has("hints"),
		"a choice row each for the window, the controls and the controls list")
	(panel.choices["controls"]["buttons"]["wasd"] as Button).pressed.emit()
	_check(Net.controls == "wasd" and "controls=wasd" in FileAccess.get_file_as_string(Net._settings_override),
		"WASD picked: Net and settings.cfg follow")
	(panel.choices["controls"]["buttons"]["click"] as Button).pressed.emit()
	_check(Net.controls == "click" and "controls=click" in FileAccess.get_file_as_string(Net._settings_override),
		"and back to click")
	var told := [null]
	panel.hints_changed.connect(func(shown: bool) -> void: told[0] = shown)
	(panel.choices["hints"]["buttons"]["off"] as Button).pressed.emit()
	_check(told[0] == false and not Net.hints and "hints=off" in FileAccess.get_file_as_string(Net._settings_override),
		"the controls list hidden: Main told, Net and settings.cfg follow")
	(panel.choices["hints"]["buttons"]["on"] as Button).pressed.emit()
	_check(told[0] == true and Net.hints, "and shown again")
	var index := -1
	for i in panel.resolution.item_count:
		if panel.resolution.get_item_metadata(i) == Vector2i(1280, 720):
			index = i
	panel.resolution.item_selected.emit(index)
	_check(index >= 0 and Net.window_size == Vector2i(1280, 720)
			and "window_width=1280" in FileAccess.get_file_as_string(Net._settings_override),
		"1280 x 720 picked: the windowed size and settings.cfg follow")
	panel.toggle()
	_check(panel.resolution.get_item_metadata(panel.resolution.selected) == Vector2i(1280, 720)
			and (panel.choices["window"]["buttons"]["windowed"] as Button).button_pressed == not Net.fullscreen,
		"shown again: the choices say what is set")
	panel.toggle()
	DirAccess.remove_absolute(Net._settings_override)
	Net._settings_override = kept[0]
	Net.player_id = kept[1]
	Net.player_name = kept[2]
	Net.controls = kept[3]
	Net.hints = kept[4]
	Net.window_size = kept[5]


## The tail and the long beard in Character (ui's conditions, 11-16): the rows' choices and voice's labels; the
## beard row a man's only; the preview drawn as the game draws a player (PersonLook.EXTRAS_OFF: no tail or long
## beard from the seed's last draws); a chosen tail or long beard kept by Net.tidy_look.
func _test_look_rows() -> void:
	print("== Character's hair and beard rows: the tail and the long beard ==")
	var panel: OptionsPanel = _main.options_panel
	var labels := func(key: String) -> Array:
		var buttons: Dictionary = panel.choices["look_" + key]["buttons"]
		return buttons.keys().map(func(value: String) -> String: return "%s:%s" % [value, (buttons[value] as Button).text])
	_check(labels.call("hair") == ["cropped:Cropped", "bound:Bound", "long:Long", "bald:Bald", "tail:Tail"],
		"the hair row: Cropped, Bound, Long, Bald, Tail (%s)" % [labels.call("hair")])
	_check(labels.call("beard") == ["none:None", "short:Short", "full:Full", "long:Long"],
		"the beard row: None, Short, Full, Long (%s)" % [labels.call("beard")])
	var kept: Array = [Net._settings_override, Net.player_id, Net.player_name, Net.player_body, Net.player_look]
	Net._settings_override = preload("res://tests/test_ports.gd").scratch_path("ui_test_look.cfg")
	Net.save_settings("127.0.0.1", 17841, "", Net.player_name)
	var bodies: Dictionary = panel.choices["body"]["buttons"]
	(bodies["male"] as Button).pressed.emit()
	_check(panel.beard_row.visible, "a man's beard row is shown")
	(bodies["female"] as Button).pressed.emit()
	_check(not panel.beard_row.visible, "a woman's is hidden")
	(bodies["male"] as Button).pressed.emit()
	# A seed whose last draws give a man the tail, and one the long beard: the preview draws neither.
	var tail_seed := -1
	var long_seed := -1
	for seed in range(1, 4000):
		var drawn := PersonLook.make("seed=%d" % seed, &"male")
		if tail_seed < 0 and drawn.hair == "tail":
			tail_seed = seed
		if long_seed < 0 and drawn.beard == "long":
			long_seed = seed
	Net.player_look = "seed=%d" % tail_seed
	var shown: PersonLook = panel._look()
	_check(tail_seed > 0 and shown.hair == "cropped" and not "Hair_Tail" in shown.parts,
		"the preview of a seed that draws a man the tail shows him cropped, as the game draws a player (seed %d: %s)" % [tail_seed, shown.hair])
	Net.player_look = "seed=%d" % long_seed
	shown = panel._look()
	_check(long_seed > 0 and shown.beard == "full", "and one that draws the long beard shows the full one (seed %d: %s)" % [long_seed, shown.beard])
	var tidied := Net.tidy_look("seed=5 hair=tail beard=long")
	_check("hair=tail" in tidied and "beard=long" in tidied, "a chosen tail and long beard kept by tidy_look (%s)" % tidied)
	Net.player_look = tidied
	shown = panel._look()
	_check(shown.hair == "tail" and "Hair_Tail" in shown.parts and shown.beard == "long" and "Beard_Long" in shown.parts,
		"and drawn so in the preview (%s)" % [shown.parts])
	DirAccess.remove_absolute(Net._settings_override)
	Net._settings_override = kept[0]
	Net.player_id = kept[1]
	Net.player_name = kept[2]
	Net.player_body = kept[3]
	Net.player_look = kept[4]


## A stack on the interface (619, ui's side): the count in the slot's corner,
## a shift-drag's one unit, the barter's shift-click, the pile's words.
func _test_stacks_ui() -> void:
	print("== stacks on the interface (619, ui's side): the corner count, one unit by shift, the pile's words ==")
	_check(PackPanel.count_words(5) == "5" and PackPanel.count_words(1) == "" and PackPanel.count_words(0) == "",
		"the corner badge: the number above one, nothing for one or none")
	# The armour slot (622, ui's side): the seventh box beside the hands, brass-edged, a drag's target; marked A
	# in a companion's row, unlettered on the player's sheet (the sheet pass: its place on the figure says it).
	var pack_for_armour: PackPanel = _main.pack_panel
	if pack_for_armour != null:
		for mine: bool in [true, false]:
			var row: HBoxContainer = pack_for_armour._player_row if mine else pack_for_armour._other_row
			var armour_box: PackPanel.SlotBox = pack_for_armour.box_in(mine, Items.ARMOUR)
			var marks: Array[String] = []
			for child in armour_box.get_children():
				if child is Label and child != armour_box.label and child != armour_box.count:
					marks.append((child as Label).text)
			_check(pack_for_armour.row_boxes(row).size() > Items.ARMOUR and armour_box.index == Items.ARMOUR and armour_box.hand == (not mine) and marks == ([] if mine else ["A"]),
				"%s row: the seventh box is the armour worn, edged like the hands, %s (%s)" % ["the player's" if mine else "the other", "unlettered" if mine else "marked A", marks])
		var right_box: PackPanel.SlotBox = pack_for_armour.box_in(true, Items.RIGHT_HAND)
		var armour_data := {"slots_of": _main._local_player(), "slot": 0, "count": 0}
		_check(_main._local_player() == null or pack_for_armour.box_in(true, Items.ARMOUR)._can_drop_data(Vector2.ZERO, armour_data)
				and right_box._can_drop_data(Vector2.ZERO, armour_data),
			"a drag lands on the armour box or a hand alike: the server decides and words a refusal (World.slot_refused)")
	_check(Main.pile_words(PackedStringArray(["herbs", "herbs", "herbs", "herbs", "herbs"])) == "5 herbs"
			and Main.pile_words(PackedStringArray(["herbs", "herbs", "dagger"])) == "2 herbs and 1 more"
			and Main.pile_words(PackedStringArray(["herbs", "dagger", "rope"])) == "herbs and 2 more"
			and Main.pile_words(PackedStringArray(["herbs", "herbs"]), 12) == "12 gold and 2 herbs",
		"the pile's words count the first kind: 5 herbs; 2 herbs and 1 more; 12 gold and 2 herbs")
	_check(BarterPanel.stack_words(3, 5) == "3 of 5 to give" and BarterPanel.stack_words(0, 5) == "" and BarterPanel.stack_words(1, 1) == "",
		"the barter hover's stack words: 3 of 5 to give; nothing for none selected or a lone thing")
	_check(BarterPanel.stack_units({"slot": 0, "uid": 401, "id": "herbs", "uids": [401, 402, 403], "count": 3}) == [401, 402, 403]
			and BarterPanel.stack_units({"slot": 0, "uid": 401, "id": "herbs"}) == [401],
		"a stack's units from the entry's uids; a lone thing's its uid")
	var panel: BarterPanel = _main.barter_panel
	var pack: PackPanel = _main.pack_panel
	if panel != null and pack != null:
		panel.open(null, "Snagfin")
		panel.show_barter({"shop": "", "gold": 12, "goods": [], "buys": {"herbs": {"gold": 2, "up_to": 10}}, "fenced": {},
			"pack": [{"slot": 0, "uid": 401, "id": "herbs", "uids": [401, 402, 403], "count": 3}, {"slot": 1, "uid": 404, "id": "dagger"}], "why": ""})
		_check(panel.pack_entry(402).get("slot", -1) == 0 and panel.pack_entry(403).get("slot", -1) == 0, "any unit of the stack finds its entry")
		_check(panel._select_mine(true, 0, true) and panel.give.keys() == [401], "a shift-click gives one unit")
		panel._hover_mine(true, 0)
		_check(panel.hover_shown() == "1 of 3 to give", "the hover: 1 of 3 to give (%s)" % panel.hover_shown())
		_check(panel._select_mine(true, 0, true) and panel.give.keys() == [401, 402], "another shift-click: two")
		_check(panel._select_mine(true, 0, true) and panel.give.size() == 3 and panel._select_mine(true, 0, true) and panel.give.keys() == [401, 402],
			"all three given, a shift-click takes one back")
		_check(panel._select_mine(true, 0, false) and panel.give.is_empty(), "a plain click on a part-given stack unselects it all")
		_check(panel._select_mine(true, 0, false) and panel.give.size() == 3 and panel.give.keys() == [401, 402, 403],
			"a plain click on an unselected stack gives it whole, a uid per unit")
		panel.show_barter({"shop": "", "gold": 12, "goods": [], "buys": {"herbs": {"gold": 2, "up_to": 2}}, "fenced": {},
			"pack": [{"slot": 0, "uid": 401, "id": "herbs", "uids": [401, 402, 403], "count": 3}], "why": ""})
		for uid: int in [401, 402, 403]:
			panel.give.erase(uid)
		_check(panel._select_mine(true, 0, false) and panel.give.size() == 2 and panel.hover_shown() == "the town has enough of those for now",
			"the town takes two: a plain click gives two and the hover says why not the third")
		panel.close()
		# A real stack in the host's pack: the badge reads its count, a shift-drag carries count 1.
		var player: GridEntity = _main._local_player()
		var free := player.slots.find("") if player != null and World.items != null else -1
		if free >= 0:
			var herbs: Array[int] = []
			for i in 3:
				herbs.append(World.items.mint("herbs", "gathered"))
				World.put_on_ground(herbs[i], player.tile)
			World.try_pick_up(player, player.tile)
			var slot := World.slot_of_unit(player, herbs[0])
			pack._refresh()
			_check(slot >= 0 and World.slot_count(player, slot) == 3 and pack.count_in(true, slot) == "3",
				"three herbs picked up: the slot's corner reads 3 (%s)" % pack.count_in(true, slot))
			var box: PackPanel.SlotBox = pack.box_in(true, slot)
			var whole: Variant = box.drag_payload()
			PackPanel.test_shift = true
			var one: Variant = box.drag_payload()
			PackPanel.test_shift = false
			_check(whole is Dictionary and int(whole.get("count", -1)) == 0 and one is Dictionary and int(one.get("count", -1)) == 1,
				"a drag carries the whole slot, a shift-drag one unit")
			var sent: Array = []
			var kept_transfer: Callable = pack.transfer
			pack.transfer = func(from: GridEntity, from_slot: int, to: GridEntity, to_slot: int, count: int) -> void:
				sent.append(count)
			pack.drop(player, slot, player, free if free != slot else player.slots.find(""), 1)
			pack.drop(player, slot, player, slot)
			pack.transfer = kept_transfer
			_check(sent == [1, 0], "the panel's drop passes the count on to the transfer (%s)" % [sent])
			while World.slot_count(player, slot) > 0:
				World.items.end(World.take_item(player, player, slot), "gone")
			pack._refresh()
			_check(pack.count_in(true, slot) == "", "emptied: no badge")
		else:
			print("  (no host player with a free slot here: the badge's live checks skipped)")


func _test_item_tip() -> void:
	print("== the item tip: a thing's name, kind, strength, marks, kills and story from its note ==")
	var dagger := ""
	for id: String in Items.ids():
		if str(Items.def(id).get("verb", {}).get("kind", "")) == "backstab":
			dagger = id
	_check(not dagger.is_empty(), "a dagger in the catalog (%s)" % dagger)
	var note := "Wren's dagger (quiet, %s), imp-bane
felled 12 imps
story: carried by Wren for 3 days; named at the ford" % World.KEPT_MARK
	var rows := ItemTip.lines_for(dagger, note)
	var styles: Array[String] = []
	for row in rows:
		styles.append(row["style"])
	_check(rows.size() >= 7 and rows[0]["text"] == "Wren's dagger" and rows[0]["style"] == "name"
			and rows[1]["text"] == Items.name_of(dagger),
		"a named thing: its name first, in brass, the catalog name under it (%s)" % [rows])
	_check("strength" in styles and "warn" in styles and "mark" in styles and "kills" in styles and "story" in styles,
		"a strength, the kept warning, the bane mark, the kills and the story each in their style (%s)" % [styles])
	_check(rows.back()["text"] == "carried by Wren for 3 days; named at the ford", "the story line without its mark")
	var plain := ItemTip.lines_for(dagger, "")
	_check(plain.size() >= 1 and plain[0]["text"] == Items.name_of(dagger) and plain[0]["style"] == "title"
			and plain.size() == 2 and "one hand" in plain[1]["text"] and "kg" in plain[1]["text"],
		"a plain thing: the catalog name and what it is (%s)" % [plain])
	# The armour slot (622, ui's side): the hover reads the kind's note.
	var mail := ItemTip.lines_for("mail_armour", "")
	var mail_texts: Array[String] = []
	for row in mail:
		mail_texts.append(row["text"])
	_check(mail.size() >= 3 and mail[0]["text"] == Items.name_of("mail_armour") and str(Items.def("mail_armour").get("about", "")) in mail_texts
			and mail_texts[mail_texts.find(str(Items.def("mail_armour")["about"]))].begins_with("Worn in the armour slot"),
		"armour: the catalog name, what it weighs, and the kind's own note from items.json about (%s)" % [mail_texts])
	var noted := ItemTip.lines_for("mail_armour", "mail shirt. %s" % Items.def("mail_armour")["about"])
	var noted_texts: Array[String] = []
	for row in noted:
		noted_texts.append(row["text"])
	_check(noted_texts == mail_texts and noted[0]["style"] == "title", "a slot note that still ends with the about (an older server): the tip reads it once, the title clean (%s)" % [noted_texts])
	var arrows := ItemTip.lines_for("arrows", "bundle of arrows, 6 of 10")
	_check(arrows.size() >= 2 and arrows[0]["style"] == "title" and arrows.back()["text"] == "6 of 10",
		"a condition after the comma is a mark (%s)" % [arrows])
	_check(ItemTip.lines_for("", "").is_empty(), "nothing for an empty slot")


func _test_talk_panel() -> void:
	print("== the talk panel: a line shows it, it fades, Tab pins, the channel ==")
	var talk: TalkPanel = _main.talk
	_check(not talk.visible and not talk.pinned, "hidden and unpinned at the start")
	talk.add_line("Wren", "The door's barred.")
	_check(talk.visible and talk.keeps_showing(), "a line shows it")
	# npc's 336 amended, ui's side: a resident's aside after the speech, dim; none for an empty key.
	talk.add_line("Aldous", "I've been meaning to thank you.", false, false, "his voice steady despite the rain")
	var row: RichTextLabel = talk._list.get_child(talk._list.get_child_count() - 1)
	_check(row.get_parsed_text() == "Aldous: I've been meaning to thank you." + TalkPanel.ASIDE_DASH + "his voice steady despite the rain"
		and talk.lines.back()[4] == "his voice steady despite the rain", "the aside follows the speech on its row, set off by a spaced dash")
	_check(TalkPanel.ASIDE == UiTheme.color("text_dim"), "dim")
	talk.add_line("Wren", "Nothing to say.")
	row = talk._list.get_child(talk._list.get_child_count() - 1)
	_check(row.get_parsed_text() == "Wren: Nothing to say." and talk.lines.back()[4] == "", "no aside, nothing after the speech")
	talk._shown_until = 0.0
	await get_tree().process_frame
	_check(not talk.visible, "and it goes once the line is old (the mouse away, nothing typed)")
	talk._hovering = false
	await get_tree().process_frame
	_check(talk.theme_type_variation == TalkPanel.REST and not talk._pin.visible and not talk._head.visible and not talk._head_rule.visible,
		"at rest: the light shade, no head, no pin, no rule (ui-design's talklog104)")
	talk.toggle_pin()
	await get_tree().process_frame
	_check(talk.visible and talk.pinned, "Tab pins it")
	_check(talk.theme_type_variation == TalkPanel.FULL and talk._pin.visible and talk._head_rule.visible and talk._head.visible,
		"pinned: the full glass, the pin mark and the head's rule")
	_check(talk._dim() == TalkPanel.ASIDE, "pinned: the grey of the narration and asides is the dim the rows always had")
	talk.toggle_pin()
	await get_tree().process_frame
	var rest_dim: Color = talk.get_theme_color(&"font_dim_color", TalkPanel.REST) if talk.has_theme_color(&"font_dim_color", TalkPanel.REST) else TalkPanel.ASIDE
	_check(talk._dim() == rest_dim and talk.theme_type_variation == TalkPanel.REST,
		"at rest: the theme's TalkRest grey where it has one (854 amended (16)), else the same dim")
	talk.toggle_pin()
	await get_tree().process_frame
	talk.toggle_pin()
	await get_tree().process_frame
	_check(not talk.visible, "and again lets it go")
	_main._chat_box.text = ""
	_main._chat_box.visible = true  # As _open_chat does once there is a player.
	await get_tree().process_frame
	_check(talk.visible and talk.channel_shown() == "say", "the chat box opens it, speaking aloud")
	_check(talk.theme_type_variation == TalkPanel.FULL and talk._foot_rule.visible and not talk._channel.visible
		and _main._chat_box.theme_type_variation == &"SayLine" and _main._chat_box.get_child_count() > 0
		and _main._chat_box.get_child(0) is UiSayMark, "typing: the full glass, the foot's rule, the field with the say mark, no channel word for say")
	_main._swap_chat_channel()
	await get_tree().process_frame
	_check(_main._chat_box.text.begins_with("/p ") and talk.channel_shown() == "party", "Tab in the box: party")
	_check(talk._channel.visible, "party is named beside the field")
	_main._swap_chat_channel()
	await get_tree().process_frame
	_check(_main._chat_box.text == "" and talk.channel_shown() == "say", "and back")
	_main._close_chat()
	await get_tree().process_frame
	_check(not talk.visible, "closed: it goes")


## TASK 7 item 3 (the at-a-loss offer missing from the chat log; ui-design's probe, C:/dev/review/ui-design/looks/heldy_6f217ca82/godot.log): the line just
## added is in view within a few frames, whatever the log's height was before it (under the box's cap, or over it) and whether the panel had faded away
## the frame before. The scroll was set once, on the next frame, before the new row's height reached the bar's max, and never again: the newest row sat
## below the view (row 9: scroll 0, max 578, page 520; row 10: scroll 58 at max 621).
func _test_talk_follows_last_line() -> void:
	print("== the talk panel keeps its newest line in view (TASK 7 item 3) ==")
	var talk: TalkPanel = _main.talk
	var long_line := "There's a medicine man out in the wilds who makes remedies, and he has a hut a way off; shall we find it, so we know where it is, just say so?"
	# [rows before the new line, whether the panel has faded away a frame before it]: under the cap and crossing it, over it already.
	for case: Array in [[4, true], [7, false], [14, true], [14, false]]:
		talk.lines.clear()
		for child in talk._list.get_children():
			talk._list.remove_child(child)
			child.queue_free()
		talk.pinned = false
		for n in int(case[0]):
			talk.add_line("Rhea", "Line %d of a long talk, long enough to wrap over two rows of the panel when it is set in its box, so the log is tall." % n)
		for _f in 6:
			await get_tree().process_frame
		if case[1]:
			talk._shown_until = 0.0
			await get_tree().process_frame
			await get_tree().process_frame
		var before: float = talk._list.get_combined_minimum_size().y
		talk.add_line("Rhea", long_line)
		var bar: VScrollBar = talk._scroll.get_v_scroll_bar()
		var seen_at := -1
		var trail := ""
		for f in 10:
			await get_tree().process_frame
			var in_view := float(talk._scroll.scroll_vertical) + bar.page >= bar.max_value - 1.0
			trail += " [%d: %d/%.0f/%.0f %s]" % [f + 1, talk._scroll.scroll_vertical, bar.max_value, bar.page, in_view]
			if in_view and seen_at < 0:
				seen_at = f + 1
		_check(seen_at >= 1 and seen_at <= 3, "%d rows (%.0f high, the cap %.0f), panel faded a frame before: %s; the new line in view within 3 frames (first: %d)%s" % [case[0], before, TalkPanel.LIST_HEIGHT, case[1], seen_at, trail])
	talk._shown_until = 0.0


## The mechanism of the same fault, deterministically (the height reaching the bar's max after the scroll was set): a log that grows after the
## view was put at its end keeps the end in view; one the player scrolled up stays where it is.
func _test_talk_follows_growth() -> void:
	print("== a growing talk log keeps its end in view, and leaves a scrolled-up view be (TASK 7 item 3) ==")
	var talk: TalkPanel = _main.talk
	talk.lines.clear()
	for child in talk._list.get_children():
		talk._list.remove_child(child)
		child.queue_free()
	talk.pinned = true
	for n in 12:
		talk.add_line("Rhea", "Line %d of a long talk, long enough to wrap over two rows of the panel when it is set in its box, so the log is tall." % n)
	for _f in 6:
		await get_tree().process_frame
	var bar: VScrollBar = talk._scroll.get_v_scroll_bar()
	_check(float(talk._scroll.scroll_vertical) + bar.page >= bar.max_value - 1.0, "the view starts at the end of the log (%d, page %.0f, max %.0f)" % [talk._scroll.scroll_vertical, bar.page, bar.max_value])
	# A row whose height arrives after the scroll (added to the list as it is, with no scroll asked).
	var late := Control.new()
	late.custom_minimum_size = Vector2(10, 101)
	talk._list.add_child(late)
	for _f in 3:
		await get_tree().process_frame
	_check(float(talk._scroll.scroll_vertical) + bar.page >= bar.max_value - 1.0 and bar.max_value > bar.page, "a row that grows the log by 101 after the scroll: the end is in view (%d, page %.0f, max %.0f)" % [talk._scroll.scroll_vertical, bar.page, bar.max_value])
	talk._scroll.scroll_vertical = 0
	var late2 := Control.new()
	late2.custom_minimum_size = Vector2(10, 101)
	talk._list.add_child(late2)
	for _f in 3:
		await get_tree().process_frame
	_check(talk._scroll.scroll_vertical == 0, "a view the player scrolled up stays where it is when the log grows (%d)" % talk._scroll.scroll_vertical)
	talk.add_line("Rhea", "A new line, which takes the view to the end again.")
	for _f in 3:
		await get_tree().process_frame
	_check(float(talk._scroll.scroll_vertical) + bar.page >= bar.max_value - 1.0, "and a new line takes it to the end again (%d, page %.0f, max %.0f)" % [talk._scroll.scroll_vertical, bar.page, bar.max_value])
	talk.pinned = false
	talk._shown_until = 0.0


func _test_context_and_place() -> void:
	print("== the context hint and the place under the compass ==")
	var chest: GridEntity = null
	for entity in World.get_entities():
		if entity is Chest and chest == null:
			chest = entity
	var hints_were: bool = Net.hints
	Net.hints = false
	_check(chest != null and _main.context_hint_for(chest) == "", "hints off (the default; Jeff, 2026-10-22): no hint over a chest")
	Net.hints = true
	_check(chest != null and _main.context_hint_for(chest) == "E  open", "a chest with hints=on: E open")
	_check(_main.context_hint_for(null) == "", "nothing under the cursor: nothing")
	Net.hints = hints_were
	var player: GridEntity = _main._local_player()
	var zone_name := str(_main.level.get("display_name", _main.level.get("name", "")))
	var places: Dictionary = _main.level.get("places", {})
	var was := places.duplicate()
	places["yard"] = {"cell": player.tile, "name": "The Yard", "kind": "other", "radius": 2}
	_main.level["places"] = places
	_check(_main.place_text(player) == "The Yard, %s" % zone_name, "standing in a place: its name, then the zone (%s)" % _main.place_text(player))
	places["far"] = {"cell": player.tile + Vector2i(40, 40), "name": "Far", "kind": "other", "radius": 1}
	_check(_main.place_text(player) == "The Yard, %s" % zone_name, "a place out of reach is not it")
	_main.level["places"] = was
	_check(_main.place_text(player) == zone_name or _main.place_text(player).ends_with(zone_name),
		"outside every place: the zone (%s)" % _main.place_text(player))
	var places_saved: Dictionary = _main.level.get("places", {})
	_main.level["places"] = {"whole": {"cell": player.tile, "radius": 50, "name": zone_name.to_lower()}}
	_check(_main.place_text(player) == zone_name, "a place named as its level: the zone's name once (815; %s)" % _main.place_text(player))
	_main.level["places"] = places_saved
	_main.hint_panel.set_rows(_main.hint_rows())
	var hints: HintPanel = _main.hint_panel
	_check(hints.lines().size() > 10 and hints._columns.size() == 3 and hints.lines() == _main.hint_lines(),
		"the controls list in three columns (%d lines), the same lines as hint_lines" % hints.lines().size())
	_check(hints.groups_shown() == ["Moving", "Talking", "Fighting", "Your things", "Windows and more"],
		"the five groups, voice's names, Moving and Talking, then Fighting, then Your things and Windows and more (%s)" % [hints.groups_shown()])
	var moving := hints.column_lines(0)
	var windows := hints.column_lines(2)
	_check(moving.any(func(l: String) -> bool: return l.begins_with("LMB\t")) and moving.any(func(l: String) -> bool: return l.ends_with("\tcrouch"))
			and hints.column_lines(1).any(func(l: String) -> bool: return l.begins_with("Shift+LMB\t"))
			and windows.any(func(l: String) -> bool: return l.ends_with("\thide these")) and windows.any(func(l: String) -> bool: return l.ends_with("\treset the room")),
		"each line under its group (Moving has LMB and crouch, Fighting the swing, Windows and more reset the room and hide these)")
	var caps := 0
	var mice := 0
	var one_grid := true
	for column in hints._columns:
		one_grid = one_grid and column.columns == 2
		for kid in column.get_children():
			if kid is UiKeyCap:
				caps += 1
				mice += 1 if (kid as UiKeyCap).is_mouse() else 0
	_check(caps == hints.lines().size() and mice > 0, "a key cap for every line (%d), the mouse's buttons drawn as the mouse (%d)" % [caps, mice])
	_check(one_grid and hints.theme_type_variation == &"",
		"each column one grid of two columns (every cap in it one width), the pane the theme's plain one (no variation, no glass)")


func _test_talk_no_panel() -> void:
	print("== talk with no panel (536, ui's side): the standing offer on the HUD, Y, what is promised in the pack ==")
	_check(not _main.has_node("HUD/ConversePanel") and _main.get("converse") == null, "no conversation panel (436 retired)")
	_check(Main.standing_words("A loaf, 2 gold") == 'say "yes" to take it: A loaf, 2 gold' and Main.standing_words("") == "",
		"the HUD's words while an offer stands")
	_main._on_offers_message({"entity": "", "offers": [
		{"id": "a", "kind": "commission", "title": "Bring Bram home", "words": "He was carried off.", "accept": "take", "cost": 0},
		{"id": "z", "kind": "commission", "title": "Walk Tam home", "open": true}],
		"standing": {"id": "a", "title": "Bring Bram home"}})
	_check(_main.standing_title == "Bring Bram home" and _main.pack_panel.promised == ["Walk Tam home"]
		and _main.pack_panel._promised.visible and _main.pack_panel._promised.text == "Promised: Walk Tam home",
		"an offers message: the standing title kept, the open commissions as the pack's Promised line")
	_main._on_offers_message({"entity": "", "offers": []})
	# 573, ui's side: the pack's charges line from Player's replicated pair; nothing unblessed.
	_check(PackPanel.charges_words(23, 50) == "charges 23 of 50" and PackPanel.charges_words(0, 50) == "charges 0 of 50" and PackPanel.charges_words(0, 0) == "",
		"the charges line's words: charges 23 of 50; nothing without room")
	var own: GridEntity = _main._local_player()
	if own != null and _main.pack_panel != null:
		own.set("charges", 7)
		own.set("charge_room", 25)
		_main.pack_panel._refresh()
		_check(_main.pack_panel.charges_shown() == "charges 7 of 25", "the line reads the player's replicated charges (%s)" % _main.pack_panel.charges_shown())
		own.set("charges", 0)
		own.set("charge_room", 0)
		_main.pack_panel._refresh()
		_check(_main.pack_panel.charges_shown() == "", "unblessed: no line")
	# 676, ui's side: the load line from physics' replicated parts, measured against the body's own mass.
	_check(PackPanel.kg_words(16.0) == "16" and PackPanel.kg_words(5.6) == "5.6" and PackPanel.kg_words(21.64) == "21.6",
		"kilograms to a tenth, a whole one without its .0")
	_check(PackPanel.part_words("arms", 5.6, "slows the draw and the swing", 1.1) == "arms 5.6 kg: slows the draw and the swing (+10%)"
		and PackPanel.part_words("arms", 1.6, "slows the draw and the swing", 1.0) == "arms 1.6 kg"
		and PackPanel.part_words("body", 16.0, "slows the walk and the breath", 1.0 + 0.5 * 0.05) == "body 16 kg: slows the walk and the breath (+3%)",
		"a part that slows says what and by how much; under the free share, its kg alone")
	var bearer: GridEntity = load(Main.RESIDENT).new()
	bearer.base_mass = 80.0
	_check(PackPanel.load_lines(bearer).is_empty(), "carrying nothing: no load line")
	bearer.load_arms = 5.6
	bearer.load_body = 16.0
	var plate := PackPanel.load_lines(bearer)
	_check(plate.size() == 3 and plate[0] == "carrying 21.6 of 80 kg: %s" % World.load_band(bearer) and plate[1].begins_with("arms 5.6 kg")
		and plate[2].begins_with("body 16 kg"), "plate on an 80 kg body: the total, its band, then the arms and the body (%s)" % [plate])
	_check(World.load_free >= 0.2 or plate[0].ends_with(": burdened") and plate[1].begins_with("arms 5.6 kg: slows the draw and the swing (+")
		and plate[2].begins_with("body 16 kg: slows the walk and the breath (+"), "past the free share, plate says what each part slows and by how much (%s)" % [plate])
	bearer.load_arms = 1.6
	bearer.load_body = 0.0
	_check(PackPanel.load_lines(bearer) == PackedStringArray(["carrying 1.6 of 80 kg: light", "arms 1.6 kg"]) or World.load_free < 0.02,
		"a bow and arrows: light, the arms' kg alone, no body line (%s)" % [PackPanel.load_lines(bearer)])
	bearer.free()
	if own != null and _main.pack_panel != null:
		var arms_were: float = own.load_arms
		var body_were: float = own.load_body
		own.load_arms = 5.6
		own.load_body = 16.0
		_main.pack_panel._refresh()
		_check(_main.pack_panel.weight_shown().begins_with("carrying 21.6 of ") and _main.pack_panel.load_shown().split("\n").size() == 2,
			"the sheet shows the player's load and both parts (%s / %s)" % [_main.pack_panel.weight_shown(), _main.pack_panel.load_shown()])
		own.load_arms = arms_were
		own.load_body = body_were
		_main.pack_panel._refresh()
	_check(_main.standing_title.is_empty() and _main.pack_panel.promised.is_empty() and not _main.pack_panel._promised.visible,
		"without the key nothing stands, and nothing is promised")
	_check(Keys.DEFAULTS["yes"] == KEY_Y and Keys.WORDS.has("yes"), "Y says yes by default, in the Options' key rows")
	_check(Main.server_status_words({"ok": false, "why": "no answer"}) == "status unknown", "no answer is status unknown")
	_check(Main.own_build_words("status unknown") == "status unknown \u00b7 you have v%s" % Net.version
			and Main.own_build_words("online \u00b7 v0.1.260 \u00b7 3 players").ends_with("\u00b7 you have v%s" % Net.version),
		"the connect screen's status line says which build this game is, answered or not (430 amended (1))")
	var fonts := UiTheme.credits()
	_check(fonts["entries"].size() == 2 and UiTheme.credits in OptionsPanel.credit_providers(),
		"the fonts' credit (Alegreya, Alegreya Sans, OFL) is one of the Credits' providers")
	_check(OptionsPanel.credit_providers()[0] == OptionsPanel.music_credits
			and str(OptionsPanel.music_credits()["summary"]) == "Music: psykinetic-theme1 by Jeff, made with Spitfire Audio BBC Symphony Orchestra Discover",
		"the Credits open on the music: Jeff's theme, made with BBC Symphony Orchestra Discover")


func _test_sim_reads() -> void:
	print("== the day's sim read in play (decision 515): the wagon's words, the pile's hint ==")
	var map: WorldMapPanel = _main.world_map_panel
	var route := {"id": "t", "from_area": "a", "to_area": "b", "areas": ["a", "b"], "caravans": [{"area": "a", "fraction": 0.5}]}
	_check(map.caravan_words(route, route["caravans"][0]) == "the wagon from a, bound for b, in a",
		"a caravan's words from the wire alone (the ids when the map has no names)")
	_check(map.caravan_words(route, {"area": "b", "fraction": 0.9, "days": 2}) == "the wagon from a, bound for b, in b, 2 days out"
		and map.caravan_words(route, {"area": "b", "days": 1}).ends_with(", a day out"), "with maps' days: N days out, a day out")
	_check(map.caravan_words(route, {"area": "b", "days": 0.4}).ends_with(", less than a day out")
		and map.caravan_words(route, {"area": "b", "days": 1.37}).ends_with(", a day out")
		and map.caravan_words(route, {"area": "b", "days": 2.6}).ends_with(", 3 days out"), "maps' days are a float: rounded to whole days, under three quarters 'less than a day'")
	_check(Main.hidden_words_due(World.TALL_GRASS_COVER, Senses.STILL_TICKS, false, 0.0, 9)
		and not Main.hidden_words_due(0.0, Senses.STILL_TICKS, false, 0.0, 9)
		and not Main.hidden_words_due(World.TALL_GRASS_COVER, Senses.STILL_TICKS - 1, false, 0.0, 9)
		and not Main.hidden_words_due(World.TALL_GRASS_COVER, Senses.STILL_TICKS, false, 0.0, Senses.NOTICE_ALWAYS),
		"hidden in the grass: on cover, still Senses.STILL_TICKS, nobody adjacent")
	_check(not Main.hidden_words_due(World.TALL_GRASS_COVER, 99, true, Senses.DARK - 0.1, 9)
		and Main.hidden_words_due(World.TALL_GRASS_COVER, 99, true, 1.0, 9),
		"a carried light gives them away in the dark alone, not by day (enemy-ai's reading)")
	var sick: GridEntity = load(Main.RESIDENT).new()
	sick.person = "Oda"
	sick.trade = "cook"
	sick.ailing = "a fever"
	if _main._local_player() != null:
		var hints_kept: bool = Net.hints
		Net.hints = true
		_check(_main.context_hint_for(sick) == "LMB  interact   in bed with a fever", "the hint over someone in bed says it (515 amended; 560: interact; hints=on)")
		Net.hints = hints_kept
	sick.free()
	_check(Main.pile_words(PackedStringArray(["herbs"])) == "herbs" and Main.pile_words(PackedStringArray(["herbs", "dagger", "rope"])) == "herbs and 2 more"
		and Main.pile_words(PackedStringArray()) == "", "a pile's words: the first thing's short name, and how many more")
	# 555, ui's side: her bond read without a bar.
	_check(Main.bond_shown("fond") == "" and Main.bond_shown("devoted") == "devoted" and Main.bond_shown("sullen") == "sullen",
		"her step shows as its word, warm or cold; fond (the start) as nothing")
	_check(Main.bond_dropped("fond", "sullen") and Main.bond_dropped("close", "fond") and not Main.bond_dropped("sullen", "fond")
		and not Main.bond_dropped("", "sullen") and not Main.bond_dropped("fond", "fond"),
		"a drop is a colder step than last seen; warming, the same step or an unknown word is none")
	_check(Main.bond_words("Wren", "sullen") == "Wren hangs back" and Main.bond_words("Wren", "cooling") == "Wren is quiet"
		and Main.bond_words("Wren", "wary") == "Wren keeps her distance" and Main.bond_words("Wren", "apart") == "Wren walks apart"
		and Main.bond_words("Wren", "close") == "", "the hint's words per cold step; none for a warm one")
	var cut := Main.reason_short("you gave her " + "a long-named thing ".repeat(5))
	_check(Main.reason_short("you struck her") == "you struck her" and cut.length() <= 60 and cut.ends_with("…"), "a reason is cut to one row with an ellipsis")
	var pet: Companion = _main._own_companion()
	if pet != null and _main.pack_panel != null:
		var her := String(pet.name)
		var step_was := str(pet.bond_step)
		var why_was := str(pet.bond_why)
		pet.bond_step = "sullen"
		pet.bond_why = "you left her to fall alone"
		_main.pack_panel.open(pet)
		_check(_main.pack_panel.title_shown(false) == "%s's gear and pack" % her and _main.pack_panel.mood_shown() == ", sullen"
			and _main.pack_panel.mood_hover() == "you left her to fall alone", "her pack's title carries her step, the reason on hover")
		pet.bond_step = "fond"
		_main.pack_panel._refresh()
		_check(_main.pack_panel.mood_shown() == "", "at fond the title is plain")
		_main.pack_panel.open(null)
		pet.bond_step = "devoted"
		_main._refresh_world_map()
		var hers: Dictionary = {}
		for member: Dictionary in map.party:
			if str(member.get("name", "")) == her:
				hers = member
		_check(hers.get("mood", "") == "devoted" and WorldMapPanel.party_words(hers) == "%s, devoted" % her
			and hers.get("why", "") == "you left her to fall alone", "the map's party list reads her step too, warm ones included; the reason rides for the hover")
		_main._bond_seen[her] = "fond"
		pet.bond_step = "sullen"
		var lines_before: int = _main.talk.lines.size()
		_main._watch_bond()
		_check(_main._bond_hint == "%s hangs back" % her and _main.talk.lines.size() == lines_before + 1
			and _main.talk.lines[-1][2] == "%s hangs back: you left her to fall alone" % her, "her step drops: the HUD's hint and one party log line with the reason")
		_main._watch_bond()
		_check(_main.talk.lines.size() == lines_before + 1 and _main._bond_seen[her] == "sullen", "told once per drop; the step seen is kept")
		_main._bond_hint = ""
		_main._bond_seen[her] = "close"
		pet.bond_step = "fond"
		_main._watch_bond()
		_check(_main._bond_hint == "" and _main.talk.lines.size() == lines_before + 1 and _main._bond_seen[her] == "fond",
			"a drop to a warm step (close to fond) says nothing: no hint, no log line (companions' still, 2026-10-21)")
		pet.bond_step = step_was
		pet.bond_why = why_was
		_main._bond_seen.erase(her)
		_main._refresh_world_map()
	else:
		print("  (no companion in this world: her line's checks skipped)")


## 865 amended (10), D: a bubble keeps off the corner map as it is drawn (ui-design's look on fa784f2fd: the Minimap control's own rect is empty,
## its panel is drawn in _draw, so a bubble at the top right was laid on the map) and off the world map's button under it.
func _test_bubbles_keep_off_the_map() -> void:
	print("== a speech bubble keeps off the corner map and its button (865 amended (10)) ==")
	var map: Minimap = _main.minimap
	_check(map.texture != null and map.is_visible_in_tree(), "(the corner map is drawn)")
	var drawn: Rect2 = (map.view(Vector2(map.cells) / 2.0)["dest"] as Rect2).grow(3.0 * map.ui_scale())
	var blocks: Array = _main._bubble_keep_off()
	var covers_map := false
	var covers_button := false
	for block: Rect2 in blocks:
		covers_map = covers_map or block.encloses(drawn)
		covers_button = covers_button or (map.world_button != null and block.encloses(map.world_button.get_global_rect()))
	_check(drawn.has_area() and covers_map, "the map's frame as drawn %s is among the blocks %s" % [drawn, blocks])
	_check(covers_button, "and the world map's button")


func _test_minimap_turn() -> void:
	print("== the minimap turns with the view, the arrow is the body's facing (decision 535) ==")
	var map: Minimap = _main.minimap
	var north := Vector2(World.north)
	map.north_on_screen = Vector2.UP
	var shown := map.view(Vector2(map.cells) / 2.0)
	var middle := Minimap.to_screen((shown["centre"] as Vector2) - Vector2(0.5, 0.5), shown)
	var ahead := Minimap.to_screen((shown["centre"] as Vector2) - Vector2(0.5, 0.5) + north * 3.0, shown)
	_check(is_zero_approx(float(shown["angle"])) and (ahead - middle).normalized().is_equal_approx(Vector2.UP) == (north == Vector2.UP),
		"north up: no turn, a cell to the north draws above the middle (%s)" % [(ahead - middle).normalized()])
	var ok := true
	for screen_north: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		map.north_on_screen = screen_north
		shown = map.view(Vector2(map.cells) / 2.0)
		middle = Minimap.to_screen((shown["centre"] as Vector2) - Vector2(0.5, 0.5), shown)
		ahead = Minimap.to_screen((shown["centre"] as Vector2) - Vector2(0.5, 0.5) + north * 3.0, shown)
		ok = ok and (ahead - middle).normalized().is_equal_approx(screen_north) and Minimap.on_screen(north, shown).is_equal_approx(screen_north)
	_check(ok, "at four turns a cell to the north draws where the view puts north, and a body facing north points the same way")
	map.north_on_screen = Vector2.RIGHT
	map.big = true
	_check(is_zero_approx(map.turn()) and is_zero_approx(float(map.view(Vector2(map.cells) / 2.0)["angle"])), "the big map stays north-up (535 amended, maps)")
	map.big = false
	map.north_on_screen = Vector2.UP
	var player: GridEntity = _main._local_player()
	if player != null:
		var you: Dictionary = {}
		for mark: Dictionary in _main._minimap_marks():
			if mark["kind"] == "you":
				you = mark
		_check(not you.is_empty() and you["facing"] == Vector2(player.facing), "the you mark's facing is the body's replicated facing, not the camera's")


func _test_screenshot_key() -> void:
	print("== the screenshot key (decision 538): the folder, its fallback, the file's name ==")
	var ports := preload("res://tests/test_ports.gd")
	var own := ports.scratch("screenshots")  # Never the shared user://screenshots (release's rule).
	Net.screenshot_dir = own
	_check(Main.screenshot_folder() == [own, ""] and DirAccess.dir_exists_absolute(own), "screenshot_dir= is used, made if missing")
	var blocked := ports.scratch("shots_block")
	var file := FileAccess.open(blocked, FileAccess.WRITE)
	if file != null:
		file.store_string("a file where a folder is wanted")
		file.close()
	Net.screenshot_dir = blocked.path_join("inside")
	var fallen: Array = Main.screenshot_folder()
	_check(fallen[0] == Main.DEFAULT_SCREENSHOT_DIR and str(fallen[1]).contains("can't be written"),
		"a folder that can't be made falls back to the game's own and says so (%s)" % [fallen[1]])
	Net.screenshot_dir = ""
	_check(Main.screenshot_folder() == [Main.DEFAULT_SCREENSHOT_DIR, ""], "no setting: the game's own folder")
	_check(Main.screenshot_name("wilds", Vector2i(217, 195), 14.6, "20261019-113005") == "wilds_217-195_14h_20261019-113005.png",
		"the name: zone, cell, hour, clock; nobody's name or id")
	_check(Keys.DEFAULTS["screenshot"] == KEY_F12 and Keys.WORDS.has("screenshot"), "F12 by default, in the Options' key rows")
	# 538 amended: a joined client's World.zone is unnamed; the name is its loaded map's.
	var was_zone: String = World.zone.name
	var was_map: String = _main.map_name
	World.zone.name = ""
	_main.map_name = "wilds"
	_check(_main.zone_name_here() == "wilds", "a joined client (World's zone unnamed) names its loaded map in the file")
	World.zone.name = "castle"
	_check(_main.zone_name_here() == "castle", "a host names World's zone")
	World.zone.name = was_zone
	_main.map_name = was_map
	Net.screenshot_dir = ""  # The save itself is a windowed run's (--test-show=shot); headless has no picture to take.
	# Jeff's castle F12 (2026-10-22): one short line in the log, the path in the console.
	_check(Main.screenshot_words("wilds_128-16_17h_20261022-213005.png") == "screenshot saved: wilds_128-16_17h", "the log's line: the name without its stamp")
	# A town's read-out ("party" from "Town") goes to the big map's box, not the log.
	if _main.talk != null and _main.world_map_panel != null:
		var before: int = _main.talk.lines.size()
		_main._on_message("party", {"from": "Town", "text": "3 in town are on the dole (fed by the town, or hungry): its kitchen works for food first."})
		_main._refresh_world_map()
		_check(_main.talk.lines.size() == before and str(_main.world_map_panel.notes.get(_main.zone_name_here(), "")).begins_with("3 in town"),
			"the dole line: kept for the map's area box, not added to the talk log")
		_main.town_notes.clear()
		_main._on_message("party", {"from": "Server", "text": "You find yourself in the wilds."})
		_check(_main.talk.lines.size() == before + 1, "a Server line still goes to the log")
		# The game's own narration is plain dim text, a person's party line keeps its "[party]" and name, a true
		# notice has its own mark and no "[party]" (voice's, with the coordinator).
		var shown_of := func(index: int) -> String:
			var row := _main.talk._list.get_child(_main.talk._list.get_child_count() - 1 - index) as RichTextLabel
			return row.get_parsed_text()
		_main._on_message("party", {"from": "Server", "text": "You pick up 5 gold."})
		_main._on_message("party", {"from": "Wren", "text": "Over here."})
		_main._on_message("party", {"from": TalkPanel.NOTICE, "text": "Restarting in 30 s."})
		var notice_text: String = shown_of.call(0)
		var person_text: String = shown_of.call(1)
		var narration_text: String = shown_of.call(2)
		_check(narration_text == "You pick up 5 gold.", "the game's narration: just its words, no name, no [party] (%s)" % narration_text)
		_check(person_text == "[party] Wren: Over here.", "a person's party line keeps its [party] and its name (%s)" % person_text)
		_check(notice_text == "Notice: Restarting in 30 s." and not "[party]" in notice_text, "a true notice: its own mark, no [party] (%s)" % notice_text)
		var theme := UiTheme.theme()
		_check(theme != null and theme.has_color(&"mark", &"TalkNotice") and theme.has_color(&"words", &"TalkNotice") and theme.has_font(&"mark_font", &"TalkNotice")
				and theme.has_color(&"name", &"TalkName") and theme.has_font(&"name_font", &"TalkName")
				and theme.get_color(&"mark", &"TalkNotice") == UiTheme.color("rust"),
			"the notice's mark and words come from the theme's TalkNotice (rust mark), a speaker's name from TalkName: no colour or font of the panel's own")


func _test_aim() -> void:
	print("== the archery aim (ui's side): the angle, the arc's point, the pips, the loose command ==")
	var origin := Vector2(10.0, 10.0)
	var angle := (Vector2(16.0, 6.0) - origin).angle()
	var point := Main.aim_point(origin, angle, 5.0)
	_check(absf((point - origin).length() - 5.0) < 0.001 and absf((point - origin).angle() - angle) < 0.001,
		"the aim's point lies on the arc at the mouse's angle, any angle (%s)" % [point])
	_check(Main.aim_point(origin, 0.0, 3.0) == Vector2(13.0, 10.0) and Main.aim_point(origin, PI * 0.5, 3.0).is_equal_approx(Vector2(10.0, 13.0)),
		"x as 0, the grid's y as the second component")
	var bow := Items.verb_of("bow")
	_check(Main.aim_pips(bow, 0, 9) == 4 and Main.aim_pips(bow, 1, 9) == 4 and Main.aim_pips(bow, 2, 11) == 4 and Main.aim_pips(bow, 3, 13) == 3
			and Main.aim_pips(bow, 4, 15) == 2 and Main.aim_pips(bow, 4, 12) == 3 and Main.aim_pips(bow, -1, 5) == 0 and Main.aim_pips({}, 2, 9) == 0,
		"pips: the shot's strength at the aim's reach (decision 669): 4 from the snap and aimed (928), 4, 3, 2 in the bands (669 amended); none before the draw counts or without a bow")
	_check(Main.aimed_distance(3.2, 9) == 3.2 and Main.aimed_distance(0.4, 9) == Main.AIM_POINT_BLANK and Main.aimed_distance(20.0, 9) == 9.0
			and Main.aimed_distance(5.0, 0) == 0.0 and Main.aimed_distance(0.2, 1) == 1.0,
		"the aim reaches the mouse's distance (Jeff, v0.1.192: point blank): at least AIM_POINT_BLANK, at most the step's reach, none before the draw")
	_check(Main.aim_fade(0) == 0.0 and absf(Main.aim_fade(100) - 0.5) < 0.001 and Main.aim_fade(400) == 1.0, "the arc fades in over its first fifth of a second")
	# The cone of flight (combat's design, ui's side): the far end's points and the eased half-angle.
	var ends := Client3D.cone_points(origin, 0.0, 5.0, deg_to_rad(25.0))
	_check(ends.size() == Client3D.AIM_SEGMENTS + 1 and ends[0].is_equal_approx(origin + Vector2.from_angle(deg_to_rad(-25.0)) * 5.0)
		and ends[ends.size() - 1].is_equal_approx(origin + Vector2.from_angle(deg_to_rad(25.0)) * 5.0)
		and ends[Client3D.AIM_SEGMENTS / 2].is_equal_approx(origin + Vector2(5.0, 0.0))
		and Array(ends).all(func(p: Vector2) -> bool: return absf(p.distance_to(origin) - 5.0) < 0.001),
		"the cone's far end: the step's radius from the archer, the spread either side of the aim, the marker's point in the middle")
	_check(Client3D.eased_spread(-1.0, 0.4, 0.016) == 0.4 and Client3D.eased_spread(0.4, -1.0, 0.016) == -1.0
		and absf(Client3D.eased_spread(0.4, 0.2, World.TICK_DT * 0.5) - 0.3) < 0.0001 and Client3D.eased_spread(0.4, 0.2, World.TICK_DT * 2.0) == 0.2,
		"the drawn half-angle: the sim's at once from none, else eased toward it over a tick, never past it")
	var player_body: GridEntity = _main._local_player()
	_check(player_body == null or Main.spread_now(player_body) >= -1.0, "the sim's spread by name, -1 for none (the arc alone)")
	# Combat's (c): the body a standing swing would strike, by name, for the ring at its feet.
	if player_body != null and World.has_method("stand_target"):
		var beside := Vector2i(player_body.tile) + Vector2i(1, 0)
		var was := World.get_entity_at(beside)
		if was != null:
			World.despawn(was)
		var imp: GridEntity = _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "StandImp", "tile": beside})
		_check(imp != null and Main.stand_target_now(player_body, Vector2(beside) + Vector2(0.3, 0.2)) == imp,
			"the stand key's swing toward the cursor: the imp beside is who it would strike (the command's own direction snap)")
		_check(Main.stand_target_now(player_body, Vector2(player_body.tile)) == null and Main.stand_target_now(player_body, Vector2(player_body.tile) + Vector2(-1, 0)) == null,
			"the cursor on your own cell, or a way with no one: nobody")
		_check(Main.stand_target_now(null, Vector2(beside)) == null and Main.stand_target_now(player_body, Vector2(NAN, NAN)) == null, "no player or no ground point: nobody, no error")
		if imp != null:
			World.despawn(imp)
		# Combat's check: the ring never marks another player (can_target reads
		# owner_peer, which a body takes from its spawn spec's "peer", on a
		# client's mirror as on the host).
		var other: GridEntity = _main._spawn({"script": "res://sim/player.gd", "shape": "capsule", "name": "StandOther", "tile": beside, "peer": 4242})
		_check(other != null and other.owner_peer == 4242 and player_body.owner_peer != 0
				and Main.stand_target_now(player_body, Vector2(beside) + Vector2(0.3, 0.2)) == null,
				"another player beside: their peer from the spawn spec, and no ring on them (players don't strike players)")
		if other != null:
			World.despawn(other)
	else:
		print("  (no local body or no World.stand_target here: the stand ring's target check skipped)")
	var args := Main.loose_args(angle, Vector2i(16, 6))
	_check(args.get("at") == [16, 6] and absf(float(args.get("angle")) - angle) < 0.000001, "loose carries the angle and the arc's cell (%s)" % [args])
	_check(Main.loose_args(NAN, Vector2i(2, 3)) == {"at": [2, 3]}, "no aim: the old cell alone")
	var own: GridEntity = _main._local_player()
	if own != null:
		_main.aim_drawn = true
		_main._update_aim(own, false)
		_check(not _main.aim_drawn and _main._aim_since == 0, "the bow let go: the aim is dropped")
		_check(Main.range_now(own) == 0, "no bow drawn: no range step")
		# The shot state's fixed aim point steers the angle (the mouse is off-screen in a shot).
		var aim_origin := Iso.local_to_grid(own.position)
		_main._aim_fixed = aim_origin + Vector2(-4.0, 6.0)
		_main._update_aim(own, true)
		_check(absf(_main.aim_angle - Vector2(-4.0, 6.0).angle()) < 0.001 and _main.aim_drawn, "a fixed aim point sets the angle (%.3f)" % _main.aim_angle)
		# 928: let go in the nock, the server holds the loose till the pull: the aim stays where it was let go.
		var let_go: float = _main.aim_angle
		_main._loose_sent = true
		_main._aim_fixed = aim_origin + Vector2(5.0, -2.0)
		_main._update_aim(own, true)
		_check(absf(_main.aim_angle - let_go) < 0.001 and _main.aim_drawn, "the loose sent, the draw still up: the aim holds (%.3f, let go at %.3f)" % [_main.aim_angle, let_go])
		_main._update_aim(own, false)
		_check(not _main._loose_sent, "the draw down: the hold on the aim is cleared")
		_main._aim_fixed = Vector2(NAN, NAN)
		_main._update_aim(own, false)
	# 617: the view's offset from the archer: the lean alone without a lead; lean and lead held to the most together.
	_check(Client3D.lead_offset(Vector2(3.0, 0.0), Vector3.ZERO) == Vector3(3.0, 0.0, 0.0), "no lead: the WASD lean alone, as ever")
	var led := Client3D.lead_offset(Vector2(3.0, 0.0), Vector3(4.0, 0.0, 0.0))
	_check(absf(led.length() - Client3D.AIM_LEAD_CELLS) < 0.001 and led.x > 0.0, "lean and lead the same way: held to the most (%s)" % [led])
	var across := Client3D.lead_offset(Vector2(0.0, 1.0), Vector3(0.0, 0.0, -1.0))
	_check(across == Vector3.ZERO, "lean and lead opposed: they cancel")
	# Jeff (2026-10-22): the menu blocked the options screen. Now it steps aside and comes back.
	if _main.options_panel != null:
		var hud_was: bool = _main.get_node("HUD").visible
		_main._show_menu()
		_main._menu_options()
		_check(_main.options_panel.visible and _main.main_menu.visible and not _main.main_menu.front_shown(),
			"the main menu's Options: the options on top, the menu's front aside, its backdrop kept")
		_main.escape()
		_check(not _main.options_panel.visible and _main.main_menu.front_shown(), "Esc: the options close and the menu's front is back")
		_main.main_menu.visible = false
		_main.get_node("HUD").visible = hud_was
		var layer := _main.options_panel.get_parent() as CanvasLayer
		_check(layer != null and layer.get_parent() == _main and layer.layer > 1, "the options live on their own canvas layer over the HUD and the menu")
	# Jeff (2026-10-22): no HP number on the HUD.
	World.step()
	_main._on_world_ticked(World.tick)
	_check(not _main.hud.text.begins_with("HP"), "the HUD's line carries no HP number (%s)" % _main.hud.text)
	# Combat's ground telegraph (602, ui's side): the fill and the cells by name.
	_check(Client3D.telegraph_fill(100, 130, 100) == 0.0 and absf(Client3D.telegraph_fill(100, 130, 115) - 0.5) < 0.001
		and Client3D.telegraph_fill(100, 130, 140) == 1.0 and Client3D.telegraph_fill(100, 100, 100) == 1.0,
		"a telegraph fills from its start to its landing tick")
	var cone: Array = Main.telegraph_cells({"kind": "cone", "origin": [10, 10], "facing": [1, 0], "length": 4, "half_angle": 30})
	var has_class := ProjectSettings.get_global_class_list().any(func(e: Dictionary) -> bool: return str(e.get("class", "")) == "Telegraph")
	_check(cone.is_empty() == not has_class, "the cells come from combat's Telegraph when it is there (%d cells, class %s)" % [cone.size(), has_class])
	# Combat's stamina: "winded" on the state line while the replicated flag is true, read by name.
	var winded_body: GridEntity = load(Main.RESIDENT).new()
	_check(not Main.is_winded(winded_body) and not Main.is_winded(null), "no winded flag on a body (or no body): not winded")
	if "winded" in winded_body:
		winded_body.set("winded", true)
		_check(Main.is_winded(winded_body), "the flag set: winded")
	winded_body.free()


func _test_down_screen() -> void:
	print("== the down screen (587, ui's side): the words, the hold's fill, the state ==")
	_check(DownScreen.title_words(false) == "MORTALLY WOUNDED" and DownScreen.title_words(true) == "ALL HAVE FALLEN", "the title, and everyone's fall")
	_check(DownScreen.count_words(12, 0) == "12 s" and DownScreen.count_words(-3, 0) == "0 s" and DownScreen.count_words(12, 20) == "all come back in 20 s",
		"the count: the blood's seconds, or everyone's wait")
	_check(DownScreen.hold_fill(0.0) == 0.0 and absf(DownScreen.hold_fill(1.0) - 0.5) < 0.001 and absf(DownScreen.hold_fill(2.5) - 0.25) < 0.001,
		"the hold fills over each two-second step of the heart")
	var screen: DownScreen = _main.down_screen
	if screen == null:
		print("  (no down screen in this scene: its checks skipped)")
		return
	var holds: Array = []
	screen.slow_heart.connect(func(held: bool) -> void: holds.append(held))
	var bled := [0]
	screen.bleed_out.connect(func() -> void: bled[0] += 1)
	screen.show_state(true, 25, 120, false, 0)
	_check(screen.visible and screen._hold.disabled and screen._why.text == DownScreen.UNBLESSED_WHY and screen._title.text == "MORTALLY WOUNDED" and screen._count.text == "25 s",
		"downed and unblessed: the screen, the hold dim with its reason")
	screen.show_state(true, 25, 80, true, 0)
	_check(not screen._hold.disabled and not screen._why.visible, "blessed: the hold is theirs")
	screen._hold_down()
	_check(screen.is_held() and holds == [true], "the hold pressed: slow_heart held")
	screen._hold_up()
	_check(not screen.is_held() and holds == [true, false], "let go: slow_heart released")
	screen.show_state(true, 25, 40, true, 20)
	_check(screen._title.text == "ALL HAVE FALLEN" and screen._count.text == "all come back in 20 s", "everyone down: the title and the wait")
	screen._bleed.pressed.emit()
	_check(bled[0] == 1, "Bleed Out asks to go")
	screen.show_state(false, 0, 0, false, 0)
	_check(not screen.visible, "up again: the screen goes")
	_main._on_message("return", {"all_fallen": 20})
	_check(_main.all_fallen_left() == 20, "the return message's all_fallen starts the count (%d)" % _main.all_fallen_left())
	_main._on_message("return", {"all_fallen": 0})
	_check(_main.all_fallen_left() == 0, "all_fallen 0 calls it off")
	_main._return_told = {"by": "Aldous", "where": "temple", "seconds": 0, "near_death": true}
	_main._return_at = Time.get_ticks_msec() / 1000.0
	_check(_main.return_shown() == "Aldous brought you back from near death", "the at-once return's line")
	_main._return_told = {}


## The town status sheet (624, ui's side): the words from today's keys, N
## and the map's row, Esc, economy's rows by key.
## The quest tracker (747, ui's side): Player.quest as nine names, the done
## ones checked in green, the way back once ready; hidden with no quest.
func _test_quest_tracker() -> void:
	print("== the quest tracker (747, ui's side): Player.quest's things, checked as done, the way back when ready ==")
	var panel: QuestPanel = _main.quest_panel
	_check(panel != null and panel.get_parent() == _main.get_node("HUD") and not panel.visible, "the tracker is on the HUD, hidden with no quest")
	var own: Player = _main._local_player()
	var was: Dictionary = own.quest
	var items: Array = []
	for i in 9:
		items.append({"name": "Robber %d" % i, "done": i < 3})
	own.quest = {"title": "Clear the barrow", "giver": "the fallen knight", "items": items, "ready": false}
	await get_tree().process_frame
	var rows := panel.rows()
	_check(panel.visible and panel._title.text == "Clear the barrow" and rows.size() == QuestPanel.MAX_ROWS
			and rows[0][1].text == "Robber 3" and not rows[0][0].done and rows[2][1].text == "Robber 5"
			and rows[0][1].theme_type_variation == &"QuestLine" and not panel._return.visible,
			"the quest shown at the card's cap: its title, the open things first (three), \"and 6 more\" last, no way back yet")
	_check(rows[3][0] == null and rows[3][1].text == "and 6 more" and rows[3][1].theme_type_variation == &"QuestMore",
			"the last row says how many more there are, in the mock's dim, with no mark")
	var few := [{"name": "Brand the Ox", "done": true}, {"name": "Robbers 3/5", "done": false}, {"name": "The fallen knight", "done": false}]
	own.quest = {"title": "Clear the barrow", "giver": "the fallen knight", "items": few, "ready": false}
	await get_tree().process_frame
	rows = panel.rows()
	_check(rows.size() == 3 and rows[0][1].text == "Robbers 3/5" and rows[2][1].text == "Brand the Ox" and rows[2][0].done
			and rows[2][1].theme_type_variation == &"QuestDone" and rows[2][1].get_theme_color("font_color") == UiTheme.color("friend"),
			"three things fit whole: the open ones first, the done one last, ticked, in green")
	_check(panel.theme_type_variation == &"QuestCard", "the card is the theme's QuestCard pane")
	own.quest = {"title": "Clear the barrow", "giver": "the fallen knight", "items": items, "ready": false}
	await get_tree().process_frame
	for item: Dictionary in items:
		item["done"] = true
	own.quest = {"title": "Clear the barrow", "giver": "the fallen knight", "items": items, "ready": true}
	await get_tree().process_frame
	_check(panel.rows().size() <= QuestPanel.MAX_ROWS - 1 and panel._return.visible and panel._return.text == "Return to the fallen knight."
			and panel.rows().size() + panel._return_rows() <= QuestPanel.MAX_ROWS,
			"all done: the line back, \"Return to the fallen knight.\", and rows and line within the cap (%d rows + %d)" % [panel.rows().size(), panel._return_rows()])
	await get_tree().process_frame
	_check(panel.get_combined_minimum_size().y <= 316.0 and panel.size.x <= 600.0 * panel.get_viewport_rect().size.y / 2160.0 + 0.5,
			"the card at its cap is inside the mock's 600 x 316 units (%s)" % panel.size)
	var right := panel.get_viewport_rect().size.x
	_check(panel.position.x + panel.size.x <= right and panel.position.y >= Minimap.CORNER_TOP + Minimap.CORNER_SIZE,
			"it sits at the right, under the corner map (%s)" % panel.position)
	own.quest = {}
	await get_tree().process_frame
	_check(not panel.visible, "the quest over: the tracker hides")
	await _test_quest_card_place_and_windows(panel, own)
	own.quest = was


## The quest card's place and the windows over it (747 amended (7), ui's side;
## Jeff, v0.1.210: "the quest overlay for barrows stayed with me after logging
## out, going to bear cave" and "that quest window overlaps the inventory
## window"). The place: only in the quest's "zones", never in an unknown one,
## anywhere with no key. The windows: never drawn over or under an open one,
## back RETURN_SECONDS after the last has gone.
func _test_quest_card_place_and_windows(panel: QuestPanel, own: Player) -> void:
	var pack_was: bool = _main.pack_panel.shown
	_main.pack_panel.shown = false  # An open pack window would cover the card: the cases below are about the place.
	var items := [{"name": "Robber", "done": false}]
	own.quest = {"title": "Clear the barrow", "giver": "the fallen knight", "items": items, "ready": false, "zones": ["barrow", "barrow_deep"]}
	var zone_was := panel.zone_of
	var windows_was := panel.windows_of
	var here := ["bear_cave"]
	panel.zone_of = func() -> String: return here[0]
	panel.windows_of = func() -> Array: return []
	panel._clear = QuestPanel.RETURN_SECONDS  # The pack, open over the card's place till now, has been let go for good.
	await get_tree().process_frame
	panel.step(QuestPanel.RETURN_SECONDS * 2.0)  # No window over it for a while: the return wait is over.
	_check(not panel.visible, "the barrow's quest in the bear's cave: no card")
	here[0] = ""
	panel.show_quest(own.quest)
	panel.step(0.0)
	_check(not panel.visible, "a zone not known yet (a login, the first frames after a zone change): no card, not even for a frame")
	here[0] = "barrow_deep"
	panel.step(0.0)
	_check(panel.visible, "in the barrow's depths: the card")
	here[0] = "barrow"
	panel.step(0.0)
	_check(panel.visible, "in the barrow: the card")
	here[0] = "town"
	panel.step(0.0)
	_check(not panel.visible, "back in town with the quest still held: no card")
	var keyless: Dictionary = own.quest.duplicate()
	keyless.erase("zones")
	own.quest = keyless
	panel.step(0.0)
	_check(panel.visible, "a quest with no zones (an older server, a quest with no place): the card anywhere, as before")
	_check(_main._quest_zone() == "" or _main._quest_zone() == str(World.zone.name), "Main's zone for the card is the loaded zone's or none")
	# The windows, with a stand-in control and then the real ones.
	here[0] = "barrow"
	own.quest = {"title": "Clear the barrow", "giver": "the fallen knight", "items": items, "ready": false, "zones": ["barrow"]}
	panel.step(0.0)
	var window := Control.new()
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main.get_node("HUD").add_child(window)
	panel.windows_of = func() -> Array: return [window]
	var card := Rect2(panel.position, panel.size)
	window.position = card.position + Vector2(-300.0, 0.0)
	window.size = Vector2(300.0 - QuestPanel.OVERLAP_MARGIN / 2.0, card.size.y)
	panel.step(0.0)
	_check(not panel.visible, "a window ending a few pixels off the card still hides it (the margin)")
	window.size = Vector2(300.0 - QuestPanel.OVERLAP_MARGIN * 2.0, card.size.y)
	panel.step(QuestPanel.RETURN_SECONDS * 2.0)
	_check(panel.visible, "a window well clear of the card: shown")
	window.size = Vector2(400.0, card.size.y)
	panel.step(0.0)
	_check(not panel.visible, "a window over the card: hidden")
	window.visible = false
	panel.step(QuestPanel.RETURN_SECONDS * 0.4)
	_check(not panel.visible, "the window closed: the card waits (no flicker while one is dragged across it)")
	panel.step(QuestPanel.RETURN_SECONDS * 0.4)
	_check(not panel.visible, "...still waiting")
	panel.step(QuestPanel.RETURN_SECONDS * 0.4)
	_check(panel.visible, "...and returns once the window has been gone for the wait")
	window.visible = true
	panel.step(0.0)
	_check(not panel.visible, "the window opened again: hidden at once")
	window.queue_free()
	# The real windows: the invariant, at the screen's own height and a taller one.
	panel.windows_of = windows_was
	var open_was: bool = _main.pack_panel.shown
	var win := get_window()
	var scale_was := [win.content_scale_mode, win.content_scale_aspect, win.content_scale_size]
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for height: int in [1080, 1440]:
		# The headless window cannot be resized: the content size sets the lines the HUD is laid out on.
		win.content_scale_size = Vector2i(int(round(height * 16.0 / 9.0)), height)
		await get_tree().process_frame
		await get_tree().process_frame
		_check(int(panel.get_viewport_rect().size.y) == height, "the HUD laid out on %d lines (%s)" % [height, panel.get_viewport_rect().size])
		for shown in [false, true]:
			_main.pack_panel.shown = shown
			await get_tree().process_frame
			panel.step(QuestPanel.RETURN_SECONDS * 2.0)
			var card_now := Rect2(panel.position, panel.size).grow(QuestPanel.OVERLAP_MARGIN)
			var clash := false
			for control: Variant in _main._quest_windows():
				var c := control as Control
				if c != null and is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().intersects(card_now):
					clash = true
			_check(not (clash and panel.visible), "at %d lines with the pack %s: the card is never drawn over or under an open window (%s)" % [height, "open" if shown else "shut", card_now])
			if shown and clash:
				_check(not panel.visible, "at %d lines the pack window reaches the card's place: the card is hidden" % height)
			_main.pack_panel.shown = false
	win.content_scale_mode = scale_was[0]
	win.content_scale_aspect = scale_was[1]
	win.content_scale_size = scale_was[2]
	_main.pack_panel.shown = open_was
	panel.zone_of = zone_was
	panel.windows_of = windows_was
	_main.pack_panel.shown = pack_was


## A talking monster's deals as buttons (629, ui's side).

func _test_boss_marks() -> void:
	print("== 752, ui's side: a named one's name on its plate and target, a boss's skull and bar ==")
	var bar: BossBar = _main.boss_bar
	_check(bar != null and bar.get_parent() == _main.get_node("HUD") and not bar.visible, "the boss bar is in the HUD, hidden with no boss in sight")
	_check(BossBar.given_name_of(null) == "" and not BossBar.is_boss(null), "nobody: no name, no boss")
	var player: GridEntity = _main._local_player()
	if player == null:
		print("  (no local player on the host: the live path skipped)")
		return
	var beside := Vector2i(-1, -1)
	for near: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if World.is_walkable(player.tile + near) and World.get_entity_at(player.tile + near) == null:
			beside = player.tile + near
			break
	if beside.x < 0:
		print("  (no free cell beside the player: the live path skipped)")
		return
	var robber: Monster = _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "name": "BossRobber", "tile": beside}) as Monster
	if robber == null:
		_check(false, "a monster spawned beside the player")
		return
	_check(_main._display_name(robber) == "the creature" and _main.boss_in_sight() == null, "one of no kind: \"the creature\", never its node name (752, dungeon's side), and no boss")
	robber.given_name = "Crake"
	_check(_main._display_name(robber) == "Crake" and BossBar.given_name_of(robber) == "Crake" and _main.boss_in_sight() == null,
		"a named robber: his name for the target, and he is no boss")
	var client := Client3D.new()  # Never in the tree: _sync_named reads only the puppet.
	var puppet := Node3D.new()
	var plate := Label3D.new()
	plate.name = "Name"
	puppet.add_child(plate)
	client._sync_named(robber, puppet)
	_check(plate.text == "Crake" and plate.get_node_or_null("BossMark") == null and puppet.get_meta("name_tint") == Color.WHITE,
		"his nameplate reads Crake, plain white, no skull")
	robber.given_name = "Brand the Ox"
	robber.boss = true
	client._sync_named(robber, puppet)
	var mark := plate.get_node_or_null("BossMark") as Sprite3D
	_check(plate.text == "Brand the Ox" and mark != null and mark.texture != null and mark.no_depth_test and puppet.get_meta("name_tint") == Client3D.BOSS_NAME,
		"the boss's nameplate: his name in brass with the skull over it")
	_check(_main.boss_in_sight() == robber, "beside the player, he is the boss in sight")
	await get_tree().process_frame
	_check(bar.visible and bar.boss == robber and bar._title.text == "Brand the Ox" and is_equal_approx(bar.share(), 1.0)
		and bar.bar_rect().size.x > 0.0 and absf(bar.bar_rect().get_center().x - bar.get_viewport_rect().size.x / 2.0) < 1.0,
		"the bar shows at the top centre, his name over it, full (%s, %s)" % [bar.visible, bar.share()])
	robber.hp = maxi(1, int(robber.max_hp / 2))
	_check(absf(bar.share() - float(robber.hp) / float(robber.max_hp)) < 0.001, "hurt, the bar falls with his hp")
	robber.boss = false
	client._sync_named(robber, puppet)
	_check(plate.get_node_or_null("BossMark") == null and _main.boss_in_sight() == null, "no longer a boss: the skull goes, and the bar's boss")
	await get_tree().process_frame
	_check(not bar.visible, "the bar hides with no boss in sight")
	robber.boss = true
	robber.hp = 0
	_check(_main.boss_in_sight() == null, "a fallen boss is not in sight")
	puppet.free()
	client.free()
	World.despawn(robber)
	await get_tree().process_frame


func _test_deal_window() -> void:
	print("== a talking monster's deals as buttons (629, ui's side): E greets him, his offers open the window, a button sends the offer ==")
	var offers: Array = [{"id": "deal:7", "kind": "deal", "title": "Face the draugr", "words": "Return the gold.",
		"what": {"offering": 8, "least": 8, "most": 32, "steps": [8, 16, 32]}, "accept": "give", "cost": 8}]
	var steps: Array[int] = [8, 16, 32]
	var cost_alone: Array[int] = [5]
	_check(DealPanel.first_deal(offers) == offers[0] and DealPanel.first_deal([]).is_empty() and DealPanel.first_deal([{"id": "x", "words": "none"}]).is_empty()
			and DealPanel.steps_of(offers[0]) == steps and DealPanel.steps_of({"cost": 5}) == cost_alone and DealPanel.step_words(16) == "16 gold"
			and DealPanel.purse_words(20, steps) == "You have 20 gold." and DealPanel.purse_words(5, steps) == "You have 5 gold; he asks 8 at the least.",
		"the first deal with steps, its sums least first (its cost alone without steps), a button's words, the purse line short or not")
	var panel: DealPanel = _main.deal_panel
	if panel == null:
		_check(false, "the deal window exists")
		return
	panel.show_deals("the draugr", offers, 20, 0)
	var buttons := panel._buttons.get_children()
	_check(panel.visible and panel._title.text == "the draugr" and panel._words.text == "Return the gold." and buttons.size() == 3
			and not buttons[0].disabled and not buttons[1].disabled and buttons[2].disabled,
		"shown: his name, his words, a button a step, the ones a purse of 20 covers enabled (%d buttons)" % buttons.size())
	panel.set_purse(40)
	_check(not buttons[2].disabled, "the purse grown: the dearest button enabled")
	var sent: Array = []
	panel.offered.connect(func(id: String, amount: int) -> void: sent.append([id, amount]))
	(buttons[1] as Button).pressed.emit()
	_check(sent == [["deal:7", 16]], "a button offers the deal's id with its sum (%s)" % [sent])
	# 548 amended, ui's side: paid once, faced again for nothing.
	var again: Array = [{"id": "deal:7:again", "kind": "deal", "title": "Face the draugr again", "words": "Again, then.",
		"what": {"level": "normal", "steps": []}, "accept": "take", "cost": 0}]
	var free: Array[int] = [0]
	_check(DealPanel.first_deal(again) == again[0] and DealPanel.steps_of(again[0]) == free and DealPanel.steps_of({"id": "x"}).is_empty()
			and DealPanel.first_deal([{"id": "x", "words": "none", "cost": 0, "what": {"steps": [0]}}]) != {},
		"a deal with no steps and cost 0 is one free step; one with no cost given is none")
	panel.show_deals("the draugr", again, 0, 0)
	var free_buttons := panel._buttons.get_children()
	_check(panel.visible and free_buttons.size() == 1 and (free_buttons[0] as Button).text == "Face him again" and not free_buttons[0].disabled
			and panel._purse.text == "You have 0 gold.",
		"the free deal: one button, no sum, \"Face him again\", enabled with an empty purse (%d buttons)" % free_buttons.size())
	sent.clear()
	(free_buttons[0] as Button).pressed.emit()
	_check(sent == [["deal:7:again", 0]], "and it offers the deal's id with gold 0 (%s)" % [sent])
	# His "no" (dungeon's; Jeff trapped in the barrow, a plain click only talking): a button after his deal's, or alone.
	var no: Dictionary = {"id": "deal:7:refuse", "kind": "deal", "title": "Refuse", "words": "Refuse him, and he fights you for it.",
		"what": {"steps": []}, "accept": "take", "cost": 0}
	panel.show_deals("the draugr", [offers[0], no], 20, 0)
	var with_no := panel._buttons.get_children()
	_check(with_no.size() == 4 and (with_no[3] as Button).text == DealPanel.NO_WORDS and not with_no[3].disabled
			and panel._words.text == "Return the gold." and panel._strike.text == "Shift+click: strike" and panel._strike.visible,
		"his no: one more button after the sums, enabled, the deal's words kept; the strike line shown (%d buttons)" % with_no.size())
	sent.clear()
	(with_no[3] as Button).pressed.emit()
	_check(sent == [["deal:7:refuse", 0]], "the no offers its id with gold 0 (%s)" % [sent])
	panel.show_deals("the draugr", [no, offers[0]], 2, 0)
	var poor := panel._buttons.get_children()
	_check(poor.size() == 4 and (poor[3] as Button).text == DealPanel.NO_WORDS and poor[0].disabled and not poor[3].disabled,
		"a poor purse, the no first: the sums still shown, disabled, the no beside them")
	panel.show_deals("the draugr", [no], 2, 0)
	var alone := panel._buttons.get_children()
	_check(alone.size() == 1 and (alone[0] as Button).text == DealPanel.NO_WORDS and not alone[0].disabled
			and panel._words.text == "Refuse him, and he fights you for it.",
		"the no alone: its words, one button")
	panel.show_deals("the draugr", [again[0], no], 0, 0)
	var again_no := panel._buttons.get_children()
	_check(again_no.size() == 2 and (again_no[0] as Button).text == "Face him again" and (again_no[1] as Button).text == DealPanel.NO_WORDS,
		"paid once: Face him again, then the no")
	# 747, ui's side: the fallen knight's quest step, as AstralKnight.offers_for gives it.
	var ask := {"id": "quest:9:ask", "kind": "deal", "title": AstralKnight.ASK_TITLE, "words": AstralKnight.ASK_WORDS,
		"what": {"level": "quest", "steps": []}, "accept": "take", "cost": 0}
	sent.clear()
	panel.show_deals("the fallen knight", [ask], 0, 0)
	var quest_buttons := panel._buttons.get_children()
	(quest_buttons[0] as Button).pressed.emit()
	_check(DealPanel.is_quest(ask) and quest_buttons.size() == 1 and (quest_buttons[0] as Button).text == AstralKnight.ASK_TITLE
			and not quest_buttons[0].disabled and not panel._purse.visible and not panel._strike.visible and sent == [["quest:9:ask", 0]],
		"the fallen knight's ask: one button, its title, no gold and no strike line, sending gold 0 (%s)" % [sent])
	# 747 amended (5), ui's side: the fallen knight once his quest is done, words only.
	var done := {"id": "quest:9:done", "kind": "deal", "title": "", "words": AstralKnight.DONE,
		"what": {"level": "quest", "steps": []}, "accept": DealPanel.WORDS_ONLY, "cost": 0}
	sent.clear()
	panel.show_deals("the fallen knight", [done], 0, 7)
	var done_buttons := panel._buttons.get_children()
	_check(panel.visible and panel._title.text == "the fallen knight" and panel._words.text == AstralKnight.DONE
			and done_buttons.size() == 1 and (done_buttons[0] as Button).text == DealPanel.FAREWELL_WORDS
			and not panel._purse.visible and not panel._strike.visible,
		"his quest done: his words in his name, one Farewell, no purse or strike line")
	(done_buttons[0] as Button).pressed.emit()
	_check(not panel.visible and panel.entity_id == 0 and sent.is_empty(), "Farewell closes the window and sends nothing (%s)" % [sent])
	panel.show_deals("the draugr", [again[0], no], 0, 0)
	_check(panel._purse.visible and panel._strike.visible, "the draugr again: the purse and strike lines back")
	panel.show_deals("the draugr", [], 20, 0)
	_check(not panel.visible and panel.entity_id == 0, "empty offers (a pact on): closed")
	_main.escape()
	# The dock (ui-design's deal mock): the person window's place, its foot on the foot margin and its right edge left of the pack's
	# reserved rect, the person window's width, growing upward; the shared close mark closes it and sends nothing.
	panel.show_deals("the draugr", [offers[0]], 20, 0)
	for i in 3:
		await get_tree().process_frame
	var dock := panel.get_global_rect()
	var screen := get_viewport().get_visible_rect()
	var reserved := PackPanel.reserved_rect(screen)
	_check(absf(dock.end.x - (reserved.position.x - float(BarterPanel.DOCK_GAP))) < 1.0 and absf(dock.end.y - (screen.end.y - float(UiTheme.constant("margin")))) < 1.0,
		"the deal window at the person window's dock: right edge DOCK_GAP left of the reserved rect, foot on the foot margin (%s)" % [dock])
	_check(is_equal_approx(dock.size.x, float(BarterPanel.CHAT_WIDTH + 10) + panel.get_theme_stylebox(&"panel").get_minimum_size().x) and not dock.intersects(reserved),
		"the person window's width (its chat's plus the pane's margins: %s), and clear of the pack's rect" % [dock.size.x])
	var closed_sends: Array = []
	panel.offered.connect(func(id: String, gold_sent: int) -> void: closed_sends.append([id, gold_sent]))
	panel._close.pressed.emit()
	_check(not panel.visible and closed_sends.is_empty(), "the close mark closes the deal window and sends nothing")
	# The live path on the host: a seated draugr beside the player, E on him, the least sum, the pact.
	var player: GridEntity = _main._local_player()
	if player == null or not Net.is_authority():
		print("  (no local player on the host: the live path skipped)")
		return
	var beside := Vector2i(-1, -1)
	for near: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if World.is_walkable(player.tile + near) and World.get_entity_at(player.tile + near) == null:
			beside = player.tile + near
			break
	if beside.x < 0:
		print("  (no free cell beside the player: the live path skipped)")
		return
	var draugr: GridEntity = _main._spawn({"script": "res://sim/draugr.gd", "shape": "capsule", "name": "DealDraugr", "tile": beside,
		"kind": "draugr", "props": Level.MONSTER_TYPES["draugr"].duplicate()})
	if draugr == null:
		_check(false, "a draugr spawned beside the player")
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var least: int = int(Draugr.deals()[0]["gold"])
	World.add_gold(player.player_id, least - World.gold_of(player.player_id), "the test purse")
	_main.gold = least
	_check(_main.talks_peaceably(draugr), "seated, the draugr talks peaceably (npc's 648)")
	_main._open_talk(draugr)
	_check(panel.visible and panel.entity_id == draugr.get_instance_id() and panel._buttons.get_child_count() == Draugr.deals().size() + 1
			and (panel._buttons.get_child(Draugr.deals().size()) as Button).text == DealPanel.NO_WORDS and not (panel._buttons.get_child(0) as Button).disabled and (panel._buttons.get_child_count() < 2 or (panel._buttons.get_child(1) as Button).disabled),
		"E on him: his offers open the window on him, a button a deal, the least one enabled for a purse of %d (%s)" % [least, panel.visible])
	(panel._buttons.get_child(0) as Button).pressed.emit()
	_main._update_deal()
	_check(draugr.get("state") == Draugr.State.PACT and not draugr.peaceable and World.gold_of(player.player_id) == 0 and not panel.visible,
		"the least sum pressed: his pact begins, the gold his, he is no longer peaceable and the window closes (%s, %s)" % [draugr.get("state"), panel.visible])
	_main._open_talk(draugr)
	_check(not panel.visible, "E on him in a pact: the window stays closed")
	# The speaker laid to rest (playtest's look_bossbar2): his body stays, vacated, and the window left open closes; peaceable again, holding
	# his cell, it stays.
	draugr.peaceable = true
	draugr.holds_cell = true
	panel.show_deals("the draugr", [offers[0]], 20, draugr.get_instance_id())
	_main._update_deal()
	_check(panel.visible, "a peaceable speaker holding his cell: the window stays")
	draugr.holds_cell = false
	_main._update_deal()
	_check(not panel.visible and panel.entity_id == 0, "the speaker holds no cell (laid to rest): the window closes")
	draugr.holds_cell = true
	World.despawn(draugr)
	await get_tree().process_frame
	await get_tree().process_frame


## A Y pressed under the arrival card is kept and answers once when the card clears (TASK 7: guidea7's pond offer, Y "sent an answer: false",
## the card lifting 597 ms later). The resident's standing offer is the one here; her own offer to lead is companion_test's.
func _test_held_yes() -> void:
	print("
== a Y pressed under the arrival card is kept and answers once when it clears ==")
	var card: ArrivalCard = _main.arrival_card
	if card == null or _main._local_player() == null:
		_check(false, "the arrival card and a local player exist")
		return
	var press_yes := func() -> void:
		var ev := InputEventKey.new()
		ev.keycode = int(Keys.bound.get("yes", Keys.DEFAULTS.get("yes", KEY_Y)))
		ev.pressed = true
		_main._unhandled_input(ev)
	var standing_was: String = _main.standing_title
	var sent_was: int = _main._chat_sent_at
	var holding_was: bool = card.holding
	var view_was: Client3D = _main._client3d
	var stand_in := Client3D.new()  # The scene has no 3D view here: _arriving asks for one, so the row is given an empty one (no frame runs in it).
	_main._client3d = stand_in
	_main._yes_held = false
	_main._chat_sent_at = -100000
	_main.standing_title = "(a test offer) Bring Bram home"
	card.holding = true
	_check(_main._arriving(), "the card holding: the world is arriving")
	press_yes.call()
	_main._answer_held_yes()
	_check(_main._chat_sent_at == -100000 and _main._yes_held, "Y under the card sends nothing, and is kept")
	card.holding = false
	_main._answer_held_yes()
	_check(_main._chat_sent_at != -100000 and not _main._yes_held, "the card lifted: the kept Y answers (a say goes out)")
	var said_at: int = _main._chat_sent_at
	_main._answer_held_yes()
	_check(_main._chat_sent_at == said_at, "and only once")
	# The offer lapses under the card: the kept Y has nothing to answer, and is not kept for the next one.
	_main._chat_sent_at = -100000
	card.holding = true
	press_yes.call()
	_main.standing_title = ""
	card.holding = false
	_main._answer_held_yes()
	_check(_main._chat_sent_at == -100000 and not _main._yes_held, "an offer gone by the time the card lifts: nothing sent")
	# No offer stood when Y was pressed under the card: not kept (a Y with nothing to answer would answer the next offer).
	card.holding = true
	press_yes.call()
	_check(not _main._yes_held, "Y under the card with no offer standing is not kept")
	card.holding = false
	# Other keys are dropped under the card as before.
	_main.standing_title = "(a test offer) Bring Bram home"
	card.holding = true
	var other := InputEventKey.new()
	other.keycode = KEY_H
	other.pressed = true
	_main._unhandled_input(other)
	_check(not _main._yes_held, "another key under the card is not kept")
	card.holding = holding_was
	_main.standing_title = standing_was
	_main._chat_sent_at = sent_was
	_main._yes_held = false
	_main._client3d = view_was
	stand_in.free()


## A note on a door, read (643, ui's side; npc's "notes" message).
## The zone arrival card (660, ui's side), its clock stepped by hand.
func _test_arrival_card() -> void:
	print("== the zone arrival card (660, ui's side): the dark in and out, the name's while, a restart mid-arrival ==")
	var card: ArrivalCard = _main.arrival_card
	if card == null:
		_check(false, "the arrival card exists")
		return
	card.set_process(false)  # The test's clock, not the frames'.
	_check(_main.zone_display_name() == str(_main.level.get("display_name", "")).strip_edges() and not _main.zone_display_name().contains("/"),
			"the name shown is the level's display name, as the map shows it (%s), never an id" % _main.zone_display_name())
	card.begin("The Wilds")
	_check(card.showing and card.visible and card.zone_name == "The Wilds" and card._dark == 0.0 and card._name.text == "The Wilds" and not card._line.visible,
			"begin: the card up, the dark from clear, the name set, no line without one")
	card.advance(0.1)
	var halfway := card._dark
	card.advance(0.15)
	_check(halfway > 0.3 and halfway < 0.6 and is_equal_approx(card._dark, ArrivalCard.DARK_ALPHA) and card.name_alpha() == 1.0 and card._dark_rect.color.a < 0.95,
			"the dark in over 0.2 s to %.2f, never black (%.2f at 0.1 s); the name with it" % [card._dark, halfway])
	card.advance(0.25)
	card.finish()
	card.advance(0.15)
	var lifting := card._dark
	card.advance(0.2)
	_check(lifting > 0.0 and lifting < ArrivalCard.DARK_ALPHA and card._dark == 0.0 and card.showing and card.name_alpha() == 1.0,
			"finish at 0.5 s: the dark lifts over 0.3 s (%.2f at 0.15 s), the name stays over the world" % lifting)
	card.advance(0.55)
	var held := card.name_alpha()
	card.advance(0.3)
	var leaving := card.name_alpha()
	card.advance(0.3)
	_check(held == 1.0 and leaving > 0.3 and leaving < 0.7 and not card.showing and not card.visible,
			"the name readable until 1.5 s from begin (%.2f at 1.4 s), fading over 0.4 s (%.2f at 1.7 s), the card gone by 2 s" % [held, leaving])
	card.begin("The Hills", "Where the goats go.")
	card.advance(0.1)
	var dark_before := card._dark
	card.begin("The Dwarven Halls")
	_check(is_equal_approx(card._dark, dark_before) and card.zone_name == "The Dwarven Halls" and card.showing and not card._line.visible,
			"begin while up: the dark goes on from where it is (%.2f), the name restarts, the old line goes" % dark_before)
	card.advance(0.1)
	_check(card._dark > dark_before, "and keeps coming in")
	card.finish()
	card.advance(2.5)
	_check(not card.showing, "then it ends as any")
	card.begin("The Wilds", "A line.")
	_check(card._line.visible and card._line.text == "A line.", "a line given shows under the name")
	card.advance(3.0)
	var long_build := card.name_alpha()
	card.finish()
	card.advance(0.2)
	var after_long := card.name_alpha()
	card.advance(0.5)
	_check(long_build == 1.0 and after_long == 1.0 and card.name_alpha() == 0.0 and not card.showing,
			"a long build: the name holds through it and leaves 0.3 s after finish (%.2f, %.2f)" % [long_build, after_long])
	_check(ArrivalCard.breath_at(0.0) > 0.69 and ArrivalCard.breath_at(0.0) < 0.71 and ArrivalCard.breath_at(ArrivalCard.BREATH_PERIOD / 4.0) > 0.89,
			"the rule breathes between 0.5 and 0.9")
	# 660 amended (12): after finish() the card holds till the view is steady, or HOLD_CAP; then it lifts and says how.
	var told: Array = []
	var on_lift := func(how: String, msec: int) -> void: told.append([how, msec])
	card.lifted.connect(on_lift)
	var steady_now := [false]
	card.steady_when = func() -> bool: return steady_now[0]
	card.begin("The Hold")
	card.advance(0.3)
	_check(card.finish() and card.holding, "finish() with a steadiness to ask: the card is holding")
	card.advance(1.0)
	_check(card.holding and is_equal_approx(card._dark, ArrivalCard.DARK_ALPHA) and card.name_alpha() == 1.0 and told.is_empty(),
		"held while the view is not steady: the dark and the name as they were, nothing told")
	steady_now[0] = true
	card.advance(0.016)
	_check(not card.holding and told.size() == 1 and told[0][0] == "steady" and int(told[0][1]) >= 1000 and int(told[0][1]) < 1100,
		"steady: the card lifts and says so, with the ms it was held (%s)" % [told])
	card.advance(0.5)
	_check(card._dark == 0.0 and card.showing and card.name_alpha() > 0.0, "and the dark lifts over DARK_OUT, the name staying its while")
	card.advance(2.0)
	_check(not card.showing, "and the card ends")
	steady_now[0] = false
	told.clear()
	card.begin("The Cap")
	card.advance(0.3)
	card.finish()
	card.advance(ArrivalCard.HOLD_CAP - 0.1)
	_check(card.holding and told.is_empty(), "a view that is never steady: held right up to the cap")
	card.advance(0.2)
	_check(not card.holding and told.size() == 1 and told[0][0] == "cap" and int(told[0][1]) >= 2500, "the cap: the card lifts and says cap (%s)" % [told])
	card.advance(3.0)
	card.begin("The Dropped")
	card.finish()
	card.begin("A Crossing Again")
	_check(not card.holding, "a crossing begun while holding drops the hold")
	card.advance(3.0)
	card.steady_when = Callable()
	told.clear()
	card.begin("No Ask")
	card.advance(0.3)
	_check(not card.finish() and not card.holding, "with nothing to ask the card lifts at finish() as before, no hold")
	card.advance(3.0)
	card.lifted.disconnect(on_lift)
	card.set_process(true)


## Room names mid-screen (665, ui's side): the level's rooms, the card's
## say, the player walking in.
func _test_room_names() -> void:
	print("== room names mid-screen (665, ui's side): level.json rooms, say() after the zone's name, in and out ==")
	var warnings: Array[String] = []
	var rooms := Level.rooms_from({"rooms": {"hall": {"name": "The Hall of Urns", "rect": [10, 10, 4, 3]},
		"crypts": {"name": "The Crypts", "rects": [[20, 10, 2, 2], [22, 12, 2, 2]], "cells": [[30, 30]]},
		"nameless": {"rect": [0, 0, 2, 2]}, "nowhere": {"name": "Nowhere"}, "flat": {"name": "Flat", "rect": [1, 1, 0, 3]}}}, warnings)
	_check(rooms.size() == 2 and rooms["hall"]["name"] == "The Hall of Urns" and (rooms["crypts"]["rects"] as Array).size() == 3 and warnings.size() == 4,
			"rooms read: a rect, several rects and cells; no name, no extent or a flat rect left out with a warning each (%d read, %d warnings)" % [rooms.size(), warnings.size()])
	var made := {"rooms": rooms}
	_check(Level.room_at(made, Vector2i(13, 12)) == "hall" and Level.room_at(made, Vector2i(14, 12)) == "" and Level.room_at(made, Vector2i(23, 13)) == "crypts"
			and Level.room_at(made, Vector2i(30, 30)) == "crypts" and Level.room_at(made, Vector2i(5, 5)) == "" and Level.room_at({}, Vector2i.ZERO) == "",
			"the room at a cell: inside its rect (the far edge outside), any of its rects or cells, none elsewhere")
	var card: ArrivalCard = _main.arrival_card
	var player: GridEntity = _main._local_player()
	if card == null or player == null:
		_check(false, "the arrival card and a local player exist")
		return
	card.set_process(false)
	card.say("")
	_check(not card.showing, "say(\"\") shows nothing")
	card.say("The Hall of Urns")
	card.advance(0.25)
	_check(card.showing and card.zone_name == "The Hall of Urns" and card._dark == 0.0 and card._dark_rect.color.a == 0.0 and card.name_alpha() == 1.0 and not card._line.visible,
			"say: the name mid-screen as a zone's, no dark, no line")
	card.say("The Hall of Urns")
	_check(card._next.is_empty() and card._since > 0.2, "the name showing already is not said again")
	card.advance(2.0)
	_check(not card.showing, "and leaves as a zone's name does (1.5 s hold, 0.4 s fade)")
	card.begin("The Ossuary")
	card.advance(0.3)
	card.say("The Hall of Urns")
	_check(card.zone_name == "The Ossuary" and card._next == "The Hall of Urns", "a room said during a crossing waits for the zone's name")
	card.finish()
	card.advance(1.4)
	_check(card.showing and card.zone_name == "The Ossuary", "the zone's name holds its while (%.2f)" % card._since)
	card.advance(0.5)
	_check(card.showing and card.zone_name == "The Hall of Urns" and card._dark == 0.0 and card._next.is_empty(), "then the room's name follows, no dark (%s)" % card.zone_name)
	card.begin("The Deep")
	card.say("The Crypts")
	card.begin("The Hall of Fallen Souls")
	_check(card.zone_name == "The Hall of Fallen Souls" and card._next.is_empty(), "a crossing drops a room name still waiting")
	card.finish()
	card.advance(3.0)
	_check(not card.showing, "and ends")
	# The player walking in: the level's rooms set round its cell.
	var here: Vector2i = player.tile
	var kept: Variant = _main.level.get("rooms")
	_main.level["rooms"] = Level.rooms_from({"rooms": {"here": {"name": "The Hall of Urns", "rect": [here.x, here.y, 1, 1]}}}, warnings)
	_main._room_here = ""
	_main._room_left_at.clear()
	_main._update_room()
	_check(card.showing and card.zone_name == "The Hall of Urns" and _main._room_here == "here", "stepping into a named room says its name (%s)" % card.zone_name)
	card.finish()
	card.advance(3.0)
	var zone_was: Variant = _main.level.get("display_name")
	_main.level["display_name"] = "The Ossuary"
	_main.level["rooms"] = {}
	_main._update_room()
	_check(_main._room_here.is_empty() and _main._room_left_at.has("here") and card.showing and card.zone_name == "The Ossuary",
		"stepping out says the zone's name and notes the leaving (665 amended)")
	card.finish()
	card.advance(3.0)
	_main.level["rooms"] = Level.rooms_from({"rooms": {"here": {"name": "The Hall of Urns", "rect": [here.x, here.y, 1, 1]}}}, warnings)
	_main._update_room()
	_check(not card.showing and _main._room_here == "here", "back within 10 s: nothing said (no nagging at a doorway)")
	_main._room_here = ""
	_main._room_left_at["here"] = Time.get_ticks_msec() - Main.ROOM_AGAIN_MSEC - 1
	_main._update_room()
	_check(card.showing and card.zone_name == "The Hall of Urns", "back after 10 s: said again")
	card.finish()
	card.advance(3.0)
	# Arriving inside a room is one card, the room's (665 amended): the zone's card, up, takes the room's name in place.
	_main._room_here = ""
	_main._room_left_at.clear()
	card.begin("The Ossuary")
	card.advance(0.3)
	_main._update_room()
	_check(card.showing and card.zone_name == "The Hall of Urns" and card._next.is_empty() and card._name.text == "The Hall of Urns",
		"arriving inside a room: the one card reads the room's name, none queued behind (%s)" % card.zone_name)
	card.finish()
	card.advance(3.0)
	# The same words on the place line and the big map's title, from one source.
	var spot_places: Variant = _main.level.get("places")
	_main.level["places"] = {}
	_check(_main.place_text(player) == "The Hall of Urns" and Level.where_name(_main.level, player.tile) == "The Hall of Urns",
		"inside a room the place line reads its name, as the card did (%s)" % _main.place_text(player))
	_main.level["rooms"] = {}
	_check(_main.place_text(player) == "The Ossuary" and Level.where_name(_main.level, player.tile) == "The Ossuary",
		"outside every room the zone's (%s)" % _main.place_text(player))
	_main.level["rooms"] = Level.rooms_from({"rooms": {"here": {"name": "The Hall of Urns", "rect": [here.x, here.y, 1, 1]}}}, warnings)
	_main._place_tile = Vector2i(-99999, -99999)
	_main._refresh_place(player)
	_check(_main.minimap.title == "The Hall of Urns", "the big map's title reads it too (%s)" % _main.minimap.title)
	if spot_places == null:
		_main.level.erase("places")
	else:
		_main.level["places"] = spot_places
	if zone_was == null:
		_main.level.erase("display_name")
	else:
		_main.level["display_name"] = zone_was
	if kept == null:
		_main.level.erase("rooms")
	else:
		_main.level["rooms"] = kept
	_main._room_here = ""
	_main._room_left_at.clear()
	card.set_process(true)


## The admin panel (672): the console's shapes release's scripts read, the
## gate, the quest reset's card, the panel.
## Feel tuning's window (673, ui's side): a row a field, its kind's
## control, a change taken and marked, reset, save and load in a scratch
## folder, the arena's pick at a cell; nothing away from a local host.
func _test_tuning_panel() -> void:
	print("== the tuning panel (673, ui's side): rows, apply, reset, save, load, the arena ==")
	var panel: TuningPanel = _main.tuning_panel
	if panel == null:
		_check(false, "the tuning panel exists")
		return
	var mode := Net.mode
	var kept_dir := Tuning.save_dir
	Net.mode = Net.Mode.CLIENT
	panel.open()
	_check(not panel.visible, "a joined client: F7's panel does not open")
	Net.mode = Net.Mode.HOST
	Tuning.save_dir = preload("res://tests/test_ports.gd").scratch("tuning_saves")
	DirAccess.make_dir_recursive_absolute(Tuning.save_dir)
	for old in DirAccess.get_files_at(Tuning.save_dir):
		DirAccess.remove_absolute(Tuning.save_dir.path_join(old))
	_main.tuning_panel_toggled.emit()
	_check(panel.visible and panel._rows.size() == Tuning.fields().size(), "F7: open, a row a field (%d of %d)" % [panel._rows.size(), Tuning.fields().size()])
	var kinds := {}
	for path: String in panel._rows:
		var entry: Dictionary = panel._rows[path]
		kinds[entry["kind"]] = entry["control"] if entry["control"] != null else entry["value"]
	_check(kinds.get("float") is HSlider and kinds.get("int") is HSlider and kinds.get("bool") is CheckBox and kinds.get("ints") is LineEdit,
			"a slider a number, a checkbox a bool, a typed line a list (%s)" % [kinds.keys()])
	_check(TuningPanel.parse_typed("4, 8 12", "ints") == [4.0, 8.0, 12.0] and TuningPanel.parse_typed("x", "float") == null
			and TuningPanel.parse_typed("0.5", "float") == 0.5 and TuningPanel.shown([4, 8]) == "4, 8",
			"typed numbers and lists read and shown")
	var was := World.swing_base
	_check(panel.set_value("combat.swing_base", was + 2.0) and is_equal_approx(World.swing_base, was + 2.0) and panel.marked("combat.swing_base"),
			"a change takes at once and its row is marked (%s)" % World.swing_base)
	panel._typed("items.bow.steps", "4, 6, 8, 10, 12")  # The bow's five steps (928).
	_check(Items.verb_of("bow").get("steps") == [4, 6, 8, 10, 12] and panel.marked("items.bow.steps"), "a typed list takes (%s)" % [Items.verb_of("bow").get("steps")])
	panel._typed("combat.swing_base", "lots")
	_check(is_equal_approx(World.swing_base, was + 2.0), "a word typed for a number changes nothing")
	panel.reset("items.bow.steps")
	_check(not panel.marked("items.bow.steps") and panel.marked("combat.swing_base"), "a row's reset: that one back, the other kept")
	panel._filter.text = "swing_base"
	panel._show_rows()
	_check(panel.shown_rows() >= 1 and panel.shown_rows() < panel._rows.size(), "the filter narrows the rows (%d)" % panel.shown_rows())
	panel._filter.text = ""
	panel._show_rows()
	var saved := panel.save()
	_check(not saved.is_empty() and TuningPanel.saves().size() == 1, "save: one file in the save folder (%s)" % saved)
	panel.reset_all()
	_check(is_equal_approx(World.swing_base, was) and not panel.marked("combat.swing_base"), "reset all: the repo's values")
	_check(panel.load_save(TuningPanel.saves()[0]) == 1 and is_equal_approx(World.swing_base, was + 2.0) and panel.marked("combat.swing_base"),
			"load: the save's change back and marked")
	panel.reset_all()
	# 673 step 2: the view's feel among the camera fields, ui's, set live.
	Tuning.register_source("camera", _main._camera_value, _main._set_camera_value, Main.camera_fields)  # As Main does in a host.
	var camera_rows := Tuning.fields().filter(func(row: Dictionary) -> bool: return str(row["path"]).begins_with("camera."))
	var no_view := _main._client3d == null  # Without the 3D view a camera field has no value, so no kind.
	_check(camera_rows.any(func(row: Dictionary) -> bool: return row["path"] == "camera.inside_pitch" and row["owner"] == "ui" and (no_view or row["kind"] == "float"))
			and camera_rows.any(func(row: Dictionary) -> bool: return row["path"] == "camera.draw_pull_rate" and row["owner"] == "combat")
			and camera_rows.any(func(row: Dictionary) -> bool: return row["path"] == "camera.telegraph_flash_msec" and (no_view or row["kind"] == "int"))
			and camera_rows.size() == Main.CAMERA_FIELDS.size(), "the camera's feel in the panel, ui's (%d rows)" % camera_rows.size())
	if _main._client3d != null:
		_check(panel.set_value("camera.inside_pitch", 80.0) and is_equal_approx(_main._client3d.inside_pitch, 80.0), "a camera field set live (%s)" % _main._client3d.inside_pitch)
		panel.reset_all()
		_check(is_equal_approx(_main._client3d.inside_pitch, Client3D.INSIDE_PITCH), "and back")
	panel.pick("dummy")
	_check(panel.picking == "dummy", "the arena's dummy waits for a cell")
	_main.escape()
	_check(panel.picking.is_empty() and panel.visible, "Esc lets the pick go, the panel kept")
	panel.close()
	_check(not panel.visible, "closed")
	Tuning.save_dir = kept_dir
	Net.mode = mode


func _test_admin_panel() -> void:
	print("== the admin panel (672): one dispatcher, the gate, quests reset, the panel ==")
	# Release's scripts: stage.sh and deploy_box.ps1 read the protocol out of
	# "version" (sed 's/.*protocol \\([0-9a-f]*\\).*/'); deploy.sh needs "stop"
	# and "restart" to answer starting "restarting"; "players" leads with a count.
	var version: String = _main.admin_command("version")
	var protocol := RegEx.create_from_string("protocol ([0-9a-f]+)").search(version)
	_check(protocol != null and protocol.get_string(1) == Net.protocol(), "version: \"protocol <hex>\" as stage.sh and deploy_box read it (%s)" % version)
	var stopping: String = _main.admin_command("stop 600 update")
	_main.admin_command("restart cancel")
	var restarting: String = _main.admin_command("restart 600 test")
	var cancelled: String = _main.admin_command("restart cancel")
	_check(stopping.begins_with("restarting") and restarting.begins_with("restarting") and cancelled == "restart cancelled",
			"stop and restart answer starting \"restarting\", as deploy.sh tests (%s)" % stopping.left(30))
	var players: String = _main.admin_command("players")
	_check(RegEx.create_from_string("^\\d+ connected").search(players) != null, "players: its count line first (%s)" % players.get_slice("\n", 0))
	var help: String = _main.admin_command("help")
	var lines := AdminPanel.help_from(help)
	_check(lines.size() == Main.CONSOLE_HELP.size() and lines.all(func(each: String) -> bool: return each.contains(":"))
			and lines.any(func(each: String) -> bool: return each.begins_with("go <zone>"))
			and lines.any(func(each: String) -> bool: return each.begins_with("quests reset")),
			"help: one line a command, \"name args: what it does\", go and quests reset among them (%d)" % lines.size())
	_check(_main.admin_command("go wilds").contains("name the player") and _main.admin_command("quests reset").contains("name the player"),
			"from the console, go and quests reset ask for the player")
	var me: Player = _main._local_player()
	if me != null:
		# 672 amended: everything quest-shaped goes (Jeff: "so that things can be tested properly").
		var record: PlayerRecord = _main._records.get(_main._peer_ids.get(me.owner_peer, Net.player_id))
		if record != null:
			record.caches = ["test_cache"]
			record.care = {"test_hut": "gold"}
			record.care_given = {"test_hut": {"herbs": 1}}
			_main.mark_player(record.player_id, Main.BLESSED)
		var everything: String = _main.admin_command("quests reset", me)
		_check(record != null and record.caches.is_empty() and record.care.is_empty() and record.care_given.is_empty()
				and not Main.BLESSED in record.marks and everything.contains("caches searched") and everything.contains("the healer's care"),
				"quests reset all: the caches searched, the healer's care and the draugr's blessing go too (%s)" % everything)
		var all_reset: String = _main.admin_command("quests reset", me)
		var giver_reset: String = _main.admin_command("quests reset Nobody Here", me)
		var gone: String = _main.admin_command("go no_such_map", me)
		_check(all_reset.contains("quests reset (") and giver_reset.begins_with("quests reset: no quest giver Nobody Here")
				and gone.contains("no_such_map"),
				"the panel's own player: all reset (%s), a giver not here named, go to no map refused (%s)" % [all_reset, gone])
	# The gate: the host's own player, or an id on the list; nobody else.
	var kept_admins: PackedStringArray = Net.admins
	Net.admins = PackedStringArray()
	_check(Main.admin_peer_allowed(Net.local_id, "") and not Main.admin_peer_allowed(4242, "someone") and not Main.admin_peer_allowed(4242, ""),
			"no list: only the host's own player")
	Net.admins = PackedStringArray(["someone"])
	_check(Main.admin_peer_allowed(4242, "someone") and not Main.admin_peer_allowed(4243, "else"), "on the list: allowed; anyone else not")
	Net.admins = kept_admins
	# The quest reset's card: only that player's asks go.
	var card := {"asks": [{"id": "a1", "by": "p1"}, {"id": "a2", "by": "p2"}, {"id": "a3", "by": "p1"}], "standing": {"p1": {"trust": 3}}}
	var dropped := Main.card_without(card, "p1")
	_check(dropped == (["a1", "a3"] as Array[String]) and (card["asks"] as Array).size() == 1 and card["standing"].has("p1"),
			"a giver's card: that player's asks dropped (%s), the other's kept, his trust of them kept" % [dropped])
	# The panel: F10 only for an admin; its line, history, confirm.
	var panel: AdminPanel = _main.admin_panel
	if panel == null:
		_check(false, "the admin panel exists")
		return
	_check(_main.admin_allowed() == (_main._local_player() != null), "the host with a player of its own may open it")
	var sent: Array[String] = []
	var catch := func(line: String) -> void: sent.append(line)
	panel.ran.connect(catch)
	panel.help_lines = []
	_main.open_admin()
	_check(panel.visible and sent == (["help"] as Array[String]) and panel.zone == _main.zone_name_here(), "F10: open, the help asked for, the zone known (%s)" % [sent])
	panel.on_reply({"line": "help", "text": help})
	_check(panel._help.item_count == lines.size(), "the help reply fills the list (%d)" % panel._help.item_count)
	panel._filter.text = "quests"
	panel._show_help()
	_check(panel._help.item_count == 1, "the filter narrows it (%d)" % panel._help.item_count)
	_check(panel._help.get_item_text(0) == AdminPanel.command_of(str(panel._help.get_item_metadata(0))) and not panel._help.get_item_text(0).contains(": ")
			and panel._help.get_item_tooltip(0).contains(": ") and AdminPanel.command_of("go <zone> [player]: you (or him) to a zone") == "go <zone> [player]",
			"the list shows a command and its arguments, the whole line its tooltip (%s)" % panel._help.get_item_text(0))
	panel.run("players")
	panel.run("zones")
	panel.run("zones")
	_check(panel.history == (["players", "zones"] as Array[String]), "the typed lines kept, a repeat once (%s)" % [panel.history])
	sent.clear()
	panel.zone = "test_zone"
	panel._reset_this_room()
	_check(sent.is_empty() and panel._reset_room.text.contains("again"), "reset this room: pressed once, it asks again")
	panel._reset_this_room()
	_check(sent == (["zone reset test_zone"] as Array[String]), "pressed again: run (%s)" % [sent])
	panel.ran.disconnect(catch)
	panel.close()
	_check(not panel.visible, "closed")


func _test_door_note() -> void:
	print("== a note on the door (643, ui's side): npc's notes by zone, E on or facing the cell reads it, Esc or moving off puts it back ==")
	var sheet: NoteSheet = _main.note_sheet
	var player: GridEntity = _main._local_player()
	if sheet == null or player == null:
		_check(false, "the note sheet and a local player exist")
		return
	var zone: String = _main.zone_name_here()
	var here: Vector2i = player.tile
	var ahead: Vector2i = player.tile + player.facing
	var text := "Away in the hills. Back when I can."
	_main._on_message("notes", {"zone": "elsewhere/nowhere", "notes": [{"tile": [here.x, here.y], "text": "Not here."}]})
	_check(_main.note_at(here).is_empty() and _main.note_cell_by(player) == _main.NONE, "another zone's notes are not read here")
	_main._on_message("notes", {"zone": zone, "notes": [{"tile": [ahead.x, ahead.y], "text": text}, {"tile": [0, 0], "text": ""}]})
	_check(_main.note_at(ahead) == text and _main.note_at(Vector2i(0, 0)).is_empty() and _main.note_cell_by(player) == ahead,
			"the zone's notes by cell (an empty text is no note); the cell faced has one (%s)" % [_main.note_cell_by(player)])
	_main._tap_e(player)
	_check(sheet.visible and sheet.tile == ahead and sheet.text == text and sheet._words.text == text and sheet._title.text == NoteSheet.TITLE,
			"E facing the note: the sheet shows its text under its title (%s)" % sheet.visible)
	_main._update_note()
	_check(sheet.visible, "still facing it: the sheet stays")
	_main.escape()
	_check(not sheet.visible and sheet.text.is_empty(), "Esc puts the note back")
	_main._on_message("notes", {"zone": zone, "notes": [{"tile": [here.x, here.y], "text": text}]})
	_check(_main.note_at(ahead).is_empty() and _main.note_cell_by(player) == here, "the list replaced whole: the note is on the player's own cell now")
	_main._tap_e(player)
	_check(sheet.visible and sheet.tile == here, "E on the cell reads it")
	_main._on_message("notes", {"zone": zone, "notes": []})
	_main._update_note()
	_check(not sheet.visible and _main.note_at(here).is_empty() and not _main.zone_notes.has(zone), "an empty list clears the zone's notes and closes the sheet")
	_main._on_message("notes", {"zone": zone, "notes": [{"tile": [here.x + 5, here.y + 5], "text": text}]})
	_main._tap_e(player)
	_check(not sheet.visible, "a note five cells off is not read from here")
	_main._on_message("notes", {"zone": zone, "notes": []})
	_check(_main._note_hover != null and not _main._note_hover.visible and _main._note_hover.text == NoteSheet.HOVER_WORD,
			"the hover word at the cursor reads \"%s\", hidden off a note's cell" % NoteSheet.HOVER_WORD)


func _test_town_sheet() -> void:
	print("== the town status sheet (624, ui's side): today's facts in words, N, the map's row, economy's rows by key ==")
	_check(TownSheet.title_words("Umbrage", "village") == "Umbrage, a village" and TownSheet.title_words("Umbrage", "") == "Umbrage"
			and TownSheet.title_words("Oakford", "inn town") == "Oakford, an inn town",
		"the heading: the name and its stage, bare before the stages")
	_check(TownSheet.held_words("the Blood Rot") == "Held by the Blood Rot." and TownSheet.held_words("") == "", "who holds it, in the map's words; nothing for nobody")
	_check(TownSheet.people_words(["farmer", "farmer", "hunter", "priest"]) == "4 people: 2 farmers, a hunter, a priest."
			and TownSheet.people_words(["innkeeper"]) == "1 person: an innkeeper." and TownSheet.people_words([]) == "No one is about."
			and TownSheet.people_words(null) == "You haven't seen who lives here.",
		"the people from the bodies seen, counted by trade; none about; away words from elsewhere")
	_check(TownSheet.buildings_words({"well": {"state": "planned"}, "forge": {"state": "standing"}, "temple": {"state": "planned", "progress": 0.5},
			"walls": {"state": "damaged"}, "inn": {"state": "planned", "progress": 0.1}, "kitchen": {"state": "standing"}})
			== "Standing: the forge, the kitchen. Building: the inn, begun, the temple, half built. Damaged: the walls. Planned: the well."
			and TownSheet.buildings_words({}) == "" and TownSheet.progress_words(0.9) == "nearly done",
		"the buildings: standing, building with a word of progress, damaged, planned")
	_check(TownSheet.when_words("summer", 14) == "Summer, day 14." and TownSheet.when_words("", 3) == "Day 3.", "the season and the day")
	_check(TownSheet.economy_lines({}).is_empty() and TownSheet.economy_lines({"why": "you don't know that town"}) == ["You don't know that town"],
		"economy's rows: none before its message; a why alone")
	var rows := TownSheet.economy_lines({"town": "wilds/held", "name": "Umbrage", "mood": "uneasy", "treasury": 150,
		"officials": [{"name": "Hob", "trade": "priest", "paid": true}, {"name": "Tam", "trade": "guard", "paid": false}],
		"dole": 3, "hungry": 2, "sick": 1, "needs": [{"id": "wood", "short": 0.8, "bring": 20}, {"id": "herbs", "short": 0.2, "bring": 4}],
		"strain": {"days": 4, "of": 10, "why": "hunger"},
		"sought": [{"trade": "smith"}, {"trade": "healer"}], "next_stage": {"stage": "village", "needs": [{"what": "people", "have": 5, "need": 8}, {"what": "priest", "have": 0, "need": 1}, {"what": "gold", "have": 110, "need": 150}]}})
	_check(rows == ["Umbrage is uneasy.", "Treasury: 150 gold.", "Officials: Hob the priest, Tam the guard (unpaid).", "3 fed by the town, 2 hungry, 1 sick.",
			"Needs: wood, badly (bring 20); herbs, a little (bring 4).", "Umbrage seeks a smith and a healer.", "To be a village: 3 more people, a priest and 40 more gold.",
			"Strained 4 days of 10: hunger, the store short of food."],
		"economy's rows by key: the mood, the treasury, the officials with unpaid, fed and hungry, needs worst first, the sought, the next stage, the strain (%s)" % [rows])
	_check(TownSheet.strain_words({"days": 0, "of": 10, "why": ""}) == "" and TownSheet.strain_words({"days": 3, "of": 10, "why": ""}) == "Strained 3 days of 10."
			and TownSheet.strain_words({"days": 1, "of": 10, "why": "too few people (3 of 8)"}) == "Strained 1 day of 10: too few people (3 of 8)."
			and TownSheet.strain_words({"days": 7, "of": 10, "why": "the forge out of use"}) == "Strained 7 days of 10: the forge out of use."
			and TownSheet.economy_lines({"town": "wilds/held", "name": "Umbrage", "strain": {"days": 0, "of": 10, "why": ""}}).is_empty(),
		"the strain line (649, ui's side): none unstrained, the days alone without a reason (captives), economy's reason as it names it")
	_check(TownSheet.strain_words({"days": 0, "of": 10, "why": "", "settling": {"days": 3, "of": 7}}) == "Settling, 3 of 7 days calm."
			and TownSheet.strain_words({"days": 0, "of": 10, "why": "", "settling": {"days": 0, "of": 7}}) == "Settling, 0 of 7 days calm."
			and TownSheet.strain_words({"days": 1, "of": 10, "why": "hunger", "settling": {"days": 0, "of": 7}}) == "Strained 1 day of 10: hunger, the store short of food. Settling, 0 of 7 days calm."
			and TownSheet.economy_lines({"town": "wilds/held", "name": "Held", "strain": {"days": 0, "of": 10, "why": "", "settling": {"days": 6, "of": 7}}}) == ["Settling, 6 of 7 days calm."]
			and TownSheet.strain_words({"days": 0, "of": 10, "why": ""}) == "",
		"after a fall (649 amended (3), ui's side): the calm days of the wait to rise, after the strain sentence on a strained day, nothing without the key")
	_check(TownSheet.join_and(["a smith"]) == "a smith" and TownSheet.join_and(["a", "b", "c"]) == "a, b and c"
			and TownSheet.need_words({"what": "standing:walls", "have": 0, "need": 1}) == "the walls standing" and TownSheet.need_words({"what": "guard", "have": 0, "need": 2}) == "2 guards",
		"the joins and a next stage's need in words")
	_check(Keys.DEFAULTS["town"] == KEY_N and Keys.WORDS.has("town"), "N opens the sheet by default, in the Options' key rows")
	var sheet: TownSheet = _main.town_panel
	if sheet == null:
		print("  (no town sheet in this scene: its checks skipped)")
		return
	var zone: String = _main.zone_name_here()
	var id := "%s/oakford" % zone
	var states_was: Dictionary = _main.town_states.duplicate()
	var stages_was: Dictionary = _main.town_stages.duplicate()
	_main.town_states[id] = {"forge": {"state": "standing"}, "temple": {"state": "planned", "progress": 0.5}}
	_main.town_stages[id] = "hamlet"
	_main.toggle_town()
	var lines := sheet.lines_shown()
	_check(sheet.visible and sheet.town == id and lines[0] == "Oakford, a hamlet", "N: the sheet for the town whose ground the player stands on, its name and stage (%s)" % lines[0])
	var asked_at: int = _main._town_sheet_asked.get(id, -1)
	_check(asked_at >= 0 and _main.town_sheets.has(id) and str(_main.town_sheets[id].get("why", "")) == "you don't know that town"
			and "You don't know that town" in lines,
		"opening it asks economy for its rows (the host answers itself): a town the sim has no record of gets its why line (%s)" % [lines])
	_main.open_town(id)
	_check(int(_main._town_sheet_asked.get(id, -1)) == asked_at, "opened again at once: not asked again within TOWN_SHEET_ASK_MSEC")
	lines = sheet.lines_shown()
	var residents := 0
	for entity in World.entities():
		if entity is Resident and entity.spawned:
			residents += 1
	_check((residents == 0 and "No one is about." in lines) or (residents > 0 and lines[1].begins_with("%d p" % residents)),
		"the people counted from the bodies seen on this ground (%d: %s)" % [residents, lines[1]])
	_check("Standing: the forge. Building: the temple, half built." in lines and lines[lines.size() - 1].ends_with("day %d." % Townsfolk.day_of(World.steps)),
		"the buildings in words, the season and day last (%s)" % [lines])
	_main.escape()
	_check(not sheet.visible, "Esc closes it")
	_main.open_town("%s/nowhere" % zone)
	_check(sheet.visible and sheet.lines_shown()[0] == "No town" and TownSheet.none_words() in sheet.lines_shown(), "an untold town: No town")
	_main.town_states["elsewhere/mill"] = {"kitchen": {"state": "standing"}}
	_main.world_map_panel.towns = _main.town_states
	_main.world_map_panel.town_clicked.emit("elsewhere/mill")
	lines = sheet.lines_shown()
	_check(sheet.visible and sheet.town == "elsewhere/mill" and lines[0] == "Mill" and TownSheet.away_words() in lines,
		"the map's town row opens its sheet; from elsewhere the people are unseen (%s)" % [lines])
	_main._on_message("town_sheet", {"town": "elsewhere/mill", "name": "Mill", "treasury": 40, "mood": "safe"})
	lines = sheet.lines_shown()
	_check("Mill is safe." in lines and "Treasury: 40 gold." in lines, "economy's message for it fills its rows at once (%s)" % [lines])
	_main.toggle_town()
	_check(not sheet.visible, "N again closes it")
	_main.town_states = states_was
	_main.town_stages = stages_was
	_main.town_sheets.erase("elsewhere/mill")
	_main.town_sheets.erase(id)
	_main.town_sheets.erase("%s/nowhere" % zone)
	_main._town_sheet_asked.clear()
	_main.world_map_panel.towns = _main.town_states


func _test_card_page() -> void:
	print("== her card page (618, ui's side): the words, the chart, the state read, C and Esc ==")
	_check(CardPage.held_words({"id": "draugr", "words": "the draugr's blessing", "teacher": "the draugr"}) == "I hold the draugr's blessing; the draugr taught it to me."
		and CardPage.held_words({"id": "x", "words": "the rot ward"}) == "I hold the rot ward." and CardPage.held_words({"id": "x"}) == "",
		"a learned thing in her voice: the words and the teacher, never the id")
	_check(CardPage.first_person("You lean to strength: in a fight you trust your arm.") == "I lean to strength: in a fight I trust my arm."
		and CardPage.first_person("You are as handy one way in a fight as another.") == "I am as handy one way in a fight as another.",
		"the words said to her, said by her")
	var table: Dictionary = CompanionCard.focus_rules().get("words", {})
	_check(CardPage.lean_words("stealth") == CardPage.first_person(str(table.get("stealth"))) and CardPage.lean_words("") == CardPage.first_person(str(table.get("")))
		and CardPage.lean_words("stealth").begins_with("I lean to") and CardPage.lean_words("").begins_with("I am"),
		"her lean's sentence and the even hand's come from the focus words her own voice uses (%s)" % CardPage.lean_words("stealth"))
	_check(CardPage.AXES[0][1] == "Fighting" and CardPage.AXES[1][1] == "Magic" and CardPage.AXES[2][1] == "Stealth", "the chart's corners are the sim's three: Fighting, Magic, Stealth")
	_check(CardPage.purse_words({}) == "" and CardPage.purse_words({"companion_gold": {"companion": "Wren", "gold": 12}}) == "I carry 12 gold for you. Only you may take it back."
		and CardPage.purse_words({"companion_gold": {"companion": "Wren", "gold": 0}}) == "My purse is empty.", "her purse's words once the key is there; none before")
	var points := CardPage.chart_points({"fight": 30, "magic": 60, "stealth": 90}, Vector2.ZERO, 100.0)
	_check(points.size() == 3 and points[0].is_equal_approx(Vector2(0, -50)) and absf(points[1].length() - 100.0) < 0.01 and absf(points[2].length() - 100.0) < 0.01,
		"the chart's points: a share's way out along its axis, full at CHART_FULL and no further")
	_check(CardPage.her_name({"focus": {"companion": "Nix", "fight": 25, "magic": 45, "stealth": 30}}, "") == "Nix" and CardPage.her_name({}, "Pip") == "Pip"
		and CardPage.her_name({}, "") == "", "her name: the body's, else the message's, else none")
	var page: CardPage = _main.card_page
	if page == null:
		print("  (no card page in this scene: its checks skipped)")
		return
	var state_was: Dictionary = _main.world_state
	var pet: Companion = _main._own_companion()
	var body_name := String(pet.name) if pet != null else ""
	_main.world_state = {}
	_main.toggle_card()
	_check([page._learned_heading.text, page._bent_heading.text, page._feels_heading.text, page._needs_heading.text] == ["Learned", "Fighting", "Bond", "Needs"],
		"the card's headings are bare words, no glosses (voice; Jeff's rule)")
	if pet == null:
		_check(page.visible and page.title_shown() == "Your companion" and page._alone.visible, "opened with nobody: the page says no one travels with you")
	else:
		_check(page.visible and page.title_shown() == body_name and page.learned_shown() == PackedStringArray([CardPage.nothing_learned_words()])
			and page.lean_shown() == CardPage.unknown_bent_words(), "opened before the server has told anything: her body's name, nothing learned, her bent unseen")
	_main._on_message("world", {"full": false, "capabilities": {"companion": "Wren", "held": [{"id": "draugr", "words": "the draugr's blessing", "teacher": "the draugr"}]},
		"focus": {"companion": "Wren", "fight": 40, "magic": 20, "stealth": 40}})
	_check(page.title_shown() == (body_name if pet != null else "Wren") and page.learned_shown() == PackedStringArray(["I hold the draugr's blessing; the draugr taught it to me."])
		and page.lean_shown() == CardPage.lean_words("") and page._chart.focus == {"fight": 40, "magic": 20, "stealth": 40} and page.purse_shown() == "",
		"the world message read while open: her name (the body's first), the held mark's line, the even hand, no purse row")
	_main._on_message("world", {"full": false, "focus": {"companion": "Wren", "fight": 30, "magic": 20, "stealth": 50}})
	_check(page.lean_shown() == CardPage.lean_words("stealth") and page._chart.lean == "stealth", "her focus moving to a lean: the sentence and the chart's mark follow")
	# Her purse: the key companions' 614 will send; the page reads it once WorldNews.merge keeps it (theirs), the row absent till then.
	page.show_state({"focus": {"companion": "Wren", "fight": 30, "magic": 20, "stealth": 50}, "companion_gold": {"companion": "Wren", "gold": 12}}, body_name)
	_check(page.purse_shown() == "I carry 12 gold for you. Only you may take it back.", "companion_gold in the state is her purse row")
	_check(page.visible and page.title_shown() == (body_name if pet != null else "Wren"), "the page stays as it was otherwise")
	# How she feels about you: her bond's tier word (Companion.bond_step, 555) and its reason, from her node.
	_check(CardPage.feels_words("devoted") == "Devoted." and CardPage.feels_words("wary") == "Wary." and CardPage.feels_words("") == "",
		"the tier word as the party line says it; nothing for no step")
	_check(page.feels_shown() == "" and not page._feels_heading.visible, "no step given: no feelings row")
	page.show_state({"focus": {"companion": "Wren", "fight": 30, "magic": 20, "stealth": 50}}, body_name if pet != null else "Wren", "devoted", "you stood by her in the barrow")
	_check(page.feels_shown() == "Devoted." and page.feels_why_shown() == "you stood by her in the barrow" and page._feels_heading.visible,
		"her step and its reason: How she feels about you")
	page.show_state({"focus": {"companion": "Wren", "fight": 30, "magic": 20, "stealth": 50}}, body_name if pet != null else "Wren", "wary", "")
	_check(page.feels_shown() == "Wary." and page.feels_why_shown() == "" and not page._feels_why.visible, "a step with no reason: the word alone")
	# 945: the line under her name, voice's "Where to?" as the theme's FoldLink: shown with her beside the player, hidden otherwise; a click
	# says it once as the player's own words and the card steps aside.
	# The package's switch (companions' FirstSteps.on(), levels/companion_traits.json "first_steps"): off, the card asks nothing.
	var forced_was: int = FirstSteps.forced
	FirstSteps.forced = 0
	_main._refresh_card()
	_check(not page.where_shown(), "the package switched off: no line under her name, whoever is beside him")
	FirstSteps.forced = 1
	_main._refresh_card()
	_check(page.where_shown() == (_main._own_companion() != null and _main._her_beside(_main._own_companion())), "switched on: the line follows her being beside him")
	FirstSteps.forced = forced_was
	page.show_state({"focus": {"companion": "Wren", "fight": 30, "magic": 20, "stealth": 50}}, body_name if pet != null else "Wren", "", "", true)
	_check(page.where_shown() and page._where.text == "Where to?" and page._where.theme_type_variation == &"FoldLink", "her beside him: the line under her name, the theme's FoldLink, voice's words")
	_check(page._title.get_index() == 0 and page._where.get_index() == 1, "straight under her name (the card's column, index 1)")
	page.show_state({"focus": {"companion": "Wren", "fight": 30, "magic": 20, "stealth": 50}}, body_name if pet != null else "Wren", "", "", false)
	_check(not page.where_shown(), "her down, parted or away: the line is not shown")
	page.show_state({}, "", "", "", true)
	_check(not page.where_shown(), "nobody travels with him: no line")
	if pet != null:
		var player: Player = _main._local_player()
		var near_was: Vector2i = pet.tile
		_check(_main._her_beside(pet) == (pet.spawned and pet.zone == player.zone and not World.is_downed(pet) and World.distance(pet.tile, player.tile) <= Main.HEARING_RANGE),
			"beside him means spawned, in his zone, up and within hearing")
		_main._chat_sent_at = -100000
		page.visible = true
		var sent_before: int = _main._chat_sent_at
		var asked_n := [0]
		page.asked.connect(func() -> void: asked_n[0] += 1)
		page.show_state({"focus": {"companion": "Wren", "fight": 30, "magic": 20, "stealth": 50}}, body_name, "", "", true)
		page._where.pressed.emit()
		_check(asked_n[0] == 1 and (_main._chat_sent_at != sent_before or not _main._her_beside(pet)) and (not page.visible or not _main._her_beside(pet)),
			"a click: the line is said once as his own words and the card steps aside (%d asked)" % asked_n[0])
		pet.tile = near_was
	if pet != null:
		var step_was: String = pet.bond_step
		var why_was: String = pet.bond_why
		pet.bond_step = "close"
		pet.bond_why = "you fed her when she was hungry"
		_main._refresh_card()
		_check(page.feels_shown() == "Close." and page.feels_why_shown() == "you fed her when she was hungry", "opened on her body: her node's step and reason")
		# 804's bars (Landing B): her bond toward its next step, her needs, from her body.
		var bar_was: Vector2i = pet.bond_bar
		var needs_was: Dictionary = pet.needs.duplicate()
		pet.bond_bar = Vector2i(3, 12)
		pet.needs = {"leisure": 0.4, "adventure": 0.9, "wonder": 0.0, "faith": 0.2, "safety": 1.0, "company": 0.5}
		_main._refresh_card()
		var bars := page.bars_shown()
		_check(is_equal_approx(float(bars["bond"]), 0.25) and is_equal_approx(float(bars["adventure"]), 0.9) and is_equal_approx(float(bars["safety"]), 1.0)
				and bars.size() == 7 and page._needs_heading.text == "Needs" and page._needs_heading.visible,
			"her bond bar a quarter into her step; her six needs' bars under Needs (%s)" % [bars])
		_check(CardPage.bond_share(Vector2i.ZERO) == 1.0 and CardPage.bond_share(Vector2i(6, 12)) == 0.5, "devoted (y 0) is full; x of y otherwise")
		pet.bond_bar = Vector2i(9, 12)
		_main._card_bars()
		var rising: float = page._bond.share
		_check(is_equal_approx(page._bond.target, 0.75) and rising < 0.75 and page._bond.pulse > 0.0, "a rise tweens and pulses (%.2f on its way)" % rising)
		pet.needs = {"leisure": 0.1, "adventure": 0.9, "wonder": 0.0, "faith": 0.2, "safety": 1.0, "company": 0.5}
		_main._card_bars()
		_check(is_equal_approx(page._needs["leisure"].share, 0.1) and page._needs["leisure"].pulse == 0.0, "a fall is shown at once, no flourish")
		pet.bond_step = "devoted"
		pet.bond_bar = Vector2i.ZERO
		_main._card_bars()
		_check(page._bond.target == 1.0 and page._bond.pulse > 0.0, "a warmer step: full at devoted, a pulse")
		pet.needs = {}
		_main._card_bars()
		_check(not page._needs_heading.visible and page.bars_shown().size() == 1, "no needs told: no Needs section")
		pet.bond_bar = bar_was
		pet.needs = needs_was
		pet.bond_step = step_was
		pet.bond_why = why_was
	_main.escape()
	_check(not page.visible, "Esc closes it")
	if pet != null and Net.is_authority():
		# The host's own path: the sim sets her focus and tells the client, the page reads it.
		var record: PlayerRecord = _main._records.get(pet.keeper_id)
		if record != null:
			pet.focus = {"fight": 20.0, "magic": 50.0, "stealth": 30.0}
			_main._tell_focus(record, pet)
			_main.toggle_card()
			_check(page.title_shown() == String(pet.name) and page._chart.focus == {"fight": 20, "magic": 50, "stealth": 30} and page.lean_shown() == CardPage.lean_words("magic"),
				"the host's sim telling her focus: the page shows her body's name and the magic lean")
			_main.toggle_card()
	_main.world_state = state_was


func _test_revive_reads() -> void:
	print("== downed and brought back, read on the HUD (544, ui's side) ==")
	_check(Main.downed_words(12) == "You are down: 12 s" and Main.downed_words(-3) == "You are down: 0 s", "the countdown's words")
	_check(Main.channel_words("Wren", 3) == "bringing Wren back: 3 s", "the channeler's words, with the name the client shows")
	# 396 amended, ui's side: the dead player's line, who brings them back and in how long.
	_check(Main.return_words("Hob", "healers_hut", 58) == "Hob is bringing you back to the healer's hut: 58 s"
		and Main.return_words("Ned", "temple", -1) == "Ned is bringing you back to the temple soon"
		and Main.return_words("", "", 2) == "coming back: 2 s" and Main.return_words("", "", -1) == "coming back soon",
		"the return's words: the keeper, the place, the seconds or soon; the old respawn's coming back")
	_main._return_told = {"by": "Hob", "where": "healers_hut", "seconds": 10}
	_main._return_at = Time.get_ticks_msec() / 1000.0 - 3.2
	_check(_main.return_shown() == "Hob is bringing you back to the healer's hut: 7 s", "the countdown runs on the client's clock (%s)" % _main.return_shown())
	_main._return_at = Time.get_ticks_msec() / 1000.0 - 12.0
	_check(_main.return_shown() == "Hob is bringing you back to the healer's hut soon", "past the seconds: soon")
	_main._return_told = {}
	_check(_main.return_shown() == "", "no message: nothing")
	_check(is_zero_approx(Main.channel_fraction(100, 140, 100)) and is_equal_approx(Main.channel_fraction(100, 140, 120), 0.5)
		and is_equal_approx(Main.channel_fraction(100, 140, 150), 1.0) and is_equal_approx(Main.channel_fraction(100, 100, 100), 1.0),
		"the ring's course: from first seen to the end, clamped")


func _test_counter_panel() -> void:
	print("== a counter's work in the store window (438, 765): the work offered, in hand, ready, refusals ==")
	var panel: BarterPanel = _main.barter_panel
	panel.open(null, "")
	panel.show_counter({"kind": "temple", "why": "",
		"jobs": [{"slot": 0, "uid": 1, "id": "dagger", "effect": "bless", "price": 6, "ok": true},
			{"slot": 1, "uid": 2, "id": "hammer", "effect": "reforge", "to_id": "sword", "price": 12, "materials": {"ore": 2},
				"ok": false, "why": "the town lacks 2 ore"},
			{"slot": 2, "uid": 5, "id": "knife", "effect": "bless", "price": 6, "ok": true}],
		"working": [{"uid": 3, "id": "bow", "effect": "bless", "left": 900, "left_seconds": 90}],
		"waiting": [{"uid": 4, "id": "shield", "effect": "bless"}]})
	var boxes := panel.boxes_shown()
	_check(panel.title_shown() == "The temple's counter" and boxes.size() == 5 and boxes[0] == "job 0 gold 6"
			and boxes[1] == "job 1 gold 12 %s 2" % BarterPanel._material_item("ore") and boxes[3] == "working 3 time 2 min" and boxes[4] == "ready 4  picked",
		"a square a job with its price (and materials), the work in hand with its time, the ready one framed (%s)" % [boxes])
	_check(panel.box_words("job", 0) == "Blessing" and panel.box_words("job", 1) == "Remaking"
		and panel.box_words("working", 3) == "%s, in hand" % Items.name_of("bow").capitalize() and panel.box_words("ready", 4) == "%s, ready" % Items.name_of("shield").capitalize(),
		"the hovers: the work's name (voice's), the thing in hand, the thing ready")
	var ordered := []
	panel.order_asked.connect(func(slot: int, effect: String, to_id: String) -> void: ordered.append([slot, effect, to_id]))
	panel.toggle_job(0)
	panel.toggle_job(2)
	_check(panel.button_shown() == "Bless (2 items)" and panel.total_shown() == "Total gold 12", "two blessings picked: Bless (2 items), Total 12 (%s)" % panel.button_shown())
	panel.toggle_job(1)
	_check(panel.jobs_pick.keys() == [1] and panel.button_shown() == "Remake (1 item)" and panel._button.disabled and panel.why_shown() == "the town lacks 2 ore",
		"another kind of work lets the blessings go; the remaking can't be done: dim, its why under the grid")
	panel.toggle_job(1)
	panel.toggle_job(0)
	panel._confirm()
	_check(ordered == [[0, "bless", ""]] and panel.jobs_pick.is_empty(), "Bless: the slot and the effect asked (%s)" % [ordered])
	var collected := [0]
	panel.collect_asked.connect(func(uid: int) -> void: collected[0] = uid)
	panel.click_box("ready", 4)
	_check(collected[0] == 4, "a click on the ready square collects it: the thing's uid")
	# 734 amended (7): a waiting thing with its own words (one from the old chests) shows them; one without, "ready".
	panel.show_counter({"kind": "temple", "why": "", "jobs": [], "working": [],
		"waiting": [{"uid": 6, "id": "sword", "effect": "kept", "words": "Sword, from the old chests"}, {"uid": 7, "id": "shield", "effect": "bless"}]})
	_check(panel.box_words("ready", 6) == "Sword, from the old chests" and panel.box_words("ready", 7) == "%s, ready" % Items.name_of("shield").capitalize(),
		"a waiting thing's own words where given, else ready")
	panel.show_counter({"kind": "shop", "jobs": [], "working": [], "waiting": [], "why": ""})
	_check(panel.boxes_shown().is_empty() and panel.title_shown() == "The shop" and not panel._counter_work(),
		"a shop counter told with no work (the store's own chest is told as one too; economy's fish_home tour, 852): no squares, and it is not titled \"The smith's counter\" (%s)" % panel.title_shown())
	panel.close()


func _test_merchant_counter() -> void:
	print("== a merchant's window and the counter's work (TASK 66): asked for, taken and ordered through the window's own counter ==")
	var panel: BarterPanel = _main.barter_panel
	var player: GridEntity = _main._local_player()
	var counter := Chest.new()
	counter.shop = true
	counter.name = "Counter_t66"
	_main.add_child(counter)
	var path := str(counter.get_path())
	var kept_other: GridEntity = _main.pack_panel.other
	_main.pack_panel.other = null
	panel.open(counter, "Margery")
	var seen: Array = []
	var spy := func(_who: GridEntity, name: String, args: Dictionary) -> void:
		if name == "counter":
			seen.append(args)
	World.command_received.connect(spy)
	_check(_main.has_method("_window_counter") and _main.call("_window_counter") == counter,
		"the merchant's window is on the shop counter, the pack holds no chest: the window's counter is it")
	if _main.has_method("_ask_counter"):
		_main.call("_ask_counter", counter)
	_check(seen.size() == 1 and seen[0] == {"counter": path, "do": "look"}, "the counter's work asked for when the window opens (%s)" % [seen])
	_main._on_counter_told({"counter": path, "kind": "shop", "why": "", "waiting": [], "working": [],
		"jobs": [{"slot": 0, "uid": 1, "id": "hammer", "effect": "reforge", "to_id": "sword", "price": 12, "materials": {"ore": 2},
			"ok": false, "why": "the town lacks 2 ore"}]})
	_check(panel.with == counter and panel.merchant == "Margery" and panel.counter.get("jobs", []).size() == 1,
		"told: the merchant's window gets the row, and is neither reopened nor renamed (%s, %s)" % [panel.merchant, panel.counter])
	_main._on_counter_told({"counter": "/root/Elsewhere", "kind": "shop", "why": "", "waiting": [], "working": [], "jobs": []})
	_check(panel.counter.get("jobs", []).size() == 1, "another counter's work is not this window's")
	seen.clear()
	_main._order_at_counter(0, "reforge", "sword")
	_main._collect_at_counter(7)
	_check(seen.size() == 2 and seen[0] == {"counter": path, "do": "order", "slot": 0, "effect": "reforge", "to_id": "sword"}
		and seen[1] == {"counter": path, "do": "collect", "uid": 7}, "an order and a collect ask the window's counter (%s)" % [seen])
	panel.close()
	_main.pack_panel.other = counter
	seen.clear()
	_main._order_at_counter(1, "bless", "")
	_check(seen.size() == 1 and seen[0]["counter"] == path, "a counter chest opened from the pack still orders (765's way)")
	World.command_received.disconnect(spy)
	_main.pack_panel.other = kept_other
	counter.free()
	panel.close()


## A section with two named things: the open tab says its words, a closed tab's name goes out as the store's caption (854 amended (12)), none at the open one.
func _test_remake_tab_caption() -> void:
	print("== the remaking's closed tabs: the name as the store's caption (TASK 66) ==")
	var section := RemakeSection.new()
	_main.add_child(section)
	var said: Array = []
	section.square_hovered.connect(func(kind: String, key: Variant, words: String, _rect: Rect2) -> void: said.append([kind, key, words]))
	section.show_state({"head": "To remake", "things": [{"id": "0", "text": "Gravecutter", "item": "sword", "open": true},
		{"id": "1", "text": "Nightfall", "item": "axe", "open": false}], "targets": [], "forge": [], "from": [], "order": "Remake", "lit": false}, 4, 64.0, 8.0, true)
	var tabs: Array[Node] = section._tabs.get_children()
	_check(tabs.size() == 2 and section._tabs.names() == ["Gravecutter", "Nightfall"], "a tab for each named thing, by its own name")
	(tabs[1] as Button).mouse_entered.emit()
	(tabs[1] as Button).mouse_exited.emit()
	(tabs[0] as Button).mouse_entered.emit()
	_check(said.size() >= 2 and said[0] == ["tab", 1, "Nightfall"] and said[1][2] == "" and (said.size() == 2 or said[2][2] == ""),
		"a closed tab says its name as a caption and takes it back; the open tab says none (%s)" % [said])
	_main.remove_child(section)
	section.free()


func _test_remake_section() -> void:
	print("== the keeper's window with the smith's remaking (TASK 66, store66's mock): the section, its picks, the rust way ==")
	var panel: BarterPanel = _main.barter_panel
	var pack: PackPanel = _main.pack_panel
	var me: Player = _main._local_player()
	if panel == null or pack == null or me == null:
		print("  (no barter panel or player in this scene: its checks skipped)")
		return
	var had_slots: Array = me.slots.duplicate()
	var had_notes: PackedStringArray = me.slot_notes
	var stocked: Array = []
	stocked.resize(Items.CARRIED)
	stocked.fill("")
	stocked[0] = "sword"
	World.set_slots(me, stocked)
	me.slot_notes = PackedStringArray(["Gravecutter"])
	pack.player = me
	var ordered: Array = []
	panel.order_asked.connect(func(slot: int, effect: String, to_id: String) -> void: ordered.append([slot, effect, to_id]))
	var collected: Array = []
	panel.collect_asked.connect(func(uid: int) -> void: collected.append(uid))
	panel.open(null, "Edda")
	panel.show_barter({"shop": "", "town": "Umbrage", "gold": 24, "goods": [{"uid": 101, "id": "sword", "price": 10}], "buys": {}, "pack": [], "why": ""})
	var view: StoreView = panel._store_view
	var jobs := [{"slot": 0, "uid": 31, "id": "sword", "effect": "reforge", "to_id": "spear", "price": 2, "materials": {"ore": 1}, "ok": true, "why": ""},
		{"slot": 0, "uid": 31, "id": "sword", "effect": "reforge", "to_id": "dagger", "price": 1, "materials": {"ore": 1}, "ok": true, "why": ""}]
	panel.show_counter({"kind": "shop", "gold": 24, "jobs": jobs, "working": [], "waiting": [], "why": ""})
	var shown := view.remake_shown()
	_check(panel._layout_store() and not panel._counter_work() and view.visible and shown["shown"],
		"told remaking: the window stays the store window (it did not drop to the old counter window), the section drawn (%s)" % [shown])
	_check(shown["tabs"] == ["Gravecutter"] and shown["targets"] == ["spear 2 true", "dagger 1 false"] and shown["fee"] == "2" and shown["from"].size() == 1 and shown["order_lit"],
		"a tab for the named thing by its own name, its targets with their fees, the first picked, the Fee and what it takes, the order lit (%s)" % [shown])
	panel.pick_remake("dagger")
	shown = view.remake_shown()
	_check(shown["targets"] == ["spear 2 false", "dagger 1 true"] and shown["fee"] == "1", "another target picked: its fee (%s)" % [shown])
	panel.remake_order()
	_check(ordered == [[0, "reforge", "dagger"]], "Remake asks the slot, the effect and the target (%s)" % [ordered])
	# The rust way: a refusal greys nothing; the cause is in rust, the order unlit, the why in the foot.
	var refused_jobs: Array = jobs.duplicate(true)
	for job: Dictionary in refused_jobs:
		job["ok"] = false
		job["why"] = "there is no smith at the forge now"
	panel.show_counter({"kind": "shop", "gold": 24, "jobs": refused_jobs, "working": [], "waiting": [], "why": ""})
	shown = view.remake_shown()
	_check(shown["targets"].size() == 2 and not shown["order_lit"] and view.foot_shown() == "There is no smith at the forge now." and view.foot_is_refused(),
		"no smith: the squares stay (never greyed), the order unlit, the server's why in the foot in rust (%s, \"%s\")" % [shown, view.foot_shown()])
	ordered.clear()
	panel.remake_order()
	_check(ordered.is_empty(), "a refused target is never ordered")
	for job: Dictionary in refused_jobs:
		job["why"] = "the fee is 30 gold"
		job["price"] = 30
	panel.show_counter({"kind": "shop", "gold": 24, "jobs": refused_jobs, "working": [], "waiting": [], "why": ""})
	_check(view.remake_section().fee_short() and view.foot_shown() == "The fee is 30 gold.", "a fee past the purse: its figure in rust (%s)" % [view.foot_shown()])
	for job: Dictionary in refused_jobs:
		job["why"] = "the town lacks 1 ore: it's dug in Hollowfell's workings"
		job["price"] = 2
	panel.show_counter({"kind": "shop", "gold": 24, "jobs": refused_jobs, "working": [], "waiting": [], "why": ""})
	var chips := view.remake_section().from_chips()
	_check(not chips.is_empty() and chips[0].short and not view.remake_section().fee_short() and view.foot_shown().begins_with("The town lacks 1 ore"),
		"the town short of ore: the ore's count in rust, the fee not (%s)" % [view.foot_shown()])
	# The server's refusal of an order (the counter message's own why: "nothing to hand over"): read in the foot, in rust, not only heard.
	for job: Dictionary in refused_jobs:
		job["ok"] = true
		job["why"] = ""
	panel.show_counter({"kind": "shop", "gold": 24, "jobs": refused_jobs, "working": [], "waiting": [], "why": "nothing to hand over"})
	_check(view.foot_shown() == "Nothing to hand over." and view.foot_is_refused(), "the server's refusal of the order is in the foot, in rust (\"%s\")" % [view.foot_shown()])
	# At the forge: work in hand and work ready; one click on the ready one collects.
	panel.show_counter({"kind": "shop", "gold": 24, "jobs": [], "why": "",
		"working": [{"uid": 3, "id": "sword", "effect": "reforge", "left": 900, "left_seconds": 240}],
		"waiting": [{"uid": 4, "id": "dagger", "effect": "reforge"}]})
	shown = view.remake_shown()
	_check(shown["shown"] and shown["tabs"].is_empty() and shown["forge"] == ["working 3", "ready 4"] and shown["targets"].is_empty(),
		"no named thing left: no \"To remake\", the forge's two squares (%s)" % [shown])
	var forge_words: Array = panel.remake_state()["forge"].map(func(f: Dictionary) -> String: return str(f.get("words", "")))
	_check(forge_words == ["Sword, being worked", "Dagger, ready"], "the forge squares' captions are voice's (%s)" % [forge_words])
	panel._on_store_square("ready", 4)
	_check(collected == [4], "one click on the ready square collects it")
	# Nothing to show: the window as 852 drew it.
	panel.show_counter({"kind": "shop", "gold": 24, "jobs": [], "working": [], "waiting": [], "why": ""})
	_check(not view.remake_shown()["shown"] and panel._layout_store(), "no named thing and no work: the section is gone, 852's window unchanged")
	# A temple's work is still the old counter window.
	panel.show_counter({"kind": "temple", "gold": 24, "why": "", "jobs": [{"slot": 0, "uid": 31, "id": "sword", "effect": "bless", "price": 6, "ok": true}],
		"working": [], "waiting": []})
	_check(panel._counter_work() and not panel._layout_store(), "a temple's counter: the old counter window, as before")
	panel.close()
	me.slot_notes = had_notes
	World.set_slots(me, had_slots)


func _test_docked_remake() -> void:
	print("== the docked person window with the smith's remaking (TASK 66, ruling A): the section above the chat, the why a dim chat line ==")
	var me: Player = _main._local_player()
	var window: BarterPanel = _main.barter_panel
	var pack: PackPanel = _main.pack_panel
	if me == null or window == null or pack == null:
		print("  (no player in this scene: skipped)")
		return
	var keeper: Resident = load(Main.RESIDENT).new()
	keeper.name = "UiDockEdda"
	keeper.person = "Edda"
	keeper.trade = "merchant"
	var cell: Vector2i = _main._beside(me.tile, Vector2i(-1000, -1000))
	if cell == Main.NONE or not World.spawn(keeper, cell):
		_check(false, "a merchant stands beside the player")
		return
	if not keeper.is_inside_tree():
		_main.add_child(keeper)
	var had_slots: Array = me.slots.duplicate()
	var had_notes: PackedStringArray = me.slot_notes
	var stocked: Array = []
	stocked.resize(Items.CARRIED)
	stocked.fill("")
	stocked[0] = "sword"
	World.set_slots(me, stocked)
	me.slot_notes = PackedStringArray(["Gravecutter"])
	pack.player = me
	window.close()
	pack.shown = false
	var counter := Chest.new()  # The counter the merchant fronts: the window is on it, as a click on him opens it (560).
	counter.shop = true
	counter.name = "Counter_dock"
	_main.add_child(counter)
	var kept_other: GridEntity = pack.other
	pack.other = null
	var sent: Array = []
	var spy := func(_who: GridEntity, name: String, args: Dictionary) -> void:
		if name == "counter":
			sent.append(args)
	World.command_received.connect(spy)
	window.open(counter, "Edda")
	window.set_person(keeper, true, true)
	window.show_barter({"shop": "", "town": "Umbrage", "gold": 24, "goods": [{"uid": 101, "id": "sword", "price": 10}], "buys": {}, "pack": [], "why": ""})
	var jobs := [{"slot": 0, "uid": 31, "id": "sword", "effect": "reforge", "to_id": "spear", "price": 2, "materials": {"ore": 1}, "ok": true, "why": ""},
		{"slot": 0, "uid": 31, "id": "sword", "effect": "reforge", "to_id": "dagger", "price": 1, "materials": {"ore": 1}, "ok": true, "why": ""}]
	window.show_counter({"kind": "shop", "gold": 24, "jobs": jobs, "working": [], "waiting": [], "why": ""})
	for i in 3:
		await get_tree().process_frame
	var section := window._dock_remake.shown()
	_check(window.docked() and not window._layout_store() and window._box.visible and section["shown"],
		"told remaking: the window stays docked, no drop to the old counter box, the section drawn (%s; docked %s store %s box %s open %s person %s talks %s trades %s work %s care %s)" % [section, window.docked(), window._layout_store(), window._box.visible, window.is_open(), window.person, window.talks, window.trades, window._counter_work(), window.care()])
	_check(section["tabs"] == ["Gravecutter"] and section["targets"] == ["spear 2 true", "dagger 1 false"] and section["order_lit"],
		"the tab by the thing's own name, the targets, the first picked, the order lit (%s; remake_to %s slot %s; %s)" % [section, window.remake_to, window.remake_slot, window._dock_remake._targets.get_children().map(func(n: Node) -> String: return "%s/%s/%s" % [n.name, n.get("state"), n.theme_type_variation])])
	# perf's look6 (12-15): a target picked by his click stays what he picked through everything the counter and the window say again.
	window.pick_remake("dagger")
	var again := {"kind": "shop", "gold": 24, "jobs": jobs, "working": [], "waiting": [], "why": ""}
	var moved: Array[String] = []
	window.show_counter(again)
	if window.remake_to != "dagger":
		moved.append("the same answer again -> %s" % window.remake_to)
	var short_jobs := jobs.duplicate(true)
	short_jobs[1]["ok"] = false
	short_jobs[1]["why"] = "the town lacks 1 wood"
	window.show_counter({"kind": "shop", "gold": 24, "jobs": short_jobs, "working": [], "waiting": [], "why": ""})
	if window.remake_to != "dagger":
		moved.append("the picked job not ok -> %s" % window.remake_to)
	window.show_counter({"kind": "shop", "gold": 24, "jobs": [], "working": [], "waiting": [], "why": ""})
	await get_tree().process_frame
	window.show_counter(again)
	if window.remake_to != "dagger":
		moved.append("an empty answer between -> %s" % window.remake_to)
	window.show_barter({"shop": "", "town": "Umbrage", "gold": 24, "goods": [{"uid": 101, "id": "sword", "price": 10}], "buys": {}, "pack": [], "why": ""})
	if window.remake_to != "dagger":
		moved.append("the goods told again -> %s" % window.remake_to)
	window.open(counter, "Edda")
	window.show_counter(again)
	if window.remake_to != "dagger":
		moved.append("the window opened again on the same counter -> %s" % window.remake_to)
	var moved_slot := jobs.duplicate(true)  # The same thing (uid 31) listed under another pack slot for one answer (a hand's swap), then back.
	for row: Dictionary in moved_slot:
		row["slot"] = 3
	window.show_counter({"kind": "shop", "gold": 24, "jobs": moved_slot, "working": [], "waiting": [], "why": ""})
	window.show_counter(again)
	if window.remake_to != "dagger" or window.remake_slot != 0:
		moved.append("the thing under another slot for one answer, then back -> %s in slot %d" % [window.remake_to, window.remake_slot])
	_check(moved.is_empty() and window.remake_to == "dagger", "the picked target stays what he clicked through the counter told again, the job not ok, an empty answer, the goods told again, the window opened again (%s)" % [moved])
	# And never another target in its place: the picked job gone from the answer (the thing still there): nothing picked, the order unlit and not sent.
	var fewer: Array = [jobs[0]]
	window.show_counter({"kind": "shop", "gold": 24, "jobs": fewer, "working": [], "waiting": [], "why": ""})
	await get_tree().process_frame
	var bare := window._dock_remake.shown()
	var sent_before := sent.size()
	window.remake_order()
	_check(window.remake_to == "dagger" and not (bare["targets"] as Array).has("spear 2 true") and not bare["order_lit"] and sent.size() == sent_before,
		"the picked target gone from the answer: still his pick, no other picked, the order unlit and nothing sent (%s; remake_to %s)" % [bare, window.remake_to])
	window.show_counter(again)
	_check(window._dock_remake.shown()["targets"] == ["spear 2 false", "dagger 1 true"] and window._dock_remake.shown()["order_lit"], "and back when the answer holds it again: dagger picked, the order lit (%s)" % [window._dock_remake.shown()])
	# Another thing in the same slot (a new uid): the old pick is no one's, the first target of the new thing is the pick again.
	var other_uid := jobs.duplicate(true)
	for row: Dictionary in other_uid:
		row["uid"] = 32
	window.show_counter({"kind": "shop", "gold": 24, "jobs": other_uid, "working": [], "waiting": [], "why": ""})
	_check(window.remake_to == "spear" and window.remake_uid == 32, "another thing in the slot (a new uid): its first target is picked (%s, uid %d)" % [window.remake_to, window.remake_uid])
	window.show_counter(again)
	# t66c_ready (12-15): a ready square carries the corner mark alone, no blank coin chip; a reader takes the forge through forge_squares, not price().
	window.show_counter({"kind": "shop", "gold": 24, "jobs": jobs, "working": [{"uid": 40, "id": "knife", "effect": "reforge", "to_id": "knife", "left": 60, "left_seconds": 60}],
		"waiting": [{"uid": 41, "id": "spear", "effect": "reforge"}], "why": ""})
	await get_tree().process_frame
	var forge_rows: Array[Dictionary] = window._dock_remake.forge_squares()
	var forge_brief := forge_rows.map(func(row: Dictionary) -> String: return "%s chip '%s' %s" % [row["kind"], row["chip"], row["state"]])
	_check(forge_rows.size() == 2 and forge_rows[0]["kind"] == "working" and forge_rows[0]["chip"] != "" and forge_rows[1]["kind"] == "ready" and forge_rows[1]["chip"] == "",
		"the forge: the work in hand carries its time, the ready one no chip (%s)" % [forge_brief])
	var ready_chip_on := false
	for square: Node in window._dock_remake._forge.get_children():
		if square is RemakeSection.Square and (square as RemakeSection.Square).kind == "ready":
			ready_chip_on = (square as RemakeSection.Square)._price.visible
	_check(not ready_chip_on, "the ready square's chip is not shown (the corner mark alone)")
	window.show_counter(again)
	window.pick_remake("spear")  # Back to the first for the rows below.
	# The coordinator's B and C (12-15, store66's docked sheets): the Fee and From the town on one line, no dimmed Buy before a pick.
	var fee_y: float = window._dock_remake._fee_row.get_global_rect().position.y
	var from_y: float = window._dock_remake._from_row.get_global_rect().position.y
	_check(absf(fee_y - from_y) < 2.0 and window._dock_remake._from_row.get_global_rect().position.x > window._dock_remake._fee_row.get_global_rect().end.x - 0.5,
		"the Fee block is one line: Fee with its chip, then From the town beside it (y %.0f and %.0f)" % [fee_y, from_y])
	_check(window.docked() and window.button_shown() == "Buy" and not window._button.visible,
		"nothing picked in the docked window: no Buy button standing there (visible %s)" % window._button.visible)
	window.toggle_take(101)
	_check(window._button.visible and window.button_shown().begins_with("Buy"), "a good picked: the order stands as it did (%s)" % window.button_shown())
	window.toggle_take(101)
	_check(not window._button.visible, "and put back: the order goes again")
	var kinds: Array = []
	for box: Node in window._grid.get_children():
		kinds.append(str(box.get("kind")))
	_check(not kinds.has("job") and not kinds.has("working") and not kinds.has("ready") and kinds.has("good"),
		"his goods are the grid's squares, the work is the section's, never squares among the goods twice (%s)" % [kinds])
	_check(window._part_scroll.get_child(0).get_children().has(window._grid) and window._dock_remake.get_parent() == window._part_scroll.get_child(0),
		"his goods and the section are one part, above the chat band")
	# The rust way, in the docked window: no foot; the server's why is one dim chat line, said once.
	var refused_jobs: Array = jobs.duplicate(true)
	for job: Dictionary in refused_jobs:
		job["ok"] = false
		job["why"] = "there is no smith at the forge now"
	window.show_counter({"kind": "shop", "gold": 24, "jobs": refused_jobs, "working": [], "waiting": [], "why": ""})
	window.show_counter({"kind": "shop", "gold": 24, "jobs": refused_jobs, "working": [], "waiting": [], "why": ""})
	section = window._dock_remake.shown()
	_check(section["targets"].size() == 2 and not section["order_lit"] and window.chat_shown().count("There is no smith at the forge now.") == 1,
		"no smith: the squares stay, the order unlit, the why once as a plain chat line (%s, %s)" % [section, window.chat_shown()])
	for job: Dictionary in refused_jobs:
		job["why"] = "the fee is 30 gold"
		job["price"] = 30
	window.show_counter({"kind": "shop", "gold": 24, "jobs": refused_jobs, "working": [], "waiting": [], "why": ""})
	_check(window._dock_remake.fee_short(), "a fee past the purse: its figure in rust in the Fee line")
	window.show_counter({"kind": "shop", "gold": 24, "jobs": [], "working": [], "waiting": [], "why": ""})
	_check(window.docked() and not window._dock_remake.shown()["shown"], "no named thing: the trader's window as it was, the section gone")
	# perf's second look (t66b_open): the named sword already at the forge, so no tabs and no targets; the window has all the room above it, and the
	# part must show the work in hand whole, with no scroll bar, the chat band at its six lines (the window grows upward first).
	window.show_barter({"shop": "", "town": "Umbrage", "gold": 24, "goods": [], "buys": {}, "pack": [], "why": ""})
	window.show_counter({"kind": "shop", "gold": 24, "jobs": [], "working": [{"uid": 31, "id": "sword", "effect": "reforge", "left": 900, "left_seconds": 32}], "waiting": [], "why": ""})
	for i in 4:
		await get_tree().process_frame
	var forge_squares: Array = window._dock_remake._forge.get_children()
	var part_rect: Rect2 = window._part_scroll.get_global_rect()
	var work_rect: Rect2 = forge_squares[0].get_global_rect() if not forge_squares.is_empty() else Rect2()
	_check(not forge_squares.is_empty() and part_rect.encloses(work_rect) and window._part_scroll.get_v_scroll_bar().max_value <= window._part_scroll.size.y + 0.5,
		"no tabs, one work in hand: its square inside the part's visible rect and nothing to scroll (part %s, square %s, scroll %s of %s)" % [part_rect, work_rect, window._part_scroll.get_v_scroll_bar().max_value, window._part_scroll.size.y])
	_check(window._chat_scroll.custom_minimum_size.y >= BarterPanel.CHAT_LINES * window._set_band_lines(BarterPanel.CHAT_LINES) - window._set_band_lines(BarterPanel.CHAT_LINES) - 0.5,
		"and the chat band stands at its six lines while the window is under the middle (%.0f)" % window._chat_scroll.custom_minimum_size.y)
	# W9 (playtest, dc46180f6): the real store's goods and a sword with many targets are taller than the part's cap; the Remake button lay
	# below the fold, so a click at its centre landed on the chat. The picked target's Fee line, and the order with it, must be in view.
	var goods: Array = []
	for id: String in ["sword", "dagger", "knife", "spear", "battle_axe", "bow", "club", "shield", "arrows"]:
		goods.append({"uid": 200 + goods.size(), "id": id, "price": 5})
	window.show_barter({"shop": "", "town": "Umbrage", "gold": 50, "goods": goods, "buys": {}, "pack": [], "why": ""})
	var many: Array = []
	for to: String in ["knife", "spear", "dagger", "bow", "battle_axe", "club"]:
		many.append({"slot": 0, "uid": 31, "id": "sword", "effect": "reforge", "to_id": to, "price": 2, "materials": {"ore": 1}, "ok": true, "why": ""})
	window.show_counter({"kind": "shop", "gold": 50, "jobs": many, "working": [], "waiting": [], "why": ""})
	for i in 4:
		await get_tree().process_frame
	# The coordinator's A: the window's top is never above the screen's middle; the chat band gives up lines down to three, then the part scrolls.
	# This scene's viewport is taller than the HUD's 2160, so the rule is asked on the HUD's own screen (the fit's given height).
	var hud_h := 2160.0
	var room: float = hud_h * 0.5 - float(UiTheme.constant("margin"))
	var natural_h: float = window._box.get_combined_minimum_size().y
	window.fit_height = hud_h
	window._fit_part()
	var fitted_h: float = window._box.get_combined_minimum_size().y
	_check(natural_h > room and fitted_h <= room + 0.5 and window._chat_scroll.custom_minimum_size.y > 0.0,
		"nine goods and a sword with six targets on the HUD's screen: the window taller than half the screen (%.0f of %.0f) is fitted under it (%.0f), the top at the middle" % [natural_h, room, fitted_h])
	var line_pitch: float = window._set_band_lines(BarterPanel.CHAT_LINES)
	window._fit_part()
	_check(window._chat_scroll.custom_minimum_size.y >= BarterPanel.DOCK_CHAT_LEAST * line_pitch - line_pitch - 0.5 and window._chat_scroll.custom_minimum_size.y < BarterPanel.CHAT_LINES * line_pitch - 1.0,
		"the chat band gave up lines, not past %d (%.0f of %.0f)" % [BarterPanel.DOCK_CHAT_LEAST, window._chat_scroll.custom_minimum_size.y, BarterPanel.CHAT_LINES * line_pitch - line_pitch])
	for i in 3:
		await get_tree().process_frame  # The layout takes the fitted part's size.
	var scroll_rect: Rect2 = window._part_scroll.get_global_rect()
	var order: Button = window._dock_remake._order
	_check(window._part_scroll.get_v_scroll_bar().max_value > window._part_scroll.size.y,
		"the real store's goods and a sword with six targets are taller than the part (%s of %s)" % [window._part_scroll.get_v_scroll_bar().max_value, window._part_scroll.size.y])
	# At the opening the part stands at its top, his goods first: nothing scrolls to the section on its own (coordinator, 12-14).
	var first_good: Control = window._grid.get_child(0)
	_check(window._part_scroll.scroll_vertical == 0 and scroll_rect.encloses(first_good.get_global_rect()),
		"opened with a named sword and nine goods: the part at its top, the first goods row inside it (scroll %d)" % window._part_scroll.scroll_vertical)
	window.show_counter({"kind": "shop", "gold": 50, "jobs": many, "working": [], "waiting": [], "why": ""})
	for i in 4:
		await get_tree().process_frame
	_check(window._part_scroll.scroll_vertical == 0, "a refresh from the server moves nothing (scroll %d)" % window._part_scroll.scroll_vertical)
	# His own click on a target (brought into reach by his wheel first, as it lies under the goods): the Fee line, and Remake with it, in view.
	var target: Control = window._dock_remake._targets.get_child(1)  # The second target; the first is the default pick.
	window._part_scroll.scroll_vertical = int(window._part_scroll.get_v_scroll_bar().max_value)
	for i in 3:
		await get_tree().process_frame
	window._part_scroll.ensure_control_visible(target)
	await get_tree().process_frame
	await _press_at(target.get_global_transform_with_canvas() * (target.size / 2.0))
	for i in 4:
		await get_tree().process_frame
	scroll_rect = window._part_scroll.get_global_rect()
	var order_rect := order.get_global_rect()
	_check(scroll_rect.encloses(order_rect), "after his click on a target, the Fee block and Remake are in view (%s in %s)" % [order_rect, scroll_rect])
	var scrolled: int = window._part_scroll.scroll_vertical
	window.show_counter({"kind": "shop", "gold": 50, "jobs": many, "working": [], "waiting": [], "why": ""})
	for i in 4:
		await get_tree().process_frame
	_check(window._part_scroll.scroll_vertical == scrolled, "a refresh from the server in between moves nothing (%d to %d)" % [scrolled, window._part_scroll.scroll_vertical])
	var asked: Array = []
	window.order_asked.connect(func(slot: int, effect: String, to_id: String) -> void: asked.append([slot, effect, to_id]))
	var at: Vector2 = order.get_global_transform_with_canvas() * (order.size / 2.0)
	await _press_at(at)
	var under := get_viewport().gui_get_hovered_control()
	_check(asked == [[0, "reforge", window.remake_to]], "a click at Remake's centre, parsed as the input event it is, orders the picked target (%s; under it %s)" % [asked, under.get_path() if under != null else "nothing"])
	_check(sent.size() == 1 and sent[0] == {"counter": str(counter.get_path()), "do": "order", "slot": 0, "effect": "reforge", "to_id": window.remake_to},
		"and the client sends the server that order, for the window's counter (%s)" % [sent])
	window.show_counter({"kind": "shop", "gold": 50, "jobs": many, "working": [], "waiting": [], "why": "nothing to hand over"})
	_check(window.chat_shown().has("Nothing to hand over."), "the server's refusal of the order is a line of the chat, not only a sound (%s)" % [window.chat_shown()])
	window.fit_height = 0.0
	window.close()
	pack.shown = false
	me.slot_notes = had_notes
	World.set_slots(me, had_slots)
	World.command_received.disconnect(spy)
	pack.other = kept_other
	counter.free()
	World.despawn(keeper)
	keeper.queue_free()


## 765 amended (TASK 74): a shop counter nobody fronts. The answer "unattended" shuts an open store window silently (no foot, no chat line, no
## error sound), a press on a counter opens its window on the first "barter" answer and never on an "unattended" one, and the window is titled by
## the merchant who fronts the counter.
func _test_unattended_counter() -> void:
	print("== a shop counter nobody fronts: the window shuts on the answer, silent; a press opens on the answer (765 amended, TASK 74) ==")
	var me: Player = _main._local_player()
	var window: BarterPanel = _main.barter_panel
	if me == null or window == null:
		print("  (no player in this scene: skipped)")
		return
	window.close()
	var counter := Chest.new()
	counter.shop = true
	counter.name = "Counter_unattended"
	_main.add_child(counter)
	var path := str(counter.get_path())
	var errors: Array[String] = []
	var shut: Array[int] = [0]
	window.refused.connect(func(why: String) -> void: errors.append(why))
	window.closed.connect(func() -> void: shut[0] += 1)
	# An open store window on the counter, then the answer.
	window.open(counter, "")
	window.show_barter({"shop": path, "town": "Umbrage", "gold": 24, "goods": [], "buys": {}, "pack": [], "why": ""})
	var chat_was := window.chat_shown().duplicate()
	window.show_barter({"shop": path, "town": "Umbrage", "gold": 24, "goods": [], "buys": {}, "pack": [], "why": "unattended"})
	_check(not window.is_open() and shut[0] == 1 and errors.is_empty() and window.foot_shown() == "" and window.chat_shown() == chat_was,
		"the \"barter\" answer 'unattended' shuts the open store window: once, no error sound, no foot, no chat line (open %s, closed %d, refused %s, foot '%s')" % [window.is_open(), shut[0], errors, window.foot_shown()])
	window.open(counter, "")
	window.show_counter({"kind": "shop", "gold": 24, "jobs": [], "working": [], "waiting": [], "why": "unattended"})
	_check(not window.is_open() and shut[0] == 2 and errors.is_empty() and window.foot_shown() == "", "the \"counter\" answer 'unattended' shuts it the same (closed %d, refused %s)" % [shut[0], errors])
	window.open(counter, "")
	window.show_barter({"shop": path, "town": "Umbrage", "gold": 24, "goods": [], "buys": {}, "pack": [], "why": "too far from the counter"})
	_check(window.is_open() and errors == ["too far from the counter"] and shut[0] == 2 and window.foot_shown() != "",
		"any other why is as it was: the window stays, the foot says it, the error sounds (%s, foot '%s')" % [errors, window.foot_shown()])
	window.close()
	# The old shop panel: a drop at the counter answered 'unattended' is no refusal.
	var shop_panel: ShopPanel = _main.shop_panel
	var shop_errors: Array[String] = []
	shop_panel.refused.connect(func(why: String) -> void: shop_errors.append(why))
	shop_panel.open(counter)
	shop_panel.show_shop({"shop": path, "town": "Umbrage", "gold": 5, "goods": [], "offers": {}, "why": "unattended"})
	_check(shop_errors.is_empty() and shop_panel.why_shown() == "", "a thing put on the counter answered 'unattended': no error sound, no why text (%s, '%s')" % [shop_errors, shop_panel.why_shown()])
	shop_panel.show_shop({"shop": path, "town": "Umbrage", "gold": 5, "goods": [], "offers": {}, "why": "not enough gold (5)"})
	_check(shop_errors == ["not enough gold (5)"], "and any other why still refuses (%s)" % [shop_errors])
	shop_panel.open(null)
	# A press: the window opens on the first answer, titled by the merchant at the counter, and never on 'unattended'.
	var keeper: Resident = load(Main.RESIDENT).new()
	keeper.name = "UiUnattendedEdda"
	keeper.person = "Edda"
	keeper.trade = "merchant"
	var cell: Vector2i = _main._beside(me.tile, Vector2i(-1000, -1000))
	if cell == Main.NONE or not World.spawn(keeper, cell):
		_check(false, "a merchant stands beside the player")
		counter.free()
		return
	if not keeper.is_inside_tree():
		_main.add_child(keeper)
	counter.tile = cell + Vector2i(0, 1)
	var sent: Array[String] = []
	var spy := func(_who: GridEntity, name: String, args: Dictionary) -> void:
		sent.append("%s %s" % [name, args.get("do", "")])
	World.command_received.connect(spy)
	var barter_answer := {"shop": path, "town": "Umbrage", "gold": 24, "goods": [], "buys": {}, "pack": [], "why": ""}
	_main.close_other()
	_main.open_other(counter)  # This scene's world may answer on the spot (a listen server); what it answers is the server's rule, not this row's.
	_check(sent.has("barter "), "a press on the counter sends the barter look (%s)" % [sent])
	_main.close_other()
	_main._counter_wanted = counter  # The press waiting on its answer (a joined client's round trip).
	_main._counter_wanted_until = Time.get_ticks_msec() + Main.COUNTER_ANSWER_MSEC
	errors.clear()
	_check(not window.is_open(), "before the answer: no window")
	_main._on_counter_told({"counter": path, "kind": "shop", "gold": 24, "jobs": [], "working": [], "waiting": [], "why": "unattended"})
	_main._on_barter_told({"shop": path, "town": "Umbrage", "gold": 24, "goods": [], "buys": {}, "pack": [], "why": "unattended"})
	_check(not window.is_open() and _main._counter_wanted == null and errors.is_empty(), "its first answer 'unattended': no window opened, the want gone, nothing said")
	# Any other why opens none either (the window opens only on an answer whose why is empty: it never opens to show a refusal).
	_main._counter_wanted = counter
	_main._counter_wanted_until = Time.get_ticks_msec() + Main.COUNTER_ANSWER_MSEC
	_main._on_barter_told({"shop": path, "town": "Umbrage", "gold": 24, "goods": [], "buys": {}, "pack": [], "why": "too far from the counter"})
	_check(not window.is_open() and _main._counter_wanted == null and errors.is_empty() and window.foot_shown() == "", "its first answer 'too far from the counter': no window opened, the want gone, nothing said")
	_main._counter_wanted = counter
	_main._counter_wanted_until = Time.get_ticks_msec() + Main.COUNTER_ANSWER_MSEC
	_main._on_barter_told(barter_answer)
	_check(window.is_open() and window.with == counter and window.title_shown() == "Edda" and _main._counter_wanted == null,
		"its first answer without a why: the store window opens on the counter, titled by the merchant at it (open %s, title '%s')" % [window.is_open(), window.title_shown()])
	# He leaves his post with the window merely open (ui-design's look, 12:21): nothing asks the server, so the client asks once.
	var home := keeper.tile
	sent.clear()
	_main._update_counter_keeper()
	_check(sent.is_empty() and _main._counter_keeper_seen == keeper, "the keeper at his counter, the window open: nothing is sent (%s)" % [sent])
	# He steps off, still within the server's reach (3 cells): its answer is clean and the window stays, so the look goes again with each step.
	World._relocate(keeper, home + Vector2i(2, 0))
	_main._update_counter_keeper()
	_check(sent == ["barter "] and _main._counter_keeper_seen == keeper and window.is_open(), "he steps off to 2 cells: one barter look (%s), a clean answer leaves the window open" % [sent])
	_main._update_counter_keeper()
	_main._update_counter_keeper()
	_check(sent.size() == 1, "standing still off the counter sends none more (%d sent)" % sent.size())
	World._relocate(keeper, home + Vector2i(4, 0))
	_main._update_counter_keeper()
	_check(sent.size() == 2, "he steps to 4 cells: another look (%d sent)" % sent.size())
	World._relocate(keeper, home)
	_main._update_counter_keeper()
	_check(sent.size() == 2 and _main._counter_keeper_seen == keeper, "back at the counter: quiet again (%d sent)" % sent.size())
	World._relocate(keeper, home + Vector2i(3, 0))
	_main._update_counter_keeper()
	_check(sent.size() == 3, "and off it again: a look again (%d sent)" % sent.size())
	World._relocate(keeper, home)
	_main._update_counter_keeper()
	keeper.queue_free()
	World.despawn(keeper)
	_main._update_counter_keeper()
	_check(sent.size() == 4 and _main._counter_keeper_seen == null, "he is gone: one look (%d sent), the check disarmed" % sent.size())
	_main._update_counter_keeper()
	_check(sent.size() == 4, "and nothing after (%d sent)" % sent.size())
	_main._on_barter_told({"shop": path, "town": "Umbrage", "gold": 24, "goods": [], "buys": {}, "pack": [], "why": "unattended"})
	_check(not window.is_open(), "he walks off and the next answer is 'unattended': the open window shuts")
	_main._counter_wanted = counter
	_main._counter_wanted_until = Time.get_ticks_msec() + Main.COUNTER_ANSWER_MSEC
	_main._on_barter_told(barter_answer)
	_check(window.is_open() and window.title_shown() == BarterPanel.title_words(""), "no merchant at the counter: the window is titled as before ('%s')" % window.title_shown())
	# E facing the counter with the pointer on nothing (ui-design's c5_key_e): the faced drawn shop counter is what E opens.
	var faced_from := me.tile
	var faced_at := faced_from + Vector2i(0, 1)
	me.facing = Vector2i(0, 1)
	if counter.spawned:
		World._relocate(counter, faced_at)
	else:
		World.spawn(counter, faced_at)  # The world's own entity at the cell faced (get_entity_at finds only spawned ones).
	_main.close_other()
	_main._counter_wanted = null
	sent.clear()
	_main._press_e()
	_main._release_e()
	_check(_main._e_target == counter and sent.has("barter "),
		"E pressed facing a shop counter, the pointer on nothing, targets it and asks for its window (target %s, sent %s)" % [_main._e_target, sent])
	# Economy's fronted-counter rule (560 amended (2)) turns this row: nobody fronts this counter (it has no town, no merchant at it), so the
	# world answers \"unattended\": no window opens and the want is cleared. A fronted press opening it is watched joined, not here.
	_check(not window.is_open() and _main._counter_wanted == null,
		"(the row economy's rule turns: with no merchant fronting the counter the world answers unattended: no window, the want cleared (open %s, want %s))" % [window.is_open(), _main._counter_wanted])
	_main.close_other()
	me.facing = Vector2i(0, -1)
	_main._press_e()
	_check(_main._e_target != counter, "and facing away from it, E does not")
	_main._release_e()
	_main.close_other()
	World.command_received.disconnect(spy)
	World.despawn(counter)
	counter.free()


func _test_world_map() -> void:
	print("== the world map: the areas laid out, the ways, the player's area, M and Esc ==")
	var panel: WorldMapPanel = _main.world_map_panel
	_check(panel != null and not panel.visible and panel.world == null, "there, hidden, not built yet")
	_main.open_world_map()
	var boxes: Dictionary = panel.boxes()
	_check(panel.visible and panel.world != null and boxes.has("castle") and boxes.has("wilds"),
		"opened: built from the levels (%d areas)" % boxes.size())
	var apart := true
	var names: Array = boxes.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			if (boxes[names[i]] as Rect2).intersects(boxes[names[j]]):
				apart = false
	_check(apart, "no two areas' boxes overlap")
	var hidden_ways := panel.world.ways.filter(func(way: Dictionary) -> bool: return bool(way.get("hidden", false)))
	_check(not hidden_ways.is_empty() and panel.ways_drawn().size() == panel.world.ways.size() - hidden_ways.size()
		and panel.ways_drawn().all(func(way: Dictionary) -> bool: return not bool(way.get("hidden", false))),
		"a hidden link (the barrow's, 608) is drawn nowhere on the known world (589 amended; %d hidden of %d)" % [hidden_ways.size(), panel.world.ways.size()])
	_check(WorldMapPanel.end_mark({"kind": "edge"}) == "" and WorldMapPanel.end_mark({"kind": "link", "cue": "down", "closed": false, "hidden": false}) == "mouth"
		and WorldMapPanel.end_mark({"kind": "link", "cue": "up", "closed": false, "hidden": false}) == "ring"
		and WorldMapPanel.end_mark({"kind": "link", "cue": "sealed", "closed": true, "hidden": false}) == "sealed"
		and WorldMapPanel.end_mark({"kind": "link", "cue": "none", "closed": true, "hidden": false}) == "sealed"
		and WorldMapPanel.end_mark({"kind": "link", "cue": "arch", "closed": false, "hidden": false}) == "dot",
		"a link's end mark on the known world by its cue: a dark mouth down, a light ring up, dim when sealed, the dot otherwise (589, ui's side)")
	_check(panel.ways_drawn().any(func(way: Dictionary) -> bool: return WorldMapPanel.end_mark(way) == "mouth"),
		"the barrow's way down ends in a mouth")
	# TASK 104: the lands where the plane puts them, from what the player knows of them; nothing not heard of is drawn.
	var own_was := panel.own_area
	panel.own_area = "wilds"
	panel.set_world_state({}, [])
	_check(panel.land_state("wilds") == "known" and panel.land_state("hills") == "" and panel.land_state("castle") == "" and panel.land_state("test_room") == ""
			and panel.land_state("sample") == "" and panel.drawn_lands() == ["wilds"],
		"a first hour: the land the player stands in, no empty boxes for the rest (%s)" % [panel.drawn_lands()])
	panel.set_world_state({"known_areas": ["wilds"], "known_places": ["hills/camp"]}, [])
	_check(panel.land_state("hills") == "heard" and panel.drawn_lands() == ["hills", "wilds"], "a land a place of which is known is heard of: drawn under fog, before the known (%s)" % [panel.drawn_lands()])
	panel.set_world_state({"known_areas": ["wilds", "foothills"], "guide": {"companion": "Wren", "places": [], "areas": ["forest"]}}, [])
	_check(panel.land_state("foothills") == "known" and panel.land_state("forest") == "heard" and panel.land_state("hills") == "",
		"known by the player's record, heard of by her way, none by nothing")
	var wilds_rect: Rect2 = panel.boxes()["wilds"]
	var foothills_rect: Rect2 = panel.boxes()["foothills"]
	_check(wilds_rect.size == Vector2(panel.world.areas["wilds"]["size"]) and foothills_rect.end.y <= wilds_rect.position.y + 0.5 and foothills_rect.position.x == wilds_rect.position.x,
		"the foothills lie north of the wilds as the plane has them, each its own size (%s, %s)" % [wilds_rect, foothills_rect])
	_check(not panel.door_of("barrow").is_empty() and not panel.area_shown("barrow") and panel.world_cell("barrow", Vector2i.ZERO) != Vector2.INF,
		"an indoor level has a door on the plane and no place of its own until the player has been to it")
	panel.set_world_state({"known_areas": ["wilds", "barrow"]}, [])
	_check(panel.area_shown("barrow") and not panel.drawn_lands().has("barrow"), "been to, it is a square at its door, not a land")
	panel.own_area = "test_room"
	_check(panel.land_state("test_room") == "" and not panel.drawn_lands().has("test_room"), "a test level is no land on the map, even where the player stands")
	panel.own_area = "wilds"
	panel.own_cell = Vector2i(10, 20)
	_check(panel.world_cell("wilds", panel.own_cell) == panel.boxes()["wilds"].position + Vector2(10.5, 20.5), "the player's arrow is at their cell on the plane")
	panel.open()
	var lands_zoom := panel.view_zoom
	_check(panel.visible and lands_zoom > 0.0 and panel.view_centre == panel.boxes()["wilds"].get_center(), "opened on the player's land, filling the well (%.2f)" % lands_zoom)
	panel.zoom(-1)
	var out_zoom := panel.view_zoom
	panel.zoom(5)
	_check(out_zoom <= lands_zoom and panel.view_zoom > out_zoom, "the wheel zooms out and in (%.2f, %.2f, %.2f)" % [out_zoom, lands_zoom, panel.view_zoom])
	panel.close()
	panel.own_area = own_was
	panel.own_cell = Vector2i(-1, -1)
	panel.set_world_state({}, [])
	_check(not WorldMapPanel.holder_named(["nobody", 1]) and not WorldMapPanel.holder_named(null) and WorldMapPanel.holder_named(["goblins", 3]),
		"an unclaimed place names no holder")
	_check(panel.own_area == World.zone.name, "the player's area is the zone (%s)" % panel.own_area)
	_check(panel.faction_look("goblins")["name"] == "the Blood Rot" and panel.faction_look("nobody")["name"] == "nobody",
		"a faction's name and colour from levels/factions.json")
	panel.set_world_state({"holdings": {"wilds/camp": ["goblins", 3]}, "known_areas": ["wilds"], "known_places": ["wilds/camp"],
		"party": [{"name": "Wren", "area": "castle", "kind": "companion"}]}, [{"name": "Tam", "area": panel.own_area, "kind": "player"}])
	_check(panel.holdings.has("wilds/camp") and panel.known_areas.has("wilds") and panel.party.size() == 2,
		"maps' world_state read: holdings, known, the party here and elsewhere")
	# 804 amended (13): each known area's places found under its name, kept live by a Wayfaring gain.
	panel.set_world_state({"explored": {"wilds": [7, 23], "castle": [0, 0]}}, [])
	_check(panel.found_words("wilds") == "7 of 23 places found" and panel.found_words("castle") == "" and panel.found_words("barrow") == "",
		"the places found under an area's name in voice's words; none where there is nothing to find or nothing told")
	var explored_was: Variant = _main.world_state.get("explored")
	_main._on_message("reward", {"track": "explore", "amount": 1, "of": "the shieling", "words": "the shieling", "bar": {"have": 8, "need": 23}})
	_check(_main.world_state.get("explored", {}).get(_main.zone_name_here()) == [8, 23] and panel.found_words(_main.zone_name_here()) == "8 of 23 places found",
		"a Wayfaring gain's bar moves the count of the area the player stands in (%s)" % [_main.world_state.get("explored")])
	_main._on_message("reward", {"track": "deed", "amount": 1, "of": "x", "bar": {"have": 1, "need": 2}})
	_check(_main.world_state.get("explored", {}).get(_main.zone_name_here()) == [8, 23], "another track's bar leaves it be")
	if explored_was == null:
		_main.world_state.erase("explored")
	else:
		_main.world_state["explored"] = explored_was
	# The guide (551, ui's side): what she knows the way to, the marks' words, the ask box.
	panel.set_world_state({"guide": {"companion": "Wren", "places": ["wilds/camp"], "areas": ["castle"]}}, [])
	_check(panel.knows_way("wilds/camp") and panel.knows_way("castle") and not panel.knows_way("wilds/well") and not panel.knows_way(""),
		"what she knows the way to, from world_state's guide")
	_check(TownSheet.ask_words({"kind": "sought", "trade": "farmer", "where": "at the old farmstead"}) == "We have no farmer. One is said to be at the old farmstead."
			and TownSheet.ask_words({"kind": "sought", "trade": "farmer", "where": ""}) == "We have no farmer."
			and TownSheet.status_picture("ask", {"kind": "sought", "trade": "farmer"}) == "food_sack",
		"the first rescue's ask: voice's words with and without where, the farmer's picture (613 amended (3))")
	_check(WorldMapPanel.knows_words("Wren") == "Wren knows the way" and WorldMapPanel.ask_words("Wren").begins_with("ask Wren to lead you there")
		and WorldMapPanel.leads_words("Wren") == "> Wren leads you here", "the mark's words, the ask box's, the led row's")
	_check(Main.led_words("Wren", "the Barrow") == "Following Wren to the Barrow: move to take the lead"
		and Main.led_words("Wren", "") == "Following Wren: move to take the lead", "the HUD's words while led, with and without the place")
	_check(panel.place_words("castle") == str(panel.world.areas["castle"].get("display_name", "castle"))
		and panel.place_words("nowhere/x") == "nowhere/x" and panel.place_words("") == "", "a place or area's shown name from the map")
	var asked: Array = []
	panel.guide_asked.connect(func(to: String) -> void: asked.append(to))
	panel.show_ask("wilds/camp")
	_check(panel.ask_pending() == "wilds/camp", "the ask box stands beside a place she knows")
	panel.confirm_ask()
	_check(asked == ["wilds/camp"] and panel.ask_pending() == "", "Enter: the ask goes out as the guide command's place, the box gone")
	panel.show_ask("wilds/well")
	_check(panel.ask_pending() == "", "no box for a place she does not know")
	panel.show_ask("wilds/camp")
	panel.close()
	_check(panel.ask_pending() == "", "closing the map closes the box")
	# TASK 104: the list beside the map: the places a player finds, found or told, under the land's name, and the ask under its row.
	panel.own_area = "wilds"
	panel.set_world_state({"known_areas": ["wilds"], "known_places": ["wilds/old_farmstead", "wilds/store"], "explored": {"wilds": [1, 6]},
		"guide": {"companion": "Wren", "places": ["wilds/ruined_barn"], "areas": []}}, [])
	panel.open()
	var rows := panel.place_rows("wilds")
	var by_id := {}
	for row: Dictionary in rows:
		by_id[str(row["id"])] = bool(row["found"])
	_check(by_id == {"wilds/old_farmstead": true, "wilds/ruined_barn": false},
		"the rows are the places to find: the one found, the one she has told of; not the posts, not the town's store, not the unknown (%s)" % [by_id])
	_check(is_equal_approx(panel.found_share("wilds"), 1.0 / 6.0) and panel.found_share("castle") < 0.0 and panel.list_lands()[0] == "wilds",
		"the found line's share, none where nothing is to find; the player's land first")
	_check(panel._blocks.has("wilds") and panel._list.get_child_count() == panel.list_lands().size(), "a block in the list for each land named")
	panel.show_ask("wilds/ruined_barn")
	_check(panel._ask_box != null and panel._ask_box.is_inside_tree() and panel.ask_pending() == "wilds/ruined_barn", "the ask stands under her row, in the list")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	panel._input(esc)
	_check(panel.ask_pending() == "" and panel._ask_box == null, "Esc: no, the box goes and the map stays open")
	# The mend (the coordinator's read of 8af9170bf): a tick that changes nothing keeps the list, a click on another land drops the
	# ask, a place she knows the way to has a row whether it is one to find or not, and a frame is drawn with the panel open.
	var stall := ""
	var stall_name := ""
	var wilds_places: Dictionary = panel.world.areas["wilds"].get("places", {})
	for key: String in wilds_places:
		var place: Dictionary = wilds_places[key]
		if not bool(place.get("explore", false)) and str(place.get("name", "")) != "":
			stall = "wilds/" + key
			stall_name = str(place["name"])
			break
	panel.set_world_state({"known_areas": ["wilds"], "known_places": ["wilds/old_farmstead"], "explored": {"wilds": [1, 6]},
		"guide": {"companion": "Wren", "places": ["wilds/ruined_barn", stall], "areas": []}}, [])
	var stall_row := false
	var count_rows := 0
	for row: Dictionary in panel.place_rows("wilds"):
		count_rows += 1
		stall_row = stall_row or str(row["id"]) == stall
	_check(not stall.is_empty() and stall_row and panel.found_words("wilds") == "1 of 6 places found",
		"a place she knows the way to has a row, to find or not (%s), and the count stays the places to find (%s)" % [stall, panel.found_words("wilds")])
	var first_block: Node = panel._list.get_child(0)
	for i in 5:
		panel.set_world_state({"known_areas": ["wilds"], "known_places": ["wilds/old_farmstead"], "explored": {"wilds": [1, 6]},
			"guide": {"companion": "Wren", "places": ["wilds/ruined_barn", stall], "areas": []}}, [])
	_check(is_instance_valid(first_block) and not first_block.is_queued_for_deletion() and panel._list.get_child(0) == first_block,
		"a tick that changes nothing the list shows leaves the list as it is (its hover stays)")
	panel._place_clicked(stall)
	_check(panel.ask_pending() == stall and panel._ask_box != null, "a click on her row stands the ask under it (%s)" % stall_name)
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	asked.clear()
	panel._input(enter)
	_check(asked == [stall] and panel.ask_pending() == "", "Enter at that ask: guide_asked with the place's id")
	panel._place_clicked(stall)
	panel._well_clicked(panel.to_well(panel.boxes()["wilds"].get_center()))
	_check(panel.ask_pending() == "" and panel._ask_box == null, "a click in the well drops the ask, and Enter then sends nothing")
	panel.show_ask("wilds/no_such_place")
	_check(panel.ask_pending() == "", "an ask for a place with no row is not held")
	# The painting (the well's own draw runs only in a drawn frame, which this scene has none of with the HUD out of sight): the land's picture
	# in the quiet palette with its water still blue, and its buildings' footprints.
	var picture: Texture2D = panel._texture_of("wilds")
	var water := 0
	if picture != null:
		var image := picture.get_image()
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				if c.a > 0.0 and c.b > c.r + 0.1 and c.b > c.g:
					water += 1
	_check(picture != null and water > 100 and panel._footprints.has("wilds") and not (panel._footprints["wilds"] as Array).is_empty(),
		"the land's picture is read in the quiet palette with its water blue (%d blue pixels), and its buildings' footprints (%d)" % [water, (panel._footprints.get("wilds", []) as Array).size()])
	panel.close()
	panel.own_area = own_was
	panel.set_world_state({}, [])
	_main.open_world_map()
	panel.set_world_state({}, [])
	_main.escape()
	_check(not panel.visible, "Esc closes it")
	_main.press_m()
	_check(_main.minimap.big and not panel.visible, "M: the zone's big map")
	_main.press_m()
	_check(not _main.minimap.big and not panel.visible, "M again: closed, the world map not in its cycle")
	# Its own page (Jeff): the button under the corner map, or its key.
	var button: Button = _main.minimap.world_button
	await get_tree().process_frame
	var k: float = _main.minimap.ui_scale()
	var screen: Vector2 = _main.minimap.get_viewport_rect().size
	_check(button != null and button.visible and button.text == Minimap.WORLD_WORDS
			and button.position.y >= (Minimap.CORNER_TOP + Minimap.CORNER_SIZE) * k and button.position.x + button.size.x <= screen.x,
		"a world map button under the corner map (%s)" % [button.position if button != null else "none"])
	_check(_main.quest_panel.position.y >= button.position.y + button.size.y, "the quest card under the button")
	button.pressed.emit()
	_check(panel.visible and not _main.minimap.big, "the button: the world map")
	button.pressed.emit()
	_check(not panel.visible, "the button again: closed")
	_main.press_m()
	_main.toggle_world_map()
	_check(panel.visible and not _main.minimap.big, "its key over the zone's big map: the world map in its place")
	_main.press_m()
	_check(not panel.visible and _main.minimap.big, "M over the world map: the zone's map")
	_main.press_m()
	await get_tree().process_frame
	_check(not _main.minimap.big and button.visible, "closed: the button back")
	_check(Keys.DEFAULTS["world_map"] == KEY_J and Keys.WORDS.has("world_map"), "its key, J, among the Controls")


func _test_access() -> void:
	print("== accessibility: the interface size, the text size, the colour set ==")
	var panel: OptionsPanel = _main.options_panel
	var kept: Array = [Net._settings_override, Net.player_id, Net.player_name, Net.ui_scale, Net.text_scale, Net.colours]
	Net._settings_override = preload("res://tests/test_ports.gd").scratch_path("ui_test_access.cfg")
	Net.save_settings("127.0.0.1", 17841, "", Net.player_name)
	_check(panel.choices.has("ui_scale") and panel.choices.has("text_scale") and panel.choices.has("colours"),
		"a choice row each for the interface size, the text size and the colours")
	var body_was := UiTheme.theme().default_font_size
	var title_was := UiTheme.theme().get_font_size("font_size", "Title")
	(panel.choices["text_scale"]["buttons"]["1.50"] as Button).pressed.emit()
	_check(is_equal_approx(Net.text_scale, 1.5) and UiTheme.theme().default_font_size == roundi(body_was * 1.5)
			and UiTheme.theme().get_font_size("font_size", "Title") == roundi(title_was * 1.5)
			and UiTheme.size("body") == roundi(body_was * 1.5)
			and "text_scale=1.50" in FileAccess.get_file_as_string(Net._settings_override),
		"Largest text: the theme's sizes half again, settings.cfg follows")
	(panel.choices["text_scale"]["buttons"]["1.00"] as Button).pressed.emit()
	_check(UiTheme.theme().default_font_size == body_was and UiTheme.theme().get_font_size("font_size", "Title") == title_was,
		"and back to the .tres's own")
	(panel.choices["ui_scale"]["buttons"]["1.25"] as Button).pressed.emit()
	_check(is_equal_approx(Net.ui_scale, 1.25) and "ui_scale=1.25" in FileAccess.get_file_as_string(Net._settings_override),
		"Larger interface: Net and settings.cfg follow (the root scales when there is a window)")
	(panel.choices["ui_scale"]["buttons"]["1.00"] as Button).pressed.emit()
	var friend_was := UiTheme.color("friend")
	(panel.choices["colours"]["buttons"]["distinct"] as Button).pressed.emit()
	_check(Net.colours == "distinct" and UiTheme.color("friend") != friend_was
			and UiTheme.color("friend").is_equal_approx(Color.html("#7ab8ec"))
			and "colours=distinct" in FileAccess.get_file_as_string(Net._settings_override),
		"Distinct colours: the theme's friend colour swapped, settings.cfg follows")
	var normal: Dictionary = UiTheme.COLOUR_SETS["normal"]
	var distinct: Dictionary = UiTheme.COLOUR_SETS["distinct"]
	var apart := true
	for a: String in distinct:
		for b: String in distinct:
			if a < b and absf(Color.html(distinct[a]).get_luminance() - Color.html(distinct[b]).get_luminance()) < 0.08:
				apart = false
	_check(normal.keys() == distinct.keys() and apart, "the Distinct set differs in lightness between every pair, not hue alone")
	(panel.choices["colours"]["buttons"]["normal"] as Button).pressed.emit()
	_check(UiTheme.color("friend").is_equal_approx(friend_was), "and back")
	# The low-horizon camera trial (decision 623): a Video row, camera=low in settings.cfg.
	var low_was := Net.camera_low
	var told: Array = []
	var hear := func(low: bool) -> void: told.append(low)
	Net.camera_low_changed.connect(hear)
	_check(panel.choices.has("camera"), "a Video row for the low-horizon camera trial")
	(panel.choices["camera"]["buttons"]["on"] as Button).pressed.emit()
	_check(Net.camera_low and told == [true] and "camera=low" in FileAccess.get_file_as_string(Net._settings_override),
		"On: Net.camera_low, the view told once, settings.cfg camera=low")
	(panel.choices["camera"]["buttons"]["on"] as Button).pressed.emit()
	_check(told == [true], "pressed again: not told again")
	(panel.choices["camera"]["buttons"]["off"] as Button).pressed.emit()
	_check(not Net.camera_low and told == [true, false] and "camera=high" in FileAccess.get_file_as_string(Net._settings_override),
		"Off: told, and settings.cfg camera=high")
	Net.camera_low_changed.disconnect(hear)
	Net.set_camera_low(low_was, false)
	_check(Net.camera_low_from("") and Net.camera_low_from("low") and not Net.camera_low_from("high") and not Net.camera_low_from(" high\r"),
		"623 amended: camera= missing (never touched) or low reads low; high, chosen by hand, stays high")
	DirAccess.remove_absolute(Net._settings_override)
	Net._settings_override = kept[0]
	Net.player_id = kept[1]
	Net.player_name = kept[2]
	Net.set_ui_scale(kept[3], false)
	Net.set_text_scale(kept[4], false)
	Net.set_colours(kept[5], false)


## Jeff (2026-10-28): the Options "better organized and decluttered": a tab
## per kind, Character first; every key in one group; the Testing keys an
## admin's or a host's alone.
func _test_options_tabs() -> void:
	print("== the Options in tabs ==")
	var panel: OptionsPanel = _main.options_panel
	var titles: Array[String] = []
	for page in panel.tabs.get_children():
		titles.append(str(page.name))
	_check(titles == ["Character", "Display", "Interface", "Sound", "Controls", "Credits"] and panel.tab_shown() == "Character",
		"tabs %s, Character in front" % [titles])
	var display := panel.tabs.get_node(^"Display")
	var interface := panel.tabs.get_node(^"Interface")
	_check(display.is_ancestor_of(panel.choices["camera"]["buttons"]["on"]) and display.is_ancestor_of(panel.resolution)
			and interface.is_ancestor_of(panel.choices["hints"]["buttons"]["on"]) and interface.is_ancestor_of(panel.choices["colours"]["buttons"]["normal"])
			and panel.tabs.get_node(^"Sound").is_ancestor_of(panel.sliders["music_volume"])
			and panel.tabs.get_node(^"Controls").is_ancestor_of(panel.key_buttons["open"]),
		"the camera and resolution on Display; the sizes, colours and controls list on Interface; the volumes on Sound; the keys on Controls")
	var grouped: Array[String] = []
	for group: Array in OptionsPanel.KEY_GROUPS:
		for action: String in group[1]:
			grouped.append(action)
	var missing: Array[String] = []
	for action: String in Keys.WORDS:
		if grouped.count(action) != 1:
			missing.append(action)
	_check(missing.is_empty() and panel.key_buttons.size() == Keys.WORDS.size(), "every key in exactly one group (off: %s)" % [missing])
	var was_shown := panel.visible
	var dev_was: Callable = panel.dev_keys
	panel.dev_keys = func() -> bool: return false
	if panel.visible:
		panel.toggle()
	panel.toggle()
	var hidden_for_players := not panel.dev_rows.visible and panel.dev_rows.is_ancestor_of(panel.key_buttons["debug"])
	panel.toggle()
	panel.dev_keys = func() -> bool: return true
	panel.toggle()
	_check(hidden_for_players and panel.dev_rows.visible, "Debug text and Builder mode: hidden for a player, shown for an admin or a host")
	panel.show_tab("Controls")
	var on_controls := panel.tab_shown() == "Controls"
	panel.toggle_credits()
	_check(on_controls and panel.tab_shown() == "Credits", "show_tab brings one forward; the credits open their tab")
	panel.toggle_credits()
	panel.show_tab("Character")
	panel.dev_keys = dev_was
	if panel.visible != was_shown:
		panel.toggle()


## 722, ui's side: the pack's eight in a 4 x 2 grid with the hands and the
## armour beside; a personal chest's 48 twelve a line, titled "Your chest",
## with "Deposit unequipped"; a double-click deposits, withdraws or equips.
func _test_inventory_panel() -> void:
	print("== the inventory (722): the pack 4 x 2, your chest of 48, a double-click ==")
	var pack: PackPanel = _main.pack_panel
	if pack == null:
		_check(false, "the pack panel exists")
		return
	pack.open(null)
	var grids := pack._player_row.get_children()
	var in_grid: Array[int] = []
	for box in grids[0].get_children():
		in_grid.append((box as PackPanel.SlotBox).index)
	var gear: Array[int] = []
	for box: PackPanel.SlotBox in pack.sheet.boxes.values():
		gear.append(box.index)
	_check(PackPanel.layout_of(null) == "carrier" and grids.size() == 1 and (grids[0] as GridContainer).columns == 4
			and in_grid == Items.ALL_PACK_SLOTS and gear == CharacterSheet.SLOT_PLACES.keys()
			and not pack.box_in(true, Items.ARMOUR).hand and not pack.box_in(true, Items.PACK_SLOTS[4]).hand,
			"the player's row: the pack's twelve 4 x 3 (819) (%s), the hands, the armour and the worn slots on the sheet (787, 788: %s)" % [in_grid, gear])
	var drawn: Array[int] = in_grid + gear
	_check(in_grid.size() == 12 and gear.size() == 11 and Items.BAG in gear
			and not Items.SATCHEL_SLOTS.any(func(i: int) -> bool: return i in drawn),
			"the satchel off (819 amended): twelve pack boxes and eleven worn squares on the sheet, the bag's among them (the approved window), none for its row (%d, %d)" % [in_grid.size(), gear.size()])
	await _test_character_sheet(pack)
	var locker := Locker.new()
	locker.name = "TestLocker"
	add_child(locker)
	pack.open(locker)
	var chest_boxes := PackPanel.boxes_of(pack._other_row)
	_check(PackPanel.layout_of(locker) == "locker" and chest_boxes.size() == Locker.LOCKER_SLOTS
			and (pack._other_row.get_child(0) as GridContainer).columns == PackPanel.LOCKER_COLUMNS
			and pack.title_shown(false) == "Your chest" and pack._other_head.get_node(^"Deposit").visible,
			"your chest: %d boxes, 12 a line, titled \"Your chest\", Deposit unequipped shown" % chest_boxes.size())
	_check(chest_boxes.all(func(box: PackPanel.SlotBox) -> bool: return not box.empty_shown()),
		"no empty square of your chest pictures a hat or a sword (their slot numbers only match the worn squares')")
	# The chest's window clear of the corner map (ui-design, 11-15: look_rolf_03f991be1 had "Your chest" and its Deposit under
	# the map at 1600 x 900). A 1600 x 900 window, as 1920 x 1080 and 4K, lays the HUD out on 3840 x 2160 (canvas_items,
	# expand), so 2160 lines is its layout, and the only one the game draws. The chest opened and placed in the same frame
	# (a frame's refresh drops a test chest beside nobody), its rect meets neither the corner column nor the World map
	# button, its foot keeps the bottom margin, and it is on the screen; the plain pack after it is back at the margin.
	var win := get_window()
	var scale_was := [win.content_scale_mode, win.content_scale_aspect, win.content_scale_size]
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var margin := float(UiTheme.constant("margin"))
	for lines: int in [2160]:
		win.content_scale_size = Vector2i(int(round(lines * 16.0 / 9.0)), lines)
		for i in 2:
			await get_tree().process_frame
		var screen := pack.get_viewport_rect()
		pack.open(locker)
		pack.reset_size()
		pack._keep_clear()
		var least := pack.get_combined_minimum_size()
		var rect := Rect2(Vector2(screen.end.x + pack.offset_right - least.x, screen.end.y - margin - least.y), least)
		var column := PackPanel.corner_column(screen)
		var button: Rect2 = _main.minimap.world_button.get_global_rect() if _main.minimap != null and _main.minimap.world_button != null else Rect2()
		_check(int(screen.size.y) == lines and PackPanel.layout_of(pack.other) == "locker" and not rect.intersects(column) and not rect.intersects(button)
				and screen.encloses(rect) and least.y > screen.size.y - column.end.y - 2.0 * margin,
				"at %d lines your chest's window %s, as tall as it reaches the corner map's foot, stands clear of the column %s and the World map button %s, on the screen" % [lines, rect, column, button])
		pack.open(null)
		pack.reset_size()
		pack._keep_clear()
		_check(is_equal_approx(pack.offset_right, -margin), "at %d lines the plain pack back at the bottom-right margin (%s)" % [lines, pack.offset_right])
	win.content_scale_mode = scale_was[0]
	win.content_scale_aspect = scale_was[1]
	win.content_scale_size = scale_was[2]
	for i in 2:
		await get_tree().process_frame
	var carrier := Chest.new()  # A companion's row is a carrier's (Items.CARRIED slots), as here.
	carrier.name = "TestCarrier"
	carrier.slots = Items.tidy([], Items.CARRIED)
	add_child(carrier)
	pack.open(carrier)
	var her_grid: Array[int] = []
	for box in pack._other_row.get_child(0).get_children():
		her_grid.append((box as PackPanel.SlotBox).index)
	_check(PackPanel.layout_of(carrier) == "carrier" and her_grid == Items.ALL_PACK_SLOTS and (pack._other_row.get_child(0) as GridContainer).columns == 4
			and pack._other_row.get_child_count() == 2,
			"a companion's pack row: her twelve 4 x 3 (819), her hands and armour beside (%s)" % [her_grid])
	var her_drawn: Array[int] = []
	for grid in pack._other_row.get_children():
		for box in grid.get_children():
			her_drawn.append((box as PackPanel.SlotBox).index)
	_check(her_drawn.size() == 15 and not Items.BAG in her_drawn and not Items.SATCHEL_SLOTS.any(func(i: int) -> bool: return i in her_drawn),
			"the satchel off (819 amended): her row draws 15 boxes, none for the bag or its row (%s)" % [her_drawn])
	# The player's body freed under its row (maps' view_world_test, 11-14: the freed player went to layout_of): the refresh
	# draws on, never faulting.
	var kept_player: GridEntity = pack.player
	var gone := Chest.new()
	gone.slots = Items.tidy([], Items.CARRIED)
	add_child(gone)
	pack.player = gone
	gone.free()
	pack._refresh()
	_check(not is_instance_valid(pack.player),
		"the player freed under the pack: it refreshes without a fault (787 amended (8); the engine error fails the scene)")
	pack.player = kept_player
	pack.open(locker)  # Your chest again, for the double-clicks below.
	carrier.queue_free()
	var player: Player = _main._local_player()
	if player != null:
		var pack_slot: int = Items.PACK_SLOTS[5]
		_check(_main.pack_double_click(true, pack_slot) == "deposit" and _main.pack_double_click(true, Items.RIGHT_HAND) == "equip"
				and _main.pack_double_click(false, 3) == "withdraw",
				"chest open, a double-click: a pack thing deposited, a hand's taken off, a chest thing withdrawn")
	# A storage chest (one loot window, Jeff: "you can only drag and drop"): a
	# double click moves a thing across, both ways; a cache's opens its find.
	if player != null:
		var store := Chest.new()
		store.name = "TestStore"
		store.slots = Items.tidy(["", "wood_bundle", "", ""], Chest.SLOTS)
		add_child(store)
		pack.open(store)
		var was := player.slots.duplicate()
		player.slots[Items.PACK_SLOTS[2]] = "herbs"
		var rope := store.slots.find("wood_bundle")
		var bare := store.slots.find("")
		var moved: Array = [Main._stores(store), _main.pack_double_click(false, rope), _main.pack_double_click(true, Items.PACK_SLOTS[2]),
			_main.pack_double_click(false, bare), rope, bare]
		_check(moved.slice(0, 4) == [true, "transfer", "transfer", ""],
				"a storage chest open, a double-click moves a thing to the pack, and from the pack into the chest; an empty square nothing (%s)" % [moved])
		store.cache = "crypt_cache"
		_check(not Main._stores(store), "a cache is no store: it opens its find")
		player.slots = was
		pack.open(null)
		store.queue_free()
	pack.open(null)
	_check(not pack._other_head.get_node(^"Deposit").visible and (player == null or _main.pack_double_click(true, Items.PACK_SLOTS[0]) == "equip"),
			"the chest closed: no deposit button; a double-click in the pack equips")
	_check(_main.context_hint_for(null) == "", "no hint for nothing")
	locker.queue_free()


func _test_keys() -> void:
	print("== the keys: today's defaults, a rebinding swap, settings round trip, the Options rows ==")
	var today := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
		"open": KEY_E, "pack": KEY_I, "pick_up": KEY_F, "drop": KEY_G, "throw": KEY_T, "talk": KEY_ENTER,
		"talk_log": KEY_TAB, "map": KEY_M, "lantern": KEY_L, "reset": KEY_R, "options": KEY_O, "hints": KEY_H,
		"debug": KEY_F3, "fullscreen": KEY_F11, "builder": KEY_K, "phrase_1": KEY_1, "phrase_2": KEY_2,
		"phrase_3": KEY_3, "phrase_4": KEY_4, "stand": KEY_SHIFT, "signature": KEY_CTRL, "bandage": KEY_B, "screenshot": KEY_F12, "yes": KEY_Y,
		"card": KEY_C, "town": KEY_N, "world_map": KEY_J, "crouch": KEY_X}
	var same := Keys.DEFAULTS.size() == today.size()
	for action: String in today:
		same = same and int(Keys.DEFAULTS.get(action, -1)) == int(today[action])
	_check(same, "every default key is the key the game has always used (%d actions)" % today.size())
	Keys.reset()
	var press := InputEventKey.new()
	press.keycode = KEY_E
	press.pressed = true
	_check(Keys.pressed(press, "open") and not Keys.pressed(press, "pack"), "Keys.pressed: E opens, not the pack")
	var enter := InputEventKey.new()
	enter.keycode = KEY_KP_ENTER
	enter.pressed = true
	_check(Keys.pressed(enter, "talk"), "the keypad's Enter counts as Enter")
	Keys.bind("open", KEY_I)
	_check(Keys.code("open") == KEY_I and Keys.code("pack") == KEY_E, "binding I to open swaps the pack to E: no key twice")
	Keys.bind("open", KEY_ESCAPE)
	_check(Keys.code("open") == KEY_I, "Esc is never bound")
	var lines := Keys.lines()
	_check("key_open=I" in lines and "key_pack=E" in lines and lines.size() == 2, "settings lines for the two changed (%s)" % [lines])
	Keys.reset()
	Keys.read({"key_open": "I", "key_pack": "E", "key_map": "nonsense"})
	_check(Keys.code("open") == KEY_I and Keys.code("pack") == KEY_E and Keys.code("map") == KEY_M, "read back; nonsense left as it was")
	Keys.reset()
	# 453 amended: the walk reads its keys through the table. The controls
	# list's walk line belongs to the WASD scheme (the click scheme's lines
	# name the tilt and turn keys).
	var scheme := Net.controls
	Net.controls = "wasd"
	_check(Keys.walk_names() == "WASD" and _main.hint_lines().has("WASD\twalk"), "the walk's keys by default: WASD, named so in the controls list")
	var folder_line := ""
	for line: String in _main.hint_lines():
		if line.contains("screenshot, saved in the"):
			folder_line = line
	_check(not folder_line.is_empty() and not folder_line.contains("\\") and not folder_line.contains(":/") and not folder_line.contains("C:"),
		"the controls list names the screenshots folder, not its full path (%s)" % folder_line)
	Input.parse_input_event(_key_event(KEY_Z, true, KEY_W))  # W's place on an AZERTY keyboard sends Z.
	Input.flush_buffered_events()
	_check(Keys.walk_held() == "w", "a walk key at its default is read by its physical place too (AZERTY's Z walks forward)")
	Keys.bind("forward", KEY_UP)
	_check(Keys.walk_held() == "", "rebound, it is read by its keycode alone")
	Input.parse_input_event(_key_event(KEY_Z, false, KEY_W))
	Input.parse_input_event(_key_event(KEY_UP, true))
	Input.flush_buffered_events()
	_check(Keys.walk_held() == "w" and Keys.walk_names() == "Up A S D" and _main.hint_lines().has("Up A S D\twalk")
			and "key_forward=Up" in Keys.lines(), "Up bound to forward: held, it walks forward; the list says Up A S D; saved as key_forward=Up")
	Net.controls = "click"
	_check(_main._client3d == null or _main.hint_lines().has("Up / S\ttilt"), "the click scheme's tilt line names it too")
	Input.parse_input_event(_key_event(KEY_UP, false))
	Input.flush_buffered_events()
	Keys.reset()
	Net.controls = scheme
	_check(Keys.walk_held() == "" and Keys.walk_names() == "WASD", "let go and reset: nothing held, WASD again")
	_check(_main.hint_lines().has("E\topen a chest, crate, cart, door; your companion's pack") and _main._item_action_of(KEY_G) == "drop"
			and _main._phrase_of(KEY_3) == 3 and _main._phrase_of(KEY_9) == 0, "Main reads the table: the hints' keys, the item keys, the phrases")
	var panel: OptionsPanel = _main.options_panel
	var kept: Array = [Net._settings_override, Net.player_id, Net.player_name]
	Net._settings_override = preload("res://tests/test_ports.gd").scratch_path("ui_test_keys.cfg")
	Net.save_settings("127.0.0.1", 17841, "", Net.player_name)
	_check(panel.key_buttons.size() == Keys.WORDS.size() and panel.key_buttons["open"].text == "E", "a key row per action, showing its key")
	panel.visible = true
	panel.begin_rebind("open")
	_check(panel.key_buttons["open"].text == "press a key", "pressed: it waits for a key")
	var q := InputEventKey.new()
	q.keycode = KEY_Q
	q.pressed = true
	panel._input(q)
	_check(Keys.code("open") == KEY_Q and panel.key_buttons["open"].text == "Q" and panel.rebinding == ""
			and "key_open=Q" in FileAccess.get_file_as_string(Net._settings_override),
		"Q pressed: open is Q, shown, saved")
	panel.visible = false
	Keys.reset()
	Net.save_view_settings()
	_check("key_open" not in FileAccess.get_file_as_string(Net._settings_override), "reset: no key lines saved")
	DirAccess.remove_absolute(Net._settings_override)
	Net._settings_override = kept[0]
	Net.player_id = kept[1]
	Net.player_name = kept[2]


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])


## A key event as the keyboard would send it: [param keycode] pressed or
## released, from the key at [param physical] (the same key when not given).
static func _key_event(keycode: Key, pressed: bool, physical: Key = KEY_NONE) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = physical if physical != KEY_NONE else keycode
	event.pressed = pressed
	return event



## TASK 77 (economy's 986, ui's side): a "barter" pack row carrying "refused" is a thing this counter won't take whatever its kind sells for.
## Dimmed (the part's dim state) with no price on its square and never picked, in the store layout and in the docked one; its why is the
## square's hover words and, pressed, the foot's, in rust. And the docked window's foot says a buy, a sale and a refusal (ui-design's TASK 77).
func _test_refused_rows() -> void:
	print("\n== a pack row the counter refuses is dimmed with no price, its why on hover and press; the docked foot tells (TASK 77) ==")
	var panel: BarterPanel = _main.barter_panel
	var pack: PackPanel = _main.pack_panel
	var me: Player = _main._local_player()
	if panel == null or pack == null or me == null:
		print("  (no barter panel or player in this scene: its checks skipped)")
		return
	var had_slots: Array = me.slots.duplicate()
	var stocked: Array = []
	stocked.resize(Items.CARRIED)
	stocked.fill("")
	stocked[0] = "hide"
	stocked[1] = "sword"
	stocked[2] = "dagger"
	stocked[3] = "bandaging_kit"  # No row of his mentions it.
	stocked[Items.RIGHT_HAND] = "sword"  # A hand's own sword, offered in the docked window too.
	World.set_slots(me, stocked)
	pack.player = me
	var kept_other: GridEntity = pack.other
	pack.other = null  # Main's _update_pack shuts every window when the pack's other is out of reach, as a leftover of an earlier test is.
	var kept_wanted: Variant = _main._pack_wanted
	_main._pack_wanted = null  # And one walked to opens on arrival: a leftover want would open its chest over the window.
	var kept_counter: Variant = _main._counter_wanted
	_main._counter_wanted = null  # A press waiting on a counter's answer opens that counter's window over ours (765 amended (5)).
	var kept_talk: Variant = _main._talk_wanted
	_main._talk_wanted = null
	var starter_why := "starter gear: no one will buy it"
	var rows := {"shop": "", "town": "Umbrage", "gold": 12, "goods": [{"uid": 101, "id": "bandaging_kit", "price": 1}],
		"buys": {"hide": {"gold": 20, "up_to": 5}, "sword": {"gold": 8, "up_to": 5}}, "fenced": {},
		"pack": [{"slot": 0, "uid": 201, "id": "hide"}, {"slot": 1, "uid": 202, "id": "sword", "refused": starter_why},
			{"slot": 2, "uid": 203, "id": "dagger"}, {"slot": Items.RIGHT_HAND, "uid": 206, "id": "sword", "refused": starter_why}], "why": ""}
	var sold: Array = []
	var trade := func(_shop: GridEntity, give: Array, _take: Array, _gold: int) -> void: sold.append(give)
	panel.trade_asked.connect(trade)
	# The store layout.
	panel.close()
	panel.open(null, "Snagfin")
	panel.show_barter(rows)
	var view: StoreView = panel._store_view
	view._refused.clear()  # An earlier row's rust rim and lit squares still stamped on these ids (a second long) are not this one's.
	view._new.clear()
	view._apply_looks()
	_check(panel._layout_store() and view.visible and panel.pays_for(202) == 0 and panel.pays_for(201) == 20 and panel.refused_why(202) == starter_why and panel.refused_why(201) == "",
		"a refused row pays nothing whatever its kind's price (the sword's 8), its why read; the hide pays (%d, %d)" % [panel.pays_for(202), panel.pays_for(201)])
	var plain: StoreView.Square = view.square_for("mine", 0)
	var refused_sq: StoreView.Square = view.square_for("mine", 1)
	var unbought: StoreView.Square = view.square_for("mine", 2)
	var empty_sq: StoreView.Square = view.square_for("mine", 7)
	_check(plain != null and refused_sq != null and unbought != null and plain.state == "rest" and refused_sq.state == "dim" and unbought.state == "dim",
		"store layout: the hide at rest; the refused sword and the dagger (a kind he doesn't buy) dim (%s, %s, %s)" % [plain.state if plain else "", refused_sq.state if refused_sq else "", unbought.state if unbought else ""])
	_check(empty_sq == null or empty_sq.state == "rest", "an empty square never dims")
	var mine := view.squares_shown("mine")
	_check(mine.slice(0, 3) == ["mine 0 20", "mine 1 -1", "mine 2 -1"], "no price chip on the refused sword nor the dagger (%s)" % [mine.slice(0, 3)])
	var screen := Vector2(1280, 720)
	var over_last := BarterPanel.tip_position(Rect2(Vector2(1200, 600), Vector2(40, 40)), Vector2(260, 30), screen)
	var over_first := BarterPanel.tip_position(Rect2(Vector2(100, 600), Vector2(40, 40)), Vector2(260, 30), screen)
	_check(is_equal_approx(over_last.x + 260.0, screen.x) and is_equal_approx(over_last.y, 564.0) and over_first == Vector2(100, 564),
		"a long tip over the last column is shifted left to stay on the screen, above the square as before; over a first column it stays at the square's left (%s, %s)" % [over_last, over_first])
	_check(BarterPanel.tip_position(Rect2(Vector2(10, 100), Vector2(40, 40)), Vector2(2000, 30), screen).x == 0.0, "a tip wider than the screen starts at its left edge")
	_check(refused_sq.words == starter_why and unbought.words == Items.name_of("dagger") and plain.words == Items.name_of("hide"),
		"hovered, the refused sword says the server's own why; the others keep the thing's name (%s | %s)" % [refused_sq.words, unbought.words])
	# A press: the rust rim flashes, the foot says the why in rust, nothing is asked, and the square goes back to dim.
	panel._on_store_square("mine", 1)
	_check(refused_sq.state == "refused" and panel.foot_shown() == starter_why and view.foot_is_refused() and sold.is_empty(),
		"pressed: the rust rim, the foot says the why in rust, nothing sold (%s, '%s')" % [refused_sq.state, panel.foot_shown()])
	view._refused.clear()
	view._apply_looks()
	refused_sq = view.square_for("mine", 1)  # The press redrew the window: the square is a new one.
	_check(refused_sq.state == "dim", "the rim over, the square is back to dim (%s)" % refused_sq.state)
	panel._on_store_square("mine", 2)
	_check(panel.foot_shown() == "Snagfin won't take that." and view.foot_is_refused() and sold.is_empty(), "a kind he doesn't buy: his won't-take line, as before (%s)" % panel.foot_shown())
	var under_pointer: StoreView.Square = view.square_for("mine", 2)  # The press redrew the window: the new square is under a pointer that has not moved.
	under_pointer.mouse_entered.emit()
	for i in 3:
		await get_tree().process_frame
	under_pointer = view.square_for("mine", 2)
	_check(under_pointer.state == "refused", "a press on a kind he won't take: the rust rim stands over a pointer that stays on the square (%s)" % under_pointer.state)
	panel.close()
	# The docked layout: a person who talks, her goods; the pack's own dim takes the refused row; a press says why in the foot.
	var keeper: Resident = load(Main.RESIDENT).new()
	keeper.name = "UiRefusedEdda"
	keeper.person = "Edda"
	keeper.trade = "merchant"
	var cell: Vector2i = _main._beside(me.tile, Vector2i(-1000, -1000))
	if cell == Main.NONE or not World.spawn(keeper, cell):
		_check(false, "a merchant stands beside the player")
		World.set_slots(me, had_slots)
		pack.other = kept_other
		_main._pack_wanted = kept_wanted
		_main._counter_wanted = kept_counter
		_main._talk_wanted = kept_talk
		panel.trade_asked.disconnect(trade)
		return
	if not keeper.is_inside_tree():
		_main.add_child(keeper)
	panel.open(keeper, "Edda")
	panel.set_person(keeper, true, true)
	panel.show_barter(rows)
	for i in 3:
		await get_tree().process_frame
	_check(panel.is_open() and panel.docked() and not panel._layout_store() and pack.prices_shown().get(0, -1) == 20 and not pack.prices_shown().has(1) and not pack.prices_shown().has(2),
		"docked: the hide priced, the refused sword and the dagger with no chip (%s; open %s docked %s store %s talks %s trades %s pack.visible %s other %s wanted %s counter %s talk %s)" % [pack.prices_shown(),
			panel.is_open(), panel.docked(), panel._layout_store(), panel.talks, panel.trades, pack.visible, pack.other, _main._pack_wanted, _main._counter_wanted, _main._talk_wanted])
	var box_hide: PackPanel.SlotBox = pack.box_in(true, 0)
	var box_sword: PackPanel.SlotBox = pack.box_in(true, 1)
	var box_dagger: PackPanel.SlotBox = pack.box_in(true, 2)
	var box_rope: PackPanel.SlotBox = pack.box_in(true, 3)
	var box_hand: PackPanel.SlotBox = pack.box_in(true, Items.RIGHT_HAND)
	_check(box_hide.state == "rest" and box_sword.state == "dim" and box_dagger.state == "dim" and box_rope.state == "dim" and box_hand.state == "hand_dim",
		"docked: the hide at rest; the refused sword, the dagger, a thing no row mentions and the hand's sword in the part's dim (%s, %s, %s, %s, %s)" % [box_hide.state, box_sword.state, box_dagger.state, box_rope.state, box_hand.state])
	_check(is_equal_approx(box_sword.icon.modulate.a, UiSlot.FADED) and is_equal_approx(box_hand.icon.modulate.a, UiSlot.FADED) and is_equal_approx(box_hide.icon.modulate.a, 1.0),
		"docked: their pictures faded by the part, the hide's whole (%s, %s, %s)" % [box_sword.icon.modulate.a, box_hand.icon.modulate.a, box_hide.icon.modulate.a])
	panel._rebuild()  # A redraw with the prices unchanged (the barter answer, a press) must not undo the fade (the joined look: alpha 1.00).
	panel._rebuild()
	_check(box_sword.state == "dim" and is_equal_approx(box_sword.icon.modulate.a, UiSlot.FADED) and box_hand.state == "hand_dim" and is_equal_approx(box_hand.icon.modulate.a, UiSlot.FADED),
		"docked: still dim after redraws with nothing changed (%s, %s)" % [box_sword.icon.modulate.a, box_hand.icon.modulate.a])
	box_hand.mouse_entered.emit()
	var lit := box_hand.state == "hover" and is_equal_approx(box_hand.icon.modulate.a, 1.0)
	box_hand.mouse_exited.emit()
	_check(lit and box_hand.state == "hand_dim" and is_equal_approx(box_hand.icon.modulate.a, UiSlot.FADED), "docked: a hover lights the hand's sword and goes back to dim (%s)" % box_hand.state)
	panel.toggle_give(202)
	_check(panel.give.is_empty() and panel.foot_shown() == starter_why and panel._foot.refused,
		"docked: a press on the refused sword picks nothing and the foot says its why, in rust (%s)" % panel.foot_shown())
	_check(panel._why.text != starter_why or not panel._why.visible, "said once: not also in the old why line")
	panel.toggle_give(203)
	_check(panel.give.is_empty() and panel.foot_shown() == "Edda won't take that." and panel._foot.refused, "docked: a kind she doesn't buy says her won't-take line in the foot (%s)" % panel.foot_shown())
	panel.toggle_give(201)
	_check(panel.give.keys() == [201] and panel.foot_shown().is_empty(), "docked: the next pick lets the told line go (%s)" % panel.foot_shown())
	panel.toggle_give(201)
	# The told line of a sale and a buy in the docked foot: the Buy button's trade is told as a click in the store window is.
	panel.toggle_give(201)
	_check(panel.button_shown().begins_with("Sell") and panel._button.visible and not panel._button.disabled, "docked: the hide picked, the order stands (%s)" % panel.button_shown())
	panel._confirm()
	_check(panel._pending.get("cue", "") == "sold" and not panel._pending.is_empty(), "docked: the Sell waits on its answer (%s)" % [panel._pending])
	panel._pending["at"] = 0
	var slots_after: Array = me.slots.duplicate()
	slots_after[0] = ""
	World.set_slots(me, slots_after)
	var after_pack: Array = [rows["pack"][1], rows["pack"][2], rows["pack"][3]]
	panel.show_barter({"shop": "", "town": "Umbrage", "gold": 32, "goods": rows["goods"], "buys": rows["buys"], "fenced": {}, "pack": after_pack, "why": ""})
	await get_tree().process_frame
	await get_tree().process_frame
	_check(panel.foot_shown() == "Sold a raw hide for 20 gold." and not panel._foot.refused, "docked: a sale's told line in the foot, said not rusted (%s)" % panel.foot_shown())
	panel.toggle_take(101)
	panel._confirm()
	_check(panel._pending.get("cue", "") == "bought", "docked: the Buy waits on its answer (%s)" % [panel._pending])
	panel._pending["at"] = 0
	panel.show_barter({"shop": "", "town": "Umbrage", "gold": 31, "goods": [], "buys": rows["buys"], "fenced": {}, "pack": after_pack, "why": ""})
	await get_tree().process_frame
	await get_tree().process_frame
	_check(panel.foot_shown() == "Bought a bandaging kit for 1 gold." and not panel._foot.refused, "docked: a buy's told line in the foot, said not rusted (%s)" % panel.foot_shown())
	panel.close()
	panel.open(keeper, "Edda")
	panel.set_person(keeper, true, true)
	panel.show_barter(rows)
	_check(panel.foot_shown().is_empty(), "a fresh opening starts with an empty foot (%s)" % panel.foot_shown())
	panel.close()
	World.despawn(keeper)
	keeper.queue_free()
	World.set_slots(me, had_slots)
	pack.other = kept_other
	_main._pack_wanted = kept_wanted
	_main._counter_wanted = kept_counter
	_main._talk_wanted = kept_talk
	panel.trade_asked.disconnect(trade)

## 560, ui's side: the click that interacts, the bubble's bar, the barter window.
func _test_barter() -> void:
	print("== the resident click and the store window (560, 765, ui's side) ==")
	_check(BarterPanel.button_words("Buy", 2) == "Buy (2 items)" and BarterPanel.button_words("Sell", 1) == "Sell (1 item)"
		and BarterPanel.pay_words("herbs", 3) == "Pay (3 herbs)" and BarterPanel.pay_words("herbs", 1) == "Pay (1 herb)" and BarterPanel.pay_words("gold", 10) == "Pay (10 gold)"
		and BarterPanel.pay_words("antlers", 1) == "Pay (1 pair of antlers)" and BarterPanel.pay_words("antlers", 5) == "Pay (5 pairs of antlers)",
		"the button's words (voice's): the verb and the count, item at one; Healing's Pay with what is handed")
	_check(BarterPanel.total_words(-11, false) == "11" and BarterPanel.total_words(20, false) == "20"
		and BarterPanel.total_words(20, true) == "+20" and BarterPanel.total_words(-4, true) == BarterPanel.MINUS + "4",
		"the Total: plain for Buy and Sell; a Trade's signed, a true minus when the player pays")
	_check(BarterPanel.shortfall_words(-15, 12) == "You need 3 more gold." and BarterPanel.shortfall_words(-5, 12) == "" and BarterPanel.shortfall_words(10, 0) == "",
		"the shortfall when the purse can't cover what is owed (voice's)")
	_check(BarterPanel.time_words(90) == "2 min" and BarterPanel.time_words(40) == "40 s", "the time left on work in hand, short")
	var panel: BarterPanel = _main.barter_panel
	var pack: PackPanel = _main.pack_panel
	if panel == null or pack == null:
		print("  (no barter panel in this scene: its checks skipped)")
		return
	var asked: Array = []
	panel.trade_asked.connect(func(_shop: GridEntity, give: Array, take: Array, gold_balance: int) -> void: asked.append([give, take, gold_balance]))
	var refusals: Array = []
	panel.refused.connect(func(why: String) -> void: refusals.append(why))
	var sample := {"shop": "", "town": "Umbrage", "gold": 12,
		"goods": [{"uid": 101, "id": "sword", "price": 10}, {"uid": 102, "id": "bandaging_kit", "price": 1}],
		"buys": {"hide": {"gold": 20, "up_to": 1}, "dagger": {"gold": 6, "up_to": 1}}, "fenced": {203: 3},
		"pack": [{"slot": 0, "uid": 201, "id": "hide"}, {"slot": 1, "uid": 202, "id": "dagger"}, {"slot": 2, "uid": 204, "id": "hide"},
			{"slot": 3, "uid": 203, "id": "dagger"}, {"slot": 7, "uid": 205, "id": "food_sack"}], "why": ""}
	# 852: the approved store window, one click a buy or a sale. The player's pack is set for it.
	var me: Player = _main._local_player()
	var had_slots: Array = me.slots.duplicate() if me != null else []
	var had_uids: Array = World.slot_uids(me) if me != null else []
	if me != null:
		var stocked: Array = []
		stocked.resize(Items.CARRIED)
		stocked.fill("")
		stocked[0] = "hide"
		stocked[1] = "dagger"
		stocked[2] = "hide"
		stocked[3] = "dagger"
		stocked[7] = "food_sack"
		World.set_slots(me, stocked)
		pack.player = me
	panel.open(null, "Snagfin")
	panel.show_barter(sample)
	var view: StoreView = panel._store_view
	_check(panel.is_open() and panel._layout_store() and view.visible and panel.title_shown() == "Snagfin" and view.tabs_shown() == ["store*"] and pack.suppressed,
		"opened for the merchant: the store window, his name the title, the Store tab open, the separate pack let go (%s, %s)" % [panel.title_shown(), view.tabs_shown()])
	_check(view.goods_head_shown() == "Snagfin's goods" and view.gold_shown() == 12, "his goods on the left, your gold at the pack's head (%s, %d)" % [view.goods_head_shown(), view.gold_shown()])
	_check(panel.trusted_shown() == "", "no \"trusted\" in the barter: no mark")
	panel.show_barter(sample.merged({"trusted": true}, true))
	var trusted_on := panel.trusted_shown()
	panel.show_barter(sample)
	_check(trusted_on == "Trusted" and panel.trusted_shown() == "" and panel.title_shown() == "Snagfin",
		"the town's trusted prices: \"Trusted\" after the title; gone when the key is left out (%s)" % trusted_on)
	_check(panel.boxes_shown() == ["good 101 gold 10", "good 102 gold 1"] and panel.box_words("good", 101) == Items.name_of("sword"),
		"his goods as squares, each with its price, the name on hover (%s)" % [panel.boxes_shown()])
	if me != null:
		var mine := view.squares_shown("mine")
		_check(mine.slice(0, 5) == ["mine 0 20", "mine 1 6", "mine 2 20", "mine 3 3", "mine 7 -1"],
			"what he pays on the player's squares, none on what he won't take (%s)" % [mine.slice(0, 5)])
	# One click on a good: bought (asked), or the line says why not and nothing is asked.
	panel._on_store_square("good", 101)
	panel._pending["at"] = 0  # No pack change in a test: the line needs no wait.
	_check(asked == [[[], [101], -10]] and not panel.foot_shown().begins_with("You need"), "a click on the sword asks the trade: take it for 10 (%s)" % [asked])
	panel.show_barter({"shop": "", "gold": 2, "goods": [{"uid": 102, "id": "bandaging_kit", "price": 1}], "buys": sample["buys"], "fenced": {203: 3}, "pack": sample["pack"], "why": ""})
	_check(panel.foot_shown() == "Bought a sword for 10 gold." and not view.foot_is_refused(), "the sword gone from his shelf and the purse down: the foot line says it (%s)" % panel.foot_shown())
	panel._on_store_square("good", 101)
	panel.show_barter(sample.merged({"gold": 5}, true))
	panel._on_store_square("good", 101)
	_check(panel.foot_shown() == "You need 5 more gold." and view.foot_is_refused() and refusals.has("You need 5 more gold."), "short of gold: the foot line in rust, the error cue (%s)" % panel.foot_shown())
	asked.clear()
	panel.show_barter(sample)
	# A sale: the hide for 20; a thing he won't take says so; the town having enough says so.
	panel._on_store_square("mine", 0)
	panel._pending["at"] = 0  # No pack change in a test: the line needs no wait.
	_check(asked == [[[201], [], 20]], "a click on a hide: sold for what he pays (%s)" % [asked])
	panel.show_barter({"shop": "", "gold": 32, "goods": sample["goods"], "buys": sample["buys"], "fenced": {203: 3}, "pack": [{"slot": 1, "uid": 202, "id": "dagger"}, {"slot": 2, "uid": 204, "id": "hide"}, {"slot": 3, "uid": 203, "id": "dagger"}, {"slot": 7, "uid": 205, "id": "food_sack"}], "why": ""})
	_check(panel.foot_shown() == "Sold a raw hide for 20 gold.", "the hide gone from the pack, the purse up: the foot line says it (%s)" % panel.foot_shown())
	# Playtest's find (v0.1.212, Rolf's): one click sold three perch for 3 gold and the foot said "a perch".
	_check(BarterPanel.sale_words("Sold a perch for 3 gold.", "fish", 3, 3) == "Sold 3 perch for 3 gold."
			and BarterPanel.sale_words("Sold a hide for 20 gold.", "hide", 1, 20) == "Sold a hide for 20 gold."
			and BarterPanel.sale_words("Sold a hide for 20 gold.", "hide", 2, 0) == "Sold a hide for 20 gold.",
		"a sale that took a stack says how many went; one thing, or no gold gained, keeps the plain line")
	_check(Main._listed([{"id": "fish", "count": 3}], 0) == "3 perch" and Main._plural("copper brooch") == "copper brooches"
			and Main._plural("healing remedy") == "healing remedies" and Main._plural("key") == "keys",
		"the line's plurals: the catalog's own (perch), ch/sh/x +es, consonant+y ies (%s)" % Main._listed([{"id": "fish", "count": 3}], 0))
	asked.clear()
	panel._on_store_square("mine", 7)
	_check(asked.is_empty() and panel.foot_shown() == "Snagfin won't take that." and view.foot_is_refused(), "a thing he won't take: the line says so in rust, nothing asked (%s)" % panel.foot_shown())
	panel.show_barter({"shop": "", "gold": 5, "goods": [], "buys": {}, "fenced": {}, "pack": [], "why": "the prices have moved"})
	_check(panel.foot_shown() == "the prices have moved" and view.foot_is_refused() and refusals.has("the prices have moved"), "a refusal: its why in the foot line, in rust, and the error cue")
	panel.show_barter(sample)
	panel.near = false
	panel._on_store_square("good", 102)
	_check(panel.foot_shown() == BarterPanel.STEP_CLOSER and asked.is_empty(), "out of reach: Step closer to trade., nothing asked")
	panel.near = true
	panel.set_points({"food_sack": "Food goes to the cook."})
	panel.show_barter(sample)
	panel._on_store_square("mine", 7)
	_check(panel.foot_shown() == "Food goes to the cook.", "a thing he won't take where the server says who does: its words (%s)" % panel.foot_shown())
	panel.set_points({})
	var pointed: Dictionary = sample.duplicate(true)
	pointed["points"] = {"food_sack": "That goes to Rolf at the stall."}
	panel.show_barter(pointed)
	panel._on_store_square("mine", 7)
	_check(panel.foot_shown() == "That goes to Rolf at the stall.", "a counter's barter carrying points: the same words a person's offers give (986, TASK 77 tail; %s)" % panel.foot_shown())
	panel.close()
	_check(not panel.is_open() and not view.visible and not pack.suppressed and not pack.held_open and panel.foot_shown() == "",
		"closed: the window gone, the pack let go and shown as it was")
	if me != null:
		World.set_slots(me, had_slots, had_uids)
	# 799 amended (2): a camp's trader buys your raws through Sell (npc's "barter": goods [], buys, why).
	var trader: Resident = load(Main.RESIDENT).new()
	trader.name = ("Resident_" + Offers.CAMP_TRADER + "toll").validate_node_name()
	_check(Main.is_camp_trader(trader) and _main._barters(trader) and Main.answers_clicks_only(trader),
		"a camp's trader: his window barters (Sell), answering clicks only")
	trader.free()
	panel.open(null, "Hrolf")
	var camp := {"shop": "", "resident": "", "town": "toll", "gold": 12, "goods": [], "fenced": {}, "why": "",
		"buys": {"hide": {"gold": 4, "up_to": 2}}, "pack": [{"slot": 0, "uid": 301, "id": "hide"}, {"slot": 1, "uid": 302, "id": "dagger"}]}
	panel.show_barter(camp)
	_check(panel.pays_for(301) == 4 and panel.pays_for(302) == 0, "his Sell: a hide he buys at 4; a dagger he won't")
	camp["buys"] = {}
	camp["why"] = "I've no coin left for that."
	panel.show_barter(camp)
	_check(panel.why_shown() == "I've no coin left for that." and panel.pays_for(301) == 0,
		"his purse empty: economy's purse word shown in the foot line, nothing bought (%s)" % panel.why_shown())
	panel.close()
	# The bar under a greeting resident's bubble: without a bubble it closes at once.
	var oda: GridEntity = load(Main.RESIDENT).new()
	oda.person = "Oda"
	oda.trade = "cook"
	if _main._local_player() != null:
		var hints_on: bool = Net.hints
		Net.hints = true
		_check(_main.context_hint_for(oda) == "LMB  interact", "the hint over a townsperson with hints=on: LMB  interact")
		Net.hints = false
		_check(_main.context_hint_for(oda) == "", "hints off: nothing over a townsperson (Jeff, 2026-10-22)")
		Net.hints = hints_on
	# A joined client's bar (Jeff on v0.1.168: "barter must not be in the game yet, it just says talk"):
	# a resident's trade and person are set on the server after the spawn and the spec carries neither,
	# so a client's bar reads them only if Resident replicates them from its spawn on (npc's fix).
	var sync := oda.get_node_or_null("Sync") as MultiplayerSynchronizer
	var config: SceneReplicationConfig = sync.replication_config if sync != null else null
	_check(config != null and config.has_property(NodePath(".:trade")) and config.property_get_spawn(NodePath(".:trade"))
		and config.has_property(NodePath(".:person")) and config.property_get_spawn(NodePath(".:person")),
		"a resident's trade and person replicate from the spawn on, so a joined client's bar can read them (the medicine man's Barter)")
	oda.trade = "medicine_man"
	_check(_main._barters(oda), "the medicine man barters (his care and his goods)")
	oda.trade = ""
	_check(not _main._barters(oda), "a body with no trade told (a joined client before the fix): Talk only, the bug Jeff saw")
	oda.trade = "cook"
	_main._open_bar(oda)
	_check(_main._bar_name.text == "Oda" and _main._bar_barter.visible, "the bar names them; Barter for a maker (a cook, 562)")
	oda.trade = "farmer"
	_check(not _main._barters(oda), "no Barter for a farmer")
	oda.trade = "medicine_man"
	_check(_main._barters(oda), "Barter for the medicine man")
	oda.trade = "merchant"
	_main._open_bar(oda)
	_check(_main._bar_barter.visible == (_main._shop_counter_near(oda) != null), "the merchant's Barter needs a counter near")
	# 562: a maker's barter is keyed on the person, the message's "resident".
	_check(BarterPanel.for_path({"resident": "/a/b", "shop": ""}, "/a/b") and not BarterPanel.for_path({"resident": "/a/b", "shop": ""}, "/a/c")
		and BarterPanel.for_path({"shop": "/x"}, "/x") and not BarterPanel.for_path({"shop": "/x"}, "/y") and BarterPanel.for_path({}, "/z"),
		"a barter message is for its resident, else its shop, else anyone")
	_check(BarterPanel.title_words("Oda") == "Oda" and BarterPanel.title_words("", "temple") == "The temple's counter" and BarterPanel.title_words("") == "The shop",
		"the title: the seller's name; a counter's with nobody named; else The shop")
	_check(BarterPanel.empty_words({"goods": [], "buys": {}}) == "nothing to trade" and BarterPanel.empty_words({"goods": [], "buys": {"herb": {"gold": 2, "up_to": 3}}}) == "nothing for sale",
		"an empty shelf: nothing to trade, or nothing for sale when they still buy")
	oda.trade = "cook"
	panel.open(oda, "Oda")
	_check(panel.title_shown() == "Oda", "opened with the cook in person: her name")
	panel.close()
	# The healer's care (economy): Healing, a square for each way to pay, "retain" on Pay.
	_check(BarterPanel.care_given({"herbs": 5, "given": {"herbs": 3}}, "herbs") == 3 and BarterPanel.care_given({"herbs": 5, "given": {"herbs": 3}}, "antlers") == 0
		and BarterPanel.care_given({"herbs": 5}, "herbs") == 0 and BarterPanel.care_given(null, "herbs") == 0,
		"the tally from care's given, 0 without it (a client before npc's side)")
	var cared: Array = []
	panel.care_asked.connect(func(who: GridEntity, pay: String) -> void: cared.append([who, pay]))
	oda.trade = "medicine_man"
	panel.open(oda, "Hob")
	panel.show_barter({"gold": 12, "goods": [{"uid": 501, "id": "remedy", "price": 4}], "buys": {}, "fenced": {},
		"pack": [{"slot": 0, "uid": 301, "id": "herbs"}], "why": "", "care": {"gold": 10, "herbs": 5, "antlers": 0, "in_care": false, "by": ""}})
	_check(panel.boxes_shown() == ["good 501 gold 4", "care gold gold 10", "care herbs herbs 5"] and panel.box_words("care", "herbs") == "Healing",
		"his remedy, then Healing a square a way to pay with what is left to go, no antlers offered (%s)" % [panel.boxes_shown()])
	panel.toggle_take(501)
	panel.toggle_care("herbs")
	_check(panel.take.is_empty() and panel.care_pay == "herbs" and panel.button_shown() == "Pay (1 herb)" and panel.total_shown() == "Total herbs 1",
		"Healing picked lets the remedy go; one herb held: Pay (1 herb), an instalment (%s)" % panel.button_shown())
	panel.show_barter({"gold": 12, "goods": [], "buys": {}, "fenced": {}, "pack": [{"slot": 0, "uid": 301, "id": "herbs", "uids": [301, 302, 303], "count": 3}], "why": "",
		"care": {"gold": 10, "herbs": 5, "antlers": 5, "in_care": false, "by": "", "given": {"herbs": 3, "antlers": 0}}})
	_check(panel.boxes_shown().has("care herbs herbs 2 picked") and panel.button_shown() == "Pay (2 herbs)",
		"three herbs handed: two to go, and two of the three held are handed (%s)" % [panel.boxes_shown()])
	panel._confirm()
	_check(cared == [[oda, "herbs"]] and panel.care_pay.is_empty(), "Pay asks for his care, by the herbs")
	panel.toggle_care("gold")
	panel.show_barter({"gold": 5, "goods": [], "buys": {}, "fenced": {}, "pack": [], "why": "", "care": {"gold": 10, "herbs": 5, "antlers": 5, "in_care": false, "by": ""}})
	_check(panel.button_shown() == "Pay (10 gold)" and panel._button.disabled and panel.foot_shown() == "You need 5 more gold.", "a short purse: Pay dim, the shortfall said")
	panel.show_barter({"gold": 2, "goods": [], "buys": {}, "fenced": {}, "pack": [], "why": "", "care": {"gold": 10, "herbs": 5, "antlers": 5, "in_care": true, "by": "gold"}})
	_check(panel.care_pay.is_empty() and panel.boxes_shown() == ["care gold ", "care herbs ", "care antlers "], "held: the squares without prices, nothing to pick (%s)" % [panel.boxes_shown()])
	panel.close()
	_main._update_bar()
	_check(not _main._bar.visible, "no bubble and nobody on screen to sit under: the bar goes")
	# Jeff on v0.1.165: a click on a player opened the chat window with their name. Now nothing opens.
	var own_body: GridEntity = _main._local_player()
	if own_body != null and _main._chat_box != null:
		_main._close_chat()
		_main._open_talk(own_body)
		_check(not _main._chat_box.visible, "reaching a player by a click opens no chat window")
	oda.free()


func _test_sweep_key() -> void:
	print("
== F sweeps up what lies near (773, ui's side) ==")
	_check(Main.item_args("pick_up", Vector2i(3, 4)) == {"cell": [3, 4], "near": true} and Main.item_args("pick_up", Main.NONE) == {"near": true},
		"F asks for a sweep (near), the cursor's cell beside it")
	_check(Main.item_args("drop", Vector2i(3, 4)) == {} and Main.item_args("throw", Vector2i(3, 4)) == {"cell": [3, 4]}, "G and T unchanged")
	var taken := [{"uid": 1, "id": "knife", "cell": [2, 2]}, {"uid": 2, "id": "knife", "cell": [2, 2]},
		{"uid": 3, "id": "knife", "cell": [3, 2]}, {"uid": 4, "id": "no_such_thing", "cell": [3, 3]}, {"uid": 5, "id": "knife"}]
	var flights := Client3D.sweep_flights(taken)
	_check(flights.size() == 2 and flights[0] == {"slot": "item.knife", "cell": Vector2i(2, 2)} and flights[1]["cell"] == Vector2i(3, 2),
		"one flight per kind per cell, none for an unknown thing or no cell (%s)" % [flights])
	var many := []
	for i in 20:
		many.append({"uid": i, "id": "knife", "cell": [i, 0]})
	_check(Client3D.sweep_flights(many).size() == Client3D.SWEEP_FLIGHTS_MOST, "at most %d fly at once" % Client3D.SWEEP_FLIGHTS_MOST)


## X crouches and stands (784 amended (4)): the server's toggle, read back
## from the replicated Player.crouched.
func _test_crouch_key() -> void:
	print("\n== X crouches and stands (784 amended (4)) ==")
	var player: Player = _main._local_player()
	if player == null or not "crouched" in player:
		_check(player != null, "a player to crouch")
		return
	var x := InputEventKey.new()
	x.keycode = KEY_X
	x.pressed = true
	var was: bool = player.get("crouched")
	_main._unhandled_input(x)
	var down: bool = player.get("crouched")
	_main._unhandled_input(x)
	_check(down != was and bool(player.get("crouched")) == was and _main.hint_lines().any(func(l: String) -> bool: return l.ends_with("crouch")),
		"X crouches, X again stands (%s, %s, %s); the controls list names it" % [was, down, player.get("crouched")])
	player.set("crouched", false)


func _test_practice_bars() -> void:
	print("\n== weapon memory on the pack (766, ui's side): a bar on the weapon's square, its peak a notch, dim while it cools ==")
	var pack: PackPanel = _main.pack_panel
	var player: Player = _main._local_player()
	if pack == null or player == null:
		print("  (no pack or player in this scene: its checks skipped)")
		return
	var slots_was := player.slots.duplicate()
	var feel_was := player.art_feel.duplicate()
	var hand: int = Items.RIGHT_HAND
	var spot: int = Items.PACK_SLOTS[2]
	var slots := player.slots.duplicate()
	slots[hand] = "sword"
	slots[spot] = "bow"
	slots[Items.PACK_SLOTS[3]] = "dagger"
	player.slots = slots
	player.art_feel = {"swordplay": 0.4}
	pack.art_marks = {}
	pack._refresh()
	_check(pack.practice_shown(hand) == [0.4, 0.4, false] and pack.practice_shown(spot).is_empty() and pack.practice_shown(Items.PACK_SLOTS[3]).is_empty(),
		"the sword's square shows its practice; the unpractised bow and the dagger (no art) none (%s)" % [pack.practice_shown(hand)])
	_main._on_message("arts", {"swordplay": [0.75, false], "bow": [0.55, true]})
	_check(pack.art_marks == {"swordplay": [0.75, false], "bow": [0.55, true]}, "combat's \"arts\" message reaches the pack's marks (766 amended (3))")
	player.art_feel = {"swordplay": 0.4, "bow": 0.55}
	pack._refresh()
	_check(pack.practice_shown(hand) == [0.4, 0.75, false] and pack.practice_shown(spot) == [0.55, 0.55, true],
		"combat's marks: the sword's peak past its fill, the bow cooling (%s, %s)" % [pack.practice_shown(hand), pack.practice_shown(spot)])
	_check(World.ARTS.get("sword") == "swordplay" and World.ARTS.get("bow") == "bow", "the arts read from World.ARTS, the server's own table")
	player.slots = slots_was
	player.art_feel = feel_was
	pack.art_marks = {}
	pack._refresh()


## The character sheet (787): beside the pack whenever it shows, the hands
## and the armour on a figure, its foot level with the pack's, the load as
## two bars with the load lines on hover; a store window clear of both.
## A left press and release through the viewport at [param control]'s centre, in the
## viewport's own pixels, as the mouse would: how many reached the world (Main.world_clicks).
func _click_through(control: Control) -> int:
	var at := control.get_global_transform_with_canvas() * (control.size / 2.0)
	var before: int = _main.world_clicks
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	get_viewport().push_input(motion, true)
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		get_viewport().push_input(click, true)
		await get_tree().process_frame
	return _main.world_clicks - before


## The first shown square of [param type] under [param root] (an inner class: by its script).
func _square(root: Node, type: Variant) -> Control:
	for node: Node in root.find_children("*", "", true, false):
		if is_instance_of(node, type) and (node as Control).is_visible_in_tree():
			return node
	return null


func _test_window_clicks() -> void:
	print("
== a click on a window's square stays in the window, never a walk (Jeff on v0.1.202) ==")
	var barter: BarterPanel = _main.barter_panel
	var pack: PackPanel = _main.pack_panel
	if barter == null or pack == null or _main._local_player() == null:
		print("  (no windows or no player in this scene: its checks skipped)")
		return
	var reached: Dictionary = {}
	# The probe itself: a press on bare ground does reach the world.
	var ground := Control.new()
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.size = Vector2(4, 4)
	ground.position = Vector2(8, get_viewport().get_visible_rect().size.y * 0.5)
	add_child(ground)
	var bare := await _click_through(ground)
	ground.queue_free()
	pack.shown = true
	await get_tree().process_frame
	var mine := _square(pack.get_child(0), PackPanel.SlotBox)
	reached["pack"] = await _click_through(mine) if mine != null else -1
	var worn: Control = _square(pack.sheet, PackPanel.SlotBox) if is_instance_valid(pack.sheet) else null
	reached["character sheet"] = await _click_through(worn) if worn != null else -1
	barter.open(null, "Snagfin")
	barter.show_barter({"shop": "", "town": "Umbrage", "gold": 12,
		"goods": [{"uid": 101, "id": "sword", "price": 10}, {"uid": 102, "id": "bandaging_kit", "price": 1}],
		"buys": {"hide": {"gold": 20, "up_to": 1}}, "fenced": {},
		"pack": [{"slot": 0, "uid": 201, "id": "hide"}], "why": ""})
	for i in 3:
		await get_tree().process_frame
	var bought: Array = []
	var catch_trade := func(_shop: GridEntity, _give: Array, take: Array, _balance: int) -> void: bought.append(take)
	barter.trade_asked.connect(catch_trade)
	var good := _square(barter, StoreView.Square)  # 852: one click on his good buys it.
	reached["store's good (bought)"] = await _click_through(good) if good != null else -1
	var picked := bought.size()
	good = _square(barter, StoreView.Square)
	reached["store's good again"] = await _click_through(good) if good != null else -1
	barter.trade_asked.disconnect(catch_trade)
	barter.close()
	var town: TownSheet = _main.town_panel
	if town != null:
		var id := "%s/oakford" % _main.zone_name_here()
		var states_was: Dictionary = _main.town_states.duplicate()
		_main.town_states[id] = {"forge": {"state": "standing"}}
		_main.open_town(id)
		_main._on_message("town_sheet", {"town": id, "name": "Oakford", "at": true, "gold": 50,
			"stock": [{"id": "wood_bundle", "have": 4, "enough": 20, "short": 0.8}], "pays": {"wood_bundle": {"gold": 3, "up_to": 5}},
			"pack": [{"slot": 4, "uid": 903, "id": "wood_bundle"}]})
		for i in 3:
			await get_tree().process_frame
		var box := _square(town, TownSheet.TownBox)
		reached["town window"] = await _click_through(box) if box != null else -1
		town.visible = false
		_main.town_states = states_was
	pack.shown = false
	_check(bare == 1, "the probe: a press on bare ground reaches the world (%d)" % bare)
	_check(picked >= 1, "the store's good was bought by the click (%d)" % picked)
	_check(reached.values().all(func(n: int) -> bool: return n == 0),
		"a press on a square in the pack, the sheet, the store and the town window never reaches the world (%s; -1: no square)" % [reached])


## A press anywhere on a store's or a townsperson's window, squares, gaps, prices, headings and
## buttons alike, stays in the window (Jeff, 11-05: "clicking on npc shops items clicks through the
## menu and moves position"; 765 amended fixed the squares, this scans the whole face). The
## probe is Main.world_clicks; a leak names the control under the press.
func _test_store_face_clicks() -> void:
	print("
== a press anywhere on a store's window stays in it (Jeff 11-05) ==")
	var barter: BarterPanel = _main.barter_panel
	if barter == null or _main._local_player() == null:
		print("  (no window or no player in this scene: its checks skipped)")
		return
	var leaks: Array[String] = []
	var scanned := 0
	for person: bool in [false, true]:
		if person:
			barter.open(_main._local_player(), "Hob")
			barter.set_person(_main._local_player(), true, true)
			barter.show_wares(_main._local_player(), "Hob", [
				{"id": "hob|wares|a", "kind": Offers.WARES, "accept": Offers.WARES, "title": "A knife", "words": "", "cost": 3, "what": {"item": "knife"}}], 7)
		else:
			barter.open(null, "Snagfin")
			barter.show_barter({"shop": "", "town": "Umbrage", "gold": 12,
				"goods": [{"uid": 101, "id": "sword", "price": 10}, {"uid": 102, "id": "bandaging_kit", "price": 1}],
				"buys": {"hide": {"gold": 20, "up_to": 1}}, "fenced": {},
				"pack": [{"slot": 0, "uid": 201, "id": "hide"}], "why": ""})
		for i in 3:
			await get_tree().process_frame
		var panels: Array[Control] = []
		if barter._box.is_visible_in_tree():
			panels.append(barter._box)
		if person and _main.pack_panel.is_visible_in_tree():
			panels.append(_main.pack_panel)  # Open beside the person window, "both stay": its face is scanned too.
		var rect: Rect2 = barter._box.get_global_rect()
		print("  %s window: rect %s, %d panels" % ["person" if person else "store", rect, panels.size()])
		if person:
			print("  (the pack's rect %s, visible %s; the window's min %s, its scroll min %s, the chat's %s)" % [_main.pack_panel.get_global_rect(),
				_main.pack_panel.visible, barter._box.get_combined_minimum_size(), barter._chat_scroll.get_combined_minimum_size(), barter._chat.get_combined_minimum_size()])
		# The face's nine by nine, and the points 4 units inside each edge and corner (a margin cannot hide between the columns).
		var points: Array[Vector2] = []
		for panel: Control in panels:
			var face := panel.get_global_rect()
			for ix in 9:
				for iy in 9:
					points.append(face.position + face.size * Vector2(0.06 + 0.88 * ix / 8.0, 0.06 + 0.88 * iy / 8.0))
			for fx: float in [0.0, 0.5, 1.0]:
				for fy: float in [0.0, 0.5, 1.0]:
					if fx != 0.5 or fy != 0.5:
						points.append(face.position + Vector2(4.0, 4.0) + (face.size - Vector2(8.0, 8.0)) * Vector2(fx, fy))
		for at: Vector2 in points:
			# The close mark is the window's own button: a press on it closes the window, as it should (the scan's first leaks
			# were the presses after it had closed the window), so it is left out of the scan.
			if barter._close != null and barter._close.is_visible_in_tree() and barter._close.get_global_rect().has_point(at):
				continue
			if person and _main.pack_panel._close != null and _main.pack_panel._close.is_visible_in_tree() and _main.pack_panel._close.get_global_rect().has_point(at):
				continue  # The pack's close mark likewise.
			if not panels.any(func(p: Control) -> bool: return p.get_global_rect().has_point(at)):
				continue
			scanned += 1
			var before: int = _main.world_clicks
			var motion := InputEventMouseMotion.new()
			motion.position = at
			motion.global_position = at
			get_viewport().push_input(motion, true)
			await get_tree().process_frame
			var under := get_viewport().gui_get_hovered_control()
			for pressed: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = pressed
				click.position = at
				click.global_position = at
				get_viewport().push_input(click, true)
				await get_tree().process_frame
			if _main.world_clicks > before:
				leaks.append("%s at %s under %s" % ["person" if person else "store", at, under.name if under != null else "nothing"])
				if leaks.size() == 1:
					print("  (first leak: every control with a rect holding the point, topmost last: %s; the canvas transform %s; the box %s, filter %d)" % [
						_controls_at(_main, at), barter._box.get_global_transform_with_canvas(), barter._box.get_global_rect(), barter._box.mouse_filter])
		barter.close()
		await get_tree().process_frame
	print("  %d presses on the window's face, %d reached the world" % [scanned, leaks.size()])
	for leak in leaks.slice(0, 12):
		print("    leak: " + leak)
	_check(scanned > 20 and leaks.is_empty(), "no press on a store's or a person's window, or the pack open beside it, reaches the world (%d scanned, %d leaked)" % [scanned, leaks.size()])
	# The gap between the docked window and the pack beside it is the one place a press reaches the world.
	barter.open(_main._local_player(), "Hob")
	barter.set_person(_main._local_player(), true, true)
	barter.show_wares(_main._local_player(), "Hob", [
		{"id": "hob|wares|a", "kind": Offers.WARES, "accept": Offers.WARES, "title": "A knife", "words": "", "cost": 3, "what": {"item": "knife"}}], 7)
	for i in 3:
		await get_tree().process_frame
	var box_rect: Rect2 = barter._box.get_global_rect()
	var pack_rect: Rect2 = _main.pack_panel.get_global_rect()
	if _main.pack_panel.is_visible_in_tree() and pack_rect.position.x > box_rect.end.x + 8.0:
		var gap_at := Vector2((box_rect.end.x + pack_rect.position.x) / 2.0, box_rect.end.y - 40.0)
		var gap_before: int = _main.world_clicks
		await _press_at(gap_at)
		_check(_main.world_clicks > gap_before, "a press in the gap between the docked window and the pack reaches the world (%s, between %s and %s)" % [gap_at, box_rect, pack_rect])
	else:
		print("  (no gap between the window and the pack in this scene (%s, %s): the gap unchecked)" % [box_rect, pack_rect])
	# The close mark closes the window, and the press that does it is the window's: it does not walk the player as the window goes.
	var cross_before: int = _main.world_clicks
	await _press_at(barter._close.get_global_rect().get_center())
	_check(not barter.is_open() and _main.world_clicks == cross_before, "a press on the close mark closes the window and does not reach the world")
	barter.close()


## A left press and release at [param at], the pointer first moved there, a frame between each.
func _press_at(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	get_viewport().push_input(motion, true)
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		get_viewport().push_input(click, true)
		await get_tree().process_frame


## Diagnostics: the visible controls under [param root] whose global rect holds [param at], "path[filter]" each.
func _controls_at(root: Node, at: Vector2) -> Array[String]:
	var found: Array[String] = []
	for child: Node in root.get_children():
		var control := child as Control
		if control != null and control.is_visible_in_tree() and control.get_global_rect().has_point(at):
			found.append("%s[%d]" % [control.get_path(), control.mouse_filter])
		found.append_array(_controls_at(child, at))
	return found

## The store's squares as built (Jeff's 11-10 store, the Lenovo stills of Store A: chips straddling each
## square's top edge, one loose over the pack, no dark box round the goods): once laid out, every price chip and
## count sits inside its own square, a thing with no picture shows its name at the caption's size, the goods
## half's scroll has the quiet look, and the load bar has its word and no ticks.
## A store with a bare shelf (TASK 104, ui-design's first-hour sheet): the docked window's dim words where the first
## square would be, "nothing for sale" when he buys, "nothing to trade" when he buys nothing, none while his rows are still asked
## for, none with goods.
## TASK 104 (voice's words, ui-design's sell104): the two buttons that assume knowledge name what they are and carry what the server gives.
func _test_ask_words() -> void:
	print("== the asks' words: the town's field, the farmer, the fund and the place read from what ==")
	var give := {"kind": "give", "accept": "give", "title": "Give toward the field", "what": {"gold": 10, "kind": "field", "fund": {"have": 4, "need": 17}}}
	_check(BarterPanel.ask_words(give) == "Give toward the town's field", "the field is the town's (%s)" % BarterPanel.ask_words(give))
	give["title"] = "Give toward barn"
	_check(BarterPanel.ask_words(give) == "Give toward the town's barn", "a word without the: the town's in front (%s)" % BarterPanel.ask_words(give))
	give["title"] = "Give the rest"
	_check(BarterPanel.ask_words(give) == "Give the rest", "Give the rest is left (%s)" % BarterPanel.ask_words(give))
	give["title"] = "Give toward the town's field"
	_check(BarterPanel.ask_words(give) == "Give toward the town's field", "already the town's: left")
	_check(BarterPanel.fund_of(give) == {"have": 4, "need": 17} and BarterPanel.fund_of({"what": {"gold": 10}}).is_empty()
		and BarterPanel.fund_of({"what": {"fund": {"have": 30, "need": 17}}}) == {"have": 17, "need": 17}, "the fund read, kept inside its need, none when absent")
	var word := {"kind": "plea", "accept": "carry", "title": "Carry word to Maud", "what": {"to": "maud", "name": "Maud", "place": "Umbrage", "trade": "farmer"}}
	_check(BarterPanel.ask_words(word) == "Carry word to Maud the farmer" and BarterPanel.place_of(word) == "Umbrage", "Maud the farmer, her place Umbrage (%s)" % BarterPanel.ask_words(word))
	word["what"] = {"to": "maud", "name": "Maud"}
	_check(BarterPanel.ask_words(word) == "Carry word to Maud" and BarterPanel.place_of(word).is_empty(), "no trade, no place: the name alone, as today")
	var quarrel := {"kind": "plea", "accept": "carry", "title": "Speak for Edda", "what": {"trade": "farmer"}}
	_check(BarterPanel.ask_words(quarrel) == "Speak for Edda", "another plea's words are left")


func _test_store_empty_shelf() -> void:
	print("
== a store's bare shelf says so (TASK 104) ==")
	var barter: BarterPanel = _main.barter_panel
	if barter == null:
		print("  (no window in this scene: its checks skipped)")
		return
	barter.open(null, "Snagfin")
	await get_tree().process_frame
	_check(barter._layout_store() and barter._store_view.empty_shown() == "", "his rows not told yet: no words (the squares come, as before)")
	barter.show_barter({"shop": "", "town": "Umbrage", "gold": 12, "goods": [], "buys": {"hide": {"gold": 20, "up_to": 1}}, "fenced": {},
		"pack": [{"slot": 0, "uid": 201, "id": "hide"}], "why": ""})
	await get_tree().process_frame
	_check(barter._store_view.empty_shown() == "nothing for sale", "a bare shelf of a keeper who buys: \"nothing for sale\" (%s)" % barter._store_view.empty_shown())
	barter.show_barter({"shop": "", "town": "Umbrage", "gold": 12, "goods": [], "buys": {}, "fenced": {}, "pack": [], "why": ""})
	await get_tree().process_frame
	_check(barter._store_view.empty_shown() == "nothing to trade", "a bare shelf of a keeper who buys nothing: \"nothing to trade\"")
	barter.show_barter({"shop": "", "town": "Umbrage", "gold": 12, "goods": [{"uid": 101, "id": "sword", "price": 10}], "buys": {}, "fenced": {}, "pack": [], "why": ""})
	await get_tree().process_frame
	_check(barter._store_view.empty_shown() == "", "with a good on the shelf: no words")
	barter.close()


func _test_store_chips() -> void:
	print("\n== the store's squares: chips inside their squares, no picture shows a readable name ==")
	var panel: BarterPanel = _main.barter_panel
	if panel == null:
		print("  (no window in this scene: its checks skipped)")
		return
	panel.open(null, "Snagfin")
	panel.show_barter({"shop": "", "town": "Umbrage", "gold": 12, "goods": [{"uid": 101, "id": "sword", "price": 10}, {"uid": 102, "id": "bandaging_kit", "price": 1},
			{"uid": 103, "id": "knife", "price": 0}], "buys": {"hide": {"gold": 6, "up_to": 3}}, "fenced": {}, "pack": [{"slot": 0, "uid": 201, "id": "hide"}], "why": ""})
	for i in 4:
		await get_tree().process_frame
	var view: StoreView = panel._store_view
	var outside: Array[String] = []
	var chips := 0
	for kind: String in ["good", "mine"]:
		for key: Variant in [101, 102, 103] if kind == "good" else [0]:
			var square := view.square_for(kind, key)
			if square == null:
				continue
			var rect := square.get_global_rect().grow(1.0)
			for node: Node in square.find_children("*", "UiPrice", true, false):
				chips += 1
				var chip := (node as Control).get_global_rect()
				if not (rect.has_point(chip.position) and rect.has_point(chip.end)):
					outside.append("%s %s chip %s in square %s" % [kind, key, chip, rect])
	_check(chips >= 3 and outside.is_empty(), "every price chip sits inside its own square (%d chips; outside: %s)" % [chips, outside])
	var named := view.square_for("good", 102)
	var label_size := -1
	if named != null:
		for node: Node in named.get_children():
			if node is Label and (node as Label).theme_type_variation == &"Caption":
				label_size = (node as Label).get_theme_font_size(&"font_size")
	_check(label_size < 0 or label_size >= UiTheme.size("caption"), "a thing with no picture shows its name at the caption's size, not a smaller one (%d)" % label_size)
	_check(view._goods_scroll.theme_type_variation == &"QuietScroll" and not view._load.ticks, "the goods half's scroll is the quiet one and the load bar has no ticks")
	_check(view._close != null and view._close.is_visible_in_tree(), "the close mark is at the head's right end")
	view._close.pressed.emit()
	_check(not panel.is_open(), "the close mark closes the window, as Esc does")
	panel.close()


## A temple's counter with nothing to bless (playtest, v0.1.265: an empty window titled "The shop" with "Goods" over nothing): the window takes
## the counter's title and one line in the goods head's place; a shop's own chest with no rows stays the shop's window.
func _test_temple_bare() -> void:
	print("\n== a temple's counter with no work: its title, one line, never a shop's look ==")
	var panel: BarterPanel = _main.barter_panel
	if panel == null:
		print("  (no window in this scene: its checks skipped)")
		return
	var kept_other: GridEntity = _main.pack_panel.other
	_main.pack_panel.other = null
	var temple := Chest.new()
	temple.temple = true
	temple.name = "Counter_temple_bare"
	_main.add_child(temple)
	var path := str(temple.get_path())
	panel.open(temple, "")
	panel.show_barter({"shop": "", "town": "Umbrage", "gold": 3, "goods": [], "buys": {}, "fenced": {}, "pack": [], "why": ""})
	panel.show_counter({"counter": path, "kind": "temple", "why": "", "waiting": [], "working": [], "jobs": []})
	for i in 3:
		await get_tree().process_frame
	var state: Dictionary = panel._store_state()
	_check(state["title"] == "The temple's counter" and state["goods_head"] == BarterPanel.TEMPLE_BARE_LINE,
		"a temple's counter with no rows: its title and its line, not the shop's (%s, %s)" % [state["title"], state["goods_head"]])
	_check(panel._store_view != null and panel._store_view.goods_head_shown() == BarterPanel.TEMPLE_BARE_LINE, "the line stands where the goods head stood")
	panel.close()
	var shop := Chest.new()
	shop.shop = true
	shop.name = "Counter_shop_bare"
	_main.add_child(shop)
	panel.open(shop, "")
	panel.show_barter({"shop": "", "town": "Umbrage", "gold": 3, "goods": [], "buys": {}, "fenced": {}, "pack": [], "why": ""})
	panel.show_counter({"counter": str(shop.get_path()), "kind": "shop", "why": "", "waiting": [], "working": [], "jobs": []})
	state = panel._store_state()
	_check(state["title"] == "The shop" and state["goods_head"] == "Goods", "a shop's own chest with no rows is still the shop's window (%s, %s)" % [state["title"], state["goods_head"]])
	panel.close()
	temple.queue_free()
	shop.queue_free()
	_main.pack_panel.other = kept_other


## A trade's float and the store window's foot (852; the coordinator): the server's "Bought ... for N gold"
## rides the "reward" route for every trade. The window that made it open: the float's chip stays and its
## words are left out of the log, as the foot says them once; the window shut: the float's words whole.
## A free thing reads as the server's float reads, never "for 0 gold".
func _test_trade_float() -> void:
	print("
== a trade's float against the store window's foot (852) ==")
	var gains: Gains = _main.gains
	var barter: BarterPanel = _main.barter_panel
	if gains == null or barter == null:
		print("  (no gains or window in this scene: its checks skipped)")
		return
	var bought := {"track": "item", "amount": 1, "of": "sword", "words": "Bought a sword for 10 gold", "trade": "bought"}
	gains.lines.clear()
	gains.floats.clear()
	gains.waiting.clear()
	barter.close()
	_main._on_message("reward", bought.duplicate())
	var shut: Dictionary = gains.lines.back() if not gains.lines.is_empty() else {}
	_check(not shut.is_empty() and shut["text"] == "+1 sword" and shut["words"] == "Bought a sword for 10 gold",
		"window shut: the float's chip and its words whole (%s)" % [shut])
	gains.lines.clear()
	gains.floats.clear()
	gains.waiting.clear()
	barter.open(null, "Snagfin")
	barter.show_barter({"shop": "", "town": "Umbrage", "gold": 12, "goods": [{"uid": 101, "id": "sword", "price": 10}],
		"buys": {}, "fenced": {}, "pack": [], "why": ""})
	var near_was := barter.near
	barter.near = true
	_main._on_message("reward", bought.duplicate())
	var shown: Dictionary = gains.lines.back() if not gains.lines.is_empty() else {}
	_check(not shown.is_empty() and shown["text"] == "+1 sword" and str(shown["words"]).is_empty() and not gains.floats.is_empty()
		and gains.float_text(gains.floats[0]) == "+1 sword",
		"window open: the chip stays, its words are left out (%s)" % [shown])
	# The foot says a free first rod as the server's float does (here set by the word that comes with the trade).
	barter._expect({"kind": "ware", "key": "rod", "cue": "bought", "free": true, "text": ""})
	_main._on_message("reward", {"track": "item", "amount": 1, "of": "fishing rod", "words": "Got a fishing rod, free", "trade": "bought"})
	barter._pending["at"] = 0
	barter._check_answer()
	_check(barter._foot_text == "Got a fishing rod, free" and not barter._foot_refused and not "0 gold" in barter._foot_text,
		"a free thing: the foot reads the server's words, never 'for 0 gold' (%s)" % [barter._foot_text])
	barter.near = near_was
	barter.close()
	await get_tree().process_frame


## The Encolpion Amulet wears at the neck (Jeff, 11-07: "encolpion amulet is not equipable"): a
## double-click on it in the pack, and a drag onto the neck square.
func _test_amulet_equips() -> void:
	print("
== the Encolpion Amulet goes on at the neck (Jeff 11-07) ==")
	var me: Player = _main._local_player()
	if me == null or not Net.is_authority():
		print("  (no player or not the host: its checks skipped)")
		return
	var had_slots := me.slots.duplicate()
	var had_uids := World.slot_uids(me)
	var empty: Array = []
	empty.resize(Items.CARRIED)
	empty.fill("")
	World.set_slots(me, empty)
	# The amulet a player really holds: minted bound to them, as Aldous gives it (714).
	var uid := World.mint_bound(World.TOTEM, World.holder_key(me), me, me.zone, me.tile)
	World.put_item(me, me, 0, uid)
	var why := World.try_equip(me, me, 0)
	_check(why == "" and me.slots[Items.NECK] == "encolpion_amulet" and me.slots[0] == "",
			"a double-click on the amulet in the pack puts it on at the neck (refused: \"%s\")" % why)
	why = World.try_equip(me, me, Items.NECK)
	_check(why == "" and me.slots[Items.NECK] == "" and me.slots[0] == "encolpion_amulet",
			"a double-click on the worn amulet takes it off, back into the pack (refused: \"%s\")" % why)
	var moved := World.try_transfer(me, me, 0, me, Items.NECK, 0)
	_check(me.slots[Items.NECK] == "encolpion_amulet",
			"dragged from the pack onto the neck square, it goes on (%s; neck holds \"%s\")" % [str(moved), me.slots[Items.NECK]])
	# The real press: a double-click on its square in the pack, through the viewport.
	World.try_equip(me, me, Items.NECK)
	var pack: PackPanel = _main.pack_panel
	var pack_was: bool = pack.shown
	pack.shown = true
	for i in 3:
		await get_tree().process_frame
	var square: Control = pack.box_in(true, 0)
	if square != null:
		var at := square.get_global_transform_with_canvas() * (square.size / 2.0)
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		get_viewport().push_input(motion, true)
		await get_tree().process_frame
		for pressed: bool in [true, false, true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.double_click = pressed and not square.get_meta("first", true)
			click.position = at
			click.global_position = at
			if pressed:
				square.set_meta("first", false)
			get_viewport().push_input(click, true)
			await get_tree().process_frame
		_check(me.slots[Items.NECK] == "encolpion_amulet",
				"a real double-click on the amulet's square in the pack puts it on (neck holds \"%s\")" % me.slots[Items.NECK])
	else:
		_check(false, "the amulet's square was found in the pack")
	pack.shown = pack_was
	World.try_equip(me, me, Items.NECK)
	# With the pack full ("pack space is a premium"): it still goes on, into the empty neck square.
	World.try_equip(me, me, Items.NECK)
	for slot: int in Items.pack_slots_of(me.slots):
		if slot != 0 and me.slots[slot].is_empty():
			World.put_item(me, me, slot, World.items.mint("hide", "built"))
	why = World.try_equip(me, me, 0)
	_check(why == "" and me.slots[Items.NECK] == "encolpion_amulet",
			"with every other pack square full, the bound amulet still goes on at the neck (refused: \"%s\")" % why)
	World.set_slots(me, had_slots, had_uids)


## A press in the body of a window (its centre, not a square) stays in the window: 845, from
## playtest's tour (6 of 7 windows let it through to the world, a walk). The probe is Main.world_clicks.
func _test_window_body_clicks() -> void:
	print("
== a click in a window's body stays in the window, never a walk (845) ==")
	var pack: PackPanel = _main.pack_panel
	if pack == null or _main._local_player() == null:
		print("  (no windows or no player in this scene: its checks skipped)")
		return
	var reached: Dictionary = {}
	var cases := [
		["pack", func() -> void: pack.shown = true, func() -> Control: return pack,
			func() -> void: pack.shown = false],
		["character sheet", func() -> void: pack.shown = true, func() -> Control: return pack.sheet,
			func() -> void: pack.shown = false],
		["card", func() -> void: _main.card_page.visible = true, func() -> Control: return _main.card_page,
			func() -> void: _main.card_page.visible = false],
		["town", func() -> void: _main.open_town(""), func() -> Control: return _main.town_panel,
			func() -> void: _main.town_panel.visible = false],
		["world map", func() -> void: _main.open_world_map(), func() -> Control: return _main.world_map_panel,
			func() -> void: _main.world_map_panel.close()],
		["options", func() -> void: _main.options_panel.visible = true, func() -> Control: return _main.options_panel,
			func() -> void: _main.options_panel.visible = false],
		["hints", func() -> void: _main.hint_panel.visible = true, func() -> Control: return _main.hint_panel,
			func() -> void: _main.hint_panel.visible = false],
	]
	for each: Array in cases:
		(each[1] as Callable).call()
		for i in 3:
			await get_tree().process_frame
		var control: Control = (each[2] as Callable).call()
		if control == null or not control.is_visible_in_tree() or control.size == Vector2.ZERO:
			reached[each[0]] = -1
		else:
			reached[each[0]] = await _click_through(control)
		(each[3] as Callable).call()
		await get_tree().process_frame
	print("  window body clicks that reached the world: %s (-1: not shown here)" % [reached])
	_check(reached.values().all(func(n: int) -> bool: return n <= 0),
		"a press in the middle of a window never reaches the world (%s)" % [reached])


## 846 (window rule 8): the first blow of a fight, given or taken, closes the reading windows;
## a blow taken while one is open closes it again; nothing is refused and the Dock stays.
func _test_fight_clears_readings() -> void:
	print("
== a fight clears the reading windows, and they may be opened again (846) ==")
	var me: Player = _main._local_player()
	if me == null or World.zone == null or _main.card_page == null or _main.town_panel == null:
		print("  (no player or windows in this scene: its checks skipped)")
		return
	var hp_was := me.hp
	var fight_until_was: float = _main._fight_until
	var pack: PackPanel = _main.pack_panel
	var pack_was: bool = pack.shown
	pack.shown = true
	me.hp = 10
	_main._fight_until = 0.0
	_main._fight_open = false
	_main._fight_hp = {}
	_main._in_fight()  # Primes the hit points seen.
	_main._fight_until = 0.0
	_main._fight_open = false
	_main.card_page.visible = true
	_main.town_panel.visible = true
	_check(_main.clear_readings() and not _main.card_page.visible and not _main.town_panel.visible and pack.shown,
		"clear_readings closes the card and the town page, not the pack")
	_check(not _main.clear_readings(), "and says nothing was open the second time")
	# The first blow taken: the open card closes.
	_main.card_page.visible = true
	me.hp -= 1
	_main._in_fight()
	_check(not _main.card_page.visible and pack.shown, "a blow taken: the card closes, the pack stays")
	# Opened again in the fight: it stays (nothing is refused) ...
	_main.card_page.visible = true
	_main._in_fight()
	_check(_main.card_page.visible, "opened mid-fight: it stays open till the next blow")
	# ... and the next blow taken closes it again.
	me.hp -= 1
	_main._in_fight()
	_check(not _main.card_page.visible, "the next blow taken closes it again")
	# A fight beginning with the window open (the edge).
	_main._fight_until = 0.0
	_main._fight_open = false
	_main.town_panel.visible = true
	me.hp -= 1
	_main._in_fight()
	_check(not _main.town_panel.visible, "the first blow of a new fight closes the town page")
	me.hp = hp_was
	_main._fight_until = fight_until_was
	_main._fight_open = false
	_main._fight_hp = {}
	_main.card_page.visible = false
	_main.town_panel.visible = false
	pack.shown = pack_was


func _test_character_sheet(pack: PackPanel) -> void:
	print("\n== the character sheet (787): the hands and armour beside the pack, the load drawn ==")
	var sheet := pack.sheet
	var player: Player = _main._local_player()
	if sheet == null or player == null:
		_check(sheet != null, "the pack makes its sheet")
		return
	pack.shown = true  # 787 amended (3): closed at join; these checks read it open (the later tests look at the pack).
	await get_tree().process_frame
	await get_tree().process_frame
	_check(sheet.is_inside_tree() and sheet.is_visible_in_tree() == pack.visible and pack.is_ancestor_of(sheet),
		"one window: the sheet is the pack's own left side, shown with it (%s, %s)" % [sheet.is_visible_in_tree(), pack.visible])
	_check(sheet.boxes.keys() == CharacterSheet.SLOT_PLACES.keys() and pack.box_in(true, Items.LEFT_HAND) == sheet.boxes[Items.LEFT_HAND]
			and pack.box_in(true, Items.CHARM) == sheet.boxes[Items.CHARM] and pack.box_in(true, Items.BAG) == sheet.boxes[Items.BAG],
		"the worn squares are the pack's own boxes, and 788's slots and the satchel's among them; the pack finds them as its own")
	# The approved window (no figure): the eleven worn squares in reading order, four to a line, head to feet:
	# Head, Neck, Shoulders, Body / Right hand, Left hand, Ring, Ring / Charm, Feet, Satchel; each the shared square.
	var order: Array[int] = [Items.HEAD, Items.NECK, Items.BACK, Items.ARMOUR, Items.RIGHT_HAND, Items.LEFT_HAND, Items.RING_1, Items.RING_2,
		Items.CHARM, Items.FEET]
	var bag_was: String = player.slots[Items.BAG]
	var at := func(slot: int) -> Rect2: return sheet.boxes[slot].get_global_rect()
	var in_order := sheet.boxes.keys() == order + [Items.BAG] and sheet.grid.columns == CharacterSheet.GEAR_COLUMNS
	var lines_ok := true
	for k in order.size() - 1:
		var here: Rect2 = at.call(order[k])
		var next: Rect2 = at.call(order[k + 1])
		lines_ok = lines_ok and (next.position.x > here.position.x if (k + 1) % CharacterSheet.GEAR_COLUMNS != 0 else next.position.y > here.position.y)
	var overlaps := 0
	var rects: Array = order.map(at)
	for a in rects.size():
		for b in range(a + 1, rects.size()):
			if (rects[a] as Rect2).intersects(rects[b]):
				overlaps += 1
	var same_size := rects.all(func(r: Rect2) -> bool: return r.size.is_equal_approx((rects[0] as Rect2).size))
	_check(in_order and lines_ok and overlaps == 0 and same_size and sheet.boxes[Items.RIGHT_HAND] is UiSlot,
		"eleven worn squares in reading order, four to a line, one size, none over another, each the shared UiSlot (%s %s %d %s)" % [in_order, lines_ok, overlaps, same_size])
	_check(sheet.boxes[Items.RIGHT_HAND].hand and sheet.boxes[Items.LEFT_HAND].hand and not sheet.boxes[Items.HEAD].hand,
		"the two hands keep a brass rim, no other worn square does")
	_check(sheet.boxes[Items.RIGHT_HAND].state == "hand" and sheet.boxes[Items.LEFT_HAND].state == "hand" and sheet.boxes[Items.HEAD].state == "rest"
			and not sheet.boxes[Items.RIGHT_HAND].has_theme_stylebox_override(&"panel"),
		"a held hand's square is UiSlot's hand state with no loose stylebox of ours (%s, %s)" % [sheet.boxes[Items.RIGHT_HAND].state, sheet.boxes[Items.HEAD].state])
	_check(PackPanel.EMPTY_PICTURES.size() == 11 and PackPanel.EMPTY_PICTURES.keys().all(func(slot: int) -> bool: return CharacterSheet.SLOT_PLACES.has(slot))
			and PackPanel.EMPTY_PICTURES.values().all(func(id: String) -> bool: return Items.exists(id)),
		"every worn square has an empty picture, each a real item (the approved mock's list)")
	# The satchel's square (the eleventh) shows only while one is worn: its package is off.
	player.slots[Items.BAG] = ""
	pack._refresh()
	var hidden_empty := not sheet.boxes[Items.BAG].visible
	player.slots[Items.BAG] = "food_sack"
	pack._refresh()
	var shown_worn: bool = sheet.boxes[Items.BAG].visible
	player.slots[Items.BAG] = bag_was
	pack._refresh()
	_check(hidden_empty and shown_worn, "the satchel's square is not drawn while none is worn, and is while one is (%s, %s)" % [hidden_empty, shown_worn])
	# The foot (the approved window): empty on success; a refused move says why in rust with the acted-on square's
	# rim, matched by the "Server" party line that answers within a short wait (the server sends no square).
	pack._refresh()
	pack.acted(true, -1)  # No move waits on an answer: a "Server" line from the join ("You find yourself in the wilds.") landed inside an earlier move's wait.
	_check(pack.foot_shown().is_empty() and not pack.foot_is_refused(), "the pack window's foot is empty until a refusal (%s, %s)" % [pack.foot_shown(), pack.foot_is_refused()])
	pack.acted(true, Items.HEAD)
	_main._on_message("party", {"from": "Server", "text": "A sword is not worn on the head."})
	var head_box := pack.box_in(true, Items.HEAD)
	_check(pack.foot_shown() == "A sword is not worn on the head." and pack.foot_is_refused() and head_box.state == "refused",
		"a refused move: the server's words in the foot, in rust, and the acted-on square's rust rim (%s, %s)" % [pack.foot_shown(), head_box.state])
	_main._on_message("party", {"from": "Server", "text": "You pick up 5 gold."})
	_check(pack.foot_shown() == "A sword is not worn on the head.", "a later Server line with no move waiting does not change the foot")
	pack.acted(true, Items.HEAD)
	_check(pack.foot_shown().is_empty(), "the next move clears the foot")
	pack._acted["at"] = Time.get_ticks_msec() - PackPanel.ACT_WAIT_MSEC - 10
	_main._on_message("party", {"from": "Server", "text": "No room in your pack for the cloak."})
	_check(pack.foot_shown().is_empty(), "a Server line after the wait is not that move's refusal")
	_check(sheet.boxes.values().all(func(b: PackPanel.SlotBox) -> bool: return b.get_children().filter(func(c: Node) -> bool: return c is Label and c.text.length() == 1).is_empty()),
		"no letters on the worn squares (point 2)")
	var right_was := player.slots[Items.RIGHT_HAND]
	var head_was := player.slots[Items.HEAD]
	player.slots[Items.RIGHT_HAND] = "sword"
	player.slots[Items.HEAD] = ""
	pack._refresh()
	_check(sheet.boxes[Items.HEAD].tooltip_text == "Head" and sheet.boxes[Items.BACK].tooltip_text == "Shoulders" and sheet.boxes[Items.ARMOUR].tooltip_text in ["Body", ""]
			and sheet.boxes[Items.RIGHT_HAND].tooltip_text == "",
		"an empty square's name on hover (voice's: Head, Shoulders, Body); a filled one shows its thing's tip instead (%s)" % sheet.boxes[Items.RIGHT_HAND].tooltip_text)
	player.slots[Items.RIGHT_HAND] = right_was
	player.slots[Items.HEAD] = head_was
	pack._refresh()
	if pack.visible:
		var a := pack.get_global_rect()
		var b := sheet.get_global_rect()
		var title := pack.pack_title_rect()
		_check(a.encloses(b) and b.end.x <= title.position.x and absf(sheet.title.get_global_rect().position.y - title.position.y) < 1.0,
			"the sheet left of the pack in its window, the two titles on one row (%s, %s)" % [b, title])
		var gold: Control = _main.shop_panel._gold_box if _main.shop_panel != null else null
		_check(gold == null or not gold.visible or (a.encloses(gold.get_global_rect()) and absf(gold.get_global_rect().get_center().y - title.get_center().y) < 1.0
				and absf(gold.get_global_rect().end.x - title.end.x) < 1.0),
			"the gold at the right end of the pack's title row, inside the pack (%s, %s)" % [gold.get_global_rect(), title])
		var screen := get_viewport().get_visible_rect()
		_check(screen.encloses(a), "the window on the screen (%s in %s)" % [a, screen])
		# ui-design's reserved rect for the bottom-right windows (the HUD's rects, 11-11): 2128, 1056, 1672 x 1064 in
		# the HUD's 3840 x 2160 units (the same at 1080 and 720: the canvas scales as one).
		# The test window is not the game's 1920 x 1080 (headless gives it another canvas), so the rect is read from the
		# screen's own bottom-right corner, as the window is anchored.
		var reserved := Rect2(Vector2(2128.0, 1056.0) + (screen.end - Vector2(3840.0, 2160.0)), Vector2(1672.0, 1064.0))
		_check(reserved.grow(1.0).encloses(a), "the pack window sits inside the reserved bottom-right rect (%s in %s, screen %s)" % [a, reserved, screen])
		_check(pack.beside(Vector2(100, 100), 20).x + 100 <= a.position.x, "a store window goes clear of it")
		# pack-1080: "Load" beside the weight meter, the close mark at the title row's right end, the gold left of it.
		_check(sheet.load_word.text == "Load" and sheet.load_word.get_global_rect().end.x <= sheet.load_bar.get_global_rect().position.x + 1.0
				and absf(sheet.load_word.get_global_rect().get_center().y - sheet.load_bar.get_global_rect().get_center().y) < 2.0,
			"the word Load left of the weight meter, on its row (%s, %s)" % [sheet.load_word.get_global_rect(), sheet.load_bar.get_global_rect()])
		var cross := pack._close.get_global_rect()
		_check(a.encloses(cross) and title.end.x <= cross.position.x + 1.0 and absf(cross.get_center().y - title.get_center().y) < 2.0,
			"the close mark at the pack title row's right end, the gold's end left of it (%s, %s)" % [cross, title])
		_check(sheet.title.theme_type_variation == &"Title" and pack._player_title.theme_type_variation == &"Title",
			"Gear and Pack are headed in the theme's Title face, as the store's keeper name is (ui-design's stills, pack3)")
		pack._close.pressed.emit()
		_check(not pack.shown, "the close mark closes the pack, as Esc does")
		pack.shown = true
		pack._refresh()
	# The two modes: read-only takes no drag from or onto a square.
	var data := {"slots_of": player, "slot": Items.PACK_SLOTS[0], "count": 0}
	var right: PackPanel.SlotBox = sheet.boxes[Items.RIGHT_HAND]
	var editable := right._can_drop_data(Vector2.ZERO, data)
	sheet.read_only = true
	var locked := not right._can_drop_data(Vector2.ZERO, data) and right.drag_payload() == null and right.read_only
	sheet.read_only = false
	_check(editable and locked and not right.read_only, "editable takes a drop; read-only takes none and gives no drag")
	var arms_was := player.load_arms
	var body_was := player.load_body
	player.load_arms = 5.6
	player.load_body = 16.0
	pack._refresh()
	var shown := sheet.load_shown()
	var mass := World.load_capacity(player)
	_check(is_equal_approx(float(shown[0]), 21.6 / mass) and str(shown[1]).begins_with("carrying 21.6 of ") and "
arms 5.6 kg" in str(shown[1])
			and "
body 16 kg" in str(shown[1]),
		"one bar (point 4): the whole against the mass; the whole's, the arms' and the body's lines on hover (%s)" % [shown])
	_check(CharacterSheet.band_color(0.1) == UiTheme.color("brass") and CharacterSheet.band_color(World.load_heavy) == UiTheme.color("rust")
			and CharacterSheet.band_color(0.9) == UiTheme.color("alarm"), "brass, then rust heavy, red overloaded")
	player.load_arms = arms_was
	player.load_body = body_was
	pack._refresh()


func _test_town_window() -> void:
	print("\n== the town window (768): Stores from economy's town_sheet, Donate at the store, the Ledger tab ==")
	var sheet: TownSheet = _main.town_panel
	if sheet == null:
		print("  (no town window in this scene: its checks skipped)")
		return
	var zone: String = _main.zone_name_here()
	var id := "%s/oakford" % zone
	var states_was: Dictionary = _main.town_states.duplicate()
	_main.town_states[id] = {"forge": {"state": "standing"}}
	_main.open_town(id)
	var fake := {"town": id, "name": "Oakford", "at": true, "gold": 50,
		"stock": [{"id": "wood_bundle", "have": 4, "enough": 20, "short": 0.8}, {"id": "herbs", "have": 9, "enough": 10, "short": 0.1},
			{"id": "wool", "have": 0, "enough": 6, "short": 1.0}],
		"pays": {"herbs": {"gold": 2, "up_to": 1}, "wood_bundle": {"gold": 3, "up_to": 5}},
		"build": {"kind": "smithy", "wants": 120, "fund": 45},
		"regard": {"score": 0.6, "word": "Trusted", "last": 1, "why": []},
		"state": [{"kind": "threatened", "by": "wolves"}, {"kind": "building", "building": "smithy", "wants": 120},
			{"kind": "seeking", "trade": "carpenter"}],
		"asks": [{"kind": "balance", "fold": "east", "open": true}, {"kind": "healer", "wants": ["herbs", "bandage"], "until": -1, "open": false}],
		"recent": [{"kind": "donated", "id": "wood_bundle", "amount": 6}],
		"pack": [{"slot": 3, "uid": 901, "id": "herbs", "uids": [901, 902], "count": 2}, {"slot": 4, "uid": 903, "id": "wood_bundle"},
			{"slot": 5, "uid": 904, "id": "sword"}]}
	_main._on_message("town_sheet", fake)
	var boxes := sheet.boxes_shown()
	_check(sheet.visible and sheet.tab_shown() == "Stores" and boxes.size() == 8
			and boxes[0].begins_with("stock wood_bundle ") and boxes[0].ends_with("time 4/20 rose") and boxes[2] == "stock wool Wool time 0/6",
		"Stores first: the stock as squares, have/enough in a chip, the player's own donation risen (%s)" % [boxes])
	_check(boxes.slice(3) == ["state 0 Wolves in the lanes", "state 1 Smithy going up", "state 2 Carpenter wanted", "ask 0 Wolves at the fold", "ask 1 Herbs wanted"]
			and TownSheet.status_picture("state", {"kind": "seeking", "trade": "carpenter"}) == "nails"
			and TownSheet.status_picture("ask", {"kind": "healer", "wants": ["bandage", "herbs"]}) == "herbs",
		"the status column in voice's words: the state, then the zone's asks (%s)" % [boxes.slice(3)])
	_check(sheet.regard_shown() == "Trusted rise" and sheet.fund_shown() == "Smithy going up: 45 of 120",
		"the regard's word and its last move (economy's direction); the building's fund (%s; %s)" % [sheet.regard_shown(), sheet.fund_shown()])
	_check(sheet.button_shown() == "Donate" and sheet.holds_pack() and _main.pack_panel.held_open and _main.pack_panel.prices.get(3) == 2 and _main.pack_panel.prices.get(5) == 0,
		"at the store: Donate shown, the pack held open with what the town pays on each thing")
	var hook: Callable = _main.pack_panel.select_hook
	hook.call(true, 3, false)
	_check(sheet.give.keys() == [901] and sheet.button_shown() == "Donate (1 item)" and sheet.total_shown() == "Total gold 2",
		"a stack of herbs picked, as far as the town takes (1): Donate (1 item), its Total (%s, %s)" % [sheet.button_shown(), sheet.total_shown()])
	hook.call(true, 3, false)
	hook.call(true, 5, false)
	_check(sheet.give.is_empty() and sheet.hover_shown() == TownSheet.NO_USE_WORDS, "picked again: let go; a thing the town takes none of says so")
	sheet.click_box("fund", "fund")
	sheet.click_box("fund", "fund")
	_check(sheet.gift == 20 and sheet.button_shown() == "Donate (20 gold)" and sheet.fund_shown() == "Smithy going up: 65 of 120",
		"the coin square, clicked twice: 20 gold toward the smithy (%s)" % sheet.fund_shown())
	sheet.click_box("fund", "fund", true)
	hook.call(true, 4, false)
	_check(sheet.gift == 0 and sheet.give.keys() == [903], "a right click takes 10 back; picking a thing lets the gold go")
	var asked := {}
	var catch := func(town: String, give: Array, gold: int) -> void: asked["it"] = [town, give, gold]
	sheet.donate_asked.connect(catch)
	sheet._confirm()
	sheet.donate_asked.disconnect(catch)
	_check(asked.get("it", []) == [id, [903], 0] and sheet.give.is_empty(), "Donate asks for the contribution: the town, the uids, the gold (%s)" % [asked.get("it", [])])
	sheet.show_tab(1)
	_check(sheet.tab_shown() == "Ledger" and sheet.button_shown() == "" and not sheet.holds_pack() and sheet.lines_shown()[0] == "Oakford",
		"the Ledger tab: 624's lines, no Donate, the pack let go (%s)" % [sheet.lines_shown()])
	sheet.show_tab(0)
	sheet.click_box("fund", "fund")
	fake["at"] = false
	_main._on_message("town_sheet", fake)
	_check(sheet.button_shown() == "" and not sheet.holds_pack() and not hook.call(true, 4, false) and sheet.give.is_empty(),
		"away from the store: read only, no Donate, the pack's clicks the store's again")
	_check(sheet.gift == 0 and sheet.give.is_empty(), "away from it, nothing stays picked")
	sheet.click_box("fund", "fund")
	_check(sheet.gift == 0, "nor gold toward the building")
	_main._on_message("town_sheet", {"town": id, "why": "Bring it to the store."})
	_check(sheet.boxes_shown().size() == 8 and sheet._asking.visible and sheet._asking.text == "Bring it to the store." and sheet.button_shown() == "",
		"a Donate refused away: the last sheet kept, its why a line on it (%s)" % sheet._asking.text)
	var unknown := fake.duplicate()
	unknown["regard"] = {"score": 0.0, "word": "", "last": 0, "why": []}
	_main._on_message("town_sheet", unknown)
	_check(sheet.regard_shown().begins_with("stranger") and not sheet._asking.visible,
		"a town that hasn't heard of you: stranger; a fresh sheet drops the why (%s)" % sheet.regard_shown())
	_main.toggle_town()
	_check(not sheet.visible and not _main.pack_panel.held_open, "closed: the pack let go")
	_check(ItemIcons.is_slot("item.wool") and not ItemIcons.is_slot("herbs") and not ItemIcons.is_slot("item.herbs") == Items.exists("item.herbs")
			and ArtKit.has("item.wool") and ArtKit.has("item.fish") and ArtKit.has("item.sheep"),
		"stock with no items row drawn by its art slot (art-kit's wool, fish, sheep)")
	_main.town_states = states_was
	_main.town_sheets.erase(id)
	_main._town_sheet_asked.clear()


## 599 amended, ui's side: a cache's find in its own window; Take all asks
## for it and closes; Esc, or the chest gone or left, closes and leaves it.
func _test_find_window() -> void:
	var panel: FindPanel = _main.find_panel
	var me: Player = _main._local_player()
	if panel == null or me == null:
		print("  (no find window or no player in this scene: skipped)")
		return
	var find := {"chest": str(me.get_path()), "place": "the old farmstead", "title": "Old farmstead",
		"rows": [{"id": "wood_bundle", "count": 2}, {"id": "herbs", "count": 1}], "gold": 12}
	_main._on_message("find", find)
	var rows := panel.rows_shown()
	_check(panel.visible and panel.title_shown() == "Old farmstead" and rows.size() == 2
		and rows[0] == "2 " + Gains.counted(Items.name_of("wood_bundle"), 2) and rows[1] == Items.name_of("herbs")
		and panel.gold_shown() == "12 gold", "a find: its place the title, a row a thing counted, the gold (%s, %s)" % [rows, panel.gold_shown()])
	_main._update_find()
	_check(panel.visible, "beside the chest: it stays open")
	# One loot window: a click on a row takes that thing, the gold's the gold;
	# the server sends what is left, and nothing left closes it.
	var row := panel._rows.get_child(0) as Control
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	row.gui_input.emit(press)
	var asked_row: Dictionary = _main.find_asked.duplicate()
	panel._gold.gui_input.emit(press)
	var asked_gold: Dictionary = _main.find_asked.duplicate()
	press.double_click = true
	_main.find_asked = {}
	row.gui_input.emit(press)
	_check(asked_row == {"target": find["chest"], "id": "wood_bundle"} and asked_gold.get("id") == "gold" and _main.find_asked.is_empty() and panel.visible,
		"a click on a row asks for that thing, on the gold for the gold; a double click's second press asks nothing more (%s, %s)" % [asked_row, asked_gold])
	_main._on_message("find", find.merged({"rows": [{"id": "herbs", "count": 1}], "gold": 0}, true))
	_check(panel.visible and panel.rows_shown() == [Items.name_of("herbs")] and panel.gold_shown() == "",
		"what is left, sent again: the rows left, no gold (%s)" % [panel.rows_shown()])
	# A click on a row already gone (another player took it): the click still
	# asks, nothing is shown of it, and the "find" the server re-sends redraws.
	var stale: Control = null
	for child: Node in panel._rows.get_children():
		if not child.is_queued_for_deletion():
			stale = child as Control
			break
	var stale_press := InputEventMouseButton.new()
	stale_press.button_index = MOUSE_BUTTON_LEFT
	stale_press.pressed = true
	_main.find_asked = {}
	stale.gui_input.emit(stale_press)
	var asked_stale: Dictionary = _main.find_asked.duplicate()
	_main._on_message("find", find.merged({"rows": [{"id": "wood_bundle", "count": 1}], "gold": 0}, true))
	_check(asked_stale.get("id") == "herbs" and panel.visible
		and panel.rows_shown() == [Items.name_of("wood_bundle")],
		"a click on a row already gone asks, shows no error, and the find sent again redraws (%s, %s)" % [asked_stale, panel.rows_shown()])
	_main._on_message("find", find.merged({"rows": [], "gold": 0}, true))
	_check(not panel.visible and _main.find_data.is_empty(), "nothing left: closed, no find kept")
	_main._on_message("find", find)
	panel.take_asked.emit()
	_check(not panel.visible and _main.find_data.is_empty(), "Take all: asked for and closed")
	_main._on_message("find", find)
	_main.escape()
	_check(not panel.visible and not _main.find_data.is_empty(), "Esc: closed, the find left in the chest")
	_main._on_message("find", find.merged({"chest": "/root/nothing_here"}, true))
	_main._update_find()
	_check(not panel.visible, "the chest gone or left: closed")
	_main.find_data = {}


func _test_gains() -> void:
	print("\n== gains (804): the \"reward\" message's float, banner, log and cue; only gains; the server's path ==")
	var gains: Gains = _main.gains
	if gains == null:
		_check(false, "Main has its Gains")
		return
	var shown_was: String = gains.shown
	var cue_was: Callable = gains.has_cue
	var fight_was: Callable = gains.fighting
	var clear := func() -> void:
		gains.lines.clear()
		gains.floats.clear()
		gains.waiting.clear()
		gains.banners.clear()
		gains._banner = {}
		gains.cues.clear()
		gains._last_cue = -100.0
	gains.has_cue = func(_slot: String) -> bool: return true
	gains.fighting = func() -> bool: return false
	gains.shown = "all"
	clear.call()
	_check(Gains.text_of("regard", 1, "Umbrage") == "Umbrage (Regard +1)" and Gains.text_of("bond", 0.5, "Wren") == "Wren (Bond +0.5)"
		and Gains.text_of("gold", 12, "") == "+12 gold" and Gains.text_of("item", 2, "hide") == "+2 hides"
		and Gains.text_of("item", 2, "wood bundle") == "+2 wood bundles" and Gains.text_of("item", 20, "food") == "+20 food"
		and Gains.text_of("item", 1, "perch") == "+1 perch" and Gains.text_of("item", 2, "bundle of wood") == "+2 bundles of wood"
		and Gains.text_of("item", 2, "bone dice") == "+2 bone dice" and Gains.text_of("item", 3, "amber beads") == "+3 amber beads"
		and Gains.text_of("deed", 1, "") == "Deeds +1" and Gains.text_of("someday", 1, "Umbrage") == "Umbrage (+1)"
		and Gains.text_of("deed", 1, "a fight won") == "Fight Won (Deeds +1)" and Gains.text_of("deed", 1, "against many") == "Against many (Deeds +1)"
		and Gains.text_of("explore", 1, "a hill cat") == "Hill cat (Wayfaring +1)" and Gains.text_of("explore", 1, "Old Tower") == "Old Tower (Wayfaring +1)"
		and Gains.text_of("practice", 1, "swordplay") == "Swordplay (Practice +1)",
		"Jeff's form: the thing (no article, a capital first), the track and amount in brackets; gold and things by name, counted (a mass not); an unknown track has no word")
	_main._on_message("reward", {"track": "regard", "amount": 1, "of": "Umbrage", "words": "gave ore the town was short of"})
	_main._on_message("reward", {"track": "regard", "amount": 1, "of": "Umbrage"})
	_check(gains.lines.size() == 1 and gains.lines[0]["text"] == "Umbrage (Regard +2)" and gains.floats.size() == 1
		and gains.float_text(gains.floats[0]) == "Umbrage (Regard +2)" and gains.lines[0]["words"] == "gave ore the town was short of",
		"two gains within a second are one float and one log line, rolled up (%s)" % [gains.lines.map(func(l: Dictionary) -> String: return l["text"])])
	_check(gains.cues.size() == 1 and gains.cues[0][0] == "ui.reward_regard", "one cue for the burst, regard's own (%s)" % [gains.cues])
	_check(not gains.add({"track": "regard", "amount": 0, "of": "Umbrage"}) and not gains.add({"track": "regard", "amount": -2, "of": "Umbrage"})
		and not gains.add({"amount": 3}) and gains.lines.size() == 1, "nothing for a loss, a nought or no track")
	for i in 5:
		gains.add({"track": "item", "amount": 1, "of": "thing %d" % i})
	_check(gains.floats.size() == Gains.FLOATS_AT_ONCE and gains.waiting.size() == 6 - Gains.FLOATS_AT_ONCE,
		"at most %d floats at once, the rest wait their turn (%d, %d)" % [Gains.FLOATS_AT_ONCE, gains.floats.size(), gains.waiting.size()])
	clear.call()
	gains.add({"track": "regard", "amount": 1, "of": "Umbrage", "step": "trusted", "banner": "Umbrage trusts you"})
	gains._process(0.0)
	_check(gains.banner_shown() == "Umbrage trusts you (Regard +1)" and gains.cues.back()[0] == Gains.STEP_CUE, "a step: its banner, the gain in brackets, and the step cue")
	# Jeff: "banners fade too fast": BANNER_SECONDS up, the next waiting its whole turn.
	gains.add({"track": "deed", "amount": 1, "big": true, "banner": "The bear, brought down", "of": ""})
	gains._banner["born"] = gains._now() - 4.0
	gains._process(0.0)
	var kept_up := gains.banner_shown()
	gains._banner["born"] = gains._now() - Gains.BANNER_SECONDS
	gains._process(0.0)
	_check(is_equal_approx(Gains.BANNER_SECONDS, 5.0) and kept_up == "Umbrage trusts you (Regard +1)"
		and gains.banner_shown() == "The bear, brought down (Deeds +1)",
		"a banner stays 5 s, the next after it, its own words whole (%s, %s)" % [kept_up, gains.banner_shown()])
	clear.call()
	gains.add({"track": "gold", "amount": 12})
	_check(gains.cues.back()[0] == "ui.reward_coin", "gold: the coin")
	clear.call()
	gains.add({"track": "deed", "amount": 1, "of": "Wren", "big": true, "banner": "Wren is content"})
	_check(gains.cues.back()[0] == Gains.WANT_CUE and gains.banners.size() == 1, "a big deed: the want cue and a banner")
	clear.call()
	_check(Main.mid_line("The Ossuary") == "the Ossuary" and Main.mid_line("The Tavern, upstairs") == "the Tavern, upstairs"
		and Main.mid_line("Umbrage") == "Umbrage" and Main.mid_line("Theodric's hall") == "Theodric's hall",
		"a place mid-sentence: a small \"the\", the rest as it is (voice's)")
	# Playtest's reward tour, an ore hand-in at Umbrage's store: the things by their own count,
	# the gold paid in full "+40 gold" (826: no town owes a player).
	gains.add({"track": "item", "amount": 10, "of": "Umbrage", "counted": "10 ore", "words": "The depot takes 10 ore"})
	gains.add({"track": "gold", "amount": 40, "of": "Umbrage"})
	var texts: Array = gains.floats.map(func(live: Dictionary) -> String: return gains.float_text(live))
	_check(texts == ["+10 ore", "+40 gold"],
		"a hand-in: \"+10 ore\", not the town; gold paid in full, \"+40 gold\" (826) (%s)" % [texts])
	clear.call()
	gains._need_frame = -1
	gains._other_frame = -1
	# A rest meets three of her needs in one frame (sound's ask): one need cue, at the frame's end.
	for track: String in ["leisure", "safety", "company"]:
		gains.add({"track": track, "amount": 1, "of": "Wren"})
	_check(gains.cues.is_empty(), "her needs met: no cue until the frame is over")
	await get_tree().process_frame
	await get_tree().process_frame
	var slots: Array = gains.cues.map(func(c: Array) -> String: return c[0])
	_check(slots == [Gains.NEED_CUE] and Gains.text_of("safety", 1, "Wren") == "Wren (Shelter +1)" and Gains.text_of("adventure", 1, "Wren") == "Wren (Venture +1)",
		"three needs in one frame: one need cue; the needs' words (%s)" % [slots])
	clear.call()
	# A deed's float and banner run to their end (Jeff on v0.1.208: deed texts left
	# faint on the screen till a zone change): once both are over nothing is drawn.
	gains.fighting = Callable()
	gains.shown = "all"
	gains.add({"track": "deed", "amount": 1, "of": "a fight won", "big": true, "banner": "A test deed", "at": Vector2i(10, 10)})
	await get_tree().process_frame
	await get_tree().process_frame
	var drawn_live := gains.drawn
	var banner_live := gains.banner_shown()
	for live: Dictionary in gains.floats:
		live["born"] = float(live["born"]) - Gains.FLOAT_SECONDS - 1.0
	if not gains._banner.is_empty():
		gains._banner["born"] = float(gains._banner["born"]) - Gains.BANNER_SECONDS - 1.0
	for i in 3:
		await get_tree().process_frame
	_check(drawn_live >= 1 and not banner_live.is_empty() and gains.floats.is_empty() and gains.banner_shown().is_empty() and gains.drawn == 0,
		"a deed's float and banner run to their end, then nothing is left drawn (%d drawn live, %s; %d after)" % [drawn_live, banner_live, gains.drawn])
	gains.fighting = fight_was
	clear.call()
	# Her bond in the same frame: the bond's gain alone (sound: the bigger news; two takes clash).
	gains.add({"track": "leisure", "amount": 1, "of": "Wren"})
	gains.add({"track": "bond", "amount": 1, "of": "Wren"})
	await get_tree().process_frame
	await get_tree().process_frame
	slots = gains.cues.map(func(c: Array) -> String: return c[0])
	_check(slots == ["ui.reward_bond"], "a need and her bond in one frame: the bond's cue alone (%s)" % [slots])
	# TASK 104 (voice's joined float): her needs gained in one burst are one float, each in its own colour, in the order gained; the bond is its own.
	clear.call()
	gains.add({"track": "wonder", "amount": 1, "of": "Rhea"})
	gains.add({"track": "adventure", "amount": 1, "of": "Rhea"})
	gains.add({"track": "wonder", "amount": 1, "of": "Rhea"})
	gains.add({"track": "company", "amount": 1, "of": "Maud"})
	var joined: Array = gains.floats.filter(func(live: Dictionary) -> bool: return live.has("parts"))
	_check(joined.size() == 2 and gains.float_text(joined[0]) == "Rhea (Wonder +2, Venture +1)" and gains.float_text(joined[1]) == "Maud (Company +1)",
		"two needs in one burst over Rhea: one float in the order gained, Wonder rolled up; Maud's own (%s)" % [joined.map(func(live: Dictionary) -> String: return gains.float_text(live))])
	var pieces: Array = gains.float_pieces(joined[0])
	_check(pieces.size() == 5 and pieces[1][1] == Gains.color_of("wonder") and pieces[3][1] == Gains.color_of("adventure") and pieces[0][0] == "Rhea (",
		"each need in its own colour, the frame in the first's (%s)" % [pieces.map(func(p: Array) -> String: return str(p[0]))])
	clear.call()
	gains.add({"track": "bond", "amount": 1, "of": "Rhea"})
	_check(gains.float_text(gains.floats[0]) == "Rhea (Bond +1)", "her bond reads Bond (%s)" % gains.float_text(gains.floats[0]))
	# TASK 104 (the coordinator's limits): her first need float names her card's key once; never to one who has opened it; a second float, none;
	# Wayfaring's first names the world map; it waits for a free top line and is dropped after half a minute.
	var main: Main = _main
	var me_hint: Player = main._local_player()
	main._gain_hint_seen.clear()
	main._gain_opened.clear()
	main._gain_hint_wait.clear()
	if main._talk_hint != null:
		main._talk_hint.visible = false
	main._gain_hint_wanted("wonder")
	main._gain_hint_wanted("adventure")
	_check(main._gain_hint_wait.size() == 1 and main._gain_hint_wait[0]["words"] == "%s  your companion's card" % Keys.name_of("card"),
		"her first need float queues her card's key once, a second float none (%s)" % [main._gain_hint_wait])
	main._gain_hint_tick(me_hint)
	_check(main._talk_hint != null and main._talk_hint.visible and main._talk_hint.text == "%s  your companion's card" % Keys.name_of("card") and main._gain_hint_wait.is_empty(),
		"the line shows at the top once the line is free")
	main._gain_hint_wanted("explore")
	main._gain_hint_tick(me_hint)
	_check(main._gain_hint_wait.size() == 1 and main._talk_hint.text.ends_with("your companion's card"), "the top line still up: Wayfaring's waits")
	main._talk_hint.visible = false
	main._gain_hint_wait[0]["since"] = float(main._gain_hint_wait[0]["since"]) - Main.GAIN_HINT_PATIENCE - 1.0
	main._gain_hint_tick(me_hint)
	_check(main._gain_hint_wait.is_empty() and not main._talk_hint.visible, "waiting more than half a minute: dropped, nothing shown")
	main._gain_hint_seen.clear()
	main._gain_opened["card"] = true
	main._gain_hint_wanted("wonder")
	_check(main._gain_hint_wait.is_empty(), "a player who has opened the card is told nothing")
	main._gain_hint_seen.clear()
	main._gain_opened.clear()
	main._gain_hint_wanted("explore")
	main._gain_opened["map"] = true
	main._gain_hint_tick(me_hint)
	_check(main._gain_hint_wait.is_empty() and not main._talk_hint.visible, "the map opened while it waited: dropped")
	main._gain_hint_seen.clear()
	main._gain_opened.clear()
	# 804 amended (17): each track its own cue; sound's slot exists and plays (its own takes, else a fallback).
	for track: String in ["deed", "regard", "bond", "practice", "item"]:
		clear.call()
		gains.add({"track": track, "amount": 1, "of": "x"})
		slots = gains.cues.map(func(c: Array) -> String: return c[0])
		_check(slots == [str(Gains.TRACKS[track]["cue"])] and slots[0] == "ui.reward_" + track, "%s sounds its own cue (%s)" % [track, slots])
	clear.call()
	gains.add({"track": "explore", "amount": 1, "of": "a hill cat", "words": "spotted a hill cat"})
	slots = gains.cues.map(func(c: Array) -> String: return c[0])
	_check(slots == [Gains.SPOTTED_CUE], "a hill cat spotted (no place, no bar): the spotted cue (%s)" % [slots])
	clear.call()
	gains.add({"track": "explore", "amount": 1, "of": "Old Tower", "bar": {"have": 1, "need": 5}})
	gains.add({"track": "explore", "amount": 1, "of": "Hollowfell", "big": true, "banner": "Hollowfell"})
	slots = gains.cues.map(func(c: Array) -> String: return c[0])
	_check(slots == ["ui.reward_found"], "a place found or explored keeps the found cue (%s)" % [slots])
	var unplayed: Array[String] = []
	var cue_slots: Array[String] = [Gains.SPOTTED_CUE]
	for each: String in Gains.TRACKS:
		cue_slots.append(str(Gains.TRACKS[each]["cue"]))
	for each: String in cue_slots:
		if not SoundKit.has(each) or SoundKit.played_from(each, false).is_empty():
			unplayed.append(each)
	_check(unplayed.is_empty(), "every track's cue, and spotted, is a slot sound has and something plays (%s)" % [unplayed])
	clear.call()
	gains.has_cue = func(slot: String) -> bool: return slot == Gains.FALLBACK_CUE
	gains.add({"track": "catch", "amount": 1})
	gains.has_cue = func(_slot: String) -> bool: return false
	gains._last_cue = -100.0
	gains.add({"track": "explore", "amount": 1, "of": "Hollowfell"})
	_check(gains.cues.size() == 1 and gains.cues[0][0] == Gains.FALLBACK_CUE, "a cue sound has no takes for falls back to the gain's, else none (%s)" % [gains.cues])
	gains.has_cue = func(_slot: String) -> bool: return true
	clear.call()
	if _main.arrival_card != null:
		var name_was: String = _main.arrival_card.zone_name
		_main.arrival_card.zone_name = "Hollowfell"
		gains.add({"track": "explore", "amount": 1, "of": "Hollowfell", "big": true, "banner": "Hollowfell"})
		_check(gains.banners.is_empty() and gains.floats.size() == 1, "a zone's name the arrival card shows is no second banner; the float stays")
		_main.arrival_card.zone_name = name_was
	# TASK 85: while the arrival card shows, the floats, the banner and their cues are held; all come out together after it.
	var card_was: Callable = gains.card_up
	var card_on := [false]
	gains.card_up = func() -> bool: return card_on[0]
	clear.call()
	gains._held_cues.clear()
	gains._hold_from = -1.0
	# A float up before the card shows, 0.5 s into its life when the hold begins; the hold then lasts 2 s by the wall clock
	# inside a few long frames (the engine cuts a long frame's delta short, so frames' deltas are never summed).
	gains.add({"track": "item", "amount": 1, "of": "hide", "at": Vector2i(10, 10)})
	card_on[0] = true
	gains._process(0.016)
	gains._hold_from = gains._now() - 2.0
	gains.floats[0]["born"] = gains._hold_from - 0.5
	gains.add({"track": "explore", "amount": 1, "of": "The Last Light Mughouse", "big": true, "banner": "The Last Light Mughouse", "at": Vector2i(10, 10)})
	gains.add({"track": "regard", "amount": 1, "of": "Umbrage", "at": Vector2i(10, 10)})
	_check(gains.cues.size() == 1 and gains._held_cues.size() == 2 and gains.banners.size() == 1 and gains.floats.size() == 2,
		"the card showing: the gains' cues wait (%d held, %d played, the item's own was before it), the banner is queued (%d banners, floats %s)" % [gains._held_cues.size(), gains.cues.size(), gains.banners.size(), gains.floats.map(func(f: Dictionary) -> String: return gains.float_text(f))])
	gains._process(0.9)
	gains._process(0.016)
	_check(gains.banner_shown().is_empty() and gains.banners.size() == 1 and gains._hold_from >= 0.0,
		"the card showing: the banner is not taken up")
	card_on[0] = false
	gains._last_cue = -100.0  # The item's cue was asked a moment ago; the clock is the test's.
	gains._process(0.0)
	var ages: Array = gains.floats.map(func(f: Dictionary) -> float: return gains._now() - float(f["born"]))
	_check(gains.banner_shown() == "The Last Light Mughouse (Wayfaring +1)" and gains._held_cues.is_empty() and gains.cues.size() == 2
		and gains.cues[1][0] == "ui.reward_found" and gains.floats.size() == 2 and gains._hold_from < 0.0,
		"the card gone: the banner, the floats and the cue (the first asked, one in a burst) come out together (%s)" % [gains.cues])
	_check(absf(float(ages[0]) - 0.5) < 0.05 and float(ages[1]) < 0.05 and gains._now() - float(gains._banner["born"]) < 0.05,
		"a float up before the hold is released at the age it was held at (0.5 s), the one made in it at age 0, the banner at 0, after a 2 s hold (%s)" % [ages])
	# A stack keeps its places at the floor: three floats over one cell, row 0 lowest, never on one line.
	var stack_font := UiTheme.font("serif_bold")
	var floors: Array = [2, 1, 0].map(func(above: int) -> float: return Gains.floor_of(1000.0, 28, stack_font, above))
	_check(floors[0] > floors[1] and floors[1] > floors[2] and is_equal_approx(float(floors[0]) - float(floors[1]), 28 * Gains.FLOAT_STACK)
		and float(floors[2]) > 1000.0 * Gains.BANNER_AT,
		"a stack's rows stop at floors one row of text apart, the top one under the banner (%s)" % [floors])
	# TASK 85: a float stops one row under the banner's text at any zoom.
	_check(is_equal_approx(Gains.rise_of(0.0, 100.0, 500.0, 200.0), 0.0) and is_equal_approx(Gains.rise_of(Gains.FLOAT_SECONDS, 100.0, 500.0, 200.0), 150.0)
		and is_equal_approx(Gains.rise_of(Gains.FLOAT_SECONDS, 400.0, 500.0, 200.0), 300.0) and is_equal_approx(Gains.rise_of(Gains.FLOAT_SECONDS, 400.0, 150.0, 200.0), 0.0),
		"a float rises 1.5 tiles over its life but never past the floor under the banner (nearest zoom: stopped at 300 of 600), and none from above it")
	# A found place is named once: the banner's words are not also a float; a gain with other words keeps its float.
	clear.call()
	gains.add({"track": "explore", "amount": 1, "of": "The Last Light Mughouse", "big": true, "banner": "The Last Light Mughouse"})
	_check(gains.banners.size() == 1 and gains.floats.is_empty() and gains.cues.size() == 1 and gains.lines.size() == 1,
		"a banner that says the float's words leaves no float (the cue and the log line stay) (%d banners, %d floats, %d cues, %d lines)" % [gains.banners.size(), gains.floats.size(), gains.cues.size(), gains.lines.size()])
	gains.add({"track": "explore", "amount": 1, "of": "The Last Light Mughouse", "big": true, "banner": "The Last Light Mughouse"})
	_check(gains.banners.size() == 1 and gains.floats.is_empty(), "the same place again is no second banner and no float")
	clear.call()
	gains.add({"track": "regard", "amount": 1, "of": "Umbrage", "big": true, "banner": "Umbrage knows you"})
	_check(gains.banners.size() == 1 and gains.floats.size() == 1, "a banner with other words than the float's: both")
	# No card, as quick as before: the float and the cue at once.
	clear.call()
	gains.add({"track": "regard", "amount": 1, "of": "Umbrage"})
	_check(gains.floats.size() == 1 and gains.cues.size() == 1 and gains._held_cues.is_empty(), "no card showing: the float and the cue at once")
	gains.card_up = card_was
	clear.call()
	gains.fighting = func() -> bool: return true
	gains.add({"track": "regard", "amount": 1, "of": "Umbrage", "big": true, "banner": "Umbrage knows you"})
	gains.add({"track": "practice", "amount": 2, "of": "sword"})
	gains._process(0.0)
	_check(gains.floats.all(func(f: Dictionary) -> bool: return f["small"]) and gains.banner_shown().is_empty() and gains.banners.size() == 1
		and gains.cues.is_empty(), "in a fight: the floats small, the banner held, no cue")
	gains.fighting = func() -> bool: return false
	gains._process(0.0)
	_check(gains.banner_shown() == "Umbrage knows you (Regard +1)", "the fight over: the banner shows")
	clear.call()
	# Practice in a fight (playtest's bear tour, eleven floats in 13 s): held, one float after.
	gains.held.clear()
	gains.fighting = func() -> bool: return true
	for i in 5:
		gains.add({"track": "practice", "amount": 1, "of": "swordplay"})
	var held_quiet: bool = gains.floats.is_empty() and gains.lines.is_empty()
	gains.add({"track": "practice", "amount": 2, "of": "swordplay", "whole": true})
	var whole: Array = gains.floats.map(func(live: Dictionary) -> String: return gains.float_text(live))
	_check(held_quiet and whole == ["Swordplay (Practice +7)"] and gains.held.is_empty(),
		"in a fight an art's rises are held; a whole step floats at once, with them (%s)" % [whole])
	clear.call()
	for i in 3:
		gains.add({"track": "practice", "amount": 1, "of": "swordplay"})
	gains._process(0.0)
	var still: bool = gains.floats.is_empty()
	gains.held["swordplay"]["last"] = gains._now() - Gains.HOLD_SECONDS
	gains._process(0.0)
	whole = gains.floats.map(func(live: Dictionary) -> String: return gains.float_text(live))
	_check(still and whole == ["Swordplay (Practice +3)"], "none for %d s, still fighting: what was held floats as one (%s)" % [int(Gains.HOLD_SECONDS), whole])
	clear.call()
	gains.add({"track": "practice", "amount": 2, "of": "bow"})
	gains.fighting = func() -> bool: return false
	gains._process(0.0)
	whole = gains.lines.map(func(l: Dictionary) -> String: return l["text"])
	_check(whole == ["Bow (Practice +2)"] and gains.held.is_empty(), "the fight over: one float and one line (%s)" % [whole])
	clear.call()
	gains.fighting = func() -> bool: return true
	_main._arts_seen = {"swordplay": 0.38}
	_main._practice_gained({"swordplay": [0.39, false]})
	var before_step: bool = gains.lines.is_empty()
	_main._practice_gained({"swordplay": [0.41, false]})
	whole = gains.lines.map(func(l: Dictionary) -> String: return l["text"])
	_check(before_step and whole == ["Swordplay (Practice +3)"], "Main: a rise past a tenth of the bar is a whole step (%s)" % [whole])
	gains.fighting = func() -> bool: return false
	_main._arts_seen = {}
	gains.held.clear()
	clear.call()
	gains.shown = "quiet"
	gains.add({"track": "regard", "amount": 1, "of": "Umbrage", "big": true, "banner": "Umbrage knows you"})
	_check(gains.banners.is_empty() and gains.floats.size() == 1 and gains.cues.size() == 1, "Quiet: the float and the cue, no banner")
	clear.call()
	gains.shown = "log"
	gains.add({"track": "regard", "amount": 1, "of": "Umbrage", "big": true, "banner": "Umbrage knows you"})
	_check(gains.banners.is_empty() and gains.floats.is_empty() and gains.cues.is_empty() and gains.lines.size() == 1, "Log only: the line alone")
	gains.shown = "all"
	_check(_main.options_panel != null and _main.options_panel.choices.has("gains")
		and _main.options_panel.choices["gains"]["buttons"].keys() == ["all", "quiet", "log"], "the Options' Gains shown: All, Quiet, Log only")
	Net.set_gains_shown("quiet", false)
	_check(gains.shown == "quiet", "Net.gains_shown reaches the Gains")
	Net.set_gains_shown("all", false)
	clear.call()
	_main._arts_seen = {}
	_main._on_message("arts", {"swordplay": [0.10, false]})
	_main._on_message("arts", {"swordplay": [0.13, false], "bow": [0.02, false]})
	var practice := gains.lines.map(func(l: Dictionary) -> String: return l["text"])
	_check(practice == ["Swordplay (Practice +3)", "Bow (Practice +2)"], "an art's peak risen is Practice; the first told only sets them (%s)" % [practice])
	if _main.talk != null:
		_main.talk.show_gains(true)
		var listed: int = _main.talk._gains_list.get_child_count()
		_check(_main.talk.showing_gains and listed == gains.lines.size(), "the talk panel's Gains lists them (%d of %d)" % [listed, gains.lines.size()])
		_main.talk.show_gains(false)
	clear.call()
	var me: Player = _main._local_player()
	if me != null:
		var id: String = _main._id_of_player(me)
		var sent: int = _main.rewards_sent
		_check(_main.reward(id, {"track": "deed", "amount": 1, "at": Vector2i(3, 4)}) and _main.rewards_sent == sent + 1
			and gains.lines.size() == 1 and gains.floats[0]["at"] == Vector2i(3, 4), "Main.reward tells the player; a cell for at arrives as one")
		_check(not _main.reward(id, {"track": "regard", "amount": -1}) and not _main.reward("nobody", {"track": "regard", "amount": 1})
			and _main.rewards_sent == sent + 1, "the server sends no loss, and nothing to no one")
		clear.call()
		World.fight_won.emit(me, Vector2i(2, 3), [{"name": "The wolf", "fled": false, "hard": false, "at": Vector2i(2, 3)}])
		var won := gains.lines.map(func(l: Dictionary) -> String: return l["text"])
		_check(_main.rewards_sent == sent + 2 and won == ["Fight Won (Deeds +1)"] and gains.floats[0]["at"] == Vector2i(2, 3),
				"a fight won (804, combat's side): World.fight_won told as a deed where it ended (%s)" % [won])
		clear.call()
		_main._picked_gains(me, [{"id": "wood_bundle"}, {"id": "wood_bundle"}], 12)
		var picked := gains.lines.map(func(l: Dictionary) -> String: return l["text"])
		_check(picked == ["+12 gold", "+2 " + Gains.counted(Items.name_of("wood_bundle"), 2)], "picked up: the gold, and each kind of thing counted (%s)" % [picked])
		clear.call()
		# 804 amended: a blow taken is a fight; hit points lost to a burn are not.
		_main._fight_until = 0.0
		_main._fight_hp = {}
		var hp_was := me.hp
		var ailments_was: Dictionary = me.ailments.duplicate()
		_main._in_fight()
		me.ailments["burn"] = 1
		me.hp = hp_was - 1
		var burnt: bool = _main._in_fight()
		me.ailments = ailments_was
		me.hp = hp_was - 2
		var struck: bool = _main._in_fight()
		me.hp = hp_was
		_main._fight_until = 0.0
		_main._fight_hp = {}
		_check(not burnt and struck, "a fight: a blow taken, never hit points a burn takes (burnt %s, struck %s)" % [burnt, struck])
		_check(Gains.pop(0.0) < 1.0 and Gains.pop(Gains.POP_UP) > 1.0 and is_equal_approx(Gains.pop(1.0), 1.0),
			"a float pops: a swell, then its size")
		var over_me: Variant = _main._gain_anchor(null)
		_check(_main._gain_anchor(me.tile) == over_me and (over_me == null or over_me == _main._bubble_anchor(me.get_instance_id()) - Vector2(0.0, Main.GAIN_OVER_NAME)),
			"a gain on the player's own cell floats over them, above their name (%s)" % [over_me])
		_main._discovered(me.owner_peer, me.zone)
		_check(gains.lines.size() == 1 and gains.lines[0]["track"] == "explore" and str(gains.lines[0]["text"]).ends_with(" (Wayfaring +1)"),
			"a zone stood in the first time: Wayfaring +1 (%s)" % [gains.lines.map(func(l: Dictionary) -> String: return l["text"])])
	else:
		print("  (no player in this scene: the server's checks skipped)")
	clear.call()
	gains.shown = shown_was
	gains.has_cue = cue_was
	gains.fighting = fight_was


func _test_seam_click() -> void:
	print("
== a click on an ore seam with a pick mines it; without one it walks (playtest's Hollowfell tour) ==")
	var player: Player = _main._local_player()
	if player == null or not Net.is_authority():
		print("  (no player or not the host: its checks skipped)")
		return
	var spot: Vector2i = _main._nearest_free(player.tile + Vector2i(3, 0))
	var spec: Dictionary = Level._spec_for("seam", {})
	spec["name"] = "UiTestSeam"
	spec["tile"] = spot
	var seam := _main._spawn(spec) as Seam
	if seam == null:
		_check(false, "a seam to click")
		return
	var slots_was := player.slots.duplicate()
	var slots := player.slots.duplicate()
	slots[Items.RIGHT_HAND] = ""
	slots[Items.LEFT_HAND] = ""
	player.slots = slots
	player.action_target = null
	_check(not _main.mines_on_click(player, seam), "empty-handed, a seam is no mine")
	_main._plain_left(player, seam, seam.tile, World.can_target(player, seam))
	_check(player.action_target != seam, "empty-handed, a click on the seam walks, never strikes")
	slots[Items.RIGHT_HAND] = "pick"
	player.slots = slots
	_check(_main.mines_on_click(player, seam) and not _main.mines_on_click(player, player), "a pick in hand: the seam mines (Seam.bites), nothing else does")
	_main._plain_left(player, seam, seam.tile, World.can_target(player, seam))
	_check(player.action_target == seam, "with a pick, a click on the seam goes to it and strikes (%s)" % [player.action_target])
	slots[Items.RIGHT_HAND] = "sword"
	player.slots = slots
	_check(not _main.mines_on_click(player, seam), "a sword does not bite: the seam is the ground")
	# 769 amended (13), playtest's whole-loop run: the pick in the pack, the sword in hand, a click digs (the server takes it to hand).
	var square: int = Items.pack_slots_of(slots)[0]
	var square_was := slots[square]
	slots[square] = "pick"
	player.slots = slots
	player.action_target = null
	_check(_main.mines_on_click(player, seam), "the pick in the pack, a sword in hand: the seam mines (World.pick_slot %d)" % World.pick_slot(player))
	_main._plain_left(player, seam, seam.tile, World.can_target(player, seam))
	_check(player.action_target == seam, "and a click on it goes to it and strikes, not a walk (%s)" % [player.action_target])
	slots[square] = square_was
	slots[Items.RIGHT_HAND] = "knife"
	player.slots = slots
	_check(not _main.mines_on_click(player, seam), "a knife does not bite (769 amended (13), the coordinator's ruling): the seam is the ground")
	player.action_target = null
	player.slots = slots_was
	World.despawn(seam)
	# Playtest's Hollowfell stand (Seam5 from its diagonal, a wall's corner between):
	# near enough by distance, but no blow lands across a corner, so the chase walks on.
	var corner := Main.NONE
	var stand := Main.NONE
	for x in range(1, 40):
		for y in range(1, 40):
			var at := Vector2i(x, y)
			var diagonal := at + Vector2i(-1, 1)
			if World.is_free(at) and World.is_free(diagonal) and (not World.is_walkable(at + Vector2i(-1, 0)) or not World.is_walkable(at + Vector2i(0, 1))) 					and (World.is_free(at + Vector2i(1, 0)) or World.is_free(at + Vector2i(0, -1))):
				corner = at
				stand = diagonal
				break
		if corner != Main.NONE:
			break
	if corner == Main.NONE:
		print("  (no wall corner with room here: the corner stand unchecked)")
		return
	spec["tile"] = corner
	var walled := _main._spawn(spec) as Seam
	var home := player.tile
	World._relocate(player, stand)
	player.free_pos = Vector2(stand)
	var own = _main._free_own(player)
	if own != null:
		own.base = Vector2.INF
	_check(not World._body_reach(Vector2(stand), World.body_centre(walled), player, walled, World.blow_verb(player)),
		"across a wall's corner from %s: no blow lands on %s" % [stand, corner])
	_main._free_chase_start(player, walled)
	_main._free_chase(player, Vector2(stand))
	var route: Array = _main._free["path"]
	_check(_main._free["chase"] == walled and not route.is_empty(), "so the chase walks on round the corner, never stops short (%s)" % [route])
	_main._free["chase"] = null
	_main._free["path"] = []
	World._relocate(player, home)
	World.despawn(walled)


func _test_fire_click() -> void:
	print("
== a click on a fire ends beside it, never in it (playtest: Umbrage's square fire) ==")
	# A fire of three cells in a row at (10..12, 10), a wall at (9, 9).
	var fire := [Vector2i(10, 10), Vector2i(11, 10), Vector2i(12, 10)]
	var burning := func(cell: Vector2i) -> bool: return cell in fire
	var walkable := func(cell: Vector2i) -> bool: return cell != Vector2i(9, 9)
	var none := func(_cell: Vector2i) -> bool: return false
	var from := Vector2i(11, 4)
	var end: Vector2i = Main.clear_of_fire(Vector2i(11, 10), from, burning, walkable)
	_check(end == Vector2i(11, 9), "from the north, the middle of the fire: the cell just short of it (%s)" % end)
	end = Main.clear_of_fire(Vector2i(10, 10), Vector2i(4, 10), burning, walkable)
	_check(end == Vector2i(9, 10), "from the west, its west end: beside it on the west (%s)" % end)
	end = Main.clear_of_fire(Vector2i(10, 10), Vector2i(4, 4), burning, walkable)
	_check(end != Vector2i(9, 9) and not end in fire and maxi(absi(end.x - 10), absi(end.y - 10)) == 1,
		"the nearest open cell beside it, never a wall nor the fire (%s)" % end)
	_check(Main.clear_of_fire(Vector2i(5, 5), from, burning, walkable) == Vector2i(5, 5)
		and Main.clear_of_fire(Main.NONE, from, burning, walkable) == Main.NONE
		and Main.clear_of_fire(Vector2i(11, 10), from, none, walkable) == Vector2i(11, 10), "a cell not burning is kept as clicked")
	var all := func(_cell: Vector2i) -> bool: return true
	_check(Main.clear_of_fire(Vector2i(11, 10), from, all, walkable) == from, "fire all round: you stay where you are")
	_test_fire_walk_round()


## 707 amended (2) (playtest's fire tour: a walk past the square fire went
## through its cell): the room's fire, a click past it from the east; the
## route never cuts a burning corner, and the body driven along it (Main's
## own drive, frame by frame) never stands in a burning cell.
func _test_fire_walk_round() -> void:
	var me: Player = _main._local_player()
	var burning: Array[Vector2i] = []
	for x in range(0, 40):
		for y in range(0, 40):
			if World.is_burning(Vector2i(x, y)):
				burning.append(Vector2i(x, y))
	var start := Main.NONE
	var goal := Main.NONE
	for b: Vector2i in burning:
		if World.is_free(b + Vector2i(4, 0)) and World.is_walkable(b + Vector2i(-4, 0)) and not (b + Vector2i(-4, 0)) in burning:
			start = b + Vector2i(4, 0)
			goal = b + Vector2i(-4, 0)
			break
	if me == null or start == Main.NONE:
		print("  (no fire with room round it here: the walk past it unchecked)")
		return
	var corner := func(cell: Vector2i) -> bool: return cell == Vector2i(7, 5)
	_check(Main.segment_burns(Vector2(9.15, 5.66), Vector2(3, 5), corner) and not Main.segment_burns(Vector2(9, 6), Vector2(4, 6), corner),
		"a straight way from off a cell's centre that dips into a burning cell is seen; one beside it is not")
	var path := World.walk_path(start, goal, me)
	var cuts := 0
	var at := start
	for next: Vector2i in path:
		var step := next - at
		if World.is_burning(next) or step.x != 0 and step.y != 0 and (World.is_burning(at + Vector2i(step.x, 0)) or World.is_burning(at + Vector2i(0, step.y))):
			cuts += 1
		at = next
	_check(not path.is_empty() and path.back() == goal and cuts == 0, "past a fire: the route goes round, never through it nor across its corner (%s)" % [path])
	var home := me.tile
	World._relocate(me, start)
	var own = _main._free_own(me)
	if own == null:
		World._relocate(me, home)
		return
	own.base = Vector2.INF
	me.free_pos = Vector2(start)
	_main._free_route(me, goal)
	_main._free["held"] = false
	var walked: Array[Vector2i] = []
	for i in 400:
		me.hp = me.max_hp  # The room's imp: the walk is the check, not a fight (later tests need him standing).
		_main._free_drive(0.05)
		World.step()
		var cell: Vector2i = Vector2i((own.shown(me) as Vector2).round())
		if walked.is_empty() or walked.back() != cell:
			walked.append(cell)
		if cell == goal or (_main._free["path"] as Array).is_empty() and i > 10:
			break
	var hot := walked.filter(func(cell: Vector2i) -> bool: return World.is_burning(cell))
	_check(hot.is_empty() and walked.has(goal), "walked past it, frame by frame: never in a burning cell, and there (%s)" % [walked])
	_main._free["path"] = []
	World._relocate(me, home)


func _test_person_window() -> void:
	print("\n== the townsperson window (802): a click opens it, the typing line has the keys, their words and yours in it, the range ==")
	var me: Player = _main._local_player()
	var window: BarterPanel = _main.barter_panel
	if me == null or window == null:
		print("  (no player in this scene: skipped)")
		return
	var home := me.tile
	var cell: Vector2i = _main._beside(me.tile, Vector2i(-1000, -1000))
	var body: Resident = load(Main.RESIDENT).new()
	body.name = "UiTestOda"
	body.person = "Oda"
	body.trade = "farmer"
	if cell == Main.NONE or not World.spawn(body, cell):
		_check(false, "a townsperson stands beside the player")
		return
	if not body.is_inside_tree():
		_main.add_child(body)  # In the tree, as a spawned body is in the game (its path the window's "to").
	window.close()
	_main._open_talk(body)
	for i in 3:
		await get_tree().process_frame
	_check(window.is_open() and window.person == body and window.talks and not window.trades and window.title_shown() == "Oda"
		and not _main._bar.visible, "a click: their window, their name, the typing line, no squares for a farmer, no talk bar")
	_check(window._box.get_combined_minimum_size().x >= float(BarterPanel.CHAT_WIDTH),
		"with nothing said yet the window is as wide as its chat (a reopen is not a stub): %s" % [window._box.get_combined_minimum_size()])
	_check(window.is_typing() and _main.is_typing(), "the typing line has the keys at once: no game key moves you")
	_main._chat_sent_at = 0
	window._submit("good morning")
	_check(window.chat_shown() == ["%s: good morning" % _main._display_name(me)], "Enter: your line in the window (%s)" % [window.chat_shown()])
	_check(_main._window_to() == str(body.get_path()), "said to them (\"to\"), and Y's yes too")
	_main._on_message("speech", {"entity": str(body.get_path()), "speaker": "Oda", "text": "Morning to you.", "aside": ""})
	_main._on_message("speech", {"entity": str(me.get_path()), "speaker": "Someone", "text": "not hers", "aside": ""})
	_check(window.chat_shown().size() == 2 and window.chat_shown().back() == "Oda: Morning to you.", "their words in it; nobody else's (%s)" % [window.chat_shown()])
	# The Agnes still (look pass, v0.1.214): a long line, her rumour, made the window's box thousands of pixels tall and headless of its name.
	_main._on_message("speech", {"entity": str(body.get_path()), "speaker": "Oda", "text": "We're short of ore. Our usual lad dug iron at the mill, up in the hills, and nothing holds it now. Anyone with a pick would be welcome.", "aside": ""})
	for i in 4:
		await get_tree().process_frame
	_check(window._box.get_combined_minimum_size().y < 900.0,
		"a long line of theirs: the window stays a normal height, its name in view (%s)" % [window._box.get_combined_minimum_size()])
	var band := Main.NONE
	var far := Main.NONE
	for dx in range(-8, 9):
		for dy in range(-8, 9):
			var at := body.tile + Vector2i(dx, dy)
			if not World.is_free(at) or not World.has_line_of_sight(at, body.tile):
				continue
			var gap := World.distance(at, body.tile)
			if gap == World.PERSON_REACH + 1 and band == Main.NONE:
				band = at
			elif gap >= World.PERSON_REACH + 3 and far == Main.NONE:
				far = at
	if band != Main.NONE:
		World._relocate(me, band)
		_main._update_store()
		_check(window.is_open() and not window.near and window.foot_shown() == BarterPanel.STEP_CLOSER,
			"a step past trading reach: still open, Step closer to trade")
	else:
		print("  (no cell a step past reach in sight here: the band unchecked)")
	if far != Main.NONE:
		World._relocate(me, far)
		_main._update_store()
		_check(window.is_open(), "out of reach for a moment: held open (no flicker)")
		_main._person_far_since -= Main.PERSON_HOLD + 0.1
		_main._update_store()
		_check(not window.is_open() and window.chat_shown().is_empty(), "out of reach past the hold: closed, the chat gone")
	else:
		print("  (no far cell in sight here: the close unchecked)")
	World._relocate(me, home)
	# A seller's body freed under their open window (ui-design's look_foot6, 11-14: `with is Resident` on a freed instance
	# threw every frame): the window shuts at once, no engine error (which fails the scene).
	window.close()
	var seller := Chest.new()
	add_child(seller)
	window._open = true
	window.with = seller
	seller.free()
	_main._update_store()
	_check(not window.is_open(), "a seller freed under their open window: it closes, no fault")
	_main._open_talk(body)
	for i in 2:
		await get_tree().process_frame
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	window._line_input(escape)
	_check(not window.is_open() and not _main.is_typing(), "Esc in the typing line: closed")
	body.activity = "sleep"
	_main._open_talk(body)
	_check(not window.is_open(), "asleep: no window (npc's line comes from the greet)")
	body.activity = ""
	var visitor: Resident = load(Main.RESIDENT).new()
	visitor.name = ("Resident_" + Offers.VISITOR + "pedlar").validate_node_name()
	_check(Main.answers_clicks_only(visitor) and not Main.answers_clicks_only(body), "a visitor answers clicks only: no typing line in theirs")
	visitor.free()
	window.close()
	World.despawn(body)
	if is_instance_valid(body):
		body.queue_free()


## 802 Give (Jeff: things handed to a person, not a chest): voice's lines for
## what a give does; a sheet with "takes" shows the toggle and opens on Give;
## a pick of a square they take, the button, "give" {entity, uids}; none
## taken: no toggle.
## 802 amended (5), ui's side (economy's give tour: nothing said who takes
## the ore): economy's "takers" read for the pack's tooltip line (voice's
## words) and the faint mark on a taker's name.
func _test_taker_hint() -> void:
	print("
== the taker hint (802 amended (5)): the pack tip's \"For the smith\", the taker's name marked ==")
	var takers := {"town": "wilds/store", "takers": {
		"ore": {"trade": "smith", "name": "Bran", "body": "/root/Bran", "store": false},
		"herbs": {"trade": "medicine_man", "name": "Hild", "body": "", "store": true},
		"cloth": {"trade": "vendor", "name": "Rolf", "body": "/root/Rolf", "store": true}},
		"gear": {"trade": "vendor", "name": "Rolf", "body": "/root/Rolf"}}
	var lines := ["ore_sack", "herbs", "cloth_bolt", "sword", "wood_bundle", "meat"].map(func(id: String) -> String: return Main.taker_line(takers, id))
	_check(lines == ["For the smith", "For the medicine man", "For Rolf at the stall", "For Rolf at the stall", "", ""],
		"voice's lines: the trade, Rolf at the stall (cloth with no weaver, gear); a raw nobody takes, none (%s)" % [lines])
	_check(Main.taker_line({"town": "", "takers": {}}, "ore_sack").is_empty() and Main.taker_line({}, "sword").is_empty(),
		"no town, or none heard: no line")
	var tip := ItemTip.new()
	add_child(tip)
	tip.show_for("ore_sack", "", Vector2(100, 400), "For the smith")
	var texts := tip.texts()
	tip.queue_free()
	_check(not texts.is_empty() and texts.back() == "For the smith", "the tip ends with who takes it (%s)" % [texts])
	var me: Player = _main._local_player()
	if me == null:
		print("  (no player in this scene: the marks unchecked)")
		return
	var was: PackedStringArray = me.slots.duplicate()
	var pack := func(first: String, second: String) -> PackedStringArray:
		var out: PackedStringArray = was.duplicate()
		for slot: int in Items.PACK_SLOTS:
			out[slot] = ""
		out[Items.PACK_SLOTS[0]] = first
		out[Items.PACK_SLOTS[1]] = second
		return out
	me.slots = pack.call("ore_sack", "herbs")
	var marks: Dictionary = Main.taker_marks(takers, me)
	me.slots = pack.call("ore_sack", "sword")
	var with_gear: Dictionary = Main.taker_marks(takers, me)
	me.slots = pack.call("", "")
	var none: Dictionary = Main.taker_marks(takers, me)
	me.slots = was
	_check(marks.keys() == ["/root/Bran"] and with_gear.has("/root/Rolf") and with_gear.has("/root/Bran") and none.is_empty(),
		"carrying ore: the smith's name marked (an unspawned taker, none); a sword: Rolf's too; nothing they take: none (%s, %s)" % [marks, with_gear])

## Main.open_window_rects (the builder panel's right home gives way to the windows open): none open, none; the pack, a deal window, a
## person's window each add their rect and the pack's reserved rect once.
func _test_open_window_rects() -> void:
	print("
== the rects of the windows open now (for the builder panel's right home) ==")
	var window: BarterPanel = _main.barter_panel
	var pack: PackPanel = _main.pack_panel
	var deal: DealPanel = _main.deal_panel
	if window == null or pack == null or deal == null:
		print("  (no windows in this scene: skipped)")
		return
	window.close()
	deal.close()
	pack.shown = false
	_main.close_other()
	await get_tree().process_frame
	var reserved := PackPanel.reserved_rect(get_viewport().get_visible_rect())
	_check(_main.open_window_rects().is_empty(), "no window open: no rects (%s)" % [_main.open_window_rects()])
	pack.shown = true
	await get_tree().process_frame
	await get_tree().process_frame
	var with_pack: Array[Rect2] = _main.open_window_rects()
	_check(with_pack.has(pack.get_global_rect()) and with_pack.has(reserved) and with_pack.count(reserved) == 1,
		"the pack open: its rect and the reserved rect once (%s)" % [with_pack])
	pack.shown = false
	deal.show_deals("the draugr", [{"id": "d:1", "cost": 10, "what": {"steps": [10]}, "words": "Return it."}], 20, 0)  # Read at once: _update_deal closes a window with no speaker in the world at the next frame.
	var with_deal: Array[Rect2] = _main.open_window_rects()
	_check(with_deal.has(deal.get_global_rect()) and with_deal.has(reserved), "the deal window open: its rect and the reserved rect (%s)" % [with_deal])
	deal.close()
	await get_tree().process_frame


## The person window docked (ui-design's trader mock, 11-13): one place and one size for a plain person, a bare-shelf trader and a
## stocked one, first open or reopened, empty or full; the sheet (or SHEET_WAIT_MSEC) decides the form; the pack stays as the player had it.
func _test_person_dock() -> void:
	print("
== the person window at the dock: one place, one size, the sheet decides its form ==")
	var me: Player = _main._local_player()
	var window: BarterPanel = _main.barter_panel
	var pack: PackPanel = _main.pack_panel
	if me == null or window == null or pack == null:
		print("  (no player in this scene: skipped)")
		return
	var plain: Resident = load(Main.RESIDENT).new()
	plain.name = "UiDockOda"
	plain.person = "Oda"
	plain.trade = "farmer"
	var trader: Resident = load(Main.RESIDENT).new()
	trader.name = "UiDockBran"
	trader.person = "Bran"
	trader.trade = "carpenter"
	var cells: Array[Vector2i] = []
	for body: Resident in [plain, trader]:
		var cell: Vector2i = _main._beside(me.tile, Vector2i(-1000, -1000))
		if cell == Main.NONE or not World.spawn(body, cell):
			_check(false, "a townsperson stands beside the player")
			return
		if not body.is_inside_tree():
			_main.add_child(body)
		cells.append(cell)
	var screen := get_viewport().get_visible_rect()
	var reserved := PackPanel.reserved_rect(screen)
	var margin := float(UiTheme.constant("margin"))
	# A plain person: the dock, an empty band six lines tall, the pack not opened by her.
	window.close()
	pack.shown = false
	_main._open_talk(plain)
	for i in 4:
		await get_tree().process_frame
	var first := window._box.get_global_rect()
	_check(window.docked() and window._box.visible and not window.waiting_for_sheet(),
		"a plain person: the window is docked and drawn at once")
	_check(absf(first.end.x - (reserved.position.x - float(BarterPanel.DOCK_GAP))) < 1.0 and absf(first.end.y - (screen.end.y - margin)) < 1.0,
		"its right edge DOCK_GAP left of the pack's reserved rect, its foot on the foot margin (%s)" % [first])
	_check(window._chat_scroll.visible and window._chat_scroll.custom_minimum_size.y > 0.0 and not pack.visible,
		"the chat band is shown, empty or not, and a talker opens no pack beside it")
	_check(is_equal_approx(first.size.x, float(BarterPanel.CHAT_WIDTH + 10) + _main.deal_panel.get_theme_stylebox(&"panel").get_minimum_size().x),
		"the person window and the deal window dock at one width (%s)" % [first.size.x])
	var column: Node = window._line.get_parent()
	_check(window._title.theme_type_variation == &"Title" and window._line.get_index() == column.get_child_count() - 1
			and window._chat_scroll.get_index() > window._grid.get_index() and window._chat_scroll.get_index() > window._foot_row.get_index(),
		"the name in the Title face; the goods and the Buy above the chat band, the typing line last, at the window's foot")
	window.close()
	_main._open_talk(plain)
	for i in 4:
		await get_tree().process_frame
	var again := window._box.get_global_rect()
	_check(again.is_equal_approx(first), "a QUIET reopen: the same rect as the first open (%s, then %s)" % [first, again])
	window.add_said("Oda", "Quiet, you'll scare the game. What?")
	window.add_said("Oda", "We're short of ore. Our usual lad dug iron at the mill, up in the hills, and nothing holds it now.")
	for i in 4:
		await get_tree().process_frame
	print("  (two lines: the window's min %s, the band's %s, the chat's %s, the bar's %s)" % [window._box.get_combined_minimum_size(),
		window._chat_scroll.get_combined_minimum_size(), window._chat.get_combined_minimum_size(), window._chat_scroll.get_v_scroll_bar().get_combined_minimum_size()])
	_check(window._box.get_global_rect().is_equal_approx(first), "two lines said: the window neither grows nor moves (%s)" % [window._box.get_global_rect()])
	# A trader waits for her sheet: nothing drawn, then once in the right form.
	var bare := {"resident": str(trader.get_path()), "gold": 5, "goods": [], "buys": {}, "pack": [], "takes": []}
	var stocked := {"resident": str(trader.get_path()), "gold": 5, "goods": [], "buys": {"herbs": {"gold": 2, "up_to": 10}}, "pack": [], "takes": []}
	window.close()
	window.open(trader, "Bran")
	window.set_person(trader, true, false)
	window.hold_for_sheet()
	await get_tree().process_frame
	_check(window.waiting_for_sheet() and not window._box.visible and not pack.visible, "a trader's window draws nothing while her sheet is out")
	window.show_barter(bare)
	for i in 3:
		await get_tree().process_frame
	_check(not window.waiting_for_sheet() and window._box.visible and not window.trades and not pack.visible and window._box.get_global_rect().is_equal_approx(first),
		"a bare sheet: the talk alone, the pack never opened, the same rect as a plain person's (%s)" % [window._box.get_global_rect()])
	window.show_barter(stocked)
	for i in 3:
		await get_tree().process_frame
	var trade := window._box.get_global_rect()
	_check(window.trades and pack.visible and absf(trade.end.x - first.end.x) < 1.0 and absf(trade.end.y - first.end.y) < 1.0 and absf(trade.size.x - first.size.x) < 1.0,
		"a stocked sheet (later or first): her trade, the pack beside it, the same foot, right edge and width (%s)" % [trade])
	window.show_barter(bare)
	await get_tree().process_frame
	_check(window.trades, "a later bare sheet while the trade shows changes nothing")
	# No sheet in time: the talk alone, switching once when a stocked one comes.
	window.close()
	pack.shown = false
	window.open(trader, "Bran")
	window.set_person(trader, true, false)
	window.hold_for_sheet()
	await get_tree().create_timer(float(BarterPanel.SHEET_WAIT_MSEC) / 1000.0 + 0.15).timeout
	_check(not window.waiting_for_sheet() and window._box.visible and not window.trades and not pack.visible, "no sheet in time: the talk alone")
	window.show_barter(stocked)
	for i in 3:
		await get_tree().process_frame
	_check(window.trades and pack.visible and window._box.visible, "then a stocked sheet switches it once, the pack coming with it")
	# The pack the player had open stays open through a talker's or a bare trader's window.
	window.close()
	pack.shown = true
	_main._open_talk(plain)
	for i in 3:
		await get_tree().process_frame
	_check(pack.visible and window.docked() and window._box.visible, "the pack open before the click stays open beside a plain person's window")
	window.close()
	pack.shown = false


func _test_person_give() -> void:
	print("
== Give (802): the person's takes lit, voice's lines, the button gives ==")
	var rows := [
		{"uid": 901, "what": "ore_sack", "count": 2, "slot": 0, "raw": "ore", "for": {"kind": "build", "name": "the new forge"}, "have": 12, "need": 20, "gold": 3},
		{"uid": 902, "what": "bread", "count": 1, "slot": 1, "raw": "food", "for": {"kind": "stores", "name": "the larder"}, "have": 14, "need": 22, "gold": 0},
		{"uid": 903, "what": "sword", "count": 1, "slot": 2, "for": {}, "have": 0, "need": 0, "gold": 0}]
	_check(BarterPanel.give_lines(rows) == ["For the new forge: 12 of 20 ore", "For the larder: 14 of 22 food", "A gift", "Pays 3 gold"],
		"voice's lines: toward a build, the larder, a gift, paid (%s)" % [BarterPanel.give_lines(rows)])
	var trophies := [{"what": "bear_pelt", "raw": "", "for": {"kind": "maker", "name": "tanning"}, "have": 0, "need": 0, "gold": 20},
		{"what": "wolf_pelt", "raw": "", "for": {"kind": "maker", "name": "tanning"}, "have": 0, "need": 0, "gold": 2},
		{"what": "bear_claw", "raw": "", "for": {"kind": "maker", "name": "trimming leather"}, "have": 0, "need": 0, "gold": 1}]
	_check(BarterPanel.give_lines(trophies) == ["For tanning", "For trimming leather", "Pays 23 gold"],
		"821: trophies to their maker: \"For tanning\", no count; the same merged (%s)" % [BarterPanel.give_lines(trophies)])
	_check(BarterPanel.give_lines([rows[2]]) == ["A gift"] and BarterPanel.raw_word({"what": "wood_bundle"}) == "wood",
		"a gift alone says so and nothing of gold; a row with no raw word reads its sack's")
	var me: Player = _main._local_player()
	var window: BarterPanel = _main.barter_panel
	if me == null or window == null:
		print("  (no player in this scene: the window's checks skipped)")
		return
	var cell: Vector2i = _main._beside(me.tile, Vector2i(-1000, -1000))
	var body: Resident = load(Main.RESIDENT).new()
	body.name = "UiTestBran"
	body.person = "Bran"
	body.trade = "carpenter"
	if cell == Main.NONE or not World.spawn(body, cell):
		_check(false, "a townsperson stands beside the player")
		return
	if not body.is_inside_tree():
		_main.add_child(body)
	window.close()
	window.open(body, "Bran")
	window.set_person(body, true, true)
	window.show_barter({"resident": str(body.get_path()), "gold": 5, "goods": [], "buys": {}, "pack": [], "takes": rows})
	_check(not window.giving and window._give_tab.visible and not window._give_tab.button_pressed,
		"carrying what they take: the window opens on the store, never on Donate (Jeff), its toggle shown")
	window.set_giving(true)
	var lights: Dictionary = window.pack.prices if window.pack != null else {}
	_check(window.pack == null or int(lights.get(0, -9)) == 3 and int(lights.get(1, -9)) == -1 and int(lights.get(3, -9)) == 0,
		"the squares they take lit (a coin where they pay now), the rest dim (%s)" % [lights])
	_check(window._select_mine(true, 0) and window.gift.has(901) and window.action().get("words") == "Sell (1 item)" and window._give_tab.text == "Sell",
		"a click on a square they take picks it: Sell (1 item), they pay (802 amended (8)) (%s, %s)" % [window.action().get("words"), window._give_tab.text])
	_check(BarterPanel.give_word([{"uid": 1, "gold": 0, "for": {"kind": "build", "name": "the new forge"}}, {"uid": 2, "gold": 0, "for": {}}]) == "Donate"
		and BarterPanel.give_word([{"uid": 1, "gold": 0}, {"uid": 2, "gold": 4}]) == "Sell" and BarterPanel.give_word([]) == "Donate",
		"Jeff's Trade or Donate (voice's Sell): Sell where any row pays, Donate where none does")
	var paid_row := {"uid": 3, "gold": 20, "for": {"kind": "maker", "name": "tanning"}}
	var paid_lines := BarterPanel.give_lines([paid_row])
	_check(BarterPanel.give_word([paid_row]) == "Sell" and paid_lines == ["For tanning", "Pays 20 gold"] and not str(paid_lines).contains("Owes"),
		"826: a trophy paid in full, however low the town's purse: Sell, its whole price paid, never owed (%s)" % [paid_lines])
	window._select_mine(true, 3)
	_check(window.gift.size() == 1, "a square they don't take: nothing picked")
	var lines: Array[String] = []
	for line: Node in window._outcome.get_children():
		lines.append((line as Label).text)
	_check(lines == ["For the new forge: 12 of 20 ore", "Pays 3 gold"], "the lines under say what it does (%s)" % [lines])
	var sent := []
	# The sheet as it stood: the give (economy's, on the host) answers with a fresh one.
	var sheet: Dictionary = window.data.duplicate()
	var catch := func(to: GridEntity, uids: Array) -> void: sent.append([to, uids])
	window.give_asked.connect(catch)
	window._confirm()
	window.give_asked.disconnect(catch)
	_check(sent.size() == 1 and sent[0][0] == body and sent[0][1] == [901] and window.gift.is_empty(), "the button gives: their uids, to them (%s)" % [sent])
	var args: Dictionary = Main.give_args(body, [901], sheet)
	_check(args.get("barter") == true and args.get("entity") == str(body.get_path()) and args.get("uids") == [901]
		and not Main.give_args(body, [901], {}).has("barter"), "sent with barter while their barter is open, not otherwise (%s)" % [args])
	window.set_giving(false)
	_check(not window.giving and window._grid.visible, "the toggle off: the trade back")
	window.show_barter({"resident": str(body.get_path()), "gold": 5, "goods": [], "buys": {}, "pack": [], "takes": []})
	_check(not window.giving and not window._give_tab.visible, "they take nothing carried: no toggle")
	# 852: a keeper who answers clicks only (Rolf): the store window, Donate a tab in it, one click hands one thing over.
	window.close()
	window.open(body, "Rolf")
	window.set_person(body, false, true)
	var had_slots: Array = me.slots.duplicate()
	var had_uids: Array = World.slot_uids(me)
	var stock: Array = []
	stock.resize(Items.CARRIED)
	stock.fill("")
	stock[0] = "dagger"
	stock[1] = "bear_pelt"
	stock[2] = "food_sack"
	World.set_slots(me, stock)
	var wares := [{"id": "vendor:store|wares|knife", "kind": Offers.VENDOR_WARES, "accept": Offers.VENDOR_WARES, "title": "A knife", "words": "", "cost": 1, "what": {"item": "knife"}}]
	window.show_wares(body, "Rolf", wares, 5)
	window.set_keeper(wares)
	var takes_rows := [{"uid": 911, "slot": 0, "what": "dagger", "count": 1, "raw": "", "for": {}, "have": 0, "need": 0, "gold": 0, "starter": true},
		{"uid": 912, "slot": 1, "what": "bear_pelt", "count": 1, "raw": "", "for": {"kind": "maker", "name": "tanning"}, "have": 0, "need": 0, "gold": 3}]
	window.set_takes(takes_rows)
	var store_view: StoreView = window._store_view
	_check(window._layout_store() and store_view.tabs_shown() == ["store*", "donate", "locker"] and not window.giving,
		"Rolf's window: the store window, tabs Store (open), Donate and Locker (%s)" % [store_view.tabs_shown()])
	_check(store_view.squares_shown("goods") == ["ware vendor:store|wares|knife 1"], "his wares as squares, the price on each (%s)" % [store_view.squares_shown("goods")])
	_check(store_view.squares_shown("mine").slice(0, 3) == ["mine 0 -1", "mine 1 3", "mine 2 -1"],
		"Rolf pays for a trophy: the pelt's square carries its price on the Store tab, the starter dagger (a gift) none (%s)" % [store_view.squares_shown("mine").slice(0, 3)])
	# 852 amended (3): a click made to see whether a thing sells never gives it away; the gift says where it goes.
	window._on_store_square("mine", 0)
	_check(window.foot_shown() == "Rolf takes that back on the Donate tab." and store_view.foot_is_refused(),
		"the starter dagger clicked on the Store tab: he takes it back on Donate, nothing handed over (%s)" % window.foot_shown())
	# A gift that is not starter gear (herbs for the store, economy's 826 amended (1)): voice's other line, by name where there is one.
	var keeper_was: String = window.merchant
	_check(window.gift_redirect_words({"starter": false, "gold": 0}) == "Rolf takes that as a gift, on the Donate tab."
			and window.gift_redirect_words({"starter": true, "gold": 0}) == "Rolf takes that back on the Donate tab.",
		"a gift that isn't starter gear is taken as a gift, starter gear taken back (%s)" % window.gift_redirect_words({"starter": false}))
	window.merchant = ""
	_check(window.gift_redirect_words({"starter": false}) == "That's taken as a gift, on the Donate tab.", "no name to hand: the nameless form")
	window.merchant = keeper_was
	window._on_store_tab("donate")
	_check(window.giving and store_view.tabs_shown() == ["store", "donate*", "locker"] and store_view.squares_shown("goods").is_empty()
			and store_view.tab_words()[1] == "Donate", "the Donate tab: open, his goods away, always called Donate (%s)" % [store_view.tabs_shown()])
	_check(store_view.squares_shown("mine").slice(0, 3) == ["mine 0 -1", "mine 1 -1", "mine 2 -1"], "on Donate no price anywhere: gold changes hands on Store (%s)" % [store_view.squares_shown("mine").slice(0, 3)])
	var lit: Array = []
	for each: Dictionary in window._store_state()["mine"]:
		if bool(each.get("lit", false)):
			lit.append(each["key"])
	_check(lit == [0], "Donate lists only the gift: the dagger is lit, the paying pelt is not (%s)" % [lit])
	window._on_store_hover("mine", 1, "Bear Pelt", Rect2(0, 0, 10, 10))
	_check(store_view.lines_shown().is_empty(), "the pointer on the paying pelt on Donate: no hand-over lines (%s)" % [store_view.lines_shown()])
	window._on_store_hover("mine", 1, "", Rect2())
	var gave: Array = []
	var catch_give := func(to: GridEntity, uids: Array) -> void: gave.append([to, uids])
	window.give_asked.disconnect(_main._give_to_person)  # The stand-in is no vendor: the real give would answer with offers and close the window.
	window.give_asked.connect(catch_give)
	window._on_store_square("mine", 0)
	window._pending["at"] = 0  # No pack change in a test: the line needs no wait.
	_check(gave == [[body, [911]]], "one click on the dagger hands it back (%s)" % [gave])
	window.set_takes([takes_rows[1]])
	_check(window.foot_shown() == "Handed back the dagger." and not store_view.foot_is_refused(), "the dagger gone from his takes: the foot line says it (%s)" % window.foot_shown())
	window._on_store_square("mine", 1)
	_check(gave.size() == 1 and window.foot_shown() == "Rolf buys that on the Store tab." and store_view.foot_is_refused(),
		"the pelt clicked on Donate: not handed over, it sells on Store (%s | %s)" % [gave, window.foot_shown()])
	window._on_store_tab("store")
	window._on_store_square("mine", 1)
	_check(gave.size() == 2 and gave[1][1] == [912], "one click on the pelt on the Store tab sells it (%s)" % [gave])
	# playtest, 3f88a5766: the herbs "sold" for a row's gold the keeper never paid. The line is said by what happened: the
	# thing gone and no gold after the wait is "Left ... unpaid", not "Sold ...".
	var pelt_gone := stock.duplicate()
	pelt_gone[1] = ""
	World.set_slots(me, pelt_gone)
	window._check_answer()
	_check(window.foot_shown() != "Sold a bear pelt for 3 gold." and not window.foot_shown().begins_with("Sold"),
		"the pelt gone and no gold yet: no sale is claimed at once (%s)" % window.foot_shown())
	window._pending["at"] = Time.get_ticks_msec() - 2100
	window._check_answer()
	_check(window.foot_shown() == BarterPanel.UNPAID_LINE % BarterPanel.thing_words("bear_pelt", true) and window.foot_shown() == "Left the great bear's pelt with the town, unpaid." and not store_view.foot_is_refused(),
		"and after the wait with no gold: it says what happened, left unpaid (%s)" % window.foot_shown())
	World.set_slots(me, stock)
	# And when the gold does come (both paths of the mend): the purse rose says the sale.
	window._on_store_square("mine", 1)
	World.set_slots(me, pelt_gone)
	window.set_purse(window.purse + 3)
	window._check_answer()
	_check(window.foot_shown() == BarterPanel.SOLD_LINE % [BarterPanel.thing_words("bear_pelt", false), 3] and not store_view.foot_is_refused(),
		"the thing gone and the purse up by its price: the sale is said (%s)" % window.foot_shown())
	World.set_slots(me, stock)
	window._on_store_square("mine", 2)
	_check(window.foot_shown() == "Rolf won't take that." and store_view.foot_is_refused(), "a thing he doesn't take: the line says so (%s)" % window.foot_shown())
	# 852 amended (4): a thing arriving in the pack while the window is open (a companion's hand-over, a catch) is not
	# claimed to be refused: his rows say nothing about it yet, so the click asks him again and says nothing.
	window.set_takes([takes_rows[1]])
	window._pending = {}  # No click waits on an answer (the pelt's sale above was never answered in a test).
	window._foot_text = ""
	window._foot_refused = false
	window._rebuild()  # The foot shows what the state says: the old refusal gone.
	var arrived := stock.duplicate()
	arrived[3] = "bear_pelt"
	World.set_slots(me, arrived)
	var refreshes: Array = []
	var catch_refresh := func() -> void: refreshes.append(1)
	window.refresh_asked.connect(catch_refresh)
	window._foot_text = "Sold a bear pelt for 3 gold."  # The last click's line, long since said.
	window._answered_msec = 0
	window._rebuild()
	window._refresh_stale()
	_check(window.foot_shown().is_empty(), "the pack changed under the window: the last sale's line is cleared (%s)" % window.foot_shown())
	_check(window.is_stale(3) and not window.is_stale(2), "the pelt that arrived: his rows are old for that square only")
	window._on_store_square("mine", 3)
	_check(refreshes.size() == 1 and window.foot_shown() == "" and not store_view.foot_is_refused(),
		"a click on the new thing asks him again and claims nothing (%s | %s)" % [refreshes, window.foot_shown()])
	# How often it asks (the coordinator's question): once for a pack that changed and settled, never one per change,
	# no oftener than the gap, and nothing while the window is shut.
	refreshes.clear()
	window._refreshed_at = -100000
	window._changed_since = -1
	window._refresh_sig = ""
	for step: int in 3:
		var moved := stock.duplicate()
		moved[3 + step] = "bear_pelt"
		World.set_slots(me, moved)
		window._refresh_stale()  # Each change starts the settling; none settles within 600 ms of the first.
	_check(refreshes.is_empty(), "three changes inside the settling: no ask (%s)" % [refreshes])
	window._changed_since = Time.get_ticks_msec() - 700
	window._refresh_stale()
	window._refresh_stale()
	_check(refreshes.size() == 1, "the pack settled: one ask, and not again for the same pack (%s)" % [refreshes])
	World.set_slots(me, arrived)
	window._changed_since = Time.get_ticks_msec() - 700
	window._refresh_stale()
	_check(refreshes.size() == 1, "another settled pack inside the gap: no second ask (%s)" % [refreshes])
	window._refreshed_at = -100000
	window._refresh_sig = ""
	window.close()
	World.set_slots(me, stock)
	window._changed_since = Time.get_ticks_msec() - 700
	window._refresh_stale()
	_check(refreshes.size() == 1, "a shut window asks nothing (%s)" % [refreshes])
	window.open(body, "Rolf")
	window.set_person(body, false, true)
	window.show_wares(body, "Rolf", wares, 5)
	window.set_keeper(wares)
	window.set_takes([takes_rows[1]])
	World.set_slots(me, arrived)
	window.set_takes([takes_rows[1], {"uid": 913, "slot": 3, "what": "bear_pelt", "count": 1, "raw": "", "for": {"kind": "maker", "name": "tanning"}, "have": 0, "need": 0, "gold": 3}])
	_check(not window.is_stale(3) and store_view.squares_shown("mine")[3] == "mine 3 3", "his answer lays the square: priced (%s)" % [store_view.squares_shown("mine").slice(0, 4)])
	# A stack that grew (a second perch landing on the first) is as new to his rows as a thing that arrived: the mark
	# of a slot carries its count, so the same thing in more or fewer reads as changed.
	window._slots_seen[3] = str(window._slots_seen[3]).get_slice("#", 0) + "#9"
	_check(window.is_stale(3) and not window.is_stale(0), "a stack of another size than his rows were told for is stale (%s)" % [window._slots_seen[3]])
	window._rebuild()
	_check(store_view.squares_shown("mine")[3] == "mine 3 -1", "a stale square shows no price (%s)" % [store_view.squares_shown("mine")[3]])
	window._note_pack()
	window._rebuild()
	_check(not window.is_stale(3) and store_view.squares_shown("mine")[3] == "mine 3 3", "his next rows lay it right: priced again (%s)" % [store_view.squares_shown("mine")[3]])
	# The keeper's answer was "too far away" (the window opened on the client's own cell, a step ahead of the server's: ui-design's joined run of
	# Hob's window, 11-16, the line still there 15 s on beside him): the window in reach asks him again, once a second at most, and not when it is out
	# of reach or the answer was something else.
	refreshes.clear()
	window._pending = {}
	window.data = {"why": BarterPanel.FAR_WORDS}
	window.near = true
	window._refreshed_at = -100000
	window._refresh_stale()
	_check(refreshes.size() == 1, "an answer of 'too far away' and the window in reach: he is asked again (%s)" % [refreshes])
	window._refresh_stale()
	_check(refreshes.size() == 1, "and not again inside the second (%s)" % [refreshes])
	window._refreshed_at = Time.get_ticks_msec() - BarterPanel.FAR_REASK_MSEC - 1
	window._refresh_stale()
	_check(refreshes.size() == 2, "a second on, again, while the answer stays so (%s)" % [refreshes])
	window.near = false
	window._refreshed_at = -100000
	window._refresh_stale()
	_check(refreshes.size() == 2, "out of reach, he is not asked (%s)" % [refreshes])
	window.near = true
	window.data = {"why": "already in his care"}
	window._refresh_stale()
	_check(refreshes.size() == 2, "another answer, he is not asked (%s)" % [refreshes])
	window.data = {"why": BarterPanel.FAR_WORDS}
	window._refreshed_at = -100000
	window._open = false
	window._refresh_stale()
	window._open = true
	_check(refreshes.size() == 2, "a shut window asks nothing, whatever answer it held (%s)" % [refreshes])
	window.data = {}
	window.refresh_asked.disconnect(catch_refresh)
	World.set_slots(me, stock)
	window.set_takes([])
	window._on_store_tab("donate")
	_check(window.giving and store_view.tabs_shown() == ["store", "donate*", "locker"] and window.foot_shown() == "Rolf takes back what he sold you; you carry none.",
		"nothing he takes back in the pack: the Donate tab is still there and says what he takes (%s | %s)" % [store_view.tabs_shown(), window.foot_shown()])
	window.give_asked.disconnect(catch_give)
	window.give_asked.connect(_main._give_to_person)
	var asked_locker: Array = []
	var catch_locker := func(who: GridEntity) -> void: asked_locker.append(who)
	window.locker_asked.connect(catch_locker)
	window._on_store_tab("locker")
	window.locker_asked.disconnect(catch_locker)
	var ware := {"id": "hob|wares|a", "kind": Offers.WARES, "accept": Offers.WARES, "title": "A knife", "words": "", "cost": 3, "what": {"item": "knife"}}
	_main._on_offers_message({"entity": str(body.get_path()), "speaker": "Rolf", "offers": [ware]})
	_check(not window.is_open(), "his offers right after the Locker tab (his locker line sends them on an older server) leave his store window shut, the locker's row not hidden under it (807 amended (7))")
	_main._locker_asked[body.get_instance_id()] = -1000000
	_main._on_offers_message({"entity": str(body.get_path()), "speaker": "Rolf", "offers": [ware]})
	_check(window.is_open() and window.with == body, "later, his offers open his window again (a greeting is how it opens)")
	window.close()
	_check(asked_locker == [body] and not window.is_open() and not window.pack.suppressed, "the Locker tab: asks for his locker, the store window out of the way, the pack back")
	World.set_slots(me, had_slots, had_uids)
	window.close()
	World.despawn(body)
	body.queue_free()


## 536 amended: a townsperson's asks as rows in their window; a click asks the offer as it reads, a cost over
## the purse is refused in the window, the rows follow the "offers" message.
func _test_resident_asks() -> void:
	print("
== a townsperson's asks as rows (536 amended) ==")
	var panel: BarterPanel = _main.barter_panel
	var me: Player = _main._local_player()
	if panel == null or me == null:
		print("  (no window or no player in this scene: its checks skipped)")
		return
	var offers: Array = [
		{"id": "hob|commission|a", "kind": "commission", "title": "Take the rescue", "words": "Kin held.", "accept": "take", "cost": 0},
		{"id": "hob|give|b", "kind": "give", "title": "Give toward the well", "words": "The well waits.", "accept": "give", "cost": 10},
		{"id": "hob|shop|c", "kind": "shop", "title": "Buy a knife", "words": "A knife.", "accept": "buy", "cost": 5},
		{"id": "hob|wares|d", "kind": "wares", "title": "A hide", "words": "", "accept": "wares", "cost": 3},
		{"id": "hob|rumour|e", "kind": "rumour", "title": "A rumour", "words": "They say.", "accept": "", "cost": 0},
		{"id": "hob|commission|f", "kind": "commission", "title": "Open one", "words": "", "accept": "take", "cost": 0, "open": true}]
	_check(BarterPanel.asks_of(offers, false).map(func(o: Dictionary) -> String: return str(o["title"])) == ["Take the rescue", "Give toward the well", "Buy a knife"]
		and BarterPanel.asks_of(offers, true).size() == 2,
		"asks: the open one, the ware and the words-only one are no rows; a plain buy is one only where the person has no squares")
	# 852 amended (9), first, before Main's window is open (its per-frame reach check would shut it in the frames the layout needs):
	# A window of its own beside Main's (Main's per-frame reach check shuts Main's: the frames the layout needs would end this test's window).
	var own := BarterPanel.new()
	_main.add_child(own)
	await get_tree().process_frame
	own.open(me, "Hob")
	own.set_person(me, true, false)
	own.show_asks(me, offers.slice(0, 2), 7)
	await get_tree().process_frame
	await get_tree().process_frame
	var two_bar: VScrollBar = own._asks_scroll.get_v_scroll_bar()
	_check(not two_bar.visible or two_bar.max_value <= two_bar.page + 0.5, "two asks: the list shows both rows whole, no scrollbar (bar %s, max %.0f, page %.0f)" % [two_bar.visible, two_bar.max_value, two_bar.page])
	own.queue_free()
	var asked: Array = []
	panel.offer_asked.connect(func(id: String, gold: int) -> void: asked.append([id, gold]))
	panel.open(me, "Hob")
	panel.set_person(me, true, false)
	panel.show_asks(me, offers, 7)
	_check(panel.asks_shown() == ["Take the rescue|", "Give toward the town's well|10", "Buy a knife|5"],
		"three rows, a price only where it costs (%s)" % [panel.asks_shown()])
	var rows := panel._asks_box.get_children()
	_check(bool((rows[1] as Control).get_meta("short")) and not bool((rows[2] as Control).get_meta("short")) and not (rows[1] as Button).disabled,
		"a price over the purse is marked short and the row stays clickable")
	(rows[1] as Button).pressed.emit()
	_check(asked.is_empty() and panel.why_shown() == "You need 3 more gold.", "over the purse: refused in the window, nothing sent (%s)" % [panel.why_shown()])
	(panel._asks_box.get_child(0) as Button).pressed.emit()
	(panel._asks_box.get_child(2) as Button).pressed.emit()
	_check(asked == [["hob|commission|a", 0], ["hob|shop|c", 5]] and panel.why_shown().is_empty(),
		"a click asks the offer as it reads: its id and its cost (%s)" % [asked])
	panel.set_near(false)
	asked.clear()
	(panel._asks_box.get_child(0) as Button).pressed.emit()
	_check(asked.is_empty() and panel.why_shown() == BarterPanel.STEP_CLOSER, "out of reach: nothing sent, the window says so")
	panel.set_near(true)
	panel.show_asks(me, offers.slice(0, 1), 7)
	_check(panel.asks_shown() == ["Take the rescue|"], "the rows follow the next \"offers\" message (one taken: gone)")
	# ui-design's rulings (11-11): the price is their UiPrice chip with the coin, and the list shows four rows, the rest scrolling.
	panel.show_asks(me, offers.slice(0, 2), 7)
	var chip: Node = panel._asks_box.get_child(1).get_node_or_null("Price")
	_check(chip is UiPrice and (chip as UiPrice).shown() == "10" and (chip as UiPrice).mode == "gold" and panel._asks_box.get_child(0).get_node_or_null("Price") == null,
		"a priced row carries the UiPrice chip (the coin and the number), a free one none")
	# 852 amended (9): Hob's two asks show whole, unscrolled (the scroll's viewport, its size less the theme's panel margins, holds the rows).
	var many: Array = []
	for i in 6:
		many.append({"id": "hob|commission|m%d" % i, "kind": "commission", "title": "Ask %d" % i, "words": "", "accept": "take", "cost": 0})
	panel.show_asks(me, many, 7)
	await get_tree().process_frame
	var box: VBoxContainer = panel._asks_box
	var one: float = (box.get_child(0) as Control).get_combined_minimum_size().y
	var gap := float(box.get_theme_constant(&"separation"))
	_check(box.get_child_count() == 6 and is_equal_approx(panel._asks_scroll.custom_minimum_size.y, 4.0 * one + 3.0 * gap + panel._asks_scroll.get_theme_stylebox(&"panel").get_minimum_size().y)
		and panel._asks_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and panel._asks_scroll.visible,
		"six asks: the list is four rows and three gaps high, the rest scroll, never sideways (%s)" % [panel._asks_scroll.custom_minimum_size])
	var six_bar: VScrollBar = panel._asks_scroll.get_v_scroll_bar()
	_check(six_bar.visible and six_bar.page >= 4.0 * one + 3.0 * gap - 0.5 and six_bar.max_value > six_bar.page,
		"six asks: four rows show whole, the other two scroll (page %.0f for 4 x %.0f + 3 x %.0f, max %.0f)" % [six_bar.page, one, gap, six_bar.max_value])
	panel.show_asks(me, many.slice(0, 2), 7)
	_check(is_equal_approx(panel._asks_scroll.custom_minimum_size.y, 2.0 * one + gap + panel._asks_scroll.get_theme_stylebox(&"panel").get_minimum_size().y), "two asks: it shrinks to fit")
	panel.show_asks(me, offers.slice(0, 1), 7)
	panel.show_asks(null, offers, 7)
	_check(panel.asks_shown() == ["Take the rescue|"], "another person's offers change nothing")
	var pack_was: bool = _main.pack_panel.shown
	var talk_line: Node = panel._line
	_check(talk_line.get_index() > panel._asks_scroll.get_index(), "the typing line sits below the asks")
	_main.pack_panel.shown = false
	_main.toggle_pack()
	_check(_main.pack_panel.shown and panel.is_open(), "opening the pack opens it beside the docked talk window: both stay (the dock takes no one's place)")
	_main.pack_panel.shown = pack_was
	panel.close()
	_check(panel.asks_shown().is_empty() and panel.why_shown().is_empty() and not panel._asks_box.visible, "closed: no rows, no refusal")
