extends RefCounted
## Jeff's reports checked by play on a released build (playtest, 11-10, the coordinator's standing job), and the look passes. On main
## since TASK 20 (12-04); run on a release from that tag's checkout with main's verify.gd copied in. No suite test loads it. One
## section per report, picked by TOUR_ONLY:
##   folk_day  townsfolk "frozen staring at the wall all day": Umbrage watched at six hours of a normal-speed day
##   deed      deed text "stays faintly on screen": a boar fought, the gains drawn after the banner's time
##   rolf      Rolf's store played as a player who was not told how (see _rolf)
##   fish      fishing played blind, asking Wren first (see _fish)
## Every section logs "VERIFY <section> ..." lines; a verdict line "VERIFY <section> verdict: ..." ends each.

const SQUARE := Vector2i(212, 205)
## Umbrage walked through (folk.gd's spots): the square, its edges, the temple's huts, the store.
const SPOTS := [Vector2i(212, 205), Vector2i(219, 195), Vector2i(196, 190), Vector2i(228, 214), Vector2i(204, 216), Vector2i(212, 218)]
## The day's hours watched, and the real seconds at each (the day runs at its own speed between).
const HOURS := [8, 10, 12, 15, 18, 21]
const WATCH_SECONDS := 240.0
## A resident still this long while facing a cell no one can stand in counts as staring at a wall.
const STARE_SECONDS := 20.0


func run(bot: Node) -> void:
	await bot.until(func() -> bool: return bot.me() != null, 30.0)
	if not bot.expect(bot.me() != null, "joined"):
		return
	match OS.get_environment("TOUR_ONLY"):
		"folk_day":
			await _folk_day(bot)
		"deed":
			await _deed(bot)
		"rolf":
			await _rolf(bot)
		"fish":
			await _fish(bot)
		"rims":
			await _rims(bot)
		"folk_day2":
			await _folk_day2(bot)
		"wren_fish":
			await _wren_fish(bot)
		"locker":
			await _locker(bot)
		"bite_look":
			await _bite_look(bot)
		"pelt":
			await _pelt(bot)
		"crypt":
			await _crypt(bot)
		"loop1":
			await _loop1(bot)
		"town853":
			await _town853(bot)
		"crypt_plain":
			_no_boost = true
			await _crypt(bot)
			bot.log_line("VERIFY plain verdict: no boost; my hp under 60%% %d time(s); companion %s" % [_dips, bot.label(bot.companion()) if bot.companion() != null else "none"])
		"crypt_sword":
			_no_boost = true
			_sword_first = true
			var talk_c: Variant = bot.main.get("talk")
			if talk_c is Node and (talk_c as Node).has_signal("line_added"):
				(talk_c as Node).connect("line_added", _qc_talk.bind(bot, talk_c))
			await _crypt(bot)
			bot.log_line("VERIFY crypt told (joined): %d lines drawn in the talk box: %s" % [_qc_lines.size(), _qc_lines.map(func(x: Array) -> String: return str(x[1]))])
			bot.log_line("VERIFY sword verdict: no boost, Rolf's sword (stand-in 50 g); my hp under 60%% %d time(s); mortally wounded %d time(s); companion %s" % [_dips, bot.told.filter(func(l: Dictionary) -> bool: return "mortally wounded" in str(l["text"])).size(), bot.label(bot.companion()) if bot.companion() != null else "none"])
		"follow":
			await _follow(bot)
		"store212":
			await _store212(bot)
		"temple212":
			await _temple212(bot)
		"carry1":
			await _carry1(bot)
		"carry2":
			await _carry2(bot)
		"qcard":
			await _qcard(bot)
		"pondask":
			await _pondask(bot)
		"windows212":
			await _windows212(bot)
		"rodback":
			await _rodback(bot)
		"shieldA":
			await _shield213(bot, "barrow")
		"shieldB":
			await _shield213(bot, "draugr")
		"save0":
			bot.log_line("VERIFY save0: a world made here, to be stopped and saved (%s at %s)" % [bot.zone(), bot.cell()])
			await bot.seconds(20.0)
		"ea118":
			await _ea118(bot)
		"carryA":
			await _carryA(bot)
		"carryB":
			await _carryB(bot)
		"sword887":
			await _sword887(bot)
		"campbed":
			await _campbed(bot)
		"longburst":
			await _longburst(bot)
		"compreturn":
			await _compreturn(bot)
		"compahead":
			await _compahead(bot)
		"circle":
			await _circle(bot)
		"lookplate":
			await _lookplate(bot)
		"lookplate_fight":
			await _lookplate_fight(bot)
		"lookplate_kneel":
			await _lookplate_kneel(bot)
		"fall912":
			await _fall912(bot)
		"knight2":
			await _knight2(bot)
		"draugrwall":
			await _draugrwall(bot)
		"draugrwall_plate":
			await _draugrwall(bot, ["plate"])
		"drhall":
			await _drhall(bot)
		"bossbar":
			await _bossbar(bot)
		"bossbar_window":
			await _bossbar(bot, true)
		"dock802":
			await _dock802(bot)
		"packwin":
			await _packwin(bot)
		"agnescol":
			await _agnescol(bot)
		"lookossuary":
			await _lookossuary(bot)
		"fade623":
			await _fade623(bot)
		"fill623":
			await _fill623(bot)
		"drips":
			await _drips(bot)
		"friend_down_alone":
			await _friend_down(bot, false)
		"friend_down_blessed":
			await _friend_down(bot, true)
		"buyaway":
			await _buyaway(bot)
		"farmer":
			await _farmer(bot)
		"farmer_ledger":
			await _farmer(bot, 4)
		"shade":
			await _shade_cross(bot)
		"tufts":
			await _tufts(bot)
		"huntwork":
			await _huntwork(bot)
		"rob899":
			await _rob899(bot)
		"rob806":
			await _rob806(bot)
		"axeready":
			await _axeready(bot)
		"arrows619":
			await _arrows619(bot)
		"leaver613":
			await _leaver613(bot)
		"sought613":
			await _sought613(bot)
		"axeready_axe":
			await _axeready(bot, true)
		"axeready_axe_row":
			_ar_row = true
			await _axeready(bot, true)
		"pond":
			await _pond(bot)
		"longland":
			await _longland(bot)
		"narrate427":
			await _narrate427(bot)
		"lookcrouch_open":
			await _lookcrouch(bot, true)
		"lookkinds", "lookfoe":
			await _lookkinds(bot, OS.get_environment("TOUR_ONLY") == "lookkinds")
		"rescue613":
			await _rescue613(bot)
		"asked5":
			await _asked5(bot)
		"flank_around_stay":
			_fk_stay = true
			await _flank891(bot, "flankAround")
		"flankR", "flankA", "flankT", "flank_r", "flank_a", "flank_t", "flank_around":  # The lower-case names for the laptops (remote_shot takes a-z, 0-9 and _).
			await _flank891(bot, {"flank_r": "flankR", "flank_a": "flankA", "flank_t": "flankT", "flank_around": "flankAround"}.get(OS.get_environment("TOUR_ONLY"), OS.get_environment("TOUR_ONLY")))
		"pile619":
			await _pile619(bot)
		"routetravel":
			await _routetravel(bot)
		"camp523":
			await _camp523(bot)
		"linkdoor":
			await _linkdoor(bot)
		"perch901":
			await _perch901(bot)
		"kitfight":
			await _kitfight(bot)
		"looklamp":
			await _looklamp(bot)
		"lookbind":
			await _lookbind(bot)
		"lookwalk":
			await _lookwalk(bot)
		"standstill":
			await _standstill(bot)
		"standstill2":
			await _standstill2(bot)
		"standstill3":
			await _standstill3(bot)
		"pace243":
			await _pace243(bot)
		"look243":
			await _look243(bot)
		"chase699":
			await _chase699(bot)
		"chasebent":
			await _chasebent(bot)
		"pedlar711":
			await _pedlar711(bot)
		"mugdoor":
			await _mugdoor(bot)
		"mugside":
			await _mugside(bot)
		"crypt666":
			await _crypt666(bot)
		"trail41":
			await _trail41(bot)
		"dig41":
			await _dig41(bot)
		"lamp41":
			await _lamp41(bot)
		"lookfoes41":
			await _lookfoes41(bot)
		"lookcrouch":
			await _lookcrouch(bot)
		"duelAcC", "duelAcW", "duelArC", "duelArW", "duelFcC", "duelFcW", "duelFrC", "duelFrW":
			_du_tag = OS.get_environment("TOUR_ONLY")
			_du_weapon = "battle_axe" if OS.get_environment("TOUR_ONLY").begins_with("duelA") else ""
			_du_reader = OS.get_environment("TOUR_ONLY").substr(5, 1) == "r"
			_du_walk = OS.get_environment("TOUR_ONLY").ends_with("W")
			await _duel874(bot)
		"windows2":
			await _windows2(bot)
		"pondbeast":
			await _pondbeast(bot)
		"stance877":
			await _stance877(bot)
		"bundle870":
			await _bundle870(bot)
		"kept3":
			await _kept3(bot)
		"storearrive":
			await _storearrive(bot)
		"door864":
			await _door864(bot)
		"storeboth":
			await _storeboth(bot)
		"fallcheck":
			await _fallcheck(bot)
		"fightlock":
			await _fightlock(bot)
		"fallwild":
			await _fallwild(bot)
		"linkpass":
			await _linkpass(bot)
		"hudplace":
			await _hudplace(bot)
		"dusk882":
			await _dusk882(bot)
		"greypack":
			await _greypack(bot)
		"bearcave":
			await _bearcave(bot)
		"bearhome":
			await _bearhome(bot)
		"greylunge":
			await _greylunge(bot)
		"smoke710":
			await _smoke710(bot)
		"dgB1":
			await _dgb1(bot)
		"dgB2":
			await _dgb2(bot)
		"dgB3":
			await _dgb3(bot)
		"pondrod":
			await _pondrod(bot)
		"pondearly":
			_pr_wait = 6.0
			await _pondrod(bot)
		"wanttold":
			await _wanttold(bot)
		"settle917":
			await _settle917(bot)
		"windcheck":
			await _windcheck(bot)
		"look":
			await _look_pass(bot)
		"look229":
			await _look229(bot)
		"lookfallin":
			await _lookfallin(bot)
		"comp_fish":
			await _comp_fish(bot)
		"rout":
			await _rout(bot)
		"crypt_refuse":
			_refuse = true
			await _crypt(bot)
		"crypt_again":
			_refuse = true
			_refuse_again = true
			await _crypt(bot)
		"chest":
			await _chest_open(bot)
		"digy", "digno", "diglapse":
			await _dig950(bot, OS.get_environment("TOUR_ONLY").substr(3))
		_:
			bot.log_line("VERIFY: no section named (TOUR_ONLY=folk_day|deed|rolf|fish)")


# --- townsfolk facing walls ------------------------------------------------------------------------------------------------

func _folk_day(bot: Node) -> void:
	var people := {}  # name -> {tile, since, wall_since, seen, wall_seen, longest, longest_at, longest_tile, activity}
	var t_start: int = bot.now_msec()
	for hour: int in HOURS:
		bot.log_line("VERIFY folk_day hour %d: %s" % [hour, await bot.admin("hour %d" % hour)])
		var until: int = bot.now_msec() + int(WATCH_SECONDS * 1000.0)
		var i := 0
		while bot.now_msec() < until:
			var spot: Vector2i = SPOTS[i % SPOTS.size()]
			i += 1
			await bot.walk_to(spot, 2, 40.0)
			var stay: int = bot.now_msec() + 25000
			while bot.now_msec() < stay and bot.now_msec() < until:
				_sample_folk(bot, people, hour)
				await bot.seconds(1.0)
		_close_spells(bot, people)
	var starers: Array = []
	for n: String in people:
		var p: Dictionary = people[n]
		bot.log_line("VERIFY folk_day person %s: seen %d s, still facing a wall %d s, longest such spell %.0f s (at hour %s, at %s, %s)" % [
			n, p["seen"], p["wall_seen"], p["longest"], p["longest_at"], p["longest_tile"], p["longest_activity"]])
		if float(p["longest"]) >= STARE_SECONDS:
			starers.append("%s %.0f s at %s (hour %s, %s)" % [n, p["longest"], p["longest_tile"], p["longest_at"], p["longest_activity"]])
	bot.log_line("VERIFY folk_day verdict: %d residents seen over %.0f min; %d stood still facing a wall %d s or more: %s" % [
		people.size(), (bot.now_msec() - t_start) / 60000.0, starers.size(), int(STARE_SECONDS), "; ".join(starers) if not starers.is_empty() else "none"])


func _sample_folk(bot: Node, people: Dictionary, hour: int) -> void:
	var now: int = bot.now_msec()
	for e: GridEntity in bot.seen():
		if not (e is Resident) or not e.spawned:
			continue
		var n: String = bot.label(e)
		var activity := str(e.get("activity"))
		if not people.has(n):
			people[n] = {"tile": e.tile, "since": now, "wall_since": -1, "seen": 0, "wall_seen": 0, "longest": 0.0, "longest_at": "-",
				"longest_tile": "-", "longest_activity": "-", "last": now}
		var p: Dictionary = people[n]
		if now - int(p["last"]) > 3000:  # Out of view a while: a new watch of him.
			_end_spell(p, now)
			p["since"] = now
			p["tile"] = e.tile
		p["last"] = now
		p["seen"] = int(p["seen"]) + 1
		if e.tile != p["tile"]:
			_end_spell(p, now)
			p["tile"] = e.tile
			p["since"] = now
		var ahead: Vector2i = e.tile + e.facing
		var asleep := "sleep" in activity.to_lower() or "bed" in activity.to_lower()
		var walled := not asleep and not World.is_walkable(ahead)
		if walled:
			p["wall_seen"] = int(p["wall_seen"]) + 1
			if int(p["wall_since"]) < 0:
				p["wall_since"] = now
				p["wall_hour"] = hour
				p["wall_activity"] = activity
		else:
			_end_spell(p, now)


func _end_spell(p: Dictionary, now: int) -> void:
	if int(p["wall_since"]) >= 0:
		var spell := (now - int(p["wall_since"])) / 1000.0
		if spell > float(p["longest"]):
			p["longest"] = spell
			p["longest_at"] = p.get("wall_hour", "-")
			p["longest_tile"] = str(p["tile"])
			p["longest_activity"] = p.get("wall_activity", "-")
	p["wall_since"] = -1


func _close_spells(bot: Node, people: Dictionary) -> void:
	for n: String in people:
		_end_spell(people[n], bot.now_msec())


# --- deed text --------------------------------------------------------------------------------------------------------------

## A boar (--test-foe=boar,sword,1) fought; when its deed's banner and floats are done, the gains must draw nothing more.
## (The agent's reading of 804 amended (16): before, the canvas kept its last frame at a few percent alpha; the lists empty,
## the last draw still had items.)
func _deed(bot: Node) -> void:
	var g: Node = bot.main.gains
	var last := {"n": -1, "draws": 0}
	g.draw.connect(func() -> void:
		last["n"] = g.floats.size() + int(g.banner_shown() != "")
		last["draws"] = int(last["draws"]) + 1)
	var deeds: Array = []
	g.logged.connect(func() -> void:
		var line: Dictionary = g.lines.back()
		bot.log_line("VERIFY deed GAIN %s [%s] track %s" % [line["text"], line["words"], line["track"]])
		if line["track"] == "deed":
			deeds.append(bot.now_msec()))
	await bot.admin("hour 10")
	await bot.until(func() -> bool: return World.get_entities().any(func(e: GridEntity) -> bool: return String(e.name) == "Foe"), 15.0)
	var foe: GridEntity = bot.find("Foe")
	if not bot.expect(foe != null, "a boar beside me"):
		bot.log_line("VERIFY deed verdict: can't judge (no boar to fight)")
		return
	var result: String = await bot.fight(foe, 120.0)
	bot.log_line("VERIFY deed fight: %s" % result)
	var got: bool = await bot.until(func() -> bool: return not deeds.is_empty(), 20.0)
	if not got:
		bot.log_line("VERIFY deed verdict: can't judge (no deed paid after the fight)")
		return
	var shown_at: int = deeds[0]
	var empty: bool = await bot.until(func() -> bool: return g.floats.is_empty() and g.waiting.is_empty() and g.banners.is_empty() and g.banner_shown() == "", 30.0)
	var draws0 := int(last["draws"])
	await bot.frames(5)
	await bot.seconds(2.0)
	var drawn: Variant = g.get("drawn")
	bot.log_line("VERIFY deed after %.1f s: lists empty %s; draws since %d; last draw had %d items; gains.drawn %s" % [
		(bot.now_msec() - shown_at) / 1000.0, empty, int(last["draws"]) - draws0, int(last["n"]), str(drawn)])
	var gone: bool = empty and int(last["n"]) == 0 and (drawn == null or int(drawn) == 0)
	bot.expect(gone, "the deed's text is gone once its time is up", "last draw %d items, drawn %s" % [int(last["n"]), str(drawn)])
	bot.log_line("VERIFY deed verdict: %s" % ("seen fixed: nothing is drawn once the banner's time is up (last draw 0 items)" if gone
		else "still there: the last frame drawn still held %d items after the lists emptied" % int(last["n"])))


# --- Rolf and fishing: filled in from the v0.1.210 reading (playtest, 11-10 eve) ---------------------------------------------

const STALL := Vector2i(212, 203)
## Each step's result: "ok" (worked, the window said so), "guess" (worked after a try the window didn't point to), "fail".
var _steps := {}
var _since := 0


func _step(bot: Node, name: String, how: String, detail: String) -> void:
	_steps[name] = "%s (%s)" % [how, detail]
	bot.log_line("VERIFY rolf step %s: %s: %s" % [name, how.to_upper(), detail])


func _guess(bot: Node, what: String) -> void:
	bot.log_line("VERIFY GUESS: %s" % what)


## Everything a player would read at this moment: the window's face, the pack, the purse, what was told since the last look.
func _look(bot: Node, when: String) -> void:
	var bp: BarterPanel = bot.main.barter_panel
	var tab: Button = bp.get("_give_tab")
	var told: Array = bot.told_since(_since).map(func(l: Dictionary) -> String: return "\"%s\"" % l["text"])
	var heard: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= _since).map(func(l: Dictionary) -> String: return "%s: \"%s\"" % [l["speaker"], l["text"]])
	_since = bot.now_msec()
	bot.log_line("VERIFY look %s: open %s, title \"%s\", button \"%s\"%s, why \"%s\", foot \"%s\", hover \"%s\", give tab %s, locker button %s" % [when,
		bp.is_open(), bp.title_shown(), bp.button_shown(), " (dim)" if bp._button.disabled else "", bp.why_shown(), bp.foot_shown(), bp.hover_shown(),
		("\"%s\" %s" % [tab.text, "on" if tab.button_pressed else "off"]) if tab != null and tab.is_visible_in_tree() else "hidden",
		"shown" if bp.keeper_buttons()[0] else "hidden"])
	bot.log_line("VERIFY look %s: squares %s" % [when, bp.boxes_shown()])
	bot.log_line("VERIFY look %s: window texts %s" % [when, bot.texts(bp)])
	bot.log_line("VERIFY look %s: pack %s, gold %d; told %s; heard %s" % [when, bot.me().slots, int(bot.main.gold), told, heard])


func _slot_of(bot: Node, part: String) -> int:
	var slots: Array = bot.me().slots
	for i in slots.size():
		if part in str(slots[i]):
			return i
	return -1


func _open_rolf(bot: Node) -> GridEntity:
	var bp: BarterPanel = bot.main.barter_panel
	await bot.walk_to(STALL, 2, 120.0)
	await bot.until(func() -> bool: return _find_person(bot, "Rolf") != null, 20.0)
	var rolf := _find_person(bot, "Rolf")
	if rolf == null:
		return null
	await bot.walk_to(rolf.tile, 1, 40.0)
	if not bp.is_open():
		await bot.click(rolf.tile)
		await bot.until(func() -> bool: return bp.is_open(), 6.0)
	await bot.seconds(1.5)
	return rolf


func _find_person(bot: Node, person: String) -> GridEntity:
	for e: GridEntity in bot.seen():
		if e is Resident and str(e.get("person")) == person:
			return e
	return null


## Rolf's store as a player who was not told how (Jeff, 11-10: "rolfs store UI confusing bordering on non functional"): buy a
## rod, sell a pelt, open the locker, hand back starter gear. Each step only by what the window shows; a try it didn't point
## to is logged "GUESS"; each step ends OK, GUESS or FAIL. Headless: no stills (the windows need clearance).
func _rolf(bot: Node) -> void:
	var bp: BarterPanel = bot.main.barter_panel
	await bot.admin("hour 10")
	var start_slots: Array = bot.me().slots.duplicate()
	bot.log_line("VERIFY rolf start: pack %s, gold %d" % [start_slots, int(bot.main.gold)])
	_since = bot.now_msec()
	var rolf := await _open_rolf(bot)
	if not bot.expect(rolf != null, "Rolf at his stall"):
		bot.log_line("VERIFY rolf verdict: can't judge (no Rolf at his stall)")
		return
	_look(bot, "Rolf clicked")
	if not bp.is_open():
		_step(bot, "open", "fail", "a click on Rolf opened no window")
		bot.log_line("VERIFY rolf verdict: FAIL at the first step (no window)")
		return
	_step(bot, "open", "ok", "a click on Rolf opens \"%s\"" % bp.title_shown())
	# 1. Buy a rod: a square whose name says rod.
	var rod := ""
	for w: Dictionary in bp.wares:
		var words := bp.box_words("ware", w.get("id"))
		bot.log_line("VERIFY rolf ware %s: square says \"%s\", %s g" % [w.get("id"), words, w.get("cost")])
		if rod.is_empty() and ("rod" in words.to_lower() or "fish" in words.to_lower()):
			rod = str(w.get("id"))
	if rod.is_empty():
		_step(bot, "buy rod", "fail", "no square's name says rod or fishing")
	else:
		var gold0 := int(bot.main.gold)
		bp.click_box("ware", rod)
		await bot.frames(3)
		_look(bot, "the rod's square clicked")
		var label := bp.button_shown()
		if bp._button.disabled or not label.begins_with("Buy"):
			_step(bot, "buy rod (first try)", "fail", "button \"%s\" dim %s, why \"%s\" (gold %d)" % [label, bp._button.disabled, bp.why_shown(), gold0])
			if int(bot.main.gold) < 5:
				bot.log_line("VERIFY rolf: purse short; 10 gold given by the admin (a player would sell first)")
				await bot.admin("gold Tourbot 10 tour")
				await bot.seconds(1.5)
				if not bp._is_picked("ware", rod):
					bp.click_box("ware", rod)
				await bot.frames(3)
				_look(bot, "with 10 gold, the rod picked")
				label = bp.button_shown()
		if not bp._button.disabled and label.begins_with("Buy"):
			bot.log_line("press \"%s\" (the store window's button)" % label)
			bp._button.pressed.emit()
			var got: bool = await bot.until(func() -> bool: return _slot_of(bot, "rod") >= 0, 6.0)
			await bot.seconds(1.0)
			_look(bot, "after Buy")
			_step(bot, "buy rod", "ok" if got else "fail", "pressed \"%s\": rod in slot %d, gold %d -> %d" % [label, _slot_of(bot, "rod"), gold0, int(bot.main.gold)])
		elif not _steps.has("buy rod"):
			_step(bot, "buy rod", "fail", "the button never offered Buy: \"%s\", why \"%s\"" % [label, bp.why_shown()])
	# 2. Sell a pelt (handed by the admin: a player would have skinned a hill cat).
	await bot.admin("give Tourbot hill_cat_pelt")
	await bot.until(func() -> bool: return _slot_of(bot, "pelt") >= 0, 5.0)
	await bot.seconds(1.5)
	var pelt := _slot_of(bot, "pelt")
	_look(bot, "a pelt in my pack, the window still open")
	if pelt < 0:
		_step(bot, "sell pelt", "fail", "no pelt reached my pack (admin give)")
	else:
		var tab: Button = bp.get("_give_tab")
		var gold1 := int(bot.main.gold)
		# The plain try first: a click on the pelt's square in the pack.
		bp._select_mine(true, pelt)
		await bot.frames(3)
		_look(bot, "the pelt's pack square clicked")
		var how := "ok"
		if bp.gift.is_empty() and bp.give.is_empty():
			if tab != null and tab.is_visible_in_tree() and not tab.button_pressed:
				_guess(bot, "the pelt's click picked nothing; pressing the tab \"%s\" beside his name" % tab.text)
				how = "guess"
				tab.button_pressed = true
				await bot.frames(3)
				bp._select_mine(true, pelt)
				await bot.frames(3)
				_look(bot, "the tab on, the pelt clicked again")
			elif tab == null or not tab.is_visible_in_tree():
				bot.log_line("VERIFY rolf: no Sell/Donate tab shown; Rolf takes %s" % [bp.takes])
		var label := bp.button_shown()
		if not bp._button.disabled and (label.begins_with("Sell") or label.begins_with("Donate")):
			bot.log_line("press \"%s\" (the store window's button)" % label)
			bp._button.pressed.emit()
			var gone: bool = await bot.until(func() -> bool: return _slot_of(bot, "pelt") < 0, 6.0)
			await bot.seconds(1.0)
			_look(bot, "after %s" % label)
			_step(bot, "sell pelt", how if gone and int(bot.main.gold) > gold1 else "fail", "pressed \"%s\": pelt gone %s, gold %d -> %d" % [label, gone, gold1, int(bot.main.gold)])
		else:
			_step(bot, "sell pelt", "fail", "button \"%s\" dim %s, why \"%s\"; takes %s" % [label, bp._button.disabled, bp.why_shown(), bp.takes])
			await _pelt_elsewhere(bot, pelt)
	# 3. The locker.
	if not bp.is_open():
		await _open_rolf(bot)
	_look(bot, "before the locker")
	if bot.press("Open locker", bp):
		for i in 8:
			await bot.seconds(1.0)
			var lockers: Array = World.get_entities().filter(func(e: GridEntity) -> bool: return e is Locker)
			bot.log_line("VERIFY rolf locker %d s: client Lockers %s; pack beside %s; Client3D %s" % [i + 1, lockers.map(func(e: GridEntity) -> String:
				return "%s at %s spawned %s opened %d" % [e.name, e.tile, e.spawned, int(e.get("opened"))]), str(bot.main.pack_panel.get("other")), bot.main.get("_client3d") != null])
			if bot.main.pack_panel.get("other") is Locker:
				break
		var other: Variant = bot.main.pack_panel.get("other")
		var open: bool = other is Locker
		bot.log_line("VERIFY rolf locker: pack window shown %s, beside it %s, its title \"%s\"; texts %s" % [bot.main.pack_panel.visible,
			str(other.name) if other is Node else "nothing", bot.main.pack_panel.title_shown(false), bot.texts(bot.main.pack_panel)])
		_look(bot, "after Open locker")
		_step(bot, "locker", "ok" if open else "fail", "Open locker pressed: a locker beside the pack %s" % open)
	else:
		_step(bot, "locker", "fail", "no Open locker button (buttons %s)" % [bot.buttons(bp).map(func(b: Dictionary) -> String: return str(b["text"]))])
	# 4. Hand back starter gear: one of the things I joined with, not the rod.
	var gear := -1
	for i in start_slots.size():
		if not str(start_slots[i]).is_empty() and i < bot.me().slots.size() and bot.me().slots[i] == start_slots[i]:
			gear = i
			break
	if gear < 0:
		_step(bot, "hand back gear", "fail", "no starter gear left in the pack")
	else:
		var what := str(bot.me().slots[gear])
		var other: Variant = bot.main.pack_panel.get("other")
		var tried := []
		# With the locker open, the pack's own double-click (deposit) is what the pack does; with Rolf's Give, a pick and Donate.
		if not bp.is_open():
			await _open_rolf(bot)
		bp._select_mine(true, gear)
		await bot.frames(3)
		_look(bot, "starter %s clicked (slot %d)" % [what, gear])
		var label := bp.button_shown()
		if not bp._button.disabled and (label.begins_with("Donate") or label.begins_with("Sell") or label.begins_with("Give")):
			tried.append("click + \"%s\"" % label)
			bp._button.pressed.emit()
			await bot.seconds(2.0)
		else:
			var tab: Button = bp.get("_give_tab")
			if tab != null and tab.is_visible_in_tree() and not tab.button_pressed:
				_guess(bot, "the gear's click picked nothing; the tab \"%s\" pressed" % tab.text)
				tab.button_pressed = true
				await bot.frames(3)
				bp._select_mine(true, gear)
				await bot.frames(3)
				_look(bot, "the tab on, starter %s clicked" % what)
				label = bp.button_shown()
				if not bp._button.disabled and not label.begins_with("Buy"):
					tried.append("tab + click + \"%s\"" % label)
					bp._button.pressed.emit()
					await bot.seconds(2.0)
		if bot.me().slots[gear] == what and other is Locker:
			_guess(bot, "nothing in Rolf's window took it; double-clicked it with the locker open")
			tried.append("double-click with the locker open: %s" % bot.main.pack_double_click(true, gear))
			await bot.seconds(2.0)
		_look(bot, "after handing back %s" % what)
		var left: bool = bot.me().slots[gear] != what
		_step(bot, "hand back gear", ("ok" if tried.size() == 1 and not "tab" in str(tried) else "guess") if left else "fail",
			"%s from slot %d: tried %s; gone from the pack %s" % [what, gear, tried, left])
	var fails := _steps.keys().filter(func(k: String) -> bool: return str(_steps[k]).begins_with("fail"))
	var guesses := _steps.keys().filter(func(k: String) -> bool: return str(_steps[k]).begins_with("guess"))
	bot.log_line("VERIFY rolf verdict: %s; fails %s; guesses %s; steps %s" % ["works blind" if fails.is_empty() and guesses.is_empty() else "NOT working blind",
		fails, guesses, _steps])


# --- fishing, blind --------------------------------------------------------------------------------------------------------

## Fishing as a player who was not told how (Jeff, 11-10: "fishing still doesn't work even though its in the release notes
## again"): listen to Wren, ask her, get a rod at Rolf, go to the Reed Pond, and try what a player tries in turn: a click on
## the water, E at the water, then the rod's square (right-click). "Works if you know X" is a FAIL.
func _fish(bot: Node) -> void:
	await bot.admin("hour 9")
	_since = bot.now_msec()
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var wren: GridEntity = bot.companion()
	bot.log_line("VERIFY fish: companion %s" % (bot.label(wren) if wren != null else "none"))
	# 1. What the screen says about fishing at all, and Wren unprompted for 90 s.
	await bot.seconds(90.0)
	var hint: Array = bot.texts().filter(func(t: String) -> bool: return "fish" in t.to_lower() or "rod" in t.to_lower())
	var hers: Array = bot.told_since(_since, "fish")
	hers.append_array(bot.heard.filter(func(l: Dictionary) -> bool: return "fish" in str(l["text"]).to_lower()))
	bot.log_line("VERIFY fish unprompted: on screen %s; her fishing lines %s" % [hint, hers.map(func(l: Dictionary) -> String: return "\"%s\"" % l["text"])])
	# 2. Asked, no rod.
	_guess(bot, "typed \"Let's go fishing.\" to her (nothing on screen offers it)")
	var asked: int = bot.now_msec()
	bot.main._send_chat("Let's go fishing.")
	await bot.seconds(8.0)
	_say_since(bot, asked, "asked, no rod")
	# 3. A rod at Rolf.
	await bot.admin("gold Tourbot 10 tour")
	var rolf := await _open_rolf(bot)
	var bp: BarterPanel = bot.main.barter_panel
	if rolf != null and bp.is_open():
		for w: Dictionary in bp.wares:
			if "rod" in bp.box_words("ware", w.get("id")).to_lower():
				bp.click_box("ware", w.get("id"))
				await bot.frames(3)
				if not bp._button.disabled and bp.button_shown().begins_with("Buy"):
					bp._button.pressed.emit()
				break
		await bot.until(func() -> bool: return _slot_of(bot, "rod") >= 0, 6.0)
		await bot.key(KEY_ESCAPE)
	var rod := _slot_of(bot, "rod")
	bot.log_line("VERIFY fish rod: in slot %d (%s); the rod's own words %s" % [rod, "in hand" if rod in [4, 5] else "in the pack", Items.def("fishing_rod")])
	if rod < 0:
		bot.log_line("VERIFY fish verdict: can't judge (no rod bought)")
		return
	asked = bot.now_msec()
	bot.main._send_chat("Let's go fishing.")
	await bot.seconds(8.0)
	_say_since(bot, asked, "asked, rod in my hand")
	# 4. The pond: a dry cell beside its water (walked there by the admin; a player would have to find it).
	var water := Vector2i(-1, -1)
	var stand := Vector2i(-1, -1)
	for y in range(124, 108, -1):
		for x in range(22, 42):
			var c := Vector2i(x, y)
			if World.is_water(c) and stand.x < 0:
				for d: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(-1, 1), Vector2i(1, 1)]:
					if not World.is_water(c + d) and World.is_walkable(c + d):
						water = c
						stand = c + d
						break
	if stand.x < 0:
		bot.log_line("VERIFY fish verdict: can't judge (no pond cell found near (31,118))")
		return
	bot.log_line("VERIFY fish pond: standing %s beside water %s (moved by the admin)" % [stand, water])
	await bot.admin("move Tourbot %d %d" % [stand.x, stand.y])
	await bot.seconds(4.0)
	await bot.walk_to(stand, 0, 15.0)
	await bot.seconds(4.0)
	var tries := []
	# 5a. A click on the water.
	_since = bot.now_msec()
	await bot.click(water)
	await bot.seconds(4.0)
	tries.append(await _cast_seen(bot, "left click on the water"))
	# 5b. E at the water.
	if not tries.back().begins_with("cast"):
		await bot.walk_to(stand, 0, 10.0)
		await bot.key(KEY_E, water)
		await bot.seconds(4.0)
		tries.append(await _cast_seen(bot, "E at the water"))
	# 5c. The rod's square (right-click, use_slot).
	if not tries.back().begins_with("cast"):
		await bot.walk_to(stand, 0, 10.0)
		_guess(bot, "right-clicked the rod's square (a click and E on the water did nothing)")
		bot.main.use_slot(_slot_of(bot, "rod"))
		await bot.seconds(2.0)
		tries.append(await _cast_seen(bot, "right-click on the rod's square"))
	var cast := tries.filter(func(t: String) -> bool: return t.begins_with("cast")).size() > 0
	_say_since(bot, asked, "at the pond")
	bot.log_line("VERIFY fish verdict: %s; tries %s; a fish in the pack %s" % [
		"works blind" if cast and tries.size() == 1 else ("works only if you know the right-click" if cast else "NO cast by any try"), tries, bot.me().slots.has("fish")])
	await _three_casts(bot, stand)


func _say_since(bot: Node, since: int, when: String) -> void:
	var told: Array = bot.told_since(since).map(func(l: Dictionary) -> String: return "\"%s\"" % l["text"])
	var heard: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since).map(func(l: Dictionary) -> String: return "%s: \"%s\"" % [l["speaker"], l["text"]])
	var wren: GridEntity = bot.companion()
	bot.log_line("VERIFY fish %s: told %s; heard %s; Wren at %s, %s" % [when, told, heard, str(wren.tile) if wren != null else "-", str(wren.get("fishing")) if wren != null else "-"])


## What one try did: "cast ... landed|missed|..." (followed till it ends, 60 s most) or "nothing: <lines told>".
func _cast_seen(bot: Node, how: String) -> String:
	var states := []
	var until: int = bot.now_msec() + 60000
	while bot.now_msec() < until:
		var s := str(bot.me().fishing.get("state", "")) if bot.me().fishing is Dictionary else ""
		if not s.is_empty() and (states.is_empty() or states.back() != s):
			states.append(s)
		if states.is_empty() and bot.now_msec() > until - 54000:
			break
		if s in ["landed", "missed"] or (not states.is_empty() and s.is_empty()):
			break
		await bot.seconds(0.5)
	var told: Array = bot.told_since(_since).map(func(l: Dictionary) -> String: return "\"%s\"" % l["text"])
	_since = bot.now_msec()
	var out := ("cast %s" % " -> ".join(states)) if not states.is_empty() else "nothing"
	bot.log_line("VERIFY fish try %s: %s; told %s; server %s" % [how, out, told, bot.server_lines("fish: ").slice(-3)])
	return "%s (%s; told %s)" % [out, how, told]


# --- the castle cliff (maps, 11-10: Jeff 11-01 "the castle zone falls down a cliff at the zone line") ------------------------

## Ground heights, as the client draws them, along the foothills' north edge (x 96..160, y -2..4) and the castle's rim
## (x 0 and 31 for y 0..23, y 0 for x 0..31, each with the cell outside it), each cell with its zone's world_plane height.
## One file per zone (rims_<zone>.log): cell, world cell, drawn ground m, world m (ground + plane), elevation m, level, walkable.
## A step of more than 1 m to a neighbour logged "VERIFY rims DROP".
func _rims(bot: Node) -> void:
	var plane: Dictionary = Level.world_plane()
	var foot: Array[Vector2i] = []
	for y in range(-2, 5):
		for x in range(96, 161):
			foot.append(Vector2i(x, y))
	var castle: Array[Vector2i] = []
	for y in range(-1, 25):
		for x: int in [-1, 0, 1, 30, 31, 32]:
			castle.append(Vector2i(x, y))
	for x in range(-1, 33):
		for y: int in [-1, 0, 1]:
			if not Vector2i(x, y) in castle:
				castle.append(Vector2i(x, y))
	var drops := 0
	for zone: String in ["foothills", "castle"]:
		bot.log_line("VERIFY rims go %s: %s" % [zone, await bot.admin("go %s Tourbot" % zone)])
		await bot.until(func() -> bool: return bot.zone() == zone, 30.0)
		await bot.seconds(8.0)
		if not bot.expect(bot.zone() == zone, "in %s" % zone):
			continue
		var view: Node = bot.main.get("_client3d")
		var lift := float(plane.get("zones", {}).get(zone, {}).get("height", 0.0))
		var origin: Vector2i = plane.get("zones", {}).get(zone, {}).get("origin", Vector2i.ZERO)
		var cells: Array[Vector2i] = foot if zone == "foothills" else castle
		var drawn := {}
		var rows := PackedStringArray(["cell\tworld\tdrawn_m\tworld_m\televation_m\tlevel\twalkable"])
		for c: Vector2i in cells:
			var g: float = view.call("_ground_height", Vector2(c)) if view != null else NAN
			drawn[c] = g
			rows.append("%s\t%s\t%.2f\t%.2f\t%.2f\t%d\t%s" % [c, origin + c, g, g + lift, World.elevation_at(c), World.height_at(c), World.is_walkable(c)])
		for c: Vector2i in cells:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if drawn.has(c + d) and absf(float(drawn[c]) - float(drawn[c + d])) > 1.0:
					drops += 1
					bot.log_line("VERIFY rims DROP %s: %s %.2f m -> %s %.2f m (world %.2f -> %.2f)" % [zone, c, drawn[c], c + d, drawn[c + d],
						float(drawn[c]) + lift, float(drawn[c + d]) + lift])
		var f := FileAccess.open(bot.out_dir.path_join("rims_%s.log" % zone), FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(rows) + "\n")
			f.close()
		bot.log_line("VERIFY rims %s: %d cells written, plane origin %s height %.2f" % [zone, cells.size(), origin, lift])
	bot.log_line("VERIFY rims verdict: %d steps over 1 m between neighbours (see rims_foothills.log, rims_castle.log)" % drops)


## Rolf took no pelt: where else in town a blind player might try (Snagfin's counter), and whether a tanner is about.
func _pelt_elsewhere(bot: Node, pelt: int) -> void:
	var bp: BarterPanel = bot.main.barter_panel
	var folk: Array = bot.seen().filter(func(e: GridEntity) -> bool: return e is Resident)
	bot.log_line("VERIFY rolf pelt: residents seen %s" % [folk.map(func(e: GridEntity) -> String: return "%s (%s)" % [e.get("person"), e.get("worker_id")])])
	_guess(bot, "Rolf took no pelt and said nothing of where to; tried Snagfin's store")
	await bot.key(KEY_ESCAPE)
	await bot.walk_to(Vector2i(210, 200), 3, 90.0)
	await bot.until(func() -> bool: return _find_person(bot, "Snagfin") != null, 20.0)
	var snag := _find_person(bot, "Snagfin")
	if snag == null:
		bot.log_line("VERIFY rolf pelt at Snagfin: no Snagfin seen")
		return
	await bot.walk_to(snag.tile, 1, 60.0)
	bot.main.barter_data = {}
	_since = bot.now_msec()
	await bot.click(snag.tile)
	await bot.seconds(2.5)
	bot.log_line("VERIFY rolf pelt at Snagfin: after a click, buttons %s" % [bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"]))])
	if not bp.is_open():
		bot.press("Barter")
		await bot.until(func() -> bool: return bp.is_open(), 5.0)
	_look(bot, "Snagfin's window")
	if not bp.is_open():
		_step(bot, "sell pelt at Snagfin", "fail", "no store window opened")
		return
	var gold := int(bot.main.gold)
	bp._select_mine(true, _slot_of(bot, "pelt"))
	await bot.frames(3)
	_look(bot, "Snagfin, the pelt clicked")
	var label := bp.button_shown()
	if not bp._button.disabled and label.begins_with("Sell"):
		bp._button.pressed.emit()
		await bot.until(func() -> bool: return int(bot.main.gold) > gold, 6.0)
		await bot.seconds(1.0)
		_look(bot, "Snagfin, after %s" % label)
	_step(bot, "sell pelt at Snagfin", "guess" if int(bot.main.gold) > gold else "fail", "button '%s', hover '%s', why '%s', gold %d -> %d" % [
		label, bp.hover_shown(), bp.why_shown(), gold, int(bot.main.gold)])
	await bot.key(KEY_ESCAPE)


## Three casts from [param stand], nothing done at the bite: what a player gets at each state, on screen (the float, the
## bite's ring, the gains' floats, lines told) and in sound (FishingView's slot for the state, and whether it has a take
## here: SoundKit.has; takes come from the shared store, so a slot without one here may still sound in a release).
func _three_casts(bot: Node, stand: Vector2i) -> void:
	var view: Node = bot.main.get("_client3d")
	var fv: Node = view.get("fishing_view") if view != null else null
	if fv == null:
		bot.log_line("VERIFY fish bite: no FishingView in this client (Client3D %s)" % (view != null))
		return
	var slots := {"cast": "sfx.fish_cast", "wait": "sfx.fish_plop", "bite": "sfx.fish_bite", "landed": "sfx.fish_landed", "missed": "sfx.fish_missed"}
	bot.log_line("VERIFY fish sounds here: %s; held lap sfx.fish_wait %s" % [slots.keys().map(func(k: String) -> String:
		return "%s %s %s" % [k, slots[k], SoundKit.has(slots[k])]), SoundKit.has("sfx.fish_wait")])
	var key := String(bot.me().name)
	var caught := 0
	for n in 3:
		await bot.walk_to(stand, 0, 10.0)
		var seen0: int = fv.seen.size()
		var gains0: int = bot.main.gains.lines.size()
		_since = bot.now_msec()
		var had: int = bot.me().slots.count("fish")
		bot.main.use_slot(_slot_of(bot, "rod"))
		var at_bite := ""
		var until: int = bot.now_msec() + 60000
		while bot.now_msec() < until:
			var state := str(bot.me().fishing.get("state", "")) if bot.me().fishing is Dictionary else ""
			if state == "bite" and at_bite.is_empty():
				await bot.frames(2)
				var cast: Dictionary = fv.casts.get(key, {})
				var ring: Variant = cast.get("ring")
				var bob: Variant = cast.get("float")
				at_bite = "float shown %s, ring shown %s, texts with bite/fish/hook %s, told %s, gains %s" % [bob is Node3D and (bob as Node3D).visible,
					ring is Node3D and (ring as Node3D).visible,
					bot.texts().filter(func(t: String) -> bool: return "bite" in t.to_lower() or "fish" in t.to_lower() or "hook" in t.to_lower()),
					bot.told_since(_since).map(func(l: Dictionary) -> String: return l["text"]),
					bot.main.gains.lines.slice(gains0).map(func(l: Dictionary) -> String: return l["text"])]
			if state in ["landed", "missed"] or (state.is_empty() and bot.now_msec() > until - 55000):
				break
			await bot.seconds(0.25)
		await bot.seconds(2.0)
		var begun: Array = fv.seen.slice(seen0).filter(func(e: Array) -> bool: return str(e[0]) == key).map(func(e: Array) -> String: return str(e[1]))
		var gained: Array = bot.main.gains.lines.slice(gains0).map(func(l: Dictionary) -> String: return "%s [%s]" % [l["text"], l["track"]])
		if bot.me().slots.count("fish") > had:
			caught += 1
		bot.log_line("VERIFY fish cast %d: states drawn %s (sounds %s); at the bite: %s; after: told %s, gains %s, fish in pack %d" % [n + 1, begun,
			begun.map(func(st: String) -> String: return "%s %s" % [slots.get(st, "-"), SoundKit.has(str(slots.get(st, "")))]),
			at_bite if not at_bite.is_empty() else "no bite seen",
			bot.told_since(_since).map(func(l: Dictionary) -> String: return l["text"]), gained, bot.me().slots.count("fish")])
		await bot.seconds(3.0)
	bot.log_line("VERIFY fish bite verdict: %d of 3 casts left a fish in the pack, nothing done at the bite" % caught)


# --- townsfolk still, v2: one spot, the whole day ---------------------------------------------------------------------------

## Umbrage watched from the square, no walking, every second from FOLK_FROM to FOLK_TO (game hours) with the day
## FOLK_DAY_MINUTES real minutes long. Per resident: each spell on one tile (any facing) in game hours, the share of it facing a
## cell no one can stand in, its activity at the start; sleepers' samples left out. A stay (npc's measure, 11-10): one tile and one facing; stays of 5+ game min counted; flagged as npc's town test does: idle over 15 game min, facing shut ground over 3; only bodies within 30 cells of me.
func _folk_day2(bot: Node) -> void:
	var minutes := float(OS.get_environment("FOLK_DAY_MINUTES")) if not OS.get_environment("FOLK_DAY_MINUTES").is_empty() else 90.0
	var from := float(OS.get_environment("FOLK_FROM")) if not OS.get_environment("FOLK_FROM").is_empty() else 6.0
	var to := float(OS.get_environment("FOLK_TO")) if not OS.get_environment("FOLK_TO").is_empty() else 23.5
	bot.log_line("VERIFY folk_day2 day: %s; hour: %s" % [await bot.admin("day_minutes %d" % int(minutes)), await bot.admin("hour %d" % int(from))])
	await bot.walk_to(SQUARE, 1, 60.0)
	var people := {}  # name -> {tile, from_h, wall, n, activity, spells: [[hours, wall share, tile, from_h, activity]]}
	var t0: int = bot.now_msec()
	var most_ms := int((to - from) / 24.0 * minutes * 60000.0 * 1.15) + 60000
	var last_h := from
	var day_turned := false
	while bot.now_msec() - t0 < most_ms:
		var h: float = DayNight.hour(DayNight.now())
		if h + 1.0 < last_h:
			day_turned = true
		last_h = h
		if h >= to or day_turned:
			break
		for e: GridEntity in bot.seen():
			if not (e is Resident) or not e.spawned:
				continue
			var n: String = bot.label(e)
			var activity := str(e.get("activity"))
			var asleep := "sleep" in activity.to_lower() or "bed" in activity.to_lower()
			if not people.has(n):
				people[n] = {"tile": e.tile, "from_h": h, "wall": 0, "n": 0, "activity": activity, "spells": [], "asleep": 0}
			var p: Dictionary = people[n]
			if Vector2(e.tile).distance_to(Vector2(bot.cell())) > 30.0:
				_folk2_end(p, h)
				p["tile"] = Vector2i(-999, -999)
				continue
			if e.tile != p["tile"] or e.facing != p.get("facing", e.facing) or asleep:
				_folk2_end(p, h)
				p["tile"] = e.tile
				p["from_h"] = h
				p["activity"] = activity
			p["facing"] = e.facing
			if asleep:
				p["asleep"] = int(p["asleep"]) + 1
				continue
			p["n"] = int(p["n"]) + 1
			if not World.is_walkable(e.tile + e.facing):
				p["wall"] = int(p["wall"]) + 1
		await bot.seconds(1.0)
	var end_h: float = DayNight.hour(DayNight.now())
	var rows: Array = []
	for n: String in people:
		var p: Dictionary = people[n]
		_folk2_end(p, end_h)
		var spells: Array = p["spells"]
		spells.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		var still := 0.0
		for sp: Array in spells:
			if float(sp[0]) >= 5.0 / 60.0:
				still += float(sp[0])
		var top: Array = spells.slice(0, 3).map(func(sp: Array) -> String:
			return "%.2f h at %s from %.1f h, %d%% facing a wall, %s" % [sp[0], sp[2], sp[3], int(float(sp[1]) * 100.0), sp[4]])
		bot.log_line("VERIFY folk_day2 person %s: still %.2f game h in stays of 5 game min or more; over 15 min idle %d, over 3 min facing shut ground %d; longest %s; asleep samples %d" % [n, still, spells.filter(func(sp: Array) -> bool: return float(sp[0]) > 0.25).size(), spells.filter(func(sp: Array) -> bool: return float(sp[0]) > 0.05 and float(sp[1]) >= 0.5).size(), top, p["asleep"]])
		rows.append([n, still, spells[0] if not spells.is_empty() else [0.0, 0.0, "-", 0.0, "-"]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	bot.log_line("VERIFY folk_day2 verdict: %d residents seen, hours %.1f to %.1f (a day %d real min); still per resident (game h; longest spell, its share facing a wall): %s" % [
		people.size(), from, end_h, int(minutes), "; ".join(rows.map(func(r: Array) -> String:
			return "%s %.1f (%.1f h, %d%% wall)" % [str(r[0]).get_slice(" ", 1), r[1], float(r[2][0]), int(float(r[2][1]) * 100.0)]))])


func _folk2_end(p: Dictionary, h: float) -> void:
	var hours := h - float(p["from_h"])
	if hours > 0.0 and int(p["n"]) > 0:
		(p["spells"] as Array).append([hours, float(p["wall"]) / float(p["n"]), str(p["tile"]), float(p["from_h"]), p["activity"]])
	p["wall"] = 0
	p["n"] = 0


# --- her fishing with a rod handed over (Jeff, 11-10) -----------------------------------------------------------------------

func _pond_stand() -> Array:
	for y in range(124, 108, -1):
		for x in range(22, 42):
			var c := Vector2i(x, y)
			if World.is_water(c):
				for d: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(-1, 1), Vector2i(1, 1)]:
					if not World.is_water(c + d) and World.is_walkable(c + d):
						return [c, c + d]
	return []


func _her(bot: Node, pet: GridEntity, when: String, since: int) -> void:
	var heard: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since and str(l["entity"]) == str(pet.get_path())).map(func(l: Dictionary) -> String: return str(l["text"]))
	var told: Array = bot.told_since(since).map(func(l: Dictionary) -> String: return str(l["text"]))
	bot.log_line("VERIFY wren_fish %s: she is at %s (%d off me), hands %s, pack %s, fishing %s, activity %s; said %s; told me %s; her mind %s; server fish %s" % [when,
		pet.tile, World.distance(pet.tile, bot.cell()), pet.slots.slice(4, 6), Array(pet.slots.slice(6)).filter(func(x: String) -> bool: return not x.is_empty()),
		str(pet.get("fishing")), str(pet.get("activity")), heard, told, bot.server_lines("[mind] %s" % pet.name).slice(-3).map(func(l: String) -> String: return l.strip_edges().left(160)),
		bot.server_lines("fish: %s" % pet.name).slice(-2).map(func(l: String) -> String: return l.strip_edges())])


## The pond's fish left, as far as the server's lines tell: a fresh world's pond holds 8, each fish landed takes one.
func _pond_left(bot: Node) -> String:
	var landed: int = bot.server_lines("lands a fish").size()
	var out: Array = bot.server_lines("fished out")
	return "about %d of 8 (%d landed this run)%s" % [maxi(8 - landed, 0), landed, ", fished out said" if not out.is_empty() else ""]


func _her_casts(bot: Node, pet: GridEntity) -> Array:
	var view: Node = bot.main.get("_client3d")
	var fv: Node = view.get("fishing_view") if view != null else null
	if fv == null:
		return ["no FishingView"]
	return fv.seen.filter(func(e: Array) -> bool: return str(e[0]) == String(pet.name)).map(func(e: Array) -> String: return str(e[1]))


func _ask_her(bot: Node, pet: GridEntity, where: String) -> String:
	var out: Array = []
	for words: String in ["Let's go fishing.", "Fish.", "Cast."]:
		var since: int = bot.now_msec()
		var drawn0: int = _her_casts(bot, pet).size()
		bot.main._send_chat(words)
		var cast_by_her := false
		for i in 4:
			await bot.seconds(5.0)
			_her(bot, pet, "%s, %d s after \"%s\" (pond %s)" % [where, (i + 1) * 5, words, _pond_left(bot)], since)
			if pet.get("fishing") is Dictionary and not (pet.get("fishing") as Dictionary).is_empty():
				cast_by_her = true
		var said: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since and str(l["entity"]) == str(pet.get_path())).map(func(l: Dictionary) -> String: return str(l["text"]))
		var drawn: Array = _her_casts(bot, pet).slice(drawn0)
		out.append("\"%s\": %s, float drawn %s, said %s" % [words, "CAST" if cast_by_her else "no cast", drawn, said])
		if cast_by_her:
			bot.main._send_chat("Stop fishing.")
			await bot.seconds(4.0)
	return "%s (pond %s): %s" % [where, _pond_left(bot), "; ".join(out)]


func _wren_fish(bot: Node) -> void:
	await bot.admin("hour 9")
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	if not bot.expect(pet != null, "a companion"):
		bot.log_line("VERIFY wren_fish verdict: can't judge (no companion)")
		return
	var mine: Array = bot.seen("Companion").filter(func(e: GridEntity) -> bool: return "keeper_peer" in e and int(e.get("keeper_peer")) == Net.local_id)
	bot.log_line("VERIFY wren_fish: my companions %d (%s); a second one: no way found in the game to have one" % [mine.size(), bot.label(pet)])
	# Two rods at Rolf's: mine and hers.
	await bot.admin("gold Tourbot 10 tour")
	var bp: BarterPanel = bot.main.barter_panel
	for n in 2:
		var rolf := await _open_rolf(bot)
		if rolf == null or not bp.is_open():
			break
		for w: Dictionary in bp.wares:
			if "rod" in bp.box_words("ware", w.get("id")).to_lower():
				bp.click_box("ware", w.get("id"))
				await bot.frames(3)
				if not bp._button.disabled and bp.button_shown().begins_with("Buy"):
					bp._button.pressed.emit()
				break
		await bot.seconds(2.0)
	await bot.key(KEY_ESCAPE)
	var rods: Array = []
	for i in bot.me().slots.size():
		if "rod" in str(bot.me().slots[i]):
			rods.append(i)
	bot.log_line("VERIFY wren_fish rods: in my slots %s (pack %s), gold %d" % [rods, bot.me().slots, int(bot.main.gold)])
	if rods.size() < 2:
		bot.log_line("VERIFY wren_fish verdict: can't judge (two rods not bought)")
		return
	# Handed over as a player does: her pack opened by a right-click on her, the rod dragged onto her right hand.
	var since: int = bot.now_msec()
	await bot.walk_to(pet.tile, 1, 30.0)
	await bot.click(pet.tile, MOUSE_BUTTON_RIGHT)
	await bot.until(func() -> bool: return bot.main.pack_panel.get("other") == pet, 6.0)
	bot.log_line("VERIFY wren_fish her pack: opened %s by a right-click on her; texts %s" % [bot.main.pack_panel.get("other") == pet, bot.texts(bot.main.pack_panel)])
	var give_from: int = rods[1] if int(rods[0]) == Items.RIGHT_HAND else rods[0]
	bot.main.pack_panel.drop(bot.me(), give_from, pet, Items.RIGHT_HAND)
	var in_hand: bool = await bot.until(func() -> bool: return "rod" in str(pet.slots[Items.RIGHT_HAND]), 6.0)
	_her(bot, pet, "after the rod dragged to her right hand (in hand %s)" % in_hand, since)
	if not in_hand:
		bot.log_line("VERIFY wren_fish verdict: can't judge (the rod never reached her hand)")
		return
	await bot.key(KEY_ESCAPE)
	if not "rod" in str(bot.me().slots[Items.RIGHT_HAND]):
		bot.main.pack_panel.drop(bot.me(), _slot_of(bot, "rod"), bot.me(), Items.RIGHT_HAND)
		await bot.seconds(1.0)
	# To the pond, walked, she following.
	var at := _pond_stand()
	if at.is_empty():
		bot.log_line("VERIFY wren_fish verdict: can't judge (no pond bank found)")
		return
	var water: Vector2i = at[0]
	var stand: Vector2i = at[1]
	var walked: bool = await bot.walk_to(stand, 0, 300.0)
	if not walked:
		bot.log_line("VERIFY wren_fish: the walk stalled at %s; moved by the admin" % bot.cell())
		await bot.admin("move Tourbot %d %d" % [stand.x, stand.y])
	await bot.until(func() -> bool: return World.distance(pet.tile, bot.cell()) <= 4, 120.0)
	since = bot.now_msec()
	_her(bot, pet, "at the bank %s (water %s), walked %s (pond %s)" % [stand, water, walked, _pond_left(bot)], since)
	for i in 4:
		await bot.seconds(30.0)
		_her(bot, pet, "silent on the bank, %d s" % ((i + 1) * 30), since)
	var silent := "silent 2 min: float drawn %s, said %s" % [_her_casts(bot, pet), bot.heard.filter(func(l: Dictionary) -> bool:
		return int(l["msec"]) >= since and str(l["entity"]) == str(pet.get_path())).map(func(l: Dictionary) -> String: return str(l["text"]))]
	var asked_full := await _ask_her(bot, pet, "rod in her hand, full pond, before my casts")
	# Three casts of mine, she beside me.
	for n in 3:
		await bot.walk_to(stand, 0, 10.0)
		var c0: int = bot.now_msec()
		bot.main.use_slot(Items.RIGHT_HAND)
		await bot.until(func() -> bool: return bot.me().fishing is Dictionary and str(bot.me().fishing.get("state", "")) in ["landed", "missed"], 45.0)
		await bot.seconds(2.0)
		bot.log_line("VERIFY wren_fish my cast %d: %s, fish in my pack %d" % [n + 1, str(bot.me().fishing), bot.me().slots.count("fish")])
		_her(bot, pet, "during my cast %d" % (n + 1), c0)
		await bot.seconds(2.0)
	var asked_hand := await _ask_her(bot, pet, "rod in her hand, after my three casts")
	# The rod moved into her pack, asked again.
	await bot.walk_to(pet.tile, 1, 15.0)
	await bot.click(pet.tile, MOUSE_BUTTON_RIGHT)
	await bot.until(func() -> bool: return bot.main.pack_panel.get("other") == pet, 6.0)
	var free := -1
	for i in range(6, pet.slots.size()):
		if str(pet.slots[i]).is_empty():
			free = i
			break
	if free >= 0:
		bot.main.pack_panel.drop(pet, Items.RIGHT_HAND, pet, free)
	var in_pack: bool = await bot.until(func() -> bool: return "rod" in str(pet.slots[free]) if free >= 0 else false, 6.0)
	await bot.key(KEY_ESCAPE)
	_her(bot, pet, "after the rod moved to her pack (slot %d, there %s)" % [free, in_pack], bot.now_msec())
	await bot.walk_to(stand, 0, 15.0)
	var asked_pack := await _ask_her(bot, pet, "rod in her pack")
	bot.log_line("VERIFY wren_fish verdict: %s | %s | %s | %s" % [silent, asked_full, asked_hand, asked_pack])


## Rolf's Open locker, nothing else first: what shows each second for 8 s, then the pack's E on the locker cell.
func _locker(bot: Node) -> void:
	await bot.admin("hour 10")
	await bot.admin("give Tourbot hill_cat_pelt")
	await bot.seconds(1.5)
	_since = bot.now_msec()
	var rolf := await _open_rolf(bot)
	var bp: BarterPanel = bot.main.barter_panel
	if not bot.expect(rolf != null and bp.is_open(), "Rolf's window open"):
		bot.log_line("VERIFY locker verdict: can't judge (Rolf's window never opened)")
		return
	_look(bot, "Rolf's window")
	if not bot.press("Open locker", bp):
		bot.log_line("VERIFY locker verdict: FAIL (no Open locker button: %s)" % [bot.buttons(bp).map(func(b: Dictionary) -> String: return str(b["text"]))])
		return
	var shown := false
	for i in 8:
		await bot.seconds(1.0)
		var lockers: Array = World.get_entities().filter(func(e: GridEntity) -> bool: return e is Locker)
		var other: Variant = bot.main.pack_panel.get("other")
		bot.log_line("VERIFY locker %d s: client Lockers %s; pack shown %s, beside it %s; pack texts %s" % [i + 1, lockers.map(func(e: GridEntity) -> String:
			return "%s at %s spawned %s opened %d viewer %s" % [e.name, e.tile, e.spawned, int(e.get("opened")), e.get("viewer")]), bot.main.pack_panel.visible,
			str(other.name) if other is Node else "nothing", bot.texts(bot.main.pack_panel)])
		if other is Locker:
			shown = true
			break
	_look(bot, "after Open locker")
	if shown:
		var gone_from: int = _slot_of(bot, "pelt")
		if gone_from >= 0 and not Items.is_pack(gone_from):
			var free: int = World.free_pack_slot(bot.me())
			bot.main.pack_panel.drop(bot.me(), gone_from, bot.me(), free)
			await bot.until(func() -> bool: return _slot_of(bot, "pelt") == free, 5.0)
			bot.log_line("VERIFY locker: the pelt came in slot %d (not a pack slot); dragged to pack slot %d: now in %d" % [gone_from, free, _slot_of(bot, "pelt")])
			gone_from = _slot_of(bot, "pelt")
		var did: String = bot.main.pack_double_click(true, gone_from)
		await bot.seconds(2.0)
		bot.log_line("VERIFY locker deposit: double-click on the pelt (slot %d): %s; pelt still in my pack %s; locker slots %s" % [gone_from, did,
			_slot_of(bot, "pelt") >= 0, (bot.main.pack_panel.get("other") as GridEntity).slots if bot.main.pack_panel.get("other") is GridEntity else "-"])
	var kept := "-"
	var out := "-"
	if shown:
		await _close_panels(bot)
		var away: Vector2i = _cell_off(bot, STALL, 15)
		await bot.walk_to(away, 0, 60.0)
		await bot.seconds(3.0)
		bot.log_line("VERIFY locker: walked away to %s (%d from the stall)" % [bot.cell(), World.distance(bot.cell(), STALL)])
		var rolf2 := await _open_rolf(bot)
		var reopened := false
		if rolf2 != null and bp.is_open() and bot.press("Open locker", bp):
			reopened = await bot.until(func() -> bool: return bot.main.pack_panel.get("other") is Locker, 8.0)
		var locker: Variant = bot.main.pack_panel.get("other")
		var held: Array = Array((locker as GridEntity).slots) if locker is GridEntity else []
		var at := held.find("hill_cat_pelt")
		kept = "%s (reopened %s; locker slots %s)" % ["the pelt still there" if at >= 0 else "the pelt NOT there", reopened, held.filter(func(x: Variant) -> bool: return str(x) != "")]
		if at >= 0:
			var did: String = bot.main.pack_double_click(false, at)
			await bot.seconds(2.0)
			out = "double-click on its slot %d: %s; the pelt in my pack %s" % [at, did, _slot_of(bot, "pelt") >= 0]
		bot.log_line("VERIFY locker back: %s; take out: %s" % [kept, out])
		await _close_panels(bot)
	bot.log_line("VERIFY locker verdict: open %s | deposit %s | after walking away %s | take out %s" % ["SEEN" if shown else "NOT seen (no locker beside the pack in 8 s)",
		"SEEN" if shown and _slot_of(bot, "pelt") < 0 or out != "-" else ("NOT seen" if shown else "-"), kept, out])


# --- the bite seen on a real client (off-screen window) ---------------------------------------------------------------------

const FISH_SLOTS := {"cast": "sfx.fish_cast", "wait": "sfx.fish_plop", "bite": "sfx.fish_bite", "landed": "sfx.fish_landed", "missed": "sfx.fish_missed"}


## A still now, as drawn (no camera change, no wait: a bite lasts about a second); its md5 logged, since an off-screen
## window can stop presenting after its first frame.
func _snap(bot: Node, name: String) -> void:
	if DisplayServer.get_name() == "headless":
		bot.log_line("VERIFY bite still %s: skipped (headless)" % name)
		return
	RenderingServer.force_draw()
	await RenderingServer.frame_post_draw
	var image: Image = bot.get_viewport().get_texture().get_image()
	var path: String = bot.out_dir.path_join("%s.png" % name)
	var error := image.save_png(path) if image != null and not image.is_empty() else ERR_UNAVAILABLE
	bot.log_line("VERIFY bite still %s: %s md5 %s" % [name, path if error == OK else "FAILED %d" % error,
		FileAccess.get_md5(path) if error == OK else "-"])


## One angler's cast followed frame by frame till it ends (most [param seconds]): each state's start (ms, frames), the
## float and ring as drawn, the sound the view calls for it, a still at each; returns the states with their lengths.
func _follow_cast(bot: Node, fv: Node, who: GridEntity, tag: String, seconds := 60.0) -> Array:
	var key := String(who.name)
	var states: Array = []
	var last := ""
	var t_end: int = bot.now_msec() + int(seconds * 1000.0)
	var f0: int = Engine.get_process_frames()
	while bot.now_msec() < t_end:
		var cast: Dictionary = fv.casts.get(key, {})
		var state := str(cast.get("state", ""))
		if state != last and not state.is_empty():
			var bob: Variant = cast.get("float")
			var ring: Variant = cast.get("ring")
			var slot := str(FISH_SLOTS.get(state, ""))
			states.append({"state": state, "ms": bot.now_msec(), "frame": Engine.get_process_frames() - f0})
			bot.log_line("VERIFY bite %s %s: at %d ms, frame %d; float shown %s at %s; ring shown %s; sound %s (in the list %s, the view's player %s)" % [tag, state,
				bot.now_msec(), Engine.get_process_frames() - f0, bob is Node3D and (bob as Node3D).visible, (bob as Node3D).global_position if bob is Node3D else "-",
				ring is Node3D and (ring as Node3D).visible, slot if not slot.is_empty() else "none", SoundKit.has(slot) if not slot.is_empty() else "-",
				fv.view.get("sfx") != null])
			await _snap(bot, "%s_%s" % [tag, state])
			last = state
			if state in ["landed", "missed"]:
				break
		elif state.is_empty() and not last.is_empty():
			break
		await bot.frames(1)
	for i in range(states.size() - 1):
		states[i]["lasts_ms"] = int(states[i + 1]["ms"]) - int(states[i]["ms"])
		states[i]["lasts_frames"] = int(states[i + 1]["frame"]) - int(states[i]["frame"])
	return states


func _bite_look(bot: Node) -> void:
	var view: Node = bot.main.get("_client3d")
	var fv: Node = view.get("fishing_view") if view != null else null
	bot.log_line("VERIFY bite: display %s, Client3D %s, FishingView %s" % [DisplayServer.get_name(), view != null, fv != null])
	bot.log_line("VERIFY bite: no-focus: project setting display/window/size/no_focus %s, the main window's WINDOW_FLAG_NO_FOCUS %s, focused %s, at %s" % [
		ProjectSettings.get_setting("display/window/size/no_focus", false), DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS),
		DisplayServer.window_is_focused(), DisplayServer.window_get_position()])
	if fv == null:
		bot.log_line("VERIFY bite verdict: can't judge (no FishingView: run it with tour.sh --offscreen)")
		return
	await bot.admin("hour 9")
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	await bot.admin("gold Tourbot 20 tour")
	var bp: BarterPanel = bot.main.barter_panel
	for n in 2:
		var rolf := await _open_rolf(bot)
		if rolf == null or not bp.is_open():
			break
		for w: Dictionary in bp.wares:
			if "rod" in bp.box_words("ware", w.get("id")).to_lower():
				bp.click_box("ware", w.get("id"))
				await bot.frames(3)
				if not bp._button.disabled and bp.button_shown().begins_with("Buy"):
					bp._button.pressed.emit()
				break
		await bot.seconds(2.0)
		bot.log_line("VERIFY bite: rod buy %d: purse %d, rods held %d" % [n + 1, int(bot.main.gold), Array(bot.me().slots).filter(func(x: Variant) -> bool: return "rod" in str(x)).size()])
		await _close_panels(bot)
	await _close_panels(bot)
	var rods: Array = []
	for i in bot.me().slots.size():
		if "rod" in str(bot.me().slots[i]):
			rods.append(i)
	if pet != null and rods.size() >= 2:
		await bot.walk_to(pet.tile, 1, 30.0)
		await bot.click(pet.tile, MOUSE_BUTTON_RIGHT)
		await bot.until(func() -> bool: return bot.main.pack_panel.get("other") == pet, 6.0)
		bot.main.pack_panel.drop(bot.me(), rods[1] if int(rods[0]) == Items.RIGHT_HAND else rods[0], pet, Items.RIGHT_HAND)
		await bot.until(func() -> bool: return "rod" in str(pet.slots[Items.RIGHT_HAND]), 6.0)
		await bot.key(KEY_ESCAPE)
	bot.log_line("VERIFY bite: my hands %s; hers %s" % [bot.me().slots.slice(4, 6), pet.slots.slice(4, 6) if pet != null else "-"])
	var at := _pond_stand()
	if at.is_empty():
		bot.log_line("VERIFY bite verdict: can't judge (no pond bank)")
		return
	var stand: Vector2i = at[1]
	if not await bot.walk_to(stand, 0, 300.0):
		await bot.admin("move Tourbot %d %d" % [stand.x, stand.y])
	if pet != null:
		await bot.until(func() -> bool: return World.distance(pet.tile, bot.cell()) <= 4, 120.0)
	await bot.seconds(2.0)
	# The coordinator, 11-11: no panel open when a cast starts, or the stills hide the float (the 05:27 run's did).
	var open: Array = await _close_panels(bot)
	if not open.is_empty():
		bot.log_line("VERIFY bite verdict: STOPPED: panels still open before the first cast: %s" % [open])
		return
	await _snap(bot, "bank")
	# Hers first, on the full pond.
	var hers: Array = []
	if pet != null:
		var since: int = bot.now_msec()
		bot.main._send_chat("Let's go fishing.")
		var began: bool = await bot.until(func() -> bool: return fv.casts.has(String(pet.name)) and not str(fv.casts[String(pet.name)].get("state", "")).is_empty(), 40.0)
		if began:
			hers = await _follow_cast(bot, fv, pet, "hers", 60.0)
		_her(bot, pet, "her own cast (float drawn %s)" % began, since)
	# Mine, three.
	var mine: Array = []
	for n in 3:
		await bot.walk_to(stand, 0, 10.0)
		var still_open: Array = await _close_panels(bot)
		if not still_open.is_empty():
			bot.log_line("VERIFY bite verdict: STOPPED: panels open at my cast %d: %s" % [n + 1, still_open])
			return
		bot.main.use_slot(Items.RIGHT_HAND)
		await bot.until(func() -> bool: return fv.casts.has(String(bot.me().name)), 5.0)
		mine.append(await _follow_cast(bot, fv, bot.me(), "mine%d" % (n + 1), 60.0))
		await bot.seconds(3.0)
	var bites: Array = []
	for cast: Array in mine:
		for st: Dictionary in cast:
			if st["state"] == "bite":
				bites.append("%s ms (%s frames)" % [st.get("lasts_ms", "?"), st.get("lasts_frames", "?")])
	bot.log_line("VERIFY bite verdict: my bites lasted %s before the catch was decided; her cast %s; told %s" % [bites,
		hers.map(func(st: Dictionary) -> String: return "%s %s ms" % [st["state"], st.get("lasts_ms", "-")]) if not hers.is_empty() else "NONE drawn",
		bot.told.map(func(l: Dictionary) -> String: return str(l["text"]))])


# --- Rolf and the pelt (economy, 11-10) -------------------------------------------------------------------------------------

func _pelt_try(bot: Node, case: String) -> String:
	var bp: BarterPanel = bot.main.barter_panel
	var slot := _slot_of(bot, "pelt")
	var tab: Button = bp.get("_give_tab")
	bot.log_line("VERIFY pelt %s: the pelt in slot %d (%s); window open %s; Rolf's takes %s; give tab %s" % [case, slot,
		"a hand" if slot in [Items.RIGHT_HAND, Items.LEFT_HAND] else "the pack", bp.is_open(), bp.takes,
		("\"%s\" %s" % [tab.text, "on" if tab.button_pressed else "off"]) if tab != null and tab.is_visible_in_tree() else "hidden"])
	_look(bot, "pelt %s, before the click" % case)
	bot.log_line("VERIFY pelt %s: the pack's price chips %s; the pack shown %s, beside it %s" % [case, bot.main.pack_panel.prices_shown(), bot.main.pack_panel.visible, str(bot.main.pack_panel.get("other"))])
	if tab != null and tab.is_visible_in_tree() and not tab.button_pressed:
		bot.log_line("VERIFY pelt %s: the tab \"%s\" is shown and off; pressed" % [case, tab.text])
		tab.button_pressed = true
		await bot.frames(3)
	bp._select_mine(true, slot)
	await bot.frames(3)
	_look(bot, "pelt %s, its square clicked" % case)
	var label := bp.button_shown()
	var gold := int(bot.main.gold)
	var result := "button \"%s\"%s, foot \"%s\", hover \"%s\", why \"%s\"" % [label, " (dim)" if bp._button.disabled else "", bp.foot_shown(), bp.hover_shown(), bp.why_shown()]
	if not bp._button.disabled and (label.begins_with("Sell") or label.begins_with("Donate")):
		bp._button.pressed.emit()
		await bot.until(func() -> bool: return _slot_of(bot, "pelt") < 0, 6.0)
		await bot.seconds(1.0)
		_look(bot, "pelt %s, after %s" % [case, label])
		result += "; pressed: pelt gone %s, gold %d -> %d" % [_slot_of(bot, "pelt") < 0, gold, int(bot.main.gold)]
	bot.log_line("VERIFY pelt %s result: %s" % [case, result])
	return "%s: %s" % [case, result]


func _reopen(bot: Node) -> void:
	await bot.key(KEY_ESCAPE)
	await bot.seconds(1.0)
	_since = bot.now_msec()
	await _open_rolf(bot)


func _pelt(bot: Node) -> void:
	await bot.admin("hour 10")
	await bot.admin("gold Tourbot 10 tour")
	var out: Array = []
	# (A) given while his window is open, after a rod bought (as rolf ran).
	var rolf := await _open_rolf(bot)
	if rolf == null:
		bot.log_line("VERIFY pelt verdict: can't judge (no Rolf)")
		return
	var bp: BarterPanel = bot.main.barter_panel
	for w: Dictionary in bp.wares:
		if "rod" in bp.box_words("ware", w.get("id")).to_lower():
			bp.click_box("ware", w.get("id"))
			await bot.frames(3)
			bp._button.pressed.emit()
			break
	await bot.seconds(2.0)
	await bot.admin("give Tourbot hill_cat_pelt")
	await bot.until(func() -> bool: return _slot_of(bot, "pelt") >= 0, 5.0)
	await bot.seconds(1.5)
	out.append(await _pelt_try(bot, "A (given with his window open)"))
	# (B) his window opened again with the pelt where it landed.
	if _slot_of(bot, "pelt") >= 0:
		await _reopen(bot)
		out.append(await _pelt_try(bot, "B (window opened, the pelt where it landed)"))
	# (C) dragged into the pack, the window opened again.
	var at := _slot_of(bot, "pelt")
	if at >= 0:
		var free: int = World.free_pack_slot(bot.me())
		await bot.key(KEY_ESCAPE)
		bot.main.pack_panel.drop(bot.me(), at, bot.me(), free)
		await bot.until(func() -> bool: return _slot_of(bot, "pelt") == free, 5.0)
		bot.log_line("VERIFY pelt: dragged from slot %d to pack slot %d: now in %d" % [at, free, _slot_of(bot, "pelt")])
		await _reopen(bot)
		out.append(await _pelt_try(bot, "C (in the pack, window opened)"))
	# (D) a fresh pelt given to a pack with a full hand pair, the window opened after.
	await bot.key(KEY_ESCAPE)
	await bot.admin("give Tourbot bear_pelt")
	await bot.until(func() -> bool: return _slot_of(bot, "bear_pelt") >= 0, 5.0)
	bot.log_line("VERIFY pelt: a bear pelt given lands in slot %d (hands %s)" % [_slot_of(bot, "bear_pelt"), bot.me().slots.slice(4, 6)])
	await _reopen(bot)
	out.append(await _pelt_try(bot, "D (bear pelt, window opened after)"))
	bot.log_line("VERIFY pelt verdict: %s" % " | ".join(out))


# --- the crypt under the temple, blind (maps' 832 take) ---------------------------------------------------------------------

const TEMPLE_STAIR := Vector2i(199, 199)
const CHAPEL_ARRIVAL := Vector2i(40, 2)
const CRYPT_OUT := Vector2i(40, 1)
const MOUND_LINK := Vector2i(160, 160)
const BREACH_ARRIVAL := Vector2i(29, 53)
const BREACH_OUT := Vector2i(31, 52)


func _crypt_seen(bot: Node, when: String) -> void:
	var robbers: Array = bot.seen("robber").filter(func(e: GridEntity) -> bool: return e is Monster and int(e.hp) > 0)
	robbers.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return World.distance(a.tile, bot.cell()) < World.distance(b.tile, bot.cell()))
	bot.log_line("VERIFY crypt %s: in %s at %s, hp %s; robbers %d, nearest %s; told %s" % [when, bot.zone(), bot.cell(), bot.me().get("hp") if bot.me() != null else "-",
		robbers.size(), robbers.slice(0, 3).map(func(e: GridEntity) -> String: return "%s at %s (%d off)" % [e.get("given_name"), e.tile, World.distance(e.tile, bot.cell())]),
		bot.told_since(_since).map(func(l: Dictionary) -> String: return str(l["text"]).left(100))])
	_since = bot.now_msec()


func _crypt(bot: Node) -> void:
	var b: Object = load("res://tests/tour/tours/barrow.gd").new()
	var stops: Array = []
	await bot.admin("hour 10")
	_since = bot.now_msec()
	_scan_start(bot)
	# What a new arrival is told or shown of a way down (the hint lines, the priest's words): logged, never followed.
	bot.log_line("VERIFY crypt start: at %s; on screen with stair/crypt/barrow/knight/temple %s" % [bot.cell(), bot.texts().filter(func(t: String) -> bool:
		var l := t.to_lower()
		return "stair" in l or "crypt" in l or "barrow" in l or "knight" in l or "temple" in l)])
	if _sword_first:
		await _sword_buy(bot, b)
	var found := await _newcomer(bot)
	# 1. Down the temple's stair.
	var walked: bool = await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	var down: bool = await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	_crypt_seen(bot, "after the temple stair (walked %s)" % walked)
	if not down:
		stops.append("the temple's stair at %s took me nowhere (in %s at %s)" % [TEMPLE_STAIR, bot.zone(), bot.cell()])
		bot.log_line("VERIFY crypt newcomer: %s" % found)
		_names_line(bot, stops)
		bot.log_line("VERIFY crypt verdict: STOPPED: %s" % "; ".join(stops))
		return
	var arrived_off := World.distance(bot.cell(), CHAPEL_ARRIVAL)
	bot.log_line("VERIFY crypt arrival: at %s, %d from %s" % [bot.cell(), arrived_off, CHAPEL_ARRIVAL])
	# 2. The knight, met before any robber.
	var knight: GridEntity = bot.find("AstralKnight")
	if knight == null:
		stops.append("no knight seen on arriving")
		_names_line(bot, stops)
		bot.log_line("VERIFY crypt verdict: STOPPED: %s" % "; ".join(stops))
		return
	var hp0 := int(bot.me().hp)
	var way: Array = World.walk_path(bot.cell(), knight.tile, bot.me())
	bot.log_line("VERIFY crypt knight: at %s facing %s; %d cells from me by the path; robbers within 6 of that path %s" % [knight.tile, knight.facing, way.size(),
		bot.seen("robber").filter(func(e: GridEntity) -> bool: return way.any(func(c: Vector2i) -> bool: return World.distance(c, e.tile) <= 6)).map(func(e: GridEntity) -> String: return "%s at %s" % [e.get("given_name"), e.tile])])
	var at_knight: bool = await bot.walk_to(knight.tile, 2, 90.0)
	var hit_on_way: Array = bot.blows.filter(func(x: Dictionary) -> bool: return x["who"] == bot.me().get_instance_id() and x["kind"] == "struck")
	_crypt_seen(bot, "by the knight (got there %s, hp %d -> %s, blows on me %d)" % [at_knight, hp0, bot.me().get("hp"), hit_on_way.size()])
	if not at_knight:
		stops.append("couldn't walk to the knight")
	var first := at_knight and hit_on_way.is_empty()
	# 3. One robber felled before his quest is taken (it must count).
	var pre: Array = bot.seen("robber").filter(func(e: GridEntity) -> bool: return e is Monster and int(e.hp) > 0 and e.get("boss") != true and str(e.get("given_name")) != "")
	pre.sort_custom(func(x: GridEntity, y: GridEntity) -> bool: return World.distance(x.tile, bot.cell()) < World.distance(y.tile, bot.cell()))
	var pre_name := ""
	if not pre.is_empty() and World.distance((pre[0] as GridEntity).tile, bot.cell()) <= 30:
		pre_name = str(pre[0].get("given_name"))
		bot.log_line("VERIFY crypt: checking a kill before the quest counts: %s at %s" % [pre_name, pre[0].tile])
		if _sword_first:
			_fw_on = true
			_fight_watch(bot, bot.now_msec())
		var r: String = await bot.fight(pre[0], 120.0)
		if _sword_first:
			await bot.seconds(0.5)
			_fw_on = false
			bot.log_line("VERIFY sword first robber (%s): result %s; hands %s; first robber line %s s, first blow taken %s s, first fall %s s, first robber down %s s; most robbers within 2 cells at once %d, within 6 %d; who came %s; hp at the end %s" % [
				pre_name, r, bot.me().slots.slice(4, 6) if bot.me() != null else "-", _fw["line"], _fw["blow"], _fw["fall"], _fw["down"], _fw["near2"], _fw["near6"], (_fw["who"] as Dictionary).keys(),
				bot.me().get("hp") if bot.me() != null else "-"])
		bot.log_line("VERIFY crypt pre-quest fight with %s: %s" % [pre_name, r])
		if r != "won":
			pre_name = ""
		if bot.me() == null or int(bot.me().hp) <= 0 or bot.zone() != "barrow":
			await b._back_in(bot)
	else:
		bot.log_line("VERIFY crypt: no named robber within 30 cells to fell before the quest")
	# 4. His quest.
	var talked: bool = await b._talk_knight(bot, "crypt, before the quest", AstralKnight.ASK_TITLE)
	var took: bool = bot.press("Prove")
	await bot.seconds(2.0)
	var quest: Dictionary = bot.me().get("quest") if bot.me() != null else {}
	bot.press("close")
	if _sword_first and not quest.is_empty():
		await _stair_round(bot)
	var left_at_take: Array = b._unticked(bot)
	bot.log_line("VERIFY crypt quest: talked %s, took %s; quest %s; unticked %s" % [talked, took, JSON.stringify(quest).left(300), left_at_take])
	if quest.is_empty():
		stops.append("the knight's quest wasn't taken (talked %s, Prove pressed %s)" % [talked, took])
	var pre_counts := pre_name.is_empty() or not pre_name in left_at_take
	if not pre_counts:
		stops.append("%s, felled before the quest, is not ticked" % pre_name)
	# 5. The band, then the hand-in.
	if not quest.is_empty():
		_boost_start(bot)  # From the taking on (run 7 fell at the hand-in itself); runs 1-6 showed the band unboosted.
		await b._fights(bot, 12.0)
		_handed_from = bot.now_msec()
		await b._turn_in(bot)
		if _sword_first:
			for i in 2:
				if bot.me() == null or (bot.me().get("quest") as Dictionary).is_empty():
					break
				bot.log_line("VERIFY sword hand-in try %d: in %s at %s; walking back down to hand in" % [i + 2, bot.zone(), bot.cell()])
				await b._turn_in(bot)
	var left: Array = b._unticked(bot)
	var handed: bool = bot.me() != null and (bot.me().get("quest") as Dictionary).is_empty() and not quest.is_empty()
	_crypt_seen(bot, "after the band (left %s, handed in %s)" % [left, handed])
	if not handed:
		stops.append("the quest not handed in (left %s)" % [left])
	else:
		_boost_start(bot)  # From the hand-in on (run 5 fell at the Low Hall's far chest and was carried up to town).
		await _loot(bot, b)
		await _low_hall(bot)
		await _deep(bot, stops)
	# After the reveal: 3 min looking round the hall as a newcomer would, never steered toward the hidden way (dungeon, 11-10):
	# cells within 12 of the knight walked in a fixed spiral order, every told or heard line with draft/cold/air logged.
	if handed and bot.zone() == "barrow":
		var k: GridEntity = bot.find("AstralKnight")
		var centre: Vector2i = k.tile if k != null else bot.cell()
		var looked: Array = []
		var s0: int = bot.now_msec()
		var heard0: int = bot.heard.size()
		var told0: int = bot.told.size()
		var hidden0: int = World.get_links().filter(func(l: Variant) -> bool: return l is Dictionary and bool((l as Dictionary).get("hidden", false))).size() if World.has_method("get_links") else -1
		for r in [4, 8, 12]:
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, -1)]:
				if bot.now_msec() - s0 > 180000:
					break
				var c: Vector2i = centre + d * int(r)
				if World.is_walkable(c):
					await bot.walk_to(c, 1, 20.0)
					looked.append(bot.cell())
		var lines: Array = bot.heard.slice(heard0).map(func(l: Dictionary) -> String: return str(l["text"]))
		lines.append_array(bot.told.slice(told0).map(func(l: Dictionary) -> String: return str(l["text"])))
		bot.log_line("VERIFY crypt looking for the way below: %.0f s, cells %s; lines with draft/cold/air %s; all lines %s; zone now %s" % [(bot.now_msec() - s0) / 1000.0, looked,
			lines.filter(func(t: String) -> bool: return "draft" in t.to_lower() or "draught" in t.to_lower() or "cold" in t.to_lower() or "air" in t.to_lower()), lines.map(func(t: String) -> String: return t.left(80)), bot.zone()])
	# 6. Out by the stair.
	if bot.zone() == "barrow":
		await bot.walk_to(CRYPT_OUT, 0, 120.0)
		await bot.until(func() -> bool: return bot.zone() == "wilds", 30.0)
		await bot.settled()
	_crypt_seen(bot, "out by the stair")
	if bot.zone() != "wilds":
		stops.append("couldn't get out by the stair (in %s at %s)" % [bot.zone(), bot.cell()])
	# 7. The mound outside: the robbers' way in.
	if bot.zone() == "wilds":
		await bot.walk_to(MOUND_LINK, 0, 120.0)
		var in_breach: bool = await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
		await bot.settled()
		_crypt_seen(bot, "through the mound (in %s, %d from %s)" % [in_breach, World.distance(bot.cell(), BREACH_ARRIVAL), BREACH_ARRIVAL])
		await bot.guard(15.0)
		if bot.zone() == "barrow":
			await bot.walk_to(BREACH_OUT, 0, 60.0)
			await bot.until(func() -> bool: return bot.zone() == "wilds", 20.0)
		_crypt_seen(bot, "out of the mound")
	bot.log_line("VERIFY crypt newcomer: %s" % found)
	_names_line(bot, stops)
	bot.log_line("VERIFY crypt verdict: %s%s; knight met before any robber %s; a pre-quest kill counted %s (%s); quest taken %s, handed in %s" % [
		"PASS" if stops.is_empty() and first else "STOPPED: " + "; ".join(stops + ([] if first else ["a robber reached me before the knight"])),
		(" (stand-in gold: %d given by the console at the draugr)" % _stand_in_gold) if _stand_in_gold > 0 else "",
		first, pre_counts, pre_name if not pre_name.is_empty() else "none tried", not quest.is_empty(), handed])


const CRYPT_WORDS := ["crypt", "stair", "below", "beneath", "barrow", "knight", "fallen", "low hall", "tomb", "dead", "robber"]


func _crypt_words(text: String) -> bool:
	var l := text.to_lower()
	return CRYPT_WORDS.any(func(w: String) -> bool: return w in l)


## What a newcomer in Umbrage meets that points at the crypt, never followed: "yes, by ..." or "no (...)".
func _newcomer(bot: Node) -> String:
	var by: Array = []
	# Told since joining (the welcome, hints, the quest card).
	var told: Array = bot.told.filter(func(l: Dictionary) -> bool: return _crypt_words(str(l["text"]))).map(func(l: Dictionary) -> String: return str(l["text"]).left(120))
	var shown: Array = bot.texts().filter(func(t: String) -> bool: return _crypt_words(t)).map(func(t: String) -> String: return t.left(120))
	bot.log_line("VERIFY newcomer told since joining %s; on screen %s" % [told, shown])
	if not told.is_empty():
		by.append("told on joining: %s" % told[0])
	if not shown.is_empty():
		by.append("on screen: %s" % shown[0])
	# Aldous, clicked as a newcomer would.
	var aldous := _find_person(bot, "Aldous")
	if aldous == null:
		await bot.walk_to(Vector2i(196, 199), 3, 90.0)
		await bot.until(func() -> bool: return _find_person(bot, "Aldous") != null, 15.0)
		aldous = _find_person(bot, "Aldous")
	if aldous != null:
		await bot.walk_to(aldous.tile, 2, 60.0)  # A resident talks at 2 (Main.RESIDENT_EARSHOT; physics, 11-11)
		var since: int = bot.now_msec()
		await bot.click(aldous.tile)
		await bot.seconds(4.0)
		var heard: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], str(l["text"]).left(160)])
		var win: Array = []
		for panel_name: String in ["barter_panel", "deal_panel"]:
			var panel: Variant = bot.main.get(panel_name)
			if panel is Control and (panel as Control).is_visible_in_tree():
				win.append_array(bot.texts(panel))
		bot.log_line("VERIFY newcomer Aldous at %s, clicked: heard %s; his window %s; buttons %s" % [aldous.tile, heard, win.map(func(t: String) -> String: return t.left(80)),
			bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"]))])
		var his: Array = heard.filter(func(t: String) -> bool: return _crypt_words(t))
		his.append_array(win.filter(func(t: String) -> bool: return _crypt_words(t)))
		if not his.is_empty():
			by.append("Aldous: %s" % str(his[0]).left(120))
		await bot.key(KEY_ESCAPE)
	else:
		bot.log_line("VERIFY newcomer: no Aldous seen near the temple")
	# The temple's door: does it see the stair?
	var doors: Array = World.get_doors().filter(func(d: Door) -> bool: return World.distance(_door_cell(d), TEMPLE_STAIR) <= 14)
	doors.sort_custom(func(a: Door, b: Door) -> bool: return World.distance(_door_cell(a), TEMPLE_STAIR) < World.distance(_door_cell(b), TEMPLE_STAIR))
	for d: Door in doors.slice(0, 3):
		var outside: Array = []
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if World.is_walkable(_door_cell(d) + step):
				outside.append(_door_cell(d) + step)
		bot.log_line("VERIFY newcomer door %s at %s (open %s): %d cells from the stair; the stair in sight from the door %s, from beside it %s" % [d.key, _door_cell(d), d.open,
			World.distance(_door_cell(d), TEMPLE_STAIR), World.has_line_of_sight(_door_cell(d), TEMPLE_STAIR),
			outside.map(func(c: Vector2i) -> String: return "%s %s" % [c, World.has_line_of_sight(c, TEMPLE_STAIR)])])
		if World.has_line_of_sight(_door_cell(d), TEMPLE_STAIR):
			by.append("the stair in sight from the temple's door %s (%d cells)" % [_door_cell(d), World.distance(_door_cell(d), TEMPLE_STAIR)])
	if doors.is_empty():
		bot.log_line("VERIFY newcomer: no door within 14 cells of the stair")
	# The level's own names near it (places, rooms) and any sign or waystone in sight.
	var level: Dictionary = Level.load_level("wilds")
	var names: Array = []
	for key: String in ["places", "rooms"]:
		var listed: Variant = level.get(key, [])
		var items: Array = (listed as Dictionary).values() if listed is Dictionary else (listed as Array) if listed is Array else []
		for it: Variant in items:
			if _crypt_words(JSON.stringify(it)):
				names.append(JSON.stringify(it).left(160))
	var signs: Array = bot.seen().filter(func(e: GridEntity) -> bool:
		var n := String(e.name).to_lower()
		return ("sign" in n or "waystone" in n or "marker" in n) and World.distance(e.tile, TEMPLE_STAIR) <= 40)
	bot.log_line("VERIFY newcomer: the level's names with crypt words %s; signs within 40 cells %s" % [names, signs.map(func(e: GridEntity) -> String:
		return "%s at %s: %s %s" % [e.name, e.tile, e.get("text"), e.get("words")])])
	for e: GridEntity in signs:
		if _crypt_words("%s %s" % [e.get("text"), e.get("words")]):
			by.append("sign %s at %s" % [e.name, e.tile])
	return ("yes, by " + "; ".join(by)) if not by.is_empty() else "no (nothing told, shown, said by Aldous, signed or in sight from the temple's door points at it)"


# --- past the hand-in: the niche, the Ossuary, the draugr, the remains to Aldous (the coordinator, 11-10 late) ----------------

const CRYPT_NAMES := ["Crypt of the Fallen", "The Low Hall", "Offering stone"]
## A held press straight along the grid, as WASD makes it at the headless view's yaw 0 (Main.wasd_vector).
const PRESS_KEYS := {Vector2i(0, -1): "wd", Vector2i(0, 1): "sa", Vector2i(1, 0): "ds", Vector2i(-1, 0): "wa"}
const OLD_HALL_EDGE := Vector3i(49, 55, 1)
const OLD_HALL_DOOR := Vector2i(49, 55)
const OLD_DRAUGR_HALL := Vector2i(49, 75)
const OLD_DEEP_LINK := Vector2i(49, 77)

var _name_hits := {}
var _barrow_seen: Array = []
var _scan_from := 0
var _scan_timer: Timer = null
var _boosts := 0
var _draugr_logged := false
var _draugr_met := false
## When the hand-in began (dungeon: told lines count from it, not from the niche step).
var _handed_from := 0


func _scan_start(bot: Node) -> void:
	_scan_from = bot.now_msec()
	_scan_timer = Timer.new()
	_scan_timer.wait_time = 1.0
	bot.add_child(_scan_timer)
	_scan_timer.timeout.connect(_scan_tick.bind(bot))
	_scan_timer.start()


func _scan_tick(bot: Node) -> void:
	var lines: Array[String] = []
	lines.append_array(bot.texts())
	for l: Dictionary in bot.told_since(_scan_from):
		lines.append(str(l["text"]))
	for l: Dictionary in bot.heard:
		if int(l["msec"]) >= _scan_from:
			lines.append("%s: %s" % [l["speaker"], l["text"]])
	_scan_from = bot.now_msec()
	for line: String in lines:
		var low := line.to_lower()
		for n: String in CRYPT_NAMES:
			if n.to_lower() in low and not _name_hits.has(n):
				_name_hits[n] = "\"%s\" (in %s at %s)" % [line.left(100), bot.zone(), bot.cell()]
		# The coordinator's ruling (11-11): "my barrow", "Barrow guard", "the barrow's dead", "the barrow post" are intended; the
		# map's "to barrow" is ui-design's fault, logged by its own words and never a stop (the line below keeps it, _names_line skips it).
		if "barrow" in low.replace("my barrow", "").replace("barrow guard", "").replace("barrow's dead", "").replace("barrow post", ""):
			var entry := line.left(160)
			if not _barrow_seen.any(func(e: String) -> bool: return e.begins_with("\"" + entry + "\"")):
				_barrow_seen.append("\"%s\" [in %s at %s]" % [entry, bot.zone(), bot.cell()])


func _names_line(bot: Node, stops: Array) -> void:
	if _scan_timer != null:
		_scan_tick(bot)
	bot.log_line("VERIFY crypt names: %s; \"barrow\" on a player's screen (not \"my barrow\"): %d %s" % [
		"; ".join(CRYPT_NAMES.map(func(n: String) -> String: return "%s %s" % [n, ("seen " + str(_name_hits[n])) if _name_hits.has(n) else "NOT SEEN"])),
		_barrow_seen.size(), _barrow_seen.slice(0, 12)])
	var faults: Array = _barrow_seen.filter(func(e: String) -> bool: return not "to barrow" in e.to_lower())
	if not faults.is_empty():
		_barrow_seen = faults
	elif not _barrow_seen.is_empty():
		bot.log_line("VERIFY crypt names: the map's \"to barrow\" only (ui-design's, logged, not a stop): %s" % [_barrow_seen])
		_barrow_seen = []
	if not _barrow_seen.is_empty():
		stops.append("\"barrow\" on a player's screen %d time(s), first %s" % [_barrow_seen.size(), _barrow_seen[0]])


## Holds [param keys] (WASD letters) for [param secs] through Main's own test walk (Net.test_walk), the body driven as a
## keyboard player's, then lets go and puts the controls back.
func _hold_keys(bot: Node, keys: String, secs: float) -> void:
	var was: Variant = Net.controls
	Net.controls = "wasd"
	Net.test_walk.clear()
	Net.test_walk.append({"keys": keys, "seconds": secs})
	bot.main._walk_index = -1
	await bot.seconds(secs + 0.3)
	Net.test_walk.clear()
	bot.main._walk_index = -1
	Net.controls = was


## The test-only boost (--test-hp, 786): hp set full by the console when under 60%; counted.
func _boost(bot: Node) -> void:
	var me: Player = bot.me()
	if _no_boost:
		if me != null and int(me.hp) > 0 and float(me.hp) < 0.6 * float(me.max_hp):
			if not _dipped:
				_dips += 1
				_dipped = true
		elif me != null:
			_dipped = false
		return
	if me == null or int(me.hp) <= 0 or float(me.hp) >= 0.6 * float(me.max_hp):
		return
	var said: String = await bot.admin("hp Tourbot %d" % int(me.max_hp))
	_boosts += 1
	if _boosts == 1:
		bot.log_line("VERIFY boost (--test-hp, test only): hp %d/%d set full; the console said \"%s\"" % [me.hp, me.max_hp, said.left(100)])


func _told_texts(bot: Node, since: int) -> Array:
	return bot.told_since(since).map(func(l: Dictionary) -> String: return str(l["text"]).left(140))


func _deep(bot: Node, stops: Array) -> void:
	if bot.zone() != "barrow":
		bot.log_line("VERIFY deep: in %s at %s before the niche (a fall); back in by the temple stair" % [bot.zone(), bot.cell()])
		await bot.until(func() -> bool: return bot.me() != null and int(bot.me().hp) > 0, 120.0)
		await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
		await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
		await bot.settled()
	await bot.walk_to(Vector2i(39, 11), 1, 90.0)  # Beside the knight, where his words send me looking.
	var t0: int = bot.now_msec()
	# (a) The hidden niche, pressed blind: the hall's niches nearest first.
	var hall: Rect2i = bot.main.hall_rect("barrow")
	var niches: Array = []
	for key: Vector3i in World.niche_edges:
		var cells := Terrain.edge_cells(key)
		var a_ok: bool = World.is_walkable(cells[0])
		var b_ok: bool = World.is_walkable(cells[1])
		if not a_ok and not b_ok:
			continue
		var stand: Vector2i = cells[0] if a_ok and (not b_ok or (hall.has_point(cells[0]) and not hall.has_point(cells[1])) or (hall.has_point(cells[0]) == hall.has_point(cells[1]) and World.distance(cells[0], bot.cell()) <= World.distance(cells[1], bot.cell()))) else cells[1]
		var other: Vector2i = cells[1] if stand == cells[0] else cells[0]
		if hall != Rect2i() and not hall.grow(1).has_point(stand):
			continue
		if hall == Rect2i() and World.distance(stand, bot.cell()) > 16:
			continue
		niches.append({"key": key, "stand": stand, "dir": other - stand})
	bot.log_line("VERIFY niche: %d niches in the zone, %d in the first hall %s; told since the hand-in %s" % [World.niche_edges.size(), niches.size(),
		hall, _told_texts(bot, t0 - 15000)])
	var found := false
	var presses := 0
	var found_key := Vector3i(-1, -1, -1)
	var stand_at := Vector2i(-1, -1)
	var press_dir := Vector2i.ZERO
	var draft_at := -1
	var draft_lines: Array = bot.told_since(_handed_from, "cool")
	if not draft_lines.is_empty():
		draft_at = 0
		bot.log_line("VERIFY niche: the draft line told %.1f s after the hand-in began, before any press" % ((int(draft_lines[0]["msec"]) - _handed_from) / 1000.0))
	var left := niches.duplicate()
	var order := niches.duplicate()
	var from_cell: Vector2i = bot.cell()
	order.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return Vector2(x["stand"]).distance_squared_to(Vector2(from_cell)) < Vector2(y["stand"]).distance_squared_to(Vector2(from_cell)))
	var hidden: Dictionary = World.hidden_niche()
	bot.log_line("VERIFY niche (logged, not steered by): the hall's niches nearest first from %s %s; the hidden one %s" % [from_cell,
		order.map(func(n: Dictionary) -> String: return "%s>%s" % [n["stand"], n["dir"]]), JSON.stringify(hidden).left(160)])
	while not left.is_empty() and bot.now_msec() - t0 < 480000 and not found:
		var me_at := Vector2(bot.cell())
		left.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return Vector2(x["stand"]).distance_squared_to(me_at) < Vector2(y["stand"]).distance_squared_to(me_at))
		var n: Dictionary = left.pop_front()
		var walked: bool = await bot.walk_to(n["stand"], 0, 40.0)
		var since: int = bot.now_msec()
		await _hold_keys(bot, PRESS_KEYS[n["dir"]], 1.0)
		await bot.seconds(0.8)
		presses += 1
		var told := _told_texts(bot, since)
		if draft_at < 0 and not bot.told_since(_handed_from, "cool").is_empty():
			draft_at = presses
		var door: Door = World.door_on(n["key"])
		found = told.any(func(t: String) -> bool: return "slab swings aside" in t) or (door != null and door.open) or bot.zone() == "barrow_deep"
		bot.log_line("VERIFY niche press %d at %s toward %s (walked %s, at %s): told %s%s" % [presses, n["stand"], n["dir"], walked, bot.cell(), told,
			"; FOUND" if found else ""])
		if found:
			found_key = n["key"]
			stand_at = n["stand"]
			press_dir = n["dir"]
	var secs: float = (bot.now_msec() - t0) / 1000.0
	bot.log_line("VERIFY niche verdict: %s after %.0f s and %d press(es), %d wrong; the draft line %s" % ["FOUND" if found else "NOT FOUND", secs, presses,
		presses - (1 if found else 0), ("told by press %d" % draft_at) if draft_at > 0 else ("told before the first press" if draft_at == 0 else "never told")])
	if not found:
		stops.append("the hidden niche not found by pressing (%d presses, %.0f s)" % [presses, secs])
		return
	# (b) Down the stair behind it.
	if bot.zone() != "barrow_deep":
		await _hold_keys(bot, PRESS_KEYS[press_dir], 3.0)
	var down: bool = await bot.until(func() -> bool: return bot.zone() == "barrow_deep", 10.0)
	if not down:
		var beyond: Vector2i = stand_at + press_dir
		for r in range(1, 6):
			for dx in range(-r, r + 1):
				for dy in range(-r, r + 1):
					var c := beyond + Vector2i(dx, dy)
					if not down and World.is_link_cell(c):
						bot.log_line("VERIFY deep: a link cell at %s, %d from the niche; walked onto" % [c, World.distance(c, beyond)])
						await bot.walk_to(c, 0, 30.0)
						down = await bot.until(func() -> bool: return bot.zone() == "barrow_deep", 10.0)
	await bot.settled()
	var deep_arrival: Vector2i = bot.cell()
	bot.log_line("VERIFY deep arrival: in %s at %s; told %s" % [bot.zone(), deep_arrival, _told_texts(bot, t0)])
	if bot.zone() != "barrow_deep":
		stops.append("the niche's stair took me nowhere (in %s at %s)" % [bot.zone(), bot.cell()])
		return
	# (c) The Ossuary's dead, till the Hall of Fallen Souls opens.
	var lair: Rect2i = bot.main.hall_lair_rect("barrow_deep")
	# Down the spine to the Hall's door, in hops: boosted, fighting what reaches me.
	var t_spine: int = bot.now_msec()
	while bot.now_msec() - t_spine < 300000 and World.distance(bot.cell(), OLD_HALL_DOOR) > 1 and bot.zone() == "barrow_deep":
		await _boost(bot)
		var near: GridEntity = bot.nearest_foe(2)
		if near != null:
			await bot.fight(near, 30.0)
			continue
		await bot.walk_to(OLD_HALL_DOOR, 1, 12.0)
	bot.log_line("VERIFY deep: down the spine to %s in %.0f s, at %s; the dead in view %d" % [OLD_HALL_DOOR, (bot.now_msec() - t_spine) / 1000.0, bot.cell(),
		bot.seen("Monster").filter(func(e: GridEntity) -> bool: return int(e.get("hp")) > 0 and not "raugr" in bot.label(e)).size()])
	var hall_door: Door = World.door_on(OLD_HALL_EDGE)
	var door_at := OLD_HALL_DOOR
	if hall_door == null and lair != Rect2i():
		for d: Door in World.get_doors():
			var cells := Terrain.edge_cells(d.key)
			if lair.grow(1).has_point(cells[0]) != lair.grow(1).has_point(cells[1]) or (lair.has_point(cells[0]) != lair.has_point(cells[1])):
				hall_door = d
				door_at = cells[0] if not lair.has_point(cells[0]) else cells[1]
	bot.log_line("VERIFY deep: the hall %s, its door %s at %s (open %s, lock \"%s\"); the spine's light can't be judged headless" % [lair,
		hall_door.key if hall_door != null else "none found", door_at, hall_door.open if hall_door != null else "-", hall_door.lock if hall_door != null else "-"])
	if hall_door == null:
		stops.append("no door to the Hall of Fallen Souls found (the hall %s)" % lair)
		return
	var hall_key: Variant = hall_door.key  # Kept: the Door object is freed when I leave the zone (crypt_plain's fall, 11-11).
	_boost_start(bot)
	var t1: int = bot.now_msec()
	var kills := 0
	var tried_door := false
	var falls := 0
	while bot.now_msec() - t1 < 900000 and (hall_door == null or not hall_door.open):
		await _boost(bot)
		if bot.me() == null or int(bot.me().hp) <= 0 or bot.zone() != "barrow_deep":
			falls += 1
			bot.log_line("VERIFY deep: fall %d in the Ossuary (in %s), %d of the dead down so far; waiting to stand again" % [falls, bot.zone(), kills])
			await bot.until(func() -> bool: return bot.me() != null and int(bot.me().hp) > 0, 120.0)
			await bot.settled()
			var back: bool = falls <= 2 and await _back_down(bot, stand_at, press_dir)
			if not back:
				stops.append("fell %d time(s) in the Ossuary under the boost (%d of the dead down)" % [falls, kills])
				return
			hall_door = World.door_on(hall_key)
			continue
		var dead: Array = bot.seen("Monster").filter(func(e: GridEntity) -> bool:
			return e.zone == bot.me().zone and int(e.get("hp")) > 0 and not "raugr" in bot.label(e))
		if not tried_door and hall_door != null:
			tried_door = true
			await bot.walk_to(door_at, 0, 60.0)
			var since: int = bot.now_msec()
			await bot.tap_e_door(hall_door)
			await bot.seconds(1.5)
			bot.log_line("VERIFY deep: E at the hall door with %d dead in view: told %s" % [dead.size(), _told_texts(bot, since)])
			continue
		if dead.is_empty():
			var more: bool = await _explore_step(bot, lair)
			if more:
				continue
			await bot.walk_to(door_at, 0, 30.0)
			hall_door = World.door_on(hall_key)
			if hall_door != null and not hall_door.open:
				var since: int = bot.now_msec()
				await bot.tap_e_door(hall_door)
				await bot.seconds(1.0)
				bot.log_line("VERIFY deep: none of the dead in view, E at the door: told %s" % [_told_texts(bot, since)])
			await bot.guard(5.0)
			continue
		dead.sort_custom(func(x: GridEntity, y: GridEntity) -> bool: return World.distance(x.tile, bot.cell()) < World.distance(y.tile, bot.cell()))
		var r: String = await bot.fight(dead[0], 60.0)
		if r == "won" or r == "lost":  # dungeon: a foe gone from sight mid-fight here is a kill (8 respawns after run 4's door).
			kills += 1
		if kills % 5 == 1 and (r == "won" or r == "lost"):
			bot.log_line("VERIFY deep: %d of the dead down, %d in view, %.0f s in" % [kills, dead.size() - 1, (bot.now_msec() - t1) / 1000.0])
		if hall_door != null:
			hall_door = World.door_on(hall_key)
	bot.log_line("VERIFY deep: the hall door %s after %.0f s, %d of the dead down, %d boost(s)" % ["OPEN" if hall_door != null and hall_door.open else "SHUT",
		(bot.now_msec() - t1) / 1000.0, kills, _boosts])
	if hall_door == null or not hall_door.open:
		stops.append("the Hall of Fallen Souls stayed shut (%d of the dead down in %.0f s under the boost)" % [kills, (bot.now_msec() - t1) / 1000.0])
		return
	# (d) The draugr.
	var into: Vector2i = lair.get_center() if lair != Rect2i() else OLD_DRAUGR_HALL
	await bot.walk_to(into, 6, 60.0)
	# His deal (dungeon, 11-11): clicked, "Face the draugr" bought with the purse (10/50/100: easy/normal/hard); only a paid pact
	# beaten gives the remains. Refuse is logged, never pressed.
	await bot.until(func() -> bool: return not bot.seen("raugr").is_empty(), 30.0)
	var purse := int(bot.main.gold)
	if purse < 10:
		var said: String = await bot.admin("gold Tourbot %d tour" % (10 - purse))
		await bot.until(func() -> bool: return int(bot.main.gold) >= 10, 5.0)
		bot.log_line("VERIFY deep: my purse %d after the band, under his least deal; %d given by the console (a stand-in, logged: \"%s\"), now %d" % [purse,
			10 - purse, said.left(80), int(bot.main.gold)])
		_stand_in_gold = 10 - purse
	bot.log_line("VERIFY deep: the purse at the draugr before any gift: %d (a newcomer's, looted: chest %d, piles %d)" % [purse, _loot_chest, _loot_piles])
	var dr: Array = bot.seen("raugr")
	if dr.is_empty():
		stops.append("no draugr seen in his Hall")
		return
	var d_since: int = bot.now_msec()
	await bot.click((dr[0] as GridEntity).tile)
	await bot.until(func() -> bool: return bot.buttons().any(func(x: Dictionary) -> bool: return str(x["text"]).begins_with("Face the draugr") or str(x["text"]).ends_with(" gold")), 10.0)
	var d_labels: Array = bot.buttons().map(func(x: Dictionary) -> String: return str(x["text"]))
	bot.log_line("VERIFY deep: the draugr clicked from %s (%d off): heard %s; buttons %s; purse %d" % [bot.cell(), World.distance((dr[0] as GridEntity).tile, bot.cell()),
		bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= d_since).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], str(l["text"]).left(120)]),
		d_labels, int(bot.main.gold)])
	var faced := false
	var pick := ""
	for lab: String in d_labels:
		if pick.is_empty() and lab.begins_with("Face the draugr"):
			pick = lab
	if pick.is_empty():
		# Run 6 on d83a5a393: his offers read "10 gold", "50 gold", "100 gold", "Refuse": the least my purse pays.
		var best := 1 << 30
		for lab: String in d_labels:
			if lab.ends_with(" gold") and lab.get_slice(" ", 0).is_valid_int():
				var cost := lab.get_slice(" ", 0).to_int()
				if cost <= int(bot.main.gold) and cost < best:
					best = cost
					pick = lab
	if _refuse and "Refuse" in d_labels:
		pick = "Refuse"  # The coordinator's spare run (11-11): what Refuse does.
	if not pick.is_empty():
		faced = bot.press(pick)
	bot.log_line("VERIFY deep: his offer chosen \"%s\" (purse %d)" % [pick, int(bot.main.gold)])
	await bot.seconds(2.0)
	bot.log_line("VERIFY deep: \"Face the draugr\" pressed %s; purse now %d; heard %s; told %s" % [faced, int(bot.main.gold),
		bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= d_since).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], str(l["text"]).left(120)]),
		_told_texts(bot, d_since)])
	if not faced:
		stops.append("no \"Face the draugr\" offer when he was clicked (buttons %s)" % [d_labels])
		return
	if _refuse:
		await _refuse_watch(bot, d_since)
		if not _refuse_again:
			return
		if not await _ask_again(bot):
			stops.append("asked again after his rest: no gold deal taken (see VERIFY again)")
			return
	var t2: int = bot.now_msec()
	var yielded := false
	while bot.now_msec() - t2 < 720000 and not yielded:
		await _boost(bot)
		if bot.me() == null or int(bot.me().hp) <= 0:
			stops.append("fell to the draugr under the boost")
			return
		var him: Array = bot.seen("raugr").filter(func(e: GridEntity) -> bool: return e.get("hp") == null or int(e.get("hp")) > 0)
		if him.is_empty() and not _draugr_logged:
			_draugr_logged = true
			bot.log_line("VERIFY deep: no draugr in view at %s; within 12: %s" % [bot.cell(), bot.seen().filter(func(e: GridEntity) -> bool:
				return World.distance(e.tile, bot.cell()) <= 12).map(func(e: GridEntity) -> String: return "%s at %s hp %s" % [bot.label(e), e.tile, e.get("hp")])])
		elif not him.is_empty() and not _draugr_met:
			_draugr_met = true
			bot.log_line("VERIFY deep: the draugr %s at %s hp %s, %d off" % [bot.label(him[0]), him[0].tile, him[0].get("hp"), World.distance(him[0].tile, bot.cell())])
		yielded = not bot.told_since(t2, "draugr yields").is_empty() or _slot_of(bot, str(World.RELIC)) >= 0
		if yielded:
			break
		if him.is_empty():
			var others: Array = bot.seen("Monster").filter(func(e: GridEntity) -> bool: return int(e.get("hp")) > 0 and World.distance(e.tile, bot.cell()) <= 6)
			if not others.is_empty():
				await bot.fight(others[0], 30.0)
			else:
				await bot.walk_to(into, 2, 20.0)
				await bot.seconds(1.0)
			continue
		await bot.fight(him[0], 40.0, 0.0)
	await bot.seconds(2.0)
	if not yielded:
		await bot.until(func() -> bool: return _slot_of(bot, str(World.RELIC)) >= 0, 10.0)
		yielded = _slot_of(bot, str(World.RELIC)) >= 0
	var relic_slot := _slot_of(bot, str(World.RELIC))
	bot.log_line("VERIFY deep: the draugr %s after %.0f s, %d boost(s) in all; told %s; the remains in slot %d" % ["YIELDED" if yielded else "STANDS",
		(bot.now_msec() - t2) / 1000.0, _boosts, _told_texts(bot, t2), relic_slot])
	if not yielded or relic_slot < 0:
		stops.append("the draugr not beaten or no remains taken (yielded %s, slot %d)" % [yielded, relic_slot])
		return
	# (e) Back up to the town: the hall's own way up if there is one, else back the way I came.
	var t3: int = bot.now_msec()
	await bot.walk_to(OLD_DEEP_LINK, 0, 60.0)
	var up: bool = await bot.until(func() -> bool: return bot.zone() != "barrow_deep", 15.0)
	if up:
		await bot.settled()
		bot.log_line("VERIFY deep: the shortcut %s came up in %s at %s (maps: barrow from_deep (31, 8) since 832); told %s" % [OLD_DEEP_LINK, bot.zone(), bot.cell(),
			_told_texts(bot, t3)])
		if bot.zone() == "barrow":
			await bot.walk_to(CRYPT_OUT, 0, 120.0)
			up = await bot.until(func() -> bool: return bot.zone() == "wilds", 30.0)
			await bot.settled()
			bot.log_line("VERIFY deep: out by %s into %s at %s (maps: from_crypt (198, 199))" % [CRYPT_OUT, bot.zone(), bot.cell()])
	if not up:
		bot.log_line("VERIFY deep: no way up at %s (in %s at %s); back by the stair I came down" % [OLD_DEEP_LINK, bot.zone(), bot.cell()])
		await bot.walk_to(deep_arrival, 0, 120.0)
		for r in range(0, 4):
			for dx in range(-r, r + 1):
				for dy in range(-r, r + 1):
					var c := deep_arrival + Vector2i(dx, dy)
					if bot.zone() == "barrow_deep" and World.is_link_cell(c):
						await bot.walk_to(c, 0, 20.0)
						await bot.until(func() -> bool: return bot.zone() != "barrow_deep", 10.0)
		await bot.settled()
		if bot.zone() == "barrow":
			await bot.walk_to(CRYPT_OUT, 0, 120.0)
			up = await bot.until(func() -> bool: return bot.zone() == "wilds", 30.0)
	await bot.settled()
	bot.log_line("VERIFY deep: up in %s at %s after %.0f s; told %s" % [bot.zone(), bot.cell(), (bot.now_msec() - t3) / 1000.0, _told_texts(bot, t3)])
	if bot.zone() != "wilds":
		stops.append("couldn't get back up to the town with the remains (in %s at %s)" % [bot.zone(), bot.cell()])
		return
	# (f) Aldous at the temple's altar.
	var aldous := _find_person(bot, "Aldous")
	if aldous == null:
		await bot.walk_to(Vector2i(196, 199), 3, 90.0)
		await bot.until(func() -> bool: return _find_person(bot, "Aldous") != null, 20.0)
		aldous = _find_person(bot, "Aldous")
	if aldous == null:
		stops.append("no Aldous found to bring the remains to")
		return
	await bot.walk_to(aldous.tile, 2, 60.0)  # A resident talks at 2 (Main.RESIDENT_EARSHOT; physics, 11-11)
	var since: int = bot.now_msec()
	var got: Array = []
	var hook := func(kind: String, data: Dictionary) -> void:
		if kind == "offers":
			got.append(data)
	Net.message_received.connect(hook)
	await bot.click(aldous.tile)  # Still carrying the remains, no drag first (dungeon, 11-11).
	var labels: Array = []
	var shown: bool = await bot.until(func() -> bool:
		labels = bot.buttons().map(func(x: Dictionary) -> String: return str(x["text"]))
		return labels.any(func(t: String) -> bool: return "remains" in t.to_lower()), 10.0)
	bot.log_line("VERIFY altar: clicked Aldous carrying the remains: a remains button within 10 s %s; buttons %s; the window's texts %s; offers messages %s; the HUD's standing \"%s\"" % [shown,
		labels, bot.texts(bot.main.barter_panel).slice(0, 12) if bot.main.barter_panel.is_visible_in_tree() else "(not open)",
		got.map(func(d: Dictionary) -> Array: return (d.get("offers", []) as Array).map(func(o: Variant) -> String: return str(o.get("title", o.get("words", ""))) if o is Dictionary else str(o))),
		bot.main.standing_title])
	Net.message_received.disconnect(hook)
	var how := "none"
	for words: String in ["remains", "relic", "knight", "lay", "altar"]:
		var hit: Array = labels.filter(func(t: String) -> bool: return words in t.to_lower())
		if how == "none" and not hit.is_empty() and bot.press(str(hit[0])):
			how = "the button \"%s\"" % hit[0]
	if how == "none" and "remains" in str(bot.main.standing_title).to_lower():
		await bot.key(KEY_Y)  # 536: an offer standing on the HUD is taken by "yes".
		how = "Y on the HUD's standing \"%s\"" % bot.main.standing_title
	await bot.seconds(2.0)
	if _slot_of(bot, str(World.RELIC)) >= 0:
		var at := _slot_of(bot, str(World.RELIC))
		bot.main._transfer(bot.me(), at, aldous, -1)
		how = "dragged onto him" if how == "none" else how + ", then dragged onto him"
		await bot.seconds(3.0)
	var heard: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], str(l["text"]).left(160)])
	var home := heard.any(func(t: String) -> bool: return "home at last" in t)
	bot.log_line("VERIFY altar: Aldous at %s; his buttons %s; given by %s; the remains still held %s; heard %s; told %s" % [aldous.tile, labels, how,
		_slot_of(bot, str(World.RELIC)) >= 0, heard, _told_texts(bot, since)])
	await bot.key(KEY_ESCAPE)
	if not home:
		stops.append("the remains not laid on the altar by Aldous (by %s)" % how)
	bot.log_line("VERIFY deep verdict: %s; the whole way after the hand-in %.0f s, %d boost(s)" % ["CLOSED at the altar" if home else "NOT CLOSED",
		(bot.now_msec() - t0) / 1000.0, _boosts])


var _explore: Array = []
var _explore_init := false


## One step of looking round the Ossuary for the dead that hold the Hall's door: the nearest floor waypoint not yet near (every
## 6 cells, outside [param lair]); false once all are seen.
func _explore_step(bot: Node, lair: Rect2i) -> bool:
	if not _explore_init:
		_explore_init = true
		for c: Vector2i in World.floor_cells():
			if c.x % 6 == 0 and c.y % 6 == 0 and not lair.grow(1).has_point(c):
				_explore.append(c)
		bot.log_line("VERIFY deep explore: none of the dead in view; %d waypoints over the Ossuary's floor" % _explore.size())
	if _explore.is_empty():
		return false
	_explore.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return World.distance(a, bot.cell()) < World.distance(b, bot.cell()))
	var to: Vector2i = _explore.pop_front()
	var ok: bool = await bot.walk_to(to, 2, 40.0)
	var here: Vector2i = bot.cell()
	_explore = _explore.filter(func(c: Vector2i) -> bool: return World.distance(c, here) > 4)
	bot.log_line("VERIFY deep explore: to %s (got there %s, at %s); %d waypoints left" % [to, ok, here, _explore.size()])
	return true


func _door_cell(d: Door) -> Vector2i:
	return Terrain.edge_cells(d.key)[0]


const LOW_HALL := Rect2i(30, 24, 18, 14)


## Into the lower room (its name and the offering stone's label seen or not by the scan), boosted, fighting what reaches me.
func _low_hall(bot: Node) -> void:
	var t: int = bot.now_msec()
	var mid: Vector2i = LOW_HALL.get_center()
	while bot.now_msec() - t < 180000 and not LOW_HALL.has_point(bot.cell()) and bot.zone() == "barrow":
		await _boost(bot)
		var near: GridEntity = bot.nearest_foe(2)
		if near != null:
			await bot.fight(near, 30.0)
			continue
		await bot.walk_to(mid, 2, 12.0)
	await bot.seconds(2.0)
	var stones: Array = bot.seen().filter(func(e: GridEntity) -> bool: return "offering" in bot.label(e).to_lower() or "offering" in String(e.name).to_lower())
	bot.log_line("VERIFY low hall: in it %s at %s after %.0f s, %d boost(s) so far; offering things seen %s; names so far %s" % [LOW_HALL.has_point(bot.cell()),
		bot.cell(), (bot.now_msec() - t) / 1000.0, _boosts, stones.map(func(e: GridEntity) -> String: return "%s \"%s\" at %s" % [e.name, bot.label(e), e.tile]), _name_hits.keys()])
	if not stones.is_empty():
		var stone: GridEntity = stones[0]
		var since: int = bot.now_msec()
		await bot.click(stone.tile)  # One click (779): it walks beside and opens.
		await bot.until(func() -> bool: return bot.main.pack_panel.other == stone, 10.0)
		_scan_tick(bot)
		bot.log_line("VERIFY low hall: the stone clicked: told %s; on screen with offering %s" % [_told_texts(bot, since),
			bot.texts().filter(func(x: String) -> bool: return "offering" in x.to_lower()).map(func(x: String) -> String: return x.left(100))])
		_chest_click_log(bot, stone, "the Offering stone")
		await bot.key(KEY_ESCAPE)
		await bot.seconds(1.0)
		var others: Array = bot.seen().filter(func(e: GridEntity) -> bool: return e is Chest and e != stone and e.zone == bot.me().zone)
		others.sort_custom(func(x: GridEntity, y: GridEntity) -> bool: return World.distance(x.tile, bot.cell()) < World.distance(y.tile, bot.cell()))
		if not others.is_empty():
			var other: GridEntity = others[0]
			await bot.walk_to(_near_cell(bot, other.tile), 0, 40.0)
			await bot.click(other.tile)
			await bot.until(func() -> bool: return bot.main.pack_panel.other == other, 10.0)
			_chest_click_log(bot, other, "for comparison, %s" % other.name)
			await bot.key(KEY_ESCAPE)
		else:
			bot.log_line("VERIFY low hall: no other chest seen in the crypt to compare")


func _chest_click_log(bot: Node, chest: GridEntity, what: String) -> void:
	var pp: Variant = bot.main.get("pack_panel")
	var other: Variant = pp.get("other") if pp != null else null
	var title: Variant = pp.get("_other_title") if pp != null else null
	bot.log_line("VERIFY chest click (%s at %s): me at %s, %d off, reaches %s; the pack panel shown %s, other %s, its title \"%s\"; slots %s; panel texts %s" % [what,
		chest.tile, bot.cell(), World.distance(chest.tile, bot.cell()), World.reaches(bot.me(), chest),
		(pp as Control).is_visible_in_tree() if pp is Control else "-", (other as Node).name if other is Node else "none",
		(title as Label).text if title is Label else "-", chest.get("slots"), bot.texts(pp as Node).slice(0, 12) if pp is Node else []])


var _boost_timer: Timer = null
var _boosting := false


func _boost_start(bot: Node) -> void:
	if _boost_timer != null:
		return
	_boost_timer = Timer.new()
	_boost_timer.wait_time = 0.5
	bot.add_child(_boost_timer)
	_boost_timer.timeout.connect(_boost_tick.bind(bot))
	_boost_timer.start()
	bot.log_line("VERIFY boost: now every 0.5 s (--test-hp, test only)")


func _boost_tick(bot: Node) -> void:
	if _boosting:
		return
	_boosting = true
	await _boost(bot)
	_boosting = false


## Back down after a fall, the way a player comes: the temple stair, the hidden niche pressed again from [param stand] toward
## [param dir], the spine to the Hall's door. Whether I got back to the Ossuary.
func _back_down(bot: Node, stand: Vector2i, dir: Vector2i) -> bool:
	var t: int = bot.now_msec()
	if bot.zone() == "wilds":
		await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
		await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
		await bot.settled()
	if bot.zone() == "barrow":
		await bot.walk_to(stand, 0, 90.0)
		await _hold_keys(bot, PRESS_KEYS[dir], 3.0)
		await bot.until(func() -> bool: return bot.zone() == "barrow_deep", 10.0)
		await bot.settled()
	var ok: bool = bot.zone() == "barrow_deep"
	if ok:
		var t_spine: int = bot.now_msec()
		while bot.now_msec() - t_spine < 180000 and World.distance(bot.cell(), OLD_HALL_DOOR) > 1 and bot.zone() == "barrow_deep":
			var near: GridEntity = bot.nearest_foe(2)
			if near != null:
				await bot.fight(near, 30.0)
				continue
			await bot.walk_to(OLD_HALL_DOOR, 1, 12.0)
	bot.log_line("VERIFY deep: back down %s in %.0f s, in %s at %s" % [ok, (bot.now_msec() - t) / 1000.0, bot.zone(), bot.cell()])
	return ok and bot.zone() == "barrow_deep"


# --- a plain chest opened by a click, on the release (the coordinator, 11-11) -----------------------------------------------

func _chest_open(bot: Node) -> void:
	await bot.admin("hour 10")
	var out: Array = []
	var tried: Array = []
	for round in 2:
		var chests: Array = bot.seen().filter(func(e: GridEntity) -> bool:
			var n := String(e.name).to_lower()
			return e is Chest and not e in tried and not "locker" in n and not (e as Chest).temple and e.zone == bot.me().zone)
		chests.sort_custom(func(x: GridEntity, y: GridEntity) -> bool: return World.distance(x.tile, bot.cell()) < World.distance(y.tile, bot.cell()))
		if chests.is_empty():
			bot.log_line("VERIFY chest: no plain chest seen (round %d)" % round)
			break
		var chest: GridEntity = chests[0]
		tried.append(chest)
		await bot.walk_to(_near_cell(bot, chest.tile), 0, 90.0)  # Near, never its own cell: walk_to clicks its goal (779).
		await bot.seconds(1.0)
		var since: int = bot.now_msec()
		var from: Vector2i = bot.cell()
		await bot.click(chest.tile)
		var opened: bool = await bot.until(func() -> bool: return bot.main.pack_panel.other == chest, 10.0)
		var took: float = (bot.now_msec() - since) / 1000.0
		await bot.seconds(0.5)
		_chest_click_log(bot, chest, "one click from %s, %s after %.1f s" % [from, "OPENED" if opened else "NOT opened", took])
		out.append("%s at %s: %s (%.1f s)" % [chest.name, chest.tile, "opened" if opened else "NOT opened", took])
		await bot.key(KEY_ESCAPE)
		await bot.seconds(1.0)
	bot.log_line("VERIFY chest verdict: %s" % (" | ".join(out) if not out.is_empty() else "can't judge (no plain chest seen)"))


## A floor cell 2 or 3 off [param tile], the nearest to me: where to stand before a player's one click on it.
func _near_cell(bot: Node, tile: Vector2i) -> Vector2i:
	var best := tile
	var best_d := 1 << 30
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			var c := tile + Vector2i(dx, dy)
			var off := maxi(absi(dx), absi(dy))
			if off < 2 or not World.is_walkable(c):
				continue
			var d: int = World.distance(c, bot.cell())
			if d < best_d:
				best_d = d
				best = c
	return best


var _stand_in_gold := 0
var _loot_chest := 0
var _loot_piles := 0


## As a newcomer loots after the band: the robbers' camp chest with Brand's key, then the band's piles.
func _loot(bot: Node, b: Object) -> void:
	var t: int = bot.now_msec()
	var before := int(bot.main.gold)
	bot.log_line("VERIFY loot: purse %d after the hand-in; Brand's key held %s" % [before, "camp_key" in str(bot.me().get("slots"))])
	if "camp_key" in str(bot.me().get("slots")):
		await b._chest(bot)
	_loot_chest = int(bot.main.gold) - before
	bot.log_line("VERIFY loot: the camp chest gave %d (purse %d)" % [_loot_chest, int(bot.main.gold)])
	if bot.zone() != "barrow":
		return
	# The band's piles (GroundPile: no GridEntity; the zone keeps them by cell, World.zone.piles).
	var cells: Array = []
	for c: Vector2i in World.zone.piles:
		cells.append(c)
	var here: Vector2i = bot.cell()
	cells.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return World.distance(x, here) < World.distance(y, here))
	bot.log_line("VERIFY loot: %d piles in the crypt: %s" % [cells.size(), cells.slice(0, 10).map(func(c: Vector2i) -> String:
		var pile: Node = World.zone.piles.get(c)
		return "%s gold %s things %s" % [c, pile.get("gold") if pile != null else "-", pile.get("ids") if pile != null else "-"])])
	var g0 := int(bot.main.gold)
	for at: Vector2i in cells.slice(0, 5):
		if bot.now_msec() - t > 180000 or bot.zone() != "barrow":
			break
		var pg := int(bot.main.gold)
		await bot.walk_to(at, 0, 40.0)
		await bot.seconds(1.0)
		var walked_gold := int(bot.main.gold) - pg
		var opened := false
		var pile: Node = World.zone.piles.get(at)
		if pile != null and walked_gold == 0:
			await bot.click(at)
			opened = await bot.until(func() -> bool: return bot.main.pack_panel.other != null and bot.main.pack_panel.other == World.zone.piles.get(at), 4.0)
			await bot.seconds(1.0)
			if opened:
				bot.log_line("VERIFY loot: the pile at %s opened: panel texts %s" % [at, bot.texts(bot.main.pack_panel).slice(0, 10)])
				await bot.key(KEY_ESCAPE)
		bot.log_line("VERIFY loot: pile at %s: walked onto (+%d gold), clicked open %s; purse %d; left there %s" % [at, walked_gold, opened, int(bot.main.gold),
			World.zone.piles.has(at)])
	_loot_piles = int(bot.main.gold) - g0
	bot.log_line("VERIFY loot verdict: purse %d -> %d in %.0f s (the chest %d, the piles %d)" % [before, int(bot.main.gold), (bot.now_msec() - t) / 1000.0, _loot_chest, _loot_piles])


var _refuse := false


## After "Refuse" (the coordinator, 11-11): does he fight, at what, how it ends, and does clicking him again offer the deal?
func _refuse_watch(bot: Node, since: int) -> void:
	var t: int = bot.now_msec()
	var respect := false
	var hp_seen: Array = []
	while bot.now_msec() - t < 300000 and not respect:
		if bot.me() == null or int(bot.me().hp) <= 0 or bot.zone() != "barrow_deep":
			bot.log_line("VERIFY refuse: down or out (in %s)" % bot.zone())
			break
		var him: Array = bot.seen("raugr")
		respect = bot.heard.any(func(l: Dictionary) -> bool: return int(l["msec"]) >= since and "respect" in str(l["text"]))
		if respect or him.is_empty():
			if him.is_empty():
				await bot.seconds(1.0)
			continue
		hp_seen.append(str((him[0] as GridEntity).get("hp")))
		await bot.fight(him[0], 20.0, 0.0)
	await bot.seconds(3.0)
	var heard: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], str(l["text"]).left(140)])
	var hall: Door = World.door_on(OLD_HALL_EDGE)
	bot.log_line("VERIFY refuse: fought %.0f s; his hp as I struck %s; heard %s; told %s; the Hall's door %s; the remains held %s" % [(bot.now_msec() - t) / 1000.0,
		hp_seen.slice(0, 20), heard, _told_texts(bot, since), ("open" if hall.open else "shut, lock \"%s\"" % hall.lock) if hall != null else "-",
		_slot_of(bot, str(World.RELIC)) >= 0])
	# Asked again: clicked once more.
	var dr: Array = bot.seen("raugr")
	var labels: Array = []
	if not dr.is_empty() and bot.zone() == "barrow_deep":
		var again: int = bot.now_msec()
		await bot.click((dr[0] as GridEntity).tile)
		await bot.seconds(4.0)
		labels = bot.buttons().map(func(x: Dictionary) -> String: return str(x["text"]))
		bot.log_line("VERIFY refuse: clicked again: buttons %s; heard %s" % [labels, bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= again).map(func(l: Dictionary) -> String:
			return "%s: %s" % [l["speaker"], str(l["text"]).left(140)])])
		await bot.key(KEY_ESCAPE)
	bot.log_line("VERIFY refuse verdict: he fought %s; ended with his respect %s; remains %s; asked again: %s" % [not hp_seen.is_empty(), respect,
		_slot_of(bot, str(World.RELIC)) >= 0, labels if not labels.is_empty() else "not asked (he wasn't in view)"])



# --- a robber routed in the crypt: which way out he takes (the coordinator, 11-11; not a gate) ---------------------------

func _rout(bot: Node) -> void:
	await bot.admin("hour 10")
	_since = bot.now_msec()
	await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	_boost_start(bot)
	var ways: Variant = World.fields.get("way_out_cells") if World.get("fields") != null else null
	bot.log_line("VERIFY rout: in %s at %s; the level's ways out (client's fields) %s" % [bot.zone(), bot.cell(), ways])
	var results: Array = []
	var tried: Array = []
	for round in 3:
		if bot.zone() != "barrow" or bot.now_msec() - _since > 900000:
			break
		var band: Array = bot.seen("robber").filter(func(e: GridEntity) -> bool: return e is Monster and int(e.hp) > 0 and e.get("boss") != true and not e in tried)
		band.sort_custom(func(x: GridEntity, y: GridEntity) -> bool: return World.distance(x.tile, bot.cell()) < World.distance(y.tile, bot.cell()))
		if band.is_empty():
			bot.log_line("VERIFY rout: no robber left in sight (round %d)" % round)
			break
		var him: GridEntity = band[0]
		tried.append(him)
		var who := "%s (%s)" % [him.get("given_name"), him.name]
		var foe_name := String(him.name)
		var away0: int = bot.server_lines("%s got away" % foe_name).size()
		bot.log_line("VERIFY rout: striking %s at %s, hp %s/%s, me at %s" % [who, him.tile, him.hp, him.get("max_hp"), bot.cell()])
		var t: int = bot.now_msec()
		var blows: Array = []
		var broke := false
		while bot.now_msec() - t < 120000 and is_instance_valid(him) and him.spawned and int(him.hp) > 0:
			if int(him.get("alert")) == 4:
				broke = true
				break
			var r: String = await bot.fight(him, 1.6, 0.0, 1.5)
			if is_instance_valid(him):
				blows.append("%s/%s" % [him.hp, him.get("max_hp")])
			if r in ["died", "won", "escaped", "lost"]:
				break
		if not broke or not is_instance_valid(him):
			bot.log_line("VERIFY rout: %s didn't break (hp after each go %s; %s)" % [who, blows, "gone" if not is_instance_valid(him) or not him.spawned else "hp %s" % him.hp])
			results.append("%s: no rout (%s)" % [who, blows.slice(-4)])
			continue
		var from: Vector2i = him.tile
		var me_at: Vector2i = bot.cell()
		bot.log_line("VERIFY rout: %s BROKE at %s, hp %s/%s, me at %s (hp after each go %s); left alone now" % [who, from, him.hp, him.get("max_hp"), me_at, blows])
		var track: Array = []
		var t2: int = bot.now_msec()
		var last: Vector2i = from
		while bot.now_msec() - t2 < 90000:
			if bot.server_lines("%s got away" % foe_name).size() > away0:
				break
			if is_instance_valid(him) and him.spawned:
				if him.tile != last:
					last = him.tile
					track.append(last)
			await bot.seconds(0.5)
		var away: Array = bot.server_lines("%s got away" % foe_name)
		var said: String = str(away.back()).strip_edges() if away.size() > away0 else "(no \"got away\" line in 90 s)"
		bot.log_line("VERIFY rout: %s from %s ran %s (last seen %s, %d from the temple stair's arrival %s); the server: %s" % [who, from,
			track.slice(0, 40), last, World.distance(last, CHAPEL_ARRIVAL), CHAPEL_ARRIVAL, said])
		results.append("%s broke at %s -> %s" % [who, from, said])
	bot.log_line("VERIFY rout verdict: %s" % (" | ".join(results) if not results.is_empty() else "can't judge (no robber struck)"))


var _refuse_again := false


## After Refuse and his respect: wait out his rest where I stand, then click him and pay his least deal (10). Whether he came
## back and took it.
func _ask_again(bot: Node) -> bool:
	var t: int = bot.now_msec()
	var back := false
	while bot.now_msec() - t < 480000:
		var dr: Array = bot.seen("raugr").filter(func(e: GridEntity) -> bool: return e.spawned and not bool(e.get("gone")))
		if not dr.is_empty():
			back = true
			break
		await bot.seconds(5.0)
	var waited: float = (bot.now_msec() - t) / 1000.0
	if not back:
		bot.log_line("VERIFY again: he didn't come back in %.0f s (in %s at %s)" % [waited, bot.zone(), bot.cell()])
		return false
	var him: GridEntity = bot.seen("raugr").filter(func(e: GridEntity) -> bool: return e.spawned and not bool(e.get("gone")))[0]
	bot.log_line("VERIFY again: he is back after %.0f s at %s (hp %s, peaceable %s); me at %s, purse %d" % [waited, him.tile, him.get("hp"), him.get("peaceable"),
		bot.cell(), int(bot.main.gold)])
	var since: int = bot.now_msec()
	await bot.click(him.tile)
	await bot.until(func() -> bool: return bot.buttons().any(func(x: Dictionary) -> bool: return str(x["text"]).ends_with(" gold")), 10.0)
	var labels: Array = bot.buttons().map(func(x: Dictionary) -> String: return str(x["text"]))
	var pick := ""
	for lab: String in labels:
		if pick.is_empty() and lab.ends_with(" gold") and lab.get_slice(" ", 0).is_valid_int() and lab.get_slice(" ", 0).to_int() <= int(bot.main.gold):
			pick = lab
	var pressed: bool = not pick.is_empty() and bot.press(pick)
	await bot.seconds(2.0)
	bot.log_line("VERIFY again: clicked: buttons %s; pressed \"%s\" %s; purse %d; heard %s; told %s" % [labels, pick, pressed, int(bot.main.gold),
		bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], str(l["text"]).left(120)]),
		_told_texts(bot, since)])
	return pressed



## The windows open on my screen (the game menu, the pack, the barter and deal windows, the other panels Main holds).
func _panels(bot: Node) -> Array:
	var out: Array = []
	for name: String in ["game_menu", "pack_panel", "barter_panel", "deal_panel", "find_panel", "card_page", "town_panel", "world_map_panel", "note_sheet", "admin_panel", "options_panel", "hint_panel"]:
		var c: Variant = bot.main.get(name)
		# The barter window is a whole-screen Control that is always visible; is_open() says whether its box shows.
		if c is BarterPanel and not (c as BarterPanel).is_open():
			continue
		if c is Control and (c as Control).is_visible_in_tree():
			out.append(name)
	return out


## Esc as a player presses it, one at a time, till no window is open (four at most). What's still open.
func _close_panels(bot: Node) -> Array:
	var open := _panels(bot)
	var tries := 0
	while not open.is_empty() and tries < 4:
		tries += 1
		await bot.key(KEY_ESCAPE)
		await bot.seconds(0.5)
		open = _panels(bot)
	if tries > 0:
		bot.log_line("VERIFY panels: %d Esc press(es); still open %s" % [tries, open])
	return open



# --- her fishing on v0.1.211 (Jeff's third report; companions' 805 amended (13), (14)) ------------------------------------

func _comp_fish(bot: Node) -> void:
	await bot.admin("hour 9")
	_since = bot.now_msec()
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	if pet == null:
		bot.log_line("VERIFY comp_fish verdict: can't judge (no companion)")
		return
	var view: Node = bot.main.get("_client3d")
	var fv: Node = view.get("fishing_view") if view != null else null
	bot.log_line("VERIFY comp_fish: companion %s; FishingView %s (stills %s)" % [bot.label(pet), fv != null, "on" if fv != null else "off: headless"])
	await bot.admin("gold Tourbot 20 tour")
	var bp: BarterPanel = bot.main.barter_panel
	for n in 2:
		var rolf := await _open_rolf(bot)
		if rolf == null or not bp.is_open():
			break
		for w: Dictionary in bp.wares:
			if "rod" in bp.box_words("ware", w.get("id")).to_lower():
				bp.click_box("ware", w.get("id"))
				await bot.frames(3)
				if not bp._button.disabled and bp.button_shown().begins_with("Buy"):
					bp._button.pressed.emit()
				break
		await bot.seconds(2.0)
		bot.log_line("VERIFY comp_fish: rod buy %d: purse %d, rods held %d" % [n + 1, int(bot.main.gold), Array(bot.me().slots).filter(func(x: Variant) -> bool: return "rod" in str(x)).size()])
		await _close_panels(bot)
	var rods: Array = []
	for i in bot.me().slots.size():
		if "rod" in str(bot.me().slots[i]):
			rods.append(i)
	if rods.size() < 2:
		bot.log_line("VERIFY comp_fish verdict: can't judge (two rods not bought: %s)" % [bot.me().slots])
		return
	# Handed over as a player does: her pack by a right-click, the rod dragged onto her right hand.
	await bot.walk_to(pet.tile, 1, 30.0)
	await bot.click(pet.tile, MOUSE_BUTTON_RIGHT)
	await bot.until(func() -> bool: return bot.main.pack_panel.get("other") == pet, 6.0)
	bot.main.pack_panel.drop(bot.me(), rods[1] if int(rods[0]) == Items.RIGHT_HAND else rods[0], pet, Items.RIGHT_HAND)
	var in_hand: bool = await bot.until(func() -> bool: return "rod" in str(pet.slots[Items.RIGHT_HAND]), 6.0)
	await _close_panels(bot)
	if not in_hand:
		bot.log_line("VERIFY comp_fish verdict: can't judge (the rod never reached her hand)")
		return
	var at := _pond_stand()
	if at.is_empty():
		bot.log_line("VERIFY comp_fish verdict: can't judge (no pond bank)")
		return
	var water: Vector2i = at[0]
	var stand: Vector2i = at[1]
	if not await bot.walk_to(stand, 0, 300.0):
		await bot.admin("move Tourbot %d %d" % [stand.x, stand.y])
	await bot.until(func() -> bool: return World.distance(pet.tile, bot.cell()) <= 3, 90.0)
	var open: Array = await _close_panels(bot)
	if not open.is_empty():
		bot.log_line("VERIFY comp_fish verdict: STOPPED: panels still open before the blind wait: %s" % [open])
		return
	# 1. BLIND.
	var t1: int = bot.now_msec()
	bot.log_line("VERIFY comp_fish blind: at the bank %s (water %s), she at %s (%d off), hands %s; hostiles within 5 of her %s" % [stand, water, pet.tile,
		World.distance(pet.tile, bot.cell()), pet.slots.slice(4, 6), _hostiles_near(bot, pet.tile, 5)])
	var cast_at := -1.0
	var hers: Array = []
	while bot.now_msec() - t1 < 45000:
		if _fishing_state(pet) != "":
			cast_at = (bot.now_msec() - t1) / 1000.0
			bot.log_line("VERIFY comp_fish blind: she CAST after %.1f s still (%s); she at %s, %d off me" % [cast_at, _fishing_state(pet), pet.tile, World.distance(pet.tile, bot.cell())])
			if fv != null:
				hers = await _follow_cast(bot, fv, pet, "comp_hers", 60.0)
			break
		await bot.seconds(0.5)
	_her(bot, pet, "comp_fish blind, %.0f s" % ((bot.now_msec() - t1) / 1000.0), t1)
	var blind_said := _her_said(bot, pet, t1)
	var blind := "%s; said %s; float drawn %s" % [("cast after %.1f s still" % cast_at) if cast_at >= 0.0 else "NO cast in 45 s still", blind_said,
		hers.map(func(st: Dictionary) -> String: return str(st["state"])) if not hers.is_empty() else _her_casts(bot, pet)]
	# 2. STEPS: "Fish." from 4 off.
	bot.main._send_chat("Stop fishing.")
	await bot.until(func() -> bool: return _fishing_state(pet) == "", 10.0)
	await bot.seconds(2.0)
	var off: Vector2i = _cell_off(bot, pet.tile, 4)
	await bot.walk_to(off, 0, 30.0)
	await bot.seconds(1.0)
	var t2: int = bot.now_msec()
	bot.log_line("VERIFY comp_fish steps: me at %s, %d off her; hostiles within 5 of her %s" % [bot.cell(), World.distance(pet.tile, bot.cell()), _hostiles_near(bot, pet.tile, 5)])
	bot.main._send_chat("Fish.")
	var cast2 := -1.0
	while bot.now_msec() - t2 < 30000:
		if _fishing_state(pet) != "":
			cast2 = (bot.now_msec() - t2) / 1000.0
			break
		await bot.seconds(0.5)
	await bot.seconds(3.0)
	_her(bot, pet, "comp_fish after \"Fish.\"", t2)
	var steps := "\"Fish.\" from %d off: %s; said %s" % [World.distance(pet.tile, bot.cell()), ("cast after %.1f s" % cast2) if cast2 >= 0.0 else "NO cast in 30 s",
		_her_said(bot, pet, t2)]
	# 3. NO ROD.
	bot.main._send_chat("Stop fishing.")
	await bot.until(func() -> bool: return _fishing_state(pet) == "", 10.0)
	await bot.seconds(2.0)
	await bot.walk_to(pet.tile, 1, 20.0)
	await bot.click(pet.tile, MOUSE_BUTTON_RIGHT)
	await bot.until(func() -> bool: return bot.main.pack_panel.get("other") == pet, 6.0)
	var free := -1
	for i: int in [0, 1, 2, 3, 7, 8, 9, 10, 18, 19, 20, 21]:  # The pack's slots (Items: the first four, the four after the armour, the third row).
		if i < bot.me().slots.size() and str(bot.me().slots[i]).is_empty():
			free = i
			break
	if free >= 0 and "rod" in str(pet.slots[Items.RIGHT_HAND]):
		bot.main.pack_panel.drop(pet, Items.RIGHT_HAND, bot.me(), free)
	var taken: bool = await bot.until(func() -> bool: return not "rod" in str(pet.slots[Items.RIGHT_HAND]) and not "rod" in str(pet.slots.slice(6)), 6.0)
	await _close_panels(bot)
	await bot.walk_to(stand, 0, 30.0)
	await bot.until(func() -> bool: return World.distance(pet.tile, bot.cell()) <= 3, 30.0)
	var t3: int = bot.now_msec()
	bot.log_line("VERIFY comp_fish no rod: taken back %s (her hands %s); me at %s; hostiles within 5 %s" % [taken, pet.slots.slice(4, 6), bot.cell(), _hostiles_near(bot, pet.tile, 5)])
	bot.main._send_chat("Let's go fishing.")
	await bot.seconds(12.0)
	var bank := _on_bank_facing(pet)
	_her(bot, pet, "comp_fish no rod, 12 s after \"Let's go fishing.\"", t3)
	var norod := "\"Let's go fishing.\" rodless: said %s; on the bank facing water %s; her float %s" % [_her_said(bot, pet, t3), bank,
		"none" if _fishing_state(pet) == "" else "DRAWN (%s)" % _fishing_state(pet)]
	bot.main._send_chat("Stop fishing.")
	await bot.seconds(4.0)
	var t4: int = bot.now_msec()
	await bot.seconds(10.0)
	_her(bot, pet, "comp_fish no rod, still by the water 10 s", t4)
	var sit := "still by the water 10 s, rodless: said %s; on the bank facing water %s" % [_her_said(bot, pet, t4), _on_bank_facing(pet)]
	bot.log_line("VERIFY comp_fish verdict: BLIND %s | STEPS %s | NO ROD %s | %s" % [blind, steps, norod, sit])


func _fishing_state(pet: GridEntity) -> String:
	var f: Variant = pet.get("fishing")
	return str((f as Dictionary).get("state", "on")) if f is Dictionary and not (f as Dictionary).is_empty() else ""


func _her_said(bot: Node, pet: GridEntity, since: int) -> Array:
	return bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since and str(l["entity"]) == str(pet.get_path())).map(func(l: Dictionary) -> String: return str(l["text"]))


func _hostiles_near(bot: Node, at: Vector2i, reach: int) -> Array:
	return bot.seen().filter(func(e: GridEntity) -> bool: return e is Monster and int(e.get("hp")) > 0 and e.get("peaceable") != true and World.distance(e.tile, at) <= reach).map(func(e: GridEntity) -> String:
		return "%s at %s" % [bot.label(e), e.tile])


## A walkable dry cell [param dist] from [param from], nearest that distance (for "a few cells off").
func _cell_off(bot: Node, from: Vector2i, dist: int) -> Vector2i:
	for r in range(dist, dist + 4):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var c := from + Vector2i(dx, dy)
				if World.distance(c, from) == r and World.is_walkable(c) and not World.is_water(c):
					return c
	return bot.cell()


## Whether she stands beside water, facing it: her tile next to water and the cell she faces water.
func _on_bank_facing(pet: GridEntity) -> String:
	var near := false
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if World.is_water(pet.tile + d):
			near = true
	var faced: Vector2i = pet.tile + Vector2i(pet.facing) if pet.get("facing") is Vector2i or pet.get("facing") is Vector2 else pet.tile
	return "%s (at %s, beside water %s, facing %s onto water %s)" % [near and World.is_water(faced), pet.tile, near, pet.get("facing"), World.is_water(faced)]



# --- the look pass (the coordinator's standing job from 11-11: every released build) ---------------------------------------

var _look_n := 0


const LK_OUTSIDE_MUG := Vector2i(174, 215)  # The street before the Mughouse's door (its links (173, 213), (174, 213); ears.gd).
const LK_MUG_DOOR := Vector2i(174, 213)
const LK_IN_MUG := Vector2i(6, 8)  # The common room's floor (ears.gd's IN_MUGHOUSE).
const LK_UP_MUG := Vector2i(8, 7)  # The upper floor's hall (umbrage_tavern_up's hall_up, [0, 6, 18, 2]).
const LK_ATTIC_MUG := Vector2i(9, 4)  # The attic's floor (umbrage_tavern_attic's room, [0, 0, 18, 8]).


## The town's first turn (World step 300 on the server) over: its settled folk in. The client's World.steps never counts in a joined
## tour (ui-design 11-17), so the server's "lived here all along" line, else a resident seen, 90 s at most; logged.
func _town_in(bot: Node) -> void:
	var t0: int = bot.now_msec()
	await bot.until(func() -> bool: return not bot.server_lines("lived here all along").is_empty() or bot.seen().any(func(e: GridEntity) -> bool: return e is Resident and str(e.get("person")) == "Snagfin"), 90.0)
	bot.log_line("the town in after %.1f s: %d 'lived here all along' lines, Snagfin seen %s" % [(bot.now_msec() - t0) / 1000.0, bot.server_lines("lived here all along").size(), _find_person(bot, "Snagfin") != null])


## A body's heels, hips and head (the rig's Hips, Head, LeftFoot/RightFoot), as metres ahead of the heels' midpoint along the body's own
## forward and sideways: a plumb body reads near 0 for both. "-" with no skeleton.
func _lk_plumb(pup: Node3D) -> String:
	if pup == null:
		return "-"
	var skels: Array[Node] = pup.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return "no skeleton"
	var sk := skels[0] as Skeleton3D
	var at := func(bone: String) -> Variant:
		var i := sk.find_bone(bone)
		return (sk.global_transform * sk.get_bone_global_pose(i)).origin if i >= 0 else null
	var head: Variant = at.call("Head")
	var hips: Variant = at.call("Hips")
	var lf: Variant = at.call("LeftFoot")
	var rf: Variant = at.call("RightFoot")
	if head == null or hips == null or lf == null or rf == null:
		return "bones missing (head %s hips %s feet %s %s)" % [head != null, hips != null, lf != null, rf != null]
	var heels: Vector3 = ((lf as Vector3) + (rf as Vector3)) * 0.5
	var fwd: Vector3 = pup.global_transform.basis.z.normalized()
	var right: Vector3 = pup.global_transform.basis.x.normalized()
	var hd: Vector3 = (head as Vector3) - heels
	var hp: Vector3 = (hips as Vector3) - heels
	return "hips %+.2f fwd %+.2f side, head %+.2f fwd %+.2f side, head %.2f m up (+z of the puppet as forward)" % [hp.dot(fwd), hp.dot(right), hd.dot(fwd), hd.dot(right), hd.y]


func _look229(bot: Node, mug_only := false) -> void:
	var tag := "VERIFY look229"
	await bot.admin("hour 12")
	await bot.settled()
	await _town_in(bot)
	var view: Node = bot.main.get("_client3d")
	if mug_only:
		bot.log_line("%s: the Mughouse's floors alone (look243: v0.1.243 changed their light, 946 amended (3)); stills %s_mug_*" % [tag, _mug_prefix])
		bot.log_line("%s console: %s" % [tag, await bot.admin("move Tourbot %d %d wilds" % [SQUARE.x, SQUARE.y])])
		await bot.until(func() -> bool: return bot.cell() == SQUARE, 15.0)
		await bot.settled()
	else:
		await _look229_b(bot, view, tag)
	# (A) the Mughouse's three floors (the coordinator's TASK 20, 11-28): at noon, and at 21, an hour the game's clock calls night
	# (DayNight.HOURS: "night" from 19.5 to 22; v0.1.229 shot 19, "dusk"). Each floor with the game's own view and the overhead
	# (W, pressed as a player presses it), at four yaws, me standing in its room and she beside me. Noon: in by the door from the
	# street, up the stairs, up again to the attic; night: down the same stairs. A console move only as a logged fallback.
	bot.log_line("%s A: hours 12 (\"%s\") and 21 (\"%s\")" % [tag, DayNight.time_words(12.0), DayNight.time_words(21.0)])
	bot.log_line("%s A console: %s" % [tag, await bot.admin("hour 12")])
	var door := _lp_link(bot, "umbrage_tavern")
	bot.log_line("%s A: the Mughouse's door in my client's level %s; walking there from %s" % [tag, door, bot.cell()])
	var walked_in := false
	if door.x >= 0:
		await _lp_walk(bot, door, 0, 60.0)
		walked_in = await bot.until(func() -> bool: return bot.zone() == "umbrage_tavern", 5.0)
	bot.log_line("%s A: after the walk, me %s in %s, she %s; my server lines %s" % [tag, bot.cell(), bot.zone(), bot.companion().tile if bot.companion() != null else "-", bot.server_lines("Player1").slice(-3)])
	if not walked_in and door.x >= 0:
		# look-242b, TASK 20 (a): why the click on the door's link cell planned no route, as the client's own grid reads it.
		var near: Array[String] = []
		for d: Vector2i in World.DIRECTIONS:
			near.append("%s %s" % [door + d, "walkable" if World.is_walkable(door + d) else "not"])
		# And what a press at the door cell's own screen point picks (Client3D.mouse_grid through press_at, as the bot's click is picked).
		var dview: Node = bot.main.get("_client3d")
		var picked := "no view"
		if dview != null:
			var dpt := _lw_screen(bot, door)
			dview.set("press_at", dpt)
			var g: Vector2 = dview.call("mouse_grid")
			dview.set("press_at", Vector2(INF, INF))
			picked = "the screen's %s picks %s (cell %s)" % [dpt, g, Vector2i(g.round()) if not is_nan(g.x) else "none"]
		bot.log_line("%s A: the door cell %s from me %s: %s; walkable %s, held by %s, the edge from me blocks %s; find_path %s; the client's links %s; beside it %s" % [tag, door, bot.cell(), picked,
			World.is_walkable(door), World._occupancy.get(door, "nobody"),
			World.edge_blocks(bot.cell(), door - bot.cell()) if World.distance(door, bot.cell()) == 1 else "(not beside)",
			World.find_path(bot.cell(), door, true, bot.me()), (bot.main.level.get("links", []) as Array).filter(func(l: Variant) -> bool: return str(l).contains("umbrage")).map(func(l: Variant) -> String: return "%s %s stands %s" % [l.get("tile"), "closed" if l.get("closed", false) else "open", l.get("stands", {})]), ", ".join(near)])
	if not walked_in:
		await _lk_cam(bot, NAN, true)
		await bot.still("look229_door_h12_not_in")
		bot.log_line("%s A: NOT in by the door (me %s in %s); fallback console: %s" % [tag, bot.cell(), bot.zone(), await bot.admin("move Tourbot 5 13 umbrage_tavern")])
		await bot.until(func() -> bool: return bot.zone() == "umbrage_tavern", 15.0)
	await bot.settled()
	bot.log_line("%s A: in the Mughouse %s (%s), me %s" % [tag, bot.zone() == "umbrage_tavern", "by the door" if walked_in else "by the console", bot.cell()])
	var floors: Array = [["ground", "umbrage_tavern", LK_IN_MUG], ["up", "umbrage_tavern_up", LK_UP_MUG], ["attic", "umbrage_tavern_attic", LK_ATTIC_MUG]]
	for hour: int in [12, 21]:
		if hour != 12:
			bot.log_line("%s A console: %s" % [tag, await bot.admin("hour %d" % hour)])
		var order: Array = floors.duplicate()
		if hour != 12:
			order.reverse()
		for f: Array in order:
			var fname: String = f[0]
			var zone: String = f[1]
			var spot: Vector2i = f[2]
			if bot.zone() != zone:
				var stair := _lp_link(bot, zone)
				bot.log_line("%s A: to the %s floor (%s) by its stairs %s, from %s in %s" % [tag, fname, zone, stair, bot.cell(), bot.zone()])
				var by_stairs := false
				if stair.x >= 0:
					await _lp_walk(bot, stair, 0, 30.0)
					by_stairs = await bot.until(func() -> bool: return bot.zone() == zone, 5.0)
				if not by_stairs:
					bot.log_line("%s A: NOT on the %s floor by its stairs (me %s in %s); fallback console: %s" % [tag, fname, bot.cell(), bot.zone(), await bot.admin("move Tourbot %d %d %s" % [spot.x, spot.y, zone])])
					await bot.until(func() -> bool: return bot.zone() == zone, 15.0)
				await bot.settled()
				bot.log_line("%s A: on the %s floor %s (%s), me %s" % [tag, fname, bot.zone() == zone, "by the stairs" if by_stairs else "by the console", bot.cell()])
			if bot.zone() != zone:
				bot.expect(false, "%s A: on the Mughouse's %s floor at hour %d" % [tag, fname, hour])
				continue
			await _lp_walk(bot, spot, 0, 20.0)
			var t_her: int = bot.now_msec()
			var came: bool = await bot.until(func() -> bool: return bot.companion() != null and bot.companion().zone == bot.zone() and World.distance(bot.companion().tile, bot.cell()) <= 2, 30.0)
			bot.log_line("%s A: she beside me %s, %.1f s after I stood on the %s floor" % [tag, came, (bot.now_msec() - t_her) / 1000.0, fname])
			await bot.seconds(2.0)
			var her: GridEntity = bot.companion()
			bot.log_line("%s A (joined) the %s floor at hour %d (\"%s\"): me %s in %s, my light %s; she %s (%s off), her light %s; the room %s" % [tag, fname, hour, DayNight.time_words(float(hour)), bot.cell(), bot.zone(),
				bot.me().get("emit_light"), her.tile if her != null else "NOT HERE", World.distance(her.tile, bot.cell()) if her != null else -1, her.get("emit_light") if her != null else "-", Level.room_at(bot.main.level, bot.cell())])
			await _lp_floor_stills(bot, view, tag, fname, hour)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


## look229's (B): the square at noon, its folk counted, then each one's lean from both sides at stands by lookwalk's clear-lens rule.
func _look229_b(bot: Node, view: Node, tag: String) -> void:
	# (B) the square at noon first, its folk in.
	bot.log_line("%s B console: %s" % [tag, await bot.admin("move Tourbot %d %d wilds" % [SQUARE.x, SQUARE.y])])
	await bot.until(func() -> bool: return bot.cell() == SQUARE, 15.0)
	await bot.settled()
	var tired: Dictionary = {}
	for round_i in 3:
		var seen_rows: Array = []
		for e: GridEntity in bot.seen():
			if not e is Resident or World.distance(e.tile, bot.cell()) > 30:
				continue
			var pup := _fl_puppet(view, e) if view != null else null
			var rig: Variant = pup.get_meta("rig") if pup != null and pup.has_meta("rig") else null
			var base := str((rig as AnimRig).base_clip()) if rig is AnimRig else "-"
			seen_rows.append("%s %s %s" % [e.get("person"), e.tile, base])
			if base == "Idle_Tired" and not tired.has(str(e.get("person"))):
				tired[str(e.get("person"))] = e.tile
			elif base.to_lower().contains("tired") and not tired.has(str(e.get("person"))):
				tired[str(e.get("person"))] = e.tile
		bot.log_line("%s B (joined) the square at noon, round %d, hour %s: %s" % [tag, round_i + 1, await bot.admin("hour"), seen_rows])
		await bot.seconds(5.0)
	bot.log_line("%s B (joined) standing tired (Idle_Tired) on the square at noon: %s" % [tag, tired if not tired.is_empty() else "NOBODY"])
	# The coordinator 11-17: the lean is a look, not a clip: each of the square's folk close, low, zoom 0.4, from both sides, Agnes first,
	# with heels, hips and head read off the skeleton (metres ahead of the heels along their facing).
	var folk: Array = []
	for e: GridEntity in bot.seen():
		if e is Resident and World.distance(e.tile, SQUARE) <= 30:
			folk.append(str(e.get("person")))
	folk.sort_custom(func(a: String, b: String) -> bool: return a == "Agnes" and b != "Agnes")
	for who: String in folk:
		var e := _find_person(bot, who)
		if e == null:
			continue
		await _lp_walk(bot, e.tile, 2, 20.0)
		var pup2 := _fl_puppet(view, e) if view != null else null
		var rig2: Variant = pup2.get_meta("rig") if pup2 != null and pup2.has_meta("rig") else null
		var face_deg: float = rad_to_deg(atan2(float(e.facing.x), float(e.facing.y))) if e.get("facing") is Vector2i else 0.0
		for side: float in [90.0, 270.0]:
			if not is_instance_valid(e):
				e = _find_person(bot, who)
				if e == null:
					bot.log_line("%s B: %s gone from my client before side %d" % [tag, who, int(side)])
					break
				pup2 = _fl_puppet(view, e) if view != null else null
				rig2 = pup2.get_meta("rig") if pup2 != null and pup2.has_meta("rig") else null
			var lean_yaw := fposmod(face_deg + side, 360.0)
			await _lk_cam(bot, lean_yaw, true)
			# The stand by lookwalk's clear-lens rule (TASK 20, 12-04: 9 of 12 VOID, a stall or a building's box before the lens): from the
			# level first, then read in the window; none clear by the level, the still is not taken, in one line.
			var lean_stands := _lw_stands(bot, e, lean_yaw)
			bot.log_line("%s B %s side %d (yaw %.1f): %d stands clear by the level: %s" % [tag, who, int(side), lean_yaw, lean_stands.size(), _lw_stands_words(lean_stands)])
			if lean_stands.is_empty():
				bot.log_line("%s B %s side %d: NOT SHOT: no stand by %s at %s with no building within %d of the line to the eye (theirs or mine)" % [tag, who,
					int(side), who, e.tile, LW_STILL_CLEAR])
				continue
			# No talk window in a lean still (TASK 20 question 7: v0.1.229's tour walked by bot.walk_to, whose click on her own cell
			# opened talk, so she turned to me, played Idle_Talking and the yaw, taken from her facing, swung half round).
			var lean_panels := _panels(bot)
			var lean_faults: Array = await _lw_stand_ready(bot, view, e, lean_yaw, lean_stands, "%s B %s side %d" % [tag, who, int(side)])
			if not is_instance_valid(e):
				bot.log_line("%s B: %s gone from my client at side %d" % [tag, who, int(side)])
				break
			lean_panels.append_array(_panels(bot))
			await _close_panels(bot)
			bot.log_line("%s B (joined) %s at %s facing %s (me %s), base clip %s, activity %s, hp %s; side %d (yaw %.1f); panels open before %s; plumb %s; %s; tick %d, %s; %s" % [tag, who, e.tile,
				e.get("facing"), bot.cell(), (rig2 as AnimRig).base_clip() if rig2 is AnimRig else "-", e.get("activity"), e.get("hp"), int(side), fposmod(face_deg + side, 360.0), lean_panels,
				_lk_plumb(pup2), _sg_cam(bot), World.tick, _lw_clips(bot, view), "the lens clear" if lean_faults.is_empty() else "VOID: " + "; ".join(lean_faults)])
			await bot.still("look229_lean_%s_%d" % [who.to_lower(), int(side)])


# --- look-242 (the coordinator's TASK 20, 11-28): every move in a shot section as a player makes it, the fall-in -----------------

# --- look-242b (the coordinator's TASK 20 mends, 11-28): the lens clear of what stands between it and the bodies -------------------

## A drawn piece wider than this both ways (m) is the ground's chunk, water or the sky: never counted at the lens.
const LENS_BIG := 9.0
## A still's yaw drawn further than this (degrees) off the yaw set marks it VOID (the coordinator, 11-28: Rolf's).
const LENS_YAW_SLACK := 4.0
## The eye pulled in under this share of its distance (Client3D.eye_clear_share, decision 864) marks the stand as against a wall.
const LENS_PULL_LEAST := 0.95


## The way toward the lens on the ground at [param yaw] (Client3D._camera_offset_at's (1, 1) turned by the yaw; grid x, y).
func _lw_back(yaw: float) -> Vector2:
	return Vector2(1.0, 1.0).normalized().rotated(-deg_to_rad(yaw))


## Every drawn piece the lens check reads, once a stand (find_children is not cheap): [piece, the puppet it belongs to or null, a
## name, its kind]. Every puppet in Client3D._puppets is a body, mine among them (bot.seen() leaves me out: on 58015c400 my own Body
## piece went in unowned as "GeneralSkeleton/Body" and voided every still of me, TASK 20's reshoot). A body is one row
## [puppet, puppet, "my body" | "the body of <name>" | "an unseen body <id>", "mine" | "body"], tested as an upright capsule
## (LENS_BODY_R round its feet to LENS_BODY_TOP up), not by its skinned boxes. Every other piece is a row [piece, null,
## "<parent>/<name> (box) at <path>", "unowned"], tested by its box. Particles, name tags, sprites and multimeshes (grass, a wood's
## trees: their box is the whole stand) are left out. One line logs the table's count by owner.
const LENS_BODY_R := 0.3
const LENS_BODY_TOP := 1.8


func _lens_pieces(bot: Node, view: Node) -> Array:
	var bodies := {}
	var pups: Variant = view.get("_puppets")
	for key: Variant in (pups as Dictionary).keys() if pups is Dictionary else []:
		var pp: Variant = (pups as Dictionary)[key]
		if not is_instance_valid(pp) or not pp is Node3D:
			continue
		var e: Variant = instance_from_id(int(key))
		if e == bot.me():
			bodies[pp] = ["my body", "mine"]
		elif e is GridEntity and is_instance_valid(e):
			bodies[pp] = ["the body of %s" % bot.label(e as GridEntity), "body"]
		else:
			bodies[pp] = ["an unseen body %s" % str(key), "body"]
	var out: Array = []
	for pp: Variant in bodies:
		out.append([pp, pp, bodies[pp][0], bodies[pp][1]])
	var unowned := 0
	for n: Node in view.find_children("*", "GeometryInstance3D", true, false):
		if n is MultiMeshInstance3D or n is Label3D or n is Sprite3D or n is GPUParticles3D or n is CPUParticles3D:
			continue
		var owned := false
		var a: Node = n
		while a != null and a != view:
			if bodies.has(a):
				owned = true
				break
			a = a.get_parent()
		if owned:
			continue
		var g := n as GeometryInstance3D
		var box: AABB = g.global_transform * g.get_aabb()
		if box.size.x > LENS_BIG and box.size.z > LENS_BIG:
			continue
		out.append([g, null, "%s/%s (box) at %s" % [g.get_parent().name, g.name, view.get_path_to(g)], "unowned"])
		unowned += 1
	var named := bodies.values().filter(func(b: Array) -> bool: return b[1] == "body").map(func(b: Array) -> String: return str(b[0]).trim_prefix("the body of "))
	bot.log_line("VERIFY lens table: %d rows: mine %d, named bodies %d (%s), unowned pieces %d" % [out.size(),
		bodies.values().filter(func(b: Array) -> bool: return b[1] == "mine").size(), named.size(), ", ".join(named), unowned])
	return out


## What is drawn between the lens and [param who]'s point 1.0 m and 1.6 m up (stopping 0.45 m short of it, its gear): each row's
## name once; [param who]'s own body never; [] when clear, or headless. A body blocks when the line passes within LENS_BODY_R of
## its upright axis (feet to LENS_BODY_TOP); a piece when the line crosses its box or the eye is inside it.
func _lens_blocks(bot: Node, view: Node, who: GridEntity, pieces: Array) -> Array:
	if view == null or DisplayServer.get_name() == "headless" or not is_instance_valid(who):
		return []
	var cam: Camera3D = view.get("_camera")
	var pup := _fl_puppet(view, who)
	if cam == null or pup == null:
		return []
	var from := cam.global_position
	var out: Array = []
	for up: float in [1.0, 1.6]:
		var to := pup.global_position + Vector3.UP * up
		var short := from + (to - from) * maxf(0.0, 1.0 - 0.45 / maxf(from.distance_to(to), 0.01))
		for p: Array in pieces:
			var raw: Variant = p[0]
			if not is_instance_valid(raw) or p[1] == pup or out.has(p[2]):
				continue
			if p[3] != "unowned":
				var body := raw as Node3D
				if not body.is_visible_in_tree():
					continue
				var foot := body.global_position
				var near := Geometry3D.get_closest_points_between_segments(from, short, foot, foot + Vector3.UP * LENS_BODY_TOP)
				if near.size() == 2 and near[0].distance_to(near[1]) < LENS_BODY_R:
					out.append(p[2])
				continue
			var g := raw as GeometryInstance3D
			if g == null or not g.is_visible_in_tree():
				continue
			var box: AABB = g.global_transform * g.get_aabb()
			if box.has_point(from) or box.intersects_segment(from, short) != null:  # the eye inside it counts
				out.append(p[2])
	return out


## The faults of a still about to be drawn of [param who] (and of me, whom the camera follows) at [param set_yaw] (NAN: none set):
## the drawn yaw off the set one, the eye pulled in to a wall or inside a building's box, and what is drawn between the lens and either
## body; [] when the lens is clear. Headless: [].
func _lens_faults(bot: Node, view: Node, who: GridEntity, set_yaw: float, pieces: Array = []) -> Array:
	if view == null or DisplayServer.get_name() == "headless":
		return []
	var out: Array = []
	var drawn := float(view.get("yaw"))
	if not is_nan(set_yaw) and absf(angle_difference(deg_to_rad(drawn), deg_to_rad(set_yaw))) > deg_to_rad(LENS_YAW_SLACK):
		out.append("drawn yaw %.1f, set %.1f" % [drawn, set_yaw])
	var share: float = float(view.call("eye_clear_share")) if view.has_method("eye_clear_share") else 1.0
	if bool(Net.get("camera_low")) and share < LENS_PULL_LEAST:
		out.append("the eye pulled in to %.2f of its distance (a wall or roof at the lens)" % share)
	if view.has_method("eye_in_box_now") and bool(view.call("eye_in_box_now")):
		out.append("the eye inside a building's box")
	if pieces.is_empty():
		pieces = _lens_pieces(bot, view)
	for body: GridEntity in ([bot.me(), who] if is_instance_valid(who) and who != bot.me() else [bot.me()]):
		var b := _lens_blocks(bot, view, body, pieces)
		if not b.is_empty():
			out.append("between the lens and %s: %s" % ["me" if body == bot.me() else bot.label(body), ", ".join(b.slice(0, 4))])
	return out


## The inside view (671) for a still's line: "the inside view off" when Client3D.inside_building() is the empty rect (the raw
## "[P: (0, 0), S: (0, 0)]" the lines printed before, TASK 20 question d), else "the inside view on <rect>".
func _lw_inside(view: Node) -> String:
	if view == null or not view.has_method("inside_building"):
		return "the inside view ?"
	var r: Rect2i = view.call("inside_building")
	return "the inside view off" if not r.has_area() else "the inside view on %s" % r


## My clip and my companion's (base, and the upper one with its share when one plays), for a still's line.
func _lw_clips(bot: Node, view: Node) -> String:
	if view == null:
		return "clips - (no Client3D)"
	var one := func(e: GridEntity) -> String:
		var pup := _fl_puppet(view, e)
		var rig: Variant = pup.get_meta("rig") if pup != null and pup.has_meta("rig") else null
		if not rig is AnimRig:
			return "-"
		var r := rig as AnimRig
		return "%s%s" % [r.base_clip(), (" + %s %.2f" % [r.upper_clip(), r.upper_share()]) if r.upper_clip() != "" and r.upper_share() > 0.01 else ""]
	var her: GridEntity = bot.companion()
	return "my clip %s, hers %s" % [one.call(bot.me()), one.call(her) if is_instance_valid(her) else "- (no companion)"]


## The cells beside [param who] (one and two off) I may stand on for its stills: walkable, out of any building, off a link, no one
## on them, the nearest me first.
## The stands _lens_stands refused last for a link on my route there, each "<stand> (the link <cell>)", for the ring's line.
var _ls_refused: Array = []


func _lens_stands(bot: Node, who: GridEntity) -> Array:
	var links := _lk_links(bot)
	var taken: Array = bot.seen().filter(func(e: GridEntity) -> bool: return e != bot.me() and is_instance_valid(e)).map(func(e: GridEntity) -> Vector2i: return e.tile)
	var out: Array = []
	_ls_refused = []
	for r in [1, 2]:
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var c: Vector2i = who.tile + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) != r or not World.is_walkable(c) or links.has(c) or taken.has(c) or not Companion.building_at(c).is_empty():
					continue
				# Never a stand whose route crosses a link (TASK 20, 12-04: (191, 204)'s route by Hazel went through one into the barrow).
				var crossed := _lk_route_link(bot, c, links)
				if crossed.x >= 0:
					_ls_refused.append("%s (the link %s)" % [c, crossed])
					continue
				out.append(c)
	out.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return World.distance(x, bot.cell()) < World.distance(y, bot.cell()))
	return out


## The camera at [param yaw] for a still of [param who], and the lens made clear if it can be: the faults read (_lens_faults); with any,
## up to [param tries] other cells beside it (_lens_stands) walked to as a player walks (_lp_walk) and the yaw set again, each try
## logged; the faults of the stand kept ([] clear). The still's line marks any left VOID.
func _lens_ready(bot: Node, view: Node, who: GridEntity, yaw: float, tag: String, tries := 4, settle := 0.5) -> Array:
	var zone0: String = bot.zone()
	if view != null:
		_lp_yaw(view, yaw)
	await bot.seconds(settle)
	await _close_panels(bot)
	if not is_instance_valid(who):
		return ["%s gone" % tag]
	var faults := _lens_faults(bot, view, who, yaw)
	if faults.is_empty():
		return faults
	var stands := _lens_stands(bot, who)
	for k in mini(tries, stands.size()):
		var c: Vector2i = stands[k]
		bot.log_line("%s: the lens at yaw %d from %s not clear (%s): try %d, the stand %s" % [tag, int(yaw), bot.cell(), "; ".join(faults), k + 1, c])
		await _lp_walk(bot, c, 0, 6.0)
		if bot.zone() != zone0:
			return ["a link took me to %s at %s" % [bot.zone(), bot.cell()]]
		_lp_yaw(view, yaw)
		await bot.seconds(maxf(settle, 0.6))
		await _close_panels(bot)
		if not is_instance_valid(who):
			return ["%s gone" % tag]
		faults = _lens_faults(bot, view, who, yaw)
		if faults.is_empty():
			bot.log_line("%s: the lens at yaw %d clear from %s" % [tag, int(yaw), bot.cell()])
			return faults
	return faults


## Whether a press at screen point [param point] would land on a drawn body (anyone's, mine too) rather than the ground: its puppet's
## upright span on the screen, feet to 1.9 m up, a third of its height either side.
func _lp_over_body(bot: Node, view: Node, point: Vector2) -> bool:
	var cam: Camera3D = view.get("_camera")
	if cam == null:
		return false
	for e: GridEntity in bot.seen():
		var pup := _fl_puppet(view, e)
		if pup == null or World.distance(e.tile, bot.cell()) > 26 or cam.is_position_behind(pup.global_position):
			continue
		var foot := cam.unproject_position(pup.global_position)
		var head := cam.unproject_position(pup.global_position + Vector3.UP * 1.9)
		var half := maxf(absf(foot.y - head.y) / 3.0, 10.0)
		if point.y >= minf(foot.y, head.y) - 4.0 and point.y <= maxf(foot.y, head.y) + 4.0 and absf(point.x - (foot.x + head.x) * 0.5) <= half:
			return true
	return false


## The farthest cell of my route to [param at], within a click's reach (the tag's bot.CLICK_LEG, 24) and no one standing on it, whose
## ground point is on the screen (bot.screen_point) and not under a drawn body (_lp_over_body: the press would pick the body; TASK 20's
## y90 leg pressed and planned no route), or (-1, -1). Headless (no view to press through) the leg walk_to would click.
func _lp_ahead(bot: Node, at: Vector2i) -> Vector2i:
	var route: Array = World.walk_path(bot.cell(), at, bot.me())
	if route.is_empty():
		route = [at]
	var reach := mini(route.size(), 24)
	if DisplayServer.get_name() == "headless" or bot.main.get("_client3d") == null:
		return route[reach - 1]
	var taken: Array = bot.seen().filter(func(e: GridEntity) -> bool: return e != bot.me() and World.distance(e.tile, bot.cell()) <= 26).map(func(e: GridEntity) -> Vector2i: return e.tile)
	var view: Node = bot.main.get("_client3d")
	for i in range(reach - 1, -1, -1):
		var c: Vector2i = route[i]
		var pt: Vector2 = bot.screen_point(c)
		if not taken.has(c) and not is_nan(pt.x) and not _lp_over_body(bot, view, pt):
			return c
	return Vector2i(-1, -1)


func _lp_yaw(view: Node, yaw: float) -> void:
	for key: String in ["yaw", "_yaw_step", "_ease_from", "_ease_to"]:
		view.set(key, yaw)
	view.set("_ease_t", 1.0)


## The next click of a walk: _lp_ahead; when no cell of the route is on the screen, the zoom out to 1.0, then the yaw turned 90 at a
## time (three at most), each logged; (-1, -1) if still none.
func _lp_pick(bot: Node, at: Vector2i) -> Vector2i:
	var c := _lp_ahead(bot, at)
	var view: Node = bot.main.get("_client3d")
	if c.x >= 0 or view == null:
		return c
	if float(view.get("zoom")) < 1.0:
		bot.log_line("VERIFY walk: no cell of my route to %s on the screen from %s at zoom %s, yaw %s: the zoom out to 1.0" % [at, bot.cell(), view.get("zoom"), view.get("yaw")])
		view.set("_zoom_to", 1.0)
		view.set("zoom", 1.0)
		await bot.seconds(0.3)
		c = _lp_ahead(bot, at)
		if c.x >= 0:
			return c
	for k in 3:
		var yaw := fposmod(float(view.get("yaw")) + 90.0, 360.0)
		bot.log_line("VERIFY walk: still none on the screen (me %s, to %s): the yaw turned to %s" % [bot.cell(), at, yaw])
		_lp_yaw(view, yaw)
		await bot.seconds(0.4)
		c = _lp_ahead(bot, at)
		if c.x >= 0:
			return c
	bot.log_line("VERIFY walk: NO cell of my route to %s on the screen from %s at any yaw" % [at, bot.cell()])
	return c


## One click on the way to [param at] during a strip of stills: the farthest cell on the screen (_lp_ahead; with [param fall_back],
## _lp_pick's zoom and yaw too), clicked if it is not [param last] (the one clicked before); returns the cell clicked last.
func _lp_click_ahead(bot: Node, at: Vector2i, last: Vector2i, fall_back := true) -> Vector2i:
	var c: Vector2i = (await _lp_pick(bot, at)) if fall_back else _lp_ahead(bot, at)
	if c.x < 0 or c == last:
		if c.x < 0:
			bot.log_line("VERIFY walk: no click for %s from %s (none of the route on the screen)" % [at, bot.cell()])
		return last
	await bot.click(c)
	return c


## A strip's first click (_look_pass): _lp_click_ahead with the fallbacks, and the zoom and yaw put back before the strip's first
## still if they were needed (each logged), so a strip never stills a camera of its own making; the strip's later clicks pass
## fall_back false.
func _lp_strip_first(bot: Node, view: Node, at: Vector2i) -> Vector2i:
	var zoom0: float = float(view.get("zoom"))
	var yaw0: float = float(view.get("yaw"))
	var c := await _lp_click_ahead(bot, at, Vector2i(-1, -1))
	if not is_equal_approx(float(view.get("zoom")), zoom0) or not is_equal_approx(float(view.get("yaw")), yaw0):
		bot.log_line("VERIFY walk: the strip's first click needed the fallback (zoom %s, yaw %s): put back to zoom %s, yaw %s before its first still" % [view.get("zoom"), view.get("yaw"), zoom0, yaw0])
		view.set("_zoom_to", zoom0)
		view.set("zoom", zoom0)
		_lp_yaw(view, yaw0)
		await bot.seconds(0.3)
	return c


## A walk as a player clicks it: bot.click (an input event at the cell's point on the screen) on the farthest cell of the route that
## is on the screen (_lp_pick), clicked ahead again every 0.4 s while I go, as a player clicks ahead. The tag's walk_to clicks 24
## cells on, off the screen at the low camera's nearest zoom (v0.1.229's look runs failed "a click at ... has a point on the screen",
## not pressed). True once within [param near] of [param at], or a link took me to another zone; most [param seconds]. A zoom or
## yaw a fallback changed is put back after.
func _lp_walk(bot: Node, at: Vector2i, near := 0, seconds := 40.0) -> bool:
	var view: Node = bot.main.get("_client3d")
	var zoom0: Variant = view.get("zoom") if view != null else null
	var yaw0: Variant = view.get("yaw") if view != null else null
	var from_zone: String = bot.zone()
	var t0: int = bot.now_msec()
	var links_w := _lk_links(bot)
	bot.log_line("VERIFY walk %s -> %s (near %d) in %s: a route of %d cells" % [bot.cell(), at, near, from_zone, World.walk_path(bot.cell(), at, bot.me()).size()])
	var ok: bool = bot.me() != null and World.distance(bot.cell(), at) <= near
	var leg := Vector2i(-1, -1)
	var clicks := 0
	var clicked := -100000
	var last: Vector2i = bot.cell()
	var still_since: int = bot.now_msec()
	while not ok and bot.now_msec() - t0 < int(seconds * 1000.0):
		var stalled: bool = bot.now_msec() - still_since > 2500
		if stalled or bot.now_msec() - clicked >= 400:
			if stalled:
				still_since = bot.now_msec()
				bot.log_line("VERIFY walk: stalled at %s (to %s, my last click %s): clicked again" % [bot.cell(), at, leg])
			var next := await _lp_pick(bot, at)
			clicked = bot.now_msec()
			if next.x >= 0 and (next != leg or stalled):
				leg = next
				await bot.click(leg)
				clicks += 1
				# A press that planned a route over a link, to a cell that is none, is stopped (TASK 20, 12-04: a ring stand's press, its
				# cell clear, planned 13 cells through a link into the barrow): my own cell clicked, the walk not walked.
				await bot.frames(2)
				var planned: Array = (bot.main.get("_free") as Dictionary).get("path", []) if bot.main.get("_free") is Dictionary else []
				var over: Array = planned.filter(func(c: Variant) -> bool: return links_w.has(c))
				if not over.is_empty() and not links_w.has(at) and bot.zone() == from_zone:
					bot.log_line("VERIFY walk: the click at %s planned %d cells over the link %s (to %s): stopped, not walked on" % [leg, planned.size(), over[0], at])
					await bot.click(bot.cell())
					break
		await bot.frames(1)
		if bot.zone() != from_zone:
			bot.log_line("VERIFY walk: a link took me to %s at %s" % [bot.zone(), bot.cell()])
			ok = true
		elif bot.me() != null and World.distance(bot.cell(), at) <= near:
			ok = true
		elif bot.cell() != last:
			last = bot.cell()
			still_since = bot.now_msec()
	bot.log_line("VERIFY walk: %s at %s in %s after %.1f s, %d clicks" % ["THERE" if ok else "NOT THERE", bot.cell(), bot.zone(), (bot.now_msec() - t0) / 1000.0, clicks])
	view = bot.main.get("_client3d")
	if view != null:
		if zoom0 != null and not is_equal_approx(float(view.get("zoom")), float(zoom0)):
			view.set("_zoom_to", zoom0)
			view.set("zoom", zoom0)
		if yaw0 != null and not is_equal_approx(float(view.get("yaw")), float(yaw0)):
			_lp_yaw(view, float(yaw0))
	return ok


## The link in my client's level ([code]main.level[/code]'s links) to [param zone] nearest me, or (-1, -1).
func _lp_link(bot: Node, zone: String) -> Vector2i:
	var best := Vector2i(-1, -1)
	for l: Variant in bot.main.level.get("links", []):
		if l is Dictionary and str((l as Dictionary).get("to_map", "")) == zone:
			var c: Vector2i = (l as Dictionary).get("tile", Vector2i(-1, -1))
			if c.x >= 0 and (best.x < 0 or World.distance(c, bot.cell()) < World.distance(best, bot.cell())):
				best = c
	return best


## A key pressed as a player presses it, held [param frames] frames: the event through Input (Input.parse_input_event), so Keys.held
## reads it held (the click scheme's W and S, the view overhead and back, are read held: Main._drive_camera_keys), then let go.
func _lp_press(bot: Node, key: Key, frames := 4) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await bot.frames(frames)


## A floor of the Mughouse: the game's own view, then the overhead (W pressed), each at the game's yaw, 90, 180 and 270 at the low
## camera's nearest zoom as v0.1.229's were (_lk_cam); the ground floor at noon in the game's view under v0.1.229's names
## (look229_mug_h12_*), the rest look242_mug_<floor>_h<hour>_<view|over>_<yaw>. S puts the view back after.
func _lp_floor_stills(bot: Node, view: Node, tag: String, fname: String, hour: int) -> void:
	for over: bool in [false, true]:
		if over:
			await _lp_press(bot, KEY_W)
			await bot.seconds(1.0)
			bot.log_line("%s A: W pressed: overhead %s (Net %s), pitch %s" % [tag, view.get("overhead") if view != null else "-", Net.get("camera_overhead"), view.get("pitch") if view != null else "-"])
			if view != null and not bool(view.get("overhead")):
				bot.main.set("test_keys_held", "w")
				await bot.frames(4)
				bot.main.set("test_keys_held", "")
				await bot.seconds(1.0)
				bot.log_line("%s A: the press not read; fallback W held through Main.test_keys_held: overhead %s, pitch %s" % [tag, view.get("overhead"), view.get("pitch")])
		for yaw: float in [NAN, 90.0, 180.0, 270.0]:
			await _lk_cam(bot, yaw, true)
			var y := "here" if is_nan(yaw) else str(int(yaw))
			var nm := ("look229_mug_h%d_%s" % [hour, y]) if fname == "ground" and hour == 12 and not over else ("look242_mug_%s_h%d_%s_%s" % [fname, hour, "over" if over else "view", y])
			if _mug_prefix != "":
				nm = "%s_mug_%s_h%d_%s_%s" % [_mug_prefix, fname, hour, "over" if over else "view", y]
			# look-242b, TASK 20 (e): Rhea's arm raised in the four "here" stills: her clip and upper layer beside the tick, at the still.
			bot.log_line("%s A (joined) %s: %s, pitch %s, overhead %s; tick %d, %s" % [tag, nm, _sg_cam(bot), view.get("pitch") if view != null else "-", view.get("overhead") if view != null else "-",
				World.tick, _lw_clips(bot, view)])
			await bot.still(nm)
			bot.log_line("%s A (joined) %s taken: tick %d, %s" % [tag, nm, World.tick, _lw_clips(bot, view)])
	await _lp_press(bot, KEY_S)
	await bot.seconds(1.0)
	bot.log_line("%s A: S pressed: overhead %s, pitch %s" % [tag, view.get("overhead") if view != null else "-", view.get("pitch") if view != null else "-"])
	if view != null and bool(view.get("overhead")):
		bot.main.set("test_keys_held", "s")
		await bot.frames(4)
		bot.main.set("test_keys_held", "")
		bot.log_line("%s A: fallback S held through Main.test_keys_held: overhead %s" % [tag, view.get("overhead")])


## A course of open ground: [param a] cells one way, [param b] across, [param c] the first way again (two turns); every cell walkable,
## dry, out of any building and off any link, over 6 from SQUARE; the start the nearest SQUARE within 40: [start, turn, turn, end] or [].
## The fall-in's course (look-242b, TASK 20: v0.1.242's ran between houses, the lens against a wall at frame 024 and her out of frame
## from 032 to 048): every cell of it and its eight neighbours open ground (_lw_open), the ground toward the lens open for FI_DEPTH
## cells at the yaw side-on to the first straight (_lw_lens_open; at zoom 1.0 the eye stands further off than at 0.4), and the turn
## across made toward the lens, so she trails away from it on that straight, never between it and me.
const FI_DEPTH := 10


func _lp_course(bot: Node, a: int, b: int, c: int) -> Array:
	var links: Array = []
	for l: Variant in bot.main.level.get("links", []):
		if l is Dictionary:
			links.append((l as Dictionary).get("tile", Vector2i(-1, -1)))
	for l: Vector2i in _lk_links(bot):
		links.append(l)
	var open := func(cell: Vector2i) -> bool: return World.distance(cell, SQUARE) > 6 and _lw_open(bot, cell, links)
	for rr in range(8, 41):
		for dx in range(-rr, rr + 1):
			for dy in range(-rr, rr + 1):
				if maxi(absi(dx), absi(dy)) != rr:
					continue
				var s: Vector2i = SQUARE + Vector2i(dx, dy)
				if not open.call(s):
					continue
				for d1: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var back := _lw_back(fposmod(-45.0 - rad_to_deg(Vector2(d1).angle()), 360.0))
					for side: int in [1, -1]:
						var d2 := Vector2i(d1.y, d1.x) * side
						if Vector2(d2).dot(back) < 0.5:
							continue  # The turn across goes toward the lens: she trails away from it.
						var t1: Vector2i = s + d1 * a
						var t2: Vector2i = t1 + d2 * b
						var e: Vector2i = t2 + d1 * c
						var ok := true
						for seg: Array in [[s, d1, a], [t1, d2, b], [t2, d1, c]]:
							for i in range(1, int(seg[2]) + 1):
								var cc: Vector2i = (seg[0] as Vector2i) + (seg[1] as Vector2i) * i
								if not open.call(cc) or not _lw_lens_open(cc, back, FI_DEPTH):
									ok = false
									break
							if not ok:
								break
						if ok:
							return [s, t1, t2, e]
	return []


var _fi_on := false
var _fi_frames: Array = []
var _fi_times: PackedStringArray = []
var _fi_behind: Array = []
var _fi_pieces: Array = []
var _fi_off := 0
var _fi_faulty := 0
var _fi_trace_me: Array = []  # My drawn path's points on the ground, one each FI_STEP moved (TASK 24: the turn count).
var _fi_trace_her: Array = []  # Hers.
const FI_STEP := 0.3
const FI_TURN := 25.0


func _fi_clip(pup: Node3D) -> String:
	var rig: Variant = pup.get_meta("rig") if pup != null and pup.has_meta("rig") else null
	return str((rig as AnimRig).base_clip()) if rig is AnimRig else "-"


## While _fi_on: every 0.5 s a row of where I am and she is (cells and the puppets' metres, how far behind me along my way), each
## clip and my pace; every 66 ms a frame of the window at half size, kept in memory (saved after the run: saved mid-run they stall it).
func _fi_watch(bot: Node, view: Node, t0: int) -> void:
	var tag := "VERIFY lookfallin"
	var last_row := -100000
	var last_grab := -100000
	var me_was: Vector3 = Vector3.INF
	var cell_was: Vector2i = bot.cell()
	var windowed := DisplayServer.get_name() != "headless" and view != null
	while _fi_on:
		await bot.frames(1)
		var her: GridEntity = bot.companion()  # Fetched each frame: a re-sent body is a new entity.
		var t: int = bot.now_msec() - t0
		var my_pup := _fl_puppet(view, bot.me()) if view != null else null
		var her_pup := _fl_puppet(view, her) if view != null and her != null else null
		_fi_trace(_fi_trace_me, my_pup.global_position if my_pup != null else Vector3(bot.cell().x, 0.0, bot.cell().y))
		if is_instance_valid(her):
			_fi_trace(_fi_trace_her, her_pup.global_position if her_pup != null else Vector3(her.tile.x, 0.0, her.tile.y))
		if t - last_row >= 500:
			var row := "%s %.1fs tick %d me %s" % [tag, t / 1000.0, World.tick, bot.cell()]
			var apart := World.distance(her.tile, bot.cell()) if is_instance_valid(her) else -1
			row += ", she %s, %d cells apart" % [her.tile if is_instance_valid(her) else "-", apart]
			if my_pup != null and her_pup != null:
				var me_at := my_pup.global_position
				var off := her_pup.global_position - me_at
				off.y = 0.0
				var way := Vector3.ZERO if me_was == Vector3.INF else (me_at - me_was)
				way.y = 0.0
				var behind := -off.dot(way.normalized()) if way.length() > 0.05 else NAN
				var pace := way.length() / (float(t - last_row) / 1000.0) if me_was != Vector3.INF else 0.0
				row += ", %.2f m apart, %s m behind me along my way; my pace %.2f m/s, %d cells in 0.5 s; my clip %s, hers %s" % [off.length(),
					"%.2f" % behind if not is_nan(behind) else "-", pace, World.distance(bot.cell(), cell_was), _fi_clip(my_pup), _fi_clip(her_pup)]
				if not is_nan(behind):
					_fi_behind.append(behind)
				me_was = me_at
			if windowed:
				var faults := _lens_faults(bot, view, her, NAN, _fi_pieces)
				var hp: Vector2 = bot.screen_point(her.tile) if is_instance_valid(her) else Vector2(NAN, NAN)
				var shown := not is_nan(hp.x) and Rect2(Vector2.ZERO, bot.get_viewport().get_visible_rect().size).has_point(hp)
				if not shown:
					_fi_off += 1
				if not faults.is_empty():
					_fi_faulty += 1
				row += "; she %s; %s" % ["in frame" if shown else "OUT of frame", "the lens clear" if faults.is_empty() else "VOID: " + "; ".join(faults)]
			bot.log_line(row)
			cell_was = bot.cell()
			last_row = t
		if windowed and t - last_grab >= 66 and _fi_frames.size() < 300:
			last_grab = t
			await RenderingServer.frame_post_draw
			var img := bot.get_viewport().get_texture().get_image()
			if img != null and not img.is_empty():
				img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
				_fi_times.append("%03d %.3f tick %d me %s %s she %s %s" % [_fi_frames.size(), t / 1000.0, World.tick, bot.cell(), _fi_clip(my_pup), her.tile if is_instance_valid(her) else "-",
					_fi_clip(her_pup)])
				_fi_frames.append(img)


## A point of a drawn path kept when it is FI_STEP or more from the last kept.
func _fi_trace(pts: Array, at: Vector3) -> void:
	var p := Vector2(at.x, at.z)
	if pts.is_empty() or (pts[-1] as Vector2).distance_to(p) >= FI_STEP:
		pts.append(p)


## A drawn path's turns (TASK 24, your_reports.md's zig-zag row): [turns over FI_TURN degrees between one FI_STEP and the next,
## the path's length, the turns' angles in degrees, signed (a zig-zag reads as signs that alternate)].
func _fi_turns(pts: Array) -> Array:
	var turns := 0
	var length := 0.0
	var angles: Array = []
	for i in range(1, pts.size()):
		length += (pts[i] as Vector2).distance_to(pts[i - 1])
		if i < 2:
			continue
		var a := (pts[i - 1] as Vector2) - (pts[i - 2] as Vector2)
		var b := (pts[i] as Vector2) - (pts[i - 1] as Vector2)
		if a.length() < 0.01 or b.length() < 0.01:
			continue
		var d := rad_to_deg(a.angle_to(b))
		if absf(d) > FI_TURN:
			turns += 1
			angles.append(roundi(d))
	return [turns, length, angles]


## The fall-in (the coordinator's TASK 20, 11-28): my companion out, the low camera at zoom 1.0 side-on to the course's first straight,
## a jog (the plain click's pace: Jog_Short) over a straight of 16 cells, 6 across and 8 on (two turns), each corner clicked as a
## player clicks on (bot.click, _lp_walk), from 0.5 s standing to 2.5 s after the stop; her distance behind me every 0.5 s
## (_fi_watch), one clip at speed (clip_fallin/NNN.png, a frame each 66 ms at half the window's size; clip_fallin/times.txt). The
## start is set up by the console's move (named), the walk is the player's.
func _lookfallin(bot: Node) -> void:
	var tag := "VERIFY lookfallin"
	bot.log_line("%s console: %s" % [tag, await bot.admin("hour 12")])
	await bot.settled()
	var view: Node = bot.main.get("_client3d")
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var her: GridEntity = bot.companion()
	if not bot.expect(her != null, "%s: my companion out" % tag):
		return
	var course := _lp_course(bot, 16, 6, 8)
	if not bot.expect(not course.is_empty(), "%s: a course of 16, 6 and 8 cells of open ground near %s" % [tag, SQUARE]):
		return
	# TASK 24 (12-08): the course twice, at zoom 1.0 (clip_fallin, as before) and at the nearest, 0.4 (clip_fallin_z04), each with
	# her turns counted beside mine (_fi_turns).
	for zoom: float in [1.0, 0.4]:
		await _fi_leg(bot, view, "%s zoom %.1f" % [tag, zoom], course, zoom, "clip_fallin" if zoom == 1.0 else "clip_fallin_z04")


## One run of the fall-in's course at [param zoom], its clip in [param clip_dir].
func _fi_leg(bot: Node, view: Node, tag: String, course: Array, zoom: float, clip_dir: String) -> void:
	bot.log_line("%s: the course %s; setup console: %s" % [tag, course, await bot.admin("move Tourbot %d %d wilds" % [(course[0] as Vector2i).x, (course[0] as Vector2i).y])])
	await bot.until(func() -> bool: return bot.cell() == course[0], 10.0)
	await bot.settled()
	var near: bool = await bot.until(func() -> bool: return bot.companion() != null and World.distance(bot.companion().tile, bot.cell()) <= 2, 25.0)
	await _close_panels(bot)
	var way := Vector2(course[1] - course[0])
	if view != null:
		Net.set_camera_low(true, false)
		bot.main.set("_pick_grid", Vector2(-1000, -1000))
		_lp_yaw(view, fposmod(-45.0 - rad_to_deg(way.angle()), 360.0))
		view.set("_zoom_to", zoom)
		view.set("zoom", zoom)
	await bot.seconds(1.5)
	bot.log_line("%s: at the start %s, she %s (%s); low %s, zoom %s, yaw %s (side-on to the first straight, %s)" % [tag, bot.cell(), bot.companion().tile if bot.companion() != null else "-",
		"beside me" if near else "NOT within 2", Net.get("camera_low"), view.get("zoom") if view != null else "-", view.get("yaw") if view != null else "-", way])
	_fi_frames.clear()
	_fi_times.clear()
	_fi_behind.clear()
	_fi_off = 0
	_fi_faulty = 0
	_fi_trace_me.clear()
	_fi_trace_her.clear()
	_fi_pieces = _lens_pieces(bot, view) if view != null and DisplayServer.get_name() != "headless" else []
	_fi_on = true
	var t0: int = bot.now_msec()
	_fi_watch(bot, view, t0)
	await bot.seconds(0.5)
	var t_go: int = bot.now_msec() - t0
	var got := true
	for i in range(1, course.size()):
		var there: bool = await _lp_walk(bot, course[i], 1 if i < course.size() - 1 else 0, 20.0)
		got = got and there
		bot.log_line("%s: corner %d %s reached %s at %.1f s" % [tag, i, course[i], there, (bot.now_msec() - t0) / 1000.0])
	var t_stop: int = bot.now_msec() - t0
	await bot.seconds(2.5)
	_fi_on = false
	await bot.frames(3)
	var folder: String = (bot.own_dir() as String).path_join(clip_dir)
	DirAccess.make_dir_recursive_absolute(folder)
	var saved := 0
	for i in _fi_frames.size():
		if (_fi_frames[i] as Image).save_png(folder.path_join("%03d.png" % i)) == OK:
			saved += 1
	var times := FileAccess.open(folder.path_join("times.txt"), FileAccess.WRITE)
	if times != null:
		times.store_string("# frame, seconds after the watch began (the first click %.2f s, the stop %.2f s), the tick, my cell and clip, her cell and clip\n%s\n" % [t_go / 1000.0, t_stop / 1000.0, "\n".join(_fi_times)])
		times.close()
	var most := -INF
	var sum := 0.0
	for b: float in _fi_behind:
		most = maxf(most, b)
		sum += b
	bot.log_line("%s verdict (joined): server script errors %d; the course run %s in %.1f s; she behind me %s m on average, %s m at most (%d rows on the move); rows with her out of frame %d, with the lens not clear %d (%s); %d of %d clip frames saved in %s" % [tag,
		bot.server_lines("SCRIPT ERROR").size(), "whole" if got else "NOT whole", (t_stop - t_go) / 1000.0, "%.2f" % (sum / _fi_behind.size()) if not _fi_behind.is_empty() else "-",
		"%.2f" % most if not _fi_behind.is_empty() else "-", _fi_behind.size(), _fi_off, _fi_faulty, "GOOD" if _fi_off + _fi_faulty == 0 else "VOID", saved, _fi_frames.size(), folder])
	var mine := _fi_turns(_fi_trace_me)
	var hers := _fi_turns(_fi_trace_her)
	bot.log_line("%s turns (over %.0f degrees between one %.1f step of the drawn path and the next): hers %d over %.1f (%.2f a unit), mine %d over %.1f (%.2f a unit; the course has 2 corners); her turns %s; mine %s" % [tag,
		FI_TURN, FI_STEP, hers[0], hers[1], hers[0] / maxf(hers[1], 0.01), mine[0], mine[1], mine[0] / maxf(mine[1], 0.01), hers[2], mine[2]])
	_fi_frames.clear()


func _look_pass(bot: Node) -> void:
	await bot.admin("hour 12")
	_since = bot.now_msec()
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line("VERIFY look verdict: can't judge (no Client3D: run it with tour.sh --offscreen)")
		return
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	var open: Array = await _close_panels(bot)
	if not open.is_empty():
		bot.log_line("VERIFY look verdict: STOPPED: panels open: %s" % [open])
		return
	_look_zoom(bot, view)
	await bot.seconds(2.0)
	await _look_snap(bot, view, "player_standing", bot.me())
	# The walk: a strip of 8 frames mid-walk, out along open ground; the companion's follow on the way back.
	var home: Vector2i = bot.cell()
	var out_to: Vector2i = _cell_off(bot, home, 9)
	bot.log_line("VERIFY look: walking %s -> %s and back; companion %s" % [home, out_to, bot.label(pet) if pet != null else "none"])
	var leg := await _lp_strip_first(bot, view, out_to)
	await bot.seconds(0.6)
	for k in 8:
		await _look_snap(bot, view, "player_walk_%d" % k, bot.me())
		await bot.seconds(0.12)
		leg = await _lp_click_ahead(bot, out_to, leg, false)
	await _lp_walk(bot, out_to, 1, 15.0)
	await bot.seconds(1.5)
	leg = await _lp_strip_first(bot, view, home)
	await bot.seconds(0.8)
	for k in 8:
		await _look_snap(bot, view, "companion_follow_%d" % k, pet if pet != null else bot.me())
		await bot.seconds(0.15)
		leg = await _lp_click_ahead(bot, home, leg, false)
	await _lp_walk(bot, home, 1, 15.0)
	await _look_rolf(bot, view)
	_look_zoom(bot, view)
	# Every kind met: residents by name, the rest by kind.
	var done: Dictionary = {}
	var shots: Array = []
	var t0: int = bot.now_msec()
	for round in 3:
		var kinds: Array = []
		for e: GridEntity in bot.seen():
			if e == bot.me() or e == pet or not e.spawned or e.zone != bot.me().zone or ("hp" in e and int(e.get("hp")) <= 0):
				continue
			if not (e is Resident or e is Monster):
				continue
			var key := _look_key(e)
			if done.has(key) or World.distance(e.tile, bot.cell()) > 70:
				continue
			kinds.append(e)
		kinds.sort_custom(func(x: GridEntity, y: GridEntity) -> bool: return World.distance(x.tile, bot.cell()) < World.distance(y.tile, bot.cell()))
		for v: Variant in kinds:
			if bot.now_msec() - t0 > 600000:
				break
			# Untyped, and asked before the cast (TASK 20: a body freed while I walked to the one before crashed the typed loop here).
			if not is_instance_valid(v):
				continue
			var e := v as GridEntity
			var key := _look_key(e)
			if done.has(key):
				continue
			done[key] = true
			await _lp_walk(bot, e.tile, 2, 40.0)
			await bot.until(func() -> bool: return is_instance_valid(e) and World.distance(e.tile, bot.cell()) <= 3, 6.0)
			await _close_panels(bot)
			await bot.seconds(0.8)
			if not is_instance_valid(e):
				continue
			# The stand and yaw by lookwalk's clear-lens rule (TASK 20, 12-04: 16 of 29 VOID, a stall or a building's box before the
			# lens): the drawn yaw first, then each other eighth from it, the first with a stand clear by the level; none, not taken.
			var yaw0: float = float(view.get("yaw")) if view != null else 0.0
			var kind_yaw := NAN
			var kind_stands: Array = []
			for j in 8:
				var y := fposmod(yaw0 + 45.0 * j, 360.0)
				kind_stands = _lw_stands(bot, e, y)
				if not kind_stands.is_empty():
					kind_yaw = y
					break
			if kind_stands.is_empty():
				bot.log_line("VERIFY look still kind_%s NOT SHOT: no stand by %s at %s with no building within %d of the line to the eye, at any eighth" % [key,
					bot.label(e), e.tile, LW_STILL_CLEAR])
				continue
			bot.log_line("VERIFY look kind_%s: yaw %.1f (the drawn %.1f), %d stands clear by the level: %s" % [key, kind_yaw, yaw0, kind_stands.size(), _lw_stands_words(kind_stands)])
			await _lw_stand_ready(bot, view, e, kind_yaw, kind_stands, "VERIFY look kind_%s" % key)
			if is_instance_valid(e):
				await _look_snap(bot, view, "kind_%s" % key, e, kind_yaw)
				shots.append(key)
	bot.log_line("VERIFY look verdict: %d stills: player standing, 8 walking, 8 following, %d kinds %s; judged by eye after" % [_look_n, shots.size(), shots])


func _look_key(e: GridEntity) -> String:
	var base := str(e.get("person")) if e is Resident and str(e.get("person")) != "" else String(e.name)
	while base.length() > 1 and base.right(1).is_valid_int():
		base = base.left(-1)
	var script := e.get_script() as Script
	var cls := String(script.get_global_name()) if script != null else "Entity"
	return ("%s_%s" % [cls, base]).replace(" ", "_").to_lower()


func _look_zoom(bot: Node, view: Node) -> void:
	var consts: Dictionary = (view.get_script() as Script).get_script_constant_map() if view.get_script() != null else {}
	# The low camera's own nearest when it is asked for: zoom_min() reads the mode before Client3D has switched it (bind6/7 take 1).
	var nearest: float = float(consts["LOW_ZOOM_MIN"]) if bool(Net.get("camera_low")) and consts.has("LOW_ZOOM_MIN") else float(view.call("zoom_min")) if view.has_method("zoom_min") else (float(view.get("ZOOM_MIN")) if view.get("ZOOM_MIN") != null else 0.5)  # The low camera's floor (0.4), not the high one's.
	view.set("_zoom_to", nearest)
	view.set("zoom", nearest)
	bot.log_line("VERIFY look: camera zoom set to %s (nearest), low camera %s, yaw %s" % [nearest, Net.get("camera_low"), view.get("yaw")])


## A look still of [param who]: its line with the tick and both clips (TASK 20), the drawn yaw beside [param set_yaw] when one was set,
## and the lens's faults (_lens_faults), the still marked VOID by any.
func _look_snap(bot: Node, view: Node, name: String, who: GridEntity, set_yaw := NAN) -> void:
	_look_n += 1
	var me_at: Vector2i = bot.cell()
	var inside_b := Companion.building_at(me_at)
	var faults := _lens_faults(bot, view, who if is_instance_valid(who) else bot.me(), set_yaw)
	bot.log_line("VERIFY look still %s (tick %d, %s; my cell %s, %s): %s at %s, %d from me at %s; zoom %s, yaw drawn %.1f%s, pitch %s; %s" % [name, World.tick, _lw_clips(bot, view),
		("in %s %s" % [inside_b.get("slot", "?"), inside_b.get("rect", "")]) if not inside_b.is_empty() else "outdoors", _lw_inside(view), bot.label(who) if is_instance_valid(who) else "-",
		who.tile if is_instance_valid(who) else "-", World.distance(who.tile, me_at) if is_instance_valid(who) else -1, me_at, view.get("zoom"), float(view.get("yaw")),
		"" if is_nan(set_yaw) else " (set %.1f)" % set_yaw, view.get("pitch"), "the lens clear" if faults.is_empty() else "VOID: " + "; ".join(faults)])
	await _snap(bot, "look_%s" % name)



var _no_boost := false
var _dips := 0
var _dipped := false



## Rolf's stall at yaw -45, the high camera, ordinary zoom then nearest (the coordinator, 11-11).
func _look_rolf(bot: Node, view: Node) -> void:
	var was_low: Variant = Net.get("camera_low")
	Net.set("camera_low", false)
	await _lp_walk(bot, STALL, 2, 120.0)
	await bot.until(func() -> bool: return _find_person(bot, "Rolf") != null, 20.0)
	var rolf: GridEntity = _find_person(bot, "Rolf")
	if rolf != null:
		# Beside Rolf himself (TASK 20: from STALL v0.1.242 stood 9 cells off him at (212, 203), Rolf at (203, 196)).
		await _lk_stand_by(bot, rolf)
		bot.log_line("VERIFY look rolf: beside him, me at %s, Rolf at %s" % [bot.cell(), rolf.tile if is_instance_valid(rolf) else "-"])
	await _close_panels(bot)
	for zoom: float in [1.0, float(view.get("ZOOM_MIN")) if view.get("ZOOM_MIN") != null else 0.5]:
		view.set("_zoom_to", zoom)
		view.set("zoom", zoom)
		# The lens clear of the doorway and the stall's cloth, and the yaw drawn as set (TASK 20: v0.1.242's drew 28.5 and 30.0, 73 off,
		# turned after it was set, 9 cells from him): another cell beside Rolf when not, waited a second each for any turn.
		var faults: Array = await _lens_ready(bot, view, rolf, -45.0, "VERIFY look rolf zoom %s" % zoom, 6, 1.0) if rolf != null else []
		var named: bool = bot.texts().any(func(t: String) -> bool: return t.strip_edges() == "Rolf")
		bot.log_line("VERIFY look rolf: zoom %s; the drawn yaw %.1f (set -45.0), low camera %s; Rolf at %s, %d from me at %s; his name among the HUD's 2D texts %s (a 3D name tag is judged in the still); %s" % [zoom,
			float(view.get("yaw")), Net.get("camera_low"), rolf.tile if rolf != null else "-", World.distance(rolf.tile, bot.cell()) if rolf != null else -1, bot.cell(), named,
			"the lens clear" if faults.is_empty() else "VOID: " + "; ".join(faults)])
		await _look_snap(bot, view, "rolf_yaw-45_zoom%s" % str(zoom).replace(".", ""), rolf if rolf != null else bot.me(), -45.0)
	Net.set("camera_low", was_low)



# --- 853, townsfolk keep moving (npc's list, 11-11) ------------------------------------------------------------------------

const T853_SPOTS := [Vector2i(212, 205), Vector2i(219, 195), Vector2i(204, 216)]
const T853_HOURS := [10, 15]
const T853_STAY := 150.0


func _town853(bot: Node) -> void:
	_since = bot.now_msec()
	var folk := {}  # label -> {tile, still_since, moving, last_seen, moves: [ms], gaps: [s], stops_open, stops_wall, seat}
	var starts: Array = []  # ms of every move start, all residents
	var rolf_cells := {}
	var t0: int = bot.now_msec()
	for hour: int in T853_HOURS:
		bot.log_line("VERIFY town853 hour %d: %s" % [hour, await bot.admin("hour %d" % hour)])
		for spot: Vector2i in T853_SPOTS:
			await bot.walk_to(spot, 1, 60.0)
			await _close_panels(bot)
			var until: int = bot.now_msec() + int(T853_STAY * 1000.0)
			while bot.now_msec() < until:
				_t853_sample(bot, folk, starts, rolf_cells)
				await bot.seconds(1.0)
	# Gaps, in step, stops.
	var gaps_all: Array = []
	var seat_gaps: Array = []
	var short: Array = []
	var opened := 0
	var walled := 0
	var walled_at: Array = []
	for n: String in folk:
		var f: Dictionary = folk[n]
		opened += int(f["stops_open"])
		walled += int(f["stops_wall"])
		walled_at.append_array(f["wall_cells"])
		for g: float in f["gaps"]:
			(seat_gaps if bool(f["seat"]) else gaps_all).append(g)
			if not bool(f["seat"]) and g < 40.0:
				short.append("%s %.0f s" % [n, g])
		bot.log_line("VERIFY town853 person %s: moves %d, gaps %s s, stops facing open %d / a wall %d, seat %s" % [n, (f["moves"] as Array).size(),
			(f["gaps"] as Array).map(func(x: float) -> String: return "%.0f" % x), f["stops_open"], f["stops_wall"], f["seat"]])
	var most := 0
	var most_at := 0
	for t: int in starts:
		var together := starts.filter(func(u: int) -> bool: return u >= t and u - t <= 2000).size()
		if together > most:
			most = together
			most_at = t
	gaps_all.sort()
	var idle_folk := folk.keys().filter(func(n: String) -> bool: return not bool(folk[n]["seat"]) and (folk[n]["moves"] as Array).size() > 0).size()
	var never := folk.keys().filter(func(n: String) -> bool: return (folk[n]["moves"] as Array).is_empty() and int(folk[n]["seen_s"]) >= 120)
	# Talk: each resident in sight clicked once.
	var talk_from: int = bot.now_msec()
	var asked := 0
	for e: GridEntity in bot.seen().filter(func(x: GridEntity) -> bool: return x is Resident and x.spawned).slice(0, 10):
		if not is_instance_valid(e):
			continue
		await bot.walk_to(e.tile, 2, 30.0)
		await bot.click(e.tile)
		await bot.seconds(3.0)
		await _close_panels(bot)
		asked += 1
	var lines: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= _since).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], str(l["text"])])
	var road: Array = lines.filter(func(l: String) -> bool: return "road from the road" in l.to_lower())
	var hearsay: Array = lines.filter(func(l: String) -> bool: return "it is said that" in l.to_lower())
	var bad_case: Array = []
	for l: String in hearsay:
		var i := l.to_lower().find("it is said that ") + "it is said that ".length()
		var word := l.substr(i).get_slice(" ", 0)
		if word in ["The", "A", "An", "Old", "Young", "Some", "One", "Every", "No"]:
			bad_case.append(l.left(120))
	bot.log_line("VERIFY town853 lines: %d heard (%d residents clicked); \"the road from the road\" %s; hearsay %s" % [lines.size(), asked, road, hearsay.map(func(l: String) -> String: return l.left(120))])
	var rolf_list: Array = rolf_cells.keys().map(func(c: Vector2i) -> String: return "%s stood %d s, passing %d s" % [c, int(rolf_cells[c]["still"]), int(rolf_cells[c]["passing"])])
	var at_work := 0
	var work_at: Array = []
	for n: String in folk:
		at_work += int(folk[n].get("stops_work", 0))
		work_at.append_array(folk[n].get("work_cells", []))
	bot.log_line("VERIFY town853 stops at work: %d %s" % [at_work, work_at.slice(0, 10)])
	bot.log_line("VERIFY town853 verdict: watched %.0f min, %d residents; MOVES: %d idle folk moved, gaps %s s (median %s, %d under 40 s: %s), seated gaps %s; never moved though seen 2 min+: %s | IN STEP: at most %d moves started within 2 s | STOPS: facing open %d, a wall %d %s | ROLF stood on %s | ROAD line %s | HEARSAY %d heard, plain word capitalised %s" % [
		(bot.now_msec() - t0) / 60000.0, folk.size(), idle_folk, gaps_all.map(func(x: float) -> String: return "%.0f" % x).slice(0, 40),
		("%.0f" % gaps_all[gaps_all.size() / 2]) if not gaps_all.is_empty() else "-", short.size(), short.slice(0, 6),
		seat_gaps.map(func(x: float) -> String: return "%.0f" % x), never, most, opened, walled, walled_at.slice(0, 6), rolf_list,
		"SEEN %s" % [road] if not road.is_empty() else "not heard", hearsay.size(), bad_case if not bad_case.is_empty() else "none"])


func _t853_sample(bot: Node, folk: Dictionary, starts: Array, rolf_cells: Dictionary) -> void:
	var now: int = bot.now_msec()
	for e: GridEntity in bot.seen():
		if not (e is Resident) or not e.spawned or e.zone != bot.me().zone:
			continue
		var n: String = str(e.get("person")) if str(e.get("person")) != "" else String(e.name)
		var act := str(e.get("activity")).to_lower()
		if not folk.has(n):
			folk[n] = {"tile": e.tile, "still_since": now, "moving": false, "last_seen": now, "moves": [], "gaps": [], "stops_open": 0, "stops_wall": 0,
				"wall_cells": [], "seat": false, "seen_s": 0, "kept_since": now, "stops_work": 0, "work_cells": []}
		var f: Dictionary = folk[n]
		if now - int(f["last_seen"]) > 3000:
			f["kept_since"] = now  # Out of view: a gap across it isn't counted.
			f["moves"] = []
			f["tile"] = e.tile
			f["still_since"] = now
			f["moving"] = false
		f["last_seen"] = now
		f["seen_s"] = int(f["seen_s"]) + 1
		if "sit" in act or "seat" in act:
			f["seat"] = true
		if n == "Rolf":
			var rc: Dictionary = rolf_cells.get(e.tile, {"still": 0, "passing": 0})
			rc["still" if e.tile == f["tile"] else "passing"] = int(rc["still" if e.tile == f["tile"] else "passing"]) + 1
			rolf_cells[e.tile] = rc
		if e.tile != f["tile"]:
			if not bool(f["moving"]) and now - int(f["still_since"]) >= 3000:
				var moves: Array = f["moves"]
				if not moves.is_empty():
					(f["gaps"] as Array).append((now - int(moves.back())) / 1000.0)
				moves.append(now)
				starts.append(now)
			f["moving"] = true
			f["tile"] = e.tile
			f["still_since"] = now
		elif bool(f["moving"]) and now - int(f["still_since"]) >= 3000:
			f["moving"] = false
			if act != "" and act != "<null>" and not "idle" in act and not "wander" in act:
				f["stops_work"] = int(f.get("stops_work", 0)) + 1
				(f["work_cells"] as Array).append("%s %s %s" % [n, e.tile, act])
			elif World.is_walkable(e.tile + e.facing):
				f["stops_open"] = int(f["stops_open"]) + 1
			else:
				f["stops_wall"] = int(f["stops_wall"]) + 1
				(f["wall_cells"] as Array).append("%s %s" % [n, e.tile])



# --- loop 1, "Wren wants to go fishing", blind as a new player (Jeff's ledger; the coordinator, 11-12) -----------------------

const L1_WATER := Vector2i(223, 226)
const L1_BANK := Vector2i(225, 228)
var _l1: Dictionary = {}


func _l1_step(bot: Node, n: int, name: String, verdict: String, detail: String) -> void:
	_l1[n] = "%s: %s" % [name, verdict]
	bot.log_line("VERIFY loop1 step %d (%s): %s | %s" % [n, name, verdict, detail])


func _l1_fish(bot: Node) -> int:
	var n := 0
	for i in bot.me().slots.size():
		var x := str(bot.me().slots[i])
		if not x.is_empty() and not "rod" in x and not "cooked" in x and ("fish" in x or "perch" in x or "trout" in x or "pike" in x or "carp" in x):
			n += maxi(World.slot_count(bot.me(), i), 1)  # a stack counts each
	return n


func _l1_her_lines(bot: Node, pet: GridEntity, since: int) -> Array:
	if pet == null:
		return []
	return bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since and str(l["entity"]) == str(pet.get_path())).map(func(l: Dictionary) -> String: return str(l["text"]))


func _l1_screen(bot: Node, words: Array) -> Array:
	return bot.texts().filter(func(t: String) -> bool: return words.any(func(w: String) -> bool: return w in t.to_lower()))


func _l1_told(bot: Node, since: int) -> Array:
	return bot.told_since(since).map(func(l: Dictionary) -> String: return str(l["text"]))


func _loop1(bot: Node) -> void:
	await bot.admin("hour 9")
	var t0: int = bot.now_msec()
	_since = t0
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	bot.log_line("VERIFY loop1 start: at %s, gold %d, pack %s, companion %s (her hands %s)" % [bot.cell(), int(bot.main.gold),
		Array(bot.me().slots).filter(func(x: String) -> bool: return not x.is_empty()), bot.label(pet) if pet != null else "none", pet.slots.slice(4, 6) if pet != null else "-"])
	await _snap(bot, "loop1_0_start")
	# 1. She says so: two quiet minutes in town, nothing asked.
	await bot.seconds(120.0)
	var quiet: Array = _l1_her_lines(bot, pet, t0)
	var fishy: Array = quiet.filter(func(t: String) -> bool: return "fish" in t.to_lower() or "pond" in t.to_lower() or "rod" in t.to_lower() or "water" in t.to_lower())
	_l1_step(bot, 1, "she says so", "SEEN" if not fishy.is_empty() else "NOT SEEN", "2 min quiet in town: her fishing lines %s; all she said %s; on screen %s" % [fishy, quiet, _l1_screen(bot, ["fish", "pond", "rod"])])
	# 2. She goes with you: asked with no rod on either of us.
	var asked: int = bot.now_msec()
	bot.main._send_chat("Let's go fishing.")
	var path: Array = []
	for i in 8:
		await bot.seconds(4.0)
		if pet != null:
			path.append("%s(%d to the pond)" % [pet.tile, World.distance(pet.tile, L1_WATER)])
	var said2: Array = _l1_her_lines(bot, pet, asked)
	var refused: bool = said2.any(func(t: String) -> bool: return "no rod to fish" in t.to_lower())
	_l1_step(bot, 2, "she goes with you", "NOT SEEN (refused)" if refused else ("SEEN" if not said2.is_empty() else "NOT SEEN (no word)"),
		"\"Let's go fishing.\" with no rod: she said %s; her cells each 4 s %s; told me %s" % [said2, path, _l1_told(bot, asked)])
	await _snap(bot, "loop1_2_asked")
	# 3. You get a rod: Rolf with 0 gold.
	var pointed: Array = _l1_screen(bot, ["rolf", "stall", "rod"])
	_guess(bot, "walked to Rolf's stall (the ledger names him); on screen naming Rolf/stall/rod before: %s" % [pointed])
	var gold0 := int(bot.main.gold)
	var t3: int = bot.now_msec()
	var rolf := await _open_rolf(bot)
	var bp: BarterPanel = bot.main.barter_panel
	var rod_id := ""
	var rod_words := ""
	if rolf != null and bp.is_open() and _sv(bot) != null:
		await _snap(bot, "loop1_3_rolf")
		_sv_log(bot, "loop1 Rolf's window at 0 gold")
		var spec := _sv_find(bot, "goods", ["rod"])
		if not spec.is_empty():
			rod_words = "%s (price %s)" % [spec.get("words"), spec.get("price")]
			rod_id = str(spec.get("key"))
			bot.log_line("VERIFY loop1 rod square in the store window: %s; pressed: %s" % [rod_words, await _sv_press(bot, str(spec.get("kind")), spec.get("key"))])
			await bot.until(func() -> bool: return _slot_of(bot, "rod") >= 0, 6.0)
		else:
			bot.log_line("VERIFY loop1 no square with \"rod\" in Rolf's goods: %s" % [_sv_words(bot, "goods")])
		await _snap(bot, "loop1_3_rod")
		_sv_log(bot, "loop1 after the rod")
		await _close_panels(bot)
	elif rolf != null and bp.is_open():
		await _snap(bot, "loop1_3_rolf")
		for w: Dictionary in bp.wares:
			var words := bp.box_words("ware", w.get("id"))
			if rod_id.is_empty() and "rod" in words.to_lower():
				rod_id = str(w.get("id"))
				rod_words = "%s (cost %s)" % [words, w.get("cost")]
		if not rod_id.is_empty():
			bp.click_box("ware", rod_id)
			await bot.frames(3)
			var label := bp.button_shown()
			bot.log_line("VERIFY loop1 rod square: \"%s\"; button \"%s\" dim %s, why \"%s\"" % [rod_words, label, bp._button.disabled, bp.why_shown()])
			if not bp._button.disabled:
				bp._button.pressed.emit()
				await bot.until(func() -> bool: return _slot_of(bot, "rod") >= 0, 6.0)
				await bot.seconds(1.0)
		await _snap(bot, "loop1_3_rod")
		await _close_panels(bot)
	var said_rolf: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t3 and str(l["speaker"]) == "Rolf").map(func(l: Dictionary) -> String: return str(l["text"]))
	var rod := _slot_of(bot, "rod")
	_l1_step(bot, 3, "you get a rod", "SEEN (free)" if rod >= 0 and int(bot.main.gold) == gold0 else ("SEEN (paid)" if rod >= 0 else "NOT SEEN"),
		"Rolf %s; his rod square %s; rod in slot %d; gold %d -> %d; Rolf said %s; told %s" % ["found" if rolf != null else "NOT found",
		rod_words if not rod_words.is_empty() else "none", rod, gold0, int(bot.main.gold), said_rolf, _l1_told(bot, t3)])
	if rod < 0:
		bot.log_line("VERIFY loop1 verdict: stopped at step 3 (no rod); steps %s" % [_l1.values()])
		return
	# 4. Find the water and fish: Jeff's pond, a click on the water; a click in the bite strikes.
	# The first cast from afar (the coordinator, v0.1.212): a click on the pond from where Rolf left me; the walk to a bank and the cast.
	var far_from: Vector2i = bot.cell()
	var far_t: int = bot.now_msec()
	var far_path: Array = []
	await bot.click(L1_WATER)
	while bot.now_msec() - far_t < 60000:
		await bot.seconds(1.0)
		far_path.append(bot.cell())
		if bot.me().fishing is Dictionary and not str(bot.me().fishing.get("state", "")).is_empty():
			break
	var far_state := str(bot.me().fishing.get("state", "")) if bot.me().fishing is Dictionary else ""
	bot.log_line("VERIFY loop1 far click on the pond %s from %s (%d off): after %.1f s at %s, cast state \"%s\"; my cells each 1 s %s; told %s" % [L1_WATER, far_from, World.distance(far_from, L1_WATER),
		(bot.now_msec() - far_t) / 1000.0, bot.cell(), far_state, far_path, _l1_told(bot, far_t)])
	if not far_state.is_empty():
		var far_states: Array = [far_state]
		var far_end: int = bot.now_msec() + 70000
		while bot.now_msec() < far_end:
			var st := str(bot.me().fishing.get("state", "")) if bot.me().fishing is Dictionary else ""
			if st != far_states.back():
				far_states.append(st)
				if st == "bite":
					await bot.seconds(0.35)
					await bot.click(L1_WATER)
			if st in ["", "landed", "missed"]:
				break
			await bot.frames(2)
		bot.log_line("VERIFY loop1 far cast: %s; fish on me %d" % [" -> ".join(far_states), _l1_fish(bot)])
		await bot.seconds(1.5)
	else:
		_guess(bot, "the far click cast nothing: walked to the bank (225,228)")
		await bot.walk_to(L1_BANK, 0, 120.0)
	await bot.seconds(2.0)
	var asked4: int = bot.now_msec()
	bot.main._send_chat("Let's go fishing.")
	var casts: Array = []
	var caught := 0
	var first_catch := false
	var hostiles: Array = []
	for c in 10:
		if caught >= 3:
			break
		var fish0 := _l1_fish(bot)
		var told0: int = bot.now_msec()
		await bot.click(L1_WATER)
		var states: Array = []
		var t_end: int = bot.now_msec() + 70000
		while bot.now_msec() < t_end:
			var st := str(bot.me().fishing.get("state", "")) if bot.me().fishing is Dictionary else ""
			if not st.is_empty() and (states.is_empty() or states.back() != st):
				states.append(st)
				await _snap(bot, "loop1_4_cast%d_%s" % [c, st])
				if st == "bite":
					await bot.seconds(0.35)  # a player's reaction
					await bot.click(L1_WATER)
			if st in ["landed", "missed"] or (not states.is_empty() and st.is_empty()):
				break
			if states.is_empty() and bot.now_msec() > t_end - 62000:
				break
			await bot.frames(2)
		await bot.seconds(1.5)
		for h: Variant in _hostiles_near(bot, L1_WATER, 10):
			if not h in hostiles:
				hostiles.append(h)
		var got := _l1_fish(bot) > fish0
		if got:
			caught += 1
			if not first_catch:
				first_catch = true
				await bot.seconds(2.0)
				bot.log_line("VERIFY loop1 first catch: on screen %s; her %s" % [_l1_screen(bot, ["leisure", "company", "bond", "regard"]), _l1_her_lines(bot, pet, asked4)])
				await _snap(bot, "loop1_7_reward")
		var told: Array = _l1_told(bot, told0)
		casts.append("%d: %s%s; told %s" % [c, " -> ".join(states) if not states.is_empty() else "NO CAST", " (CAUGHT)" if got else "", told])
		bot.log_line("VERIFY loop1 cast %s; rod in slot %d; server %s" % [casts.back(), _slot_of(bot, "rod"), bot.server_lines("fish: ").slice(-2)])
		if states.is_empty() and told.any(func(t: String) -> bool: return "fished out" in t.to_lower()):
			break
	var her_cast: bool = pet != null and bot.server_lines("fish: %s casts" % pet.name).size() > 0
	_l1_step(bot, 4, "you find the water and fish", "SEEN" if caught > 0 and not str(casts[0]).contains("NO CAST") else "NOT SEEN",
		"click on (223,226) from the bank: %d fish in %d casts; casts %s; she cast too %s; she said %s" % [caught, casts.size(), casts, her_cast, _l1_her_lines(bot, pet, asked4)])
	# The rod back in the pack once I walk off.
	var away := _cell_off(bot, L1_BANK, 6)
	await bot.walk_to(away, 0, 30.0)
	await bot.seconds(1.0)
	bot.log_line("VERIFY loop1 rod after walking off to %s: slot %d (%s)" % [bot.cell(), _slot_of(bot, "rod"), "in hand" if _slot_of(bot, "rod") in [4, 5] else "in the pack"])
	# 5. Something in the way at the pond.
	_l1_step(bot, 5, "something gets in the way at the pond", "SEEN" if not hostiles.is_empty() else "NOT SEEN", "hostiles within 10 of the water while fishing %s; server wanderer lines %s" % [hostiles, bot.server_lines("wander").slice(-3)])
	# 6a. Cook one at the square's fire (the coordinator, 11-12): a right-click on a perch, first away from any fire.
	await _l1_cook(bot)
	# 6. Come home and sell: Rolf (his stall) takes fish.
	var fish_n := _l1_fish(bot)
	var gold6 := int(bot.main.gold)
	var sold := "-"
	var t6: int = bot.now_msec()
	if fish_n > 0:
		rolf = await _open_rolf(bot)
		if rolf != null and bp.is_open() and _sv(bot) != null:
			var raw := _slot_exact(bot, "fish")
			_sv_log(bot, "loop1 Rolf's window with %d fish" % fish_n)
			await _snap(bot, "loop1_6_sell")
			sold = "the store window: perch in slot %d pressed: %s; fish left %d" % [raw, await _sv_press(bot, "mine", raw) if raw >= 0 else "no raw perch", _l1_fish(bot)]
			_sv_log(bot, "loop1 after the sale")
			await _close_panels(bot)
		elif rolf != null and bp.is_open():
			var at := -1
			for i in bot.me().slots.size():
				var x := str(bot.me().slots[i])
				if at < 0 and not x.is_empty() and not "rod" in x and ("fish" in x or "perch" in x):
					at = i
			bp._select_mine(true, at)
			await bot.frames(3)
			var label := bp.button_shown()
			var dim: bool = bp._button.disabled
			var why := bp.why_shown()
			await _snap(bot, "loop1_6_sell")
			if not dim:
				bp._button.pressed.emit()
				await bot.seconds(2.0)
			sold = "fish in slot %d clicked: button \"%s\" dim %s why \"%s\"; pressed: fish left %d, gold %d -> %d" % [at, label, dim, why, _l1_fish(bot), gold6, int(bot.main.gold)]
			await _close_panels(bot)
	var heard_rolf: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t6 and str(l["speaker"]) == "Rolf").map(func(l: Dictionary) -> String: return str(l["text"]))
	_l1_step(bot, 6, "you come home; sell the fish", "SEEN" if int(bot.main.gold) > gold6 else "NOT SEEN", "%d fish carried home; %s; Rolf said %s; told %s" % [fish_n, sold, heard_rolf, _l1_told(bot, t6)])
	# 7. The reward: logged at the first catch (above).
	_l1_step(bot, 7, "the reward shows", "see the first-catch line" if first_catch else "NOT SEEN (no catch)", "her needs %s" % [str(pet.get("needs")) if pet != null else "-"])
	bot.log_line("VERIFY loop1 verdict: %s; %.0f min" % [" | ".join(_l1.keys().map(func(k: int) -> String: return "%d %s" % [k, _l1[k]])), (bot.now_msec() - t0) / 60000.0])



# --- crypt_sword (the coordinator, 11-12 (a)) ---------------------------------------------------------------------------------

var _sword_first := false
var _fw_on := false
var _fw: Dictionary = {}


## Rolf's sword bought as a player does at his stall, the purse topped to 50 by the console first (a stand-in, logged).
func _sword_buy(bot: Node, b: Object) -> void:
	bot.log_line("VERIFY sword: 50 gold given by the console (stand-in; a newcomer has 0)")
	await bot.admin("gold Tourbot 50 tour")
	var rolf := await _open_rolf(bot)
	var bought := false
	if rolf != null and bot.main.barter_panel.is_open():
		bought = await b._buy(bot, "sword")
	await _close_panels(bot)
	bot.log_line("VERIFY sword bought %s: hands %s, purse %d" % [bought, bot.me().slots.slice(4, 6), int(bot.main.gold)])
	var sword := _slot_of(bot, "sword")
	if sword >= 0 and not sword in [4, 5]:
		bot.main.pack_double_click(true, sword)
		await bot.seconds(1.5)
		bot.log_line("VERIFY sword: double-clicked from slot %d to wield: hands %s" % [sword, bot.me().slots.slice(4, 6)])


## The first robber fight sampled every 0.25 s from [param t0] while _fw_on: first robber line, first blow on me, first fall,
## first robber down (the server's "[named] X fell"), most robbers within 2 and 6 cells.
func _fight_watch(bot: Node, t0: int) -> void:
	_fw = {"line": "-", "blow": "-", "fall": "-", "down": "-", "near2": 0, "near6": 0, "who": {}}
	var heard0: int = bot.heard.size()
	var blows0: int = bot.blows.size()
	var fell0: int = bot.server_lines("[named]").filter(func(l: String) -> bool: return " fell" in l).size()
	var names := {}
	while _fw_on:
		var t := "%.1f" % ((bot.now_msec() - t0) / 1000.0)
		var me: Player = bot.me()
		var robbers: Array = bot.seen("robber").filter(func(e: GridEntity) -> bool: return e is Monster and int(e.hp) > 0)
		for e: GridEntity in robbers:
			names[str(e.get("given_name"))] = true
		if str(_fw["line"]) == "-" and bot.heard.slice(heard0).any(func(l: Dictionary) -> bool: return names.has(str(l["speaker"]))):
			_fw["line"] = t
		if str(_fw["blow"]) == "-" and me != null and bot.blows.slice(blows0).any(func(x: Dictionary) -> bool: return x["who"] == me.get_instance_id() and x["kind"] == "struck"):
			_fw["blow"] = t
		if str(_fw["fall"]) == "-" and (me == null or int(me.hp) <= 0 or bot.zone() != "barrow"):
			_fw["fall"] = t
		if str(_fw["down"]) == "-" and bot.server_lines("[named]").filter(func(l: String) -> bool: return " fell" in l).size() > fell0:
			_fw["down"] = t
		if me != null and bot.zone() == "barrow":
			var n2 := 0
			var n6 := 0
			for e: GridEntity in robbers:
				var d := World.distance(e.tile, me.tile)
				if d <= 2:
					n2 += 1
					(_fw["who"] as Dictionary)[str(e.get("given_name"))] = true
				if d <= 6:
					n6 += 1
			_fw["near2"] = maxi(int(_fw["near2"]), n2)
			_fw["near6"] = maxi(int(_fw["near6"]), n6)
		await bot.seconds(0.25)


## Up the crypt's stair on foot to the wilds, then back down by the temple's stair: each leg timed, where it came out.
func _stair_round(bot: Node) -> void:
	if bot.zone() != "barrow":
		bot.log_line("VERIFY sword stair: not in the crypt (in %s), the round skipped" % bot.zone())
		return
	var t0: int = bot.now_msec()
	await bot.walk_to(CRYPT_OUT, 0, 120.0)
	var up: bool = await bot.until(func() -> bool: return bot.zone() == "wilds", 30.0)
	await bot.settled()
	var up_at: Vector2i = bot.cell()
	var up_s: float = (bot.now_msec() - t0) / 1000.0
	t0 = bot.now_msec()
	await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	var down: bool = await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	bot.log_line("VERIFY sword stair: UP on foot %s in %.1f s, came out at %s | back DOWN %s in %.1f s, at %s" % ["SEEN" if up else "NOT SEEN", up_s, up_at,
		"SEEN" if down else "NOT SEEN", (bot.now_msec() - t0) / 1000.0, bot.cell()])



# --- follow (companions, 11-12: her stops and starts while I walk steadily) -------------------------------------------------

const FOL_ROLF := Vector2i(203, 198)
var _fol_on := false
var _fol_me: Array = []
var _fol_her: Array = []


func _follow(bot: Node) -> void:
	await bot.admin("hour 10")
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	if pet == null:
		bot.log_line("VERIFY follow verdict: no companion")
		return
	await bot.seconds(3.0)
	var square: Array = _fol_pair(bot, bot.cell(), 8)
	var row: Array = _fol_pair(bot, FOL_ROLF, 7)
	bot.log_line("VERIFY follow start at %s, her %s; square legs %s, stall row legs %s" % [bot.cell(), pet.tile, square, row])
	var keys := await _fol_calibrate(bot)
	bot.log_line("VERIFY follow keys: %s" % [keys])
	var verdicts: Array = []
	# companions (11-12): (a) an open loop with no turn-backs (its corners in FOLLOW_LOOP "x,y;x,y;..."), (b) the square, Rolf's stall,
	# the temple door and back (the walk with turn-backs). Each walked round its cells for a minute, keys then clicks.
	var legs: Array = []
	var loop_cells: Array = []
	for pair: String in OS.get_environment("FOLLOW_LOOP").split(";", false):
		var xy := pair.split(",")
		if xy.size() == 2:
			loop_cells.append(Vector2i(int(xy[0]), int(xy[1])))
	legs.append(["open loop", loop_cells] if loop_cells.size() >= 3 else ["square", square])
	legs.append(["square-Rolf-temple", [Vector2i(192, 198), Vector2i(203, 198), Vector2i(189, 201)]])
	for leg: Array in legs:
		var ends: Array = leg[1]
		if ends.size() < 2:
			bot.log_line("VERIFY follow %s: no two ends found, leg skipped" % leg[0])
			continue
		await bot.walk_to(ends[0], 0, 60.0)
		await bot.seconds(3.0)
		for how: String in ["keys", "clicks"]:
			if how == "keys" and keys.is_empty():
				continue
			_fol_me = []
			_fol_her = []
			_fol_on = true
			_fol_sample(bot, pet)
			_fol_draw(bot, pet, bot.out_dir.path_join("draw_%s_%s.log" % [str(leg[0]).replace(" ", "_"), how]))
			var t0: int = bot.now_msec()
			var i := 1
			while bot.now_msec() - t0 < 60000:
				if how == "keys":
					await _fol_key_walk(bot, keys, ends[i % ends.size()], 60.0 - (bot.now_msec() - t0) / 1000.0)
				else:
					await bot.walk_to(ends[i % ends.size()], 0, 60.0 - (bot.now_msec() - t0) / 1000.0)
				i += 1
			_fol_on = false
			await bot.seconds(0.3)
			verdicts.append(_fol_report(bot, "%s by %s" % [leg[0], how]))
			await bot.seconds(3.0)
	bot.log_line("VERIFY follow verdict: %s" % " | ".join(verdicts))


## Two walkable cells about [param reach] apart across [param mid], on the axis with the straighter path.
func _fol_pair(bot: Node, mid: Vector2i, reach: int) -> Array:
	var best: Array = []
	var best_len := 1 << 20
	for axis: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		var a := Vector2i(-1, -1)
		var b := Vector2i(-1, -1)
		for r in range(reach, 2, -1):
			if a.x < 0 and World.is_walkable(mid - axis * r) and not World.walk_path(bot.cell(), mid - axis * r, bot.me()).is_empty():
				a = mid - axis * r
			if b.x < 0 and World.is_walkable(mid + axis * r) and not World.walk_path(bot.cell(), mid + axis * r, bot.me()).is_empty():
				b = mid + axis * r
		if a.x < 0 or b.x < 0:
			continue
		var n: int = World.walk_path(a, b, bot.me()).size()
		var straight: int = World.distance(a, b)
		if n > 0 and n - straight < best_len:
			best_len = n - straight
			best = [a, b]
	return best


func _fol_hold(action: String, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = Keys.code(action)
	event.physical_keycode = Keys.code(action)
	event.pressed = down
	Input.parse_input_event(event)


## Each walk key held 0.8 s: the cell step it gave, {action: Vector2i}.
func _fol_calibrate(bot: Node) -> Dictionary:
	var out := {}
	for action: String in ["forward", "right", "back", "left"]:
		var c0: Vector2i = bot.cell()
		_fol_hold(action, true)
		await bot.seconds(0.8)
		_fol_hold(action, false)
		await bot.seconds(0.6)
		var d: Vector2i = bot.cell() - c0
		if d != Vector2i.ZERO:
			out[action] = Vector2i(signi(d.x), signi(d.y))
	return out


## Walked toward [param goal] by held keys: each 0.1 s the keys whose steps close the gap held, the rest let go.
func _fol_key_walk(bot: Node, keys: Dictionary, goal: Vector2i, most: float) -> void:
	var end: int = bot.now_msec() + int(maxf(most, 0.0) * 1000.0)
	var still := 0
	var last: Vector2i = bot.cell()
	while bot.now_msec() < end and bot.cell() != goal and still < 15:
		var gap: Vector2i = goal - bot.cell()
		for action: String in keys:
			var step: Vector2i = keys[action]
			var want: bool = (step.x != 0 and signi(gap.x) == step.x) or (step.y != 0 and signi(gap.y) == step.y)
			if want != Keys.held(action):
				_fol_hold(action, want)
		await bot.seconds(0.1)
		still = still + 1 if bot.cell() == last else 0
		last = bot.cell()
	for action: String in keys:
		if Keys.held(action):
			_fol_hold(action, false)


func _fol_sample(bot: Node, pet: GridEntity) -> void:
	while _fol_on:
		var me: Player = bot.me()
		if me != null and is_instance_valid(pet):
			_fol_me.append([bot.now_msec(), me.tile])
			_fol_her.append([bot.now_msec(), pet.tile, World.distance(pet.tile, me.tile)])
		await bot.seconds(0.1)


## Her still spans while I kept walking (I moved at least 2 cells during it): counts per minute at 0.3, 0.5 and 1.0 s.
func _fol_report(bot: Node, tag: String) -> String:
	var n := _fol_her.size()
	if n < 10:
		bot.log_line("VERIFY follow %s: too few samples (%d)" % [tag, n])
		return "%s: no samples" % tag
	var mins: float = (int(_fol_her[n - 1][0]) - int(_fol_her[0][0])) / 60000.0
	var my_cells := 0
	var her_cells := 0
	for k in range(1, n):
		if _fol_me[k][1] != _fol_me[k - 1][1]:
			my_cells += 1
		if _fol_her[k][1] != _fol_her[k - 1][1]:
			her_cells += 1
	var spans: Array = []
	var k0 := 0
	for k in range(1, n + 1):
		if k < n and _fol_her[k][1] == _fol_her[k0][1]:
			continue
		var dur: float = (int(_fol_her[k - 1][0]) - int(_fol_her[k0][0])) / 1000.0
		var moved := 0
		for j in range(k0 + 1, k):
			if _fol_me[j][1] != _fol_me[j - 1][1]:
				moved += 1
		var pre := maxi(k0 - 3, 0)
		var her_off: Vector2i = _fol_her[pre][1] - _fol_me[pre][1]
		var my_dir: Vector2i = _fol_me[mini(k0 + 5, n - 1)][1] - _fol_me[k0][1]
		var turn: bool = her_off.x * my_dir.x + her_off.y * my_dir.y > 0
		if dur >= 0.3 and moved >= 2:
			spans.append({"at": _fol_her[k0][1], "s": dur, "d0": _fol_her[k0][2], "d1": _fol_her[k - 1][2], "my": moved,
				"t": (int(_fol_her[k0][0]) - int(_fol_her[0][0])) / 1000.0, "turn": turn})
		k0 = k
	var c3 := spans.size()
	var c5 := spans.filter(func(x: Dictionary) -> bool: return float(x["s"]) >= 0.5).size()
	var c10 := spans.filter(func(x: Dictionary) -> bool: return float(x["s"]) >= 1.0).size()
	for x: Dictionary in spans:
		bot.log_line("VERIFY follow %s pause at %.1f s (%s): her cell %s still %.1f s while I stepped %d cells; her distance %d -> %d" % [
			tag, x["t"], "TURN-BACK" if x["turn"] else "other", x["at"], x["s"], x["my"], x["d0"], x["d1"]])
	var turns := spans.filter(func(x: Dictionary) -> bool: return x["turn"]).size()
	var line := "%s: %.2f min, my cells %d, hers %d; pauses (her still while I stepped 2+) %.1f/min at >=0.3 s (%d turn-backs, %d other), %.1f/min at >=0.5 s, %.1f/min at >=1.0 s" % [
		tag, mins, my_cells, her_cells, c3 / mins, turns, c3 - turns, c5 / mins, c10 / mins]
	bot.log_line("VERIFY follow %s" % line)
	return line



# --- v0.1.212: the store window (852), cooking, the temple (the coordinator, 11-12 06:35) ------------------------------------

## The store window (StoreView) when it shows, else null (builds before 852 have none).
func _sv(bot: Node) -> Control:
	var sv: Variant = bot.main.barter_panel.get("_store_view")
	return sv as Control if sv is Control and (sv as Control).visible else null


## The squares of a side ("goods" or "mine") as the window's state has them: {kind, key, item, words, price, ...}.
func _sv_specs(bot: Node, side: String) -> Array:
	if _sv(bot) == null:
		return []
	var state: Dictionary = bot.main.barter_panel.call("_store_state")
	return (state.get(side, []) as Array).filter(func(x: Dictionary) -> bool: return not str(x.get("item", "")).is_empty())


func _sv_words(bot: Node, side: String) -> Array:
	return _sv_specs(bot, side).map(func(x: Dictionary) -> String: return "%s%s" % [x.get("words"), (" %s g" % x.get("price")) if int(x.get("price", -1)) >= 0 else ""])


## The first square on [param side] whose words or item hold any of [param words].
func _sv_find(bot: Node, side: String, words: Array) -> Dictionary:
	for x: Dictionary in _sv_specs(bot, side):
		var text := ("%s %s" % [x.get("words"), x.get("item")]).to_lower()
		if words.any(func(w: String) -> bool: return w in text):
			return x
	return {}


## What the window shows now, one line: title, tabs, goods, pack squares with prices, gold, foot, lines.
func _sv_log(bot: Node, tag: String) -> void:
	var sv := _sv(bot)
	if sv == null:
		bot.log_line("VERIFY store %s: no store window shown (barter open %s)" % [tag, bot.main.barter_panel.is_open()])
		return
	bot.log_line("VERIFY store %s: title \"%s\" tabs %s gold %s | goods %s | mine %s | foot \"%s\" | lines %s" % [tag, sv.call("title_shown"), sv.call("tabs_shown"),
		sv.call("gold_shown"), _sv_words(bot, "goods"), _sv_words(bot, "mine"), sv.call("foot_shown"), sv.call("lines_shown")])


## A press on the store window's square [param kind]:[param key] as a player's click (moved over it, pressed, let go, at its
## centre, pushed into the viewport); if nothing changed at all, the window's own press, said so. Returns what followed.
func _sv_press(bot: Node, kind: String, key: Variant) -> String:
	var sv := _sv(bot)
	if sv == null:
		return "no store window"
	var square: Variant = sv.call("square_for", kind, key)
	var gold0 := int(bot.main.gold)
	var before := "%s|%d|%s" % [sv.call("foot_shown"), gold0, str(bot.me().slots)]
	var how := "a click on the square"
	var found: bool = square is Control
	if found:
		var at: Vector2 = (square as Control).get_global_rect().get_center()
		var move := InputEventMouseMotion.new()
		move.position = at
		move.global_position = at
		bot.get_viewport().push_input(move, true)
		await bot.frames(2)
		for pressed: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.position = at
			click.global_position = at
			bot.get_viewport().push_input(click, true)
			await bot.frames(1)
	await bot.seconds(1.5)
	var now := _sv(bot)
	var after := "%s|%d|%s" % [now.call("foot_shown") if now != null else "(closed)", int(bot.main.gold), str(bot.me().slots)]
	if after == before and now != null:
		how = "the click changed nothing (square %s), so the window's own press" % ("found" if found else "NOT found")
		now.emit_signal("square_pressed", kind, key)
		await bot.seconds(1.5)
	now = _sv(bot)
	return "%s; foot \"%s\"; gold %d -> %d" % [how, now.call("foot_shown") if now != null else "(window closed)", gold0, int(bot.main.gold)]


## A tab of the store window pressed (the window's own press: tabs are few and plain), what it shows after.
func _sv_tab(bot: Node, id: String) -> void:
	var sv := _sv(bot)
	if sv == null:
		bot.log_line("VERIFY store tab %s: no store window" % id)
		return
	sv.emit_signal("tab_pressed", id)
	await bot.seconds(1.5)


func _slot_exact(bot: Node, item: String) -> int:
	for i in bot.me().slots.size():
		if str(bot.me().slots[i]) == item:
			return i
	return -1


## The nearest burning cell to [param from] within [param reach], else (-1, -1).
func _fire_near(from: Vector2i, reach: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var c := from + Vector2i(dx, dy)
			if World.is_fire(c) and (best.x < 0 or World.distance(c, from) < World.distance(best, from)):
				best = c
	return best


## A walkable cell 1 or 2 from [param fire] that I can reach.
func _beside(bot: Node, fire: Vector2i) -> Vector2i:
	for r in [1, 2]:
		for d: Vector2i in [Vector2i(0, r), Vector2i(r, 0), Vector2i(0, -r), Vector2i(-r, 0), Vector2i(r, r), Vector2i(-r, r), Vector2i(r, -r), Vector2i(-r, -r)]:
			if World.is_walkable(fire + d) and not World.walk_path(bot.cell(), fire + d, bot.me()).is_empty():
				return fire + d
	return fire


## 6a: a perch cooked as a new player would find it: right-clicked where I stand (away from a fire: what am I told?), then
## at the fire the told line or the square's points to, right-clicked again; the roast in the pack, the words told.
func _l1_cook(bot: Node) -> void:
	var t: int = bot.now_msec()
	var raw := _slot_exact(bot, "fish")
	if raw < 0:
		_l1_step(bot, 6, "cook at the square's fire (6a)", "NOT SEEN (no perch)", "pack %s" % [bot.me().slots])
		return
	var use: Callable = bot.main.pack_panel.get("use")
	var fire_here := _fire_near(bot.cell(), 2)
	use.call(raw)
	await bot.seconds(2.0)
	var told_away: Array = _l1_told(bot, t)
	bot.log_line("VERIFY loop1 cook away from a fire: right-click on the perch at %s (a fire within 2: %s): told %s" % [bot.cell(), fire_here, told_away])
	_guess(bot, "walked to the nearest fire to the square (208,205) (the told line named %s)" % [told_away.filter(func(x: String) -> bool: return "fire" in x.to_lower())])
	var fire := _fire_near(Vector2i(208, 205), 25)
	if fire.x < 0:
		_l1_step(bot, 6, "cook at the square's fire (6a)", "NOT SEEN (no fire within 25 of the square)", "told %s" % [told_away])
		return
	await bot.walk_to(_beside(bot, fire), 0, 120.0)
	await bot.seconds(1.0)
	var t2: int = bot.now_msec()
	raw = _slot_exact(bot, "fish")
	var roast0 := _l1_count(bot, "cooked")
	use.call(raw)
	var cooked: bool = await bot.until(func() -> bool: return _l1_count(bot, "cooked") > roast0, 30.0)
	var took: float = (bot.now_msec() - t2) / 1000.0
	await bot.seconds(1.0)
	await _snap(bot, "loop1_6a_cooked")
	_l1_step(bot, 6, "cook at the square's fire (6a)", "SEEN" if cooked else "NOT SEEN", "fire at %s, I stood at %s; right-click on the perch: cooked %s in %.1f s; pack %s; told %s; her lines %s" % [fire, bot.cell(), cooked, took,
		Array(bot.me().slots).filter(func(x: String) -> bool: return not x.is_empty()), _l1_told(bot, t2), _l1_her_lines(bot, bot.companion(), t2)])


func _l1_count(bot: Node, word: String) -> int:
	var n := 0
	for i in bot.me().slots.size():
		if word in str(bot.me().slots[i]):
			n += maxi(World.slot_count(bot.me(), i), 1)
	return n


## Rolf's store blind on v0.1.212 (the coordinator's (2)): what the window offers a new player, a buy, the pelt sale,
## Donate and the Locker tab. One line each, with what a new player can't do or can't tell; the window's look faults
## already listed (black boxes, clipped chips, goods with no picture, no close X) are not findings.
func _store212(bot: Node) -> void:
	await bot.admin("hour 10")
	var t0: int = bot.now_msec()
	var rolf := await _open_rolf(bot)
	if rolf == null or _sv(bot) == null:
		bot.log_line("VERIFY store212 verdict: Rolf %s, store window %s" % ["found" if rolf != null else "NOT found", "shown" if _sv(bot) != null else "NOT shown"])
		return
	_sv_log(bot, "first look, a newcomer with 0 gold")
	await _snap(bot, "store_0_first")
	var results: Array = []
	# Buy: the free rod first (what a newcomer can take), then a paid ware once there is gold.
	var rod := _sv_find(bot, "goods", ["rod"])
	results.append("buy free rod: %s" % (await _sv_press(bot, str(rod["kind"]), rod["key"]) if not rod.is_empty() else "no rod square"))
	# A stack of three perch sold with one click (the coordinator 11-12: the foot line as drawn, ui-soldmany's before).
	bot.log_line("VERIFY store212 console: %s" % await bot.admin("give Tourbot fish 3"))
	await bot.seconds(1.5)
	var perch := _slot_exact(bot, "fish")
	var perch_n: int = World.slot_count(bot.me(), perch) if perch >= 0 else 0
	var perch_sq := ""
	for x: Dictionary in _sv_specs(bot, "mine"):
		if str(x.get("item", "")) == "fish":
			perch_sq = "%s %s g" % [x.get("words"), x.get("price")]
	var gold_s := int(bot.main.gold)
	var sold3: String = await _sv_press(bot, "mine", perch) if perch >= 0 else "no perch"
	var left: int = World.slot_count(bot.me(), _slot_exact(bot, "fish")) if _slot_exact(bot, "fish") >= 0 else 0
	bot.log_line("VERIFY store212 a stack of %d perch (square \"%s\") sold with one click (joined): foot \"%s\"; gold %d -> %d; perch left %d; %s" % [perch_n, perch_sq, _sv(bot).call("foot_shown") if _sv(bot) != null else "-", gold_s, int(bot.main.gold), left, sold3])
	results.append("a stack of %d perch sold: foot \"%s\", gold +%d, left %d" % [perch_n, _sv(bot).call("foot_shown") if _sv(bot) != null else "-", int(bot.main.gold) - gold_s, left])
	var cheap: Dictionary = {}
	for x: Dictionary in _sv_specs(bot, "goods"):
		if int(x.get("price", 0)) > 0 and (cheap.is_empty() or int(x["price"]) < int(cheap["price"])):
			cheap = x
	results.append("a paid ware at 0 gold (%s): %s" % [cheap.get("words", "none"), await _sv_press(bot, str(cheap["kind"]), cheap["key"]) if not cheap.is_empty() else "none"])
	await _close_panels(bot)
	# The pelt sale: two pelts from the console (stand-in for a hunt), one sold, one kept for the locker.
	bot.log_line("VERIFY store212: two pelts given by the console (a stand-in for a hunt)")
	await bot.admin("give Tourbot hill_cat_pelt")
	await bot.admin("give Tourbot hill_cat_pelt")
	await bot.seconds(1.0)
	rolf = await _open_rolf(bot)
	_sv_log(bot, "with two pelts")
	var pelt := _sv_find(bot, "mine", ["pelt"])
	results.append("pelt square %s; sold: %s" % [_sv_words(bot, "mine").filter(func(w: String) -> bool: return "pelt" in w.to_lower()),
		await _sv_press(bot, "mine", pelt["key"]) if not pelt.is_empty() else "no pelt square"])
	_sv_log(bot, "after the pelt sale")
	if not cheap.is_empty() and int(bot.main.gold) >= int(cheap["price"]):
		results.append("a paid ware with %d gold (%s): %s" % [int(bot.main.gold), cheap.get("words"), await _sv_press(bot, str(cheap["kind"]), cheap["key"])])
	# Donate: the tab, what lights, a press on a lit square.
	await _sv_tab(bot, "donate")
	_sv_log(bot, "Donate tab")
	await _snap(bot, "store_1_donate")
	var lit: Array = _sv_specs(bot, "mine").filter(func(x: Dictionary) -> bool: return x.get("lit") == true)
	results.append("Donate: lit %s; %s" % [lit.map(func(x: Dictionary) -> String: return str(x.get("words"))),
		await _sv_press(bot, "mine", lit[0]["key"]) if not lit.is_empty() else "nothing lit to give"])
	await _sv_tab(bot, "store")
	# The Locker tab: the locker beside the pack, the pelt in by a double-click, out again.
	await _sv_tab(bot, "locker")
	var locker_open: bool = await bot.until(func() -> bool: return World.get_entities().any(func(e: GridEntity) -> bool: return e is Locker and e.get("viewer") != null and str(e.get("viewer")) != "" and int(e.get("opened")) > 0), 5.0)
	bot.log_line("VERIFY store212 after the Locker tab: store window %s, pack shown %s, Lockers %s" % ["shown" if _sv(bot) != null else "gone", bot.main.pack_panel.visible,
		World.get_entities().filter(func(e: GridEntity) -> bool: return e is Locker).map(func(e: GridEntity) -> String: return "%s at %s opened %d viewer %s" % [e.name, e.tile, int(e.get("opened")), e.get("viewer")])])
	var p2 := _slot_of(bot, "pelt")
	var dep := "-"
	if locker_open and p2 >= 0:
		bot.main.pack_double_click(true, p2)
		await bot.seconds(1.5)
		dep = "pelt in: pack slot now %d" % _slot_of(bot, "pelt")
	await _snap(bot, "store_2_locker")
	results.append("Locker tab: locker beside the pack %s; %s" % [locker_open, dep])
	await _close_panels(bot)
	for r: String in results:
		bot.log_line("VERIFY store212 %s" % r)
	bot.log_line("VERIFY store212 verdict: %d steps; Rolf said %s; told %s; %.0f s" % [results.size(),
		bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t0 and str(l["speaker"]) == "Rolf").map(func(l: Dictionary) -> String: return str(l["text"])),
		_l1_told(bot, t0), (bot.now_msec() - t0) / 1000.0])


## The temple on v0.1.212 (the coordinator's (5)): what stands inside (pews, altar, offering table, candles) as the world
## has it, the three kit chests gone from the square, Aldous's rows and anything he gives back "from the old chests".
func _temple212(bot: Node) -> void:
	await bot.admin("hour 11")
	var t0: int = bot.now_msec()
	var near: Array = World.get_entities().filter(func(e: GridEntity) -> bool: return World.distance(e.tile, Vector2i(195, 201)) <= 9 and not e is Player and not e is Monster)
	bot.log_line("VERIFY temple212 things within 9 of (195,201): %s" % [near.map(func(e: GridEntity) -> String: return "%s %s art %s at %s" % [e.get_class() if e.get_script() == null else e.get_script().get_global_name(), e.name, e.get("art"), e.tile])])
	var drawn: Array = World.get_entities().filter(func(e: GridEntity) -> bool: return e is Chest and World.distance(e.tile, Vector2i(208, 205)) <= 30)
	bot.log_line("VERIFY temple212 chests within 30 of the square: %s" % [drawn.map(func(e: GridEntity) -> String: return "%s at %s art %s" % [e.name, e.tile, e.get("art")])])
	var aldous: GridEntity = null
	await bot.walk_to(TEMPLE_STAIR, 4, 120.0)
	await bot.until(func() -> bool: return _find_person(bot, "Aldous") != null, 20.0)
	aldous = _find_person(bot, "Aldous")
	bot.log_line("VERIFY temple212 at %s: Aldous %s" % [bot.cell(), "at %s" % aldous.tile if aldous != null else "NOT seen"])
	if aldous != null:
		await bot.walk_to(aldous.tile, 1, 40.0)
		await bot.click(aldous.tile)
		await bot.seconds(2.0)
		await _snap(bot, "temple_aldous")
		bot.log_line("VERIFY temple212 Aldous's window: open %s; rows %s; on screen %s" % [bot.main.barter_panel.is_open(),
			bot.main.barter_panel.call("asks_shown") if bot.main.barter_panel.has_method("asks_shown") else "-", _l1_screen(bot, ["old chest", "remains", "give", "altar"])])
		await _close_panels(bot)
	bot.log_line("VERIFY temple212 verdict: told %s; heard Aldous %s" % [_l1_told(bot, t0),
		bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t0 and str(l["speaker"]) == "Aldous").map(func(l: Dictionary) -> String: return str(l["text"]))])



# --- carry (the coordinator, 11-12 07:00): the old kit chests' things to the temple, on a world made here ---------------------

const KIT_CHESTS: Array[Vector2i] = [Vector2i(205, 208), Vector2i(206, 208), Vector2i(206, 207)]


func _chest_line(chest: GridEntity) -> String:
	var out: Array = []
	for i in chest.slots.size():
		if not str(chest.slots[i]).is_empty():
			out.append("%d:%s x%d" % [i, chest.slots[i], World.slot_count(chest, i)])
	return "%s at %s [%s]" % [chest.name, chest.tile, ", ".join(out)]


func _pack_line(bot: Node) -> String:
	var out: Array = []
	for i in bot.me().slots.size():
		if not str(bot.me().slots[i]).is_empty():
			out.append("%d:%s x%d" % [i, bot.me().slots[i], World.slot_count(bot.me(), i)])
	return ", ".join(out)


## Into a pack slot if it is in a hand (a double-click on a hand slot equips, not deposits).
func _to_pack(bot: Node, slot: int) -> int:
	if slot in [Items.RIGHT_HAND, Items.LEFT_HAND, Items.ARMOUR]:
		var free := World.free_pack_slot(bot.me())
		if free >= 0:
			bot.main.pack_panel.drop(bot.me(), slot, bot.me(), free)
			await bot.seconds(1.0)
			return free
	return slot


func _carry1(bot: Node) -> void:
	if bot.index != 1:
		bot.log_line("VERIFY carry1 bot %d (%s): here, carrying %s; puts nothing in" % [bot.index, bot.label(bot.me()), _pack_line(bot)])
		await bot.seconds(150.0)
		return
	await bot.admin("hour 10")
	for line: String in ["give Tourbot fish 5", "give Tourbot encolpion_amulet", "give Tourbot sword"]:
		bot.log_line("VERIFY carry1 console: %s -> %s" % [line, await bot.admin(line)])
	await bot.seconds(1.5)
	bot.log_line("VERIFY carry1 my pack: %s" % _pack_line(bot))
	var kit: Array = World.get_entities().filter(func(e: GridEntity) -> bool: return e is Chest and e.tile in KIT_CHESTS)
	bot.log_line("VERIFY carry1 kit chests: %s" % [kit.map(func(c: GridEntity) -> String: return _chest_line(c))])
	if kit.is_empty():
		bot.log_line("VERIFY carry1 verdict: no kit chest at %s" % [KIT_CHESTS])
		return
	var chest: GridEntity = kit[0]
	await bot.walk_to(_near_cell(bot, chest.tile), 0, 90.0)
	await bot.seconds(1.0)
	await bot.click(chest.tile)
	var opened: bool = await bot.until(func() -> bool: return bot.main.pack_panel.other == chest, 10.0)
	bot.log_line("VERIFY carry1 the kit chest %s opened by a click: %s" % [chest.tile, opened])
	if not opened:
		bot.log_line("VERIFY carry1 verdict: the kit chest never opened")
		return
	# One kit piece taken out (so a player has carried it), then put back with the rest.
	var kit_piece := ""
	for i in chest.slots.size():
		if not str(chest.slots[i]).is_empty():
			kit_piece = str(chest.slots[i])
			bot.main.pack_double_click(false, i)
			await bot.seconds(1.5)
			break
	bot.log_line("VERIFY carry1 took out %s: pack %s" % [kit_piece, _pack_line(bot)])
	for item: String in ["fish", "encolpion_amulet", "sword", kit_piece]:
		if item.is_empty():
			continue
		var at := _slot_exact(bot, item)
		if at < 0:
			bot.log_line("VERIFY carry1 %s not on me" % item)
			continue
		at = await _to_pack(bot, at)
		bot.main.pack_double_click(true, at)
		await bot.seconds(1.5)
		bot.log_line("VERIFY carry1 put in %s (from slot %d): chest %s; pack %s" % [item, at, _chest_line(chest), _pack_line(bot)])
	await bot.key(KEY_ESCAPE)
	await bot.seconds(1.0)
	bot.log_line("VERIFY carry1 verdict: chest %s | my pack %s | the save is this run's own (stopped at the tour's end)" % [_chest_line(chest), _pack_line(bot)])
	await bot.seconds(20.0)


func _carry2(bot: Node) -> void:
	var t0: int = bot.now_msec()
	bot.log_line("VERIFY carry2 bot %d (%s) joined the carried world: pack %s; server lines %s" % [bot.index, bot.label(bot.me()), _pack_line(bot), bot.server_lines("removed in").slice(-3)])
	if bot.index != 1:
		await bot.seconds(90.0)  # After Tourbot's takes, alone at the counter.
	else:
		await bot.admin("hour 10")
	var kit: Array = World.get_entities().filter(func(e: GridEntity) -> bool: return e is Chest and e.tile in KIT_CHESTS)
	bot.log_line("VERIFY carry2 kit chests left at their cells: %s" % [kit.map(func(c: GridEntity) -> String: return _chest_line(c))])
	await bot.walk_to(TEMPLE_STAIR, 4, 120.0)
	await bot.until(func() -> bool: return _find_person(bot, "Aldous") != null, 20.0)
	var aldous := _find_person(bot, "Aldous")
	if aldous == null:
		bot.log_line("VERIFY carry2 verdict (bot %d): Aldous not seen near the temple" % bot.index)
		return
	var bp: BarterPanel = bot.main.barter_panel
	var takes: Array = []
	for round in 3:
		await bot.walk_to(aldous.tile, 1, 40.0)
		if not bp.is_open():
			await bot.click(aldous.tile)
			await bot.until(func() -> bool: return bp.is_open(), 6.0)
		await bot.seconds(1.5)
		var counter: Dictionary = bp.get("counter") if bp.get("counter") is Dictionary else {}
		var waiting: Array = counter.get("waiting", []) if counter.get("waiting") is Array else []
		await _snap(bot, "carry2_bot%d_round%d" % [bot.index, round])
		bot.log_line("VERIFY carry2 bot %d round %d: window open %s, title \"%s\"; waiting rows %s; boxes %s; foot \"%s\"; asks %s" % [bot.index, round, bp.is_open(), bp.title_shown(),
			waiting.map(func(w: Variant) -> String: return "%s uid %s \"%s\" (%s)" % [w.get("id"), w.get("uid"), w.get("words"), w.get("effect")] if w is Dictionary else str(w)),
			bp.boxes_shown(), bp.foot_shown(), bp.call("asks_shown") if bp.has_method("asks_shown") else "-"])
		if waiting.is_empty():
			break
		for w: Variant in waiting:
			if not w is Dictionary:
				continue
			var t: int = bot.now_msec()
			var before := _pack_line(bot)
			bp.click_box("ready", int(w.get("uid", 0)))
			await bot.seconds(2.0)
			takes.append("%s (uid %s, row \"%s\"): pack before [%s] after [%s]; told %s; Aldous said %s" % [w.get("id"), w.get("uid"), w.get("words"), before, _pack_line(bot), _l1_told(bot, t),
				bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t and str(l["speaker"]) == "Aldous").map(func(l: Dictionary) -> String: return str(l["text"]))])
			bot.log_line("VERIFY carry2 bot %d take: %s" % [bot.index, takes.back()])
		# The second try: the same uids pressed again after the window is shut and opened anew.
		await _close_panels(bot)
		await bot.seconds(1.0)
		if round == 0 and not takes.is_empty():
			await bot.click(aldous.tile)
			await bot.until(func() -> bool: return bp.is_open(), 6.0)
			await bot.seconds(1.5)
			var again: Array = (bp.get("counter") as Dictionary).get("waiting", []) if bp.get("counter") is Dictionary else []
			var before2 := _pack_line(bot)
			for w: Variant in waiting:
				if w is Dictionary:
					bp.click_box("ready", int(w.get("uid", 0)))
					await bot.seconds(1.0)
			bot.log_line("VERIFY carry2 bot %d second take of the same rows: waiting now %s; pack before [%s] after [%s]; told %s" % [bot.index, again.size(), before2, _pack_line(bot), _l1_told(bot, bot.now_msec() - 4000)])
			await _close_panels(bot)
	bot.log_line("VERIFY carry2 verdict bot %d: %d taken; my pack %s; told %s" % [bot.index, takes.size(), _pack_line(bot), _l1_told(bot, t0)])


## physics' frame-log rows (companions 11-12, one format for the three trees), every process frame while _fol_on:
## "D <frame> <msec> <delta> <who> <x> <y> <yaw> <stepping> <clip> <tile_x> <tile_y> <server_x> <server_y> <cam_x> <cam_y> <tick>";
## headless, so the drawn place is each body's own position, the clip "-" and the camera nan.
func _fol_draw(bot: Node, pet: GridEntity, path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		bot.log_line("VERIFY follow draw log: cannot open %s" % path)
		return
	var last: int = Time.get_ticks_usec()
	while _fol_on:
		await bot.frames(1)
		var now: int = Time.get_ticks_usec()
		var delta: float = (now - last) / 1000000.0
		last = now
		for pair: Array in [["P", bot.me()], ["C", pet]]:
			var e: GridEntity = pair[1]
			if e == null or not is_instance_valid(e):
				continue
			var at: Vector2 = Iso.local_to_grid(e.position)
			var facing: Variant = e.call("shown_facing") if e.has_method("shown_facing") else null
			var server := Vector2(e.tile)
			var view: Variant = e.get("free_view")
			if view is Object and "server" in view and "base" in view:
				server = ((view as Object).get("server") as Dictionary).get("pos", Vector2.INF)
			elif e.get("free_pos") is Vector2 and World.free_body(e):
				server = e.get("free_pos")
			file.store_line("D %d %d %.5f %s %.4f %.4f %.4f %d %s %d %d %.4f %.4f %.4f %.4f %d" % [Engine.get_process_frames(), Time.get_ticks_msec(), delta, pair[0],
				at.x, at.y, -(facing as Vector2).angle() if facing is Vector2 else NAN, 1 if e.get("stepping") == true else 0, "-", e.tile.x, e.tile.y, server.x, server.y, NAN, NAN, World.tick])
	file.close()



# --- qcard (the coordinator, 11-12 08:00): where the quest card shows, place by place ---------------------------------------

var _qc: Array = []


func _qc_card(bot: Node) -> Control:
	var qp: Variant = bot.main.get("quest_panel")
	return qp as Control if qp is Control else null


## The card as it stands here: one line, kept for the verdict.
func _qc_place(bot: Node, place: String) -> void:
	await bot.seconds(2.0)
	var card := _qc_card(bot)
	var quest: Variant = bot.me().get("quest") if bot.me() != null else null
	var zones: Variant = (quest as Dictionary).get("zones", []) if quest is Dictionary else []
	var shown: bool = card != null and card.is_visible_in_tree()
	var line := "%s: zone %s at %s; quest %s (its zones %s); card %s%s" % [place, bot.zone(), bot.cell(),
		str((quest as Dictionary).get("title", (quest as Dictionary).get("id", "?"))) if quest is Dictionary and not (quest as Dictionary).is_empty() else "NONE", zones,
		"SHOWN" if shown else "hidden", (" at %s, words %s" % [card.get_global_rect(), bot.texts(card).slice(0, 4)]) if shown else ""]
	bot.log_line("VERIFY qcard %s" % line)
	if card != null:
		var over: Array = []
		var mine: Rect2 = card.get_global_rect().grow(12.0)
		if bot.main.has_method("_quest_windows"):
			for w: Variant in bot.main.call("_quest_windows"):
				if w is Control and is_instance_valid(w) and (w as Control).is_visible_in_tree() and (w as Control).get_global_rect().intersects(mine):
					over.append("%s %s" % [(w as Control).name, (w as Control).get_global_rect()])
		bot.log_line("VERIFY qcard %s, the card itself: visible %s, in tree %s, its quest %s, in_place %s, _clear %s, zone_of \"%s\", rect %s, screen %s, windows over it %s" % [place,
			card.visible, card.is_visible_in_tree(), "set" if not (card.get("quest") as Dictionary).is_empty() else "EMPTY", card.call("in_place") if card.has_method("in_place") else "-", card.get("_clear"),
			bot.main.call("_quest_zone") if bot.main.has_method("_quest_zone") else "-", card.get_global_rect(), card.get_viewport_rect().size, over])
	_qc.append(line)
	if shown:
		await _qc_window(bot, place)


## The pack opened (I) where the card shows: whether the two meet, whether the card stands aside; then shut, and back?
func _qc_window(bot: Node, place: String) -> void:
	var card := _qc_card(bot)
	var pp: Control = bot.main.pack_panel
	var before: Rect2 = card.get_global_rect()
	await bot.key(Keys.code("pack") as Key)
	await bot.seconds(1.0)
	var pack_rect: Rect2 = pp.get_global_rect() if pp.is_visible_in_tree() else Rect2()
	var meets := pack_rect.intersects(before.grow(12.0))
	var shown_open: bool = card.is_visible_in_tree()
	var rect_open: Rect2 = card.get_global_rect()
	await _snap(bot, "qcard_%s_pack" % place.replace(" ", "_").replace("'", ""))
	await bot.key(Keys.code("pack") as Key)
	await bot.seconds(1.5)
	var line := "%s, pack opened: pack shown %s at %s; it meets the card's place %s; card while open %s%s; after shut: card %s" % [place, pp.is_visible_in_tree() or pack_rect.size != Vector2.ZERO, pack_rect, meets,
		"SHOWN at %s" % rect_open if shown_open else "hidden", " (OVER the pack)" if shown_open and rect_open.intersects(pack_rect) else "", "SHOWN" if card.is_visible_in_tree() else "hidden"]
	bot.log_line("VERIFY qcard %s" % line)
	_qc.append(line)


func _qcard(bot: Node) -> void:
	await bot.admin("hour 10")
	# The talk box as drawn (the coordinator 11-12: 133 amended (1)'s crypt lines read off the box itself): every line it adds.
	var talk: Variant = bot.main.get("talk")
	if talk is Node and (talk as Node).has_signal("line_added"):
		(talk as Node).connect("line_added", _qc_talk.bind(bot, talk))
	else:
		bot.log_line("VERIFY qcard talk box: none found on Main (talk %s)" % [talk])
	var b: Object = load("res://tests/tour/tours/barrow.gd").new()
	await _qc_place(bot, "Umbrage's square before the quest")
	await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	var knight: GridEntity = bot.find("AstralKnight")
	if knight == null:
		bot.log_line("VERIFY qcard verdict: STOPPED: in %s at %s, no knight seen" % [bot.zone(), bot.cell()])
		return
	await bot.walk_to(knight.tile, 2, 90.0)
	await b._talk_knight(bot, "qcard", AstralKnight.ASK_TITLE)
	var t_prove: int = bot.now_msec()
	var took: bool = bot.press("Prove")
	await bot.seconds(3.0)
	_qc_due(bot, "taking the knight's quest", t_prove)
	bot.press("close")
	await _close_panels(bot)
	var quest: Variant = bot.me().get("quest") if bot.me() != null else null
	bot.log_line("VERIFY qcard quest taken %s: %s" % [took, quest])
	if not quest is Dictionary or (quest as Dictionary).is_empty():
		bot.log_line("VERIFY qcard verdict: STOPPED: no quest after Prove (in %s at %s, hp %s)" % [bot.zone(), bot.cell(), bot.me().get("hp") if bot.me() != null else "-"])
		return
	await _qc_place(bot, "the Barrow (first floor)")
	bot.log_line("VERIFY qcard: the halls below by the console (zone move, a stand-in for the hidden way): %s" % await bot.admin("zone move Tourbot barrow_deep"))
	await bot.until(func() -> bool: return bot.zone() == "barrow_deep", 20.0)
	await bot.settled()
	await _qc_place(bot, "the halls below (barrow_deep)")
	bot.log_line("VERIFY qcard: back to the Barrow by the console: %s" % await bot.admin("zone move Tourbot barrow"))
	await bot.until(func() -> bool: return bot.zone() == "barrow", 20.0)
	await bot.settled()
	var t_up: int = bot.now_msec()
	await bot.walk_to(CRYPT_OUT, 0, 120.0)
	var up: bool = await bot.until(func() -> bool: return bot.zone() == "wilds", 30.0)
	await bot.settled()
	_qc_due(bot, "the crypt's stair up with the quest (out: %s, in %s at %s)" % [up, bot.zone(), bot.cell()], t_up)
	await bot.walk_to(Vector2i(208, 205), 1, 120.0)
	await _qc_place(bot, "Umbrage's square with the quest")
	bot.log_line("VERIFY qcard: the bear's cave by the console (zone move, a stand-in for the walk through the hills): %s" % await bot.admin("zone move Tourbot bear_cave"))
	await bot.until(func() -> bool: return bot.zone() == "bear_cave", 20.0)
	await bot.settled()
	await _qc_place(bot, "the bear's cave")
	bot.log_line("VERIFY qcard verdict: %s" % " | ".join(_qc))


var _qc_lines: Array = []


## A line the talk box just drew: its words as shown (the tag and speaker included), where I was.
func _qc_talk(speaker: String, _is_chat: bool, party: bool, bot: Node, talk: Node) -> void:
	var list: Variant = talk.get("_list")
	var shown := ""
	if list is Node and (list as Node).get_child_count() > 0:
		var last: Node = (list as Node).get_child((list as Node).get_child_count() - 1)
		shown = (last as RichTextLabel).get_parsed_text() if last is RichTextLabel else str(last)
	_qc_lines.append([bot.now_msec(), shown])
	bot.log_line("VERIFY qcard talk box drew: \"%s\" (speaker %s, party %s; box shown %s; in %s at %s)" % [shown, speaker, party, (talk as CanvasItem).visible if talk is CanvasItem else "-", bot.zone(), bot.cell()])


## The talk box's lines since [param since] where one was due ([param what]), or "no line shown".
func _qc_due(bot: Node, what: String, since: int) -> void:
	var got: Array = _qc_lines.filter(func(x: Array) -> bool: return int(x[0]) >= since).map(func(x: Array) -> String: return str(x[1]))
	var line := "talk box at %s: %s" % [what, got if not got.is_empty() else "no line shown"]
	bot.log_line("VERIFY qcard %s" % line)
	_qc.append(line)


# --- pondask (companions 11-12, 803 amended (11) before it lands): "Let's go fishing." from town, no rod, 0 gold ---------------

## A fresh player in Umbrage's square, 0 gold, no rod, she at heel: 30 s quiet (her lines and the mind's trigger), then
## "Let's go fishing." 21 cells from the pond; her cell and mine every 4 s for 60 s, following her as a player would
## (a step toward her when she is 4+ off); her words and the guide's; how near the pond she got.
func _pondask(bot: Node) -> void:
	await bot.admin("hour 10")
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	if pet == null:
		bot.log_line("VERIFY pondask verdict: no companion")
		return
	var t0: int = bot.now_msec()
	await bot.seconds(30.0)
	bot.log_line("VERIFY pondask quiet 30 s at %s: she said %s" % [bot.cell(), _l1_her_lines(bot, pet, t0)])
	var asked: int = bot.now_msec()
	var start: Vector2i = bot.cell()
	var bank := Vector2i(220, 223)
	bot.main._send_chat("Let's go fishing.")
	# Phase 1 (companions 695): no click or key of mine; her guide_route steers my client as a click route would.
	var rows: Array = []
	var guided_ever := false
	var stood_while_she_moved := 0
	var worst_stood := 0
	var near := mini(World.distance(pet.tile, bank), World.distance(pet.tile, L1_WATER))
	var my_last: Vector2i = bot.cell()
	var her_last: Vector2i = pet.tile
	for i in 60:
		await bot.seconds(1.0)
		if not is_instance_valid(pet):
			break
		var free: Dictionary = bot.main.get("_free") if bot.main.get("_free") is Dictionary else {}
		var guided: bool = bool(free.get("guided", false))
		var plen: int = (free.get("path", []) as Array).size() if free.get("path") is Array else -1
		guided_ever = guided_ever or guided
		var me: Vector2i = bot.cell()
		if pet.tile != her_last and me == my_last:
			stood_while_she_moved += 1
		elif me != my_last:
			stood_while_she_moved = 0
		worst_stood = maxi(worst_stood, stood_while_she_moved)
		near = mini(near, mini(World.distance(pet.tile, bank), World.distance(pet.tile, L1_WATER)))
		rows.append("%ds me %s her %s (bank %d) guided %s path %d" % [i + 1, me, pet.tile, World.distance(pet.tile, bank), guided, plen])
		my_last = me
		her_last = pet.tile
	var said: Array = _l1_her_lines(bot, pet, asked)
	var fault: bool = not guided_ever or worst_stood > 8
	bot.log_line("VERIFY pondask phase 1 (no clicks or keys, 60 s, joined): guide_route arrived %s; longest I stood while she moved %d s; %s; she came within %d of the pool; rows %s" % [
		guided_ever, worst_stood, "JOINED-SIDE FAULT" if fault else "my client walked her route", near, rows])
	var clicks := 0
	if fault and is_instance_valid(pet):
		# Phase 2, only on a fault: after her by clicks, as a player follows a guide by hand.
		for i in 10:
			await bot.seconds(4.0)
			if not is_instance_valid(pet):
				break
			near = mini(near, mini(World.distance(pet.tile, bank), World.distance(pet.tile, L1_WATER)))
			if World.distance(pet.tile, bot.cell()) >= 4:
				await bot.click(pet.tile)
				clicks += 1
		bot.log_line("VERIFY pondask phase 2 (after her by %d clicks): she came within %d of the pool; me at %s, her at %s" % [clicks, near, bot.cell(), pet.tile])
	var led: bool = near <= 6
	bot.log_line("VERIFY pondask verdict: %s%s | from %s (%d to the bank): she said %s; told %s; mind %s" % [
		"LED to the pond" if led else "NOT led", " (joined-side fault: phase 2 by clicks)" if fault else " (her route walked me there)" if led else "",
		start, World.distance(start, bank), said, _l1_told(bot, asked), bot.server_lines("quiet moment").slice(-3)])



# --- windows212 (the coordinator for ui, 11-12): window checks on a joined client ------------------------------------------

const NAMED_CHESTS := {"Offering stone": Vector2i(38, 30), "Runner's pack": Vector2i(7, 43), "Robbers' chest": Vector2i(14, 43)}
const PEDLAR_NAMES := ["Jory", "Bess", "Wat", "Nell"]
var _win: Array = []


func _win_line(bot: Node, line: String) -> void:
	bot.log_line("VERIFY windows212 joined: %s" % line)
	_win.append(line)


## Esc as a player presses it: the key pushed into the viewport (bot.key goes to Main's handler and skips a typing box).
func _esc(bot: Node) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		bot.get_viewport().push_input(event)
		await bot.frames(1)
	await bot.seconds(0.8)


## A close X in [param root]: a button whose words or tip say close ("×", "✕", "X", "Close"); "" for none.
func _close_x(bot: Node, root: Node) -> String:
	for b: Dictionary in bot.buttons(root):
		var words := str(b["text"]).strip_edges()
		var node: Variant = bot.get_node_or_null(NodePath(str(b["path"]))) if str(b["path"]).begins_with("/") else null
		var tip := str((node as Control).tooltip_text) if node is Control else ""
		if words in ["×", "✕", "x", "X", "Close", "close"] or "close" in tip.to_lower():
			return words if not words.is_empty() else tip
	return ""


## [param open] (a Callable that opens the window and returns whether it is open) twice: closed by Esc, then by its X.
func _esc_and_x(bot: Node, what: String, open: Callable, is_open: Callable, root_of: Callable) -> void:
	var esc := "-"
	if await open.call():
		await _esc(bot)
		esc = "closed" if not is_open.call() else "STILL OPEN"
	else:
		esc = "never opened"
	var x := "-"
	if await open.call():
		var root: Variant = root_of.call()
		var words := _close_x(bot, root as Node) if root is Node else ""
		if words.is_empty():
			x = "NO close X found"
			await _snap(bot, "windows_%s_noX" % what.replace(" ", "_").replace("'", ""))
		else:
			bot.press(words, root as Node)
			await bot.seconds(0.8)
			x = "X \"%s\" pressed: %s" % [words, "closed" if not is_open.call() else "STILL OPEN"]
		if is_open.call():
			await _close_panels(bot)
	else:
		x = "never opened"
	_win_line(bot, "%s: Esc %s; %s" % [what, esc, x])


func _chest_title(bot: Node) -> String:
	var t: Variant = bot.main.pack_panel.get("_other_title")
	return (t as Label).text if t is Label else "(no title label)"


func _open_chest_at(bot: Node, cell: Vector2i) -> bool:
	var chest: GridEntity = null
	for e: GridEntity in World.get_entities():
		if e is Chest and e.tile == cell:
			chest = e
	if chest == null:
		return false
	if bot.main.pack_panel.get("other") == chest:
		return true
	await bot.walk_to(_near_cell(bot, cell), 0, 90.0)
	await bot.seconds(0.5)
	await bot.click(cell)
	return await bot.until(func() -> bool: return bot.main.pack_panel.get("other") == chest, 10.0)


func _windows212(bot: Node) -> void:
	await bot.admin("hour 10")
	var t0: int = bot.now_msec()
	# (1) The crypt's named chests.
	await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	for name: String in NAMED_CHESTS:
		var cell: Vector2i = NAMED_CHESTS[name]
		var opened: bool = await _open_chest_at(bot, cell)
		var title := _chest_title(bot) if opened else "-"
		if opened and title != name:
			await _snap(bot, "windows_chest_%s" % name.replace(" ", "_").replace("'", ""))
		_win_line(bot, "the crypt's %s at %s opened by a click: %s; title bar \"%s\" (%s)" % [name, cell, "OPEN" if opened else "NOT opened (in %s at %s, hp %s)" % [bot.zone(), bot.cell(), bot.me().get("hp") if bot.me() != null else "-"],
			title, "right" if title == name else "WRONG, want \"%s\"" % name])
		if opened:
			await _esc_and_x(bot, "%s window" % name, func() -> bool: return await _open_chest_at(bot, cell),
				func() -> bool: return bot.main.pack_panel.get("other") != null and bot.main.pack_panel.is_visible_in_tree(), func() -> Node: return bot.main.pack_panel)
		if bot.zone() != "barrow":
			break
	# (2) Aldous's relic row with the remains carried.
	if bot.zone() == "barrow":
		await bot.walk_to(CRYPT_OUT, 0, 120.0)
		await bot.until(func() -> bool: return bot.zone() == "wilds", 30.0)
		await bot.settled()
	_win_line(bot, "console: %s (a stand-in for the knight's remains from the crypt); gold %d" % [await bot.admin("give Tourbot holy_remains"), int(bot.main.gold)])
	await bot.walk_to(TEMPLE_STAIR, 4, 120.0)
	await bot.until(func() -> bool: return _find_person(bot, "Aldous") != null, 20.0)
	var aldous := _find_person(bot, "Aldous")
	var bp: BarterPanel = bot.main.barter_panel
	if aldous != null:
		var open_aldous := func() -> bool:
			if bp.is_open():
				return true
			await bot.walk_to(aldous.tile, 1, 40.0)
			await bot.click(aldous.tile)
			return await bot.until(func() -> bool: return bp.is_open(), 6.0)
		var ok: bool = await open_aldous.call()
		await bot.seconds(1.0)
		var rows: Variant = bp.call("asks_shown") if bp.has_method("asks_shown") else []
		await _snap(bot, "windows_aldous_rows")
		_win_line(bot, "Aldous's window with the remains carried: open %s; title \"%s\"; rows %s; foot \"%s\"" % [ok, bp.title_shown(), rows, bp.foot_shown()])
		var away := _cell_off(bot, aldous.tile, 6)
		await bot.walk_to(away, 0, 30.0)
		await bot.seconds(1.0)
		_win_line(bot, "Aldous's window from %d cells off: open %s; rows %s; foot \"%s\"" % [World.distance(bot.cell(), aldous.tile), bp.is_open(),
			bp.call("asks_shown") if bp.has_method("asks_shown") and bp.is_open() else "-", bp.foot_shown() if bp.is_open() else "-"])
		await _close_panels(bot)
		await _esc_and_x(bot, "Aldous's window", open_aldous, func() -> bool: return bp.is_open(), func() -> Node: return bp)
	else:
		_win_line(bot, "Aldous not seen by the temple")
	# (3) The store window: Rolf's stall, Snagfin's counter, a pedlar.
	await bot.admin("give Tourbot fish 2")
	var keepers: Array = [["Rolf", STALL], ["Snagfin", Vector2i(222, 227)]]
	for e: GridEntity in bot.seen():
		if e is Resident and PEDLAR_NAMES.any(func(n: String) -> bool: return n in bot.label(e)):
			keepers.append([bot.label(e), e.tile])
			break
	if keepers.size() < 3:
		_win_line(bot, "no pedlar (Jory, Bess, Wat, Nell) in sight in town this run")
	for k: Array in keepers:
		var who := str(k[0])
		var open_store := func() -> bool:
			if bp.is_open():
				return true
			await bot.walk_to(k[1], 3, 120.0)
			var person: GridEntity = _find_person(bot, who)
			if person == null:
				for e: GridEntity in bot.seen():
					if bot.label(e) == who:
						person = e
			if person == null:
				return false
			await bot.walk_to(person.tile, 1, 40.0)
			await bot.click(person.tile)
			return await bot.until(func() -> bool: return bp.is_open(), 6.0)
		var opened: bool = await open_store.call()
		await bot.seconds(1.0)
		_sv_log(bot, "%s's window (joined)" % who)
		await _snap(bot, "windows_store_%s" % who)
		var buy := "-"
		var sell := "-"
		if _sv(bot) != null:
			var cheap: Dictionary = {}
			for x: Dictionary in _sv_specs(bot, "goods"):
				if cheap.is_empty() or int(x.get("price", 0)) < int(cheap.get("price", 0)):
					cheap = x
			buy = await _sv_press(bot, str(cheap["kind"]), cheap["key"]) if not cheap.is_empty() else "no goods"
			var raw := _slot_exact(bot, "fish")
			sell = await _sv_press(bot, "mine", raw) if raw >= 0 and _sv(bot) != null else "no perch / window gone"
		_win_line(bot, "%s: opened %s; the store window %s; goods %s; cheapest bought: %s; a perch sold: %s" % [who, opened, "SHOWN" if _sv(bot) != null else "NOT shown (barter open %s, title \"%s\")" % [bp.is_open(), bp.title_shown()],
			_sv_words(bot, "goods"), buy, sell])
		await _close_panels(bot)
		await _esc_and_x(bot, "%s's store window" % who, open_store, func() -> bool: return bp.is_open(), func() -> Node: return bp)
	bot.log_line("VERIFY windows212 verdict (joined): %s; %.0f s" % [" | ".join(_win), (bot.now_msec() - t0) / 1000.0])



# --- rodback (items via the coordinator, 11-12): a rod taken from the pack goes back on the first step off the casting cell ---

func _hands_line(bot: Node) -> String:
	return "right hand %s, left hand %s, rod in slot %d" % [str(bot.me().slots[4]) if not str(bot.me().slots[4]).is_empty() else "empty",
		str(bot.me().slots[5]) if not str(bot.me().slots[5]).is_empty() else "empty", _slot_exact(bot, "fishing_rod")]


func _rodback(bot: Node) -> void:
	await bot.admin("hour 10")
	for line: String in ["give Tourbot fishing_rod", "give Tourbot sword"]:
		bot.log_line("VERIFY rodback console: %s -> %s" % [line, await bot.admin(line)])
	await bot.seconds(1.5)
	# The rod into a pack square; the sword into the right hand (by the pack window's own drop, as a drag does).
	var rod := _slot_exact(bot, "fishing_rod")
	if rod in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		await _to_pack(bot, rod)
	var sword := _slot_exact(bot, "sword")
	if sword >= 0 and sword != Items.RIGHT_HAND:
		bot.main.pack_panel.drop(bot.me(), sword, bot.me(), Items.RIGHT_HAND)
		await bot.seconds(1.0)
	var before := _hands_line(bot)
	var rod_square := _slot_exact(bot, "fishing_rod")
	bot.log_line("VERIFY rodback set up: %s" % before)
	if rod_square < 0 or rod_square in [Items.RIGHT_HAND, Items.LEFT_HAND] or str(bot.me().slots[Items.RIGHT_HAND]) != "sword":
		bot.log_line("VERIFY rodback verdict: NOT SET UP (%s)" % before)
		return
	await bot.walk_to(Vector2i(203, 196), 1, 90.0)
	var t: int = bot.now_msec()
	await bot.click(L1_WATER)
	var cast_at := Vector2i(-1, -1)
	var while_cast := ""
	while bot.now_msec() - t < 60000:
		await bot.seconds(0.5)
		if bot.me().fishing is Dictionary and not str(bot.me().fishing.get("state", "")).is_empty():
			cast_at = bot.cell()
			await bot.seconds(1.0)
			while_cast = _hands_line(bot)
			break
	if cast_at.x < 0:
		bot.log_line("VERIFY rodback verdict: NO CAST in 60 s (at %s; %s; told %s)" % [bot.cell(), _hands_line(bot), _l1_told(bot, t)])
		return
	# One step off the casting cell, away from the water.
	var off := Vector2i(-1, -1)
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 0), Vector2i(0, 1)]:
		var c := cast_at + d
		if World.is_walkable(c) and not World.is_water(c):
			off = c
			break
	var t2: int = bot.now_msec()
	await bot.click(off)
	var first_step := ""
	while bot.now_msec() - t2 < 8000:
		await bot.frames(1)
		if bot.cell() != cast_at:
			first_step = "%s at %.2f s: %s" % [bot.cell(), (bot.now_msec() - t2) / 1000.0, _hands_line(bot)]
			break
	await bot.seconds(1.5)
	var after := _hands_line(bot)
	var ok: bool = str(bot.me().slots[Items.RIGHT_HAND]) == "sword" and _slot_exact(bot, "fishing_rod") == rod_square
	bot.log_line("VERIFY rodback verdict (joined): %s | before: %s | cast at %s, while cast: %s | first step off %s | 1.5 s later: %s; fishing %s; told %s" % [
		"SWORD BACK, ROD IN ITS SQUARE %d" % rod_square if ok else "NOT RESTORED (rod's square was %d)" % rod_square, before, cast_at, while_cast, first_step if not first_step.is_empty() else "never left %s" % cast_at, after,
		bot.me().fishing, _l1_told(bot, t)])



# --- shield213 (the coordinator, 11-12 10:20): a raised shield against marked blows, numbers only (headless, joined) ---------
# Raised as the right button does (Main._raise_off_hand, aimed by _pick_grid at the foe: the server faces the shield there), held,
# re-aimed each 0.3 s; never a blow of mine. Every change of my hp and stamina logged with the nearest foe; the server's own
# "guard:" lines (who, what, the blow, the stamina, the half when short) and any throw/hurl/spin line for me.

func _sh_nearest(bot: Node) -> GridEntity:
	var best: GridEntity = null
	for e: GridEntity in bot.seen():
		if (e is Monster or e is Draugr) and int(e.get("hp")) > 0 and e.get("peaceable") != true:
			if best == null or World.distance(e.tile, bot.cell()) < World.distance(best.tile, bot.cell()):
				best = e
	return best


func _shield213(bot: Node, where: String) -> void:
	await bot.admin("hour 10")
	for line: String in ["give Tourbot shield", "give Tourbot sword"]:
		bot.log_line("VERIFY shield console: %s -> %s" % [line, await bot.admin(line)])
	await bot.seconds(1.5)
	var sh := _slot_exact(bot, "shield")
	if sh >= 0 and sh != Items.LEFT_HAND:
		bot.main.pack_panel.drop(bot.me(), sh, bot.me(), Items.LEFT_HAND)
		await bot.seconds(1.0)
	var sw := _slot_exact(bot, "sword")
	if sw >= 0 and sw != Items.RIGHT_HAND:
		bot.main.pack_panel.drop(bot.me(), sw, bot.me(), Items.RIGHT_HAND)
		await bot.seconds(1.0)
	bot.log_line("VERIFY shield set up: %s; off hand \"%s\"; hp %s stamina %s" % [_hands_line(bot), World.off_hand(bot.me()), bot.me().hp, bot.me().stamina])
	if where == "barrow":
		await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
		await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	else:
		bot.log_line("VERIFY shield console (a stand-in for the walk to the draugr's hall): %s; %s" % [await bot.admin("zone move Tourbot barrow_deep"), ""])
		await bot.until(func() -> bool: return bot.zone() == "barrow_deep", 20.0)
		await bot.settled()
		bot.log_line("VERIFY shield console: %s" % await bot.admin("move Tourbot 49 71 barrow_deep"))
	await bot.settled()
	await bot.seconds(1.0)
	var name0 := str(bot.me().name)
	var t0: int = bot.now_msec()
	var last_hp := int(bot.me().hp)
	var last_st := int(bot.me().stamina)
	var changes: Array = []
	var raised_n := 0
	var limit := 180.0 if where == "barrow" else 120.0
	var lowest := last_hp
	while (bot.now_msec() - t0) / 1000.0 < limit:
		await bot.seconds(0.3)
		if bot.me() == null:
			break
		var foe := _sh_nearest(bot)
		if foe != null and World.distance(foe.tile, bot.cell()) <= 8:
			bot.main.set("_pick_grid", Vector2(foe.tile))
			if bot.main._raise_off_hand(bot.me()):
				raised_n += 1
		elif foe != null and where == "barrow" and World.distance(foe.tile, bot.cell()) <= 30:
			# Toward the nearest robber, shield up only once he is near.
			await bot.walk_to(foe.tile, 4, 2.0)
		var hp := int(bot.me().hp)
		var st := int(bot.me().stamina)
		if hp != last_hp or st < last_st - 1:
			changes.append("%.1fs hp %d->%d stamina %d->%d raised \"%s\" facing %s; nearest %s at %d" % [(bot.now_msec() - t0) / 1000.0, last_hp, hp, last_st, st, bot.me().get("raised"), bot.me().get("facing"),
				bot.label(foe) if foe != null else "-", World.distance(foe.tile, bot.cell()) if foe != null else -1])
		last_hp = hp
		last_st = st
		lowest = mini(lowest, hp)
		if hp <= 5:
			changes.append("%.1fs hp %d: walked off to stay alive" % [(bot.now_msec() - t0) / 1000.0, hp])
			break
	var guards: Array = bot.server_lines("guard:").filter(func(l: String) -> bool: return name0 in l)
	var throws: Array = bot.server_lines(name0).filter(func(l: String) -> bool: return "throw" in l or "hurl" in l or "spin" in l or "thrown" in l)
	bot.log_line("VERIFY shield %s (headless, joined): shield raise sent %d times; hp lowest %d; changes %s" % [where, raised_n, lowest, changes])
	bot.log_line("VERIFY shield %s server guard lines (%d): %s" % [where, guards.size(), guards.slice(-40)])
	bot.log_line("VERIFY shield %s server throw lines (%d): %s" % [where, throws.size(), throws.slice(-12)])



# --- ea118 (the coordinator for enemy-ai, 11-12 10:40; 806 amended (14)): a joined crypt fight on the barrow's generation 118 ---
# The world is this tour's own save (save0) with the barrow's regen set due at 117, so the server lays 118 before I go in.
# Fists, a shield in the left hand. Phase 1, 60 s: shield raised at the nearest, no blow of mine. Phase 2: fists until down.
# Each 0.25 s: robbers within 1.5 of me (at once) and each fresh one's first step within 1.5 (the gaps); Brand's cell and hp.

var _ea_winds: Array = []  # [msec, foe, ticks, foe tile]
var _ea_bot: Node = null


## A foe's wind-up as it reaches my client (enemy-ai 11-12: plain-blow leads are not in the server's log; GridEntity.winding is).
func _ea_on_wind(_direction: Vector2i, ticks: int, foe: GridEntity) -> void:
	if _ea_bot != null and is_instance_valid(foe):
		_ea_winds.append([_ea_bot.now_msec(), foe, ticks, foe.tile])


## Where [param e] stood as he set off ([param from]), the fights then (mine; Rhea's if one is beside her) and whether he knew of each
## by 806 amended (17)'s rule as written (within 6 heard through anything; within 9 seen, a wall or shut door stopping sight).
func _ea_knew(bot: Node, e: GridEntity, from: Vector2i, tsec: float) -> String:
	var parts: Array = []
	var fights: Array = [["mine", bot.cell()]]
	var pet: GridEntity = bot.companion()
	if pet != null:
		fights.append(["Rhea's", pet.tile])
	for f: Array in fights:
		var at: Vector2i = f[1]
		var d := World.distance(from, at)
		var sight := World.has_line_of_sight(from, at)
		var knew: bool = d <= 6 or (d <= 9 and sight)
		parts.append("%s at %s: %d off, sight %s, %s" % [f[0], at, d, sight, "knew (heard)" if d <= 6 else "knew (seen)" if knew else "COULD NOT KNOW"])
	return "%.1fs %s set off from %s: %s" % [tsec, _ea_who(bot, e), from, "; ".join(parts)]


## A band member as a player knows him: his given name (Brand the Ox, Crake ...) beside his entity name.
func _ea_who(bot: Node, e: GridEntity) -> String:
	var given := str(e.get("given_name")) if e.get("given_name") != null else ""
	return "%s (%s)" % [given, e.name] if not given.is_empty() else bot.label(e)


## The server's lines naming [param nm] (its [net] lines left out), in order.
func _ea_his_lines(bot: Node, nm: String) -> Array:
	var out: Array = []
	for l: String in bot.server_lines(nm):
		if not l.begins_with("[net]") and (("%s " % nm) in l or ("%s'" % nm) in l or ("%s)" % nm) in l or ("%s," % nm) in l):
			out.append(l.strip_edges())
	return out


func _ea_band(bot: Node) -> Array:
	return bot.seen().filter(func(e: GridEntity) -> bool: return e is Monster and int(e.get("hp")) > 0 and e.get("peaceable") != true)


func _ea118(bot: Node) -> void:
	await bot.admin("hour 10")
	var laid: bool = await bot.until(func() -> bool: return not bot.server_lines("[regen] barrow: generation 118").is_empty(), 150.0)
	bot.log_line("VERIFY ea118 the barrow laid at generation 118: %s; server %s" % [laid, bot.server_lines("[regen] barrow").slice(-3)])
	if not laid:
		bot.log_line("VERIFY ea118 verdict: NOT LAID at 118; stopped")
		return
	bot.log_line("VERIFY ea118 console: %s" % await bot.admin("give Tourbot shield"))
	await bot.seconds(1.5)
	var sh := _slot_exact(bot, "shield")
	if sh >= 0 and sh != Items.LEFT_HAND:
		bot.main.pack_panel.drop(bot.me(), sh, bot.me(), Items.LEFT_HAND)
		await bot.seconds(1.0)
	bot.log_line("VERIFY ea118 set up (fists): %s; off hand \"%s\"" % [_hands_line(bot), World.off_hand(bot.me())])
	await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	var name0 := str(bot.me().name)
	var t0: int = bot.now_msec()
	var on_me_rows: Array = []
	var fresh: Array = []
	var seen_on: Dictionary = {}
	var most := 0
	var brand_rows: Array = []
	var changes: Array = []
	var last_hp := int(bot.me().hp)
	var last_st := int(bot.me().stamina)
	var last_n := -1
	var next_brand := 0.0
	var phase := 1
	_ea_bot = bot
	var hooked: Dictionary = {}
	var first_seen: Dictionary = {}  # id -> [sec, tile, distance]
	var first_id := 0  # the first robber met (870: alone)
	var first_rows: Array = []
	var first_done := ""
	var fall_t := -1.0
	var fall_cell := Vector2i(-1, -1)
	var hold_rows: Array = []
	var facing_rows: Array = []  # my facing on my client as it changes, and each raise or click aimed, with ticks (combat's ask)
	var last_facing := Vector2i(9, 9)
	var last_aim := ""
	var next_fight := ""
	var first_moved: Dictionary = {}  # id -> line: where he stood as he set off, and whether he knew of the fight from there
	var at_rest: Dictionary = {}  # id -> his last tile
	var why_at: Dictionary = {}  # id -> [his entity name, how many server lines named him when he set off]
	var hurts_seen := 0
	var server_hurts: Array = []  # each server "hurt:" line on me with where its striker stood
	var rallies: Array = []  # the server's "[band] X comes to Y's fight (N cells)", each with sight as my client reads it
	var band_seen := 0
	var blows: Array = []
	var strikes := 0
	var last_strike := 0
	while bot.now_msec() - t0 < 300000:
		await bot.seconds(0.25)
		if bot.me() == null or int(bot.me().hp) <= 0:
			changes.append("%.1fs DOWN" % ((bot.now_msec() - t0) / 1000.0))
			break
		var tsec: float = (bot.now_msec() - t0) / 1000.0
		if phase == 1 and tsec >= 60.0:
			phase = 2
			changes.append("%.1fs phase 2: fists" % tsec)
		var band := _ea_band(bot)
		var band_lines: Array = bot.server_lines("[band] ")
		for k in range(band_seen, band_lines.size()):
			var bl := str(band_lines[k]).strip_edges()
			var comer_name := bl.get_slice("[band] ", 1).get_slice(" comes to ", 0)
			var mate_name := bl.get_slice(" comes to ", 1).get_slice("'s fight", 0)
			var comer: GridEntity = null
			var mate: GridEntity = null
			for x: GridEntity in World.get_entities():
				if str(x.name) == comer_name:
					comer = x
				elif str(x.name) == mate_name:
					mate = x
			if comer != null and mate != null:
				var dd := World.distance(comer.tile, mate.tile)
				var ls := World.has_line_of_sight(comer.tile, mate.tile)
				rallies.append("%.1fs \"%s\": %s at %s, %s at %s, %d off, sight %s: %s; my cell %s" % [tsec, bl, _ea_who(bot, comer), comer.tile, _ea_who(bot, mate), mate.tile, dd, ls,
					"knew (heard)" if dd <= 6 else "knew (seen)" if dd <= 9 and ls else "COULD NOT KNOW", bot.cell()])
			else:
				rallies.append("%.1fs \"%s\": not both on my client" % [tsec, bl])
		band_seen = band_lines.size()
		for e: GridEntity in band:
			var eid := e.get_instance_id()
			var home_d: int = World.distance(e.tile, (first_seen[eid][1] as Vector2i)) if first_seen.has(eid) else 0
			var closed: int = (int(first_seen[eid][2]) - World.distance(e.tile, bot.cell())) if first_seen.has(eid) else 0
			if at_rest.has(eid) and first_seen.has(eid) and (home_d > 3 or closed >= 3) and not first_moved.has(eid):
				first_moved[eid] = _ea_knew(bot, e, at_rest[eid] as Vector2i, tsec)
				why_at[eid] = [str(e.name), _ea_his_lines(bot, str(e.name)).size()]
			at_rest[eid] = e.tile
			if not first_seen.has(e.get_instance_id()):
				first_seen[e.get_instance_id()] = [tsec, e.tile, World.distance(e.tile, bot.cell())]
			if not hooked.has(e.get_instance_id()) and e.has_signal("winding"):
				hooked[e.get_instance_id()] = true
				e.winding.connect(_ea_on_wind.bind(e))
		var on_me: Array = band.filter(func(e: GridEntity) -> bool: return World.distance(e.tile, bot.cell()) <= 1)
		for e: GridEntity in on_me:
			var id := e.get_instance_id()
			if not seen_on.has(id):
				seen_on[id] = tsec
				if fall_t >= 0.0 and next_fight.is_empty():
					next_fight = "%.2fs %s on me at %s, I at %s; I walked %d cells from where the first fell (%s, at %.2fs)%s" % [tsec, _ea_who(bot, e), e.tile, bot.cell(), World.distance(bot.cell(), fall_cell), fall_cell, fall_t,
						" (DURING the 30 s hold)" if tsec < fall_t + 30.0 else ""]
				if first_id == 0 and "robber" in bot.label(e).to_lower():
					first_id = id
					first_rows.append("%.2fs the first robber met: %s at %s (I at %s)" % [tsec, _ea_who(bot, e), e.tile, bot.cell()])
				var fs: Array = first_seen.get(id, [tsec, e.tile, 0])
				fresh.append("%.2fs %s (first seen %.1fs at %s, %d off)" % [tsec, _ea_who(bot, e), float(fs[0]), fs[1], int(fs[2])])
		most = maxi(most, on_me.size())
		if first_id != 0 and first_done.is_empty():
			var first_e: Variant = instance_from_id(first_id)
			if first_e == null or not is_instance_valid(first_e) or int((first_e as GridEntity).get("hp")) <= 0:
				first_done = "%.2fs he is down (or gone)" % tsec
				fall_t = tsec
				fall_cell = bot.cell()
			else:
				var others: Array = band.filter(func(o: GridEntity) -> bool: return o.get_instance_id() != first_id and "robber" in bot.label(o).to_lower() and World.distance(o.tile, bot.cell()) <= 3)
				if not others.is_empty() and (first_rows.size() < 12):
					first_rows.append("%.2fs ANOTHER ROBBER within 3 while he fights: %s" % [tsec, others.map(func(o: GridEntity) -> String: return "%s at %s" % [_ea_who(bot, o), o.tile])])
		if on_me.size() != last_n:
			on_me_rows.append("%.2fs %d (tick %d)" % [tsec, on_me.size(), World.tick])
			last_n = on_me.size()
		var near: GridEntity = null
		for e: GridEntity in band:
			if near == null or World.distance(e.tile, bot.cell()) < World.distance(near.tile, bot.cell()):
				near = e
		if tsec >= next_brand:
			next_brand = tsec + 2.0
			for e: GridEntity in band:
				if "brand" in str(e.get("given_name")).to_lower():
					brand_rows.append("%.0fs %s hp %s" % [tsec, e.tile, e.get("hp")])
		if bot.me().facing != last_facing and facing_rows.size() < 300:
			facing_rows.append("tick %d facing %s at %s" % [World.tick, bot.me().facing, bot.cell()])
			last_facing = bot.me().facing
		if near != null and World.distance(near.tile, bot.cell()) <= 6:
			var aim := "%s at %s (%s)" % [_ea_who(bot, near), near.tile, "raise" if phase == 1 or World.distance(near.tile, bot.cell()) > 1 else "click"]
			if aim != last_aim and facing_rows.size() < 300:
				facing_rows.append("tick %d aim %s, I at %s" % [World.tick, aim, bot.cell()])
				last_aim = aim
			bot.main.set("_pick_grid", Vector2(near.tile))
			if phase == 1:
				bot.main._raise_off_hand(bot.me())
			elif World.distance(near.tile, bot.cell()) <= 1 and bot.now_msec() - last_strike > 900:
				last_strike = bot.now_msec()
				strikes += 1
				bot.click(near.tile)
			elif World.distance(near.tile, bot.cell()) > 1:
				bot.main._raise_off_hand(bot.me())
		elif fall_t >= 0.0 and tsec < fall_t + 30.0:
			if hold_rows.size() < 40 and int(tsec * 4.0) % 8 == 0:
				hold_rows.append("%.1fs at %s: nearest %s" % [tsec, bot.cell(), ("%s at %s, %d off" % [_ea_who(bot, near), near.tile, World.distance(near.tile, bot.cell())]) if near != null else "none"])
		elif near != null and World.distance(near.tile, bot.cell()) <= 40:
			await bot.walk_to(near.tile, 3, 1.5)
		var hp := int(bot.me().hp)
		var st := int(bot.me().stamina)
		var hurt_lines: Array = bot.server_lines("hurt: %s loses" % name0)
		for k in range(hurts_seen, hurt_lines.size()):
			var hl := str(hurt_lines[k]).strip_edges()
			var by_name := hl.get_slice(" to ", 1).get_slice(" (", 0)
			var by_e: GridEntity = null
			for x: GridEntity in World.get_entities():
				if str(x.name) == by_name:
					by_e = x
			var side := "?"
			if by_e != null:
				var along := Vector2(by_e.tile - bot.cell()).dot(Vector2(bot.me().facing))
				side = "BEHIND" if along < 0.0 else ("side" if is_zero_approx(along) else "front")
			server_hurts.append("%s | my tick %d: %s at %s, I at %s facing %s: %s; raised \"%s\"" % [hl, World.tick, _ea_who(bot, by_e) if by_e != null else by_name, by_e.tile if by_e != null else "-", bot.cell(), bot.me().facing, side, bot.me().get("raised")])
		hurts_seen = hurt_lines.size()
		if hp < last_hp:
			# The blow's wind-up: the latest from a foe within 2 cells, started in the last 2.5 s, ticks above 0.
			var w: Array = []
			for x: Array in _ea_winds:
				if int(x[2]) > 0 and is_instance_valid(x[1]) and World.distance((x[1] as GridEntity).tile, bot.cell()) <= 2 and bot.now_msec() - int(x[0]) <= 2500:
					w = x
			var behind := false
			if not w.is_empty():
				var rel: Vector2 = Vector2((w[1] as GridEntity).tile - bot.cell())
				behind = rel.dot(Vector2(bot.me().facing)) < 0.0
			blows.append("%.2fs -%d hp, stamina %d->%d, raised \"%s\": %s" % [tsec, last_hp - hp, last_st, st, bot.me().get("raised"),
				"from %s, wind-up %d ticks, lead %d ms%s" % [_ea_who(bot, w[1]), w[2], bot.now_msec() - int(w[0]), " FROM BEHIND" if behind else ""] if not w.is_empty() else "NO wind-up seen on my client"])
		if hp != last_hp or st < last_st - 1:
			changes.append("%.2fs hp %d->%d st %d->%d raised \"%s\" on me %d" % [tsec, last_hp, hp, last_st, st, bot.me().get("raised"), on_me.size()])
		last_hp = hp
		last_st = st
	var gaps: Array = []
	var times: Array = seen_on.values()
	times.sort()
	for i in range(1, times.size()):
		gaps.append("%.2f" % (float(times[i]) - float(times[i - 1])))
	bot.log_line("VERIFY ea118 (a) at once (headless, joined): most %d; changes %s" % [most, on_me_rows])
	bot.log_line("VERIFY ea118 (a) fresh ones stepping in: %s; gaps s %s" % [fresh, gaps])
	bot.log_line("VERIFY ea118 (b) my hp/stamina (phase 1 shield up, phase 2 fists, %d strikes): %s" % [strikes, changes])
	var given_up: int = _ea_winds.filter(func(x: Array) -> bool: return int(x[2]) == 0).size()
	var leads: Array = _ea_winds.filter(func(x: Array) -> bool: return int(x[2]) > 0).map(func(x: Array) -> int: return int(x[2]))
	bot.log_line("VERIFY ea118 (b) blows on me, each with its wind-up as my client saw it: %s" % [blows])
	bot.log_line("VERIFY ea118 (b) each hurt by the server's line, with where its striker stood against my facing: %s" % [server_hurts])
	bot.log_line("VERIFY ea118 (b) my facing and each aim, by tick (my client): %s" % [facing_rows])
	bot.log_line("VERIFY ea118 (b) wind-ups seen on my client: %d with ticks %s; %d given up (ticks 0)" % [leads.size(), leads, given_up])
	bot.log_line("VERIFY ea118 (b) server guard lines: %s" % [bot.server_lines("guard:").filter(func(l: String) -> bool: return name0 in l).slice(-40)])
	bot.log_line("VERIFY ea118 (b) server lines on me: %s" % [bot.server_lines(name0).filter(func(l: String) -> bool: return not ("slots:" in l or "fish:" in l)).slice(-80)])
	bot.log_line("VERIFY ea118 (870) held still 30 s where the first fell (%s at %.2fs): every 2 s %s" % [fall_cell, fall_t, hold_rows])
	bot.log_line("VERIFY ea118 (870) the next fight after the first fell: %s" % [next_fight if not next_fight.is_empty() else "none in the walk"])
	bot.log_line("VERIFY ea118 (870) the first robber met, alone? %s; %s; end: %s" % ["ALONE" if not first_rows.any(func(r: String) -> bool: return "ANOTHER" in r) and first_id != 0 else ("NO ROBBER MET" if first_id == 0 else "NOT ALONE"), first_rows, first_done if not first_done.is_empty() else "still up when the walk ended"])
	bot.log_line("VERIFY ea118 (a) the rally rule, each server rally line with the two cells on my client: %s" % [rallies])
	var why_rows: Array = []
	var no_reason := 0
	for eid: Variant in first_moved:
		var nm: String = why_at[eid][0]
		var his := _ea_his_lines(bot, nm)
		var k: int = why_at[eid][1]
		var before: String = his[k - 1] if k > 0 else "none"
		var after: String = his[k] if k < his.size() else "none"
		if not ("[band]" in before or "[band]" in after):
			no_reason += 1
		why_rows.append("%s | the server's last line on him before: %s | the first after: %s" % [first_moved[eid], before.left(160), after.left(160)])
	bot.log_line("VERIFY ea118 (a) the band setting off (3 or more from his first-seen spot, or 3 or more closer to me), each with the server's nearest lines on him: %s" % [why_rows])
	bot.log_line("VERIFY ea118 (a) set off with no rally line beside it: %d of %d" % [no_reason, first_moved.size()])
	bot.log_line("VERIFY ea118 (a) named and fallen (server): %s" % [bot.server_lines("[named] ").map(func(l: String) -> String: return l.strip_edges())])
	bot.log_line("VERIFY ea118 (b) my falls (server): %s" % [bot.server_lines("downed: %s" % name0).map(func(l: String) -> String: return l.strip_edges())])
	var stayed: Array = []
	for eid: Variant in first_seen:
		if not first_moved.has(eid):
			stayed.append("%s (first seen at %s, %d off)" % [eid, first_seen[eid][1], int(first_seen[eid][2])])
	bot.log_line("VERIFY ea118 (a) never moved from where first seen: %s" % [stayed])
	bot.log_line("VERIFY ea118 (c) Brand every 2 s: %s" % [brand_rows])
	bot.log_line("VERIFY ea118 verdict (headless, joined): most at once %d; fresh %d; Brand rows %d" % [most, fresh.size(), brand_rows.size()])



# --- carry 212 -> 213 (the coordinator, 11-12 11:05): a character made on v0.1.212 carried into v0.1.213 ---------------------

func _carry_state(bot: Node) -> String:
	var pet: GridEntity = bot.companion()
	var quest: Variant = bot.me().get("quest")
	return "pack [%s]; gold %d; hp %s stamina %s; zone %s at %s; quest %s; companion %s (her hands %s)" % [_pack_line(bot), int(bot.main.gold), bot.me().hp, bot.me().stamina,
		bot.zone(), bot.cell(), (quest as Dictionary).get("title", "-") if quest is Dictionary and not (quest as Dictionary).is_empty() else "none", bot.label(pet) if pet != null else "none",
		pet.slots.slice(4, 6) if pet != null and pet.get("slots") is Array else "-"]


func _carryA(bot: Node) -> void:
	await bot.admin("hour 10")
	for line: String in ["give Tourbot fish 5", "give Tourbot encolpion_amulet", "give Tourbot sword", "give Tourbot shield", "give Tourbot fishing_rod", "give Tourbot holy_remains"]:
		bot.log_line("VERIFY carryA console: %s -> %s" % [line, await bot.admin(line)])
	await bot.seconds(1.5)
	var sw := _slot_exact(bot, "sword")
	if sw >= 0 and sw != Items.RIGHT_HAND:
		bot.main.pack_panel.drop(bot.me(), sw, bot.me(), Items.RIGHT_HAND)
	var sh := _slot_exact(bot, "shield")
	if sh >= 0 and sh != Items.LEFT_HAND:
		bot.main.pack_panel.drop(bot.me(), sh, bot.me(), Items.LEFT_HAND)
	await bot.seconds(1.0)
	await bot.walk_to(Vector2i(203, 197), 1, 90.0)
	await bot.seconds(2.0)
	bot.log_line("VERIFY carryA verdict (joined, v0.1.212, saved at the tour's end): %s" % _carry_state(bot))
	await bot.seconds(15.0)


func _carryB(bot: Node) -> void:
	await bot.seconds(3.0)
	bot.log_line("VERIFY carryB verdict (joined, v0.1.213, the v0.1.212 save): %s; server lines %s" % [_carry_state(bot), bot.server_lines("removed in").slice(-3) + bot.server_lines("[relaid]").slice(-3)])
	await bot.seconds(5.0)



# --- sword887 (combat via the coordinator, 11-12): the sword against one ordinary robber, joined; before (v0.1.213) and after 887 ---
# A sword in the right hand, fists' place empty; in by the temple stair; the first robber to come is fought: a click on him each
# 0.9 s while in reach, and on every other blow a step away 0.1 s after the click (inside the sword's 0.2 s draw). Counted on my
# client: each robber's hp drops (size and count, so the companion's blows can be told apart), my hp lost, and every frame my own
# drawn place moves back against my walk by 0.3 cell or more (a snap-back), with the step-aways' count beside it.

func _sword887(bot: Node) -> void:
	await bot.admin("hour 10")
	bot.log_line("VERIFY sword887 console: %s" % await bot.admin("give Tourbot sword"))
	await bot.seconds(1.5)
	var sw := _slot_exact(bot, "sword")
	if sw >= 0 and sw != Items.RIGHT_HAND:
		bot.main.pack_panel.drop(bot.me(), sw, bot.me(), Items.RIGHT_HAND)
		await bot.seconds(1.0)
	bot.log_line("VERIFY sword887 set up: %s; hp %s" % [_hands_line(bot), bot.me().hp])
	await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	var t0: int = bot.now_msec()
	var hp0 := int(bot.me().hp)
	var robbers: Dictionary = {}  # instance id -> {label, hp0, last, drops: []}
	var clicks := 0
	var steps_away := 0
	var snaps: Array = []
	var last_pos: Vector2 = Iso.local_to_grid(bot.me().position)
	var last_dir := Vector2.ZERO
	var last_click := 0
	var down: Array = []
	var my_clicks: Array = []  # [msec, stepped, landed]
	while bot.now_msec() - t0 < 240000:
		await bot.frames(1)
		if bot.me() == null or int(bot.me().hp) <= 0:
			break
		var tsec: float = (bot.now_msec() - t0) / 1000.0
		var pos: Vector2 = Iso.local_to_grid(bot.me().position)
		var d := pos - last_pos
		if d.length() >= 0.3 and last_dir.length() > 0.01 and d.dot(last_dir) < 0.0:
			snaps.append("%.2fs %.2f cell back at %s" % [tsec, d.length(), pos])
		if d.length() > 0.01:
			last_dir = d
		last_pos = pos
		var band: Array = bot.seen("robber").filter(func(e: GridEntity) -> bool: return e is Monster)
		for e: GridEntity in band:
			var id := e.get_instance_id()
			var hp := int(e.get("hp"))
			if not robbers.has(id):
				robbers[id] = {"label": bot.label(e), "hp0": hp, "last": hp, "drops": []}
			var r: Dictionary = robbers[id]
			if hp < int(r["last"]):
				(r["drops"] as Array).append("%.1fs -%d%s" % [tsec, int(r["last"]) - hp, " (mine)" if bot.now_msec() - last_click < 700 else ""])
				if bot.now_msec() - last_click < 700 and not my_clicks.is_empty() and int((my_clicks.back() as Array)[0]) == last_click:
					(my_clicks.back() as Array)[2] = true
				if hp <= 0:
					down.append("%.1fs %s" % [tsec, r["label"]])
			r["last"] = hp
		var live: Array = band.filter(func(e: GridEntity) -> bool: return int(e.get("hp")) > 0)
		if live.is_empty():
			if not down.is_empty():
				break
			continue
		var near: GridEntity = live[0]
		for e: GridEntity in live:
			if World.distance(e.tile, bot.cell()) < World.distance(near.tile, bot.cell()):
				near = e
		if World.distance(near.tile, bot.cell()) <= 1 and bot.now_msec() - last_click > 900:
			last_click = bot.now_msec()
			clicks += 1
			my_clicks.append([last_click, clicks % 2 == 0, false])
			bot.click(near.tile)
			if clicks % 2 == 0:
				await bot.seconds(0.1)
				var away: Vector2i = bot.cell() + (bot.cell() - near.tile)
				if World.is_walkable(away):
					steps_away += 1
					bot.click(away)
		elif World.distance(near.tile, bot.cell()) > 1 and World.distance(near.tile, bot.cell()) <= 30 and bot.now_msec() - last_click > 900:
			last_click = bot.now_msec() - 600
			bot.click(near.tile)
	var stepped: Array = my_clicks.filter(func(c: Array) -> bool: return c[1])
	var plain: Array = my_clicks.filter(func(c: Array) -> bool: return not c[1])
	bot.log_line("VERIFY sword887 blows (headless, joined): standing %d clicks, %d landed, %d no drop; stepped away inside the draw %d, %d landed, %d let go; server: %d \"gives up its wind-up\", %d \"strikes\" (mine) %s" % [plain.size(), plain.filter(func(c: Array) -> bool: return c[2]).size(), plain.filter(func(c: Array) -> bool: return not c[2]).size(), stepped.size(), stepped.filter(func(c: Array) -> bool: return c[2]).size(), stepped.filter(func(c: Array) -> bool: return not c[2]).size(), bot.server_lines("windup: %s gives up its wind-up" % bot.me().name).size(), bot.server_lines("windup: %s at" % bot.me().name).filter(func(l: String) -> bool: return " strikes " in l).size(), bot.server_lines("windup: %s gives up" % bot.me().name).slice(-4)])
	var rows: Array = []
	for id: Variant in robbers:
		var r: Dictionary = robbers[id]
		if not (r["drops"] as Array).is_empty():
			rows.append("%s hp %d: %d drops %s" % [r["label"], r["hp0"], (r["drops"] as Array).size(), r["drops"]])
	bot.log_line("VERIFY sword887 verdict (headless, joined): robbers struck %s; down %s; my clicks %d (steps away inside the draw %d); my hp %d -> %d; snap-backs %d %s; %.0f s" % [
		rows, down, clicks, steps_away, hp0, int(bot.me().hp) if bot.me() != null else -1, snaps.size(), snaps.slice(0, 20), (bot.now_msec() - t0) / 1000.0])



# --- windows2 (11-12, after windows212's first run): the store window from Rolf's stall and Snagfin's counter (his shack's counter
# cell (222,227), not him in the street), each opened from a closed state; its UiClose (the drawn x, no words) found by its script;
# Esc pushed through the viewport. A pedlar if one is in town.

func _ui_close_in(root: Node) -> Button:
	if root is Button and root.get_script() != null and str((root.get_script() as Script).resource_path).ends_with("ui_close.gd") and (root as Button).is_visible_in_tree():
		return root as Button
	for c: Node in root.get_children():
			var found := _ui_close_in(c)
			if found != null:
				return found
	return null


func _all_shut(bot: Node) -> bool:
	for i in 4:
		if not bot.main.barter_panel.is_open() and not bot.main.pack_panel.is_visible_in_tree():
			return true
		await _esc(bot)
	return not bot.main.barter_panel.is_open()


func _windows2(bot: Node) -> void:
	await bot.admin("hour 10")
	await bot.admin("give Tourbot fish 3")
	var bp: BarterPanel = bot.main.barter_panel
	# The keepers met away from their counters (the coordinator 11-12): what the window offers, and each choice pressed.
	for who: String in ["Snagfin", "Rolf"]:
		await _met_away(bot, who, Vector2i(222, 227) if who == "Snagfin" else STALL)
	var keepers: Array = [["Rolf's stall", "Rolf", STALL], ["Snagfin's counter", "", Vector2i(222, 227)]]
	for e: GridEntity in bot.seen():
		if e is Resident and PEDLAR_NAMES.any(func(n: String) -> bool: return n in bot.label(e)):
			keepers.append(["a pedlar (%s)" % bot.label(e), bot.label(e), e.tile])
			break
	if keepers.size() < 3:
		_win_line(bot, "no pedlar (Jory, Bess, Wat, Nell) in sight in town this run")
	for k: Array in keepers:
		var what := str(k[0])
		var who := str(k[1])
		var at: Vector2i = k[2]
		var open_it := func() -> bool:
			if not await _all_shut(bot):
				return false
			var target := at
			if not who.is_empty():
				var person: GridEntity = _find_person(bot, who)
				if person == null:
					await bot.walk_to(at, 3, 120.0)
					person = _find_person(bot, who)
				if person == null:
					return false
				target = person.tile
			await bot.walk_to(target, 1, 120.0)
			await bot.seconds(0.5)
			await bot.click(target)
			return await bot.until(func() -> bool: return bp.is_open(), 6.0)
		var opened: bool = await open_it.call()
		await bot.seconds(1.0)
		var sv := _sv(bot)
		_sv_log(bot, "%s (joined)" % what)
		var buy := "-"
		var sell := "-"
		var x_line := "-"
		if sv != null:
			var cheap: Dictionary = {}
			for x: Dictionary in _sv_specs(bot, "goods"):
				if int(x.get("price", 0)) > 0 and (cheap.is_empty() or int(x.get("price", 0)) < int(cheap.get("price", 0))):
					cheap = x
			buy = await _sv_press(bot, str(cheap["kind"]), cheap["key"]) if not cheap.is_empty() else "no priced goods"
			var raw := _slot_exact(bot, "fish")
			sell = await _sv_press(bot, "mine", raw) if raw >= 0 and _sv(bot) != null else "no perch / window gone"
		_win_line(bot, "%s: opened %s at %s; the store window %s; title \"%s\"; goods %s; mine %s; a priced good bought: %s; perch sold: %s" % [what, opened, bot.cell(),
			"SHOWN" if sv != null else "NOT shown", bp.title_shown() if bp.is_open() else "-", _sv_words(bot, "goods"), _sv_words(bot, "mine"), buy, sell])
		# Esc, then the x.
		var esc := "never opened"
		if await open_it.call():
			await _esc(bot)
			esc = "closed" if not bp.is_open() else "STILL OPEN"
		if await open_it.call():
			var x := _ui_close_in(bp)
			if x == null:
				x_line = "NO drawn x (UiClose) in the window"
			else:
				x.pressed.emit()
				await bot.seconds(0.8)
				x_line = "the drawn x at %s pressed: %s" % [x.get_global_rect(), "closed" if not bp.is_open() else "STILL OPEN"]
		else:
			x_line = "never opened"
		_win_line(bot, "%s: Esc %s; %s" % [what, esc, x_line])
		await _all_shut(bot)
	bot.log_line("VERIFY windows2 verdict (joined): %s" % " | ".join(_win))



## [param who] clicked where he stands, when that is 4+ cells from [param counter] (else said so): the window's title, its lines,
## every button; then each button pressed in a window opened anew, and what followed (store shown, a line, shut, where).
func _met_away(bot: Node, who: String, counter: Vector2i) -> void:
	var bp: BarterPanel = bot.main.barter_panel
	var person: GridEntity = _find_person(bot, who)
	if person == null:
		await bot.walk_to(counter, 4, 120.0)
		person = _find_person(bot, who)
	if person == null:
		_win_line(bot, "%s met away from his counter: not found" % who)
		return
	var off := World.distance(person.tile, counter)
	if off < 4:
		_win_line(bot, "%s met away from his counter: he stands %d from it at %s; not away this run" % [who, off, person.tile])
		return
	var open_him := func() -> bool:
			if not await _all_shut(bot):
				return false
			var p: GridEntity = _find_person(bot, who)
			if p == null:
				return false
			await bot.walk_to(p.tile, 1, 60.0)
			await bot.click(p.tile)
			return await bot.until(func() -> bool: return bp.is_open(), 6.0)
	var opened: bool = await open_him.call()
	await bot.seconds(1.5)
	var names: Array = []
	for b: Dictionary in bot.buttons(bp):
		names.append("%s%s" % [b["text"], " (dim)" if b["disabled"] else ""])
	_win_line(bot, "%s met away, %d from his counter at %s: opened %s; title \"%s\"; lines %s; store window %s; buttons %s" % [who, off, person.tile, opened,
		bp.title_shown() if bp.is_open() else "-", bp.chat_shown().slice(-4) if bp.is_open() else [], "SHOWN" if _sv(bot) != null else "not shown", names])
	for b: Dictionary in bot.buttons(bp):
		var words := str(b["text"]).strip_edges()
		if words.is_empty() or b["disabled"]:
			continue
		if not await open_him.call():
			break
		var t: int = bot.now_msec()
		bot.press(words, bp)
		await bot.seconds(2.0)
		_win_line(bot, "%s met away, \"%s\" pressed: window %s, title \"%s\", store %s, lines %s, told %s, heard %s; I'm at %s" % [who, words, "open" if bp.is_open() else "shut",
			bp.title_shown() if bp.is_open() else "-", "SHOWN" if _sv(bot) != null else "no", bp.chat_shown().slice(-3) if bp.is_open() else [], _l1_told(bot, t),
			bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], l["text"]]), bot.cell()])
	await _all_shut(bot)



# --- pondbeast (items for enemy-ai, 11-12; 805 amended (12)): an unarmed fisher at the pond until the wanderer comes ----------
# The rod in a pack square, nothing in the hands, no weapon carried; cast on (223,226) from the bank again and again, striking each
# bite. When a beast comes within 8: the cast's end, the rod's square, then no blow of mine: each bite on me, and whether it leaves.

func _pondbeast(bot: Node) -> void:
	await bot.admin("hour 10")
	bot.log_line("VERIFY pondbeast console: %s" % await bot.admin("give Tourbot fishing_rod"))
	await bot.seconds(1.5)
	var rod := _slot_exact(bot, "fishing_rod")
	if rod in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		rod = await _to_pack(bot, rod)
	var rod_square := _slot_exact(bot, "fishing_rod")
	var pet: GridEntity = bot.companion()
	bot.log_line("VERIFY pondbeast set up: %s; my pack %s; her hands %s" % [_hands_line(bot), _pack_line(bot), pet.slots.slice(4, 6) if pet != null else "-"])
	await bot.walk_to(L1_BANK, 0, 120.0)
	var t0: int = bot.now_msec()
	var casts := 0
	var beast: GridEntity = null
	var came := ""
	var last_state := ""
	while bot.now_msec() - t0 < 300000 and beast == null:
		await bot.seconds(0.2)
		var state := str(bot.me().fishing.get("state", "")) if bot.me().fishing is Dictionary else ""
		if state == "bite" and last_state != "bite":
			await bot.seconds(0.35)
			await bot.click(L1_WATER)
		elif state.is_empty() and last_state.is_empty():
			casts += 1
			await bot.click(L1_WATER)
			await bot.seconds(1.0)
		last_state = state
		for e: GridEntity in bot.seen():
			if e is Animal and int(e.get("hp")) > 0 and World.distance(e.tile, bot.cell()) <= 8:
				beast = e
				came = "%.1fs %s at %s, %d off; my cast \"%s\"; %s" % [(bot.now_msec() - t0) / 1000.0, bot.label(e), e.tile, World.distance(e.tile, bot.cell()), state, _hands_line(bot)]
				break
	if beast == null:
		bot.log_line("VERIFY pondbeast verdict (joined): no beast in %d s of fishing (%d casts); server %s" % [(bot.now_msec() - t0) / 1000, casts, bot.server_lines("wanderer").slice(-4)])
		return
	bot.log_line("VERIFY pondbeast a beast came: %s" % came)
	# The cast's end and the rod's square, over the next 3 s.
	var ends: Array = []
	for i in 6:
		await bot.seconds(0.5)
		ends.append("%.1fs cast \"%s\" %s" % [(bot.now_msec() - t0) / 1000.0, str(bot.me().fishing.get("state", "")) if bot.me().fishing is Dictionary else "", _hands_line(bot)])
	bot.log_line("VERIFY pondbeast after it came: %s; the rod's square before %d" % [ends, rod_square])
	# No blow of mine: its bites, and whether it leaves.
	var bites: Array = []
	var last_hp := int(bot.me().hp)
	var t1: int = bot.now_msec()
	var left := ""
	while bot.now_msec() - t1 < 90000:
		await bot.seconds(0.25)
		if bot.me() == null:
			break
		var hp := int(bot.me().hp)
		if hp < last_hp:
			bites.append("%.1fs -%d (hp %d); cast \"%s\"; %s" % [(bot.now_msec() - t1) / 1000.0, last_hp - hp, hp, str(bot.me().fishing.get("state", "")) if bot.me().fishing is Dictionary else "", _hands_line(bot)])
		last_hp = hp
		if not is_instance_valid(beast) or int(beast.get("hp")) <= 0:
			left = "%.1fs gone from my sight (or down: hp %s)" % [(bot.now_msec() - t1) / 1000.0, beast.get("hp") if is_instance_valid(beast) else "-"]
			break
		if World.distance(beast.tile, bot.cell()) > 12:
			left = "%.1fs %d off at %s" % [(bot.now_msec() - t1) / 1000.0, World.distance(beast.tile, bot.cell()), beast.tile]
			break
	bot.log_line("VERIFY pondbeast verdict (headless, joined): came %s | bites on me (I never struck) %s | it left: %s | rod %s | her mind %s | server %s" % [came, bites,
		left if not left.is_empty() else "NOT within 90 s (at %s, %d off)" % [beast.tile, World.distance(beast.tile, bot.cell())] if is_instance_valid(beast) else "-",
		_hands_line(bot), bot.server_lines("[mind] Rhea").slice(-4), bot.server_lines("wanderer").slice(-4) + bot.server_lines("lets").slice(-2)])



# --- stance877 (the coordinator for animation, 11-12): the people's stance inputs on a joined client beside the host's ----------
# A headless client draws no puppet, so what is read is what picks the clip: Client3D.work_word (a resident's replicated activity,
# a companion asleep, tending) and the clip Client3D.ACTIVITIES gives it ("Idle", played as "People_Idle" for the people, when
# none). The host's same values come from the test-only server dump (stance_patch.py: "[stance] tick ..." every 20 steps).

func _st_read(e: GridEntity) -> Dictionary:
	var word: String = Client3D.work_word(e)
	var act: Dictionary = Client3D.ACTIVITIES.get(word, {})
	var clip := "Idle"
	if not word.is_empty():
		clip = str(act.get("clip", (act.get("clips") as Array)[0] if act.get("clips") is Array else ""))
	return {"name": str(e.name), "trade": str(e.get("trade")) if e.get("trade") != null else "", "tile": e.tile, "facing": e.facing, "activity": str(e.get("activity")) if e.get("activity") != null else "", "work": word, "clip": clip}


func _st_round(bot: Node, place: String, near: Vector2i, reach: int) -> Array:
	var out: Array = []
	var tick: int = World.tick
	for e: GridEntity in World.get_entities():
		if (e is Resident or e is Companion or e is Player) and World.distance(e.tile, near) <= reach:
			var r := _st_read(e)
			r["tick"] = tick
			r["label"] = bot.label(e)
			out.append(r)
	bot.log_line("VERIFY stance877 %s (joined, tick %d): %s" % [place, tick, out.map(func(r: Dictionary) -> String: return "%s%s at %s facing %s: activity \"%s\", work \"%s\", clip %s" % [r["label"], " (%s)" % r["trade"] if not str(r["trade"]).is_empty() else "", r["tile"], r["facing"], r["activity"], r["work"], r["clip"]])])
	return out


## Each client reading beside the host's line for the same body nearest in tick.
func _st_compare(bot: Node, rows: Array) -> void:
	var host: Array = bot.server_lines("[stance] tick ")
	var same := 0
	var diff: Array = []
	for r: Dictionary in rows:
		var best := ""
		var best_d := 1 << 30
		for l: String in host:
			if (" %s tile " % r["name"]) in l:
				var t := int(l.get_slice("tick ", 1).get_slice(" ", 0))
				if absi(t - int(r["tick"])) < best_d:
					best_d = absi(t - int(r["tick"]))
					best = l
		var want := "activity \"%s\" work \"%s\" clip %s" % [r["activity"], r["work"], r["clip"]]
		if best.is_empty():
			diff.append("%s: no host line" % r["name"])
		elif want in best:
			same += 1
		else:
			diff.append("%s: mine [%s] host [%s] (%d ticks apart)" % [r["label"], want, best.get_slice(" facing ", 1).get_slice(" ", 1) if false else best.substr(best.find("activity")), best_d])
	bot.log_line("VERIFY stance877 joined vs host: %d of %d the same; differing %s" % [same, rows.size(), diff])


## The Mughouse's keeper (trade taverner): her cell and facing beside the bar counter (the level's building.bar_counter at (8,3)).
func _st_taverner(bot: Node, hour: String) -> void:
	var found: Array = []
	for e: GridEntity in World.get_entities():
		if e is Resident and str(e.get("trade")) == "taverner":
			var r := _st_read(e)
			var in_place: bool = e.tile.x >= 8 and e.tile.x <= 10 and e.tile.y >= 1 and e.tile.y <= 3
			found.append("%s at %s facing %s, %s her work place (8..10, 1..3), %d from the counter (8,3), activity \"%s\", clip %s" % [bot.label(e), e.tile, e.facing, "IN" if in_place else "OUTSIDE", World.distance(e.tile, Vector2i(8, 3)), r["activity"], r["clip"]])
	var guests := World.get_entities().filter(func(g: GridEntity) -> bool: return g is Resident and str(g.get("trade")) != "taverner").size()
	bot.log_line("VERIFY stance877 the taverner at hour %s (joined, tick %d, %d other residents in the room): %s" % [hour, World.tick, guests, found if not found.is_empty() else "NOT in the Mughouse (zone %s)" % bot.zone()])


const SPOTS_SQUARE: Array[Vector2i] = [Vector2i(189, 196), Vector2i(200, 196), Vector2i(191, 193), Vector2i(197, 193), Vector2i(188, 206), Vector2i(201, 206), Vector2i(190, 215), Vector2i(198, 215)]
const SPOTS_WELL: Array[Vector2i] = [Vector2i(193, 190), Vector2i(195, 190), Vector2i(194, 189)]
const SPOTS_PAIRS := {"square_a": [Vector2i(190, 207), Vector2i(191, 207)], "square_b": [Vector2i(197, 207), Vector2i(198, 207)]}


## Who stands on [param cell] on my client: a resident's line, or "".
func _spot_who(bot: Node, cell: Vector2i) -> Dictionary:
	for e: GridEntity in World.get_entities():
		if e is Resident and e.tile == cell:
			return {"name": str(e.name), "label": bot.label(e), "tile": e.tile, "facing": e.facing, "activity": str(e.get("activity"))}
	return {}


## The host's line for [param name] nearest [param tick]; "" for none.
func _spot_host(bot: Node, name: String, tick: int) -> String:
	var best := ""
	var best_d := 1 << 30
	for l: String in bot.server_lines("[stance] tick "):
		if (" %s tile " % name) in l:
			var t := int(l.get_slice("tick ", 1).get_slice(" ", 0))
			if absi(t - tick) < best_d:
				best_d = absi(t - tick)
				best = l.strip_edges()
	return best


func _spots_read(bot: Node, hour: String, n: int) -> void:
	var tick: int = World.tick
	var rows: Array = []
	var agree := 0
	var differ: Array = []
	var on_square := 0
	var at_well := 0
	var pairs_whole := 0
	var cells: Array = []
	for c: Vector2i in SPOTS_SQUARE:
		cells.append(["square", c])
	for c: Vector2i in SPOTS_WELL:
		cells.append(["well", c])
	for k: String in SPOTS_PAIRS:
		for c: Vector2i in SPOTS_PAIRS[k]:
			cells.append([k, c])
	for pair: String in SPOTS_PAIRS:
		if not _spot_who(bot, SPOTS_PAIRS[pair][0]).is_empty() and not _spot_who(bot, SPOTS_PAIRS[pair][1]).is_empty():
			pairs_whole += 1
	for row: Array in cells:
		var who := _spot_who(bot, row[1])
		if who.is_empty():
			continue
		if row[0] == "square":
			on_square += 1
		elif row[0] == "well":
			at_well += 1
		var host := _spot_host(bot, who["name"], tick)
		var same: bool = ("tile %s" % who["tile"]) in host and ("activity \"%s\"" % who["activity"]) in host
		if same:
			agree += 1
		else:
			differ.append("%s: host [%s]" % [who["label"], host.substr(host.find(" tile ")) if not host.is_empty() else "no line"])
		rows.append("%s %s: %s facing %s, activity \"%s\"" % [row[0], row[1], who["label"], who["facing"], who["activity"]])
	bot.log_line("VERIFY spots853 (joined) hour %s reading %d, tick %d: on the square's stands %d of 8; talk pairs whole %d of 2; at the well %d of 3; client and host agree on %d of %d %s | %s" % [hour, n, tick, on_square, pairs_whole, at_well, agree, rows.size(), differ, rows])


func _spots853(bot: Node) -> void:
	bot.log_line("VERIFY spots853 console: %s" % await bot.admin("zone move Tourbot wilds"))
	await bot.until(func() -> bool: return bot.zone() == "wilds", 20.0)
	await bot.settled()
	await bot.walk_to(Vector2i(194, 201), 2, 90.0)
	for hour: String in ["6", "9", "15"]:
		bot.log_line("VERIFY spots853 console: hour %s -> %s" % [hour, await bot.admin("hour %s" % hour)])
		await bot.seconds(30.0)
		_spots_read(bot, hour, 1)
		await bot.seconds(10.0)
		_spots_read(bot, hour, 2)


func _stance877(bot: Node) -> void:
	await bot.admin("hour 10")
	await bot.seconds(6.0)
	var rows: Array = []
	rows += _st_round(bot, "Umbrage's square by day", bot.cell(), 25)
	await bot.walk_to(Vector2i(197, 200), 2, 60.0)
	await bot.seconds(4.0)
	rows += _st_round(bot, "by the temple and the stall by day", bot.cell(), 25)
	bot.log_line("VERIFY stance877 console (a stand-in for the walk in): %s" % await bot.admin("zone move Tourbot umbrage_tavern"))
	await bot.until(func() -> bool: return bot.zone() == "umbrage_tavern", 20.0)
	await bot.settled()
	for hour: String in ["12", "18", "21.75"]:
		bot.log_line("VERIFY stance877 console: hour %s -> %s" % [hour, await bot.admin("hour %s" % hour)])
		await bot.seconds(8.0)
		rows += _st_round(bot, "the Mughouse at hour %s" % hour, bot.cell(), 30)
		_st_taverner(bot, hour)
		await bot.seconds(6.0)
		rows += _st_round(bot, "the Mughouse at hour %s, 6 s on" % hour, bot.cell(), 30)
		_st_taverner(bot, hour)
	await bot.seconds(3.0)
	_st_compare(bot, rows)
	await _spots853(bot)



# --- bundle870 (the coordinator for dungeon, 11-12): the Robbers' bundle at (6,48), two players (TOUR_BOTS=2) ---------------
# Each walks in down the chapel stair on foot; the console's "move" sets him beside the bundle (a stand-in for the walk through
# the band's camp, logged); a sword and a shield from the console. Tourbot opens it by a click and takes what it holds; Tourbot2,
# after him, opens it by a click and says what he finds.

const BUNDLE := Vector2i(6, 48)


func _bundle_at() -> GridEntity:
	for e: GridEntity in World.get_entities():
		if e is Chest and e.tile == BUNDLE:
			return e
	return null


func _bundle870(bot: Node) -> void:
	var me := "Tourbot" if bot.index == 1 else "Tourbot%d" % bot.index
	var tag := "VERIFY bundle870 bot %d (%s, joined)" % [bot.index, me]
	await bot.admin("hour 10")
	if bot.index != 1:
		await bot.seconds(75.0)
	for line: String in ["give %s sword" % me, "give %s shield" % me]:
		bot.log_line("%s console: %s -> %s" % [tag, line, await bot.admin(line)])
	await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	var bundle := _bundle_at()
	bot.log_line("%s in %s at %s; the bundle: %s" % [tag, bot.zone(), bot.cell(), ("%s \"%s\" at %s slots %s" % [bundle.name, bundle.get("display_name") if bundle.get("display_name") != null else "-", bundle.tile, bundle.slots]) if bundle != null else "NONE at %s" % BUNDLE])
	if bundle == null:
		return
	var near := _near_cell(bot, BUNDLE)
	for c: Vector2i in [BUNDLE + Vector2i(1, 0), BUNDLE + Vector2i(0, 1), BUNDLE + Vector2i(-1, 0), BUNDLE + Vector2i(0, -1), BUNDLE + Vector2i(1, 1), BUNDLE + Vector2i(-1, 1)]:
		if World.is_walkable(c) and World.get_entity_at(c) == null:
			near = c
			break
	bot.log_line("%s console: move %s %d %d -> %s (a stand-in for the walk through the camp)" % [tag, me, near.x, near.y, await bot.admin("move %s %d %d" % [me, near.x, near.y])])
	await bot.until(func() -> bool: return World.distance(bot.cell(), BUNDLE) <= 1, 10.0)
	await bot.seconds(0.6)
	var foes: Array = World.get_entities().filter(func(e: GridEntity) -> bool: return e is Monster and World.distance(e.tile, bot.cell()) <= 8).map(func(e: GridEntity) -> String: return "%s at %s" % [bot.label(e), e.tile])
	bot.log_line("%s beside it at %s (%d off); foes within 8: %s" % [tag, bot.cell(), World.distance(bot.cell(), BUNDLE), foes])
	await bot.click(BUNDLE)
	var opened: bool = await bot.until(func() -> bool: return bot.main.pack_panel.get("other") == bundle, 8.0)
	var title := _chest_title(bot) if opened else "-"
	var held: Array = []
	for i in bundle.slots.size():
		if not str(bundle.slots[i]).is_empty():
			held.append("%d:%s" % [i, bundle.slots[i]])
	bot.log_line("%s opened by a click: %s; title \"%s\"; it holds %s; pack %s" % [tag, opened, title, held, _pack_line(bot)])
	if opened and bot.index == 1:
		for i in bundle.slots.size():
			if not str(bundle.slots[i]).is_empty():
				bot.main.pack_double_click(false, i)
				await bot.seconds(1.2)
		var left: Array = []
		for i in bundle.slots.size():
			if not str(bundle.slots[i]).is_empty():
				left.append("%d:%s" % [i, bundle.slots[i]])
		bot.log_line("%s took all: bundle now %s; pack %s; told %s" % [tag, left, _pack_line(bot), _l1_told(bot, bot.now_msec() - 8000)])
	await _close_panels(bot)
	await bot.seconds(2.0)
	bot.log_line("%s verdict: opened %s; found %s; hp %s; server bundle lines %s" % [tag, opened, held, bot.me().get("hp") if bot.me() != null else "-", bot.server_lines("Robbers").slice(-6)])
	await bot.seconds(80.0 if bot.index == 1 else 10.0)



# --- kept3 (items, 11-12, c1195fc2a's gear lines): a named thing changing hands, three joined players --------------------------
# Tourbot (A) holds a dagger one deed short of its name (named_seed.py, a local save); he walks down the chapel stair and strikes
# a robber till the server names it; back up at the stair he drops it; Tourbot2 (B) takes it from the ground; B drops it; A takes
# it again. Tourbot3 (C) stands by and should be told none of it. Each waits on the server's own lines ("named:", "kept:").

const KEPT_MEET := Vector2i(199, 199)


func _kept_told(bot: Node, t0: int) -> Array:
	return _l1_told(bot, t0).filter(func(t: String) -> bool: return "dagger" in t.to_lower() or " now." in t or "back with" in t or "is yours" in t or " has " in t)


func _kept_drop(bot: Node, tag: String) -> void:
	var at := Array(bot.me().slots).find("dagger")
	if at >= 0 and at != Items.RIGHT_HAND:
		World.command(bot.me(), "transfer", {"from": str(bot.me().get_path()), "from_slot": at, "to": str(bot.me().get_path()), "to_slot": Items.RIGHT_HAND})
		await bot.until(func() -> bool: return bot.me().slots[Items.RIGHT_HAND] == "dagger", 3.0)
	World.command(bot.me(), "drop", {})
	var ok: bool = await bot.until(func() -> bool: return not "dagger" in Array(bot.me().slots), 4.0)
	bot.log_line("%s dropped the dagger at %s: %s; pack %s" % [tag, bot.cell(), ok, _pack_line(bot)])


func _kept_take(bot: Node, tag: String, near: Vector2i) -> void:
	await bot.walk_to(near, 1, 30.0)
	for i in 4:
		World.command(bot.me(), "pick_up", {"near": true})
		if await bot.until(func() -> bool: return "dagger" in Array(bot.me().slots), 2.0):
			break
	bot.log_line("%s took it from the ground near %s (I at %s): %s; pack %s" % [tag, near, bot.cell(), "dagger" in Array(bot.me().slots), _pack_line(bot)])


## The cells where the dagger was put down, in order, from the server's "ground: X put dagger down at (x, y)".
func _kept_drops(bot: Node) -> Array:
	var out: Array = []
	for l: String in bot.server_lines("put dagger down at"):
		var nums := l.get_slice("down at (", 1).get_slice(")", 0).split(",")
		if nums.size() == 2:
			out.append(Vector2i(int(nums[0]), int(nums[1])))
	return out


## Every other player's replicated lantern (emit_light) on my client, each half second until [param done] or [param limit] s;
## one line per change, with its tick.
func _kept_watch_lights(bot: Node, tag: String, done: Callable, limit: float) -> void:
	var t0: int = bot.now_msec()
	var last: Dictionary = {}
	var rows: Array = []
	while not done.call() and bot.now_msec() - t0 < int(limit * 1000.0):
		for e: GridEntity in World.get_entities():
			if e is Player and e != bot.me():
				var lit: bool = float(e.get("emit_light")) > 0.0
				if not last.has(e.name) or last[e.name] != lit:
					rows.append("tick %d %s at %s: %s (emit_light %.1f)" % [World.tick, e.name, e.tile, "LIT" if lit else "COVERED", float(e.get("emit_light"))])
					last[e.name] = lit
		await bot.seconds(0.5)
	bot.log_line("%s the other players' lanterns on my client, each change: %s" % [tag, rows])


func _kept3(bot: Node) -> void:
	var t0: int = bot.now_msec()
	var tag := "VERIFY kept3 %s (joined)" % ["A Tourbot", "B Tourbot2", "C Tourbot3"][clampi(bot.index - 1, 0, 2)]
	await bot.admin("hour 10")
	var named := func() -> bool: return bot.server_lines("named: ").any(func(l: String) -> bool: return "dagger" in l)
	if bot.index == 1:
		bot.log_line("%s set up: me %s; dagger in slot %d; pack %s" % [tag, bot.me().name, Array(bot.me().slots).find("dagger"), _pack_line(bot)])
		await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
		await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
		await bot.settled()
		var t_in: int = bot.now_msec()
		while not named.call() and bot.now_msec() - t_in < 150000 and bot.me() != null and int(bot.me().hp) > 0:
			var near: GridEntity = null
			for e: GridEntity in _ea_band(bot):
				if near == null or World.distance(e.tile, bot.cell()) < World.distance(near.tile, bot.cell()):
					near = e
			if near == null:
				await bot.seconds(1.0)
				continue
			if World.distance(near.tile, bot.cell()) <= 1:
				bot.click(near.tile)
				await bot.seconds(0.9)
			else:
				await bot.walk_to(near.tile, 1, 2.0)
		bot.log_line("%s named: %s; server %s; my hp %s; in %s" % [tag, named.call(), bot.server_lines("named: ").slice(-2), bot.me().get("hp") if bot.me() != null else "-", bot.zone()])
		if bot.zone() == "barrow":
			await bot.walk_to(CRYPT_OUT, 0, 120.0)
			await bot.until(func() -> bool: return bot.zone() == "wilds", 30.0)
			await bot.settled()
		await bot.walk_to(KEPT_MEET, 3, 60.0)
		await bot.seconds(2.0)
		for word: String in ["covered", "lit"]:
			World.command(bot.me(), "lantern", {})
			var lit_now: bool = word == "lit"
			await bot.until(func() -> bool: return (float(bot.me().get("emit_light")) > 0.0) == lit_now, 3.0)
			bot.log_line("%s lantern %s by L at tick %d: my emit_light on my client %.1f" % [tag, word, World.tick, float(bot.me().get("emit_light"))])
			await bot.seconds(4.0)
		await _kept_drop(bot, tag)
		await bot.until(func() -> bool: return _kept_drops(bot).size() >= 2, 90.0)
		await bot.seconds(2.0)
		if _kept_drops(bot).size() >= 2:
			await _kept_take(bot, tag, _kept_drops(bot)[1])
	else:
		await bot.walk_to(KEPT_MEET, 4, 60.0)
		await bot.until(func() -> bool: return named.call(), 240.0)
		if bot.index == 2:
			await _kept_watch_lights(bot, tag, func() -> bool: return _kept_drops(bot).size() >= 1, 150.0)
			await bot.seconds(2.0)
			if _kept_drops(bot).size() >= 1:
				await _kept_take(bot, tag, _kept_drops(bot)[0])
				await bot.seconds(3.0)
				await _kept_drop(bot, tag)
		else:
			await bot.walk_to(KEPT_MEET + Vector2i(3, 3), 1, 30.0)
			await _kept_watch_lights(bot, tag, func() -> bool: return _kept_drops(bot).size() >= 1, 150.0)
		await bot.until(func() -> bool: return not bot.server_lines("kept: dagger is back").is_empty() or bot.server_lines("is back with").size() > 0, 150.0)
	await bot.seconds(5.0)
	bot.log_line("%s server named/kept/ground lines: %s" % [tag, (bot.server_lines("named: ") + bot.server_lines("kept: ") + bot.server_lines("put dagger down")).map(func(l: String) -> String: return l.strip_edges())])
	bot.log_line("%s verdict: every line told me since the start: %s" % [tag, _l1_told(bot, t0)])



# --- storeboth (the coordinator for ui-both, 852 amended (2) and (3)): Rolf's store, Jeff's report ---------------------------
# One line per step with what ui expects beside what showed.

const SB_EMPTY_FOOT := "Rolf takes back what he sold you; you carry none."
var _sb: Array = []


func _sb_line(bot: Node, step: String, want: String, got: String, ok: bool) -> void:
	var line := "%s: %s | want %s | got %s" % [step, "AS EXPECTED" if ok else "DIFFERS", want, got]
	bot.log_line("VERIFY storeboth (joined) %s" % line)
	_sb.append(line)


func _sb_square(bot: Node, item: String) -> Dictionary:
	for x: Dictionary in _sv_specs(bot, "mine"):
		if str(x.get("item", "")) == item:
			return x
	return {}


func _sb_mine(bot: Node) -> String:
	return str(_sv_specs(bot, "mine").map(func(x: Dictionary) -> String: return "%s%s%s" % [x.get("words"), (" %s g" % x.get("price")) if int(x.get("price", -1)) >= 0 else "", " LIT" if x.get("lit") == true else ""]))


## A press on my square holding [param item]: the foot after, the gold it brought, whether my slots changed.
func _sb_press(bot: Node, item: String) -> Dictionary:
	var sq := _sb_square(bot, item)
	var g0 := int(bot.main.gold)
	var slots0 := str(bot.me().slots)
	var how := "no %s square" % item
	if not sq.is_empty():
		how = await _sv_press(bot, "mine", sq["key"])
	var sv := _sv(bot)
	return {"foot": str(sv.call("foot_shown")) if sv != null else "(window closed)", "gold": int(bot.main.gold) - g0, "moved": str(bot.me().slots) != slots0, "how": how}


func _sb_got(r: Dictionary) -> String:
	return "foot \"%s\", gold %+d, slots changed %s" % [r["foot"], r["gold"], r["moved"]]


func _storeboth(bot: Node) -> void:
	await bot.admin("hour 10")
	var t0: int = bot.now_msec()
	for line: String in ["give Tourbot fish 3", "give Tourbot hill_cat_pelt", "give Tourbot dagger"]:
		bot.log_line("VERIFY storeboth console: %s -> %s" % [line, await bot.admin(line)])
	await bot.seconds(1.5)
	var rolf := await _open_rolf(bot)
	if rolf == null or _sv(bot) == null:
		bot.log_line("VERIFY storeboth verdict: Rolf %s, store window %s" % ["found" if rolf != null else "NOT found", "shown" if _sv(bot) != null else "NOT shown"])
		return
	_sv_log(bot, "storeboth Rolf, Store tab, carrying 3 perch, a pelt, a dagger")
	var tabs := str(_sv(bot).call("tabs_shown"))
	_sb_line(bot, "tabs at Rolf's", "store, donate, locker; never Sell", tabs, tabs.to_lower().contains("donate") and tabs.to_lower().contains("locker") and not tabs.to_lower().contains("sell"))
	var perch := _sb_square(bot, "fish")
	var pelt := _sb_square(bot, "hill_cat_pelt")
	var dagger := _sb_square(bot, "dagger")
	_sb_line(bot, "Store tab prices on my squares", "perch 3 (the stack's total); no price on the pelt or the dagger", _sb_mine(bot),
		int(perch.get("price", -1)) == 3 and int(pelt.get("price", -1)) < 0 and int(dagger.get("price", -1)) < 0)
	var r := await _sb_press(bot, "dagger")
	_sb_line(bot, "the dagger (a gift) clicked on Store", "\"Rolf takes that back on the Donate tab.\", nothing handed over", _sb_got(r), r["foot"] == "Rolf takes that back on the Donate tab." and not r["moved"])
	r = await _sb_press(bot, "hill_cat_pelt")
	_sb_line(bot, "the pelt clicked on Store", "\"Rolf won't take that.\" or \"Pelts and trophies go to the tanner.\", nothing handed over", _sb_got(r), r["foot"] in ["Rolf won't take that.", "Pelts and trophies go to the tanner."] and not r["moved"])
	await _sv_tab(bot, "donate")
	_sv_log(bot, "storeboth Rolf, Donate tab")
	var lit: Array = _sv_specs(bot, "mine").filter(func(x: Dictionary) -> bool: return x.get("lit") == true).map(func(x: Dictionary) -> String: return str(x.get("item")))
	var priced: Array = _sv_specs(bot, "mine").filter(func(x: Dictionary) -> bool: return int(x.get("price", -1)) >= 0).map(func(x: Dictionary) -> String: return str(x.get("item")))
	_sb_line(bot, "Donate tab lights", "only the dagger lit; no square priced", "lit %s, priced %s; squares %s" % [lit, priced, _sb_mine(bot)], lit == ["dagger"] and priced.is_empty())
	r = await _sb_press(bot, "fish")
	_sb_line(bot, "the perch (a paying row) clicked on Donate", "\"Rolf buys that on the Store tab.\", nothing handed over", _sb_got(r), r["foot"] == "Rolf buys that on the Store tab." and not r["moved"])
	r = await _sb_press(bot, "dagger")
	_sb_line(bot, "the dagger clicked on Donate", "handed back, no gold", "%s; dagger %s" % [_sb_got(r), "gone" if _slot_exact(bot, "dagger") < 0 else "still in the pack"], _slot_exact(bot, "dagger") < 0 and r["gold"] == 0)
	await bot.seconds(1.0)
	var foot := str(_sv(bot).call("foot_shown")) if _sv(bot) != null else "-"
	_sb_line(bot, "the empty Donate foot, no starter gear left", "\"%s\"" % SB_EMPTY_FOOT, "foot \"%s\"" % foot, foot == SB_EMPTY_FOOT)
	await _sv_tab(bot, "store")
	var n0: int = World.slot_count(bot.me(), _slot_exact(bot, "fish")) if _slot_exact(bot, "fish") >= 0 else 0
	r = await _sb_press(bot, "fish")
	var n1: int = World.slot_count(bot.me(), _slot_exact(bot, "fish")) if _slot_exact(bot, "fish") >= 0 else 0
	_sb_line(bot, "the stack of %d perch clicked on Store" % n0, "\"Sold 3 perch for 3 gold.\" (or the server's told words), gold +3, all gone", "%s; perch left %d; told %s" % [_sb_got(r), n1, _l1_told(bot, bot.now_msec() - 4000)],
		r["foot"] == "Sold 3 perch for 3 gold." and r["gold"] == 3 and n1 == 0)
	await _close_panels(bot)
	# Snagfin's counter: a perch stack and a dagger again; his tabs, his rows, a redirect if he shows a Donate tab.
	for line: String in ["give Tourbot fish 2", "give Tourbot dagger"]:
		bot.log_line("VERIFY storeboth console: %s -> %s" % [line, await bot.admin(line)])
	await bot.seconds(1.0)
	var counter := Vector2i(222, 227)
	await bot.walk_to(counter, 1, 120.0)
	await bot.seconds(0.5)
	await bot.click(counter)
	await bot.until(func() -> bool: return _sv(bot) != null, 6.0)
	await bot.seconds(1.0)
	_sv_log(bot, "storeboth Snagfin's counter")
	if _sv(bot) != null:
		var stabs := str(_sv(bot).call("tabs_shown"))
		_sb_line(bot, "Snagfin's tabs", "a Donate tab only if one of his takes rows is a gift; never Sell", "tabs %s; my squares %s" % [stabs, _sb_mine(bot)], not stabs.to_lower().contains("sell"))
		r = await _sb_press(bot, "dagger")
		_sb_line(bot, "the dagger clicked on Snagfin's Store", "\"Snagfin takes that back on the Donate tab.\" if it is his gift row, else his refusal; nothing handed over unless he pays", _sb_got(r), not r["moved"] or r["gold"] > 0)
		r = await _sb_press(bot, "fish")
		_sb_line(bot, "the 2 perch clicked on Snagfin's Store", "a sale line with the count (\"Sold 2 perch for ...\"), or his refusal", _sb_got(r), "Sold 2 perch" in str(r["foot"]) or not r["moved"])
		if stabs.to_lower().contains("donate"):
			await _sv_tab(bot, "donate")
			_sv_log(bot, "storeboth Snagfin's Donate tab")
	else:
		_sb_line(bot, "Snagfin's counter", "the store window", "no store window (barter open %s)" % bot.main.barter_panel.is_open(), false)
	await _close_panels(bot)
	bot.log_line("VERIFY storeboth verdict (joined): %d of %d as expected | %s | said %s; told %s; %.0f s" % [_sb.filter(func(l: String) -> bool: return "AS EXPECTED" in l).size(), _sb.size(), " || ".join(_sb),
		bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t0 and str(l["speaker"]) in ["Rolf", "Snagfin"]).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], l["text"]]),
		_l1_told(bot, t0), (bot.now_msec() - t0) / 1000.0])



# --- windcheck (the coordinator, 11-12 15:50): every monster's wind-up on a joined client, beside the server's ------------------

var _wc_rows: Array = []
var _wc_hooked: Dictionary = {}


var _wc_tele: Array = []


func _wc_on_tele(id: int, data: Dictionary) -> void:
	_wc_tele.append([World.tick, id, str(data.get("kind", "")), str(data.get("source", "")), data.get("from_tick"), data.get("lands_tick"), str(data.get("zone", ""))])


func _wc_on_wind(direction: Vector2i, ticks: int, who: String) -> void:
	_wc_rows.append([World.tick, who, ticks, direction])


func _wc_hook_all() -> void:
	for e: GridEntity in World.get_entities():
		var id := e.get_instance_id()
		if not _wc_hooked.has(id) and (e is Monster or e is Player) and e.has_signal("winding"):
			_wc_hooked[id] = str(e.name)
			e.winding.connect(_wc_on_wind.bind(str(e.name)))


func _windcheck(bot: Node) -> void:
	await bot.admin("hour 10")
	bot.log_line("VERIFY windcheck console: %s" % await bot.admin("give Tourbot shield"))
	await bot.seconds(1.5)
	var sh := _slot_exact(bot, "shield")
	if sh >= 0 and sh != Items.LEFT_HAND:
		bot.main.pack_panel.drop(bot.me(), sh, bot.me(), Items.LEFT_HAND)
		await bot.seconds(1.0)
	await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	_wc_hook_all()
	if bot.main.has_signal("telegraph_started") and not bot.main.telegraph_started.is_connected(_wc_on_tele):
		bot.main.telegraph_started.connect(_wc_on_tele)
	var t0: int = bot.now_msec()
	var tick0: int = World.tick
	var fought := 0.0
	var last := t0
	while bot.now_msec() - t0 < 150000 and fought < 70.0 and bot.me() != null and int(bot.me().hp) > 0:
		_wc_hook_all()
		var near: GridEntity = null
		for e: GridEntity in World.get_entities():
			if e is Monster and int(e.get("hp")) > 0 and e.get("peaceable") != true and (near == null or World.distance(e.tile, bot.cell()) < World.distance(near.tile, bot.cell())):
				near = e
		if near != null and World.distance(near.tile, bot.cell()) <= 2:
			fought += (bot.now_msec() - last) / 1000.0
			bot.main.set("_pick_grid", Vector2(near.tile))
			bot.main._raise_off_hand(bot.me())
		elif near != null:
			await bot.walk_to(near.tile, 1, 1.5)
		last = bot.now_msec()
		await bot.seconds(0.25)
	var server: Array = bot.server_lines("winds up").map(func(l: String) -> String: return l.strip_edges())
	bot.log_line("VERIFY windcheck (joined) wind-ups on my client from tick %d: %d %s" % [tick0, _wc_rows.size(), _wc_rows])
	bot.log_line("VERIFY windcheck the server's wind-up lines: %d %s" % [server.size(), server])
	bot.log_line("VERIFY windcheck telegraph messages on my client (Main.telegraph_started): %d %s; my zone %s" % [_wc_tele.size(), _wc_tele, bot.zone()])
	bot.log_line("VERIFY windcheck hooked %d bodies: %s" % [_wc_hooked.size(), _wc_hooked.values()])
	bot.log_line("VERIFY windcheck verdict (joined): telegraphs %d, winding %d, server %d; fought %.0f s; hp %s; in %s" % [_wc_tele.size(), _wc_rows.size(), server.size(), fought, bot.me().get("hp") if bot.me() != null else "-", bot.zone()])



# --- fallcheck (the coordinator, 11-12 16:45): the companion falls and is taken home mid-fight; what her robbers do next ------

func _fallcheck(bot: Node) -> void:
	await bot.admin("hour 10")
	bot.log_line("VERIFY fallcheck console: %s" % await bot.admin("give Tourbot shield"))
	await bot.seconds(1.5)
	var sh := _slot_exact(bot, "shield")
	if sh >= 0 and sh != Items.LEFT_HAND:
		bot.main.pack_panel.drop(bot.me(), sh, bot.me(), Items.LEFT_HAND)
		await bot.seconds(1.0)
	await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	var t0: int = bot.now_msec()
	var fell := func() -> bool: return not bot.server_lines("(companion) to be brought back").is_empty()
	while bot.now_msec() - t0 < 240000 and not fell.call() and bot.me() != null and int(bot.me().hp) > 0 and bot.zone() == "barrow":
		var near: GridEntity = null
		for e: GridEntity in World.get_entities():
			if e is Monster and int(e.get("hp")) > 0 and e.get("peaceable") != true and (near == null or World.distance(e.tile, bot.cell()) < World.distance(near.tile, bot.cell())):
				near = e
		if near != null and World.distance(near.tile, bot.cell()) <= 2:
			bot.main.set("_pick_grid", Vector2(near.tile))
			bot.main._raise_off_hand(bot.me())
		elif near != null:
			await bot.walk_to(near.tile, 1, 1.5)
		await bot.seconds(0.25)
	var fall_line: Array = bot.server_lines("(companion) to be brought back")
	var fall_tick: int = World.tick
	var struck: Array = []
	for l: String in bot.server_lines("[mind] Rhea: ATTACK "):
		var who := l.get_slice("ATTACK ", 1).get_slice(" ", 0)
		if not who in struck:
			struck.append(who)
	bot.log_line("VERIFY fallcheck (joined) Rhea taken home: %s at tick %d, %.0f s in; I'm %s at %s hp %s; robbers she attacked %s" % [not fall_line.is_empty(), fall_tick, (bot.now_msec() - t0) / 1000.0, bot.zone(), bot.cell(), bot.me().get("hp") if bot.me() != null else "-", struck])
	var rows: Dictionary = {}
	var t1: int = bot.now_msec()
	while bot.now_msec() - t1 < 45000 and bot.me() != null and bot.zone() == "barrow":
		for e: GridEntity in World.get_entities():
			if str(e.name) in struck:
				var row := "%s hp %s alert %s" % [e.tile, e.get("hp"), e.get("alert")]
				var list: Array = rows.get(str(e.name), [])
				if list.is_empty() or str(list[-1]).get_slice(": ", 1) != row:
					list.append("t%d: %s" % [World.tick, row])
				rows[str(e.name)] = list
		if int(bot.me().hp) > 0:
			bot.main._raise_off_hand(bot.me())
		await bot.seconds(2.0)
	for who: String in struck:
		var after: Array = bot.server_lines(who).filter(func(l: String) -> bool: return l.begins_with("[tick ") and int(l.get_slice("[tick ", 1).get_slice("]", 0)) >= fall_tick - 5).map(func(l: String) -> String: return l.strip_edges()).slice(0, 12)
		bot.log_line("VERIFY fallcheck %s after her fall, on my client each change: %s; the server's lines: %s" % [who, rows.get(who, ["not seen"]), after])
	var errors: Array = bot.server_lines("SCRIPT ERROR")
	var where: Dictionary = {}
	for l: String in bot.server_lines("   at: "):
		where[l.strip_edges()] = int(where.get(l.strip_edges(), 0)) + 1
	bot.log_line("VERIFY fallcheck verdict (joined): server script errors %d %s; Rhea taken home %s; robbers she attacked %s" % [errors.size(), where if errors.size() > 0 else "", not fall_line.is_empty(), struck])



# --- fightlock (540 amended (1), c29726f18): the way behind the draugr's throne shut while his Hall is held ---------------------

const FL_BEHIND := Vector2i(49, 77)
const FL_TOP := Vector2i(30, 8)
const FL_SHUT := "The way is shut until the fight is done."
var _fl: Array = []


func _fl_line(bot: Node, line: String) -> void:
	bot.log_line("VERIFY fightlock (joined, %s) %s" % [bot.me().name if bot.me() != null else "-", line])
	_fl.append(line)


func _fl_flag(bot: Node, name: String) -> String:
	return bot.out_dir.path_join("fightlock_%s" % name)


func _fl_set(bot: Node, name: String) -> void:
	var f := FileAccess.open(_fl_flag(bot, name), FileAccess.WRITE)
	if f != null:
		f.store_string(str(World.tick))
		f.close()


func _fl_has(bot: Node, name: String) -> bool:
	return FileAccess.file_exists(_fl_flag(bot, name))


## A click on [param cell] as a player clicks it; then [param wait] s; where I am and what I was told since.
func _fl_click(bot: Node, cell: Vector2i, wait: float) -> Dictionary:
	var t0: int = bot.now_msec()
	var zone0: String = bot.zone()
	await bot.click(cell)
	await bot.seconds(wait)
	var told: Array = _l1_told(bot, t0)
	return {"from": zone0, "zone": bot.zone(), "cell": bot.cell(), "told": told, "shut": told.count(FL_SHUT)}


func _fightlock(bot: Node) -> void:
	var me := "Tourbot" if bot.index <= 1 else "Tourbot%d" % bot.index
	await bot.admin("hour 10")
	_fl_line(bot, "console: %s" % await bot.admin("mark %s draugr" % me))
	var t0: int = bot.now_msec()
	if bot.index <= 1:
		_fl_line(bot, "console (a stand-in for the walk down): %s" % await bot.admin("move %s 49 66 barrow_deep" % me))
		await bot.until(func() -> bool: return bot.zone() == "barrow_deep", 30.0)
		await bot.settled()
		var shut: bool = await bot.until(func() -> bool: return not bot.told_since(t0, "door shuts").is_empty(), 20.0)
		_fl_line(bot, "in the Hall at %s: told the door shuts %s %s" % [bot.cell(), shut, _l1_told(bot, t0)])
		_fl_set(bot, "held")
		var r1 := await _fl_click(bot, FL_BEHIND, 5.0)
		_fl_line(bot, "(1) clicked the way behind the throne %s, the Hall held: %s, at %s; \"%s\" told %d time(s) | told %s" % [FL_BEHIND,
			"NOT moved" if r1["zone"] == "barrow_deep" else "MOVED to %s" % r1["zone"], r1["cell"], FL_SHUT, r1["shut"], r1["told"]])
		if r1["zone"] == "barrow_deep":
			var t1: int = bot.now_msec()
			var r2 := await _fl_click(bot, FL_BEHIND, 5.0)
			_fl_line(bot, "(1b) standing on it %s, clicked it again: %s, at %s; told again %d time(s) since %s" % [bot.cell(),
				"NOT moved" if r2["zone"] == "barrow_deep" else "MOVED to %s" % r2["zone"], r2["cell"], bot.told_since(t1, FL_SHUT).size(), _l1_told(bot, t1)])
		await bot.until(func() -> bool: return _fl_has(bot, "top_tried"), 120.0)
		# The Hall let go: out of the lair by the console (the fight's end's stand-in).
		var t2: int = bot.now_msec()
		_fl_line(bot, "console (a stand-in for the fight's end: out of the lair): %s" % await bot.admin("move %s 49 50 barrow_deep" % me))
		var opened: bool = await bot.until(func() -> bool: return not bot.told_since(t2, "door opens").is_empty(), 20.0)
		_fl_line(bot, "out of the lair at %s: told the door opens %s %s" % [bot.cell(), opened, _l1_told(bot, t2)])
		_fl_set(bot, "open")
		await bot.until(func() -> bool: return _fl_has(bot, "top_after"), 120.0)
	else:
		_fl_line(bot, "console (to the First Hall's end): %s" % await bot.admin("move %s 31 10 barrow" % me))
		await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
		await bot.settled()
		await bot.until(func() -> bool: return _fl_has(bot, "held"), 150.0)
		await bot.seconds(2.0)
		var r3 := await _fl_click(bot, FL_TOP, 5.0)
		_fl_line(bot, "(2) clicked the barrow's end %s with the Hall held: %s, at %s; told %s" % [FL_TOP,
			"NOT moved" if r3["zone"] == "barrow" else "MOVED to %s" % r3["zone"], r3["cell"], r3["told"]])
		if r3["zone"] == "barrow":
			await bot.walk_to(Vector2i(31, 10), 0, 20.0)
		else:
			# Taken down into the held Hall (the fault of 11-12): back up by the console, so nobody living is left in the lair.
			_fl_line(bot, "console (back up, so the lair empties): %s" % await bot.admin("move %s 31 10 barrow" % me))
			await bot.until(func() -> bool: return bot.zone() == "barrow", 20.0)
			await bot.settled()
		_fl_set(bot, "top_tried")
		await bot.until(func() -> bool: return _fl_has(bot, "open"), 120.0)
		await bot.seconds(2.0)
		var r4 := await _fl_click(bot, FL_TOP, 8.0)
		_fl_line(bot, "(3) the Hall let go, clicked the barrow's end %s: %s, at %s; told %s" % [FL_TOP,
			"MOVED to %s" % r4["zone"] if r4["zone"] != "barrow" else "NOT moved", r4["cell"], r4["told"]])
		_fl_set(bot, "top_after")
	var errors: Array = bot.server_lines("SCRIPT ERROR")
	bot.log_line("VERIFY fightlock verdict (joined, %s): server script errors %d; %s; the way up behind the throne after a beaten draugr: hosted only (level_test _test_throne_way_held); %.0f s" % [me, errors.size(), " | ".join(_fl), (bot.now_msec() - t0) / 1000.0])



# --- fallwild (the coordinator, 11-12 17:10): the beast struck by Rhea, her fall, what it does next ---------------------------

func _fw_foe() -> GridEntity:
	for e: GridEntity in World.get_entities():
		if str(e.name) == "Foe":
			return e
	return null


func _fallwild(bot: Node) -> void:
	bot.log_line("VERIFY fallwild console: %s" % await bot.admin("give Tourbot shield"))
	await bot.seconds(1.5)
	var sh := _slot_exact(bot, "shield")
	if sh >= 0 and sh != Items.LEFT_HAND:
		bot.main.pack_panel.drop(bot.me(), sh, bot.me(), Items.LEFT_HAND)
		await bot.seconds(1.0)
	var foe0 := _fw_foe()
	var kind := str(foe0.get("kind")) if foe0 != null else "-"
	var den0: Vector2i = foe0.tile if foe0 != null else Vector2i(-1, -1)
	bot.log_line("VERIFY fallwild (joined) the Foe, a %s, at %s (its den); I'm at %s; server %s" % [kind, den0, bot.cell(), bot.server_lines("[test] foe").map(func(l: String) -> String: return l.strip_edges())])
	var t0: int = bot.now_msec()
	var fell := func() -> bool: return not bot.server_lines("(companion) to be brought back").is_empty()
	var topped := 0
	while bot.now_msec() - t0 < 240000 and not fell.call() and bot.me() != null:
		var foe := _fw_foe()
		if foe == null or int(foe.get("hp")) <= 0:
			break
		if int(bot.me().hp) > 0 and int(bot.me().hp) < 10:
			await bot.admin("hp Tourbot 20")
			topped += 1
		if World.distance(foe.tile, bot.cell()) <= 2:
			bot.main.set("_pick_grid", Vector2(foe.tile))
			bot.main._raise_off_hand(bot.me())
		else:
			await bot.walk_to(foe.tile, 2, 1.5)
		await bot.seconds(0.25)
	var fall_tick: int = World.tick
	var foe1 := _fw_foe()
	bot.log_line("VERIFY fallwild (joined) Rhea taken home: %s at tick %d, %.0f s in; the Foe %s; my hp topped up %d times" % [fell.call(), fall_tick, (bot.now_msec() - t0) / 1000.0,
		"at %s hp %s alert %s" % [foe1.tile, foe1.get("hp"), foe1.get("alert")] if foe1 != null else "gone", topped])
	var rows: Array = []
	var t1: int = bot.now_msec()
	while bot.now_msec() - t1 < 45000 and bot.me() != null:
		var foe := _fw_foe()
		var row := "%s hp %s alert %s" % [foe.tile, foe.get("hp"), foe.get("alert")] if foe != null else "gone"
		if rows.is_empty() or str(rows[-1]).get_slice(": ", 1) != row:
			rows.append("t%d: %s" % [World.tick, row])
		if int(bot.me().hp) > 0 and int(bot.me().hp) < 10:
			await bot.admin("hp Tourbot 20")
		if foe != null and World.distance(foe.tile, bot.cell()) <= 2 and int(bot.me().hp) > 0:
			bot.main.set("_pick_grid", Vector2(foe.tile))
			bot.main._raise_off_hand(bot.me())
		await bot.seconds(1.0)
	var after: Array = bot.server_lines("Foe").filter(func(l: String) -> bool: return l.begins_with("[tick ") and int(l.get_slice("[tick ", 1).get_slice("]", 0)) >= fall_tick - 5).map(func(l: String) -> String: return l.strip_edges())
	var hurts: Array = after.filter(func(l: String) -> bool: return "hurt: Player1 loses" in l)
	bot.log_line("VERIFY fallwild the Foe after her fall, on my client each change: %s; its server lines (%d, %d striking me): %s" % [rows, after.size(), hurts.size(), after.slice(0, 14)])
	var errors: Array = bot.server_lines("SCRIPT ERROR")
	var where: Dictionary = {}
	for l: String in bot.server_lines("   at: "):
		where[l.strip_edges()] = int(where.get(l.strip_edges(), 0)) + 1
	bot.log_line("VERIFY fallwild verdict (joined, %s): server script errors %d %s; Rhea taken home %s; after her fall the Foe moved %d times, struck me %d times" % [kind, errors.size(), where if errors.size() > 0 else "", fell.call(), maxi(rows.size() - 1, 0), hurts.size()])



# --- linkpass (physics, 689 amended (11)): a click past a level link goes round it; a click on it goes through ---------------

func _lp_open(c: Vector2i) -> bool:
	return World.is_walkable(c)


## [A, B] for link cell [param l]: a straight line A..l..B, 3 cells each side, every cell open; [] for none.
func _lp_line(l: Vector2i) -> Array:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
		for sgn: int in [1, -1]:
			var dd := d * sgn
			var ok := true
			for k in range(1, 4):
				if not _lp_open(l - dd * k) or not _lp_open(l + dd * k):
					ok = false
			if ok:
				return [l - dd * 3, l + dd * 3]
	return []


func _lp_back(bot: Node, a: Vector2i) -> void:
	if bot.zone() != "wilds":
		await bot.admin("move Tourbot %d %d wilds" % [a.x, a.y])
		await bot.until(func() -> bool: return bot.zone() == "wilds", 20.0)
		await bot.settled()
	else:
		await bot.admin("move Tourbot %d %d" % [a.x, a.y])
	await bot.until(func() -> bool: return bot.cell() == a, 6.0)
	await bot.seconds(1.0)


func _linkpass(bot: Node) -> void:
	await bot.admin("hour 10")
	await bot.settled()
	var start: Vector2i = bot.cell()
	var links: Array = []
	for link: Dictionary in bot.main.level.get("links", []):
		var at: Variant = link.get("tile", link.get("at"))
		var cell := Vector2i(at) if at is Vector2i else (Vector2i(int(at[0]), int(at[1])) if at is Array else Vector2i(-1, -1))
		if cell.x < 0 or str(link.get("sealed", "")) != "":
			continue
		links.append([World.distance(cell, start), cell, str(link.get("to_map", ""))])
	links.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) < int(y[0]))
	bot.log_line("VERIFY linkpass (joined) links in the wilds, nearest first: %d %s" % [links.size(), links.slice(0, 12).map(func(x: Array) -> String: return "%s->%s" % [x[1], x[2]])])
	var rows: Array = []
	var tried := 0
	for x: Array in links:
		if tried >= 8:
			break
		var l: Vector2i = x[1]
		var ab := _lp_line(l)
		if ab.is_empty():
			continue
		tried += 1
		var a: Vector2i = ab[0]
		var b: Vector2i = ab[1]
		await _lp_back(bot, a)
		var stood := false
		var t0: int = bot.now_msec()
		await bot.click(b)
		while bot.now_msec() - t0 < 8000 and bot.zone() == "wilds" and World.distance(bot.cell(), b) > 0:
			if bot.cell() == l:
				stood = true
			await bot.seconds(0.1)
		var past := "%s at %s%s" % ["STAYED" if bot.zone() == "wilds" else "TAKEN THROUGH to %s" % bot.zone(), bot.cell(), ", stood on the link" if stood else ""]
		await _lp_back(bot, a)
		await bot.click(l)
		await bot.until(func() -> bool: return bot.zone() != "wilds", 8.0)
		var on := "through to %s" % bot.zone() if bot.zone() != "wilds" else "NOT through (at %s)" % bot.cell()
		var row := "link %s->%s: from %s click past to %s: %s; click on it: %s" % [l, x[2], a, b, past, on]
		rows.append(row)
		bot.log_line("VERIFY linkpass (joined) %s" % row)
	# physics' spots (a file of "ax,ay bx,by" lines, its scan of 11-12): a click from A to B as a player makes it.
	var extra_path := "C:/Users/jequi/AppData/Local/Temp/claude/189bad5ff46f8d67/c3692577-6e53-4804-a31e-08bbae9a3f89/scratchpad/linkpass_extra.txt"
	if FileAccess.file_exists(extra_path):
		for line: String in FileAccess.get_file_as_string(extra_path).split("
", false):
			var parts := line.strip_edges().split(" ", false)
			if parts.size() < 2:
				continue
			var a := Vector2i(int(parts[0].get_slice(",", 0)), int(parts[0].get_slice(",", 1)))
			var b := Vector2i(int(parts[1].get_slice(",", 0)), int(parts[1].get_slice(",", 1)))
			# A clean start (physics 11-13): stood on A a second, both on the server's word and my client's, else moved again (twice).
			var tries := 0
			while tries < 3:
				await _lp_back(bot, a)
				await bot.seconds(1.0)
				if bot.cell() == a and bot.me().tile == a:
					break
				tries += 1
			var from: Vector2i = bot.cell()
			var t0: int = bot.now_msec()
			var cells: Array = []
			await bot.click(b)
			while bot.now_msec() - t0 < 10000 and bot.zone() == "wilds" and bot.cell() != b:
				if cells.is_empty() or cells[-1] != bot.cell():
					cells.append(bot.cell())
				await bot.seconds(0.1)
			var row := "physics' spot %s to %s: %s at %s; started at %s%s; walked %s" % [a, b, "STAYED" if bot.zone() == "wilds" else "TAKEN THROUGH to %s" % bot.zone(), bot.cell(), from,
				"" if from == a else " (NOT A CLEAN START)", cells]
			rows.append(row)
			bot.log_line("VERIFY linkpass (joined) %s" % row)
	await _lp_back(bot, start)
	var cut: int = rows.filter(func(r: String) -> bool: return "TAKEN THROUGH" in r).size()
	var on_ok: int = rows.filter(func(r: String) -> bool: return "click on it: through" in r).size()
	bot.log_line("VERIFY linkpass verdict (joined): server script errors %d; %d links tried; clicked past: taken through %d; clicked on: through %d of %d | %s" % [bot.server_lines("SCRIPT ERROR").size(), rows.size(), cut, on_ok, rows.size(), " || ".join(rows)])



# --- hudplace (ui-design, 894): the HUD corner's place name on a joined client ------------------------------------------------

func _hp_read(bot: Node) -> String:
	var c: Node = bot.get_node_or_null("/root/Main/HUD/Compass")
	if c == null:
		return "(no /root/Main/HUD/Compass)"
	var label: Variant = c.get("_place")
	var text := str((label as Label).text) if label is Label else "-"
	var variant := str((label as Control).theme_type_variation) if label is Control else "-"
	return "place \"%s\", label \"%s\", type %s" % [c.get("place"), text, variant]


func _hudplace(bot: Node) -> void:
	await bot.admin("hour 10")
	var rows: Array = []
	bot.log_line("VERIFY hudplace console: %s" % await bot.admin("move Tourbot 199 211 wilds"))
	await bot.until(func() -> bool: return bot.cell() == Vector2i(199, 211), 10.0)
	await bot.seconds(2.0)
	rows.append("(1) the square at %s in %s: %s | want \"Umbrage\"" % [bot.cell(), bot.zone(), _hp_read(bot)])
	bot.log_line("VERIFY hudplace console: %s" % await bot.admin("zone move Tourbot umbrage_tavern"))
	await bot.until(func() -> bool: return bot.zone() == "umbrage_tavern", 20.0)
	await bot.settled()
	await bot.seconds(2.0)
	rows.append("(2) the Mughouse at %s in %s: %s | want its room (\"Common room\")" % [bot.cell(), bot.zone(), _hp_read(bot)])
	bot.log_line("VERIFY hudplace console: %s" % await bot.admin("move Tourbot 199 178 wilds"))
	await bot.until(func() -> bool: return bot.zone() == "wilds", 20.0)
	await bot.settled()
	await bot.seconds(2.0)
	rows.append("(3) north of the town at %s in %s: %s | want \"The Wilds\"" % [bot.cell(), bot.zone(), _hp_read(bot)])
	var seen: Array = []
	var last := ""
	var t0: int = bot.now_msec()
	bot.main.set("_pick_grid", Vector2(199, 192))
	await bot.click(Vector2i(199, 192))
	while bot.now_msec() - t0 < 25000 and bot.cell().y < 192:
		var now := _hp_read(bot)
		if now != last:
			seen.append("%s: %s" % [bot.cell(), now])
			last = now
		await bot.seconds(0.25)
	await bot.seconds(1.0)
	seen.append("%s: %s" % [bot.cell(), _hp_read(bot)])
	rows.append("(3b) walked back in, each change: %s | want \"The Wilds\" then \"Umbrage\" at the rect's edge (y 185)" % [seen])
	for r: String in rows:
		bot.log_line("VERIFY hudplace (joined) %s" % r)
	bot.log_line("VERIFY hudplace verdict (joined): server script errors %d | %s" % [bot.server_lines("SCRIPT ERROR").size(), " || ".join(rows)])



# --- dusk882 (environment's 882): the dark at the end of civil twilight, client beside server ------------------------------

## Extra client values environment names: [node path, property].
const ENV_READS: Array = []


func _dk_client(bot: Node) -> String:
	var now := DayNight.now()
	var day := DayNight.daylight(now)
	var extra: Array = []
	for r: Array in ENV_READS:
		var n: Node = bot.get_node_or_null(NodePath(str(r[0])))
		extra.append("%s.%s=%s" % [r[0], r[1], n.get(str(r[1])) if n != null else "(no node)"])
	return "client hour %.2f sun %.1f deg daylight %.3f light %.3f dark %s%s" % [DayNight.hour(now), DayNight.elevation(now), day, DayNight.light, day < DayNight.DARK_LIGHT, (" " + str(extra)) if not extra.is_empty() else ""]


func _dusk882(bot: Node) -> void:
	bot.log_line("VERIFY dusk882 console: %s" % await bot.admin("season summer"))
	bot.log_line("VERIFY dusk882 console: %s" % await bot.admin("move Tourbot 199 211 wilds"))
	await bot.seconds(2.0)
	var rows: Array = []
	for hour: String in ["19.5", "20.25"]:
		bot.log_line("VERIFY dusk882 console: hour %s -> %s" % [hour, await bot.admin("hour %s" % hour)])
		await bot.seconds(2.0)
		for k in 3:
			var client := _dk_client(bot)
			var server: String = await bot.admin("hour")
			var sday := float(server.get_slice("daylight ", 1)) if "daylight " in server else -1.0
			var cday := DayNight.daylight(DayNight.now())
			var row := "set %s, reading %d at %s: %s | server \"%s\" (dark %s) | agree on dark %s" % [hour, k + 1, bot.cell(), client, server, sday < DayNight.DARK_LIGHT,
				(cday < DayNight.DARK_LIGHT) == (sday < DayNight.DARK_LIGHT)]
			rows.append(row)
			bot.log_line("VERIFY dusk882 (joined) %s" % row)
			await bot.seconds(2.0)
	bot.log_line("VERIFY dusk882 verdict (joined): server script errors %d; DARK_LIGHT %.2f; want not dark at 19:30, dark at 20:15, agreeing | %s" % [bot.server_lines("SCRIPT ERROR").size(), DayNight.DARK_LIGHT, " || ".join(rows)])



# --- greypack (806 amended (20)): the old grey and its escort after the one who struck it leaves or falls --------------------

var GP_DEN := Vector2i(17, 5)
var GP_NEAR := Vector2i(14, 8)
var GP_WATCH := Vector2i(5, 19)
var _gp_zone := "grey_den"
var _gp_prefix := "Apex_old_wolf"
var _gp_tag := "greypack"
var _gp: Array = []


func _gp_line(bot: Node, line: String) -> void:
	bot.log_line("VERIFY %s (joined, %s) %s" % [_gp_tag, bot.me().name if bot.me() != null else "-", line])
	_gp.append(line)


func _gp_flag(bot: Node, name: String) -> String:
	return bot.out_dir.path_join("%s_%s" % [_gp_tag, name])


func _gp_set(bot: Node, name: String) -> void:
	var f := FileAccess.open(_gp_flag(bot, name), FileAccess.WRITE)
	if f != null:
		f.store_string(str(World.tick))
		f.close()


func _gp_has(bot: Node, name: String) -> bool:
	return FileAccess.file_exists(_gp_flag(bot, name))


func _gp_pack() -> Array:
	var out: Array = []
	for e: GridEntity in World.get_entities():
		if str(e.name).begins_with(_gp_prefix):  # Apex lays Apex_old_wolf and its escort Apex_old_wolf_escort_<n>
			out.append(e)
	out.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return str(a.name) < str(b.name))
	return out


func _gp_grey() -> GridEntity:
	for e: GridEntity in _gp_pack():
		if str(e.name) == _gp_prefix:
			return e
	return null


func _gp_now() -> String:
	return ", ".join(_gp_pack().map(func(e: GridEntity) -> String: return "%s %s hp %s" % [e.name, e.tile, e.get("hp")]))


## [param seconds] s of the pack on my client: each change, then each one's moves and the grey's last distance from its den.
func _gp_watch(bot: Node, seconds: float) -> String:
	var rows: Array = []
	var moves: Dictionary = {}
	var last: Dictionary = {}
	var t0: int = bot.now_msec()
	var g0 := _gp_grey()
	var d0 := World.distance(g0.tile, GP_DEN) if g0 != null else -1
	var home_s := -1.0
	while bot.now_msec() - t0 < int(seconds * 1000.0) and bot.me() != null:
		var g := _gp_grey()
		var at_den: bool = g != null and World.distance(g.tile, GP_DEN) <= 1
		if at_den and home_s < 0.0:
			home_s = (bot.now_msec() - t0) / 1000.0
		elif not at_den:
			home_s = -1.0  # Passing by its den is not home: it stays there.
		if home_s >= 0.0 and (bot.now_msec() - t0) / 1000.0 > home_s + 12.0:
			break  # Home, and 12 s there.
		var now := _gp_now()
		if rows.is_empty() or str(rows[-1]).get_slice(": ", 1) != now:
			rows.append("t%d: %s" % [World.tick, now])
		for e: GridEntity in _gp_pack():
			if last.has(e.name) and last[e.name] != e.tile:
				moves[str(e.name)] = int(moves.get(str(e.name), 0)) + 1
			last[e.name] = e.tile
		if int(bot.me().hp) > 0 and int(bot.me().hp) < 10:
			await bot.admin("hp %s 20" % bot.me().name)
		await bot.seconds(0.5)
	var grey := _gp_grey()
	var home := "HOME (within 1 of its den %s, and stayed 12 s) %.1f s after, from %d off" % [GP_DEN, home_s, d0] if home_s >= 0.0 else "NOT home to stay in %.0f s (from %d off)" % [seconds, d0]
	return "%s; moves %s; the grey %s; each change %s" % [home, moves, "at %s, %d from its den %s" % [grey.tile, World.distance(grey.tile, GP_DEN), GP_DEN] if grey != null else "not seen", rows.slice(0, 30)]


func _gp_strike(bot: Node, seconds: float) -> String:
	await bot.until(func() -> bool: return _gp_grey() != null, 15.0)  # The pack reaches my client a moment after I arrive (wolfB (1), 19:43).
	var grey := _gp_grey()
	if grey == null:
		return "no grey seen (%s)" % _gp_now()
	var hp0 := int(grey.get("hp"))
	var r: String = await bot.fight(grey, seconds, 0.0, 1.0)
	return "fought the grey %s s: %s, its hp %d -> %s; the pack %s" % [seconds, r, hp0, grey.get("hp") if is_instance_valid(grey) else "?", _gp_now()]


func _greypack(bot: Node) -> void:
	var me := "Tourbot" if bot.index <= 1 else "Tourbot%d" % bot.index
	await bot.admin("hour 10")
	var t0: int = bot.now_msec()
	if bot.index <= 1:
		_gp_line(bot, "console: %s" % await bot.admin("move %s %d %d %s" % [me, GP_NEAR.x, GP_NEAR.y, _gp_zone]))
		await bot.until(func() -> bool: return bot.zone() == _gp_zone, 30.0)
		await bot.settled()
		await bot.until(func() -> bool: return _gp_has(bot, "watching"), 90.0)
		_gp_line(bot, "in the den at %s; the pack %s" % [bot.cell(), _gp_now()])
		_gp_line(bot, "(1) %s" % await _gp_strike(bot, 8.0))
		_gp_line(bot, "(1) leaving by console: %s" % await bot.admin("move %s 199 211 wilds" % me))
		_gp_set(bot, "left")
		await bot.until(func() -> bool: return _gp_has(bot, "watched1"), 120.0)
		_gp_line(bot, "back by console: %s" % await bot.admin("move %s %d %d %s" % [me, GP_NEAR.x, GP_NEAR.y, _gp_zone]))
		await bot.until(func() -> bool: return bot.zone() == _gp_zone, 30.0)
		await bot.settled()
		_gp_line(bot, "(2) %s" % await _gp_strike(bot, 8.0))
		_gp_line(bot, "(2) to fall: %s" % await bot.admin("hp %s 1" % me))
		var fell: bool = await bot.until(func() -> bool: return bot.me() == null or int(bot.me().hp) <= 0 or bot.zone() != "grey_den", 60.0)
		_gp_line(bot, "(2) fell %s (zone %s, hp %s)" % [fell, bot.zone(), bot.me().hp if bot.me() != null else "-"])
		_gp_set(bot, "fell")
		await bot.until(func() -> bool: return _gp_has(bot, "watched2"), 120.0)
	else:
		_gp_line(bot, "console (the watcher, at the den's door): %s" % await bot.admin("move %s %d %d %s" % [me, GP_WATCH.x, GP_WATCH.y, _gp_zone]))
		await bot.until(func() -> bool: return bot.zone() == _gp_zone, 30.0)
		await bot.settled()
		_gp_line(bot, "watching from %s; the pack %s" % [bot.cell(), _gp_now()])
		_gp_set(bot, "watching")
		await bot.until(func() -> bool: return _gp_has(bot, "left"), 120.0)
		_gp_line(bot, "(1) after the striker left: %s" % await _gp_watch(bot, 100.0))
		_gp_set(bot, "watched1")
		await bot.until(func() -> bool: return _gp_has(bot, "fell"), 150.0)
		_gp_line(bot, "(2) after the striker fell: %s" % await _gp_watch(bot, 100.0))
		_gp_set(bot, "watched2")
	var errors: Array = bot.server_lines("SCRIPT ERROR")
	var where: Dictionary = {}
	for l: String in bot.server_lines("   at: "):
		where[l.strip_edges()] = int(where.get(l.strip_edges(), 0)) + 1
	bot.log_line("VERIFY " + _gp_tag + " verdict (joined, %s): server script errors %d %s; %s; %.0f s" % [me, errors.size(), where if errors.size() > 0 else "", " | ".join(_gp), (bot.now_msec() - t0) / 1000.0])



# --- smoke710 (environment, 710 amended (1)): Umbrage's chimney smoke at night, stills from a joined client --------------------

func _smoke710(bot: Node) -> void:
	bot.log_line("VERIFY smoke710 console: %s" % await bot.admin("season summer"))
	bot.log_line("VERIFY smoke710 console: %s" % await bot.admin("move Tourbot 204 200 wilds"))
	await bot.until(func() -> bool: return bot.cell() == Vector2i(204, 200), 10.0)
	var shots: Array = []
	for hour: String in ["21.25", "21.67"]:
		bot.log_line("VERIFY smoke710 console: hour %s -> %s" % [hour, await bot.admin("hour %s" % hour)])
		await bot.seconds(4.0)
		var yaws: Array = [NAN, 0.0, 90.0, 180.0, 270.0] if hour == "21.25" else [NAN]
		for yaw: float in yaws:
			var name := "smoke_%s_%s" % [hour.replace(".", "_"), "here" if is_nan(yaw) else str(int(yaw))]
			var path: String = await bot.still(name, yaw, true)
			shots.append("%s %s" % [name, path.get_file() if path != "" else "(none)"])
	var now := DayNight.now()
	bot.log_line("VERIFY smoke710 verdict (joined): server script errors %d; at %s in %s, hour %.2f, sun %.1f deg, light %.3f; stills %s" % [bot.server_lines("SCRIPT ERROR").size(),
		bot.cell(), bot.zone(), DayNight.hour(now), DayNight.elevation(now), DayNight.light, shots])



# --- dgB1..3 (dungeon's B, d107daa0f): the niche and its candles, the dead's door, the Hall-ahead line, the lit way -----------

const DG_DEAD := "The dead bar the way."
const DG_AHEAD := "Beyond this door waits one who wants back the gold stolen from this place."
var _dg: Array = []


func _dg_line(bot: Node, sec: String, line: String) -> void:
	bot.log_line("VERIFY %s (joined) %s" % [sec, line])
	_dg.append(line)


func _dg_verdict(bot: Node, sec: String) -> void:
	var where: Dictionary = {}
	for l: String in bot.server_lines("   at: "):
		where[l.strip_edges()] = int(where.get(l.strip_edges(), 0)) + 1
	bot.log_line("VERIFY %s verdict (joined): server script errors %d %s | %s" % [sec, bot.server_lines("SCRIPT ERROR").size(), where if not where.is_empty() else "", " | ".join(_dg)])


## [param dir] as a step from a cell to a neighbour: the PRESS_KEYS key nearest it.
func _dg_dir(from: Vector2i, to: Vector2i) -> Vector2i:
	var d := to - from
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))


func _dg_zone(bot: Node, zone: String, at: Vector2i) -> void:
	await bot.admin("move Tourbot %d %d %s" % [at.x, at.y, zone])
	await bot.until(func() -> bool: return bot.zone() == zone, 30.0)
	await bot.settled()


func _dgb1(bot: Node) -> void:
	await bot.admin("hour 10")
	await _dg_zone(bot, "barrow", Vector2i(30, 10))
	var hidden: Dictionary = World.hidden_niche()
	_dg_line(bot, "dgB1", "in %s at %s; the hidden niche (the level's row, steering this walk) %s" % [bot.zone(), bot.cell(), JSON.stringify(hidden)])
	var candles: Array = []
	await bot.until(func() -> bool: return not (bot.main.get("_terrain") as Dictionary).is_empty(), 15.0)
	var drawn: Dictionary = bot.main.get("_terrain")  # The zone terrain my client was sent (Main._terrain, what client3d draws), decor and all; headless has no client3d (dgB1 20:03).
	for row: Variant in drawn.get("decor", []):
		if str(row).contains("candle_draft"):
			candles.append(row)
	var key: Vector3i = hidden.get("edge", Vector3i(-1, -1, -1))
	var cells: Array = Terrain.edge_cells(key) if hidden.has("edge") else []
	_dg_line(bot, "dgB1", "candle_draft decor rows my client draws: %d %s; the niche's cells %s | want one, in the hidden niche" % [candles.size(), str(candles).left(400), cells])
	if hidden.is_empty():
		_dgb_end(bot, "dgB1")
		return
	var stand: Vector2i = hidden["cell"]
	var other: Vector2i = cells[1] if cells[0] == stand else cells[0]
	var dir := _dg_dir(stand, other)
	await bot.walk_to(stand, 0, 40.0)
	var t0: int = bot.now_msec()
	await _hold_keys(bot, PRESS_KEYS[dir], 1.0)
	await bot.seconds(1.0)
	await _hold_keys(bot, PRESS_KEYS[dir], 1.0)
	await bot.seconds(1.0)
	var told0: Array = _l1_told(bot, t0)
	_dg_line(bot, "dgB1", "(a) the way not revealed: pressed the hidden niche twice from %s toward %s: told %s; \"Only the dead lie here.\" %d time(s) | want once" % [stand, dir, told0,
		told0.count("Only the dead lie here.")])
	_dg_line(bot, "dgB1", "console: %s" % await bot.admin("mark Tourbot barrow_quest"))
	await bot.seconds(1.0)
	await bot.walk_to(stand, 0, 20.0)
	var t1: int = bot.now_msec()
	await _hold_keys(bot, PRESS_KEYS[dir], 1.0)
	await bot.seconds(1.5)
	var door: Door = World.door_on(key)
	var told1: Array = _l1_told(bot, t1)
	_dg_line(bot, "dgB1", "(b) marked barrow_quest, pressed again: told %s; its door open %s | want \"The slab swings aside: a stair goes down into the dark.\" and open" % [told1,
		door.open if door != null else "(no door on my client)"])
	_dgb_end(bot, "dgB1")


func _dgb_end(bot: Node, sec: String) -> void:
	_dg_verdict(bot, sec)


## The Hall's door held by the dead, as my client has it: [door, outer cell, inner cell] or [].
func _dg_hall_door() -> Array:
	for door: Door in World.get_doors():
		if str(door.get("lock")) == "ossuary_dead":
			var cells := Terrain.edge_cells(door.key)
			return [door, cells[0], cells[1]]
	return []


func _dgb2(bot: Node) -> void:
	await bot.admin("hour 10")
	await bot.admin("zone move Tourbot barrow_deep")
	await bot.until(func() -> bool: return bot.zone() == "barrow_deep", 30.0)
	await bot.settled()
	var start: Vector2i = bot.cell()
	# The torches as my client lights them (Main._terrain, client3d; dungeon 11-12: zone.torches is a parked copy).
	await bot.until(func() -> bool: return not Array((bot.main.get("_terrain") as Dictionary).get("torches", [])).is_empty(), 15.0)
	var torches: Array = Array((bot.main.get("_terrain") as Dictionary).get("torches", []))
	var by_dist := torches.duplicate()
	by_dist.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return World.distance(a, start) < World.distance(b, start))
	# The dead seal the Hall door from the draugr's first think (within 60 of a player, dungeon): moved within 40 of him first.
	var draugr_at := Vector2i(49, 75)
	for e: GridEntity in World.get_entities():
		if e is Draugr:
			draugr_at = e.tile
	_dg_line(bot, "dgB2", "console (within 40 of the draugr at %s, so he thinks): %s" % [draugr_at, await bot.admin("move Tourbot %d %d barrow_deep" % [draugr_at.x, maxi(draugr_at.y - 40, start.y)])])
	await bot.settled()
	await bot.until(func() -> bool: return not _dg_hall_door().is_empty(), 15.0)
	var hd := _dg_hall_door()
	var hall_at: Vector2i = hd[1] if not hd.is_empty() else Vector2i(-1, -1)
	_dg_line(bot, "dgB2", "in barrow_deep at %s (the way in); torch cells on my client: %d, nearest first %s; the Hall's held door %s" % [start, torches.size(), by_dist.slice(0, 24),
		"at %s/%s, lock %s" % [hd[1], hd[2], hd[0].get("lock")] if not hd.is_empty() else "not found (no door with lock ossuary_dead)"])
	if not hd.is_empty():
		var far := 0
		for c: Vector2i in torches:
			far += 1 if World.distance(c, start) + World.distance(c, hall_at) <= World.distance(start, hall_at) + 12 else 0
		_dg_line(bot, "dgB2", "torches within 12 cells of the straight run from the way in to the Hall door: %d of %d" % [far, torches.size()])
	if hd.is_empty():
		_dg_verdict(bot, "dgB2")
		return
	# Its outer cell: the one I can stand on (the inner is the lair's side).
	var outer: Vector2i = hd[1] if World.is_walkable(hd[1]) and World.distance(hd[1], start) <= World.distance(hd[2], start) else hd[2]
	var inner: Vector2i = hd[2] if outer == hd[1] else hd[1]
	var walked: bool = await bot.walk_to(outer, 0, 120.0)
	var dir := _dg_dir(outer, inner)
	var t0: int = bot.now_msec()
	await _hold_keys(bot, PRESS_KEYS[dir], 3.0)
	var n1: int = bot.told_since(t0, DG_DEAD).size()
	await _hold_keys(bot, PRESS_KEYS[dir], 4.0)
	var n2: int = bot.told_since(t0, DG_DEAD).size()
	await bot.seconds(4.0)
	var t2: int = bot.now_msec()
	await _hold_keys(bot, PRESS_KEYS[dir], 2.0)
	await bot.seconds(0.5)
	var n3: int = bot.told_since(t2, DG_DEAD).size()
	_dg_line(bot, "dgB2", "the held door, walked into from %s (walked there %s, at %s): 3 s -> \"%s\" %d; 4 s more (within 10 s) -> %d in all; after %.0f s, 2 s more -> %d more | want 1, 1, 1; told in all %s" % [outer,
		walked, bot.cell(), DG_DEAD, n1, n2, (t2 - t0) / 1000.0, n3, _l1_told(bot, t0)])
	_dg_verdict(bot, "dgB2")


func _dg_dead() -> Array:
	var out: Array = []
	for e: GridEntity in World.get_entities():
		if e is Monster and str(e.name).begins_with("Skeleton") and e.spawned and int(e.get("hp")) > 0:
			out.append(e)
	return out


func _dgb3(bot: Node) -> void:
	await bot.admin("hour 10")
	await bot.admin("zone move Tourbot barrow_deep")
	await bot.until(func() -> bool: return bot.zone() == "barrow_deep", 30.0)
	await bot.settled()
	_dg_line(bot, "dgB3", "console: %s" % await bot.admin("give Tourbot sword"))
	await bot.seconds(1.5)
	var sw := _slot_exact(bot, "sword")
	if sw >= 0 and sw != Items.RIGHT_HAND:
		bot.main.pack_panel.drop(bot.me(), sw, bot.me(), Items.RIGHT_HAND)
		await bot.seconds(1.0)
	var t0: int = bot.now_msec()
	var fights: Array = []
	while bot.now_msec() - t0 < 360000 and bot.zone() == "barrow_deep":
		var dead := _dg_dead()
		if dead.is_empty():
			break
		dead.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return World.distance(a.tile, bot.cell()) < World.distance(b.tile, bot.cell()))
		if int(bot.me().hp) < 12:
			await bot.admin("hp Tourbot 30")
		var foe_name := str(dead[0].name)  # Read before the fight: the client frees it when it falls out of sight (dgB3 19:50).
		var r: String = await bot.fight(dead[0], 30.0, 0.0, 1.0)
		fights.append("%s %s" % [foe_name, r])
		if int(bot.me().hp) <= 0:
			await bot.admin("hp Tourbot 30")
	var left := _dg_dead()
	var hd := _dg_hall_door()
	_dg_line(bot, "dgB3", "the Ossuary's dead fought %.0f s: %s; standing still %d %s; the Hall's door now %s" % [(bot.now_msec() - t0) / 1000.0, fights, left.size(),
		left.map(func(e: GridEntity) -> String: return "%s %s" % [e.name, e.tile]), "still held by the dead" if not hd.is_empty() else "not held by the dead"])
	if not left.is_empty():
		_dg_line(bot, "dgB3", "the Hall-ahead line not tried: the dead still stand")
		await _dg_offers(bot)
		return
	# The Hall's doors: the zone's doors straddling the draugr's lair (the client has no lair rect: the door nearest the seated draugr).
	var draugr: GridEntity = null
	for e: GridEntity in World.get_entities():
		if e is Draugr:
			draugr = e
	var best: Array = []
	for door: Door in World.get_doors():
		var c := Terrain.edge_cells(door.key)
		if draugr != null and (best.is_empty() or World.distance(c[0], draugr.tile) < World.distance(best[1], draugr.tile)):
			best = [door, c[0], c[1]]
	if best.is_empty():
		_dg_line(bot, "dgB3", "no Hall door found on my client")
		_dg_verdict(bot, "dgB3")
		return
	var a: Vector2i = best[1]
	var b: Vector2i = best[2]
	var outer: Vector2i = a if World.distance(a, draugr.tile) > World.distance(b, draugr.tile) else b
	var away: Vector2i = outer + (outer - (b if outer == a else a)) * 4
	await bot.walk_to(away, 1, 90.0)
	var t1: int = bot.now_msec()
	await bot.walk_to(outer, 0, 30.0)
	await bot.seconds(2.0)
	var n1: int = bot.told_since(t1, DG_AHEAD).size()
	await bot.walk_to(away, 1, 20.0)
	await bot.walk_to(outer, 0, 20.0)
	await bot.seconds(2.0)
	var n2: int = bot.told_since(t1, DG_AHEAD).size()
	_dg_line(bot, "dgB3", "the Hall door at %s/%s (nearest the draugr, %s %s, lock \"%s\", open %s); stepped on its outer cell %s: the Hall-ahead line %d; off and on again: %d in all | want 1, 1; told %s" % [a, b,
		draugr.name if draugr != null else "-", draugr.get("state") if draugr != null else "-", best[0].get("lock"), best[0].open, outer, n1, n2, _l1_told(bot, t1)])
	await _dg_offers(bot)



const DG_POOR := "You carry too little: bring more, or stay and face me."


## His window's offers as my client receives them, on a click on him seated: [{id, words}] (empty: none came in 10 s).
func _dg_open(bot: Node, draugr: GridEntity) -> Array:
	var got: Array = []
	var hook := func(kind: String, data: Dictionary) -> void:
		if kind == "offers":
			got.append(data)
	Net.message_received.connect(hook)
	await bot.walk_to(draugr.tile, 2, 30.0)
	await bot.click(draugr.tile)
	await bot.until(func() -> bool: return not got.is_empty(), 10.0)
	Net.message_received.disconnect(hook)
	var rows: Array = []
	for d: Dictionary in got:
		for o: Variant in d.get("offers", []):
			if o is Dictionary:
				rows.append({"id": str(o.get("id", "")), "words": str(o.get("words", o.get("title", "")))})
	bot.key(KEY_ESCAPE)
	await bot.seconds(1.0)
	return rows


func _dg_offers(bot: Node) -> void:
	_dg_line(bot, "dgB3", "console: %s" % await bot.admin("gold Tourbot 0"))
	_dg_line(bot, "dgB3", "console (into the Hall): %s" % await bot.admin("move Tourbot 49 66 barrow_deep"))
	await bot.settled()
	await bot.seconds(2.0)
	var draugr: GridEntity = null
	for e: GridEntity in World.get_entities():
		if e is Draugr:
			draugr = e
	if draugr == null:
		_dg_line(bot, "dgB3", "no draugr seen on my client at %s" % bot.cell())
		_dg_line(bot, "dgB3", "the unpaid win (the knight's remains at no tier): hosted only (level_test)")
		_dg_verdict(bot, "dgB3")
		return
	var poor := await _dg_open(bot, draugr)
	var first: Dictionary = poor[0] if not poor.is_empty() else {}
	_dg_line(bot, "dgB3", "purse %d, clicked the draugr (%s) from %s: his offers %s | want the first \"deal:<id>:refuse\" ending \"%s\": %s" % [int(bot.main.gold), draugr.get("state"), bot.cell(),
		poor.map(func(r: Dictionary) -> String: return "%s \"%s\"" % [r["id"], str(r["words"]).left(160)]), DG_POOR,
		"YES" if not first.is_empty() and ":refuse" in str(first["id"]) and str(first["words"]).ends_with(DG_POOR) else "NO"])
	_dg_line(bot, "dgB3", "console: %s" % await bot.admin("gold Tourbot 500"))
	await bot.seconds(2.0)
	var rich := await _dg_open(bot, draugr)
	_dg_line(bot, "dgB3", "purse %d, clicked him again: his offers %s | want no \"%s\": %s" % [int(bot.main.gold), rich.map(func(r: Dictionary) -> String: return "%s \"%s\"" % [r["id"], str(r["words"]).left(160)]),
		DG_POOR, "none" if not rich.any(func(r: Dictionary) -> bool: return DG_POOR in str(r["words"])) else "STILL THERE"])
	_dg_line(bot, "dgB3", "the unpaid win (the knight's remains at no tier): hosted only (level_test)")
	_dg_verdict(bot, "dgB3")



# --- pondrod (803 amended (11)): a fresh companion's first want the pond; given a rod, she leads to water and fishes ------------

func _pr_mind(bot: Node, from_tick: int) -> Array:
	var out: Array = []
	for line: String in FileAccess.get_file_as_string(bot.out_dir.path_join("mind.log")).split("\n", false):
		var row: Variant = JSON.parse_string(line)
		if row is Dictionary and str(row.get("companion", "")) == "Rhea" and int(row.get("tick", 0)) >= from_tick:
			var prompt := str(row.get("prompt", ""))
			var focus := prompt.get_slice("focus", 1).left(160) if "focus" in prompt else ""
			out.append("t%s %s %s %s%s%s" % [row.get("tick"), row.get("kind"), row.get("trigger", ""), row.get("outcome", ""), (" say \"%s\"" % row["say"]) if row.has("say") else "",
				(" focus " + focus) if focus != "" else (" (pond/fish in prompt)" if "pond" in prompt.to_lower() or "fish" in prompt.to_lower() else "")])
	return out


var _pr_wait := 40.0  # pondearly: 6 s (companions, after 803 amended (12): the pond want from her first tick, so an early ask leads too).


func _pondrod(bot: Node) -> void:
	await bot.admin("hour 9")
	var t0: int = bot.now_msec()
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	var tick0: int = World.tick
	bot.log_line("VERIFY pondrod (joined) start at %s; companion %s, her slots %s" % [bot.cell(), bot.label(pet) if pet != null else "none", Array(pet.slots) if pet != null else []])
	await bot.seconds(_pr_wait)  # Her want is first picked at the world tick's tend (tick 300); asked before it she has none and says "We'd need a pond." (pond 3, 19:30). The want itself is not looked for (a scripted mind gets no quiet moments).
	var quiet: Array = _l1_her_lines(bot, pet, t0)
	bot.log_line("VERIFY pondrod (joined) 1 three quiet minutes: her lines on my client %s; the server's mind log for her %s" % [quiet, _pr_mind(bot, tick0)])
	bot.log_line("VERIFY pondrod console: %s" % await bot.admin("give Tourbot fishing_rod"))
	await bot.until(func() -> bool: return _slot_exact(bot, "fishing_rod") >= 0, 6.0)
	var rod := _slot_exact(bot, "fishing_rod")
	if rod >= 0 and pet != null:
		bot.main.pack_panel.drop(bot.me(), rod, pet, Items.RIGHT_HAND)
	await bot.seconds(2.0)
	bot.log_line("VERIFY pondrod (joined) 2 the rod into her hand (the pack window's drop from my slot %d): her slots %s; mine %s" % [rod, Array(pet.slots) if pet != null else [],
		Array(bot.me().slots).filter(func(x: String) -> bool: return not x.is_empty())])
	var asked: int = bot.now_msec()
	var tick1: int = World.tick
	bot.main._send_chat("Let's go fishing.")
	var path: Array = []
	var near := 99
	for i in 36:
		await bot.seconds(5.0)
		if pet != null:
			var d := World.distance(pet.tile, L1_WATER)
			near = mini(near, d)
			path.append("%s(%d)" % [pet.tile, d])
		if bot.server_lines("fish: Rhea lands").size() > 0 and i >= 6:
			break
	var fish_lines: Array = bot.server_lines("fish: Rhea").map(func(l: String) -> String: return l.strip_edges())
	var guide: Array = bot.server_lines("[guide] Rhea").map(func(l: String) -> String: return l.strip_edges())
	var her: Array = Array(pet.slots) if pet != null else []
	var mine: Array = Array(bot.me().slots).filter(func(x: String) -> bool: return not x.is_empty())
	bot.log_line("VERIFY pondrod (joined) 3 \"Let's go fishing.\" with the rod in her hand: her lines %s; her cells each 5 s (to the pool by Snagfin's %s) %s; server %s %s; mind %s" % [_l1_her_lines(bot, pet, asked),
		L1_WATER, path, guide, fish_lines, _pr_mind(bot, tick1)])
	var fish_her: bool = her.any(func(x: Variant) -> bool: return "fish" in str(x) and not "rod" in str(x))
	var fish_me: bool = mine.any(func(x: Variant) -> bool: return "fish" in str(x) and not "rod" in str(x))
	bot.log_line("VERIFY pondrod verdict (joined): server script errors %d; the want told: %s; led to water: %s (nearest %d); she cast %d, landed %d; a fish in a pack: hers %s %s, mine %s %s" % [
		bot.server_lines("SCRIPT ERROR").size(), "SEEN" if quiet.any(func(t: String) -> bool: return "fish" in t.to_lower() or "pond" in t.to_lower() or "water" in t.to_lower()) else "NOT SEEN on my client",
		"YES" if not guide.is_empty() or near <= 3 else "NO", near, fish_lines.filter(func(l: String) -> bool: return "casts" in l).size(), fish_lines.filter(func(l: String) -> bool: return "lands" in l).size(),
		fish_her, her, fish_me, mine])



## The great bear in its cave (bear_cave), as greypack does the grey (806 amended (20): the bear walks home or turns on who is
## left, never frozen): the striker and the watcher both moved in by the cave's door; its den where it is first seen.
func _bearcave(bot: Node) -> void:
	_gp_zone = "bear_cave"
	_gp_prefix = "Apex_great_bear"
	_gp_tag = "bearcave"
	GP_WATCH = Vector2i(4, 22)
	GP_DEN = Vector2i(6, 7)  # Where the bear lies at the start (bearB, 19:32: the striker's first sight).
	GP_NEAR = Vector2i(5, 22)
	if bot.index > 1:
		GP_WATCH = Vector2i(4, 24)
	await _greypack(bot)



## bearA2 (the coordinator): the bear drawn from its den to the cave's east side, the striker leaves; does it walk home, how long.
func _bearhome(bot: Node) -> void:
	_gp_zone = "bear_cave"
	_gp_prefix = "Apex_great_bear"
	_gp_tag = "bearhome"
	GP_DEN = Vector2i(6, 7)
	GP_NEAR = Vector2i(5, 22)
	GP_WATCH = Vector2i(4, 24)
	var me := "Tourbot" if bot.index <= 1 else "Tourbot%d" % bot.index
	await bot.admin("hour 10")
	var t0: int = bot.now_msec()
	if bot.index <= 1:
		_gp_line(bot, "console: %s" % await bot.admin("move %s %d %d %s" % [me, GP_NEAR.x, GP_NEAR.y, _gp_zone]))
		await bot.until(func() -> bool: return bot.zone() == _gp_zone, 30.0)
		await bot.settled()
		await bot.until(func() -> bool: return _gp_has(bot, "watching"), 90.0)
		_gp_line(bot, "in the cave at %s; the bear %s" % [bot.cell(), _gp_now()])
		_gp_line(bot, "(1) at its den: %s" % await _gp_strike(bot, 6.0))
		var walked: bool = await bot.walk_to(Vector2i(17, 18), 1, 25.0)
		await bot.seconds(1.0)
		_gp_line(bot, "(2) walked to the east side (17,18): %s, at %s; the bear %s" % [walked, bot.cell(), _gp_now()])
		_gp_line(bot, "(3) there: %s" % await _gp_strike(bot, 4.0))
		var g := _gp_grey()
		_gp_line(bot, "(4) leaving by console with the bear at %s, %d from its den: %s" % [g.tile if g != null else "-", World.distance(g.tile, GP_DEN) if g != null else -1,
			await bot.admin("move %s 199 211 wilds" % me)])
		_gp_set(bot, "left")
		await bot.until(func() -> bool: return _gp_has(bot, "watched1"), 150.0)
	else:
		_gp_line(bot, "console (the watcher, at the cave's door): %s" % await bot.admin("move %s %d %d %s" % [me, GP_WATCH.x, GP_WATCH.y, _gp_zone]))
		await bot.until(func() -> bool: return bot.zone() == _gp_zone, 30.0)
		await bot.settled()
		_gp_line(bot, "watching from %s; the bear %s" % [bot.cell(), _gp_now()])
		_gp_set(bot, "watching")
		await bot.until(func() -> bool: return _gp_has(bot, "left"), 150.0)
		_gp_line(bot, "after the striker left: %s" % await _gp_watch(bot, 120.0))
		_gp_set(bot, "watched1")
	var errors: Array = bot.server_lines("SCRIPT ERROR")
	var where: Dictionary = {}
	for l: String in bot.server_lines("   at: "):
		where[l.strip_edges()] = int(where.get(l.strip_edges(), 0)) + 1
	bot.log_line("VERIFY bearhome verdict (joined, %s): server script errors %d %s; %s; %.0f s" % [me, errors.size(), where if errors.size() > 0 else "", " | ".join(_gp), (bot.now_msec() - t0) / 1000.0])



# --- wanttold (803 amended (11) + (12)): a fresh companion says her want unasked -------------------------------------------------

const WT_LINE := "I've a mind to go fishing. Will you come with me?"


func _wanttold(bot: Node) -> void:
	await bot.admin("hour 9")
	var t0: int = bot.now_msec()
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	var tick0: int = World.tick
	bot.log_line("VERIFY wanttold (joined) start at %s, tick %d; companion %s; nothing said to her" % [bot.cell(), tick0, bot.label(pet) if pet != null else "none"])
	var seen: Array = []
	var heard_at := -1.0
	while bot.now_msec() - t0 < 330000:
		await bot.seconds(2.0)
		for line: String in _l1_her_lines(bot, pet, t0):
			if not line in seen:
				seen.append(line)
				bot.log_line("VERIFY wanttold (joined) she said at %.0f s (tick %d): \"%s\"" % [(bot.now_msec() - t0) / 1000.0, World.tick, line])
				if WT_LINE in line and heard_at < 0.0:
					heard_at = (bot.now_msec() - t0) / 1000.0
		if heard_at >= 0.0 and (bot.now_msec() - t0) / 1000.0 > heard_at + 10.0:
			break
	var mind: Array = _pr_mind(bot, tick0).filter(func(r: String) -> bool: return not " order " in r)
	var near: Array = bot.server_lines("hurt:")
	bot.log_line("VERIFY wanttold verdict (joined): server script errors %d; the want line \"%s\" unasked: %s; all her lines %s; her mind rows %s; hurt lines in the run %d" % [
		bot.server_lines("SCRIPT ERROR").size(), WT_LINE, ("HEARD at %.0f s" % heard_at) if heard_at >= 0.0 else "NOT HEARD in %.0f s" % ((bot.now_msec() - t0) / 1000.0), seen, mind, near.size()])



# --- greylunge (combat's 887): the old grey's hits on me, lunge against bite, and the red line shown before each lunge ----------

var _gl_tele: Array = []


func _gl_on_tele(_id: int, data: Dictionary) -> void:
	_gl_tele.append({"tick": World.tick, "source": str(data.get("source", "")), "kind": str(data.get("kind", "")), "from": int(data.get("from_tick", -1)), "lands": int(data.get("lands_tick", -1))})


func _greylunge(bot: Node) -> void:
	await bot.admin("hour 10")
	var t0: int = bot.now_msec()
	bot.log_line("VERIFY greylunge console: %s" % await bot.admin("move Tourbot 14 8 grey_den"))
	await bot.until(func() -> bool: return bot.zone() == "grey_den", 30.0)
	await bot.settled()
	if bot.main.has_signal("telegraph_started") and not bot.main.telegraph_started.is_connected(_gl_on_tele):
		bot.main.telegraph_started.connect(_gl_on_tele)
	await bot.until(func() -> bool: return _gp_grey() != null, 15.0)
	var me_name: String = bot.me().name
	var tick0: int = World.tick
	var fought := 0
	while bot.now_msec() - t0 < 130000 and fought < 50:
		var grey := _gp_grey()
		if grey == null:
			await bot.seconds(2.0)
			fought += 1
			continue
		if int(bot.me().hp) < 8:
			await bot.admin("hp %s 20" % me_name)
		await bot.fight(grey, 2.0, 0.0, 1.0)  # 2 s at a time so my hp is topped under 8 (greyA 20:28: the escorts downed me inside one 10 s fight)
		fought += 1
	var rx := RegEx.create_from_string("\\[tick (\\d+)\\] hurt: %s loses (\\d+) to (Apex_old_wolf\\S*) \\(([a-z_]+)" % me_name)
	var hits: Array = []
	var all: Array[String] = bot.server_lines("")
	for i in all.size():
		var line: String = all[i]
		var m := rx.search(line)
		if m == null:  # a fresh server each run: every hurt counts (greyA: my client's tick0 was past the server's first lunge)
			continue
		var tick := int(m.get_string(1))
		var who := m.get_string(3)
		var how := m.get_string(4)
		if who == "Apex_old_wolf":
			# His lunge logs its harm as "attack" too (combat): a lunge is the hurt followed, within 6 lines, by "[apex] old_wolf lunge at ... -> bit".
			how = "bite"
			for j in range(i + 1, mini(i + 7, all.size())):
				if "[apex] old_wolf lunge at" in all[j] and "-> bit" in all[j]:
					how = "lunge"
					break
				if "hurt: %s loses" % me_name in all[j] and "Apex_old_wolf (" in all[j]:
					break
		var shown := "-"
		if who == "Apex_old_wolf" and how == "lunge":
			var seen: Array = _gl_tele.filter(func(t: Dictionary) -> bool: return "old_wolf" in str(t["source"]) and int(t["tick"]) <= tick and absi(int(t["lands"]) - tick) <= 3)
			shown = ("red line shown at tick %d, %d before it landed" % [int(seen[0]["tick"]), tick - int(seen[0]["tick"])]) if not seen.is_empty() else "NO red line shown on my client"
		hits.append("t%d %s %s %s%s" % [tick, who.replace("Apex_old_wolf", "grey"), how, m.get_string(2), (" (" + shown + ")") if shown != "-" else ""])
	var grey_hits: Array = hits.filter(func(h: String) -> bool: return " grey " in h)
	var lunges: Array = grey_hits.filter(func(h: String) -> bool: return " lunge " in h)
	var bites: Array = grey_hits.filter(func(h: String) -> bool: return " bite " in h)
	bot.log_line("VERIFY greylunge (joined) the grey's hits on me: %d lunges %s, %d bites %s; the escorts' %s; red lines from the grey on my client %d %s" % [lunges.size(), lunges, bites.size(), bites,
		hits.filter(func(h: String) -> bool: return not " grey " in h).slice(0, 12), _gl_tele.filter(func(t: Dictionary) -> bool: return "old_wolf" in str(t["source"])).size(), _gl_tele.slice(0, 12)])
	bot.log_line("VERIFY greylunge verdict (joined): server script errors %d; lunges %d, bites %d; %.0f s" % [bot.server_lines("SCRIPT ERROR").size(), lunges.size(), bites.size(), (bot.now_msec() - t0) / 1000.0])



# --- duel874 (the coordinator, combat's 874): the battle axe (and bare fists) against the crypt's first robber, alone -----------

var _du_tag := "duelAc"
var _du_weapon := "battle_axe"
var _du_reader := false
var _du_walk := false  # "walked": keys to the cell beside him, then a click; else "clicked": a click on him from afar, the attack order walks me in (the coordinator 11-12 ~22:15)
var _du_tele: Array = []


func _du_on_tele(_id: int, data: Dictionary) -> void:
	_du_tele.append({"tick": World.tick, "kind": str(data.get("kind", "")), "source": str(data.get("source", "")), "cells": data.get("cells", []), "lands_tick": int(data.get("lands_tick", -1)), "done": false})


func _du_threat(bot: Node) -> Dictionary:
	for t: Dictionary in _du_tele:
		if bool(t["done"]) or World.tick > int(t["lands_tick"]) or "Player" in str(t["source"]) or "Tourbot" in str(t["source"]):
			continue
		for c: Variant in t["cells"]:
			if Vector2i(int(c[0]), int(c[1])) == bot.cell():
				return t
	return {}


func _duel874(bot: Node) -> void:
	var tag := "VERIFY " + _du_tag
	await bot.admin("hour 10")
	if _du_weapon != "":
		bot.log_line(tag + " console: %s" % await bot.admin("give Tourbot %s" % _du_weapon))
		await bot.seconds(1.5)
		var sw := _slot_exact(bot, _du_weapon)
		if sw >= 0 and sw != Items.RIGHT_HAND:
			bot.main.pack_panel.drop(bot.me(), sw, bot.me(), Items.RIGHT_HAND)
			await bot.seconds(1.0)
	bot.log_line(tag + " set up (%s, %s): %s; hp %s; companion %s" % ["the battle axe" if _du_weapon != "" else "bare fists", ("stepping out of his red line" if _du_reader else "standing and swinging") + (", walked in by keys" if _du_walk else ", clicked in from afar"),
		_hands_line(bot), bot.me().hp, bot.companion()])
	if bot.main.has_signal("telegraph_started") and not bot.main.telegraph_started.is_connected(_du_on_tele):
		bot.main.telegraph_started.connect(_du_on_tele)
	await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
	await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	var t_in: int = bot.now_msec()
	var tick0: int = World.tick
	var hp0 := int(bot.me().hp)
	var tid := 0
	var tname := ""
	var tlabel := ""
	var thp0 := 0
	var tlast := 0
	var t_first := -1
	var tick_first := -1
	var gone_since := -1
	var outcome := "TIME OUT (150 s)"
	var last_click := 0
	var clicks := 0
	var drops: Array = []
	var dodges: Array = []
	var dodge_until := -1
	var approach_from := -1
	var fell0: int = bot.server_lines(" fell, rises at").size() + bot.server_lines("] died").size()
	var far_stills := 0
	while bot.now_msec() - t_in < 150000:
		await bot.frames(1)
		if bot.me() == null or int(bot.me().hp) <= 0:
			outcome = "FELL"
			break
		var band: Array = bot.seen("robber").filter(func(e: GridEntity) -> bool: return e is Monster)
		if tid == 0:
			var best: GridEntity = null
			for e: GridEntity in band:
				if int(e.get("hp")) > 0 and World.distance(e.tile, bot.cell()) <= 30 and (best == null or World.distance(e.tile, bot.cell()) < World.distance(best.tile, bot.cell())):
					best = e
			if best == null:
				continue
			tid = best.get_instance_id()
			tname = str(best.name)
			tlabel = bot.label(best)
			thp0 = int(best.get("hp"))
			tlast = thp0
		var him: GridEntity = null
		for e: GridEntity in band:
			if e.get_instance_id() == tid:
				him = e
		var now: int = bot.now_msec()
		if him == null:
			# A named robber who falls leaves my client before his hp 0 is read (duel a halves 23:40: four "broke off" were falls to the 6th blow).
			if bot.server_lines(" fell, rises at").size() + bot.server_lines("] died").size() > fell0:
				outcome = "WON (he fell; the server's fall line, my client lost him at hp %d)" % tlast
				break
			if gone_since < 0:
				gone_since = now
			elif now - gone_since > 4000:
				outcome = "he BROKE OFF at hp %d of %d (out of my sight 4 s)" % [tlast, thp0]
				break
			continue
		gone_since = -1
		var hp := int(him.get("hp"))
		if hp < tlast:
			# His drawn body from mine as the blow shows (combat/the coordinator: a long landing, 2.5 to 2.8, still taken on a window run).
			var gap: float = (Iso.local_to_grid(him.position) - Iso.local_to_grid(bot.me().position)).length()
			drops.append("%.1fs -%d at %.2f" % [(now - t_in) / 1000.0, tlast - hp, gap])
			if gap >= 2.3 and far_stills < 3 and DisplayServer.get_name() != "headless":
				far_stills += 1
				bot.log_line(tag + " long landing %.2f cells: %s" % [gap, await bot.still("%s_far%d" % [_du_tag, far_stills])])
		tlast = hp
		if hp <= 0:
			outcome = "WON (he fell)"
			break
		var dist := World.distance(him.tile, bot.cell())
		if _du_reader:
			if dodge_until >= 0:
				if World.tick < dodge_until:
					continue
				dodge_until = -1
				if dist <= 1:
					last_click = now
					clicks += 1
					bot.click(him.tile)
					continue
			var threat := _du_threat(bot)
			if not threat.is_empty():
				var cells: Array = (threat["cells"] as Array).map(func(c: Array) -> Vector2i: return Vector2i(int(c[0]), int(c[1])))
				var to: Vector2i = bot.cell()
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						var c: Vector2i = bot.cell() + Vector2i(dx, dy)
						if c in cells or not World.is_walkable(c):
							continue
						if to in cells or World.distance(c, him.tile) > World.distance(to, him.tile):
							to = c
				dodge_until = int(threat["lands_tick"]) + 1
				threat["done"] = true
				dodges.append("t%d %s %s -> %s%s" % [World.tick, threat["kind"], bot.cell(), to, " (NO cell outside the line)" if to in cells else ""])
				bot.click(to)
				continue
		if dist <= 1 and now - last_click > 900:
			last_click = now
			clicks += 1
			if t_first < 0:
				t_first = now
				tick_first = World.tick
			bot.click(him.tile)
		elif dist > 1 and dist <= 30 and _du_walk:
			if approach_from < 0:
				approach_from = dist
			await _hold_keys(bot, PRESS_KEYS[_dg_dir(bot.cell(), him.tile)], 0.25)
		elif dist > 1 and dist <= 30 and now - last_click > 900:
			if approach_from < 0:
				approach_from = dist
			last_click = now - 600
			bot.click(him.tile)
	var end: int = bot.now_msec()
	await bot.seconds(1.0)
	var on_him := 0
	var air := 0
	var on_others := 0
	var rx := RegEx.create_from_string("\\[tick (\\d+)\\] windup: Player1 at \\S+ \\S+ strikes (.*)")
	for line: String in bot.server_lines("windup: Player1 at"):
		var m := rx.search(line)
		if m == null or int(m.get_string(1)) < tick0:
			continue
		var what := m.get_string(2).strip_edges()
		if what == "the air":
			air += 1
		elif what.begins_with(tname + " ") or what == tname:
			on_him += 1
		else:
			on_others += 1
	var given_up: int = bot.server_lines("Player1 gives up its wind-up").size()
	var hurt: Dictionary = {}
	var rh := RegEx.create_from_string("\\[tick (\\d+)\\] hurt: Player1 loses (\\d+) to (\\S+) \\(([a-z_]+)")
	for line: String in bot.server_lines("hurt: Player1 loses"):
		var m := rh.search(line)
		if m == null or int(m.get_string(1)) < tick0:
			continue
		var k := "%s %s" % [m.get_string(3), m.get_string(4)]
		hurt[k] = int(hurt.get(k, 0)) + int(m.get_string(2))
	var hp_end := int(bot.me().hp) if bot.me() != null else 0
	bot.log_line(tag + (" (joined, %s from %d cells) " % ["walked in by keys" if _du_walk else "clicked in from afar", approach_from]) + "%s: %s; %.1f s from my first swing (tick %d); my swings at him on the server: %d landed, %d struck the air, %d given up (%d swung), %d on others; my clicks %d; his hp %d -> %d, drops %s; red lines at me stepped out of %d %s; my hp %d -> %d (lost %d), by %s" % [
		tlabel, outcome, ((end - t_first) / 1000.0) if t_first >= 0 else -1.0, tick_first, on_him, air, given_up, on_him + air + given_up, on_others, clicks, thp0, tlast, drops,
		dodges.size(), dodges.slice(0, 12), hp0, hp_end, hp0 - hp_end if outcome != "FELL" else hp0, hurt])
	bot.log_line(tag + " verdict (joined, %s): server script errors %d; %s in %.1f s; landed %d of %d swung (%d given up, %d the air); hp lost %d" % ["walked" if _du_walk else "clicked", bot.server_lines("SCRIPT ERROR").size(), outcome,
		((end - t_first) / 1000.0) if t_first >= 0 else -1.0, on_him, on_him + air + given_up, given_up, air, hp0 - hp_end if outcome != "FELL" else hp0])


# --- pile619 (items, 619 amended (2)) take 2: one thing on open cobble, and a heap on a pelt beside it, joined, then 880's worn ground ---

func _pl_free(bot: Node, avoid: int) -> int:
	for i: int in World.pack_slots(bot.me()):
		if i != avoid and i < bot.me().slots.size() and str(bot.me().slots[i]) == "":
			return i
	return -1


func _pl_move(bot: Node, from: int, to: int) -> bool:
	var what := str(bot.me().slots[from])
	World.command(bot.me(), "transfer", {"from": str(bot.me().get_path()), "from_slot": from, "to": str(bot.me().get_path()), "to_slot": to})
	return await bot.until(func() -> bool: return str(bot.me().slots[to]) == what, 3.0)


func _pl_drop(bot: Node, item: String) -> String:
	var at := _slot_exact(bot, item)
	if at < 0:
		return "%s: not in my pack" % item
	var pack: Array[int] = World.pack_slots(bot.me())
	var last: int = pack[pack.size() - 1]
	if item in ["bear_pelt", "grey_pelt", "antlers"]:
		for hand: int in [Items.RIGHT_HAND, Items.LEFT_HAND]:
			if str(bot.me().slots[hand]) != "":
				var free := _pl_free(bot, last)
				if free >= 0:
					await _pl_move(bot, hand, free)
		if at != last:
			if str(bot.me().slots[last]) != "":
				var free2 := _pl_free(bot, last)
				if free2 >= 0:
					await _pl_move(bot, last, free2)
			await _pl_move(bot, at, last)
		for i: int in pack:
			if i > last:
				pass
	elif at != Items.RIGHT_HAND:
		if str(bot.me().slots[Items.RIGHT_HAND]) != "":
			var free3 := _pl_free(bot, -1)
			if free3 >= 0:
				await _pl_move(bot, Items.RIGHT_HAND, free3)
		await _pl_move(bot, at, Items.RIGHT_HAND)
	var hands := "R %s L %s, last pack slot %s" % [bot.me().slots[Items.RIGHT_HAND], bot.me().slots[Items.LEFT_HAND], bot.me().slots[last]]
	World.command(bot.me(), "drop", {})
	var ok: bool = await bot.until(func() -> bool: return _slot_exact(bot, item) < 0, 4.0)
	await bot.seconds(0.8)
	return "%s dropped at %s: %s (before: %s)" % [item, bot.cell(), ok, hands]


func _pl_open(kinds: Dictionary, c: Vector2i) -> bool:
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var n: Vector2i = c + Vector2i(dx, dy)
			if str(kinds.get(n, "")) != "stone" or not World.is_walkable(n):
				return false
	return true


## The console's move to [param at] in the wilds, once my body stands ([param wait_stand]; up to PL_STAND_MOST s: no command of mine
## unapplied and none held; a wait over a second, or one that ran out, logged with my replay). At 4 s it ran out on the Lenovo after
## look243's walk legs (the console's quick, a leg ended by its time 5 cells of 11 on), and the move came mid-walk (12-04). TASK 20, 12-04 (the standstill probe): a move while a walk's last commands were still going left the server's count of
## my commands at the old walk's, and my client's, counted from 1 again after the move, were dropped as taken (World.take_free) until
## they passed it: the next walk stood still 0.8 s and Main ended it (lookwalk's legs 2 and 3, pace243's second runs).
const PL_STAND_MOST := 20.0


func _pl_go(bot: Node, at: Vector2i, wait_stand := true) -> void:
	if wait_stand and bot.me() != null:
		var t0: int = bot.now_msec()
		var stood: bool = await bot.until(func() -> bool:
			var own: Variant = bot.me().get("free_view") if bot.me() != null else null
			return not own is Main.FreeNet.Own or ((own.pending as Array).is_empty() and own.open_intent == Vector2.ZERO), PL_STAND_MOST)
		if not stood or bot.now_msec() - t0 > 1000:
			var own1: Variant = bot.me().get("free_view") if bot.me() != null else null
			bot.log_line("VERIFY move: %s %.1f s before the console's move to %s, at %s%s" % ["my body stood after" if stood else "MY BODY STILL WALKING after",
				(bot.now_msec() - t0) / 1000.0, at, bot.cell(), (", %d commands unapplied, the way held %s" % [(own1.pending as Array).size(), own1.open_intent]) if own1 is Main.FreeNet.Own else ""])
		await bot.seconds(0.3)
	await bot.admin("move Tourbot %d %d wilds" % [at.x, at.y])
	await bot.until(func() -> bool: return bot.cell() == at, 10.0)
	await bot.seconds(1.0)


func _pile619(bot: Node) -> void:
	await bot.admin("hour 12")
	for item: String in ["shield", "bear_pelt", "sword", "fish"]:
		bot.log_line("VERIFY pile619 console: %s" % await bot.admin("give Tourbot %s" % item))
	await _pl_go(bot, SQUARE)
	await bot.settled()
	var view: Node = bot.main.get("_client3d")
	var terrain: Variant = bot.main.get("_terrain")
	var kinds: Dictionary = (terrain as Dictionary).get("kinds", {}) if terrain is Dictionary else {}
	if kinds.is_empty() and view != null:
		kinds = view.get("_ground_kinds")
	var a := Vector2i(-1, -1)
	var b := Vector2i(-1, -1)
	var c := Vector2i(-1, -1)
	for r in range(0, 16):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r or a.x >= 0:
					continue
				var here: Vector2i = SQUARE + Vector2i(dx, dy)
				if not _pl_open(kinds, here):
					continue
				for way: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
					if a.x < 0 and _pl_open(kinds, here + way) and str(kinds.get(here + way * 3, "")) == "stone" and World.is_walkable(here + way * 3):
						a = here
						b = here + way
						c = here + way * 3
	bot.log_line("VERIFY pile619 cells (joined): %d ground kinds on my client; kind at the old SQUARE %s: %s; A %s B %s stand at C %s" % [kinds.size(), SQUARE, kinds.get(SQUARE, "?"), a, b, c])
	if a.x < 0:
		bot.log_line("VERIFY pile619 verdict (joined): server script errors %d; NO open cobble found within 15 of %s" % [bot.server_lines("SCRIPT ERROR").size(), SQUARE])
		return
	await _pl_go(bot, a)
	var rows: Array = [await _pl_drop(bot, "shield")]
	await _pl_go(bot, b)
	for item: String in ["bear_pelt", "sword", "fish"]:
		rows.append(await _pl_drop(bot, item))
	await _pl_go(bot, c)
	await bot.seconds(1.5)
	var ground: Array = bot.server_lines("ground: ").filter(func(l: String) -> bool: return " put " in l and "down at" in l).map(func(l: String) -> String: return l.strip_edges())
	var at_b: Array = ground.filter(func(l: String) -> bool: return l.ends_with("(%d, %d)" % [b.x, b.y]))
	var heap := "ONE CELL (a heap)" if at_b.size() == 3 else "NOT one cell: %d of 3 at B" % at_b.size()
	bot.log_line("VERIFY pile619 (joined) the shield at A %s, the heap at B %s: %s; me at C %s; drops %s; the server %s" % [a, b, heap, bot.cell(), rows, ground.slice(-6)])
	var shots: Array = []
	for yaw: float in [NAN, 0.0, 90.0, 180.0, 270.0]:
		var name := "pile_%s" % ("here" if is_nan(yaw) else str(int(yaw)))
		var path: String = await bot.still(name, yaw, true)
		shots.append("%s %s" % [name, path.get_file() if path != "" else "(none)"])
	# Terrain's 880 (the coordinator 11-12 ~23:00): the square's edge and the worn ground, near (low) and far (high), from C.
	for low: bool in [true, false]:
		for yaw: float in [NAN, 180.0]:
			var name := "worn_%d_%d_%s_%s" % [c.x, c.y, "near" if low else "far", "here" if is_nan(yaw) else str(int(yaw))]
			var path: String = await bot.still(name, yaw, low)
			shots.append("%s %s" % [name, path.get_file() if path != "" else "(none)"])
	bot.log_line("VERIFY pile619 verdict (joined): server script errors %d; the shield at %s, the heap (pelt, sword, fish) at %s: %s; stills %s" % [bot.server_lines("SCRIPT ERROR").size(), a, b, heap, shots])


# --- storearrive (ui, 852 amended (4), 80209f057): a thing landing in my pack under Rolf's open store window -------------------
# Before the keeper answers (about 0.6 s) its square has no price and a click says nothing and asks him again; after, a paying
# thing carries its price, a thing he doesn't take says "Rolf won't take that." Pelts may say the tanner line (storeboth's rule).

var _sa_unpaid: Array = []


func _sa_watch(bot: Node, item: String, foot: String) -> void:
	if "with the town, unpaid" in foot:
		_sa_unpaid.append("%s: \"%s\" at %d ms" % [item, foot, bot.now_msec()])


func _sa_foot(bot: Node) -> String:
	return str(_sv(bot).call("foot_shown")) if _sv(bot) != null else "(window closed)"


func _sa_count(bot: Node, item: String) -> int:
	var at := _slot_exact(bot, item)
	return World.slot_count(bot.me(), at) if at >= 0 else 0


func _sa_state(bot: Node, item: String) -> String:
	var sq := _sb_square(bot, item)
	return "square %s, price %s" % ["shown" if not sq.is_empty() else "NONE", str(sq.get("price", "-")) if not sq.is_empty() else "-"]


func _sa_arrive(bot: Node, item: String, pays: bool) -> void:
	var line := "give Tourbot %s" % item
	var n0 := _sa_count(bot, item)
	var t_give: int = bot.now_msec()
	bot.log_line("VERIFY storearrive console: %s -> %s" % [line, await bot.admin(line)])
	var landed: bool = await bot.until(func() -> bool: return _sa_count(bot, item) > n0 and not _sb_square(bot, item).is_empty(), 3.0)
	var t_land: int = bot.now_msec()
	var early_price := int(_sb_square(bot, item).get("price", -1))
	var early_state := "%s (count %d -> %d)" % [_sa_state(bot, item), n0, _sa_count(bot, item)]
	var early := await _sb_press(bot, item)
	_sa_watch(bot, item, str(early["foot"]))
	var t_press: int = bot.now_msec()
	var early_ok: bool = int(_sb_square(bot, item).get("price", -1)) < 0 or t_press - t_land > 550
	_sb_line(bot, "%s, clicked at once on landing (%d ms after the give, %d after its square showed)" % [item, t_press - t_give, t_press - t_land],
		"no \"won't take that\", nothing handed over, no gold", "%s before the click; %s" % [early_state, _sb_got(early)],
		landed and early_price < 0 and not "won't take" in str(early["foot"]) and not early["moved"] and early["gold"] == 0)
	var priced_at := -1
	var t0: int = bot.now_msec()
	while bot.now_msec() - t0 < 2500:
		await bot.frames(1)
		_sa_watch(bot, item, _sa_foot(bot))
		if int(_sb_square(bot, item).get("price", -1)) >= 0 and priced_at < 0:
			priced_at = bot.now_msec() - t_land
	await bot.seconds(0.3)
	var later_state := _sa_state(bot, item)
	if pays:
		var price := int(_sb_square(bot, item).get("price", -1))
		var count := _sa_count(bot, item)
		_sb_line(bot, "%s, its price after the ask" % item, "a price on its square about 0.6 s after it lands, for the whole count (a perch 1 g each: %d g)" % count,
			"%s; count %d; price first seen %d ms after landing" % [later_state, count, priced_at], priced_at >= 0 and (item != "fish" or price == count))
	else:
		var late := await _sb_press(bot, item)
		_sa_watch(bot, item, str(late["foot"]))
		_sb_line(bot, "%s (a gift row) clicked on Store after the ask" % item, "no price on its square; \"Rolf takes that as a gift, on the Donate tab.\"; nothing handed over, gold 0",
			"%s; %s" % [later_state, _sb_got(late)], int(_sb_square(bot, item).get("price", -1)) < 0 and late["foot"] == "Rolf takes that as a gift, on the Donate tab." and not late["moved"] and late["gold"] == 0)
		await _sv_tab(bot, "donate")
		_sv_log(bot, "storearrive Rolf, Donate tab")
		var sq := _sb_square(bot, item)
		var n_before := _sa_count(bot, item)
		var given := await _sb_press(bot, item)
		_sa_watch(bot, item, str(given["foot"]))
		await bot.seconds(1.0)
		_sa_watch(bot, item, _sa_foot(bot))
		_sb_line(bot, "%s on Donate, clicked" % item, "lit, no price; \"Left the herbs on the shelves for the town.\" (Left .. on the shelves for the town.); the herbs gone; gold 0",
			"square %s, lit %s, price %s; %s; count %d -> %d; foot 1 s later \"%s\"" % ["shown" if not sq.is_empty() else "NONE", sq.get("lit", "-"), sq.get("price", "-"), _sb_got(given), n_before, _sa_count(bot, item), _sa_foot(bot)],
			not sq.is_empty() and sq.get("lit") == true and int(sq.get("price", -1)) < 0 and str(given["foot"]).begins_with("Left ") and str(given["foot"]).ends_with(" on the shelves for the town.")
			and given["gold"] == 0 and _sa_count(bot, item) < n_before)
		await _sv_tab(bot, "store")


func _storearrive(bot: Node) -> void:
	await bot.admin("hour 10")
	_sb.clear()
	_sa_unpaid.clear()
	var rolf := await _open_rolf(bot)
	if rolf == null or _sv(bot) == null:
		bot.log_line("VERIFY storearrive verdict (joined): server script errors %d; Rolf %s, store window %s" % [bot.server_lines("SCRIPT ERROR").size(), "found" if rolf != null else "NOT found", "shown" if _sv(bot) != null else "NOT shown"])
		return
	_sv_log(bot, "storearrive Rolf, Store tab, window open before anything arrives")
	# The timing (ui: a price within about 0.6 to 1 s of the pack settling), read without a press: a ration, watched only.
	var n_r := _sa_count(bot, "hill_cat_pelt")
	bot.log_line("VERIFY storearrive console: give Tourbot hill_cat_pelt -> %s" % await bot.admin("give Tourbot hill_cat_pelt"))
	await bot.until(func() -> bool: return _sa_count(bot, "hill_cat_pelt") > n_r, 3.0)
	var t_r: int = bot.now_msec()
	var priced_r := -1
	while bot.now_msec() - t_r < 3000 and priced_r < 0:
		await bot.frames(1)
		if int(_sb_square(bot, "hill_cat_pelt").get("price", -1)) >= 0:
			priced_r = bot.now_msec() - t_r
	_sb_line(bot, "hill_cat_pelt (Rolf pays 10 g), watched (no press): when its square is priced", "within about 600 to 1000 ms of my pack showing it (a 600 ms settle, then one ask and its answer); never unpriced past 1.2 s",
		"%s; price first seen %d ms after it showed in my pack" % [_sa_state(bot, "hill_cat_pelt"), priced_r], priced_r >= 0 and priced_r <= 1200)
	await _sa_arrive(bot, "fish", true)
	await _sa_arrive(bot, "herbs", false)
	await _sa_arrive(bot, "fish", true)
	_sv_log(bot, "storearrive Rolf after the arrivals")
	for item: String in ["fish", "hill_cat_pelt"]:
		var n := _sa_count(bot, item)
		var price := int(_sb_square(bot, item).get("price", -1))
		var g0 := int(bot.main.gold)
		var sold := await _sb_press(bot, item)
		_sa_watch(bot, item, str(sold["foot"]))
		await bot.seconds(2.0)
		var foot2 := _sa_foot(bot)
		_sa_watch(bot, item, foot2)
		var got := int(bot.main.gold) - g0
		_sb_line(bot, "%s x%d (priced %d g) sold on Store" % [item, n, price], "\"Sold ..\" with the gold come (+%d), the thing gone; never \"with the town, unpaid.\"" % price,
			"%s; gold 3.5 s after the click %+d; count now %d; foot 2 s later \"%s\"" % [_sb_got(sold), got, _sa_count(bot, item), foot2],
			(str(sold["foot"]).begins_with("Sold ") or foot2.begins_with("Sold ")) and got == price and price > 0 and _sa_count(bot, item) == 0 and not "unpaid" in foot2)
	_sb_line(bot, "\"with the town, unpaid.\" lines seen", "0 for priced rows", "%d %s" % [_sa_unpaid.size(), _sa_unpaid], _sa_unpaid.is_empty())
	var differs: Array = _sb.filter(func(l: String) -> bool: return "DIFFERS" in l)
	bot.log_line("VERIFY storearrive verdict (joined): server script errors %d; %d steps, %d differ; %s" % [bot.server_lines("SCRIPT ERROR").size(), _sb.size(), differs.size(), differs])


# --- door864 (buildings, 864 amended (1), 8482fcee1): indoors, a door between me and the camera goes see-through with its wall ------
# The Mughouse (umbrage_tavern), just inside the front double door (5,12): low stills from four sides (the door between camera and
# me on one or two of them), then one step into the room and the same again.
func _door864(bot: Node) -> void:
	await bot.admin("hour 12")
	var shots: Array = []
	for spot: Vector2i in [Vector2i(5, 12), Vector2i(5, 10)]:
		bot.log_line("VERIFY door864 console: %s" % await bot.admin("move Tourbot %d %d umbrage_tavern" % [spot.x, spot.y]))
		await bot.until(func() -> bool: return bot.zone() == "umbrage_tavern" and bot.cell() == spot, 15.0)
		await bot.settled()
		for yaw: float in [NAN, 0.0, 90.0, 180.0, 270.0]:
			var name := "door_%d_%d_%s" % [spot.x, spot.y, "here" if is_nan(yaw) else str(int(yaw))]
			var path: String = await bot.still(name, yaw, true)
			shots.append("%s %s" % [name, path.get_file() if path != "" else "(none)"])
	bot.log_line("VERIFY door864 verdict (joined): server script errors %d; in %s at %s; stills %s" % [bot.server_lines("SCRIPT ERROR").size(), bot.zone(), bot.cell(), shots])




# --- joined looks (the coordinator 11-13, the five kept lines): lamp, bind, walk, crouch; quick stills drawn at once --------------

## The camera for the next quick stills: low or not, a yaw (NAN keeps the game's), no hover label; a second to ease in.
func _lk_cam(bot: Node, yaw: float, low: bool) -> void:
	Net.set_camera_low(low, false)
	bot.main.set("_pick_grid", Vector2(-1000, -1000))
	var view: Node = bot.main.get("_client3d")
	if view != null and low:
		_look_zoom(bot, view)  # The nearest zoom (bind5 11-13: at the default zoom the binding was a few pixels tall).
	if view != null and not is_nan(yaw):
		for key: String in ["yaw", "_yaw_step", "_ease_from", "_ease_to"]:
			view.set(key, yaw)
		view.set("_ease_t", 1.0)
	await bot.seconds(1.0)


## A still drawn now (no 2 s wait), with the tick, my cell and [param note] logged; "" headless.
func _lk_snap(bot: Node, name: String, note: String) -> String:
	if DisplayServer.get_name() == "headless":
		bot.log_line("still %s: skipped (headless); %s" % [name, note])
		return ""
	RenderingServer.force_draw()
	await RenderingServer.frame_post_draw
	var image := bot.get_viewport().get_texture().get_image()
	var path: String = str(bot.out_dir).path_join("%s.png" % name)
	var error := image.save_png(path) if image != null and not image.is_empty() else ERR_UNAVAILABLE
	var win := bot.get_window().position
	var lk_b := Companion.building_at(bot.cell())
	var lk_v: Node = bot.main.get("_client3d")
	note += "; my cell %s, %s" % [("in %s %s" % [lk_b.get("slot", "?"), lk_b.get("rect", "")]) if not lk_b.is_empty() else "outdoors", _lw_inside(lk_v)]
	# Both clips beside the tick (TASK 20: a still is read by its clip's name, not its look).
	bot.log_line("still %s: %s (tick %d, %s; at %s in %s, window at %s%s); %s" % [name, path if error == OK else "FAILED %d" % error, World.tick, _lw_clips(bot, lk_v), bot.cell(),
		bot.zone(), win, " ON SCREEN" if win.x < 3840 else "", note])
	return path.get_file() if error == OK else ""


## An open walkable cell near SQUARE with [param run] walkable cells beyond it one way: {at, way}, or {}.
func _lk_run(run: int) -> Dictionary:
	for r in range(0, 14):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var at: Vector2i = SQUARE + Vector2i(dx, dy)
				for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var ok := true
					for i in range(0, run + 1):
						if not World.is_walkable(at + way * i) or World.distance(at + way * i, SQUARE) <= 4 or not Companion.building_at(at + way * i).is_empty():  # outdoors: in a walk-in (H2 holds 212,205) the camera goes top-down (buildings 11-13)
							ok = false
							break
					if ok:
						return {"at": at, "way": way}
	return {}


func _looklamp(bot: Node) -> void:
	var tag := "VERIFY looklamp"
	var shots: Array = []
	var spot := _lk_run(3)
	if not spot.is_empty():
		await _pl_go(bot, spot["at"])
	await bot.settled()
	for hour: int in [22, 12]:
		bot.log_line("%s console: %s" % [tag, await bot.admin("hour %d" % hour)])
		await bot.seconds(2.0)
		for want: bool in [true, false]:
			if (float(bot.me().get("emit_light")) > 0.0) != want:
				await bot.key(Keys.code("lantern") as Key)
				await bot.until(func() -> bool: return (float(bot.me().get("emit_light")) > 0.0) == want, 3.0)
			var word := "lit" if want else "covered"
			bot.log_line("%s hour %d, my lantern %s: emit_light on my client %.2f" % [tag, hour, word, float(bot.me().get("emit_light"))])
			for yaw: float in [NAN, 90.0, 180.0]:
				var name := "lamp_h%d_%s_%s" % [hour, word, "here" if is_nan(yaw) else str(int(yaw))]
				var path: String = await bot.still(name, yaw, true)
				shots.append("%s %s" % [name, path.get_file() if path != "" else "(none)"])
	bot.log_line("%s verdict (joined): server script errors %d; at %s; stills %s" % [tag, bot.server_lines("SCRIPT ERROR").size(), bot.cell(), shots])


func _lookbind(bot: Node) -> void:
	var tag := "VERIFY lookbind"
	await bot.admin("hour 12")
	bot.log_line("%s console: %s" % [tag, await bot.admin("give Tourbot bandaging_kit")])
	var spot := _lk_run(3)
	if not spot.is_empty():
		await _pl_go(bot, spot["at"])
	await bot.settled()
	var shots: Array = []
	for take: int in [1, 2]:
		if take > 1:
			bot.log_line("%s console: %s" % [tag, await bot.admin("give Tourbot bandaging_kit")])
			await bot.seconds(1.0)
		var who: GridEntity = bot.me()  # The hp verb takes a player, not a companion (786; ui-design's bind2, 11-13): I bind myself.
		bot.log_line("%s take %d console: %s" % [tag, take, await bot.admin("hp %s %d" % [who.name, maxi(1, int(who.get("max_hp")) - 8)])])
		# The camera first, then the command at once: with a companion she binds me within ~2 s of the hurt (bind3: ticks 150-170,
		# my stills from 217), so the stills run from here, whoever binds.
		await _lk_cam(bot, NAN if take == 1 else 90.0, true)
		await bot.seconds(0.3)
		World.command(bot.me(), "bandage", {"target": str(who.get_path())})
		var t0: int = bot.now_msec()
		var t_start: int = bot.now_msec()
		var started := false
		for at: float in [0.0, 0.3, 0.7, 1.2, 1.8, 2.4, 3.0, 3.8]:
			while bot.now_msec() - t_start < int(at * 1000.0):
				await bot.frames(1)
				started = started or str(bot.me().get("tending")) != ""
			var name := "bind%d_%.1fs" % [take, at]
			shots.append(await _lk_snap(bot, name, "tending \"%s\", %s hp %s" % [bot.me().get("tending"), who.name, who.get("hp")]))
		bot.log_line("%s take %d: hurt to %s at tick %d; my own bandage %s; the server's bandage lines %s" % [tag, take, who.get("hp"), World.tick, "STARTED" if started else "not started",
			bot.server_lines("bandage: ").slice(-2)])
		await bot.seconds(3.0)
	bot.log_line("%s verdict (joined): server script errors %d; stills %s" % [tag, bot.server_lines("SCRIPT ERROR").size(), shots])


## The walk's legs (look-242b, TASK 20): cells walked in a leg, and the lead-in walked first so the companion falls in behind on the
## line (485 amended (7)) rather than standing where the console left her.
const LW_RUN := 10
const LW_LEAD := 2
## How many cells toward the lens from each cell of a run must be open ground (no building, walkable or water).
const LW_DEPTH := 6
## A leg is GOOD with at least this many clear stills in a row (the coordinator's TASK 20 ruling, 12-04).
const LW_GOOD_ROW := 16


## A cell to walk a leg on: it and its eight neighbours walkable, dry, out of any building and off a link.
func _lw_open(bot: Node, c: Vector2i, links: Array) -> bool:
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var n: Vector2i = c + Vector2i(dx, dy)
			if not World.is_walkable(n) or World.is_water(n) or links.has(n) or not Companion.building_at(n).is_empty():
				return false
	return World.distance(c, SQUARE) > 4


## Whether the ground from [param c] toward the lens ([param back], LW_DEPTH cells, a cell either side) holds no building and no wall
## (each cell walkable or water). Props (lamp posts, signs, stalls) are not on the grid: _lens_faults reads those in the window.
func _lw_lens_open(c: Vector2i, back: Vector2, depth := LW_DEPTH) -> bool:
	var side := Vector2(-back.y, back.x)
	for k in range(1, depth + 1):
		for s: float in [-1.0, 0.0, 1.0]:
			var p := Vector2(c) + back * float(k) + side * s
			var cell := Vector2i(roundi(p.x), roundi(p.y))
			if not Companion.building_at(cell).is_empty() or not (World.is_walkable(cell) or World.is_water(cell)):
				return false
	return true


## The eye's ground reach at the nearest zoom, in cells: Client3D._camera_distance at zoom 0.4 under the low camera (CAMERA_DISTANCE
## 40 m x LOW_DISTANCE_SHARE 0.5 x 0.4 = 8 m) at LOW_PITCH_NEAR 12 degrees, 7.8 m across the ground, a cell a metre; LW_EYE_MARGIN more.
const LW_EYE := 8
const LW_EYE_MARGIN := 2
## The cells past a run's end the camera's box turn looks ahead (BOX_TRIGGER_AHEAD 1.5 s at the jog's 3.3 m/s, TASK 20's 12-04 run).
const LW_AHEAD := 5
## A run is clear when every cell walked (and LW_AHEAD past it) is at least LW_RUN_CLEAR cells from any building's cell, and every
## cell between it and the eye (LW_EYE + LW_EYE_MARGIN toward the lens, two cells either side) at least LW_EYE_CLEAR.
const LW_RUN_CLEAR := 3
const LW_EYE_CLEAR := 2
const LW_FIELD := 8


## Every building's cell within [param reach] of [param centre] (SQUARE by default) as my client's level lays it (terrain "buildings",
## "roofs" and "plot_buildings" rects: the boxes Client3D's box turn and pull-in read; a market stall is one), as a field of Chebyshev
## distance to the nearest, up to LW_FIELD. {cell: cells}.
func _lw_building_field(bot: Node, centre := SQUARE, reach := 45) -> Dictionary:
	var terrain: Dictionary = bot.main.level.get("terrain", {})
	var near := Rect2i(centre - Vector2i(reach, reach), Vector2i(reach * 2 + 1, reach * 2 + 1))
	var field := {}
	var front: Array[Vector2i] = []
	for b: Variant in (terrain.get("buildings", []) as Array) + (terrain.get("roofs", []) as Array) + (terrain.get("plot_buildings", []) as Array):
		if not b is Dictionary or not (b as Dictionary).get("rect") is Rect2i:
			continue
		var r: Rect2i = (b as Dictionary)["rect"]
		if not r.intersects(near):
			continue
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				var c := Vector2i(x, y)
				if not field.has(c):
					field[c] = 0
					front.append(c)
	for d in range(1, LW_FIELD + 1):
		var next: Array[Vector2i] = []
		for c: Vector2i in front:
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					var n: Vector2i = c + Vector2i(dx, dy)
					if not field.has(n):
						field[n] = d
						next.append(n)
		front = next
	return field


## The runs side-on to the lens at [param yaw] (way the grid diagonal across the view, [param flip] the other way), 4 to 30 cells
## from SQUARE, LW_LEAD + LW_RUN cells each _lw_open, ranked by clearance (the least of the run's and the eye side's, from
## [param field]), the nearest SQUARE first among equals; only clear ones (LW_RUN_CLEAR, LW_EYE_CLEAR), up to [param most].
## Each {at, way, run_clear, eye_clear}: the clearances in cells, LW_FIELD + 1 for none within the field.
func _lw_runs(bot: Node, yaw: float, flip: bool, field: Dictionary, most := 3) -> Array:
	var back := _lw_back(yaw)
	var side := Vector2(-back.y, back.x)
	var w := side * (-1.0 if flip else 1.0)
	var way := Vector2i(roundi(w.x), roundi(w.y))
	var links := _lk_links(bot)
	var out: Array = []
	for r in range(4, 31):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var at: Vector2i = SQUARE + Vector2i(dx, dy)
				var run_clear := LW_FIELD + 1
				var eye_clear := LW_FIELD + 1
				var ok := true
				for i in range(0, LW_LEAD + LW_RUN + LW_AHEAD + 1):
					var c: Vector2i = at + way * i
					if i <= LW_LEAD + LW_RUN and not _lw_open(bot, c, links):
						ok = false
						break
					run_clear = mini(run_clear, int(field.get(c, LW_FIELD + 1)))
					if run_clear < LW_RUN_CLEAR:
						ok = false
						break
					if i > LW_LEAD + LW_RUN:
						continue
					eye_clear = mini(eye_clear, _lw_eye_clear(c, back, field))
					if eye_clear < LW_EYE_CLEAR:
						ok = false
						break
				if ok:
					out.append({"at": at, "way": way, "run_clear": run_clear, "eye_clear": eye_clear, "r": r})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca := mini(int(a["run_clear"]), int(a["eye_clear"]))
		var cb := mini(int(b["run_clear"]), int(b["eye_clear"]))
		return ca > cb or (ca == cb and int(a["r"]) < int(b["r"])))
	return out.slice(0, most)


## The ground toward the lens from [param c] ([param back], LW_EYE + LW_EYE_MARGIN cells, [param band] either side): the least distance
## in cells to a building's cell in [param field] (_lw_building_field), LW_FIELD + 1 for none within it.
func _lw_eye_clear(c: Vector2i, back: Vector2, field: Dictionary, band := 2) -> int:
	var side := Vector2(-back.y, back.x)
	var least := LW_FIELD + 1
	for k in range(1, LW_EYE + LW_EYE_MARGIN + 1):
		for sdi in range(-band, band + 1):
			var sd := float(sdi)
			var p := Vector2(c) + back * float(k) + side * sd
			least = mini(least, int(field.get(Vector2i(roundi(p.x), roundi(p.y)), LW_FIELD + 1)))
	return least


## Stands for a still of [param who] at [param yaw] by lookwalk's clear-lens rule on the line itself (the coordinator's TASK 20, 12-04:
## the named section's B stands and the pass's kind stills were mostly VOID, a stall or a building's box before the lens): the cells one
## and two off it I may take (_lens_stands: walkable, out of any building, off every link and no link on my route there, no one on them)
## with no building's cell within LW_STILL_CLEAR of the line from it, or from [param who], to the eye (_lw_eye_clear, LW_STILL_BAND
## either side), and neither of us on the other's line to the lens by the grid; the clearest first, then the nearest me. Each {at,
## eye_clear}; [] when none. (Lookwalk's own band and margin, two and two, set for an eye moving along a run, left 9 of the 12 lean
## stills of the town's folk with no stand at all, headless 12-04.)
const LW_STILL_BAND := 1
const LW_STILL_CLEAR := 1


func _lw_stands(bot: Node, who: GridEntity, yaw: float) -> Array:
	var field := _lw_building_field(bot, who.tile, LW_EYE + LW_EYE_MARGIN + LW_FIELD + 4)
	var back := _lw_back(yaw)
	var side := Vector2(-back.y, back.x)
	var hers := _lw_eye_clear(who.tile, back, field, LW_STILL_BAND)
	var out: Array = []
	if hers < LW_STILL_CLEAR:
		return out
	for c: Vector2i in _lens_stands(bot, who):
		var d := Vector2(who.tile - c)
		if absf(d.dot(side)) < 1.0 and absf(d.dot(back)) > 0.4:
			continue  # one of us on the other's line to the lens
		var clear := mini(_lw_eye_clear(c, back, field, LW_STILL_BAND), hers)
		if clear >= LW_STILL_CLEAR:
			out.append({"at": c, "eye_clear": clear})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["eye_clear"]) > int(b["eye_clear"]) or (int(a["eye_clear"]) == int(b["eye_clear"])
			and World.distance(a["at"], bot.cell()) < World.distance(b["at"], bot.cell())))
	return out


## The stands' words for a line: up to three "<cell> (eye side N)", N "9+" for no building within the field.
func _lw_stands_words(stands: Array) -> String:
	return ", ".join(stands.slice(0, 3).map(func(s: Dictionary) -> String: return "%s (eye side %s)" % [s["at"],
		str(s["eye_clear"]) if int(s["eye_clear"]) <= LW_FIELD else "%d+" % (LW_FIELD + 1)]))


## A still of [param who] at [param yaw] made ready on [param stands] (_lw_stands): each of up to [param tries] walked to as a player walks
## (_lp_walk), the yaw set, panels closed and the lens read in the window (_lens_faults: what the level does not hold, a body, a tree or a
## prop), each try logged under [param tag]; the faults of the last kept ([] clear). Headless: the first stand, [] (no window to read).
func _lw_stand_ready(bot: Node, view: Node, who: GridEntity, yaw: float, stands: Array, tag: String, tries := 3) -> Array:
	var zone0: String = bot.zone()
	var faults: Array = ["no stand"]
	var n := mini(tries, stands.size())
	for k in n:
		var c: Vector2i = stands[k]["at"]
		if bot.cell() != c:
			await _lp_walk(bot, c, 0, 8.0)
		if bot.zone() != zone0:
			return ["a link took me to %s at %s" % [bot.zone(), bot.cell()]]
		if not is_instance_valid(who):
			return ["%s gone from my client" % tag]
		if view != null:
			_lp_yaw(view, yaw)
		await bot.seconds(0.6)
		await _close_panels(bot)
		if not is_instance_valid(who):
			return ["%s gone from my client" % tag]
		faults = _lens_faults(bot, view, who, yaw)
		if bot.cell() != c:
			faults.append("not on the stand %s (at %s)" % [c, bot.cell()])
		bot.log_line("%s: stand %d of %d %s (eye side %s), it at %s, me at %s: %s" % [tag, k + 1, n, c, stands[k]["eye_clear"], who.tile, bot.cell(),
			"the lens clear" if faults.is_empty() else "; ".join(faults)])
		if faults.is_empty():
			break
	return faults


## My companion from me in cells: x toward the lens ([param back]), y across the view; Vector2.INF without one.
func _lw_her(bot: Node, back: Vector2) -> Vector2:
	var her: GridEntity = bot.companion()
	if not is_instance_valid(her):
		return Vector2.INF
	var d := Vector2(her.tile - bot.cell())
	return Vector2(d.dot(back), absf(d.dot(Vector2(-back.y, back.x))))


## Whether she stands between the lens and me by the grid (_lw_her): ahead of me toward the lens and within a cell of my line of sight.
func _lw_between(h: Vector2) -> bool:
	return h != Vector2.INF and h.x > 0.4 and h.y < 1.0


## The walk seen from four sides (look-242b, the coordinator's TASK 20 mend: v0.1.242's y0, y90 and y180 legs void). Each leg at its yaw
## walks side-on across the view (the way the grid diagonal across it, the other way each leg), on open ground with nothing on the grid
## toward the lens (_lw_runs), after a lead-in so she falls in behind; each click is on the screen at the nearest zoom (_lp_ahead, off
## any drawn body) and clicked again when I am within 2 cells of it. Every still's line carries both clips, her place from me and the
## lens's faults (_lens_faults; a still with any is VOID). The run is chosen from the level (_lw_runs: clear of every building's box
## along it and toward the eye), logged headless too, and a leg with no clear run, or no clear lens at any start, is not walked. A leg is
## GOOD with LW_GOOD_ROW clear stills in a row, its voided stills listed; stills after the game's own box turn or pull-in are named.
func _lookwalk(bot: Node) -> void:
	var tag := "VERIFY lookwalk"
	await bot.admin("hour 12")
	var view: Node = bot.main.get("_client3d")
	var shots: Array = []
	var verdicts: Array = []
	var field := _lw_building_field(bot)
	bot.log_line("%s: the building field round %s: %d cells within %d of a building (the level's buildings, roofs and plots)" % [tag, SQUARE, field.size(), LW_FIELD])
	# The 12-04 run's starts for legs 2 and 3, walked against hut H3 (209, 196) and house H1 (214, 194): their cells from a building here.
	bot.log_line("%s: the field at the 12-04 starts: %s" % [tag, ", ".join([Vector2i(210, 200), Vector2i(213, 200), Vector2i(214, 198), Vector2i(209, 196)].map(
		func(c: Vector2i) -> String: return "%s %s" % [c, field.get(c, "%d+" % (LW_FIELD + 1))]))])
	for leg in 4:
		var yaw := 90.0 * leg
		var got: Dictionary = await _lw_leg(bot, view, tag, "leg %d, yaw %d" % [leg + 1, int(yaw)], yaw, leg % 2 == 1, field)
		verdicts.append("y%d %s" % [int(yaw), got["verdict"]])
		shots.append_array(got["shots"])
	bot.log_line("%s verdict (joined): server script errors %d; legs %s; %d stills" % [tag, bot.server_lines("SCRIPT ERROR").size(), verdicts,
		shots.filter(func(x: String) -> bool: return x != "").size()])


## One leg of a walk seen side-on (_lookwalk's, look-242b; look243's woman): a run chosen from the level at [param yaw] (_lw_runs on
## [param field], the way flipped by [param flip]), each choice logged under [param tag] [param label]; at each start, after a lead-in so
## she falls in behind, the lens read (_lens_faults) and the first clear start taken; none clear, or no run, the leg NOT WALKED in one
## line. Then [param stand] stills standing, and a still each 150 ms (up to 28) while I walk the run, clicked ahead on the screen
## (_lw_click), named [param prefix]_y<yaw>_NN (stand: _s<N>). [param zoom] (NAN: the nearest) is set after the camera; [param quick]
## (NAN: none) the console's quick (test-only, beside --test-hp) set before the click, after the start's console move (a move drops
## buffs), so Main.QUICK_LEAST walks. A leg is GOOD with LW_GOOD_ROW clear stills in a row, its voided stills listed; stills after the
## game's own box turn or pull-in are named. {verdict: "GOOD" | "VOID" | "NOT WALKED (...)", shots}.
func _lw_leg(bot: Node, view: Node, tag: String, label: String, yaw: float, flip: bool, field: Dictionary, zoom := NAN, prefix := "walk", quick := NAN,
		stand := 0) -> Dictionary:
	var shots: Array = []
	var back := _lw_back(yaw)
	var runs := _lw_runs(bot, yaw, flip, field)
	# The choice, from the level alone (TASK 20, 12-04: legs 2 and 3 were walked hard against buildings after four starts failed).
	for k in runs.size():
		var c: Dictionary = runs[k]
		bot.log_line("%s %s: run choice %d of %d: from %s way %s to %s; the run %d cells from a building (%d past its end), the eye's side %d (%d cells toward the lens, two either side)%s" % [tag, label,
			k + 1, runs.size(), c["at"], c["way"], (c["at"] as Vector2i) + (c["way"] as Vector2i) * (LW_LEAD + LW_RUN), c["run_clear"], LW_AHEAD, c["eye_clear"], LW_EYE + LW_EYE_MARGIN,
			"" if int(c["run_clear"]) <= LW_FIELD and int(c["eye_clear"]) <= LW_FIELD else " (%d or more: none in the field)" % (LW_FIELD + 1)])
	if runs.is_empty():
		bot.log_line("%s %s: NOT WALKED: no run of %d open cells side-on near %s with the run %d and the eye's side %d cells clear of every building" % [tag,
			label, LW_LEAD + LW_RUN, SQUARE, LW_RUN_CLEAR, LW_EYE_CLEAR])
		return {"verdict": "NOT WALKED (no clear run)", "shots": shots}
	var set_zoom := func() -> void:
		if view != null and not is_nan(zoom):
			view.set("_zoom_to", zoom)
			view.set("zoom", zoom)
	var run: Dictionary = {}
	var start_faults: Array = []
	for r: Dictionary in runs:
		var at: Vector2i = r["at"]
		var way: Vector2i = r["way"]
		await _pl_go(bot, at)
		await bot.settled()
		await _lk_cam(bot, yaw, true)
		set_zoom.call()
		await _lp_walk(bot, at + way * LW_LEAD, 0, 8.0)
		if view != null:
			_lp_yaw(view, yaw)
		set_zoom.call()
		await bot.until(func() -> bool:
			var h := _lw_her(bot, back)
			return h == Vector2.INF or (World.distance(bot.companion().tile, bot.cell()) <= 3 and not _lw_between(h)), 6.0)
		await bot.seconds(0.4)
		start_faults = _lens_faults(bot, view, bot.companion(), yaw)
		bot.log_line("%s %s: the run from %s way %s, me at %s, her %s from me (toward the lens, across); the lens %s" % [tag, label, at, way,
			bot.cell(), _lw_her(bot, back), "clear" if start_faults.is_empty() else "NOT clear: " + "; ".join(start_faults)])
		if start_faults.is_empty():
			run = r
			break
	if run.is_empty():
		bot.log_line("%s %s: NOT WALKED: the lens not clear at the start of each of the %d clear runs" % [tag, label, runs.size()])
		return {"verdict": "NOT WALKED (the lens not clear at every start)", "shots": shots}
	for k in stand:
		var sf := _lens_faults(bot, view, bot.me(), yaw)
		shots.append(await _lk_snap(bot, "%s_y%03d_s%d" % [prefix, int(yaw), k + 1], "standing at %s, zoom %s; %s" % [bot.cell(), view.get("zoom") if view != null else "-",
			"the lens clear" if sf.is_empty() else "VOID: " + "; ".join(sf)]))
		await bot.seconds(0.5)
	if not is_nan(quick):
		bot.log_line("%s %s: the console's quick (test-only, Main.QUICK_LEAST walks): %s" % [tag, label, str(await bot.admin("quick Tourbot %.2f 60" % quick)).strip_edges()])
		await bot.until(func() -> bool: return (bot.me().get("buffs") as Dictionary).has("speed"), 3.0)
		bot.log_line("%s %s: my buffs %s" % [tag, label, bot.me().get("buffs")])
	var to: Vector2i = (run["at"] as Vector2i) + (run["way"] as Vector2i) * (LW_LEAD + LW_RUN)
	var from: Vector2i = bot.cell()
	var pieces: Array = _lens_pieces(bot, view) if view != null and DisplayServer.get_name() != "headless" else []
	var clicked := await _lw_click(bot, to, Vector2i(-1, -1), tag)
	var t0: int = bot.now_msec()
	var n := 0
	var cells := {}
	var between := 0
	var faulty: Array = []
	var off := 0
	var clear_row: Array[bool] = []  # each still: clear (no lens fault, her not between, me on the screen)
	var boxed: Array = []  # stills taken after the camera's box turn or pull-in in this leg
	var box_seen := false
	var most_ms := 10000 if is_nan(quick) else 16000
	while n < 28 and bot.now_msec() - t0 < most_ms:
		while bot.now_msec() - t0 < (150 if is_nan(quick) else 500) * (n + 1):
			await bot.frames(1)
		n += 1
		var h := _lw_her(bot, back)
		var faults := _lens_faults(bot, view, bot.companion(), yaw, pieces)
		if _lw_between(h) or faults.any(func(x: String) -> bool: return x.contains("the body of")):
			between += 1
		if not faults.is_empty():
			faulty.append(n)
		var pt: Vector2 = _lw_screen(bot, bot.cell())
		if view != null and is_nan(pt.x):
			off += 1
		# The game's own box turn and pull-in (decision 801 amended (3), 864): the camera's state, not a tour fault; stills after it listed.
		if view != null and (bool((view.get("_turn_view") as RefCounted).get("box_off")) or bool(view.get("_box_close")) or float(view.get("_box_pull")) < 0.99):
			box_seen = true
		if box_seen:
			boxed.append(n)
		clear_row.append(faults.is_empty() and not _lw_between(h) and not (view != null and is_nan(pt.x)))
		cells[bot.cell()] = true
		var name := "%s_y%03d_%02d" % [prefix, int(yaw), n]
		var path := await _lk_snap(bot, name, "%s -> %s, clicked %s; her %s from me (toward the lens, across)%s%s" % [from, to, clicked, h,
			"" if not is_nan(pt.x) else "; me OFF the screen", "" if faults.is_empty() else "; VOID: " + "; ".join(faults)])
		shots.append(path)
		if bot.cell() == to:
			break
		if clicked.x < 0 or World.distance(bot.cell(), clicked) <= 2:
			clicked = await _lw_click(bot, to, clicked, tag)
	# GOOD: at least LW_GOOD_ROW clear stills in a row (the coordinator's 12-04 (c)), the voided ones listed after; VOID under that.
	var best := 0
	var best_at := 0
	var row := 0
	for k in clear_row.size():
		row = row + 1 if clear_row[k] else 0
		if row > best:
			best = row
			best_at = k + 2 - row
	var voided: Array = []
	for k in clear_row.size():
		if not clear_row[k]:
			voided.append(k + 1)
	var why: Array = []
	if between > 0:
		why.append("her between the lens and me in %d stills" % between)
	if not faulty.is_empty():
		why.append("the lens not clear in stills %s" % [faulty])
	if off > 0:
		why.append("me off the screen in %d stills" % off)
	if not boxed.is_empty():
		why.append("stills %s after the camera's box turn or pull-in" % [boxed])
	var good := best >= LW_GOOD_ROW and cells.size() > 1
	var short: Array = []
	if cells.size() <= 1:
		short.append("I stood on %s in every still" % bot.cell())
	if best < LW_GOOD_ROW:
		short.append("the most clear stills in a row %d, %d needed" % [best, LW_GOOD_ROW])
	var word := ("GOOD (%d clear stills in a row, %d to %d; voided %s)" % [best, best_at, best_at + best - 1, voided]) if good else "VOID (%s)" % "; ".join(short)
	if not why.is_empty():
		word += "; " + "; ".join(why)
	bot.log_line("%s %s verdict: %s; %s -> %s in %.1f s over %d cells, %d stills" % [tag, label, word, from, bot.cell(), (bot.now_msec() - t0) / 1000.0,
		cells.size(), n])
	await bot.seconds(0.8)
	return {"verdict": "GOOD" if good else "VOID", "shots": shots}


## One click of a walk leg: _lp_ahead's cell (on the screen, off any body) if it is not [param last], logged with its tick and point.
func _lw_click(bot: Node, to: Vector2i, last: Vector2i, tag: String) -> Vector2i:
	var c := _lp_ahead(bot, to)
	if c.x < 0:
		bot.log_line("%s: no cell of the route to %s on the screen from %s (tick %d): not clicked" % [tag, to, bot.cell(), World.tick])
		return last
	if c == last:
		return last
	var pt: Vector2 = _lw_screen(bot, c)
	await bot.click(c)
	bot.log_line("%s: clicked %s at the screen's (%d, %d), tick %d, me at %s" % [tag, c, int(pt.x), int(pt.y), World.tick, bot.cell()])
	return c


## Cell [param c]'s ground point on the screen (bot.screen_point), or NaN with no Client3D (headless: the look-242b headless run met
## 104 calls on a null view here).
func _lw_screen(bot: Node, c: Vector2i) -> Vector2:
	return bot.screen_point(c) if bot.main.get("_client3d") != null else Vector2(NAN, NAN)


# --- TASK 20, 12-04 (the coordinator's (1), (2) and (4)): the stand-still probe, the jog's pace, v0.1.243's look -----------------------

## The Mughouse's still names' prefix while look243 runs look229's floors ("": look229's and look242's own names).
var _mug_prefix := ""

## (1) The two spots lookwalk's 12-04 reshoot stood still on: [label, the console's start, the cell clicked, the cell the body made for,
## the keys toward the clicked cell from the start and toward the made-for cell from where the click stood, at yaw 0 (Main.wasd_vector:
## W up the screen, (-1, -1); D, (1, -1); D with S, (1, 0))]. Leg 3 starts where the reshoot's body stood after its move, (227, 220).
const SS_SPOTS := [
	["leg 2", Vector2i(228, 188), Vector2i(226, 186), Vector2i(226, 187), "w", "w"],
	["leg 3", Vector2i(227, 220), Vector2i(230, 219), Vector2i(229, 219), "d", "ds"],
]


## (1) The stand-still on open ground (lookwalk's 12-04 reshoot, legs 2 and 3: "[free] no headway" where the planner said walkable, not
## held, no step shut), probed on a local server with no window. At each spot: the click as the leg clicked it; from where that stood,
## the keys held toward the cell it made for; from the start again, the keys alone. Each try reads my body's drawn point
## (FreeNet.Own.shown) and the server's correction (Own.error) every 0.1 s, and where it makes no headway for 0.4 s names what the free
## body's collision pushes it out of (_ss_colliders) and why. Run once with the companion and once without (TOUR_SERVER_ARGS
## "--no-companions"). Headless reads no key: the keys are held through Main.test_keys_held, as controls_test holds them, under
## Net.controls "wasd" (the player's own setting), set and put back. Also (3a)'s check: Hazel's y090 stand from the 12-04 ring.
func _standstill(bot: Node) -> void:
	var tag := "VERIFY standstill"
	await bot.admin("hour 12")
	await bot.settled()
	var her: GridEntity = bot.companion()
	bot.log_line("%s: my companion %s; the server's extra args \"%s\"; the wilds in the user:// levels overlay %s, its files' key %s" % [tag, bot.label(her) if her != null else "NONE",
		OS.get_environment("TOUR_SERVER_ARGS"), Level.overlaid("wilds"), Level.files_key("wilds")])
	await _pl_go(bot, Vector2i(189, 205))
	var links := _lk_links(bot)
	bot.log_line("%s: (3a) from %s, the 12-04 ring's stand (191, 204): a link itself %s; the first link on my route there %s; the link cells within 20: %s (%d known)" % [tag, bot.cell(),
		links.has(Vector2i(191, 204)), _lk_route_link(bot, Vector2i(191, 204), links), links.filter(func(c: Vector2i) -> bool: return World.distance(c, bot.cell()) <= 20), links.size()])
	# Each try twice from the start: the second with her trailing from the first's end (pace243's second runs stood still so, 12-04).
	for spot: Array in SS_SPOTS:
		for how: String in ["click", "click after a move mid-walk", "keys from the start", "keys after a move mid-walk"]:
			var stood: Vector2 = await _ss_try(bot, tag, spot, how, true)
			if stood != Vector2.INF and how.begins_with("click"):
				await _ss_try(bot, tag, spot, "keys from where the click stood", false)
	# Through a link as a player goes (can a player meet it?): walked in at the Mughouse's door from 8 cells off, then at once a click
	# across its common room, watched as each try is.
	var door := _lp_link(bot, "umbrage_tavern")
	for k in 2:
		await _pl_go(bot, door + Vector2i(8, 0))
		await bot.settled()
		bot.log_line("%s link %d: from %s to the Mughouse's door %s by a click" % [tag, k + 1, bot.cell(), door])
		await bot.click(door)
		await bot.until(func() -> bool: return bot.zone() == "umbrage_tavern", 8.0)
		var t_in: int = bot.now_msec()
		await bot.until(func() -> bool: return bot.me() != null and bot.me().get("free_view") is Main.FreeNet.Own, 4.0)
		bot.log_line("%s link %d: in %s at %s, my replay there after %.1f s" % [tag, k + 1, bot.zone(), bot.cell(), (bot.now_msec() - t_in) / 1000.0])
		if bot.zone() == "umbrage_tavern" and bot.me() != null:
			var inside: Array = ["link %d" % (k + 1), bot.cell(), LK_IN_MUG + Vector2i(3, 0), LK_IN_MUG + Vector2i(2, 0), "", ""]
			await _ss_try(bot, tag, inside, "click at once after the door", false)
	bot.log_line("%s: the server's [free] lines: %s" % [tag, bot.server_lines("[free]").slice(-12)])
	bot.log_line("%s verdict (joined, one client, no window): server script errors %d" % [tag, bot.server_lines("SCRIPT ERROR").size()])


## The count fault without the console (the coordinator's TASK 20, 12-04, (2)): can a player meet it? Each, no window, on a local
## server, then a click and the keys held from where I stand, watched as _standstill's tries are (_ss_try: a stand-still's lines
## name the replay's unapplied commands and the server's acked):
##   (b) a reconnect while a click walk is going (Net.reconnect, as the menu's reconnect does);
##   (a) a death while the keys are held and walking, brought back in the wilds in the same frame (the server's
##       --test-die-travel=SS2_DIE_TICK,wilds: the harshest death, its commands still going; the game's own deaths go down first);
##   (d) a zone edge crossed at a jog, by a click and with the keys held (the wilds' east edge to the hills, (239, 128)).
## (c) from the code, the travels the game itself gives inside one zone: none while walking (main.gd's in-zone re-joins are the
## near-death return by a keeper, 26971, and the respawn, 7288, both after the body is down; the rest are the console's and
## test flags'). Run with TOUR_SERVER_ARGS="--test-die-travel=900,wilds".
const SS2_DIE_TICK := 900
const SS2_RUN_FROM := Vector2i(228, 207)
const SS2_RUN_TO := Vector2i(218, 217)
const SS2_EDGE := Vector2i(239, 128)


func _standstill2(bot: Node) -> void:
	var tag := "VERIFY standstill2"
	await bot.admin("hour 12")
	await bot.settled()
	bot.log_line("%s: the server's extra args \"%s\"; (c) in-zone travels the game gives while walking: none found in the code (the near-death return and the respawn re-join a body already down)" % [tag,
		OS.get_environment("TOUR_SERVER_ARGS")])
	# (b) a reconnect mid-walk.
	for how: String in ["click", "keys"]:
		await _pl_go(bot, SS2_RUN_FROM)
		await bot.settled()
		await bot.click(SS2_RUN_TO)
		await bot.seconds(0.6)
		var own0: Variant = bot.me().get("free_view")
		bot.log_line("%s (b) %s: walking at %s (%d commands unapplied): reconnect now" % [tag, how, own0.shown(bot.me()) if own0 != null else "-",
			(own0.pending as Array).size() if own0 != null else -1])
		var authed: int = bot.server_lines("authenticated as Tourbot").size()
		var t0: int = bot.now_msec()
		Net.reconnect()
		await bot.until(func() -> bool: return bot.server_lines("authenticated as Tourbot").size() > authed, 20.0)
		await bot.until(func() -> bool: return bot.me() != null and bot.me().get("free_view") is Main.FreeNet.Own, 20.0)
		bot.log_line("%s (b) %s: back at %s after %.1f s" % [tag, how, bot.cell(), (bot.now_msec() - t0) / 1000.0])
		await _ss_try(bot, tag, _ss2_spot(bot, "(b) reconnect", Vector2i(-1, 1)), how + " at once after the reconnect", false)
	# (a) a death while walking, keys held through it.
	if World.tick > SS2_DIE_TICK - 12:
		bot.log_line("%s (a): MISSED, the tick %d is past the death's %d" % [tag, World.tick, SS2_DIE_TICK])
	else:
		await _pl_go(bot, SS2_RUN_FROM)
		await bot.settled()
		await bot.until(func() -> bool: return World.tick >= SS2_DIE_TICK - 10, 120.0)
		Net.controls = "wasd"
		bot.main.set("test_keys_held", "w")
		var me0: Variant = bot.me()
		bot.log_line("%s (a): the keys \"w\" held from %s at tick %d; the death at %d" % [tag, bot.cell(), World.tick, SS2_DIE_TICK])
		await bot.until(func() -> bool: return bot.me() != null and not is_same(bot.me(), me0) and bot.me().get("free_view") is Main.FreeNet.Own, 20.0)
		bot.log_line("%s (a): back at %s in %s at tick %d (the server: %s), the keys still held" % [tag, bot.cell(), bot.zone(), World.tick, bot.server_lines("[test]").slice(-1)])
		bot.main.set("test_keys_held", "")
		await _ss_try(bot, tag, _ss2_spot(bot, "(a) death", Vector2i(-1, -1)), "keys held through the death", false)
		Net.controls = "click"
		await _ss_try(bot, tag, _ss2_spot(bot, "(a) death", Vector2i(-1, -1)), "click after the death", false)
	# (d) a zone edge at a jog.
	for how: String in ["click", "keys"]:
		await _pl_go(bot, SS2_EDGE + Vector2i(-10, 0))
		await bot.settled()
		bot.log_line("%s (d) %s: from %s to the edge %s at a jog" % [tag, how, bot.cell(), SS2_EDGE])
		if how == "keys":
			Net.controls = "wasd"
			bot.main.set("test_keys_held", "ds")
		else:
			await bot.click(SS2_EDGE)
		await bot.until(func() -> bool: return bot.zone() != "wilds", 8.0)
		await bot.until(func() -> bool: return bot.me() != null and bot.me().get("free_view") is Main.FreeNet.Own, 10.0)
		bot.main.set("test_keys_held", "")
		bot.log_line("%s (d) %s: in %s at %s" % [tag, how, bot.zone(), bot.cell()])
		if bot.zone() == "wilds":
			continue
		await _ss_try(bot, tag, _ss2_spot(bot, "(d) edge", Vector2i(1, 0)), how + " at once over the edge", false)
	Net.controls = "click"
	bot.log_line("%s verdict (joined, one client, no window): server script errors %d" % [tag, bot.server_lines("SCRIPT ERROR").size()])


## Look243's jogs on the Lenovo (12-04): each stood on one cell after a walk leg made under the console's quick. The ways a player could
## leave the counts apart that way, each then watched as _standstill's tries are (_ss_try: a stand-still's lines name the replay's
## unapplied commands and the server's acked): (e1) the console's move while a slowed walk is still going (the Lenovo's, the guard's
## 4 s run out); (e2) the same with the guard waiting for my body to stand; (e3) a slow ending mid-walk, no move; (e4) a speed buff
## ending mid-walk, no move; (e5) a move whose cell is off the level's floor ("nearest walkable"), standing; (e6) a move onto my
## companion's cell, standing. The buffs' ends first, on a fresh join (e3 after e1's stall read the counts apart, 12-04). Run with TOUR_SERVER_ARGS="--test-hp --run-marker=tour-verify" (the console's quick is test-only).
func _standstill3(bot: Node) -> void:
	var tag := "VERIFY standstill3"
	await bot.admin("hour 12")
	await bot.settled()
	for e: Array in [["e3", -0.75, 2], ["e4", 0.6, 1]]:
		await _pl_go(bot, SS2_RUN_FROM)
		await bot.settled()
		await bot.seconds(1.0)
		bot.log_line("%s (%s): %s" % [tag, e[0], str(await bot.admin("quick Tourbot %.2f %d" % [e[1], e[2]])).strip_edges()])
		await bot.until(func() -> bool: return (bot.me().get("buffs") as Dictionary).has("speed"), 3.0)
		await _ss_try(bot, tag, _ss3_spot(bot, "(%s) the buff ending mid-walk" % e[0], Vector2i(-1, 1), 8), "click", false)
		bot.log_line("%s (%s): my buffs at the end %s" % [tag, e[0], bot.me().get("buffs")])
	for e: String in ["e2", "e1"]:
		await _pl_go(bot, SS2_RUN_FROM)
		await bot.settled()
		await bot.seconds(1.0)
		bot.log_line("%s (%s): %s" % [tag, e, str(await bot.admin("quick Tourbot -0.75 60")).strip_edges()])
		await bot.until(func() -> bool: return (bot.me().get("buffs") as Dictionary).has("speed"), 3.0)
		# The slowed walk itself watched (4 s, 10 cells asked: still walking at its end).
		await _ss_try(bot, tag, _ss3_spot(bot, "(%s) the slowed walk" % e, Vector2i(-1, 1), 10), "click", false)
		bot.log_line("%s (%s): walking slowed at %s, my buffs %s: the console's move to (230, 205) %s" % [tag, e, bot.cell(), bot.me().get("buffs"),
			"now" if e == "e1" else "once my body stands"])
		await _pl_go(bot, Vector2i(230, 205), e == "e2")
		await bot.settled()
		await bot.seconds(1.0)
		bot.log_line("%s (%s): at %s, my buffs %s" % [tag, e, bot.cell(), bot.me().get("buffs")])
		await _ss_try(bot, tag, _ss3_spot(bot, "(%s) after the move" % e, Vector2i(-1, 1), 3), "click", false)
	await _pl_go(bot, SS2_RUN_FROM)
	await bot.settled()
	bot.log_line("%s (e5): standing at %s; the console's move to (230, 205), off the level's floor: %s" % [tag, bot.cell(), World.is_walkable(Vector2i(230, 205))])
	await _pl_go(bot, Vector2i(230, 205))
	await bot.settled()
	await bot.seconds(1.0)
	await _ss_try(bot, tag, _ss3_spot(bot, "(e5) after a move off the floor", Vector2i(-1, 1), 3), "click", false)
	var her: GridEntity = bot.companion()
	if her != null:
		var hers: Vector2i = her.tile
		bot.log_line("%s (e6): standing at %s; the console's move onto her cell %s" % [tag, bot.cell(), hers])
		await _pl_go(bot, hers)
		await bot.settled()
		await bot.seconds(1.0)
		bot.log_line("%s (e6): at %s, her at %s" % [tag, bot.cell(), bot.companion().tile if bot.companion() != null else "-"])
		await _ss_try(bot, tag, _ss3_spot(bot, "(e6) after a move onto her cell", Vector2i(-1, 1), 3), "click", false)
	bot.log_line("%s verdict (joined, one client, no window): server script errors %d" % [tag, bot.server_lines("SCRIPT ERROR").size()])


## _ss2_spot's, [param n] cells on (clicked), n - 1 made for.
func _ss3_spot(bot: Node, label: String, way: Vector2i, n: int) -> Array:
	var sp := _ss2_spot(bot, label, way)
	sp[2] = bot.cell() + way * n
	sp[3] = bot.cell() + way * (n - 1)
	return sp


## A _ss_try spot from where I stand, [param way] on: [label, here, 3 on (clicked), 2 on (made for), the keys for [param way] at yaw 0
## twice] ("w" (-1, -1), "a" (-1, 1), "ds" (1, 0)).
func _ss2_spot(bot: Node, label: String, way: Vector2i) -> Array:
	var keys := {Vector2i(-1, -1): "w", Vector2i(-1, 1): "a", Vector2i(1, 0): "ds"}.get(way, "w") as String
	return [label, bot.cell(), bot.cell() + way * 3, bot.cell() + way * 2, keys, keys]


## One try of _standstill's at [param spot] by [param how] ("click", or keys), from the console's start when [param from_start]:
## the point it stood without headway 0.4 s, or Vector2.INF if it never did.
func _ss_try(bot: Node, tag: String, spot: Array, how: String, from_start: bool) -> Vector2:
	var label := "%s %s, %s" % [tag, spot[0], how]
	if from_start:
		await _pl_go(bot, spot[1])
		await bot.settled()
		await bot.seconds(1.0)
		if how.contains("mid-walk"):
			# The reshoot's legs 2 and 3: the console's move came while the leg before was still walking.
			await bot.click(spot[2])
			await bot.seconds(0.4)
			var own0: Variant = bot.me().get("free_view")
			bot.log_line("%s: walking (%s, %d commands unapplied): the console's move back to %s now" % [label, own0.shown(bot.me()) if own0 != null else "-",
				(own0.pending as Array).size() if own0 != null else -1, spot[1]])
			await _pl_go(bot, spot[1], false)
			await bot.settled()
			await bot.seconds(1.0)
	var me: GridEntity = bot.me()
	var own: Variant = me.get("free_view")
	if not own is Main.FreeNet.Own:
		bot.log_line("%s: no free view of my own (%s): not tried" % [label, own])
		return Vector2.INF
	var target := Vector2(spot[3])
	var keys := how.begins_with("keys")
	var held: String = spot[4] if from_start else spot[5]
	var way: Vector2 = Main.wasd_vector(Main.key_vector(held), 0.0).normalized()
	bot.log_line("%s: start %s (drawn %s), making for %s toward %s%s; her %s; %s" % [label, bot.cell(), own.shown(me), spot[3], spot[2],
		", the keys \"%s\" (%s)" % [held, way] if keys else "", _ss_her(bot), _ss_round(bot, spot[3])])
	var controls0: String = Net.controls
	if keys:
		Net.controls = "wasd"
		bot.main.set("test_keys_held", held)
	else:
		await bot.click(spot[2])
	var t0: int = bot.now_msec()
	var p0: Vector2 = own.shown(me)
	var best := -INF
	var near := INF
	var best_at := t0
	var stood := Vector2.INF
	var samples: Array = []
	var last_ms := t0
	var gap_most := 0
	while bot.now_msec() - t0 < 4000:
		await bot.seconds(0.1)
		gap_most = maxi(gap_most, bot.now_msec() - last_ms)
		last_ms = bot.now_msec()
		if not is_instance_valid(me):
			break
		var p: Vector2 = own.shown(me)
		var gap := p.distance_to(target)
		near = minf(near, gap)
		# Headway: along the keys' way when held, else toward the cell made for (as Main._free_no_headway reads a click route).
		var ahead := (p - p0).dot(way) if keys else -gap
		if ahead > best + 0.05:
			best = ahead
			best_at = bot.now_msec()
		if samples.size() < 40:
			samples.append("%.1f %s err %.2f" % [(bot.now_msec() - t0) / 1000.0, p, (own.error as Vector2).length()])
		# Arrived by my tile, not my drawn body alone (standstill3's e1, 12-04: the body drawn there while the server held my tile back).
		if (not keys and (bot.cell() == spot[2] or (gap < 0.3 and World.distance(bot.cell(), spot[3]) <= 1))) or (keys and (p - p0).length() > 3.0):
			break
		if stood == Vector2.INF and bot.now_msec() - best_at >= 400:
			stood = p
			await _ss_name(bot, label, p, way if keys else (target - p).normalized())
	if keys:
		bot.main.set("test_keys_held", "")
		Net.controls = controls0
	await bot.seconds(0.5)
	bot.log_line("%s: end %s (drawn %s) after %.1f s, within %.2f of %s at best; the longest frame gap %d ms; %s; samples %s" % [label, bot.cell(),
		own.shown(me) if is_instance_valid(me) else "-", (bot.now_msec() - t0) / 1000.0, near, spot[3], gap_most, "STOOD at %s" % stood if stood != Vector2.INF else "no stand-still", samples])
	return stood


## A stand-still's lines at my drawn point [param p] going [param intent]: the cell held, the server's correction (Own.error), her cell,
## what the free body's collision pushes it out of (_ss_colliders), and the bodies within 2, my client's and the server's.
func _ss_name(bot: Node, label: String, p: Vector2, intent: Vector2) -> void:
	var me: GridEntity = bot.me()
	var own: Variant = me.get("free_view")
	var hits := _ss_colliders(bot, p, intent)
	var her: GridEntity = bot.companion()
	var c := Vector2i(roundi(p.x), roundi(p.y))
	bot.log_line("%s: NO HEADWAY 0.4 s at %s (cell held %s, my tile %s, the server's correction %s), going %s; her %s%s; the free body is pushed out of: %s" % [label, p,
		World.free_cell(me, p), me.tile, own.error if own != null else "-", intent, _ss_her(bot),
		(", her intent %s" % (her.call("intent_name") if her.has_method("intent_name") else "-")) if her != null and is_instance_valid(her) else "",
		"; ".join(hits) if not hits.is_empty() else "NOTHING (the collision at that point pushes nothing)"])
	if own != null:
		var pend: Array = own.pending
		bot.log_line("%s: my replay there (FreeNet.Own): %d commands the server has not applied (seq %s to %s, next %d), the server's last state %s, held by the server until tick %.1f (now %d)%s, %d corrections" % [label,
			pend.size(), pend[0].get("seq") if not pend.is_empty() else "-", pend[-1].get("seq") if not pend.is_empty() else "-", own.next_seq, own.server, own.hold_until, World.tick,
			" (HELD)" if float(own.hold_until) > float(World.tick) else "", own.corrections])
	bot.log_line("%s: bodies within 2 there, my client's: %s; the server's (the console's bodies and companions): %s" % [label, bot.seen().filter(func(e: GridEntity) -> bool:
		return is_instance_valid(e) and World.distance(e.tile, c) <= 2).map(func(e: GridEntity) -> String: return "%s %s" % [bot.label(e), e.tile]), await _ss_server_near(bot, c)])


## The bodies the server has within 3 of [param c] in the wilds (the console's "bodies wilds <kind>" for animals, residents and monsters,
## and "companions"), for a stand-still's line: what the server holds that my client may not.
func _ss_server_near(bot: Node, c: Vector2i) -> Array:
	var out: Array = []
	for kind: String in ["animal", "resident", "monster"]:
		for l: String in str(await bot.admin("bodies wilds %s" % kind)).split("\n"):
			var at := l.get_slice(" at ", 1)
			if at.contains(","):
				var cell := Vector2i(at.get_slice(",", 0).to_int(), at.get_slice(",", 1).to_int())
				if World.distance(cell, c) <= 3:
					out.append("%s %s" % [kind, l.strip_edges()])
	for l: String in str(await bot.admin("companions")).split("\n"):
		if l.contains(" in wilds at "):
			out.append(l.get_slice(" hp ", 0).strip_edges())
	return out


## My companion's cell and distance from me, or "none".
func _ss_her(bot: Node) -> String:
	var her: GridEntity = bot.companion()
	return "%s, %d from me" % [her.tile, World.distance(her.tile, bot.cell())] if her != null and is_instance_valid(her) else "none"


## The cells round [param c] a free body meets: those not walkable, and the height steps out of [param c], for a try's first line.
func _ss_round(bot: Node, c: Vector2i) -> String:
	var shut: Array = []
	var steps: Array = []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var n: Vector2i = c + Vector2i(dx, dy)
			if not World.is_walkable(n):
				shut.append("%s (%s)" % [n, _ss_cell(bot, n)])
			elif n != c and World.height_step(c, Vector2i(dx, dy)) != 0:
				steps.append("%s %d" % [n, World.height_step(c, Vector2i(dx, dy))])
	return "round %s: not walkable %s; height steps from it %s" % [c, shut if not shut.is_empty() else "none", steps if not steps.is_empty() else "none"]


## What cell [param c] is to a free body: water, solid, in a building, its height, and what the level lays on it (_rs_place_look).
func _ss_cell(bot: Node, c: Vector2i) -> String:
	var bits: Array = []
	if World.is_water(c):
		bits.append("water")
	if World._solid.has(c):
		bits.append("solid")
	var b := Companion.building_at(c)
	if not b.is_empty():
		bits.append("in %s %s" % [b.get("slot", "?"), b.get("rect", "")])
	bits.append("height %d, %.2f m" % [World.height_at(c), World.elevation_at(c)])
	bits.append(_rs_place_look(bot, c, 0))
	return ", ".join(bits)


## What my free body at [param p] going [param intent] is pushed out of, as World._free_resolve asks it (effects off: no door opened,
## nothing shifted): each edge it reaches that a step from its side could not cross (_free_off_edge), with why (_ss_why); each cell
## another holds that it may not pass (_free_off_cell), the holder by name; with the push each gives.
func _ss_colliders(bot: Node, p: Vector2, intent: Vector2) -> Array:
	var me: GridEntity = bot.me()
	var c := Vector2i(roundi(p.x), roundi(p.y))
	var out: Array = []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var cell: Vector2i = c + Vector2i(dx, dy)
			for dir: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var o: Vector2 = World._free_off_edge(me, p, cell, dir, intent, false)
				if o != p:
					var offset: float = (p.x if dir.x == 1 else p.y) - (float(cell.x if dir.x == 1 else cell.y) + 0.5)
					var side: Vector2i = cell if offset < 0.0 else cell + dir
					var way: Vector2i = dir if offset < 0.0 else -dir
					out.append("the edge from %s to %s (%s), pushing %s" % [side, side + way, _ss_why(bot, side, way), o - p])
			var q: Vector2 = World._free_off_cell(me, p, cell, intent, false, true)
			if q != p:
				var other: Variant = World._occupancy.get(cell)
				out.append("%s holding %s, pushing %s" % [bot.label(other) if other is GridEntity else str(other), cell, q - p])
	return out


## Why the step from [param side] the way [param way] is shut to a free body (World._terrain_blocks_step's parts).
func _ss_why(bot: Node, side: Vector2i, way: Vector2i) -> String:
	var to := side + way
	var bits: Array = []
	if not World.is_walkable(to):
		bits.append("%s not walkable: %s" % [to, _ss_cell(bot, to)])
	var hs: int = World.height_step(side, way)
	if hs != 0:
		bits.append("a height step %d (%.2f m to %.2f m)" % [hs, World.elevation_at(side), World.elevation_at(to)])
	var ek: int = World.edge_kind(side, way)
	if ek != Terrain.Edge.OPEN:
		bits.append("the edge a %s" % str(Terrain.Edge.keys()[ek]).to_lower())
	return "; ".join(bits) if not bits.is_empty() else "shut, no part named"


## (2) The jog's pace by the clock, no window: each body and weapon (axecarry's rows), twice, a click from PC_FROM to PC_TO as axecarry
## runs it, each cell's tick read on my client (World.tick, 10 a second) and its time; the steady pace from the 2nd cell to the 7th as
## axecarry reads it, by ticks and by the clock; beside it the code's own pace on that line (World.TICK_RATE / World.step_ticks for my
## body each cell: its move_ticks, load, winded, buffs and the ground), and what I carry where (load_arms, load_body, mass).
const PC_FROM := Vector2i(205, 211)
const PC_TO := Vector2i(196, 211)
const PC_ROWS := [
	["man", &"male", "seed=11 build=middling hair=cropped hair_colour=brown beard=none", ["battle_axe", "giant_axe"]],
	["woman", &"female", "seed=11 build=middling hair=bound hair_colour=brown", ["battle_axe", "giant_axe", "pick"]],
]


func _pace243(bot: Node) -> void:
	var tag := "VERIFY pace243"
	await bot.admin("hour 12")
	await bot.settled()
	for row: Array in PC_ROWS:
		if not await _lk_join(bot, row[1], row[2], "%s %s" % [tag, row[0]]):
			continue
		for w: String in row[3]:
			for tries in 3:
				if str(bot.me().get("slots")[Items.RIGHT_HAND]) == "":
					break
				World.command(bot.me(), "drop", {})
				await bot.seconds(0.6)
			bot.log_line("%s %s %s: give %s" % [tag, row[0], w, str(await bot.admin("give Tourbot %s" % w)).strip_edges()])
			await bot.until(func() -> bool: return str(bot.me().get("slots")[Items.RIGHT_HAND]) == w, 4.0)
			for k in 2:
				await _pc_run(bot, "%s %s %s run %d" % [tag, row[0], w, k + 1])
	bot.log_line("%s verdict (joined, one client, no window): server script errors %d" % [tag, bot.server_lines("SCRIPT ERROR").size()])


func _pc_run(bot: Node, label: String) -> void:
	await _pl_go(bot, PC_FROM)
	await bot.settled()
	await bot.seconds(1.0)
	var me: GridEntity = bot.me()
	var code: Array = []
	for x in range(PC_FROM.x, PC_TO.x, -1):
		code.append(snappedf(World.TICK_RATE / World.step_ticks(me, Vector2i(-1, 0), Vector2i(x, PC_FROM.y)), 0.01))
	bot.log_line("%s: body %s, hands %s / %s, armour '%s'; load arms %s kg, body %s kg, mass %s (base %s); walk_load %.3f, winded %s, buffs %s; the code's pace each cell west from %s: %s tiles/s" % [label,
		me.get("body"), me.get("slots")[Items.RIGHT_HAND], me.get("slots")[Items.LEFT_HAND], me.get("slots")[Items.ARMOUR], me.load_arms, me.load_body, me.mass, me.base_mass,
		World.walk_load(me), me.winded, me.get("buffs"), PC_FROM, code])
	var t0: int = bot.now_msec()
	await bot.click(PC_TO)
	var at: Array = [[bot.cell(), World.tick, 0]]
	var own: Variant = me.get("free_view")
	var best := INF
	var best_at: int = bot.now_msec()
	var named := false
	while bot.now_msec() - t0 < 8000 and bot.cell() != PC_TO:
		await bot.frames(1)
		if bot.cell() != at[-1][0]:
			at.append([bot.cell(), World.tick, bot.now_msec() - t0])
		var p: Vector2 = own.shown(me) if own != null else Vector2(bot.cell())
		if p.x < best - 0.05:
			best = p.x
			best_at = bot.now_msec()
		elif not named and bot.now_msec() - best_at >= 400:
			named = true
			await _ss_name(bot, label, p, Vector2(-1, 0))
	var two: Array = []
	var seven: Array = []
	for a: Array in at:
		var on := absi((a[0] as Vector2i).x - PC_FROM.x)
		if on == 2 and two.is_empty():
			two = a
		if on == 7 and seven.is_empty():
			seven = a
	var by_ticks := 5.0 / ((int(seven[1]) - int(two[1])) / float(World.TICK_RATE)) if not two.is_empty() and not seven.is_empty() and int(seven[1]) > int(two[1]) else 0.0
	var by_clock := 5.0 / ((int(seven[2]) - int(two[2])) / 1000.0) if not two.is_empty() and not seven.is_empty() and int(seven[2]) > int(two[2]) else 0.0
	bot.log_line("%s: the steady pace (the 2nd cell to the 7th) %.2f tiles/s by ticks, %.2f by the clock; %d cells, at %s in %.1f s; cells [cell, tick, ms] %s" % [label, by_ticks, by_clock,
		at.size() - 1, bot.cell(), (bot.now_msec() - t0) / 1000.0, at])


## Joined again as [param body] with [param look] (axecarry's _join: the settings pointed at the run's own folder, Net.reconnect);
## false, logged, when it did not come back as that body.
func _lk_join(bot: Node, body: StringName, look: String, tag: String) -> bool:
	Net.set("_settings_override", (bot.own_dir() as String).path_join("settings_tour.cfg"))
	Net.player_body = body
	Net.player_look = Net.tidy_look(look)
	var authed: int = bot.server_lines("authenticated as Tourbot").size()
	Net.reconnect()
	await bot.until(func() -> bool: return bot.server_lines("authenticated as Tourbot").size() > authed, 20.0)
	await bot.seconds(2.0)
	var ok: bool = await bot.until(func() -> bool: return bot.me() != null and bot.me().get("body") == body, 30.0)
	await bot.settled()
	bot.log_line("%s: joined again as %s (look '%s'): %s" % [tag, body, Net.player_look, "yes" if ok else "NO, body %s" % (bot.me().get("body") if bot.me() != null else "nobody")])
	return ok


## (4) v0.1.243's look, only what changed (the coordinator's TASK 20, 12-04): (a) the Mughouse's three floors at noon and 21:00 from the
## named section's mug stands (look229's A alone, stills look243_mug_*; 946 amended (3)); (b) the woman player in her tunic (419 amended
## (13): its hem flares) standing, walking and jogging at the low camera's zoom 0.4 and 1.0, then with a jerkin on (leather armour, the
## flare off under it); each a leg of lookwalk's (_lw_leg: a run clear of every building from the level, the lens read each still),
## stills look243_woman_<tunic|jerkin>_z<04|10>_<walk|jog>_*, two standing at the start of each walk. The walk is the console's
## quick at Main.QUICK_LEAST (test-only: TOUR_SERVER_ARGS "--test-hp"). Another player's woman seen from a second joined client (TASK 24,
## 12-08): under remote_shot.sh --tour-bots 2 first, before the rest (_l3_other): bot 2 joins again as the woman in her tunic and walks
## clicked runs of L3_RUN cells by the square and back, bot 1 standing by; bot 1's stills of her (_look_snap: her clip and mine by
## name, the lens read) at zoom 0.4 and 1.0, standing and each 0.3 s of each walk, look243_other_z<04|10>_*. Under tour.sh (one
## client) it says so and is not shot.
const L3_RUN := 6
const LK_WOMAN_LOOK := "seed=11 build=middling hair=bound hair_colour=brown"


func _look243(bot: Node) -> void:
	var tag := "VERIFY look243"
	if bot.has_method("tour_bot") and bool(bot.get("_two_bots")):
		await _l3_other(bot, tag)
		if _vb_bot(bot) == 2:
			# Joined till bot 1's run ends (the runner's game is bot 1's).
			await bot.wait_mark("l3_done", 1500.0)
			return
	else:
		bot.log_line("%s: another player's woman seen from a second joined client: NOT SHOT (tour.sh joins one client)" % tag)
	_mug_prefix = "look243"
	await _look229(bot, true)
	_mug_prefix = ""
	await _pl_go(bot, SQUARE)
	if not await _lk_join(bot, &"female", LK_WOMAN_LOOK, tag):
		return
	await bot.admin("hour 12")
	await bot.settled()
	var view: Node = bot.main.get("_client3d")
	var field := _lw_building_field(bot)
	var verdicts: Array = []
	for outfit: String in ["tunic", "jerkin"]:
		if outfit == "jerkin":
			await _lk_wear(bot, "leather_armour", tag)
		bot.log_line("%s %s: body %s, armour '%s', look '%s'" % [tag, outfit, bot.me().get("body"), bot.me().get("slots")[Items.ARMOUR], Net.player_look])
		for zoom: float in [0.4, 1.0]:
			for gait: String in ["walk", "jog"]:
				var nm := "look243_woman_%s_z%02d_%s" % [outfit, int(round(zoom * 10.0)), gait]
				var got: Dictionary = await _lw_leg(bot, view, tag, "%s zoom %.1f %s" % [outfit, zoom, gait], 0.0, false, field, zoom, nm,
					Main.QUICK_LEAST if gait == "walk" else NAN, 2 if gait == "walk" else 0)
				verdicts.append("%s %s" % [nm, got["verdict"]])
	bot.log_line("%s verdict (joined, %s): server script errors %d; legs %s" % [tag, "two clients" if bot.has_method("tour_bot") and bool(bot.get("_two_bots")) else "one client",
		bot.server_lines("SCRIPT ERROR").size(), verdicts])
	if bot.has_method("tour_bot") and bool(bot.get("_two_bots")):
		bot.mark("l3_done")


## Another player's woman seen from the second game (TASK 24): bot 2 the woman walking, bot 1 its lens on her (see _look243's head).
func _l3_other(bot: Node, tag0: String) -> void:
	var n := _vb_bot(bot)
	var tag := "%s other bot%d" % [tag0, n]
	var at := SQUARE + Vector2i(2, 0)
	if n == 2:
		bot.mark("l3_joined2")
		if not await bot.wait_mark("l3_go", 240.0):
			return
		if not await _lk_join(bot, &"female", LK_WOMAN_LOOK, tag):
			bot.mark("l3_ready")
			return
		bot.log_line("%s console: %s" % [tag, await bot.admin("move Tourbot2 %d %d wilds" % [at.x, at.y])])
		await bot.until(func() -> bool: return World.distance(bot.cell(), at) <= 2, 10.0)
		await bot.settled()
		bot.mark("l3_ready")
		for k in 4:
			if not await bot.wait_mark("l3_walk_%d" % k, 240.0):
				return
			var to: Vector2i = bot.cell() + (Vector2i(L3_RUN, 0) if k % 2 == 0 else Vector2i(-L3_RUN, 0))
			var there: bool = await _lp_walk(bot, to, 0, 15.0)
			bot.log_line("%s walk %d to %s: %s, at %s" % [tag, k, to, there, bot.cell()])
			await bot.seconds(1.0)
			bot.mark("l3_walked_%d" % k)
		return
	if not await bot.wait_mark("l3_joined2", 240.0):
		bot.log_line("%s: NOT SHOT (bot 2 never joined)" % tag)
		return
	await bot.admin("hour 12")
	await _pl_go(bot, at + Vector2i(0, 5))
	await bot.settled()
	bot.mark("l3_go")
	await bot.wait_mark("l3_ready", 120.0)
	await bot.until(func() -> bool: return bot.seen().any(func(e: GridEntity) -> bool: return e is Player and e != bot.me() and e.spawned), 20.0)
	var her: GridEntity = null
	for e: GridEntity in bot.seen():
		if e is Player and e != bot.me() and e.spawned:
			her = e
	if her == null:
		bot.log_line("%s: NOT SHOT (bot 2's body not drawn here)" % tag)
		return
	bot.log_line("%s: bot 2 at %s, body %s, look '%s'; me at %s" % [tag, her.tile, her.get("body"), her.get("look"), bot.cell()])
	var view: Node = bot.main.get("_client3d")
	var shots := 0
	for k in 4:
		var zoom := 0.4 if k < 2 else 1.0
		await _lk_cam(bot, NAN, true)
		if view != null:
			view.set("_zoom_to", zoom)
			view.set("zoom", zoom)
		await bot.seconds(0.5)
		var base := "look243_other_z%02d_w%d" % [int(round(zoom * 10.0)), k]
		if k % 2 == 0:
			await _look_snap(bot, view, base + "_stand", her)
			shots += 1
		bot.mark("l3_walk_%d" % k)
		var t0: int = bot.now_msec()
		var i := 0
		while bot.now_msec() - t0 < 6000 and not FileAccess.file_exists(str(bot.out_dir).path_join("sync").path_join("l3_walked_%d" % k)):
			i += 1
			await _look_snap(bot, view, "%s_%02d" % [base, i], her)
			shots += 1
			await bot.seconds(0.3)
		await bot.wait_mark("l3_walked_%d" % k, 30.0)
	bot.log_line("%s: %d stills of another player's woman from the second game" % [tag, shots])


## [param id] worn: the console's give (test-only setup, logged), which puts armour on when the slot is empty; else worn from the pack by
## the equip command, logged (axecarry's _wear's fallback).
func _lk_wear(bot: Node, id: String, tag: String) -> void:
	bot.log_line("%s: give %s: %s" % [tag, id, str(await bot.admin("give Tourbot %s" % id)).strip_edges()])
	if not await bot.until(func() -> bool: return str(bot.me().get("slots")[Items.ARMOUR]) == id, 3.0):
		var slots: Array = bot.me().get("slots")
		for s: int in World.pack_slots(bot.me()):
			if s < slots.size() and str(slots[s]) == id:
				bot.log_line("%s: %s in the pack slot %d: worn by the equip command (not a press)" % [tag, id, s])
				World.command(bot.me(), "equip", {"slot": s})
				break
		await bot.until(func() -> bool: return str(bot.me().get("slots")[Items.ARMOUR]) == id, 3.0)
	bot.log_line("%s: armour now '%s'" % [tag, bot.me().get("slots")[Items.ARMOUR]])
	await bot.seconds(1.0)


var _lk_tele: Array = []


func _lk_on_tele(_id: int, data: Dictionary) -> void:
	_lk_tele.append({"tick": World.tick, "kind": str(data.get("kind", "")), "source": str(data.get("source", "")), "lands_tick": int(data.get("lands_tick", -1)), "done": false, "cells": data.get("cells", [])})


## The camera side-on to the line from [param from] along [param way] (enemy-ai: across the lunge, not down it), low, nearest.
func _lk_side(bot: Node, way: Vector2) -> float:
	var view: Node = bot.main.get("_client3d")
	if view == null or way.length() == 0.0:
		return NAN
	var yaw := fposmod(-45.0 - rad_to_deg(way.angle()), 360.0)
	Net.set_camera_low(true, false)
	_look_zoom(bot, view)
	for key: String in ["yaw", "_yaw_step", "_ease_from", "_ease_to"]:
		view.set(key, yaw)
	view.set("_ease_t", 1.0)
	return yaw


func _lookcrouch(bot: Node, outdoors := false) -> void:
	var tag := "VERIFY lookcrouch" + ("_open" if outdoors else "")
	await bot.admin("hour 10")
	if bot.main.has_signal("telegraph_started") and not bot.main.telegraph_started.is_connected(_lk_on_tele):
		bot.main.telegraph_started.connect(_lk_on_tele)
	if not outdoors:
		await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
		await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	var me_name: String = bot.me().name
	var robber_like := func(e: GridEntity) -> bool: return e is Monster and int(e.get("hp")) > 0 and (("robber" in String(e.name).to_lower()) or (outdoors and String(e.name).begins_with("Foe")))
	if outdoors:
		# enemy-ai 11-13: face him (east) before he comes and hold it; facing south he stands side-on and backstabs, no lunge.
		await bot.admin("hp %s 20" % me_name)
		var east: Vector2i = bot.cell() + Vector2i(1, 0)
		await bot.walk_to(east, 0, 6.0)
		await bot.seconds(0.3)
		bot.log_line("%s faced east: at %s, facing %s; the foe %s" % [tag, bot.cell(), bot.me().get("facing"), bot.seen().filter(robber_like).map(func(e: GridEntity) -> String: return "%s %s" % [e.name, e.tile])])
		await bot.until(func() -> bool: return bot.seen().filter(robber_like).any(func(e: GridEntity) -> bool: return World.distance(e.tile, bot.cell()) <= 2), 20.0)
		bot.log_line("%s he is 2 off or less: me at %s facing %s; him %s" % [tag, bot.cell(), bot.me().get("facing"), bot.seen().filter(robber_like).map(func(e: GridEntity) -> String: return "%s %s" % [e.name, e.tile])])
	var t_in: int = bot.now_msec()
	var shots: Array = []
	var tells: Array = []
	var last_click := 0
	while bot.now_msec() - t_in < 150000 and tells.size() < 3:
		await bot.frames(1)
		if bot.me() == null:
			break
		if int(bot.me().hp) < 10:
			await bot.admin("hp %s 20" % me_name)
		var tell: Dictionary = {}
		for t: Dictionary in _lk_tele:
			if not bool(t["done"]) and World.tick <= int(t["lands_tick"]) and not "Player" in str(t["source"]) and not "Tourbot" in str(t["source"]):
				tell = t
		if not tell.is_empty():
			tell["done"] = true
			var k := tells.size() + 1
			var from := int(tell["tick"])
			var lands := int(tell["lands_tick"])
			var src: GridEntity = null
			for e: GridEntity in bot.seen().filter(robber_like):
				if str(e.get_path()) == str(tell["source"]) or String(e.name) in str(tell["source"]):
					src = e
			var cells: Array = tell.get("cells", [])
			var way := Vector2.ZERO
			if src != null and not cells.is_empty():
				way = Vector2(Vector2i(int(cells[-1][0]), int(cells[-1][1])) - src.tile)
			elif src != null:
				way = Vector2(bot.cell() - src.tile)
			var side := _lk_side(bot, way)
			var note := "%s by %s, told at tick %d, lands %d; his line %s, the camera side-on yaw %s" % [tell["kind"], tell["source"], from, lands, way, side]
			var t_told: int = bot.now_msec()
			var delay := float(World.display_delay_ticks)
			note += "; display delay %s ticks" % delay
			# enemy-ai 11-13: keyed off lands_tick as drawn (the client draws tick X at its World.tick X + delay), not a count from my receipt.
			var drawn_at := func() -> float: return float(World.tick) - delay - float(lands)
			var named := func(phase: String) -> String:
				var off: float = drawn_at.call()
				return "crouch%d_%s%02d_%s" % [k, "lm" if off < 0.0 else "lp", int(roundf(absf(off) * 10.0)) if absf(off) < 1.0 else int(roundf(absf(off))), phase]
			var stills: Array = []
			stills.append([await _lk_snap(bot, named.call("told"), note + _lc_bodies(bot, src)), "told", drawn_at.call()])
			while bot.now_msec() - t_told < 150:
				await bot.frames(1)
			stills.append([await _lk_snap(bot, named.call("crouched"), note + _lc_bodies(bot, src)), "crouched", drawn_at.call()])
			while drawn_at.call() < -1.0:
				await bot.frames(1)
			stills.append([await _lk_snap(bot, named.call("landsm1"), note + _lc_bodies(bot, src)), "lands-1", drawn_at.call()])
			while drawn_at.call() < 1.5:
				await bot.frames(1)
			stills.append([await _lk_snap(bot, named.call("stretch"), note + _lc_bodies(bot, src)), "full stretch", drawn_at.call()])
			var t_st: int = bot.now_msec()
			while bot.now_msec() - t_st < 150:
				await bot.frames(1)
			stills.append([await _lk_snap(bot, named.call("after"), note + _lc_bodies(bot, src)), "after", drawn_at.call()])
			for each: Array in stills:
				shots.append(each[0])
			bot.log_line("%s tell %d stills by drawn ticks from the landing (lands %d, told tick %d as I got it): %s" % [tag, k, lands, from,
				stills.map(func(x: Array) -> String: return "%s %+.1f" % [x[1], x[2]])])
			tells.append(note)
			continue
		var near: GridEntity = null
		for e: GridEntity in bot.seen().filter(robber_like):
			if (near == null or World.distance(e.tile, bot.cell()) < World.distance(near.tile, bot.cell())):
				near = e
		if near != null and bot.now_msec() - last_click > 900:
			last_click = bot.now_msec()
			bot.click(near.tile)
	bot.log_line("%s (joined) tells caught %d: %s; my hp %s; the server's hurt lines %s" % [tag, tells.size(), tells, bot.me().get("hp") if bot.me() != null else "-", bot.server_lines("hurt: %s loses" % me_name).slice(-6)])
	var lunges: Array = bot.server_lines("[lunge] ")
	bot.log_line("%s the server's [lunge] lines: %d %s; his hurt lines on me by kind %s" % [tag, lunges.filter(func(l: String) -> bool: return "winds up" in l).size(), lunges.slice(0, 6),
		bot.server_lines("hurt: %s loses" % me_name).map(func(l: String) -> String: return l.get_slice("(", 1).get_slice(")", 0)).reduce(func(acc: Dictionary, k: String) -> Dictionary: acc[k] = int(acc.get(k, 0)) + 1; return acc, {})])
	bot.log_line("%s verdict (joined): server script errors %d; %d tells; stills %s" % [tag, bot.server_lines("SCRIPT ERROR").size(), tells.size(), shots])
	bot.expect(not tells.is_empty(), tag + ": a told blow caught (a crouch to see)")



# --- kitfight (the coordinator 11-13): kit.gd's draugr fight without the rig, read from the server's lines ---------------------

func _kitfight(bot: Node) -> void:
	var tag := "VERIFY kitfight"
	await bot.settled()
	await bot.seconds(3.0)
	var tick0: int = World.tick
	bot.log_line("%s (joined) in hand %s; my hp %s/%s; at %s" % [tag, World.wielded(bot.me()), bot.me().hp, bot.me().get("max_hp"), bot.cell()])
	var foe: GridEntity = null
	for body: GridEntity in bot.seen(""):
		if not body is Monster or not (String(body.name).begins_with("Foe") or "raugr" in bot.label(body)):
			continue
		if foe == null or World.distance(body.tile, bot.cell()) < World.distance(foe.tile, bot.cell()):
			foe = body
	if foe == null:
		bot.log_line("%s verdict (joined): server script errors %d; NO test foe in view" % [tag, bot.server_lines("SCRIPT ERROR").size()])
		return
	bot.log_line("%s the foe %s %s at %s, hp %s" % [tag, foe.name, bot.label(foe), foe.tile, foe.get("hp")])
	var t_click: int = World.tick
	if "raugr" in bot.label(foe):
		await bot.click(foe.tile)
		await bot.seconds(2.0)
		for answer: String in ["refuse", "fight", "no"]:
			if bot.press(answer):
				bot.log_line("%s pressed %s at tick %d" % [tag, answer, World.tick])
				break
		await bot.seconds(2.0)
	var t_fight: int = World.tick
	bot.log_line("%s fight from tick %d (clicked %d): its hp %s, mine %s, at %s, it at %s" % [tag, t_fight, t_click, foe.get("hp") if is_instance_valid(foe) else "-", bot.me().hp, bot.cell(), foe.tile if is_instance_valid(foe) else "-"])
	await bot.fight(foe, 25.0)
	await bot.seconds(1.0)
	var rx := RegEx.create_from_string("\\[tick (\\d+)\\]")
	var rows: Array = []
	var first_mine := -1
	var first_hurt := -1
	var downed := -1
	for line: String in bot.server_lines("[tick "):
		var m := rx.search(line)
		if m == null or int(m.get_string(1)) < tick0:
			continue
		var t := int(m.get_string(1))
		var mine := "windup: Player1" in line or "Player1 gives up" in line
		var hurt := "hurt: Player1" in line
		var his := "Foe" in line and ("winds up" in line or "windup:" in line or "spin:" in line or "lunge" in line)
		if "downed: Player1" in line and downed < 0:
			downed = t
		if mine and first_mine < 0:
			first_mine = t
		if hurt and first_hurt < 0:
			first_hurt = t
		if mine or hurt or his or "downed: Player1" in line or "move" in line and "Player1" in line:
			rows.append(line.strip_edges())
	bot.log_line("%s (joined) server lines from tick %d: %s" % [tag, tick0, rows.slice(0, 40)])
	bot.log_line("%s verdict (joined): server script errors %d; my first swing tick %d, first hurt on me tick %d, downed tick %d; %s" % [tag, bot.server_lines("SCRIPT ERROR").size(), first_mine, first_hurt, downed,
		"I SWUNG FIRST" if first_mine >= 0 and (first_hurt < 0 or first_mine <= first_hurt) else ("DOWNED BEFORE MY FIRST SWING" if downed >= 0 and (first_mine < 0 or downed < first_mine) else "hurt before my first swing")])



# --- perch901 (economy, 856 amended (4) + 901): a perch's quote with the store empty and full; herbs to Hob ----------------------

func _p9_sale(bot: Node, state: String, lo: int, hi: int) -> void:
	var n0 := _sa_count(bot, "fish")
	bot.log_line("VERIFY perch901 console: give Tourbot fish -> %s" % await bot.admin("give Tourbot fish"))
	await bot.until(func() -> bool: return _sa_count(bot, "fish") > n0, 3.0)
	var t0: int = bot.now_msec()
	await bot.until(func() -> bool: return int(_sb_square(bot, "fish").get("price", -1)) >= 0, 3.0)
	var t_priced: int = bot.now_msec() - t0
	var sq := _sb_square(bot, "fish")
	var quote := int(sq.get("price", -1))
	var n := _sa_count(bot, "fish")
	var g0 := int(bot.main.gold)
	var r := await _sb_press(bot, "fish")
	await bot.seconds(1.5)
	var got := int(bot.main.gold) - g0
	var foot := _sa_foot(bot)
	_sb_line(bot, "a perch sold, %s" % state, "%d or %d gold quoted; the gold in the purse and the foot's line agree with the quote" % [lo, hi],
		"square \"%s\" quoted %d (priced %d ms after it landed); count %d; %s; gold 3 s after the click %+d; foot now \"%s\"; server %s" % [sq.get("words", ""), quote, t_priced, n, _sb_got(r), got, foot,
		bot.server_lines("wilds/store").slice(-2)], quote >= lo and quote <= hi and got == quote and ("for %d gold" % quote) in foot and n == 1)


func _perch901(bot: Node) -> void:
	await bot.admin("hour 10")
	_sb.clear()
	var rolf := await _open_rolf(bot)
	if rolf == null or _sv(bot) == null:
		bot.log_line("VERIFY perch901 verdict (joined): server script errors %d; Rolf %s, store window %s" % [bot.server_lines("SCRIPT ERROR").size(), "found" if rolf != null else "NOT found", "shown" if _sv(bot) != null else "NOT shown"])
		return
	_sv_log(bot, "perch901 Rolf, Store tab")
	bot.log_line("VERIFY perch901 console: stock wilds/store fish 0 -> %s" % await bot.admin("stock wilds/store fish 0"))
	bot.log_line("VERIFY perch901 server: %s" % [bot.server_lines("the admin set wilds/store").slice(-1)])
	await _p9_sale(bot, "the store EMPTY of fish (first)", 3, 4)
	await _p9_sale(bot, "the store empty but for my first perch (second)", 3, 4)
	bot.log_line("VERIFY perch901 console: stock wilds/store fish 40 -> %s" % await bot.admin("stock wilds/store fish 40"))
	bot.log_line("VERIFY perch901 server: %s" % [bot.server_lines("the admin set wilds/store").slice(-1)])
	await _p9_sale(bot, "the store FULL of fish (40)", 1, 2)
	# Herbs (856 amended (4)): while Hob keeps his hut, Rolf takes none: the pointer on a click, no Donate row lit.
	bot.log_line("VERIFY perch901 console: makers -> %s" % await bot.admin("makers"))
	var n0 := _sa_count(bot, "herbs")
	bot.log_line("VERIFY perch901 console: give Tourbot herbs -> %s" % await bot.admin("give Tourbot herbs"))
	await bot.until(func() -> bool: return _sa_count(bot, "herbs") > n0, 3.0)
	await bot.seconds(1.5)
	var hs := _sb_square(bot, "herbs")
	var r := await _sb_press(bot, "herbs")
	var pf := str(r["foot"])
	var pointer: bool = pf.begins_with("Herbs go to ") and ", the healer, at " in pf and pf.ends_with(" hut outside the town.")
	_sb_line(bot, "herbs clicked on Store (Hob at his hut)", "no price; foot \"Herbs go to Hob, the healer, at his hut outside the town.\"; nothing handed over, gold 0",
		"square %s; %s" % [hs, _sb_got(r)], pointer and "Hob" in pf and int(hs.get("price", -1)) < 0 and r["gold"] == 0 and not r["moved"])
	await _sv_tab(bot, "donate")
	_sv_log(bot, "perch901 Rolf, Donate tab")
	hs = _sb_square(bot, "herbs")
	_sb_line(bot, "herbs on Donate (Hob at his hut)", "not lit (no row for herbs at Rolf's); no price",
		"square %s; lines %s" % [hs, str(_sv(bot).call("lines_shown")) if _sv(bot) != null else "-"], hs.get("lit") != true and int(hs.get("price", -1)) < 0)
	if not pointer:
		bot.log_line("VERIFY perch901 herbs: the OTHER state (the stall takes herbs only while the hut has no healer); makers %s" % await bot.admin("makers"))
	await _sv_tab(bot, "store")
	bot.log_line("VERIFY perch901 server lines: %s" % [bot.server_lines("Hob").slice(-3) + bot.server_lines("herbs").slice(-3)])

	var differs: Array = _sb.filter(func(l: String) -> bool: return "DIFFERS" in l)
	bot.log_line("VERIFY perch901 verdict (joined): server script errors %d; %d steps, %d differ; %s" % [bot.server_lines("SCRIPT ERROR").size(), _sb.size(), differs.size(), differs])



# --- linkdoor (physics, 689 amended (12)): three walks round the tavern door's corner, stills mid-walk, for the dog-leg look -------

const LD_WALKS: Array = [[Vector2i(175, 205), Vector2i(180, 204)], [Vector2i(175, 206), Vector2i(180, 209)], [Vector2i(176, 210), Vector2i(180, 206)]]


func _linkdoor(bot: Node) -> void:
	var tag := "VERIFY linkdoor"
	await bot.admin("hour 12")
	await bot.settled()
	var shots := 0
	var k := 0
	for w: Array in LD_WALKS:
		k += 1
		var a: Vector2i = w[0]
		var b: Vector2i = w[1]
		for yaw: float in [0.0, 90.0]:
			var tries := 0
			while tries < 3:
				await _lp_back(bot, a)
				await bot.seconds(1.0)
				if bot.cell() == a and bot.me().tile == a:
					break
				tries += 1
			var from: Vector2i = bot.cell()
			await _lk_cam(bot, yaw, true)
			var cells: Array = [from]
			await bot.click(b)
			var t0: int = bot.now_msec()
			var n := 0
			while bot.now_msec() - t0 < 6000 and bot.zone() == "wilds" and bot.cell() != b:
				while bot.now_msec() - t0 < 200 * (n + 1):
					await bot.frames(1)
					if bot.cell() != cells[-1]:
						cells.append(bot.cell())
				n += 1
				if await _lk_snap(bot, "door_w%d_y%d_%02d" % [k, int(yaw), n], "%s -> %s, %.1f s" % [from, b, (bot.now_msec() - t0) / 1000.0]) != "":
					shots += 1
			await bot.until(func() -> bool: return bot.cell() == b or bot.zone() != "wilds", 4.0)
			if bot.cell() != cells[-1]:
				cells.append(bot.cell())
			bot.log_line("%s (joined) walk %d yaw %d: from %s%s to %s: %s in %s, %.1f s; cells passed %s; %d stills" % [tag, k, int(yaw), from, "" if from == a else " (NOT A CLEAN START, wanted %s)" % a, b,
				"ARRIVED" if bot.cell() == b else "at %s" % bot.cell(), bot.zone(), (bot.now_msec() - t0) / 1000.0, cells, n])
			if bot.zone() != "wilds":
				await bot.admin("move Tourbot %d %d wilds" % [a.x, a.y])
				await bot.until(func() -> bool: return bot.zone() == "wilds", 10.0)
				await bot.settled()
	bot.log_line("%s verdict (joined): server script errors %d; %d walks x 2 yaws; %d stills" % [tag, bot.server_lines("SCRIPT ERROR").size(), LD_WALKS.size(), shots])



# --- camp523 (environment, 523 amended (2)): a camp's fire at night, its flame and its light, joined -----------------------------

func _c5_stand(bot: Node, fire: Vector2i, d: int) -> Vector2i:
	for way: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
		var c: Vector2i = fire + way * d
		if World.is_walkable(c):
			return c
	return Vector2i(-1, -1)


func _camp523(bot: Node) -> void:
	var tag := "VERIFY camp523"
	bot.log_line("%s console: %s" % [tag, await bot.admin("hour 21")])
	bot.log_line("%s console: %s" % [tag, await bot.admin("move Tourbot 219 47 forest")])
	await bot.until(func() -> bool: return bot.zone() == "forest", 30.0)
	await bot.settled()
	var fire := Vector2i(-1, -1)
	var camp: Dictionary = {}
	for b: Variant in bot.main.level.get("buildings", []):
		if b is Dictionary and str((b as Dictionary).get("code", "")) == "C1" and str((b as Dictionary).get("kind", "")) == "camp":
			camp = b
			fire = Level.camp_fire(b)
	bot.log_line("%s (joined) in %s at %s, hour %.1f; camp C1 %s; its fire at %s" % [tag, bot.zone(), bot.cell(), DayNight.hour(DayNight.now()), {"rect": camp.get("rect"), "facing": camp.get("facing")}, fire])
	if fire.x < 0:
		bot.log_line("%s verdict (joined): server script errors %d; NO camp C1 found in the forest's buildings" % [tag, bot.server_lines("SCRIPT ERROR").size()])
		return
	var near := _c5_stand(bot, fire, 2)
	var t0: int = bot.now_msec()
	await bot.walk_to(near, 0, 150.0)
	var walked := "walked to %s in %.0f s" % [bot.cell(), (bot.now_msec() - t0) / 1000.0]
	if bot.cell() != near:
		await bot.admin("move Tourbot %d %d forest" % [near.x, near.y])
		await bot.until(func() -> bool: return bot.cell() == near, 10.0)
		walked += "; NOT there, moved by console to %s" % bot.cell()
	await bot.settled()
	if float(bot.me().get("emit_light")) > 0.0:
		World.command(bot.me(), "lantern", {})
		await bot.until(func() -> bool: return float(bot.me().get("emit_light")) <= 0.0, 3.0)
	await bot.seconds(2.0)
	var rows: Array = []
	for d: int in [0, 1, 2, 3, 5, 8]:
		var c: Vector2i = fire + Vector2i(0, d) if d == 0 or World.is_walkable(fire + Vector2i(0, d)) else fire + Vector2i(d, 0)
		rows.append("%d off %s: light %.2f (no sky %.2f), Senses %.2f %s" % [d, c, World.light_at(c, false), World.light_at(c, false, false), Senses.light_level(c), "LIT" if Senses.is_lit(c) else "dark"])
	bot.log_line("%s (joined) %s; my lantern covered (emit_light %.1f); hp %s; the light on my client's sim, by the fire and away (Senses.DARK %.2f): %s" % [tag, walked, float(bot.me().get("emit_light")), bot.me().hp, Senses.DARK, rows])
	var shots: Array = []
	for yaw: float in [NAN, 90.0, 180.0, 270.0]:
		var name := "camp_2off_%s" % ("here" if is_nan(yaw) else str(int(yaw)))
		var path: String = await bot.still(name, yaw, true)
		shots.append("%s %s" % [name, path.get_file() if path != "" else "(none)"])
	for d: int in [1, 6]:
		var at := _c5_stand(bot, fire, d)
		if at.x < 0:
			continue
		await bot.admin("move Tourbot %d %d forest" % [at.x, at.y])
		await bot.until(func() -> bool: return bot.cell() == at, 10.0)
		await bot.settled()
		var name := "camp_%doff_here" % d
		var path: String = await bot.still(name, NAN, true)
		shots.append("%s %s (me at %s, light here %.2f, %s)" % [name, path.get_file() if path != "" else "(none)", bot.cell(), World.light_at(bot.cell(), false), "LIT" if Senses.is_lit(bot.cell()) else "dark"])
	bot.log_line("%s verdict (joined): server script errors %d; fire %s; stills %s" % [tag, bot.server_lines("SCRIPT ERROR").size(), fire, shots])



# --- routetravel (physics, 689 amended (13)'s before): a click route across a travel or a console move, then 4 s with no click --

## [param secs] of my cell and zone, each change with its time from now; {rows, cells, zones, steps}.
func _rt_watch(bot: Node, secs: float) -> Dictionary:
	var t0: int = bot.now_msec()
	var rows: Array = ["0.0s %s %s (server tile %s)" % [bot.zone(), bot.cell(), bot.me().tile if bot.me() != null else "-"]]
	var cells: Array = [bot.cell()]
	var zones: Array = [bot.zone()]
	var last := "%s %s" % [bot.zone(), bot.cell()]
	while bot.now_msec() - t0 < int(secs * 1000.0):
		await bot.frames(1)
		var now := "%s %s" % [bot.zone(), bot.cell()]
		if now != last:
			last = now
			rows.append("%.1fs %s" % [(bot.now_msec() - t0) / 1000.0, now])
			cells.append(bot.cell())
			if bot.zone() != zones[-1]:
				zones.append(bot.zone())
	return {"rows": rows, "cells": cells, "zones": zones, "steps": rows.size() - 1}


func _rt_clean(bot: Node, a: Vector2i) -> String:
	var tries := 0
	while tries < 3:
		await _lp_back(bot, a)
		await bot.seconds(1.0)
		if bot.zone() == "wilds" and bot.cell() == a and bot.me().tile == a:
			return "started at %s" % a
		tries += 1
	return "started at %s in %s (NOT A CLEAN START, wanted %s)" % [bot.cell(), bot.zone(), a]


func _routetravel(bot: Node) -> void:
	var tag := "VERIFY routetravel"
	await bot.admin("hour 12")
	await bot.settled()
	# A: the click that ends on the tavern's door, then 4 s in the tavern with no click.
	var start := await _rt_clean(bot, Vector2i(175, 205))
	await bot.click(Vector2i(178, 208))
	var t0: int = bot.now_msec()
	var path: Array = [bot.cell()]
	while bot.now_msec() - t0 < 10000 and bot.zone() == "wilds":
		await bot.frames(1)
		if bot.cell() != path[-1]:
			path.append(bot.cell())
	var arrived := "%s %s after %.1f s" % [bot.zone(), bot.cell(), (bot.now_msec() - t0) / 1000.0]
	var w := await _rt_watch(bot, 4.0)
	var out: bool = bot.zone() == "wilds" or (w["zones"] as Array).has("wilds")
	var near_door: bool = (w["cells"] as Array).any(func(c: Vector2i) -> bool: return c == Vector2i(5, 14) or c == Vector2i(6, 14))
	bot.log_line("%s A (joined) %s; clicked the door (178,208); walked %s; arrived %s; then 4 s with no click: %s; final %s %s; %s; %s" % [tag, start, path, arrived, w["rows"], bot.zone(), bot.cell(),
		"STOOD STILL" if int(w["steps"]) == 0 else "STEPPED %d times" % int(w["steps"]), "WALKED BACK OUT to the wilds" if out else ("on (5,14)/(6,14)" if near_door else "stayed in %s" % bot.zone())])
	var a_line := "A: %s; arrived %s; %s; %s" % [start, arrived, "stood still" if int(w["steps"]) == 0 else "stepped %d" % int(w["steps"]), "WALKED BACK OUT" if out else "stayed in %s at %s" % [bot.zone(), bot.cell()]]
	if bot.zone() != "wilds":
		await bot.admin("move Tourbot 200 205 wilds")
		await bot.until(func() -> bool: return bot.zone() == "wilds", 15.0)
		await bot.settled()
	# B: a long click in the wilds; about 1 s in, the console moves me; 4 s with no click.
	start = await _rt_clean(bot, Vector2i(200, 205))
	await bot.click(Vector2i(215, 205))
	await bot.seconds(1.0)
	var before: Vector2i = bot.cell()
	bot.log_line("%s B console: %s" % [tag, await bot.admin("move Tourbot 200 210")])
	t0 = bot.now_msec()
	await bot.until(func() -> bool: return bot.cell() == Vector2i(200, 210), 3.0)
	var moved := "at %s %.1f s after the move" % [bot.cell(), (bot.now_msec() - t0) / 1000.0]
	w = await _rt_watch(bot, 4.0)
	var last: Vector2i = bot.cell()
	var toward: bool = last.x > 200
	bot.log_line("%s B (joined) %s; clicked (215,205); 1 s in at %s; moved by console to (200,210): %s; then 4 s with no click: %s; final %s %s; %s; %s" % [tag, start, before, moved, w["rows"], bot.zone(), last,
		"STOOD STILL" if int(w["steps"]) == 0 else "STEPPED %d times" % int(w["steps"]), "WALKED ON toward (215,205)" if toward else "did not walk on"])
	var b_line := "B: %s; at %s 1 s in; %s; %s; %s" % [start, before, moved, "stood still" if int(w["steps"]) == 0 else "stepped %d" % int(w["steps"]), "WALKED ON to %s" % last if toward else "stayed at %s" % last]
	bot.log_line("%s verdict (joined): server script errors %d; %s | %s" % [tag, bot.server_lines("SCRIPT ERROR").size(), a_line, b_line])



# --- flank891 (the coordinator 11-13, companions' 891): her shout when her player is flanked, from a joined client ---------------

func _fk_lines() -> Array:
	var out: Array = []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://levels/companion_traits.json"))
	var table: Variant = data.get("flank_says", {}) if data is Dictionary else {}
	if table is Dictionary:
		for k: String in table:
			if table[k] is Array:
				out.append_array(table[k])
	return out


## A live foe on my client (flank_around2, 11-13: test robbers are not Monster here; they are "Foe", "Foe2", ...).
func _fk_foe(e: GridEntity) -> bool:
	return is_instance_valid(e) and not e is Player and not e is Companion and (e is Monster or e is Draugr or String(e.name).begins_with("Foe")) and int(e.get("hp")) > 0 and e.get("peaceable") != true


## Where my companion is on my client: her tile and distance, or "NOT HELD" when my client has no body of hers.
func _fk_her(bot: Node) -> String:
	var c: GridEntity = bot.companion()
	if c == null or not is_instance_valid(c):
		return "NOT HELD on my client"
	return "%s at %s, %d from me, hp %s" % [c.name, c.tile, World.distance(c.tile, bot.cell()), c.get("hp")]


## The foes beside me (live monsters within 2 cells) and the widest angle between two of them round my cell, in degrees.
func _fk_round(bot: Node) -> Array:
	var foes: Array = []
	for e: GridEntity in bot.seen():
		if _fk_foe(e) and World.distance(e.tile, bot.cell()) <= 2:
			foes.append(e)
	var span := 0.0
	for i in foes.size():
		for j in range(i + 1, foes.size()):
			var a := Vector2(foes[i].tile - bot.cell())
			var b := Vector2(foes[j].tile - bot.cell())
			if a.length() > 0.0 and b.length() > 0.0:
				span = maxf(span, rad_to_deg(absf(a.angle_to(b))))
	return [foes, span]


var _fk_stay := false  # flank_around_stay: her kept off the ring by my stay order (the coordinator 11-14).


func _flank891(bot: Node, which: String) -> void:
	var tag := "VERIFY " + which
	await bot.admin("hour 10")
	for line: String in ["give Tourbot shield", "give Tourbot sword"]:
		bot.log_line(tag + " console: %s -> %s" % [line, await bot.admin(line)])
	await bot.seconds(1.5)
	var sh := _slot_exact(bot, "shield")
	if sh >= 0 and sh != Items.LEFT_HAND:
		bot.main.pack_panel.drop(bot.me(), sh, bot.me(), Items.LEFT_HAND)
		await bot.seconds(1.0)
	var sw := _slot_exact(bot, "sword")
	if sw >= 0 and sw != Items.RIGHT_HAND:
		bot.main.pack_panel.drop(bot.me(), sw, bot.me(), Items.RIGHT_HAND)
		await bot.seconds(1.0)
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	var pet_path := str(pet.get_path()) if pet != null else ""
	var flank_lines := _fk_lines()
	var mine := ""
	if pet != null and pet.has_method("flank_line"):
		mine = str(pet.call("flank_line"))
	bot.log_line(tag + " set up: %s; companion %s, temperament \"%s\", her flank line here \"%s\"; %d flank lines in the table" % [_hands_line(bot),
		bot.label(pet) if pet != null else "NONE", str(pet.get("traits").get("temperament", "")) if pet != null and pet.get("traits") is Dictionary else "?", mine, flank_lines.size()])
	var limit := 420.0
	if which == "flankAround":
		# combat's 392 amended (7): the test foes laid beside me, grace ended, so they engage at once; I stand still. With (8)'s "held"
		# the ring waits for the word: my hp full and her beside me first, then "foes <me>", counted from the tick it answers.
		limit = 300.0
		if not bot.server_lines("[test] held").is_empty():
			await bot.until(func() -> bool: return bot.companion() != null and World.distance(bot.companion().tile, bot.cell()) <= 2, 20.0)
			if _fk_stay:
				# A player's way to keep her out: "Wait here." (her ORDER_WAIT), then I walk 4 east of her.
				var said_at: int = bot.server_lines("").size()
				bot.main._send_chat("Wait here.")
				await bot.seconds(2.0)
				var her_at: Vector2i = bot.companion().tile if bot.companion() != null else Vector2i(-1, -1)
				await bot.walk_to(bot.cell() + Vector2i(4, 0), 0, 20.0)
				await bot.seconds(3.0)
				var off := World.distance(bot.companion().tile, bot.cell()) if bot.companion() != null else -1
				bot.log_line("%s stay: said \"Wait here.\" with her at %s; now me at %s, she at %s, %d off; her lines since %s" % [tag, her_at, bot.cell(), bot.companion().tile if bot.companion() != null else "-", off,
					bot.server_lines("").slice(said_at).filter(func(l: String) -> bool: return "Rhea" in l).slice(0, 6)])
				bot.expect(off >= 3, "%s: kept off the ring by my stay order, not combat's placing (she %d off at the call) (one client)" % [tag, off])
			var who := str(bot.me().name)
			bot.log_line(tag + " held: hp %s; she %s; console: %s" % [await bot.admin("hp %s 20" % who), _fk_her(bot), await bot.admin("foes %s" % who)])
		await bot.until(func() -> bool: return bot.seen().filter(_fk_foe).size() >= 1, 10.0)
		bot.log_line(tag + " the test foes around me: %s; me at %s; the server %s" % [bot.seen().filter(_fk_foe).map(func(e: GridEntity) -> String: return "%s %s" % [bot.label(e), e.tile]),
			bot.cell(), bot.server_lines("[test] around").slice(0, 2)])
	elif which == "flankR":
		await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
		await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	elif which == "flankT":
		limit = 240.0
		await bot.until(func() -> bool: return bot.seen().filter(_fk_foe).size() >= 2, 10.0)
		var tf: Array = bot.seen().filter(_fk_foe)
		bot.log_line(tag + " the test foes (--test-foe): %s; me at %s" % [tf.map(func(e: GridEntity) -> String: return "%s %s" % [bot.label(e), e.tile]), bot.cell()])
		# Draw both: a test foe doesn't come for me unhurt (PC flankT 11-13: two bandits stood 5 cells off for 240 s, no blow either
		# way), so a blow on each first, then the middle, so they come at me from both sides.
		for e: GridEntity in tf.slice(0, 2):
			if not is_instance_valid(e):
				continue
			var beside := await _lk_stand_by(bot, e)
			for k in 2:
				if is_instance_valid(e):
					bot.click(e.tile)
					await bot.seconds(1.0)
			bot.log_line(tag + " drew %s: beside %s, me at %s; the server %s" % [e.name if is_instance_valid(e) else "-", beside, bot.cell(), bot.server_lines("hurt: ").slice(-2)])
		tf = tf.filter(func(e: GridEntity) -> bool: return is_instance_valid(e) and int(e.get("hp")) > 0)
		var mid: Vector2i = bot.cell() + Vector2i(7, 0)
		if tf.size() >= 2:
			mid = Vector2i((tf[0].tile.x + tf[1].tile.x) / 2, (tf[0].tile.y + tf[1].tile.y) / 2)
		await bot.walk_to(mid, 0, 10.0)
		bot.log_line(tag + " walked to the middle %s: now at %s; the foes %s" % [mid, bot.cell(), tf.filter(func(e: GridEntity) -> bool: return is_instance_valid(e)).map(func(e: GridEntity) -> String: return "%s %s" % [e.name, e.tile])])
	else:
		limit = 300.0
		var at := OS.get_environment("FLANK_AT")
		if at.split(" ").size() == 3:
			var w := at.split(" ")
			bot.log_line(tag + " console: %s" % await bot.admin("move Tourbot %s %s %s" % [w[1], w[2], w[0]]))
			await bot.until(func() -> bool: return bot.zone() == w[0], 30.0)
		else:
			var z := at if at != "" else "boar_lair"
			bot.log_line(tag + " console: %s" % await bot.admin("zone move Tourbot %s" % z))
			await bot.until(func() -> bool: return bot.zone() == z, 30.0)
	await bot.settled()
	var me_name := str(bot.me().name)
	bot.log_line(tag + " console (the hp verb, 786 / perf's 828 amended (8)): hp %s 20 -> %s" % [me_name, await bot.admin("hp %s 20" % me_name)])
	var t0: int = bot.now_msec()
	var tick0: int = World.tick
	var heard_from := t0
	var said: Array = []
	var shouts: Array = []
	var spans: Array = []
	var wide_since := -1
	var wide_n := 0
	var last_click := 0
	var topped := 0
	var pet_far := 0
	var steps := 0
	var bear_at := 0
	var fight_zone: String = bot.zone()
	var fight_me: int = bot.me().get_instance_id() if bot.me() != null else 0
	var ended := ""
	while (bot.now_msec() - t0) / 1000.0 < limit:
		await bot.seconds(0.25)
		if bot.me() == null or bot.zone() != fight_zone or bot.me().get_instance_id() != fight_me:
			ended = "the fight ended at %.1f s: %s (zone %s, at %s); the server %s" % [(bot.now_msec() - t0) / 1000.0,
				"I fell or re-joined" if bot.me() == null or bot.me().get_instance_id() != fight_me else "I left the zone", bot.zone(), bot.cell(),
				bot.server_lines("Player").filter(func(l: String) -> bool: return "fell" in l or "struck to" in l or "killed" in l or "bleeds" in l).slice(-3)]
			bot.log_line(tag + " " + ended)
			break
		var now: int = bot.now_msec()
		var secs := (now - t0) / 1000.0
		for l: Dictionary in bot.heard:
			if int(l["msec"]) < heard_from:
				continue
			if pet_path != "" and str(l.get("entity", "")) != pet_path:
				continue
			var text := str(l["text"])
			said.append("%.1fs \"%s\"" % [(int(l["msec"]) - t0) / 1000.0, text])
			if text in flank_lines:
				shouts.append({"s": (int(l["msec"]) - t0) / 1000.0, "text": text, "tick": World.tick})
		heard_from = now + 1
		if int(bot.me().hp) < 14:
			await bot.admin("hp %s 20" % me_name)
			topped += 1
		if pet != null and is_instance_valid(pet) and World.distance(pet.tile, bot.cell()) > 12:
			pet_far += 1
		var r := _fk_round(bot)
		var foes: Array = r[0]
		var span: float = r[1]
		if foes.size() >= 2 and span >= 135.0:
			if wide_since < 0:
				wide_since = now
				wide_n += 1
				spans.append("%.1fs %d foes span %d deg at %s: %s; she %s" % [secs, foes.size(), int(span), bot.cell(), foes.map(func(e: GridEntity) -> String: return "%s %s" % [e.name, e.tile]), _fk_her(bot)])
		elif wide_since >= 0:
			spans[-1] += " (%.1f s)" % ((now - wide_since) / 1000.0)
			wide_since = -1
		if which == "flankAround" and now - bear_at >= 15000:
			bear_at = now
			bot.log_line(tag + " %.0fs me at %s hp %s; she %s; the server %s" % [secs, bot.cell(), bot.me().hp, _fk_her(bot), bot.server_lines("kept off the world").slice(-1)])
			for e: GridEntity in bot.seen():
				if _fk_foe(e) and "bear" in str(e.name).to_lower() + bot.label(e).to_lower():
					bot.log_line(tag + " %.0fs bear: %s at %s, hp %s, alert %s, asleep %s, facing %s; %d from me, %d from her" % [secs, bot.label(e), e.tile, e.get("hp"), e.get("alert"), e.get("asleep"), e.get("facing"),
						World.distance(e.tile, bot.cell()), World.distance(e.tile, pet.tile) if pet != null and is_instance_valid(pet) else -1])
		var foe: GridEntity = null
		for e: GridEntity in bot.seen():
			if _fk_foe(e) and (foe == null or World.distance(e.tile, bot.cell()) < World.distance(foe.tile, bot.cell())):
				foe = e
		if foe == null:
			continue
		var d := World.distance(foe.tile, bot.cell())
		if which == "flankT" and foes.size() >= 2 and span < 135.0 and now - last_click > 1800:  # (flankAround stands still)
			# Both on one side: a step to the far side of the nearer foe from the other, so the other comes round (11-13: on the
			# Atlas both bandits held my east side for 240 s).
			var fa: GridEntity = foes[0]
			var fb: GridEntity = foes[1]
			var away: Vector2i = (fa.tile - fb.tile).clamp(Vector2i(-1, -1), Vector2i(1, 1))
			var past: Vector2i = fa.tile + away
			if away != Vector2i.ZERO and World.is_walkable(past) and not bot.seen().any(func(e: GridEntity) -> bool: return e.tile == past):
				last_click = now
				steps += 1
				bot.main._move_click(bot.me(), past)
				continue
		if d <= 1 and now - last_click > 900:
			last_click = now
			bot.click(foe.tile)
		elif d > 1 and d <= 30 and now - last_click > 1500 and which not in ["flankT", "flankAround"]:
			last_click = now
			await bot.walk_to(foe.tile, 1, 2.0)
	var srv: Array = []
	for text: String in flank_lines:
		for l: String in bot.server_lines(text):
			srv.append(l.strip_edges().left(200))
	var gaps: Array = []
	for i in range(1, shouts.size()):
		gaps.append("%.1f s" % (float(shouts[i]["s"]) - float(shouts[0]["s"])))
	var early: Array = shouts.filter(func(x: Dictionary) -> bool: return float(x["s"]) - float(shouts[0]["s"]) < 300.0 and x != shouts[0]) if not shouts.is_empty() else []
	var first_wide: String = spans[0].get_slice("s ", 0) if not spans.is_empty() else "-"
	bot.log_line(tag + " (joined) %d wide rounds (two foes 135 deg+ apart): %s" % [wide_n, spans.slice(0, 16)])
	bot.log_line(tag + " (joined) her lines: %s" % [said.slice(0, 30)])
	bot.log_line(tag + " (joined) server lines with a flank text: %s" % [srv.slice(0, 8)])
	bot.expect(wide_n > 0, tag + ": two foes 135 deg or more apart round me at least once (else the run never set up a flank)")
	bot.expect(ended == "", tag + ": the fight held its zone and my body to the end (%s)" % (ended if ended != "" else "it did"))
	bot.log_line(tag + " verdict (joined): server script errors %d; %d flank shout(s) at %s, the first wide round at %s s; later shouts %s from the first; %s; hp topped %d times; she 12+ off %d samples; %.0f s fought from tick %d; steps past a foe %d" % [
		bot.server_lines("SCRIPT ERROR").size(), shouts.size(), shouts.map(func(x: Dictionary) -> String: return "%.1fs \"%s\"" % [x["s"], x["text"]]), first_wide, gaps,
		"ONE SHOUT, NONE AGAIN INSIDE 300 s" if shouts.size() >= 1 and early.is_empty() else ("A SECOND SHOUT INSIDE 300 s" if not early.is_empty() else ("NO SHOUT" if wide_n > 0 else "NO SHOUT, NEVER FLANKED BY MY READING")),
		topped, pet_far, (bot.now_msec() - t0) / 1000.0, tick0, steps])




# --- asked5 (the coordinator 11-13 item 5, npc's rule): asked facts, Snagfin, a pedlar, the temple's back, a shutter; joined ------

const AK_ASKS := ["where can I fish?", "where can I sleep?", "where's the smith?"]
const AK_MARK := "What was just asked, and what is true of it now:"


func _ak_open(bot: Node, who: GridEntity) -> bool:
	var bp: Node = bot.main.barter_panel
	bot.main._talk_to(bot.me(), who)
	return await bot.until(func() -> bool: return bp != null and bp.is_open() and is_instance_valid(who) and bp.get("person") == who, 25.0)


func _ak_window(bot: Node) -> String:
	var bp: Node = bot.main.barter_panel
	if bp == null or not bp.is_open():
		return "no window"
	return "window open (talks %s), buttons %s" % [bp.get("talks"), bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"])).slice(0, 14)]


func _ak_townsperson(bot: Node) -> GridEntity:
	var best: GridEntity = null
	for e: GridEntity in bot.seen():
		if not e is Resident or str(e.get("person")) in ["", "Rolf", "Snagfin"] or str(e.get("trade")) in ["merchant", "smith"] or str(e.get("activity")) == "sleep":
			continue
		if World.distance(e.tile, bot.cell()) > 60:
			continue
		if best == null or World.distance(e.tile, bot.cell()) < World.distance(best.tile, bot.cell()):
			best = e
	return best


func _asked5(bot: Node) -> void:
	var tag := "VERIFY asked5"
	await bot.admin("hour 10")
	bot.log_line(tag + " console: %s" % await bot.admin("mind log on"))
	bot.log_line(tag + " console: %s" % await bot.admin("move Tourbot %d %d wilds" % [SQUARE.x, SQUARE.y]))
	await bot.until(func() -> bool: return bot.cell() == SQUARE, 10.0)
	await bot.settled()
	var rows: Array = []
	# (1) the asked facts
	var who := _ak_townsperson(bot)
	if who == null:
		await bot.seconds(5.0)
		who = _ak_townsperson(bot)
	bot.log_line(tag + " townsperson: %s, trade \"%s\", town \"%s\" at %s; residents seen %s" % [bot.label(who) if who != null else "NONE", who.get("trade") if who != null else "-",
		who.get("town") if who != null else "-", who.tile if who != null else "-", bot.seen().filter(func(e: GridEntity) -> bool: return e is Resident).map(func(e: GridEntity) -> String: return "%s(%s)" % [e.get("person"), e.get("trade")])])
	var facts_ok := 0
	var reached := 0
	for q: String in AK_ASKS:
		if who == null or not is_instance_valid(who):
			rows.append("\"%s\": NO TOWNSPERSON" % q)
			continue
		var opened := await _ak_open(bot, who)
		if not opened:
			rows.append("\"%s\": their window did NOT open (%s; me at %s, they at %s)" % [q, _ak_window(bot), bot.cell(), who.tile])
			await _close_panels(bot)
			continue
		var t: int = bot.now_msec()
		var to: String = bot.main._window_to()
		bot.main._send_chat(q, 0, to)
		await bot.seconds(4.0)
		var said: Array = bot.heard_from(str(who.get_path()), t).map(func(l: Dictionary) -> String: return "\"%s\"" % l["text"])
		var last: String = await bot.admin("mind last %s" % str(who.get("person")))
		var parsed: Variant = JSON.parse_string(last)
		var prompt := str(parsed.get("prompt", "")) if parsed is Dictionary else ""
		var facts := prompt.get_slice(AK_MARK, 1).strip_edges().get_slice("\n", 0) if AK_MARK in prompt else ""
		if facts != "":
			facts_ok += 1
		if not said.is_empty():
			reached += 1
		rows.append("\"%s\" (to %s): the rule's facts %s; reached my client from them %s; mind last %s" % [q, "\"%s\"" % to if to != "" else "NOBODY (no window to)",
			"\"%s\"" % facts.left(300) if facts != "" else "NONE in the prompt", said, last.left(160).replace("\n", " ") if facts == "" else "(prompt has the mark)"])
		await _close_panels(bot)
		await bot.seconds(2.5)
	for r: String in rows:
		bot.log_line(tag + " (joined) asked " + r)
	# (2) Snagfin's store
	var snag := _find_person(bot, "Snagfin")
	if snag == null:
		await bot.walk_to(Vector2i(196, 196), 3, 40.0)
		await bot.until(func() -> bool: return _find_person(bot, "Snagfin") != null, 20.0)
		snag = _find_person(bot, "Snagfin")
	var snag_row := "Snagfin NOT SEEN"
	if snag != null:
		var ok := await _ak_open(bot, snag)
		await bot.seconds(1.0)
		snag_row = "Snagfin at %s: %s; %s" % [snag.tile, "opened" if ok else "NOT OPENED", _ak_window(bot)]
		await _close_panels(bot)
	bot.log_line(tag + " (joined) store: " + snag_row)
	# (3) a pedlar
	var ped: GridEntity = null
	for e: GridEntity in bot.seen():
		if ("pedlar" in bot.label(e).to_lower() or str(e.get("trade")) == "pedlar") and World.distance(e.tile, bot.cell()) <= 80:
			ped = e
			break
	var ped_row := "no pedlar seen within 80 cells (zone %s, at %s)" % [bot.zone(), bot.cell()]
	if ped != null:
		var ok := await _ak_open(bot, ped)
		await bot.seconds(1.5)
		ped_row = "%s at %s: %s; %s; panels %s" % [bot.label(ped), ped.tile, "a window opened" if ok else "no barter window", _ak_window(bot), _panels(bot)]
		await _close_panels(bot)
	bot.log_line(tag + " (joined) pedlar: " + ped_row)
	# (4) the temple's back, noon and night; (5) a door with its shutter
	var temple_rows: Array = []
	for hour: String in ["12", "22"]:
		await bot.admin("hour %s" % hour)
		await bot.walk_to(TEMPLE_STAIR + Vector2i(-4, 0), 2, 40.0)
		await bot.seconds(2.0)
		temple_rows.append("hour %s at %s in %s" % [hour, bot.cell(), bot.zone()])
	bot.log_line(tag + " (joined) temple's back: %s" % [temple_rows])
	await bot.admin("hour 12")
	await bot.walk_to(Vector2i(171, 196), 2, 60.0)
	await bot.seconds(2.0)
	bot.log_line(tag + " (joined) past the house door H4 (170,193): at %s in %s" % [bot.cell(), bot.zone()])
	bot.log_line(tag + " verdict (joined): server script errors %d; facts in the prompt %d of %d, a line back on my client %d of %d; %s; %s" % [
		bot.server_lines("SCRIPT ERROR").size(), facts_ok, AK_ASKS.size(), reached, AK_ASKS.size(), snag_row.left(80), ped_row.left(80)])



# --- rescue613 (the coordinator 11-13: the first rescue, joined, --sought-first) ------------------------------------------------

const RS_TOWN := "wilds/store"
const RS_STORE := Vector2i(192, 195)
var _rs_t0 := 0
var _rs_heard := 0
var _rs_told := 0
var _rs_hud := ""
var _rs_shown: Array = []


## Every line shown to me since the last call, in order: heard (speaker), told, the HUD's line; each logged as it is found.
func _rs_rec(bot: Node) -> void:
	var rows: Array = []
	while _rs_heard < bot.heard.size():
		var l: Dictionary = bot.heard[_rs_heard]
		_rs_heard += 1
		rows.append([int(l["msec"]), "heard %s: \"%s\"" % [l.get("speaker", "?"), l["text"]]])
	while _rs_told < bot.told.size():
		var l: Dictionary = bot.told[_rs_told]
		_rs_told += 1
		rows.append([int(l["msec"]), "told (%s): \"%s\"" % [l.get("from", ""), l["text"]]])
	var hud := str(bot.main.hud.get("text")) if bot.main.get("hud") != null else ""
	if hud != _rs_hud:
		_rs_hud = hud
		if hud.strip_edges() != "":
			rows.append([bot.now_msec(), "hud: \"%s\"" % hud.strip_edges().replace("\n", " / ")])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for r: Array in rows:
		var line := "%.1fs %s" % [(int(r[0]) - _rs_t0) / 1000.0, r[1]]
		_rs_shown.append(line)
		bot.log_line("VERIFY rescue613 SHOWN " + line)


func _rs_wait(bot: Node, secs: float) -> void:
	var until: int = bot.now_msec() + int(secs * 1000.0)
	while bot.now_msec() < until:
		await bot.seconds(0.25)
		_rs_rec(bot)


func _rs_server(bot: Node, since_n: int) -> Array:
	var out: Array = []
	var all: Array = bot.server_lines("[sought]") + bot.server_lines("[towns]")
	for l: String in all:
		if "[sought]" in l or "sought" in l or "farmer" in l or "field" in l or "store" in l:
			out.append(l.strip_edges().left(220))
	return out.slice(since_n)


func _rs_sheet(bot: Node) -> String:
	bot.main.town_sheets.erase(RS_TOWN)
	World.command(bot.me(), "town_sheet", {"town": RS_TOWN})
	await bot.until(func() -> bool: return bot.main.town_sheets.has(RS_TOWN), 6.0)
	var sheet: Dictionary = bot.main.town_sheets.get(RS_TOWN, {})
	if sheet.is_empty():
		return "NO SHEET came"
	return "asks %s; dole %s hungry %s; trades %s; why %s" % [sheet.get("asks", "-"), sheet.get("dole", "-"), sheet.get("hungry", "-"), str(sheet.get("trades", "-")).left(200), sheet.get("why", "-")]


## Whether [param text] tells of the missing farmer.
func _rs_tells(text: String) -> bool:
	var t := text.to_lower()
	return "farmer" in t or "farmstead" in t


## The level's things within [param r] of [param at]: buildings by slot, entities by art, decor counted.
## A parsed level row's cell (Level parses "at" into "cell"; buildings carry a "rect"); NONE (-1, -1) when it has none.
func _rs_cell(d: Variant) -> Vector2i:
	if not d is Dictionary:
		return Vector2i(-1, -1)
	for key: String in ["cell", "tile", "at"]:
		var v: Variant = d.get(key)
		if v is Vector2i:
			return v
		if v is Vector2:
			return Vector2i(v)
		if v is Array and v.size() >= 2:
			return Vector2i(int(v[0]), int(v[1]))
	var rect: Variant = d.get("rect")
	if rect is Rect2i:
		return (rect as Rect2i).position
	return Vector2i(-1, -1)


func _rs_place_look(bot: Node, at: Vector2i, r: int) -> String:
	var lv: Dictionary = bot.main.level
	var near := func(c: Vector2i) -> bool: return c.x >= 0 and absi(c.x - at.x) <= r and absi(c.y - at.y) <= r
	var blds: Array = []
	for b: Variant in lv.get("buildings", []):
		if b is Dictionary and near.call(_rs_cell(b)):
			blds.append("%s %s (%s)" % [b.get("slot", "?"), b.get("rect", _rs_cell(b)), b.get("code", "")])
	var ents: Array = []
	for e: Variant in lv.get("entities", []):
		if e is Dictionary and near.call(_rs_cell(e)):
			ents.append("%s %s" % [e.get("art", e.get("kind", "?")), _rs_cell(e)])
	var decor := 0
	for d: Variant in lv.get("decor", []):
		if d is Dictionary and near.call(_rs_cell(d)):
			decor += 1
	var bodies: Array = bot.seen().filter(func(e: GridEntity) -> bool: return World.distance(e.tile, at) <= r).map(func(e: GridEntity) -> String: return "%s %s" % [bot.label(e), e.tile])
	return "buildings %s; entities %s; decor pieces %d; bodies seen %s" % [blds if not blds.is_empty() else "NONE", ents if not ents.is_empty() else "none", decor, bodies]


func _rs_passive(bot: Node, secs: float) -> String:
	var t0: int = bot.now_msec()
	var signs: Array = []
	for e: Variant in bot.main.level.get("entities", []):
		if e is Dictionary and _rs_tells(str(e.get("props", ""))):
			signs.append("%s %s" % [e.get("art", "?"), _rs_cell(e)])
	var first := ""
	while bot.now_msec() - t0 < int(secs * 1000.0) and first == "":
		await bot.seconds(0.5)
		var n := _rs_shown.size()
		_rs_rec(bot)
		for i in range(n, _rs_shown.size()):
			if _rs_tells(str(_rs_shown[i])) and first == "":
				first = "a line: %s" % _rs_shown[i]
		var sheet: Dictionary = bot.main.town_sheets.get(RS_TOWN, {})
		if first == "" and _rs_tells(str(sheet.get("asks", ""))):
			first = "%.1fs the town sheet's row (already sent to me): %s" % [(bot.now_msec() - _rs_t0) / 1000.0, sheet.get("asks")]
		var qp: Variant = bot.main.get("quest_panel")
		if first == "" and qp != null and qp is Node and _rs_tells(str(qp.get("rows")) + str(qp.get("quests")) + str(qp.get("lines"))):
			first = "%.1fs the quest panel: %s" % [(bot.now_msec() - _rs_t0) / 1000.0, str(qp.get("rows")).left(200)]
	var tours_clock := "the section began %.1f s after the tour started (the tour's clock stamps the join)" % ((_rs_t0 - int(bot.get("start_msec") if bot.get("start_msec") != null else 0)) / 1000.0)
	return "%s; signs in the level that name a farmer or farmstead: %s; %s" % ["FIRST TOLD: " + first if first != "" else "NOTHING told of a missing farmer in %d s asking nothing (no line heard or told, no HUD line, no sheet row sent, no quest row)" % int(secs),
		signs if not signs.is_empty() else "none", tours_clock]


func _rescue613(bot: Node) -> void:
	var tag := "VERIFY rescue613"
	_rs_t0 = bot.now_msec()
	_rs_heard = bot.heard.size()
	_rs_told = bot.told.size()
	_rs_shown.clear()
	await bot.admin("hour 9")
	var day_was: String = await bot.admin("hour")
	bot.log_line(tag + " console: hour -> %s" % day_was)
	var places: Dictionary = bot.main.level.get("places", {})
	bot.log_line(tag + " (1) server: %s" % [bot.server_lines("sought_first")])
	bot.log_line(tag + " (1) the sought so far: %s" % [_rs_server(bot, 0)])
	# (0) asking nothing: in the square a minute, as a player who has asked no one
	bot.log_line(tag + " (0) console: %s" % await bot.admin("move Tourbot %d %d wilds" % [SQUARE.x, SQUARE.y]))
	await bot.until(func() -> bool: return bot.cell() == SQUARE, 10.0)
	var passive := await _rs_passive(bot, 60.0)
	bot.log_line(tag + " (0) asking nothing for 60 s in the square: " + passive)
	# (2) the sheet
	bot.log_line(tag + " (2) the town sheet at the start (asked for, as opening the town window does): %s" % await _rs_sheet(bot))
	_rs_rec(bot)
	# (3) a townsperson greeted, then spoken to: the rumour
	bot.log_line(tag + " console: %s" % await bot.admin("move Tourbot %d %d wilds" % [SQUARE.x, SQUARE.y]))
	await bot.until(func() -> bool: return bot.cell() == SQUARE, 10.0)
	await bot.settled()
	var greeted: Array = []
	for k in 2:
		var who := _ak_townsperson(bot)
		if who == null or str(who.get("person")) in greeted:
			for e: GridEntity in bot.seen():
				if e is Resident and not str(e.get("person")) in greeted and not str(e.get("person")) in ["", "Rolf", "Snagfin"] and World.distance(e.tile, bot.cell()) <= 60:
					who = e
					break
		if who == null:
			break
		greeted.append(str(who.get("person")))
		var opened := await _ak_open(bot, who)
		await _rs_wait(bot, 3.0)
		bot.log_line(tag + " (3) greeted %s (%s): window %s; %s" % [bot.label(who), who.get("trade"), opened, _ak_window(bot)])
		if opened:
			bot.main._send_chat("Any news?", 0, bot.main._window_to())
			await _rs_wait(bot, 4.0)
		await _close_panels(bot)
		await _rs_wait(bot, 2.5)
	var rumour := ""
	for line: String in _rs_shown:
		if "they say" in line or "Word is" in line or "We have no" in line:
			rumour = line
	var named := ""
	for key: String in places:
		var nm := str(places[key].get("name", ""))
		if nm != "" and nm in rumour:
			named = key
	var farm: Dictionary = places.get("old_farmstead", {})
	var at: Vector2i = _rs_cell(farm)
	bot.log_line(tag + " (3) the rumour %s; the place it names %s; old_farmstead in the level %s at %s, walkable %s" % ["\"%s\"" % rumour if rumour != "" else "NONE HEARD",
		named if named != "" else "NONE MATCHED", not farm.is_empty(), at, World.is_walkable(at) if at.x >= 0 else false])
	if at.x < 0:
		bot.log_line(tag + " verdict (joined): server script errors %d; NO old_farmstead in the level; shown %d lines" % [bot.server_lines("SCRIPT ERROR").size(), _rs_shown.size()])
		return
	# (4) the walk there
	var t_walk: int = bot.now_msec()
	var walked: bool = await bot.walk_to(at, 3, 150.0)
	await _rs_wait(bot, 2.0)
	var reached := World.distance(bot.cell(), at) <= 4
	bot.log_line(tag + " (4) walked %s -> %s in %.1f s: reached %s (walk_to %s), zone %s" % [SQUARE, bot.cell(), (bot.now_msec() - t_walk) / 1000.0, reached, walked, bot.zone()])
	if not reached:
		bot.log_line(tag + " (4) console move (a stand-in for the walk): %s" % await bot.admin("move Tourbot %d %d wilds" % [at.x, at.y + 2]))
		await bot.until(func() -> bool: return World.distance(bot.cell(), at) <= 4, 10.0)
		await _rs_wait(bot, 2.0)
	bot.log_line(tag + " (4) the place on arrival: %s" % _rs_place_look(bot, at, 5))
	var guards: Array = bot.seen().filter(func(e: GridEntity) -> bool: return (e is Monster) and World.distance(e.tile, at) <= 15).map(func(e: GridEntity) -> String: return "%s %s hp %s" % [bot.label(e), e.tile, e.get("hp")])
	var farmer: GridEntity = null
	await bot.until(func() -> bool: return bot.seen().any(func(e: GridEntity) -> bool: return e is Resident and World.distance(e.tile, at) <= 6), 10.0)
	for e: GridEntity in bot.seen():
		if e is Resident and World.distance(e.tile, at) <= 6 and (farmer == null or "farmer" in str(e.get("trade")) or "farmer" in bot.label(e).to_lower()):
			farmer = e
	bot.log_line(tag + " (4) at the farmstead: guards within 15 %s; the farmer %s; server %s" % [guards, ("%s at %s, trade %s" % [bot.label(farmer), farmer.tile, farmer.get("trade")]) if farmer != null else "NOT SEEN",
		_rs_server(bot, 0).slice(-4)])
	if farmer == null:
		bot.log_line(tag + " verdict (joined): server script errors %d; NO FARMER at the old farmstead; rumour %s; shown %d lines" % [bot.server_lines("SCRIPT ERROR").size(), rumour != "", _rs_shown.size()])
		return
	# (5) the word, and the way home
	# The lines from here on: by text, not a count (two lists joined, so a count from before mis-slices: ui-design's Atlas run 11-13).
	var before_srv: Array = _rs_server(bot, 0)
	var new_srv := func() -> Array: return _rs_server(bot, 0).filter(func(l: String) -> bool: return not l in before_srv)
	var opened2 := await _ak_open(bot, farmer)
	bot.log_line(tag + " (5) his window: %s; %s" % [opened2, _ak_window(bot)])
	bot.main._send_chat("Come home with me. The town needs a farmer.", 0, bot.main._window_to() if opened2 else "")
	await _rs_wait(bot, 4.0)
	await _close_panels(bot)
	var freed: Array = (new_srv.call() as Array).filter(func(l: String) -> bool: return "freed" in l or "led home" in l or "led to" in l or "will not follow" in l)
	bot.log_line(tag + " (5) the word: server %s" % [freed])
	var t_home: int = bot.now_msec()
	var trail: Array = []
	var home_line := ""
	while bot.now_msec() - t_home < 180000:
		# Walked in legs (a far click alone left me standing at the farmstead for 185 s, Atlas 11-13), waiting for her when she lags.
		var d := World.distance(farmer.tile, bot.cell()) if is_instance_valid(farmer) else -1
		if World.distance(bot.cell(), RS_STORE) > 3 and (d < 0 or d <= 6):
			await bot.walk_to(RS_STORE, 2, 8.0)
		else:
			await _rs_wait(bot, 2.0)
		d = World.distance(farmer.tile, bot.cell()) if is_instance_valid(farmer) else -1
		trail.append("%d:%s/%d%s" % [(bot.now_msec() - t_home) / 1000, bot.cell(), d, (" she at %s" % farmer.tile) if is_instance_valid(farmer) else " she GONE"])
		var lines: Array = new_srv.call()
		for l: String in lines:
			if not l in freed and ("freed" in l or "led home" in l or "led to" in l):
				freed.append(l)
		var home: Array = lines.filter(func(l: String) -> bool: return "comes home" in l or "is home" in l)
		if not home.is_empty():
			home_line = home[0]
			break
	await _rs_wait(bot, 3.0)
	bot.log_line(tag + " (5) the server's lines since the word: %s" % [(new_srv.call() as Array).slice(0, 20)])
	bot.log_line(tag + " (5) led home in %.1f s: %s; me / his distance %s" % [(bot.now_msec() - t_home) / 1000.0, "\"%s\"" % home_line if home_line != "" else "NOT HOME (no [sought] home line)", trail.slice(0, 60)])
	# (6) the day after
	var n_day := _rs_server(bot, 0).size()
	var towns_n: int = bot.server_lines("[towns]").size()
	bot.log_line(tag + " (6) console: %s" % await bot.admin("day_minutes 1"))
	await _rs_wait(bot, 80.0)
	var day_lines: Array = bot.server_lines("[towns]").slice(towns_n).map(func(l: String) -> String: return l.strip_edges().left(220))
	var mins := day_was.get_slice("a day takes ", 1).get_slice(" ", 0)
	bot.log_line(tag + " (6) console back: %s" % await bot.admin("day_minutes %s" % (mins if mins.is_valid_float() else "24")))
	bot.log_line(tag + " (6) the [towns] lines of the day after: %s" % [day_lines.slice(0, 30)])
	bot.log_line(tag + " (6) the town sheet after: %s" % await _rs_sheet(bot))
	# Over the whole log: the choice can come seconds after she is home, before the day's count starts (rescue2: step 2100, 28 ticks after).
	var field_first: Array = bot.server_lines("sets about building a field").map(func(l: String) -> String: return l.strip_edges().left(160))
	bot.expect(not freed.is_empty(), tag + ": a freed / led-home line from the server after my word")
	bot.expect(home_line != "", tag + ": a comes-home / is-home line once I led her to the store")
	bot.log_line(tag + " (joined) every line shown, in order (%d): %s" % [_rs_shown.size(), _rs_shown.slice(0, 80)])
	bot.log_line(tag + " (0) learning of him unasked: " + passive.get_slice(";", 0))
	bot.log_line(tag + " verdict (joined): server script errors %d; sought_first %s; rumour %s naming %s (in the level %s); walked there %s; guards %d; freed %s; home %s; the town sets about building a field (economy's choice line) %s" % [
		bot.server_lines("SCRIPT ERROR").size(), not bot.server_lines("sought_first on").is_empty(), "heard" if rumour != "" else "NONE", named if named != "" else "-", not farm.is_empty(),
		reached, guards.size(), not freed.filter(func(l: String) -> bool: return "freed" in l).is_empty(), home_line != "", field_first.slice(0, 3) if not field_first.is_empty() else "NONE"])



# --- lookkinds / lookfoe (the coordinator 11-13: the look rule, the v0.1.215 baseline) -----------------------------------------

## This zone's link cells: the level file's raw "links", and my client's level's (main.level's links and its terrain's links_at: its
## buildings' doors and stairs among them, Level._building_links); a step never ends on one (narrate4, 11-13: (222,48) took me to the
## wilds), nor does a stand's route cross one (TASK 20, 12-04: the kinds ring's y090 stand by Hazel took me into the barrow).
func _lk_links(bot: Node) -> Array:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://levels/%s/level.json" % bot.zone()))
	var out: Array = []
	if raw is Dictionary and raw.get("links") is Array:
		for l: Variant in raw["links"]:
			if l is Dictionary and l.get("at") is Array:
				out.append(Vector2i(int(l["at"][0]), int(l["at"][1])))
	var lv: Dictionary = bot.main.level if bot.main.get("level") is Dictionary else {}
	for l: Variant in lv.get("links", []):
		if l is Dictionary and (l as Dictionary).get("tile") is Vector2i and not out.has((l as Dictionary)["tile"]):
			out.append((l as Dictionary)["tile"])
	for c: Variant in (lv.get("terrain", {}) as Dictionary).get("links_at", []):
		if c is Vector2i and not out.has(c):
			out.append(c)
	return out


## The first link cell on my planned route to [param c] (World.walk_path), (-1, -1) when none; [param links] from _lk_links.
func _lk_route_link(bot: Node, c: Vector2i, links: Array) -> Vector2i:
	for r: Variant in World.walk_path(bot.cell(), c, bot.me()):
		if links.has(r):
			return r
	return Vector2i(-1, -1)


## A free walkable cell beside [param at], the nearest to me; NONE if there is none.
func _lk_beside(bot: Node, at: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var links := _lk_links(bot)
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var c := at + d
		if not World.is_walkable(c) or c in links or not Companion.building_at(c).is_empty() or bot.seen().any(func(e: GridEntity) -> bool: return e.tile == c and e != bot.me()):
			continue
		if _lk_route_link(bot, c, links).x >= 0:
			continue
		if best.x < 0 or World.distance(c, bot.cell()) < World.distance(best, bot.cell()):
			best = c
	return best


## Why a ring of [param who] can't go on (TASK 20, 12-04: a link took me into the barrow mid-ring and the next yaw passed a freed body to
## _lens_ready): "" while I am still in [param zone0] and it is still in my client. Untyped, so a freed body is asked, never passed.
func _lk_ring_lost(bot: Node, zone0: String, who: Variant) -> String:
	if bot.zone() != zone0:
		return "a link took me to %s at %s" % [bot.zone(), bot.cell()]
	if not is_instance_valid(who):
		return "it is gone from my client"
	return ""


func _lk_ring(bot: Node, view: Node, base: String, who: GridEntity) -> Array:
	var out: Array = []
	var zone0: String = bot.zone()
	bot.log_line("VERIFY look ring %s: %s at %s facing %s; me at %s" % [base, bot.label(who) if is_instance_valid(who) else "-", who.tile if is_instance_valid(who) else "-",
		who.get("facing") if is_instance_valid(who) else "-", bot.cell()])
	if is_instance_valid(who):
		var open := _lens_stands(bot, who)
		bot.log_line("VERIFY look ring %s: %d stands beside it I may take (off every link, no link on my route there: %d link cells known)%s" % [base, open.size(),
			_lk_links(bot).size(), "; refused for a link: " + ", ".join(_ls_refused) if not _ls_refused.is_empty() else ""])
	for k in 8:
		var yaw := 45.0 * k
		var lost := _lk_ring_lost(bot, zone0, who)
		if lost != "":
			bot.log_line("VERIFY look ring %s VOID from y%03d: %s; %d of 8 stills taken (%s), none after" % [base, int(yaw), lost, out.size(), out])
			return out
		# The lens made clear first (TASK 20: walls, backs, stalls, a lamp post, the companion's hood): another cell beside it when not.
		var faults: Array = await _lens_ready(bot, view, who, yaw, "VERIFY look ring %s_y%03d" % [base, int(yaw)])
		lost = _lk_ring_lost(bot, zone0, who)
		if lost != "":
			bot.log_line("VERIFY look ring %s VOID from y%03d: %s; %d of 8 stills taken (%s), none after" % [base, int(yaw), lost, out.size(), out])
			return out
		_lp_yaw(view, yaw)
		await bot.seconds(0.35)
		var open := _panels(bot)
		if not open.is_empty():
			await _close_panels(bot)
		if not faults.is_empty():
			bot.log_line("VERIFY look ring %s_y%03d: no clear stand found (%s); the still is VOID" % [base, int(yaw), "; ".join(faults)])
		await _look_snap(bot, view, "%s_y%03d" % [base, int(yaw)], who if is_instance_valid(who) else bot.me(), yaw)
		out.append(int(yaw))
	return out


## The nearest clearing centre of this zone's level.json (raw: its "clearings", {centre, radius}); (-1, -1) when it has none.
func _lk_clearing(bot: Node) -> Vector2i:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://levels/%s/level.json" % bot.zone()))
	var best := Vector2i(-1, -1)
	if raw is Dictionary and raw.get("clearings") is Array:
		for c: Variant in raw["clearings"]:
			if not c is Dictionary or not c.get("centre") is Array:
				continue
			var at := Vector2i(int(c["centre"][0]), int(c["centre"][1]))
			if World.is_walkable(at) and (best.x < 0 or World.distance(at, bot.cell()) < World.distance(best, bot.cell())):
				best = at
	return best


func _lk_stand_by(bot: Node, who: GridEntity) -> bool:
	for tries in 3:
		if not is_instance_valid(who):
			return false
		var c := _lk_beside(bot, who.tile)
		if c.x < 0:
			return false
		await _lp_walk(bot, c, 0, 40.0 if World.distance(c, bot.cell()) > 12 else 6.0)
		await bot.seconds(0.6)
		await _close_panels(bot)
		if is_instance_valid(who) and World.distance(who.tile, bot.cell()) <= 1:
			return true
	return is_instance_valid(who) and World.distance(who.tile, bot.cell()) <= 2


func _lookkinds(bot: Node, people: bool) -> void:
	var tag := "VERIFY lookkinds" if people else "VERIFY lookfoe"
	await bot.admin("hour 12")
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line(tag + " verdict: can't judge (no Client3D)")
		return
	Net.set_camera_low(true, false)
	await _close_panels(bot)
	_look_zoom(bot, view)
	await bot.settled()
	var rings: Array = []
	var is_foe := func(e: GridEntity) -> bool: return String(e.name).begins_with("Foe") and not e is Player and World.distance(e.tile, bot.cell()) <= 15
	await bot.until(func() -> bool: return bot.seen().any(is_foe), 10.0)
	var foes: Array = bot.seen().filter(is_foe)
	var placed: Array = bot.server_lines("[test] foe ")
	bot.log_line(tag + " foes within 15: %s; the server %s" % [foes.map(func(e: GridEntity) -> String: return "%s %s hp %s" % [bot.label(e), e.tile, e.get("hp")]), placed.slice(0, 2)])
	if not foes.is_empty():
		var foe: GridEntity = foes[0]
		var kind := str(placed[0]).get_slice("[test] foe ", 1).get_slice(" ", 0) if not placed.is_empty() else "foe"
		kind = kind.to_lower().replace("<", "").replace(">", "")
		if not people and bot.zone() == "forest":
			# Off by default now: the runs go to the hills (start (8,111), the foe at (11,111), nothing standing within 4, no canopy) with
			# --still-monsters, since a test foe never comes to me (the coordinator 11-13: no tour waits on a fight or a chase).
			# Into open ground (ui-design 11-13: the forest's join spot sits between the entry's waystones, which hid the foe): the
			# level's nearest clearing centre, the foe let come to me there (run without --still-monsters), my hp topped first.
			var open := _lk_clearing(bot)
			bot.log_line(tag + " open ground: the nearest clearing %s; what stands within 3 of it: %s" % [open, _rs_place_look(bot, open, 3) if open.x >= 0 else "-"])
			if open.x >= 0:
				await _lp_walk(bot, open, 1, 30.0)
				await bot.until(func() -> bool: return is_instance_valid(foe) and World.distance(foe.tile, bot.cell()) <= 2, 20.0)
				bot.log_line(tag + " console: %s" % await bot.admin("hp %s 20" % bot.me().name))
				bot.log_line(tag + " at %s; the foe %s" % [bot.cell(), "at %s, %d from me" % [foe.tile, World.distance(foe.tile, bot.cell())] if is_instance_valid(foe) else "GONE"])
		if is_instance_valid(foe) and await _lk_stand_by(bot, foe):
			await _lk_ring(bot, view, "foe_%s" % kind, foe)
			rings.append("foe_%s" % kind)
		else:
			bot.log_line(tag + " couldn't stand beside %s at %s (me at %s)" % [bot.label(foe), foe.tile, bot.cell()])
	if people:
		var done: Dictionary = {}
		var t0: int = bot.now_msec()
		var pet: Variant = bot.companion()
		var zone0: String = bot.zone()
		for round in 3:
			if bot.zone() != zone0:
				break
			var kinds: Array = bot.seen().filter(func(e: GridEntity) -> bool: return e is Resident and not is_same(e, pet) and e.spawned and World.distance(e.tile, bot.cell()) <= 70 and not done.has(_look_key(e)))
			kinds.sort_custom(func(x: GridEntity, y: GridEntity) -> bool: return World.distance(x.tile, bot.cell()) < World.distance(y.tile, bot.cell()))
			for v: Variant in kinds:
				if bot.now_msec() - t0 > 540000:
					break
				if bot.zone() != zone0:
					# A link took me out of the town (TASK 20, 12-04): the kinds not ringed are said, none rung from another zone.
					bot.log_line(tag + " stops: I am in %s at %s, not %s; the kinds not ringed: %d" % [bot.zone(), bot.cell(), zone0, kinds.size() - kinds.find(v)])
					break
				if not is_instance_valid(v):
					continue  # Asked before the cast: a freed body in a typed loop crashes it (_look_pass's, TASK 20).
				var e := v as GridEntity
				if done.has(_look_key(e)):
					continue
				var key := _look_key(e)
				done[key] = true
				if await _lk_stand_by(bot, e) and is_instance_valid(e) and bot.zone() == zone0:
					await _lk_ring(bot, view, "kind_%s" % key, e)
					rings.append(key)
				elif bot.zone() != zone0:
					continue
				else:
					bot.log_line(tag + " couldn't stand beside %s (at %s, me at %s)" % [key, e.tile if is_instance_valid(e) else "-", bot.cell()])
	bot.expect(not rings.is_empty(), "%s: at least one ring of 8 stills" % tag)
	if not people:
		bot.expect(not foes.is_empty(), "%s: the test foe seen and ringed" % tag)
	bot.log_line(tag + " verdict (joined): server script errors %d; %d rings of 8 at the nearest zoom, low: %s; windows open at the end %s" % [bot.server_lines("SCRIPT ERROR").size(),
		rings.size(), rings, _panels(bot)])



# --- narrate427 (the coordinator 11-13: ui's 427 amended (1), the talk box's narration, notices and party lines) ---------------

var _nr_seen := 0


## The talk box's rows as drawn since the last call (each RichTextLabel's parsed text), logged SHOWN; returned.
func _nr_rows(bot: Node, t0: int) -> Array:
	var out: Array = []
	var talk: Variant = bot.main.get("talk")
	if talk == null:
		return out
	var list: Variant = talk.get("_list")
	if not list is Node:
		return out
	var kids: Array = (list as Node).get_children().filter(func(c: Node) -> bool: return c is RichTextLabel)
	for i in range(_nr_seen, kids.size()):
		var text := (kids[i] as RichTextLabel).get_parsed_text().strip_edges()
		out.append(text)
		bot.log_line("VERIFY narrate427 SHOWN %.1fs \"%s\"" % [(bot.now_msec() - t0) / 1000.0, text])
	_nr_seen = kids.size()
	return out


func _narrate427(bot: Node) -> void:
	var tag := "VERIFY narrate427"
	var t0: int = bot.now_msec()
	await bot.admin("hour 10")
	var talk: Variant = bot.main.get("talk")
	_nr_seen = 0
	var start_rows := _nr_rows(bot, t0)
	bot.log_line(tag + " the box at the start: %d rows" % start_rows.size())
	var rows: Dictionary = {}
	# (1) notices
	bot.log_line(tag + " console: %s" % await bot.admin("restart 600 a tour check"))
	await bot.seconds(2.0)
	bot.log_line(tag + " console: %s" % await bot.admin("restart cancel"))
	await bot.seconds(2.0)
	rows["notice"] = _nr_rows(bot, t0)
	await _lk_snap(bot, "narrate_1_notice", "after restart 600 and restart cancel")
	# (2) a person's party line
	var me_name := str(bot.me().name)
	bot.main._send_chat("/p a party word from the tour")
	await bot.seconds(2.5)
	rows["party"] = _nr_rows(bot, t0)
	await _lk_snap(bot, "narrate_2_party", "after my /p line")
	# (3) narration: gold from the crypt's first robber
	bot.log_line(tag + " console: %s" % await bot.admin("give Tourbot sword"))
	await bot.seconds(1.5)
	var sw := _slot_exact(bot, "sword")
	if sw >= 0 and sw != Items.RIGHT_HAND:
		bot.main.pack_panel.drop(bot.me(), sw, bot.me(), Items.RIGHT_HAND)
		await bot.seconds(1.0)
	# (3a) narration from the sweep on a thing (the same "Server" party line as the gold, 773): the sword put down, swept up.
	_nr_rows(bot, t0)
	World.command(bot.me(), "drop", {})
	await bot.seconds(1.5)
	World.command(bot.me(), "pick_up", {"near": true})
	await bot.seconds(2.5)
	rows["thing"] = _nr_rows(bot, t0)
	await _lk_snap(bot, "narrate_3_thing", "after the sword put down and swept up")
	var sw2 := _slot_exact(bot, "sword")
	if sw2 >= 0 and sw2 != Items.RIGHT_HAND:
		bot.main.pack_panel.drop(bot.me(), sw2, bot.me(), Items.RIGHT_HAND)
		await bot.seconds(1.0)
	# The test imp first (its purse, 1-3 gold, laid where it falls); the crypt's robbers only without one (their purse is empty
	# in a fresh world: ui-design's first run, 11-13).
	var test_foe := func(e: GridEntity) -> bool: return String(e.name).begins_with("Foe") and e is Monster and int(e.get("hp")) > 0
	await bot.until(func() -> bool: return bot.seen().any(test_foe), 8.0)
	var by_imp: bool = bot.seen().any(test_foe)
	bot.log_line(tag + " gold from %s; the server %s" % ["the test foe" if by_imp else "the crypt's robbers", bot.server_lines("[test] foe ").slice(0, 1)])
	if not by_imp:
		await bot.walk_to(TEMPLE_STAIR, 0, 120.0)
		await bot.until(func() -> bool: return bot.zone() == "barrow", 30.0)
	await bot.settled()
	var fell_at := Vector2i(-1, -1)
	var t_fight: int = bot.now_msec()
	while bot.now_msec() - t_fight < 150000 and fell_at.x < 0 and bot.me() != null and int(bot.me().hp) > 0:
		var foe: GridEntity = null
		for e: GridEntity in (bot.seen().filter(test_foe) if by_imp else bot.seen("robber")):
			if e is Monster and int(e.get("hp")) > 0 and (foe == null or World.distance(e.tile, bot.cell()) < World.distance(foe.tile, bot.cell())):
				foe = e
		if foe == null:
			if by_imp and fell_at.x < 0 and not bot.seen().any(func(e: GridEntity) -> bool: return String(e.name).begins_with("Foe")):
				break  # Gone before I reached it (her blow): its last cell is unknown; the verdict says so.
			await bot.seconds(1.0)
			continue
		var at: Vector2i = foe.tile
		if by_imp and World.distance(foe.tile, bot.cell()) > 1:
			# Beside it first (ui-design's narrate2: from (219,47) a click on the imp at (222,47), past the forest entry's posts,
			# never started a fight in 150 s, and the imp never came).
			var side := Vector2i(-1, -1)
			for dd: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]:
				var c: Vector2i = foe.tile + dd
				if World.is_walkable(c) and not c in _lk_links(bot) and not bot.seen().any(func(e: GridEntity) -> bool: return e.tile == c) and (side.x < 0 or World.distance(c, bot.cell()) < World.distance(side, bot.cell())):
					side = c
			if side.x >= 0:
				await bot.walk_to(side, 0, 15.0)
				bot.log_line(tag + " straight beside the imp at %s: at %s (wanted %s)" % [foe.tile, bot.cell(), side])
			else:
				bot.log_line(tag + " no free cell straight beside the imp at %s; diagonal: %s (me at %s)" % [foe.tile, await _lk_stand_by(bot, foe), bot.cell()])
			if not is_instance_valid(foe):
				continue
			at = foe.tile
		await bot.fight(foe, 30.0)
		if not is_instance_valid(foe) or int(foe.get("hp")) <= 0:
			fell_at = at if not is_instance_valid(foe) else foe.tile
	bot.log_line(tag + " the fight: %s; me hp %s; gold on the ground there %s" % ["it fell at %s" % fell_at if fell_at.x >= 0 else "NOTHING FELL in 150 s",
		bot.me().get("hp") if bot.me() != null else "-", World.ground_gold(fell_at) if fell_at.x >= 0 else "-"])
	_nr_rows(bot, t0)
	if fell_at.x >= 0 and bot.me() != null:
		await bot.walk_to(fell_at, 0, 10.0)
		World.command(bot.me(), "pick_up", {"near": true})
		await bot.seconds(2.5)
	rows["gold"] = _nr_rows(bot, t0)
	await _lk_snap(bot, "narrate_3_gold", "after the sweep on his cell")
	var notices: Array = (rows["notice"] as Array).filter(func(r: String) -> bool: return "Restart" in r or "restart" in r)
	var notice_ok: bool = not notices.is_empty() and notices.all(func(r: String) -> bool: return r.begins_with("Notice: ") and not "[party]" in r)
	var party: Array = (rows["party"] as Array).filter(func(r: String) -> bool: return "a party word from the tour" in r)
	var party_ok: bool = not party.is_empty() and str(party[0]).begins_with("[party] ")
	var thing: Array = (rows["thing"] as Array).filter(func(r: String) -> bool: return "pick up" in r)
	var thing_ok: bool = not thing.is_empty() and thing.all(func(r: String) -> bool: return r.begins_with("You pick up") and not "[party]" in r and not "Server:" in r)
	bot.expect(thing_ok, tag + ": the sweep's \"You pick up a sword.\" row, no [party], no Server:")
	bot.log_line(tag + " (joined) the thing swept: %s %s" % ["OK" if thing_ok else ("NO ROW" if thing.is_empty() else "WRONG"), thing])
	var gold: Array = (rows["gold"] as Array).filter(func(r: String) -> bool: return "gold" in r and "pick up" in r)
	var gold_ok: bool = not gold.is_empty() and gold.all(func(r: String) -> bool: return r.begins_with("You pick up") and not "[party]" in r and not "Server:" in r)
	bot.expect(notice_ok, tag + ": the restart notices read \"Notice: ...\", no [party]")
	bot.expect(party_ok, tag + ": my party line reads \"[party] <name>: ...\"")
	bot.expect(gold_ok, tag + ": a \"You pick up N gold.\" row, no [party], no Server:")
	bot.log_line(tag + " verdict (joined): server script errors %d; notices %s %s; party %s %s; gold %s %s" % [bot.server_lines("SCRIPT ERROR").size(),
		"OK" if notice_ok else "WRONG", notices, "OK" if party_ok else "WRONG", party, "OK" if gold_ok else ("NO GOLD ROW" if gold.is_empty() else "WRONG"), gold])



# --- longland (combat 11-13): a long landing's drawn gap against the sim's, at the drawn landing, joined ------------------------

func _ll_fmt(v: Vector2) -> String:
	return "(%.2f, %.2f)" % [v.x, v.y]


## "(8, 111)" -> Vector2(8, 111).
func _ll_vec(text: String) -> Vector2:
	var inner := text.get_slice("(", 1).get_slice(")", 0)
	return Vector2(float(inner.get_slice(",", 0)), float(inner.get_slice(",", 1)))


func _longland(bot: Node) -> void:
	var tag := "VERIFY longland"
	await bot.admin("hour 10")
	var me_name := str(bot.me().name)
	if str(World.wielded(bot.me())) != "battle_axe":
		bot.log_line(tag + " console: %s" % await bot.admin("give Tourbot battle_axe"))
		await bot.seconds(1.5)
		var ax := _slot_exact(bot, "battle_axe")
		if ax >= 0 and ax != Items.RIGHT_HAND:
			bot.main.pack_panel.drop(bot.me(), ax, bot.me(), Items.RIGHT_HAND)
			await bot.seconds(1.0)
	bot.log_line(tag + " console (the hp verb): %s" % await bot.admin("hp %s 20" % me_name))
	var is_foe := func(e: GridEntity) -> bool: return String(e.name).begins_with("Foe") and not e is Player and is_instance_valid(e) and int(e.get("hp")) > 0
	await bot.until(func() -> bool: return bot.seen().any(is_foe), 15.0)
	var delay := int(World.display_delay_ticks)
	bot.log_line(tag + " set up: %s; the foes %s; the server %s; display delay %d ticks" % [_hands_line(bot), bot.seen().filter(is_foe).map(func(e: GridEntity) -> String: return "%s %s" % [bot.label(e), e.tile]),
		bot.server_lines("[test] foe "), delay])
	if not bot.expect(bot.seen().any(is_foe), tag + ": a test foe seen"):
		return
	var view: Node = bot.main.get("_client3d")
	if view != null:
		Net.set_camera_low(true, false)
		_look_zoom(bot, view)
	var samples: Dictionary = {}  # World.tick -> {name: drawn grid position}, "_me" mine
	var seen_strikes: Dictionary = {}
	var rows: Array = []
	var stills := 0
	var last_click := 0
	var t0: int = bot.now_msec()
	var frame := 0
	var strike_key := "windup: %s at (" % me_name
	var take := func() -> void:
		var row: Dictionary = {"_me": Iso.local_to_grid(bot.me().position)}
		for e: GridEntity in bot.seen():
			if is_instance_valid(e) and String(e.name).begins_with("Foe"):
				row[String(e.name)] = Iso.local_to_grid(e.position)
		samples[World.tick] = row
		samples.erase(World.tick - 120)
	while bot.now_msec() - t0 < 150000 and bot.me() != null:
		await bot.frames(1)
		if bot.me() == null:
			break
		frame += 1
		take.call()
		if int(bot.me().hp) < 8:
			await bot.admin("hp %s 20" % me_name)
		var foes: Array = bot.seen().filter(is_foe)
		if foes.is_empty() and frame > 60:
			await bot.seconds(1.0)
			if bot.seen().filter(is_foe).is_empty():
				break
		if not foes.is_empty():
			foes.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return World.distance(a.tile, bot.cell()) < World.distance(b.tile, bot.cell()))
			var him: GridEntity = foes[0]
			var now: int = bot.now_msec()
			var d := World.distance(him.tile, bot.cell())
			if d <= 2 and now - last_click > 900:
				last_click = now
				bot.click(him.tile)
			elif d > 2 and now - last_click > 1500:
				last_click = now
				bot.main._move_click(bot.me(), him.tile)
		if frame % 3 != 0:
			continue
		for l: String in bot.server_lines(strike_key):
			if seen_strikes.has(l) or not " strikes " in l:
				continue
			seen_strikes[l] = true
			var land := int(l.get_slice("[tick ", 1).get_slice("]", 0))
			var mine_at := _ll_vec(l.get_slice(strike_key.trim_suffix("("), 1))
			var after := l.get_slice(" strikes ", 1)
			var foe_name := after.get_slice(" at ", 0).strip_edges()
			var his_at := _ll_vec(after.get_slice(" at ", 1))
			var draw_tick := land + delay
			var late := World.tick > draw_tick + 1
			if not late:
				while World.tick < draw_tick and bot.me() != null:
					await bot.frames(1)
					take.call()
			var at_d: Variant = samples.get(draw_tick)
			var sim_gap := (his_at - mine_at).length()
			if not at_d is Dictionary or not (at_d as Dictionary).has(foe_name):
				rows.append("tick %d %s: sim gap %.2f (me %s, him %s); NO DRAWN SAMPLE at %d (held %s..%s)" % [land, foe_name, sim_gap, mine_at, his_at, draw_tick,
					samples.keys().min(), samples.keys().max()])
				bot.log_line(tag + " (joined) " + rows[-1])
				continue
			var his_drawn: Vector2 = (at_d as Dictionary)[foe_name]
			var my_drawn: Vector2 = (at_d as Dictionary)["_me"]
			var row := "tick %d %s: sim gap %.2f (me %s, him %s, the strike line); at the drawn landing L+%d his drawn %s, mine %s, drawn gap %.2f; his drawn body from his cell at L %.2f" % [
				land, foe_name, sim_gap, mine_at, his_at, delay, _ll_fmt(his_drawn), _ll_fmt(my_drawn), (his_drawn - my_drawn).length(), (his_drawn - his_at).length()]
			if sim_gap >= 2.2 and stills < 4:
				stills += 1
				row += "; still %s%s" % [await bot.still("longland_%d_t%d" % [stills, land]), " (LATE: read at tick %d, drawn landing %d)" % [World.tick, draw_tick] if late else ""]
			rows.append(row)
			bot.log_line(tag + " (joined) " + row)
	var long: Array = rows.filter(func(r: String) -> bool: return float(r.get_slice("sim gap ", 1).get_slice(" ", 0)) >= 2.2)
	bot.log_line(tag + " verdict (joined): server script errors %d; %d strikes of mine measured, %d at a sim gap of 2.2 or more; the server's strikes %d, knockdowns %d; my hp %s; display delay %d" % [
		bot.server_lines("SCRIPT ERROR").size(), rows.size(), long.size(), bot.server_lines(strike_key).size(), bot.server_lines("knocked down by %s" % me_name).size(),
		bot.me().get("hp") if bot.me() != null else "-", delay])
	bot.expect(not rows.is_empty(), tag + ": strikes of mine measured")



# --- fade623 (environment 11-13: 623 amended (6) and (7), the outdoor fade across link crossings), joined ---------------------

const FD_WILDS_LINK := Vector2i(14, 128)
const FD_FOREST_LINK := Vector2i(222, 48)
const FD_HOUSE := Vector2i(214, 194)  # H1, building.house, door south
const FD_OPEN := Vector2i(200, 210)


func _fd_sets(view: Node) -> String:
	var out: Array = []
	for key: String in ["_hiding", "_lined", "_close_at", "_faded_close", "_inside_hiding"]:
		var v: Variant = view.get(key)
		out.append("%s %s" % [key, (v as Dictionary).size() if v is Dictionary else "?"])
	out.append("freed keys in _close_at %d" % _fd_freed(view))
	return ", ".join(out)


## Freed pieces still held in _close_at (environment: after a crossing it should hold only live ones). Untyped, so a freed key
## is read without the typed loop's throw.
func _fd_freed(view: Node) -> int:
	var d: Variant = view.get("_close_at")
	var n := 0
	if d is Dictionary:
		for k: Variant in (d as Dictionary).keys():
			if not is_instance_valid(k):
				n += 1
	return n


func _fd_snap(bot: Node, view: Node, name: String, what: String) -> void:
	var b: Dictionary = Companion.building_at(bot.cell())
	bot.log_line("VERIFY fade623 %s: %s; zone %s at %s (%s), yaw %s; the fade sets: %s; within 3: %s" % [name, what, bot.zone(), bot.cell(),
		("in %s %s" % [b.get("slot", "?"), b.get("rect", "")]) if not b.is_empty() else "outdoors", view.get("yaw"), _fd_sets(view), _rs_place_look(bot, bot.cell(), 3)])
	await _lk_snap(bot, "fade_" + name, what)


func _fd_yaw(bot: Node, view: Node, yaw: float) -> void:
	for key: String in ["yaw", "_yaw_step", "_ease_from", "_ease_to"]:
		view.set(key, yaw)
	view.set("_ease_t", 1.0)
	await bot.seconds(0.8)


func _fd_cross(bot: Node, at: Vector2i, to_zone: String) -> bool:
	var from: String = bot.zone()
	await bot.walk_to(at, 0, 30.0)
	var ok: bool = await bot.until(func() -> bool: return bot.zone() == to_zone, 20.0)
	await bot.settled()
	await bot.seconds(1.5)
	var view: Node = bot.main.get("_client3d")
	var freed := _fd_freed(view) if view != null else -1
	bot.log_line("VERIFY fade623 crossed %s -> %s by %s: %s, now at %s; freed keys in _close_at %d" % [from, to_zone, at, "OK" if ok else "NOT CROSSED (in %s)" % bot.zone(), bot.cell(), freed])
	bot.expect(freed == 0, "VERIFY fade623: after crossing to %s, _close_at holds only live pieces" % to_zone)
	return ok


func _fd_wilds_checks(bot: Node, view: Node, round: int) -> void:
	# In the house: its rect from the level, a walkable cell inside, walked to through its door.
	# H1's cells from the level (Level.inside_cells, the building whose code is H1): a building has no "rect", and its "at" need not
	# be one of its inside cells (look_fade623 on 2d7495abd: NOT FOUND).
	var level: Dictionary = Level.load_level("wilds") if Level.exists("wilds") else {}
	var blds: Array = level.get("buildings", [])
	var cells_in: Dictionary = level.get("building_cells", Level.inside_cells(blds))
	var b: Dictionary = {}
	var rect: Variant = null
	for c: Vector2i in cells_in:
		var bd: Dictionary = blds[cells_in[c]]
		if str(bd.get("code", "")) == "H1":
			b = bd
			rect = Rect2i(c, Vector2i.ONE) if rect == null else (rect as Rect2i).expand(c)
	if rect is Rect2i:
		rect = Rect2i((rect as Rect2i).position, (rect as Rect2i).size + Vector2i.ONE)
	var inside := Vector2i(-1, -1)
	if rect is Rect2i:
		var rr := rect as Rect2i
		for y in range(rr.position.y, rr.end.y):
			for x in range(rr.position.x, rr.end.x):
				var c := Vector2i(x, y)
				if World.is_walkable(c) and (inside.x < 0 or absi(c.x - rr.get_center().x) + absi(c.y - rr.get_center().y) < absi(inside.x - rr.get_center().x) + absi(inside.y - rr.get_center().y)):
					inside = c
	var door: Vector2i = Vector2i(rect.get_center().x, (rect as Rect2i).end.y) if rect is Rect2i else FD_HOUSE + Vector2i(0, 2)
	bot.log_line("VERIFY fade623 house H1: %s %s; inside cell %s; to its door side %s: %s" % [b.get("slot", "NOT FOUND"), rect, inside, door, await bot.admin("move Tourbot %d %d wilds" % [door.x, door.y])])
	await bot.settled()
	if inside.x >= 0:
		await bot.walk_to(inside, 0, 20.0)
	bot.log_line("VERIFY fade623 house H1: I stand at %s (inside %s)" % [bot.cell(), rect is Rect2i and (rect as Rect2i).has_point(bot.cell())])
	await _fd_yaw(bot, view, 0.0)
	await _fd_snap(bot, view, "r%d_house_in" % round, "in a house: its walls on the camera's side see-through, its roof off")
	var inside_set: Variant = view.get("_inside_hiding")
	bot.expect(inside_set is Dictionary and not (inside_set as Dictionary).is_empty(), "VERIFY fade623: round %d, in H1 the inside set (_inside_hiding) is not empty" % round)
	# Behind its north wall from outside: the house between me and the camera (the camera's side is +x+y at yaw 0).
	if rect is Rect2i:
		var rr2 := rect as Rect2i
		var behind := Vector2i(rr2.get_center().x, rr2.position.y - 1)
		if not World.is_walkable(behind):
			behind = Vector2i(rr2.position.x - 1, rr2.get_center().y)
		bot.log_line("VERIFY fade623 console: %s" % await bot.admin("move Tourbot %d %d wilds" % [behind.x, behind.y]))
		await bot.until(func() -> bool: return bot.cell() == behind, 8.0)
		await bot.settled()
		await _fd_yaw(bot, view, 0.0)
		await _fd_snap(bot, view, "r%d_behind_house" % round, "behind H1's wall from outside: nothing fades, my rim shows through it")
	# Out in the open.
	bot.log_line("VERIFY fade623 console: %s" % await bot.admin("move Tourbot %d %d wilds" % [FD_OPEN.x, FD_OPEN.y]))
	await bot.until(func() -> bool: return bot.cell() == FD_OPEN, 8.0)
	await bot.settled()
	await _fd_yaw(bot, view, 0.0)
	await _fd_snap(bot, view, "r%d_open" % round, "out in the open: no rim")


func _fade623(bot: Node) -> void:
	var tag := "VERIFY fade623"
	await bot.admin("hour 12")
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line(tag + " verdict: can't judge (no Client3D)")
		return
	Net.set_camera_low(true, false)
	_look_zoom(bot, view)
	await _close_panels(bot)
	var crossed := 0
	for round: int in [1, 2]:
		# A: by the wilds' forest link
		bot.log_line(tag + " console: %s" % await bot.admin("move Tourbot %d %d wilds" % [FD_WILDS_LINK.x - 1, FD_WILDS_LINK.y - 3]))
		await bot.until(func() -> bool: return bot.zone() == "wilds" and World.distance(bot.cell(), FD_WILDS_LINK) <= 4, 10.0)
		await bot.settled()
		for yaw: float in [0.0, 180.0]:
			await _fd_yaw(bot, view, yaw)
			await _fd_snap(bot, view, "r%d_wilds_link_y%d" % [round, int(yaw)], "by the wilds' forest link: the entry's evergreens by the lens")
		# B: into the forest
		if await _fd_cross(bot, FD_WILDS_LINK, "forest"):
			crossed += 1
		for yaw: float in [0.0, 180.0]:
			await _fd_yaw(bot, view, yaw)
			await _fd_snap(bot, view, "r%d_forest_y%d" % [round, int(yaw)], "the forest after crossing: a crown by the lens hidden; trees behind me: no fade, my rim")
		# C: back to the wilds
		var back_at := FD_FOREST_LINK
		if await _fd_cross(bot, back_at, "wilds"):
			crossed += 1
		await _fd_wilds_checks(bot, view, round)
	bot.log_line(tag + " verdict (joined): server script errors %d; %d crossings of 4; stills %d (the client's SCRIPT ERROR / \"previously freed\" count is in godot.log)" % [
		bot.server_lines("SCRIPT ERROR").size(), crossed, _look_n])
	bot.expect(crossed == 4, tag + ": four link crossings walked")



# --- pond (terrain 11-13: the bigger pond, Snagfin's pool_221_224), joined ---------------------------------------------------

const PD_DOOR := Vector2i(221, 227)
const PD_DOCK := Vector2i(222, 227)
const PD_SOUTH := Vector2i(229, 235)
const PD_EAST := Vector2i(236, 230)
const PD_NORTH := Vector2i(229, 223)
const PD_OTHER := Vector2i(33, 118)
const PD_POOL := "pool_221_224"


## The nearest walkable cell to [param at] within 3, or [param at].
func _pd_land(at: Vector2i, reach := 3) -> Vector2i:
	for rr in range(0, reach + 1):
		for dx in range(-rr, rr + 1):
			for dy in range(-rr, rr + 1):
				var c := at + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == rr and World.is_walkable(c) and not World.is_water(c):
					return c
	return at


## A walk with its trail: every cell I stand on, water cells among them, stalls (the same cell 3 s or more short of the goal),
## the flips before and after, the server's stuck/refused lines; returns whether I reached [param to].
func _pd_walk(bot: Node, to: Vector2i, label: String, most := 60.0) -> bool:
	var trail: Array[Vector2i] = [bot.cell()]
	var wet: Array[Vector2i] = []
	var stalls: Array = []
	var flips0: int = int(bot.flips.get("most", 0)) if bot.get("flips") is Dictionary else -1
	var stuck0: int = bot.server_lines("stuck").size()
	var refused0: int = bot.server_lines("refused").size()
	bot.walk_to(to, 0, most)  # Not awaited: the trail is read beside it.
	var t0: int = bot.now_msec()
	var still_since: int = t0
	while bot.now_msec() - t0 < int(most * 1000.0):
		await bot.seconds(0.2)
		var c: Vector2i = bot.cell()
		if c != trail[-1]:
			trail.append(c)
			still_since = bot.now_msec()
			if World.is_water(c):
				wet.append(c)
		elif c != to and bot.now_msec() - still_since >= 3000:
			stalls.append("%s at %.1f s" % [c, (bot.now_msec() - t0) / 1000.0])
			still_since = bot.now_msec()
		if c == to:
			break
	await bot.seconds(0.5)
	var reached: bool = bot.cell() == to
	var flips1: int = int(bot.flips.get("most", 0)) if bot.get("flips") is Dictionary else -1
	bot.log_line("VERIFY pond %s (joined): to %s %s in %.1f s; trail %s; water cells stood on %s; stalls %s; flips (longest back-and-forth run) %d -> %d %s; server stuck +%d, refused +%d %s" % [
		label, to, "REACHED" if reached else "NOT reached (at %s)" % bot.cell(), (bot.now_msec() - t0) / 1000.0, trail, wet, stalls, flips0, flips1,
		bot.flips.get("cells", []) if bot.get("flips") is Dictionary else "-", bot.server_lines("stuck").size() - stuck0, bot.server_lines("refused").size() - refused0,
		bot.server_lines("refused").slice(refused0).slice(0, 3)])
	bot.expect(wet.is_empty(), "VERIFY pond %s: never stood in a water cell (one client)" % label)
	bot.expect(stalls.is_empty(), "VERIFY pond %s: never stuck (3 s on one cell short of the goal) (one client)" % label)
	return reached


func _pd_shot(bot: Node, view: Node, name: String, way: Vector2, what: String) -> void:
	await _fd_yaw(bot, view, _os_facing(way))
	await bot.seconds(0.6)
	await _lk_snap(bot, "pond_" + name, what)


## One cast from where I stand: the server's "casts into" line names the pond; reeled in after.
func _pd_cast(bot: Node, label: String) -> void:
	var rod := _slot_of(bot, "rod")
	var lines0: int = bot.server_lines("casts into").size()
	var refused0: int = bot.server_lines("[fish] refused").size()
	if rod < 0:
		bot.expect(false, "VERIFY pond %s: a rod in my pack" % label)
		return
	bot.main.use_slot(rod)
	await bot.until(func() -> bool: return bot.server_lines("casts into").size() > lines0 or bot.server_lines("[fish] refused").size() > refused0, 6.0)
	var cast: Array = bot.server_lines("casts into").slice(lines0)
	var line := str(cast[0]) if not cast.is_empty() else ""
	bot.log_line("VERIFY pond %s (joined): at %s, my fishing %s; server %s; refused %s" % [label, bot.cell(), bot.me().fishing, line if not line.is_empty() else "NO cast line",
		bot.server_lines("[fish] refused").slice(refused0)])
	bot.expect(PD_POOL in line, "VERIFY pond %s: the cast goes into %s (one client)" % [label, PD_POOL])
	await bot.seconds(2.0)
	var r2 := _slot_of(bot, "rod")
	if r2 >= 0:
		bot.main.use_slot(r2)  # Reeled in.
	await bot.seconds(1.5)


func _pond(bot: Node) -> void:
	var tag := "VERIFY pond"
	await bot.admin("hour 12")
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line(tag + " verdict: can't judge (no Client3D)")
		return
	bot.log_line("%s give: %s" % [tag, await bot.admin("give Tourbot fishing_rod")])
	await _close_panels(bot)
	await _fl_cam(bot, view, true, 0.0)
	bot.log_line("%s start at %s (%s); water at the dock's east %s, the door %s walkable %s, the dock's end walkable %s" % [tag, bot.cell(), bot.zone(),
		World.is_water(PD_DOCK + Vector2i(1, 0)), PD_DOOR, World.is_walkable(PD_DOOR), World.is_walkable(PD_DOCK)])
	# 1. To his door, then the dock's end.
	var r1a := await _pd_walk(bot, PD_DOOR, "1 to his door", 120.0)
	var r1b := await _pd_walk(bot, PD_DOCK, "1 onto the dock's end", 20.0)
	bot.expect(r1b, "%s 1: the walk reaches the dock's end %s (door reached %s) (one client)" % [tag, PD_DOCK, r1a])
	await _pd_shot(bot, view, "1_dock_sw", Vector2(-1, 1), "the dock and his shack, looking sw")
	await _pd_shot(bot, view, "1_dock_nw", Vector2(-1, -1), "the dock and his shack, looking nw")
	# 5a. A cast from the dock's end.
	await _pd_cast(bot, "5 cast from the dock's end")
	# 2. The south bank round to the east end.
	var south := _pd_land(PD_SOUTH)
	var east := _pd_land(PD_EAST)
	var r2a := await _pd_walk(bot, south, "2 the south bank to %s" % south, 60.0)
	var r2b := await _pd_walk(bot, east, "2 round to the east end %s" % east, 60.0)
	bot.expect(r2a and r2b, "%s 2: the south bank walked to %s and %s (one client)" % [tag, south, east])
	# 3. Four ways from the south.
	await _pd_walk(bot, south, "3 back to %s" % south, 40.0)
	for w: Array in [["ne", Vector2(1, -1)], ["se", Vector2(1, 1)], ["sw", Vector2(-1, 1)], ["nw", Vector2(-1, -1)]]:
		await _pd_shot(bot, view, "3_south_%s" % w[0], w[1], "the rim, reeds, stones and bank from the south, looking %s" % w[0])
	# 5b. A cast from the south bank.
	await _pd_cast(bot, "5 cast from the south bank")
	# 4. High camera over the pond.
	var north := _pd_land(PD_NORTH)
	var over: Vector2i = north if await _pd_walk(bot, north, "4 to the north shore %s" % north, 60.0) else bot.cell()
	for z: float in [1.0, 1.5]:
		await _fl_cam(bot, view, false, z)
		await _pd_shot(bot, view, "4_high_z%s" % str(z).replace(".", ""), Vector2(-1, 1), "the pond whole from %s, high camera, zoom %s" % [over, z])
	# 6. Another pond.
	var land6 := _pd_land(PD_OTHER, 10)
	bot.log_line("%s console (the land nearest (33,118): %s, water there %s): %s" % [tag, land6, World.is_water(PD_OTHER), await bot.admin("move Tourbot %d %d wilds" % [land6.x, land6.y])])
	await bot.until(func() -> bool: return World.distance(bot.cell(), land6) <= 3, 10.0)
	await bot.settled()
	await bot.seconds(2.0)
	var toward := Vector2(PD_OTHER - bot.cell()) if bot.cell() != PD_OTHER else Vector2(-1, 1)
	for z: float in [1.0, 1.5]:
		await _fl_cam(bot, view, false, z)
		await _pd_shot(bot, view, "6_other_z%s" % str(z).replace(".", ""), toward, "the pond at (33,118) from %s, high camera, zoom %s" % [bot.cell(), z])
	bot.log_line(tag + " verdict (joined, one client): server script errors %d; stills %d (the client's SCRIPT ERROR count is in godot.log)" % [bot.server_lines("SCRIPT ERROR").size(), _look_n])


# --- farmer (economy 11-13: rows3, 613 amended (8) the walk-in farmer and free first field, 449 amended (1) the summer sowing) ------

const FM_COUNTER := Vector2i(193, 196)
const FM_NAMES := ["Tam", "Wynn", "Edda", "Rolf", "Hilde", "Bert"]


## The town sheet (N) opened at the counter: its lines about the field and the Planned / Building / Standing heads; closed after.
func _fm_sheet(bot: Node, label: String) -> Array:
	await _close_panels(bot)
	await bot.key(KEY_N)
	await bot.seconds(1.5)
	# The buildings words are on the Ledger tab (TownSheet.buildings_words); the window opens on Stores.
	var tabbed: bool = bot.press("Ledger")
	await bot.seconds(1.0)
	bot.log_line("VERIFY farmer sheet %s: the Ledger tab pressed %s" % [label, tabbed])
	var rows: Array = bot.texts().filter(func(t: String) -> bool: return "field" in t.to_lower() or "Planned" in t or "Building" in t or "Standing" in t)
	bot.log_line("VERIFY farmer sheet %s (joined): %s" % [label, rows.map(func(t: String) -> String: return t.left(160))])
	await _snap(bot, "farmer_sheet_" + label)
	await bot.key(KEY_N)
	await _close_panels(bot)
	return rows


func _fm_line(bot: Node, words: String) -> String:
	var got: Array = bot.server_lines(words)
	return str(got[0]) if not got.is_empty() else ""


## The index of the first server line holding [param words] among all [towns]/[production] lines, -1 if none.
func _fm_at(all: Array, words: String) -> int:
	for i in all.size():
		if words in str(all[i]):
			return i
	return -1


func _farmer(bot: Node, last_row := 7) -> void:
	var tag := "VERIFY farmer"
	var t_start: int = bot.now_msec()
	var deadline := t_start + 27 * 60 * 1000
	# 1. The boot lines, before anything of mine (the server log reaches the file late: up to 60 s for the order).
	await bot.until(func() -> bool: return not bot.server_lines("orders field built by a carpenter").is_empty(), 60.0)
	var all: Array = bot.server_lines("wilds/store")
	var comes := _fm_at(all, "the farmer comes to work the field")
	var waits := _fm_at(all, "the farmer waits for a field")
	var sets := _fm_at(all, "the town sets about building a field")
	var orders := _fm_at(all, "orders field built by a carpenter")
	bot.log_line("%s boot (joined): comes #%d, waits #%d, sets about #%d, orders #%d: %s" % [tag, comes, waits, sets, orders,
		[comes, waits, sets, orders].filter(func(i: int) -> bool: return i >= 0).map(func(i: int) -> String: return str(all[i]).left(160))])
	bot.expect(comes >= 0 and waits > comes and sets > waits, "%s 1: \"comes to work the field\", \"waits for a field\", \"the town sets about building a field\" in that order at boot (one client)" % tag)
	bot.expect(orders >= 0 and "\"wood\": 6" in str(all[orders]) and "3000 steps" in str(all[orders]), "%s 1: the field ordered of a carpenter, wood 6, 3000 steps (one client)" % tag)
	var farmer := ""
	if comes >= 0:
		var nm_m := RegEx.create_from_string("(\\S+) the farmer comes").search(str(all[comes]))
		farmer = nm_m.get_string(1) if nm_m != null else ""
	# 2. The sheet: Planned: the field.
	await bot.walk_to(FM_COUNTER, 1, 120.0)
	await bot.settled()
	var sheet2 := await _fm_sheet(bot, "2_planned")
	bot.expect(sheet2.any(func(t: String) -> bool: return "Planned: the field." in t or ("Planned" in t and "the field" in t)), "%s 2: the town sheet reads \"Planned: the field.\" (one client)" % tag)
	# 3. The farmer's body in town, nobody having done anything.
	await bot.until(func() -> bool: return _find_person(bot, farmer) != null, 20.0)
	var body := _find_person(bot, farmer) if not farmer.is_empty() else null
	bot.log_line("%s 3 (joined): the farmer %s: %s at %s, trade %s, worker %s" % [tag, farmer if not farmer.is_empty() else "UNNAMED", "seen" if body != null else "NOT SEEN",
		body.tile if body != null else "-", body.get("trade") if body != null else "-", str(body.get("worker_id")).get_slice(":", 0) if body != null else "-"])
	bot.expect(body != null, "%s 3: %s the farmer is in town, come on his own (one client)" % [tag, farmer])
	# 4. Wood stocked: the carpenter's first start is the field.
	var starts0: int = bot.server_lines("(carpenter) starts ").size()
	bot.log_line("%s 4 stock: %s" % [tag, await bot.admin("stock wilds/store wood 6")])
	var started: bool = await bot.until(func() -> bool: return bot.server_lines("(carpenter) starts ").size() > starts0, 60.0)
	var first_start: String = str(bot.server_lines("(carpenter) starts ").slice(starts0)[0]) if started else ""
	bot.log_line("%s 4 (joined): the first start after the stock %s" % [tag, first_start.left(200) if started else "NONE in 60 s"])
	bot.expect(started and "starts field #" in first_start and "at wilds/store:carpenter" in first_start, "%s 4: the carpenter's first build is the field (one client)" % tag)
	# The Ledger hears a build's stage on the towns' turn (Towns._stages): asked up to 60 s after the start, each read logged.
	var t4: int = bot.now_msec()
	var sheet4: Array = []
	var building := false
	for i in 6:
		await bot.seconds(10.0)
		sheet4 = await _fm_sheet(bot, "4_building" if i == 0 else "4_building_%ds" % [10 * (i + 1)])
		building = sheet4.any(func(t: String) -> bool: return "Building" in t and "the field" in t)
		if building:
			break
	bot.log_line("%s 4 (joined): the Ledger %s %.1f s after the start; server step lines since: %s" % [tag, "reads Building" if building else "never read Building", (bot.now_msec() - t4) / 1000.0,
		bot.server_lines("field").slice(-3).map(func(l: String) -> String: return l.left(120))])
	bot.expect(building, "%s 4: the sheet reads \"Building: the field, ...\" once the build is under way (%s) (one client)" % [tag, sheet4.map(func(t: String) -> String: return t.left(120))])
	if last_row <= 4:
		bot.log_line(tag + " verdict (joined, one client, rows 1-4): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())
		return
	# 5. The field stands.
	var stands: bool = await bot.until(func() -> bool: return not _fm_line(bot, "the field stands at its first stage").is_empty() or bot.now_msec() > deadline, 9 * 60.0)
	stands = not _fm_line(bot, "the field stands at its first stage").is_empty()
	var t5: int = bot.now_msec()
	bot.log_line("%s 5 (joined): %s at %.1f min" % [tag, _fm_line(bot, "the field stands at its first stage").left(160) if stands else "NOT stood", (t5 - t_start) / 60000.0])
	bot.expect(stands, "%s 5: \"the field stands at its first stage\" (one client)" % tag)
	if stands:
		var sheet5 := await _fm_sheet(bot, "5_standing")
		bot.expect(sheet5.any(func(t: String) -> bool: return "Standing" in t and "field" in t) or (sheet5.any(func(t: String) -> bool: return "Standing" in t) and sheet5.any(func(t: String) -> bool: return "field" in t.to_lower())),
			"%s 5: the sheet lists the field under Standing (one client)" % tag)
	# 6. Sown in summer.
	var sown: bool = await bot.until(func() -> bool: return not _fm_line(bot, "the field is sown").is_empty() or bot.now_msec() > deadline, 10 * 60.0)
	sown = not _fm_line(bot, "the field is sown").is_empty()
	bot.log_line("%s 6 (joined): %s at %.1f min; season lines %s" % [tag, _fm_line(bot, "the field is sown").left(160) if sown else "NOT sown", (bot.now_msec() - t_start) / 60000.0,
		bot.server_lines("autumn").slice(0, 3)])
	bot.expect(sown, "%s 6: \"the field is sown\" (the summer sowing) (one client)" % tag)
	# 7. The harvest, smaller.
	var food0: String = await bot.admin("makers wilds/store")
	bot.log_line("%s 7 store before: %s" % [tag, food0.left(400)])
	await bot.until(func() -> bool: return not _fm_line(bot, "the harvest is in").is_empty() or bot.now_msec() > deadline, maxf((deadline - bot.now_msec()) / 1000.0, 1.0))
	var harvest := _fm_line(bot, "the harvest is in")
	if harvest.is_empty():
		bot.log_line("%s 7 (joined): the harvest NOT REACHED by %.1f min (not a fail)" % [tag, (bot.now_msec() - t_start) / 60000.0])
	else:
		var n := -1
		var m := RegEx.create_from_string("harvest is in: (\\d+) food").search(harvest)
		if m != null:
			n = int(m.get_string(1))
		bot.log_line("%s 7 (joined): %s at %.1f min; store after: %s" % [tag, harvest.left(160), (bot.now_msec() - t_start) / 60000.0, (await bot.admin("makers wilds/store")).left(400)])
		bot.expect(n >= 0 and n < 182, "%s 7: the late harvest well under a whole summer's 182 (%d) (one client)" % [tag, n])
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


# --- voice's befores (voice 11-13 22:5x): a friend going down (two bots), a buy away from the counter ----------------------

const FR_AT := Vector2i(200, 210)


## What reaches me since [param t0]: party lines, speech, texts new on my screen (against [param base]); one line, returned.
func _vb_seen(bot: Node, t0: int, base: Dictionary, label: String) -> Dictionary:
	var told: Array = bot.told_since(t0).map(func(l: Dictionary) -> String: return "+%d ms \"%s\"" % [int(l["msec"]) - t0, l["text"]])
	var heard: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t0).map(func(l: Dictionary) -> String:
		return "+%d ms %s: \"%s\"" % [int(l["msec"]) - t0, l["speaker"], l["text"]])
	var fresh: Array = []
	for t: String in bot.texts():
		if not base.has(t) and not t.strip_edges().is_empty():
			fresh.append(t.left(140))
	bot.log_line("%s: told %s; heard %s; new on screen %s" % [label, told, heard, fresh])
	return {"told": told, "heard": heard, "fresh": fresh}


func _vb_base(bot: Node) -> Dictionary:
	var base := {}
	for t: String in bot.texts():
		base[t] = true
	return base


func _vb_bot(bot: Node) -> int:
	return int(bot.call("tour_bot")) if bot.has_method("tour_bot") else 1


func _friend_down(bot: Node, blessed: bool) -> void:
	var n := _vb_bot(bot)
	var tag := "VERIFY friend_down %s bot%d" % ["blessed" if blessed else "alone", n]
	if n == 1:
		await bot.admin("hour 12")
		if not await bot.wait_mark("joined2", 180.0):
			bot.expect(false, tag + ": bot 2 joined")
			return
		bot.log_line("%s console: %s; %s" % [tag, await bot.admin("move Tourbot %d %d wilds" % [FR_AT.x, FR_AT.y]), await bot.admin("move Tourbot2 %d %d wilds" % [FR_AT.x + 2, FR_AT.y])])
		for who: String in ["Tourbot", "Tourbot2"]:
			bot.log_line("%s mark %s: %s" % [tag, who, await bot.admin("mark %s %sdraugr" % [who, "" if blessed else "-"])])
		await bot.seconds(4.0)
		bot.mark("placed")
	else:
		bot.mark("joined2")
		if not await bot.wait_mark("placed", 180.0):
			bot.expect(false, tag + ": placed by bot 1")
			return
	await bot.settled()
	var other_name := "Tourbot2" if n == 1 else "Tourbot"
	await bot.until(func() -> bool: return bot.seen().any(func(e: GridEntity) -> bool: return e is Player and e != bot.me() and e.spawned), 20.0)
	var other: GridEntity = null
	for e: GridEntity in bot.seen():
		if e is Player and e != bot.me() and e.spawned:
			other = e
	bot.log_line("%s: me at %s, %s at %s (%s cells)" % [tag, bot.cell(), other_name, other.tile if other != null else "NOT SEEN", World.distance(other.tile, bot.cell()) if other != null else -1])
	if n == 2:
		var base := _vb_base(bot)
		var t_watch: int = bot.now_msec()  # 914: his told lines read from before the blow, the fall timed by my own sight of him downed.
		var t_down := -1
		var struck_at: String = str(bot.out_dir).path_join("sync").path_join("struck")
		bot.mark("watching")
		while not FileAccess.file_exists(struck_at) and bot.now_msec() - t_watch < 60000:
			if t_down < 0 and other != null and is_instance_valid(other) and World.is_downed(other):
				t_down = bot.now_msec()
			await bot.seconds(0.1)
		if not await bot.wait_mark("struck", 1.0):
			return
		var t0: int = bot.now_msec()
		var shot1 := false
		var shot6 := false
		while bot.now_msec() - t0 < 15000:
			if not shot1 and bot.now_msec() - t0 >= 1000:
				shot1 = true
				await _lk_snap(bot, "friend_%s_1s" % ("blessed" if blessed else "alone"), "bot 2 watching Tourbot go down, 1 s on")
			if t_down < 0 and other != null and is_instance_valid(other) and World.is_downed(other):
				t_down = bot.now_msec()
			if not shot6 and bot.now_msec() - t0 >= 6000:
				shot6 = true
				await _lk_snap(bot, "friend_%s_6s" % ("blessed" if blessed else "alone"), "bot 2 watching Tourbot down, 6 s on")
			await bot.seconds(0.25)
		var d := _vb_seen(bot, t0, base, tag + " (joined) what Tourbot2 got in 15 s after Tourbot's fall")
		var want := "Tourbot is down. A blessed hand beside them can bring them back within" if blessed else "Tourbot is mortally wounded."
		var got: Array = bot.told_since(t_watch).filter(func(l: Dictionary) -> bool: return want in str(l["text"]))
		var dt: int = int(got[0]["msec"]) - t_down if not got.is_empty() and t_down >= 0 else 99999
		bot.log_line("%s 914: I saw him downed at %s ms after watching; told since watching %s" % [tag, t_down - t_watch if t_down >= 0 else -1, bot.told_since(t_watch).map(func(l: Dictionary) -> String: return "+%d ms \"%s\"" % [int(l["msec"]) - t_watch, l["text"]])])
		bot.expect(not got.is_empty() and absi(dt) <= 1000, "%s: the player beside him is told \"%s...\" within a second of his fall (%s ms from my first sight of him downed; polls 0.1-0.25 s) (second client)" % [tag, want, dt if dt != 99999 else "never"])
		bot.log_line("%s: Tourbot downed as I see him %s (hp %s)" % [tag, World.is_downed(other) if other != null else "-", other.get("hp") if other != null else "-"])
		bot.mark("watched")
	else:
		if not await bot.wait_mark("watching", 60.0):
			return
		# 914 rerun (look_friend_alone3: "struck to 0" with no fall on 19c8dad11): my shelter state logged before the blow, and the blow
		# only once a shelter (decision 661, World.damage lands nothing on a sheltered body) is over, 20 s at most; a second try if no fall.
		var sh := func() -> String: return "sheltered %s protected %s sheltering %s hp %s" % [bot.me().get("sheltered"), bot.me().get("protected"), bot.me().get("sheltering"), bot.me().get("hp")]
		bot.log_line("%s before the blow: %s; the server %s" % [tag, sh.call(), bot.server_lines("Player1").slice(-3)])
		var t_sh: int = bot.now_msec()  # "protected" is the replicated one (GridEntity.REPLICATED); "sheltered" never reaches the client.
		await bot.until(func() -> bool: return not bool(bot.me().get("protected")), 25.0)
		bot.log_line("%s the shelter: protected cleared %d ms after watching began" % [tag, bot.now_msec() - t_sh])
		bot.log_line("%s at the blow: %s" % [tag, sh.call()])
		var base1 := _vb_base(bot)
		var t1: int = bot.now_msec()
		bot.log_line("%s blow: %s" % [tag, await bot.admin("hp Tourbot 0")])
		if not await bot.until(func() -> bool: return World.is_downed(bot.me()), 3.0):
			bot.log_line("%s NO FALL 3 s after the blow: %s; the server %s; again: %s" % [tag, sh.call(), bot.server_lines("Player1").slice(-4), await bot.admin("hp Tourbot 0")])
			bot.expect(await bot.until(func() -> bool: return World.is_downed(bot.me()), 3.0), "%s: \"hp Tourbot 0\" downs me (the test's own precondition; %s) (one client)" % [tag, sh.call()])
		bot.mark("struck")
		await bot.wait_mark("watched", 40.0)
		var d1 := _vb_seen(bot, t1, base1, tag + " (joined) what Tourbot (the fallen) got")
		bot.expect((d1["told"] as Array).any(func(t: String) -> bool: return "You are mortally wounded" in t), "%s: the fallen keeps his own line, \"You are mortally wounded...\" (one client)" % tag)
		bot.log_line("%s: I am downed %s; server party lines are not printed (party_log is the server's)" % [tag, World.is_downed(bot.me()) if bot.me() != null else "-"])
	bot.log_line(tag + " verdict (joined, two clients): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


var _ba_offers: Array = []
var _ba_from := ""


func _ba_msg(kind: String, data: Dictionary) -> void:
	if kind == "offers":
		_ba_offers = Array(data.get("offers", []))
		_ba_from = str(data.get("entity", ""))


func _ba_counter(bot: Node, near: Vector2i) -> GridEntity:
	var best: GridEntity = null
	for e: GridEntity in bot.seen():
		if e is Chest and bool(e.get("shop")) and (best == null or World.distance(e.tile, near) < World.distance(best.tile, near)):
			best = e
	return best


## [param who]'s offers to me now (the "offers" command; I stand within hearing).
func _ba_ask(bot: Node, who: GridEntity) -> Array:
	_ba_offers = []
	_ba_from = ""
	World.command(bot.me(), "offers", {"entity": str(who.get_path())})
	await bot.until(func() -> bool: return _ba_from == str(who.get_path()), 5.0)
	return _ba_offers.duplicate()


func _ba_first(offers: Array, accept: String) -> Dictionary:
	for o: Variant in offers:
		if o is Dictionary and str((o as Dictionary).get("accept", "")) == accept:
			return o
	return {}


var _ba_counter_at := Vector2i(-1, -1)


func _ba_try(bot: Node, who: GridEntity, accept: String, how: String, label: String) -> Dictionary:
	await _close_panels(bot)
	await bot.click(who.tile)
	await bot.seconds(1.0)
	var offers := await _ba_ask(bot, who)
	var buy := _ba_first(offers, accept)
	var me: Player = bot.me()
	var gold0 := int(bot.main.gold)
	var pack0: Array = Array(me.slots).duplicate()
	var base := _vb_base(bot)
	var t0: int = bot.now_msec()
	bot.log_line("VERIFY buyaway %s: %s's offers %s; taken %s" % [label, bot.label(who), offers.map(func(o: Dictionary) -> String: return "%s [%s %s g]" % [o.get("title"), o.get("accept"), o.get("cost")]), buy.get("title", "NONE")])
	if buy.is_empty():
		return {}
	var said := ""
	if how == "window":
		var shown: bool = bot.buttons().any(func(bt: Dictionary) -> bool: return str(buy.get("title")) in str(bt.get("text", "")))
		var pressed := false
		if shown:
			pressed = bot.press(str(buy.get("title")))
		if not pressed:
			World.command(me, "offer", {"id": str(buy.get("id")), "gold": 0})
		said = "the window's row %s, %s" % ["shown" if shown else "NOT shown", "pressed" if pressed else "the offer command sent"]
	else:
		said = str(buy.get("title"))
		World.command(me, "say", {"text": said, "phrase": 0, "to": str(who.get_path())})
		await bot.seconds(4.0)
		World.command(me, "say", {"text": "yes", "phrase": 0, "to": str(who.get_path())})
		said = "\"%s\", then \"yes\"" % said
	await bot.seconds(5.0)
	await _lk_snap(bot, "buyaway_" + label, "after the buy (%s)" % said)
	var d := _vb_seen(bot, t0, base, "VERIFY buyaway %s (joined) at %s, %d from the counter, %d from %s; %s" % [label, bot.cell(),
		World.distance(_ba_counter_at, bot.cell()), World.distance(who.tile, bot.cell()), bot.label(who), said])
	var got: Array = []
	for i in Array(bot.me().slots).size():
		if str(bot.me().slots[i]) != str(pack0[i]) and not str(bot.me().slots[i]).is_empty():
			got.append(str(bot.me().slots[i]))
	bot.log_line("VERIFY buyaway %s: gold %d -> %d; new in my pack %s; server \"must stand\" lines so far %d" % [label, gold0, int(bot.main.gold), got, bot.server_lines("must stand").size()])
	d["paid"] = int(bot.main.gold) < gold0
	d["got"] = got
	return d


## A cell off the counter (6 preferred, 3..8) within 9 of [param who], free and walkable; (-1, -1) if none.
func _ba_away(counter: Vector2i, who: Vector2i) -> Vector2i:
	for want: int in [6, 5, 7, 4, 8, 3]:
		for dx in range(-want, want + 1):
			for dy in range(-want, want + 1):
				var c := counter + Vector2i(dx, dy)
				if World.distance(c, counter) == want and World.distance(c, who) <= 9 and World.is_walkable(c) and World.get_entity_at(c) == null:
					return c
	return Vector2i(-1, -1)


## A good the counter buys sold there (the store window's Sell), so a good is on the shelf for the merchant's shop line.
func _ba_seed(bot: Node, counter: GridEntity) -> void:
	var bp: BarterPanel = bot.main.barter_panel
	await _close_panels(bot)
	# The counter's buys name only what is in my pack (Economy.buys of my slots): made goods given first.
	var given: Array = []
	for id: Variant in Production.items_catalog():
		var def: Dictionary = Production.items_catalog()[id]
		if given.size() < 8 and def.get("made") is Dictionary and not (def["made"] as Dictionary).is_empty():
			given.append("%s: %s" % [id, await bot.admin("give Tourbot %s" % id)])
	bot.log_line("VERIFY buyaway seed given: %s" % [given])
	await bot.seconds(1.5)
	await bot.walk_to(counter.tile, 1, 30.0)
	await bot.click(counter.tile)
	await bot.until(func() -> bool: return bp.is_open() and not bp.data.is_empty(), 6.0)
	await bot.seconds(1.0)
	var buys: Variant = bp.data.get("buys", {})
	var goods: Variant = bp.data.get("goods", [])
	var catalog := Production.items_catalog()
	var pick := ""
	if buys is Dictionary:
		for id: Variant in buys:
			if pick.is_empty() and catalog.has(str(id)):
				pick = str(id)
		if pick.is_empty() and not (buys as Dictionary).is_empty():
			pick = str((buys as Dictionary).keys()[0])
	bot.log_line("VERIFY buyaway seed: the counter window open %s; it buys %s; its goods %s; giving %s; the pick %s" % [bp.is_open(),
		(buys as Dictionary).keys() if buys is Dictionary else buys, (goods as Array).map(func(g: Variant) -> String: return str((g as Dictionary).get("id", g)) if g is Dictionary else str(g)) if goods is Array else goods,
		bp.giving, pick if not pick.is_empty() else "NONE"])
	if pick.is_empty():
		await _close_panels(bot)
		return
	if _slot_of(bot, pick) < 0:
		bot.log_line("VERIFY buyaway seed give: %s" % await bot.admin("give Tourbot %s" % pick))
	await bot.seconds(1.5)
	if bp.giving:
		bp.set_giving(false)
	var slot := -1
	for i in Array(bot.me().slots).size():
		if str(bot.me().slots[i]) == pick and i in Array(Items.PACK_SLOTS):
			slot = i
	var gold0 := int(bot.main.gold)
	var entry: Dictionary = bp.pack_entry_at(slot) if slot >= 0 else {}
	var took: bool = bp._select_mine(true, slot) if slot >= 0 else false
	await bot.frames(3)
	var label := bp.button_shown()
	bot.log_line("VERIFY buyaway seed: %s in slot %d, its pack entry %s, pays_for %s; the click taken %s; button \"%s\" dim %s, why \"%s\", hover \"%s\"" % [pick, slot, entry,
		bp.pays_for(int(entry.get("uid", 0))) if not entry.is_empty() else "-", took, label, bp._button.disabled, bp.why_shown(), bp.hover_shown()])
	if not bp._button.disabled and label.begins_with("Sell"):
		bp._button.pressed.emit()
		await bot.seconds(2.0)
	bot.log_line("VERIFY buyaway seed: gold %d -> %d; slots %s; the counter's goods now %s" % [gold0, int(bot.main.gold), bot.me().slots,
		(bp.data.get("goods", []) as Array).map(func(g: Variant) -> String: return str((g as Dictionary).get("id", g)) if g is Dictionary else str(g)) if bp.data.get("goods", []) is Array else "-"])
	await _close_panels(bot)


func _buyaway(bot: Node) -> void:
	var tag := "VERIFY buyaway"
	await bot.admin("hour 10")
	bot.log_line("%s gold: %s" % [tag, await bot.admin("gold Tourbot 60 tour")])
	if not Net.message_received.is_connected(_ba_msg):
		Net.message_received.connect(_ba_msg)
	await bot.walk_to(FM_COUNTER, 2, 120.0)
	await bot.settled()
	var counter := _ba_counter(bot, FM_COUNTER)
	_ba_counter_at = counter.tile if counter != null else Vector2i(-1, -1)
	if not bot.expect(counter != null, tag + ": the town's counter seen"):
		return
	# A town worker with a "buy" (a shop offer): each resident in sight, nearest the counter first, asked from within hearing.
	var people: Array = bot.seen().filter(func(e: GridEntity) -> bool: return e is Resident and not str(e.get("worker_id")).begins_with("vendor:") and World.distance(e.tile, counter.tile) <= 30)
	people.sort_custom(func(x: GridEntity, y: GridEntity) -> bool: return World.distance(x.tile, counter.tile) < World.distance(y.tile, counter.tile))
	# Snagfin the merchant (any good at the counter) first.
	await bot.until(func() -> bool: return _find_person(bot, "Snagfin") != null, 15.0)
	var snag := _find_person(bot, "Snagfin")
	if snag != null:
		people.erase(snag)
		people.push_front(snag)
	var seller: GridEntity = null
	var asked: Array = []
	for round: int in 2:
		if seller != null:
			break
		if round == 1:
			if snag == null:
				break
			await _ba_seed(bot, counter)
			people = [snag]
		for e: GridEntity in people.slice(0, 12):
			if not is_instance_valid(e):
				continue
			if World.distance(e.tile, bot.cell()) > 6:
				await bot.walk_to(e.tile, 3, 20.0)
			var offers := await _ba_ask(bot, e)
			asked.append("round %d %s at %s: %s" % [round + 1, bot.label(e), e.tile, offers.map(func(o: Dictionary) -> String: return "%s [%s]" % [o.get("title"), o.get("accept")])])
			if not _ba_first(offers, "buy").is_empty():
				seller = e
				break
	bot.log_line("%s asked (joined): %s" % [tag, asked])
	bot.log_line("%s the counter %s at %s; the seller %s" % [tag, counter.name, counter.tile, ("%s at %s" % [bot.label(seller), seller.tile]) if seller != null else "NONE with a buy offer"])
	if not bot.expect(seller != null, tag + ": a town worker with a \"buy\" offer (a shop line) (one client)"):
		return
	var away := _ba_away(counter.tile, seller.tile)
	bot.log_line("%s the spot away: %s" % [tag, away])
	for how: String in ["window", "typed"]:
		await _close_panels(bot)
		await bot.walk_to(away, 0, 30.0)
		await bot.settled()
		await _ba_try(bot, seller, "buy", how, "away_" + how)
	# Rolf's own (a vendor_wares, not the counter's path), from a spot 6 off the counter within his hearing.
	var rolf := _find_person(bot, "Rolf")
	if rolf != null:
		var away_r := _ba_away(counter.tile, rolf.tile)
		await _close_panels(bot)
		await bot.walk_to(away_r, 0, 30.0)
		await bot.settled()
		await _ba_try(bot, rolf, "vendor_wares", "window", "rolf_away")
	# At the counter.
	await _close_panels(bot)
	await bot.walk_to(counter.tile, 1, 30.0)
	await bot.settled()
	var d3 := await _ba_try(bot, seller, "buy", "window", "at_counter")
	bot.expect(not d3.is_empty() and (bool(d3["paid"]) or not (d3["got"] as Array).is_empty()), "%s: at the counter the same buy goes through (paid or got) (one client)" % tag)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


# --- fill623 (environment 11-13: 623 amended (6), the through-fill near the camera's aim), joined, wilds by H1 --------------------

## H1's cells' bounding rect from the wilds' level (Level.inside_cells, the building whose code is H1), or null.
func _fl_h1() -> Variant:
	var level: Dictionary = Level.load_level("wilds") if Level.exists("wilds") else {}
	var blds: Array = level.get("buildings", [])
	var cells_in: Dictionary = level.get("building_cells", Level.inside_cells(blds))
	var rect: Variant = null
	for c: Vector2i in cells_in:
		if str((blds[cells_in[c]] as Dictionary).get("code", "")) == "H1":
			rect = Rect2i(c, Vector2i.ONE) if rect == null else (rect as Rect2i).expand(c)
	if rect is Rect2i:
		rect = Rect2i((rect as Rect2i).position, (rect as Rect2i).size + Vector2i.ONE)
	return rect


## My body's wetness and drips as my client draws them.
func _dr_read(bot: Node, view: Node, label: String) -> Dictionary:
	var pup := _fl_puppet(view, bot.me())
	var out := {"label": label, "cell": bot.cell(), "puppet": pup != null}
	if pup == null:
		bot.log_line("VERIFY drips %s (joined): my body NOT found among the puppets" % label)
		return out
	for k: String in ["wet", "wet_all", "wet_line", "wet_on", "wet_meshes"]:
		out[k] = pup.get_meta(k) if pup.has_meta(k) else "-"
	var drips := pup.get_node_or_null("WetDrips")
	out["drips"] = drips != null
	if drips != null:
		out["emitting"] = bool(drips.get("emitting"))
		out["amount"] = drips.get("amount")
		out["height"] = snappedf(float((drips as Node3D).position.y), 0.01)
		out["class"] = drips.get_class()
	var cam: Variant = view.get("_camera")
	out["camera_m"] = snappedf((cam as Node3D).global_position.distance_to(pup.global_position), 0.1) if cam is Node3D else -1.0
	out["zoom"] = view.get("zoom")
	out["low"] = Net.get("camera_low")
	bot.log_line("VERIFY drips %s (joined): %s" % [label, out])
	return out


## Whether [param c] is drawn wet (Client3D's _wet or _fords): a ford is floor to the sim, so World.is_water misses it.
func _dr_drawn_wet(view: Node, c: Vector2i) -> bool:
	for key: String in ["_fords", "_wet"]:
		var cells: Variant = view.get(key)
		if cells is Dictionary and (cells as Dictionary).has(c):
			return true
	return false


## A dry cell 2-4 from [param at]: walkable, free, not water, not drawn wet; (-1, -1) if none.
func _dr_dry_near(view: Node, at: Vector2i) -> Vector2i:
	for rr in range(2, 5):
		for dx in range(-rr, rr + 1):
			for dy in range(-rr, rr + 1):
				var c := at + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == rr and World.is_walkable(c) and not World.is_water(c) and not _dr_drawn_wet(view, c) and World.get_entity_at(c) == null:
					return c
	return Vector2i(-1, -1)


## The nearest walkable, free water cell drawn (Client3D's _fords first, then _wet) within 60 of me, 4+ from the hills' bridge
## (88,110: its rail hid the take-4 still) and with a dry cell 2-4 off; or (-1, -1).
func _dr_wade_cell(bot: Node, view: Node) -> Vector2i:
	var best := 61
	var out := Vector2i(-1, -1)
	for key: String in ["_fords", "_wet"]:
		var cells: Variant = view.get(key)
		if not cells is Dictionary:
			continue
		for c: Vector2i in (cells as Dictionary).keys():
			var d := World.distance(c, bot.cell())
			if d < best and World.is_walkable(c) and World.get_entity_at(c) == null and not (bot.zone() == "hills" and World.distance(c, Vector2i(88, 110)) < 10) and _dr_dry_near(view, c).x >= 0:
				best = d
				out = c
		if out.x >= 0:
			return out
	return out


## The weather reply's line for the zone I'm in (the reply lists every zone, the wilds first).
func _dr_weather(bot: Node, reply: String) -> String:
	for line: String in reply.split("\n"):
		if line.begins_with(bot.zone() + " "):
			return line
	return reply.left(120)


## 660 amended (11): each zone crossing, its time logged (the runner's SCRIPT ERROR lines carry none; godot.log's order places them).
func _shade_cross(bot: Node) -> void:
	var tag := "VERIFY shade"
	await bot.admin("hour 12")
	await bot.settled()
	for hop: Array in [["forest", 40, 40], ["wilds", 208, 205], ["barrow", 40, 10], ["barrow_deep", 49, 6], ["barrow", 40, 10], ["barrow_deep", 49, 6]]:
		var zone: String = hop[0]
		bot.log_line("%s crossing to %s: %s" % [tag, zone, await bot.admin("move Tourbot %d %d %s" % [hop[1], hop[2], zone])])
		await bot.until(func() -> bool: return bot.zone() == zone and bot.me() != null, 30.0)
		await bot.settled()
		await bot.seconds(6.0)  # The ground built over frames, the shade's passes after.
		var view: Node = bot.main.get("_client3d")
		bot.log_line("%s (joined): in %s at %s, the ground filling %s" % [tag, bot.zone(), bot.cell(), view.get("ground_filling") if view != null else "headless"])
	bot.expect(bot.zone() == "barrow_deep", tag + ": six crossings made, wilds -> forest -> wilds -> barrow -> barrow_deep twice (one client)")
	bot.log_line(tag + " verdict (joined, one client): server script errors %d; the client's _shade_floor line is the runner's to count" % bot.server_lines("SCRIPT ERROR").size())


## 252 amended (1): the hidden tufts under a pile's cell, as Client3D keeps them: {"pile": drawn on it, "hidden": instances hidden}.
func _tf_read(view: Node, cell: Vector2i) -> Dictionary:
	var piles: Variant = view.get("_pile_cells")
	var hidden: Variant = view.get("_tufts_hidden")
	var out := {"pile": piles is Dictionary and (piles as Dictionary).has(cell), "hidden": ((hidden as Dictionary).get(cell, []) as Array).size() if hidden is Dictionary else -1,
		"near_hidden": 0}
	if hidden is Dictionary:
		for c: Vector2i in (hidden as Dictionary).keys():
			if c != cell and World.distance(c, cell) <= 1:
				out["near_hidden"] = int(out["near_hidden"]) + ((hidden as Dictionary)[c] as Array).size()
	return out


func _tufts(bot: Node) -> void:
	var tag := "VERIFY tufts"
	var at := Vector2i(222, 208)
	await bot.admin("hour 12")
	bot.log_line("%s weather: %s" % [tag, (await bot.admin("weather clear 30")).left(120)])
	await bot.settled()
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line(tag + ": headless, no 3D view (not a row)")
		return
	if view.get("_tufts_hidden") == null:
		bot.log_line(tag + ": this build has no _tufts_hidden (252 amended (1) not in): the stills only")
	await bot.walk_to(at, 0, 60.0)
	bot.log_line("%s at %s (want %s)" % [tag, bot.cell(), at])
	Net.set_camera_low(true, false)
	await bot.seconds(0.5)
	_look_zoom(bot, view)
	await bot.seconds(2.0)
	var here: Vector2i = bot.cell()
	var r1 := _tf_read(view, here)
	bot.log_line("%s 1 (joined): before a drop %s; camera %s m" % [tag, r1, _dh_cam_m(bot)])
	await bot.still("tufts_1_bare")
	# 2. A sword and a dagger dropped here.
	for line: String in ["give Tourbot sword", "give Tourbot dagger"]:
		bot.log_line("%s console: %s" % [tag, await bot.admin(line)])
	await bot.seconds(1.5)
	for item: String in ["sword", "dagger"]:
		var sl := _slot_exact(bot, item)
		if sl >= 0 and sl != Items.RIGHT_HAND:
			bot.main.pack_panel.drop(bot.me(), sl, bot.me(), Items.RIGHT_HAND)
			await bot.seconds(1.0)
		World.command(bot.me(), "drop", {})
		await bot.seconds(1.5)
	await bot.seconds(2.0)
	var r2 := _tf_read(view, here)
	bot.log_line("%s 2 (joined): the pile down at %s: %s" % [tag, here, r2])
	await bot.still("tufts_2_pile")
	bot.expect(bool(r2["pile"]), "%s 2: the pile drawn on my cell (one client)" % tag)
	bot.expect(int(r2["hidden"]) > 0 or int(r1["hidden"]) < 0, "%s 2: tufts and flowers make way under the pile (%s hidden) (one client)" % [tag, r2["hidden"]])
	bot.expect(int(r2["near_hidden"]) == 0, "%s 2: the cells beside it keep theirs (%s hidden beside) (one client)" % [tag, r2["near_hidden"]])
	# 3. Both picked up.
	for i in 3:
		World.command(bot.me(), "pick_up", {"near": true})
		await bot.seconds(1.5)
	await bot.seconds(1.5)
	var r3 := _tf_read(view, here)
	bot.log_line("%s 3 (joined): picked up: %s; I hold sword %s dagger %s" % [tag, r3, _slot_exact(bot, "sword"), _slot_exact(bot, "dagger")])
	await bot.still("tufts_3_back")
	bot.expect(not bool(r3["pile"]) and int(r3["hidden"]) <= 0, "%s 3: picked up, the tufts and flowers stand again (%s) (one client)" % [tag, r3])
	# 4. One dropped, away past the chunk's reach and back.
	var sl4 := _slot_exact(bot, "sword")
	if sl4 >= 0 and sl4 != Items.RIGHT_HAND:
		bot.main.pack_panel.drop(bot.me(), sl4, bot.me(), Items.RIGHT_HAND)
		await bot.seconds(1.0)
	World.command(bot.me(), "drop", {})
	await bot.seconds(2.0)
	bot.log_line("%s 4 (joined): the sword down: %s" % [tag, _tf_read(view, here)])
	var away: Vector2i = here + Vector2i(-45, 0)
	bot.log_line("%s 4: away, by console: %s" % [tag, await bot.admin("move Tourbot %d %d wilds" % [away.x, away.y])])
	await bot.seconds(6.0)
	bot.log_line("%s 4: away at %s, %d off; the pile's cell kept %s" % [tag, bot.cell(), World.distance(bot.cell(), here), _tf_read(view, here)])
	bot.log_line("%s 4: back, by console: %s" % [tag, await bot.admin("move Tourbot %d %d wilds" % [here.x, here.y + 1])])
	await bot.seconds(6.0)
	Net.set_camera_low(true, false)
	await bot.seconds(0.5)
	_look_zoom(bot, view)
	await bot.seconds(2.0)
	var r4 := _tf_read(view, here)
	bot.log_line("%s 4 (joined): back at %s, the pile's cell %s; camera %s m" % [tag, bot.cell(), r4, _dh_cam_m(bot)])
	await bot.still("tufts_4_rebuilt")
	bot.expect(bool(r4["pile"]) and int(r4["hidden"]) > 0, "%s 4: after the chunk was drawn again, the pile's cell still bare of tufts (%s) (one client)" % [tag, r4])
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


## The animations [param e]'s puppet plays on my client: each AnimationPlayer's current one under it.
func _hw_playing(view: Node, e: GridEntity) -> Array:
	var pup := _fl_puppet(view, e) if view != null and is_instance_valid(e) else null
	if pup == null:
		return ["no puppet"]
	var out: Array = []
	for ap: Node in pup.find_children("*", "AnimationPlayer", true, false):
		out.append("%s: %s" % [ap.name, (ap as AnimationPlayer).current_animation])
	for at: Node in pup.find_children("*", "AnimationTree", true, false):
		out.append("%s (tree) active %s" % [at.name, at.get("active")])
	return out


## A resident at work on one of [param spots] (within 1) whose stance read gives [param word]; null if none. [param pick] filters by trade/person.
func _hw_find(spots: Array, word: String, pick: Callable) -> GridEntity:
	for e: GridEntity in World.get_entities():
		if not e is Resident or not pick.call(e):
			continue
		var read := _st_read(e)
		if spots.any(func(c: Vector2i) -> bool: return World.distance(e.tile, c) <= 1) and (word.is_empty() or str(read["work"]) == word):
			return e
	return null


func _huntwork(bot: Node) -> void:
	var tag := "VERIFY huntwork"
	await bot.admin("hour 10")
	bot.log_line("%s weather: %s" % [tag, (await bot.admin("weather clear 30")).left(120)])
	await bot.settled()
	var view: Node = bot.main.get("_client3d")
	var spots: Array = [Vector2i(183, 195), Vector2i(181, 195)]
	var is_hunter := func(e: GridEntity) -> bool: return str(e.get("trade")) == "hunter"
	await bot.walk_to(Vector2i(182, 198), 1, 60.0)
	bot.log_line("%s standing at %s (south of the hunter's spots %s, the woodpile (182,194))" % [tag, bot.cell(), spots])
	var hunter: GridEntity = null
	var t0: int = bot.now_msec()
	for i in 72:
		hunter = _hw_find(spots, "dress", is_hunter)
		if hunter != null:
			break
		if i % 6 == 0:
			var any: Array = World.get_entities().filter(func(e: GridEntity) -> bool: return e is Resident and is_hunter.call(e)).map(func(e: GridEntity) -> String: return str(_st_read(e)))
			bot.log_line("%s %.0f s: the hunter(s) %s" % [tag, (bot.now_msec() - t0) / 1000.0, any])
		await bot.seconds(5.0)
	Net.set_camera_low(true, false)
	await bot.seconds(0.5)
	_look_zoom(bot, view) if view != null else null
	await bot.seconds(2.0)
	if hunter == null:
		bot.log_line(tag + ": no hunter at \"dress\" on his spots in 6 min (NOT TESTED)")
	else:
		bot.log_line("%s (joined): the hunter %s; playing %s; camera %s m" % [tag, _st_read(hunter), _hw_playing(view, hunter), _dh_cam_m(bot)])
		await bot.still("huntwork_1_hunter_dress")
		await bot.seconds(2.0)
		bot.log_line("%s (joined) 2 s on: playing %s" % [tag, _hw_playing(view, hunter)])
		await bot.still("huntwork_2_hunter_dress")
		bot.expect(str(_st_read(hunter)["work"]) == "dress", "%s: the hunter on his spot plays his \"dress\" work (%s) (one client)" % [tag, _st_read(hunter)["clip"]])
	# Rolf behind his counter.
	var is_rolf := func(e: GridEntity) -> bool: return str(e.get("person")) == "Rolf"
	await bot.walk_to(Vector2i(203, 199), 1, 60.0)
	var rolf: GridEntity = null
	for i in 24:
		rolf = _hw_find([Vector2i(203, 196)], "", is_rolf)
		if rolf != null:
			break
		await bot.seconds(5.0)
	_look_zoom(bot, view) if view != null else null
	await bot.seconds(1.5)
	if rolf == null:
		bot.log_line(tag + ": Rolf not within 1 of (203,196) in 2 min (NOT TESTED)")
	else:
		bot.log_line("%s (joined): Rolf %s; playing %s; camera %s m" % [tag, _st_read(rolf), _hw_playing(view, rolf), _dh_cam_m(bot)])
		await bot.still("huntwork_3_rolf_counter")
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


## The --test-foe robbers I see, by name (Foe, Foe2), living.
func _rb_foes(bot: Node) -> Array:
	var out: Array = bot.seen().filter(func(e: GridEntity) -> bool: return is_instance_valid(e) and e is Monster and String(e.name).begins_with("Foe") and int(e.hp) > 0)
	out.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return String(a.name) < String(b.name))
	return out


func _rb_temper(e: GridEntity) -> String:
	var t: Variant = e.get("temper")
	for k: String in Monster.TEMPER_NAMES:
		if Monster.TEMPER_NAMES[k] == t:
			return k
	return str(t)


func _rob899(bot: Node) -> void:
	var tag := "VERIFY rob899"
	await bot.settled()
	await bot.admin("hp Tourbot 20")
	var pet: GridEntity = null
	await bot.until(func() -> bool: return _cr_pet(bot) != null, 30.0)
	pet = _cr_pet(bot)  # A lambda's pet = sets its own copy (look_rob899b): read again here.
	if not bot.expect(pet != null, tag + ": my companion seen (the tour's own setup)"):
		return
	bot.log_line("%s (joined) in %s at %s: she %s at %s; the robbers %s; camera %s m" % [tag, bot.zone(), bot.cell(), pet.name, pet.tile,
		_rb_foes(bot).map(func(e: Variant) -> String: return "%s at %s hp %s" % [(e as GridEntity).name, (e as GridEntity).tile, (e as GridEntity).hp]), _dh_cam_m(bot)])
	# Her first cut on a robber still living (its hp down; I never strike), up to 60 s, my hp kept: --test-foe lays three, 8 apart.
	var hp_seen: Dictionary = {}
	var foe: GridEntity = null
	var hp0 := 0
	var t0: int = bot.now_msec()
	var cut := false
	while bot.now_msec() - t0 < 60000:
		for e: GridEntity in _rb_foes(bot):
			var k := String(e.name)
			if not hp_seen.has(k):
				hp_seen[k] = int(e.hp)
			elif int(e.hp) < int(hp_seen[k]):
				foe = e
				hp0 = int(hp_seen[k])
				cut = true
				break
		if cut:
			break
		if (bot.now_msec() - t0) % 2000 < 300:
			await bot.admin("hp Tourbot 20")
		await bot.seconds(0.25)
	if not is_instance_valid(foe):
		bot.log_line(tag + ": the robber gone before a read (NOT TESTED)")
		return
	if not cut:
		bot.log_line("%s: no cut on a living robber in 60 s; robbers seen %s (NOT TESTED)" % [tag, hp_seen])
		return
	bot.log_line("%s her first cut seen at %.1f s: %s hp %s (was %d) at %s, she at %s" % [tag, (bot.now_msec() - t0) / 1000.0, foe.name, foe.hp, hp0, foe.tile, pet.tile])
	if not cut:
		bot.log_line(tag + ": she never cut it in 40 s (NOT TESTED)")
		return
	await bot.still("rob899_1_cut")
	# 10 s after: its facing to her, its place in her front, and how far it goes round her.
	var faced_at := -1.0
	var reads := 0
	var front := 0
	var facing_her := 0
	var turned := 0.0
	var last_ang := INF
	var t1: int = bot.now_msec()
	var trail: Array = []
	while bot.now_msec() - t1 < 10000 and is_instance_valid(foe) and int(foe.hp) > 0 and is_instance_valid(pet):
		var to_her := Vector2(pet.tile - foe.tile)
		var from_her := -to_her
		var faces := to_her.length() > 0.0 and Vector2(foe.facing).dot(to_her) > 0.0
		var in_front := from_her.length() > 0.0 and Vector2(pet.facing).dot(from_her) >= 0.0
		reads += 1
		front += 1 if in_front else 0
		facing_her += 1 if faces else 0
		if faces and faced_at < 0.0:
			faced_at = (bot.now_msec() - t1) / 1000.0
		var ang := from_her.angle() if from_her.length() > 0.0 else last_ang
		if last_ang != INF and ang != INF:
			turned += absf(wrapf(ang - last_ang, -PI, PI))
		last_ang = ang
		if reads % 4 == 1:
			trail.append("%.1fs it %s f%s, she %s f%s" % [(bot.now_msec() - t1) / 1000.0, foe.tile, foe.facing, pet.tile, pet.facing])
		if (bot.now_msec() - t1) % 2000 < 300:
			await bot.admin("hp Tourbot 20")
		await bot.seconds(0.25)
	bot.log_line("%s (joined) after her cut: faced her at %s s; %d of %d reads facing her, %d in her front; it went %.0f deg round her; trail %s" % [tag, faced_at, facing_her, reads, front, rad_to_deg(turned), trail])
	await bot.still("rob899_2_after")
	if reads < 4:
		bot.log_line("%s: only %d reads after the cut before it fell (NOT TESTED)" % [tag, reads])
		return
	bot.expect(faced_at >= 0.0 and faced_at <= 1.5, "%s: the robber she cut turns to face her within 1.5 s (%s s) (one client)" % [tag, faced_at])
	bot.expect(reads > 0 and front * 4 >= reads * 3, "%s: it fights her from the front, in her front in 3 of 4 reads or more (%d of %d) (one client)" % [tag, front, reads])
	bot.expect(rad_to_deg(turned) <= 120.0, "%s: it doesn't circle her, under 120 deg round her in 10 s (%.0f) (one client)" % [tag, rad_to_deg(turned)])
	bot.log_line(tag + " verdict (joined, one client): server script errors %d; the server's lines on it %s" % [bot.server_lines("SCRIPT ERROR").size(), bot.server_lines("Foe").slice(-6).map(func(l: String) -> String: return l.left(140))])


func _rob806(bot: Node) -> void:
	var tag := "VERIFY rob806"
	await bot.settled()
	await bot.admin("hp Tourbot 20")
	await bot.until(func() -> bool: return _rb_foes(bot).size() >= 2, 30.0)
	var foes := _rb_foes(bot)
	if not bot.expect(foes.size() >= 2, tag + ": the two robbers seen (the tour's own setup)"):
		return
	bot.log_line("%s (joined) in %s at %s: %s; camera %s m" % [tag, bot.zone(), bot.cell(), foes.map(func(e: GridEntity) -> String: return "%s at %s temper %s" % [e.name, e.tile, _rb_temper(e)]), _dh_cam_m(bot)])
	var cautious := foes.all(func(e: GridEntity) -> bool: return _rb_temper(e) == "cautious")
	# Without "around": Foe 3 east, Foe2 11 east; I stand still and they come. The read starts once both are within 4 of me.
	var t_wait: int = bot.now_msec()
	while bot.now_msec() - t_wait < 30000:
		var near: Array = foes.filter(func(e: Variant) -> bool: return is_instance_valid(e) and World.distance((e as GridEntity).tile, bot.cell()) <= 4)
		if near.size() >= 2:
			break
		if (bot.now_msec() - t_wait) % 2000 < 300:
			await bot.admin("hp Tourbot 20")
		await bot.seconds(0.25)
	var t0: int = bot.now_msec()
	var hp0: int = int(bot.me().hp) if bot.me() != null else 0
	bot.log_line("%s standing at %s after %.1f s: %s" % [tag, bot.cell(), (t0 - t_wait) / 1000.0, foes.map(func(e: Variant) -> String: return "%s %d off" % [(e as GridEntity).name, World.distance((e as GridEntity).tile, bot.cell())] if is_instance_valid(e) else "-")])
	await bot.still("rob806_1_three_off")
	var pressed_at := -1.0
	var who := ""
	var both_home := false
	var trail: Array = []
	var reads := 0
	while bot.now_msec() - t0 < 15000:
		reads += 1
		var ds: Array = foes.map(func(e: Variant) -> int: return World.distance((e as GridEntity).tile, bot.cell()) if is_instance_valid(e) else 99)
		if reads % 4 == 1:
			trail.append("%.1fs %s" % [(bot.now_msec() - t0) / 1000.0, ds])
		var hurt := bot.me() != null and int(bot.me().hp) < hp0
		for k in foes.size():
			if pressed_at < 0.0 and (int(ds[k]) <= 1 or hurt):
				pressed_at = (bot.now_msec() - t0) / 1000.0
				who = String(foes[k].name) if is_instance_valid(foes[k]) else "?"
		if ds.all(func(d: int) -> bool: return d >= 6):
			both_home = true
		if pressed_at >= 0.0 and bot.now_msec() - t0 > int(pressed_at * 1000.0) + 2000:
			break
		if (bot.now_msec() - t0) % 2000 < 300:
			await bot.admin("hp Tourbot 20")
			hp0 = 20
		await bot.seconds(0.25)
	bot.log_line("%s (joined): pressed in at %s s by %s; both walked off 6+ %s; trail %s; held lines %s" % [tag, pressed_at, who, both_home, trail,
		bot.server_lines("holds back").slice(-4).map(func(l: String) -> String: return l.left(140))])
	await bot.still("rob806_2_pressed")
	if not cautious:
		bot.log_line(tag + ": the pair aren't both cautious (%s): 806 amended (21)'s case not set up (NOT TESTED; the rows below are logged only)" % foes.map(func(e: Variant) -> String: return _rb_temper(e) if is_instance_valid(e) else "-"))
	else:
		bot.expect(pressed_at >= 0.0 and pressed_at <= 6.0, "%s: of two cautious robbers 3 off, the first presses in within about 5 s (%s s, %s) (one client)" % [tag, pressed_at, who])
		bot.expect(not (both_home and pressed_at < 0.0), "%s: not both staring and walking home (one client)" % tag)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


## My puppet's held-weapon nodes (names with the item's id, "held", "weapon", "hand" or "tool"): each one's name, global origin, and its
## basis's x/y/z in the world, so the edge's direction can be read beside the stills.
func _ar_held(view: Node, me: GridEntity, item: String) -> Array:
	var pup := _fl_puppet(view, me) if view != null and me != null else null
	if pup == null:
		return ["no puppet"]
	var out: Array = []
	for n: Node in pup.find_children("*", "Node3D", true, false):
		var nm := String(n.name).to_lower()
		if item in nm or "held" in nm or "weapon" in nm or "tool" in nm or nm.begins_with("right"):
			var g := (n as Node3D).global_transform
			var rel := g.origin - pup.global_position
			out.append("%s at %s: x %s y %s z %s" % [n.name, rel.snapped(Vector3.ONE * 0.01), g.basis.x.normalized().snapped(Vector3.ONE * 0.01), g.basis.y.normalized().snapped(Vector3.ONE * 0.01), g.basis.z.normalized().snapped(Vector3.ONE * 0.01)])
	return out.slice(0, 8)


## The "Held" piece's read (animation 11-14): {"found", "edge_y" (+X normalized y), "ahead" (+X levelled . my facing), "head" (	ahead	)}.
func _ar_read(view: Node, me: GridEntity) -> Dictionary:
	var pup := _fl_puppet(view, me) if view != null and me != null else null
	var held: Node3D = null
	if pup != null:
		for n: Node in pup.find_children("Held", "Node3D", true, false):
			held = n as Node3D
			break
	if held == null:
		return {"found": false}
	var x := (held.global_basis * Vector3.RIGHT).normalized()
	var level := Vector3(x.x, 0.0, x.z)
	var way := Vector3(float(me.facing.x), 0.0, float(me.facing.y)).normalized()
	var ahead := level.normalized().dot(way) if level.length() > 0.001 and way.length() > 0.0 else 0.0
	return {"found": true, "edge": x.snapped(Vector3.ONE * 0.01), "edge_y": snappedf(x.y, 0.01), "ahead": snappedf(ahead, 0.01), "head": snappedf(absf(ahead), 0.01), "facing": me.facing}


## My puppet's stance as the client draws it (animation 11-14): {"bow_state": meta "bow_state", "upper": the rig's upper_clip()}.
func _ar_pose(view: Node, me: GridEntity) -> Dictionary:
	var pup := _fl_puppet(view, me) if view != null and me != null else null
	if pup == null:
		return {"bow_state": "?", "upper": "?"}
	var rig: Variant = pup.get_meta("rig", null)
	return {"bow_state": str(pup.get_meta("bow_state", "")), "upper": (rig as AnimRig).upper_clip() if rig is AnimRig else "?"}


var _ar_row := false  # axeready_axe_row: strike from his own row (enemy-ai 11-14, as axeready7 had it).
var _ar_watch := ""  # The struck robber's name, read round each still (the coordinator 11-14).
var _ar_lines0 := 0


## The struck robber as my client has him: his tile as replicated (the server's cell), his drawn grid position, their gap, his clips,
## his alert and down_until, and the server's lines naming him since the blow.
func _ar_foe(bot: Node, view: Node) -> String:
	if _ar_watch == "":
		return "no robber watched"
	var him: GridEntity = null
	for e: GridEntity in bot.seen():
		if is_instance_valid(e) and String(e.name) == _ar_watch:
			him = e
	if him == null:
		return "%s not seen" % _ar_watch
	var pup := _fl_puppet(view, him)
	var drawn: Vector2 = Vector2(pup.global_position.x, pup.global_position.z) if pup != null else Vector2(-1, -1)  # The puppet stands at Vector3(grid.x, h, grid.y).
	var rig: Variant = pup.get_meta("rig", null) if pup != null else null
	var base := "%s at %.2f s" % [(rig as AnimRig).base_clip(), (rig as AnimRig).base_position()] if rig is AnimRig else "?"
	var up := (rig as AnimRig).upper_clip() if rig is AnimRig else "?"
	var lines: Array = _ar_his_lines(bot).slice(_ar_lines0)
	var amb: Variant = him.call("ambushing") if him.has_method("ambushing") else "?"
	return "%s tile %s, drawn (%.2f, %.2f), gap %.2f; clip %s / upper %s; alert %s, winding %s, ambushing %s, down_until %s (tick %d); hp %s; his server lines since the blow %s" % [_ar_watch, him.tile, drawn.x, drawn.y,
		(drawn - Vector2(him.tile)).length(), base, up, him.get("alert"), World.winding(him), amb, him.get("down_until"), World.tick, him.get("hp"), lines.slice(-6)]


## The server's lines naming the watched robber ("Foe " or "Foe:" or "Foe,", never "Foe2"), and push/rob/lifts/tell lines.
func _ar_his_lines(bot: Node) -> Array:
	var n := _ar_watch
	return bot.server_lines(n).filter(func(l: String) -> bool:
		var i := l.find(n)
		while i >= 0:
			var after := l.substr(i + n.length(), 1)
			if after == "" or not after.is_valid_int():
				return true
			i = l.find(n, i + 1)
		return false)


## A still bracketed by my stance and the Held read, with its time after the landed blow; returns [stance before, stance after].
func _ar_still(bot: Node, view: Node, tag: String, item: String, still_name: String, t_land: int) -> Array:
	var before := _ar_pose(view, bot.me())
	before["t"] = snappedf((bot.now_msec() - t_land) / 1000.0, 0.1)
	bot.log_line("%s %s still %s: %.1f s after the blow; stance %s; Held %s; camera %s m, yaw %s" % [tag, item, still_name, before["t"], before, _ar_read(view, bot.me()), _dh_cam_m(bot), view.get("yaw")])
	bot.log_line("%s %s still %s: %.1f s, the robber: %s; me tile %s" % [tag, item, still_name, before["t"], _ar_foe(bot, view), bot.cell()])
	await bot.still(still_name)
	var after := _ar_pose(view, bot.me())
	after["t"] = snappedf((bot.now_msec() - t_land) / 1000.0, 0.1)
	bot.log_line("%s %s still %s taken by %.1f s after the blow; stance %s" % [tag, item, still_name, after["t"], after])
	bot.log_line("%s %s still %s: by %.1f s, the robber: %s; me tile %s" % [tag, item, still_name, after["t"], _ar_foe(bot, view), bot.cell()])
	return [before, after]


## One weapon at the ready: in my right hand, a blow on the robber, back at the ready, stills from two yaws.
func _ar_one(bot: Node, view: Node, item: String, n: int) -> void:
	var tag := "VERIFY axeready"
	if str(World.wielded(bot.me())) != item:
		bot.log_line("%s console: %s" % [tag, await bot.admin("give Tourbot %s" % item)])
		await bot.seconds(1.5)
		var sl := _slot_exact(bot, item)
		if sl >= 0 and sl != Items.RIGHT_HAND:
			bot.main.pack_panel.drop(bot.me(), sl, bot.me(), Items.RIGHT_HAND)
			await bot.seconds(1.0)
	await bot.admin("hp Tourbot 20")
	var foe: GridEntity = null
	for e: GridEntity in bot.seen():
		if is_instance_valid(e) and String(e.name).begins_with("Foe") and int(e.hp) > 0 and (foe == null or World.distance(e.tile, bot.cell()) < World.distance(foe.tile, bot.cell())):
			foe = e
	if foe == null:
		bot.log_line("%s %s: no foe to strike (NOT TESTED)" % [tag, item])
		return
	var foe_name := String(foe.name)
	var foe_at: Vector2i = foe.tile
	var reach := 2 if item == "giant_axe" else 1
	# To a free cell at the weapon's reach on my side of it: a walk to a cell, never a click on him (look_axeready3's stalled walk struck him dead).
	var stand := foe_at
	var best := 999
	for dx in range(-reach, reach + 1):
		for dy in range(-reach, reach + 1):
			var c := foe_at + Vector2i(dx, dy)
			if _ar_row and dy != 0:
				continue
			if maxi(absi(dx), absi(dy)) == reach and World.is_walkable(c) and (World.get_entity_at(c) == null or c == bot.cell()) and World.distance(c, bot.cell()) < best:
				best = World.distance(c, bot.cell())
				stand = c
	if stand != foe_at and bot.cell() != stand:
		await bot.walk_to(stand, 0, 15.0)
	bot.log_line("%s %s: %s at %s; I stand at %s, %d off (reach %d)" % [tag, item, foe_name, foe_at, bot.cell(), World.distance(foe_at, bot.cell()), reach])
	var key := "windup: %s at (" % str(bot.me().name)
	var before: int = bot.server_lines(key).size()
	_ar_watch = foe_name
	_ar_lines0 = _ar_his_lines(bot).size()
	# A blow LANDED: a " strikes " line of mine after the click; a wind-up given up gets another click (look_axeready4: given up at tick 122).
	var landed_n := func() -> int: return bot.server_lines(key).slice(before).filter(func(l: String) -> bool: return " strikes " in l).size()
	var given_key := "%s gives up its wind-up" % str(bot.me().name)
	var given0: int = bot.server_lines(given_key).size()
	for attempt in 3:
		bot.click(foe_at)
		await bot.until(func() -> bool: return int(landed_n.call()) > 0 or bot.server_lines(given_key).size() > given0, 6.0)
		if int(landed_n.call()) > 0:
			break
		bot.log_line("%s %s: try %d, the wind-up given up (%s); again" % [tag, item, attempt + 1, bot.server_lines(given_key).slice(-1)])
		given0 = bot.server_lines(given_key).size()
		await bot.seconds(0.5)
	var landed: bool = int(landed_n.call()) > 0
	var t_land: int = bot.now_msec()
	bot.log_line("%s %s: a blow landed %s: %s" % [tag, item, landed, bot.server_lines(key).slice(before).slice(-2)])
	await bot.seconds(1.2)  # The blow over: back at the ready.
	_look_zoom(bot, view)
	await bot.seconds(0.5)
	var yaw0: Variant = view.get("yaw")
	bot.log_line("%s %s (joined): %s; wielded %s; foe %s %s; a blow seen %s; camera %s m, yaw %s; held %s" % [tag, item, _hands_line(bot), World.wielded(bot.me()), foe_name, ("%d off" % World.distance(foe.tile, bot.cell())) if is_instance_valid(foe) else "fallen",
		bot.server_lines(key).size() > before, _dh_cam_m(bot), yaw0, _ar_held(view, bot.me(), item)])
	var rd := _ar_read(view, bot.me())
	var poses: Array = await _ar_still(bot, view, tag, item, "axeready_%d_%s_a" % [n, item], t_land)
	var clip_ok := func(p: Dictionary) -> bool: return str(p["bow_state"]) == "ready" and (item != "giant_axe" or str(p["upper"]) == "Axe_Ready")
	var at_ready: bool = clip_ok.call(poses[0]) and clip_ok.call(poses[1])
	bot.expect(at_ready, "%s: %s after a landed blow, she is at the ready by the clip (bow_state ready%s), just before and just after the first still (%s / %s) (one client)" % [tag, item, ", upper clip Axe_Ready" if item == "giant_axe" else "", poses[0], poses[1]])
	if not bool(rd.get("found", false)):
		bot.log_line("%s %s: no Held node on my puppet (NOT TESTED)" % [tag, item])
	elif not at_ready:
		bot.log_line("%s %s: the edge rows not judged, not at the ready (the edge's direction reads alike for the ready and the rest: Held %s)" % [tag, item, rd])
	elif item.ends_with("axe"):
		bot.expect(float(rd["edge_y"]) < -0.2, "%s: %s at the ready, the edge points down, never up toward her face (y %s; reads alike at the rest, judged only at the ready) (one client)" % [tag, item, rd["edge_y"]])
		bot.expect(float(rd["ahead"]) >= 0.5, "%s: %s at the ready, the edge out ahead the way she faces (%s) (one client)" % [tag, item, rd["ahead"]])
	else:
		bot.expect(float(rd["head"]) >= 0.7, "%s: %s at the ready, the head leads fore and aft toward the foe, not across her (abs dot %s) (one client)" % [tag, item, rd["head"]])
	# The side-on straight after (inside about 5 s: axeready5's side still spanned REST_SECONDS 8 and caught the rest), then behind again.
	var brackets: Array = poses.duplicate()
	if yaw0 != null:
		view.set("yaw", float(yaw0) + 90.0)  # Client3D.yaw is in degrees (look_axeready2: +PI/2 turned it 1.6 deg)
		await bot.seconds(0.3)
		brackets.append_array(await _ar_still(bot, view, tag, item, "axeready_%d_%s_side" % [n, item], t_land))
		view.set("yaw", yaw0)
		await bot.seconds(0.3)
	brackets.append_array(await _ar_still(bot, view, tag, item, "axeready_%d_%s_a3" % [n, item], t_land))
	var early: Array = brackets.filter(func(b: Dictionary) -> bool: return float(b["t"]) < 8.0)
	var off: Array = early.filter(func(b: Dictionary) -> bool: return not clip_ok.call(b))
	for b: Dictionary in brackets.filter(func(b: Dictionary) -> bool: return float(b["t"]) >= 8.0):
		bot.log_line("%s %s at %.1f s after the blow (past REST_SECONDS 8): stance %s (a rest here is by design)" % [tag, item, float(b["t"]), b])
	bot.expect(not early.is_empty() and off.is_empty(), "%s: %s, the ready's clip at every still under 8 s after the blow (%d reads; off the ready: %s) (one client)" % [tag, item, early.size(), off])
	bot.expect(str(World.wielded(bot.me())) == item and landed, "%s: %s in hand, a blow landed, the ready shown after (one client)" % [tag, item])


func _axeready(bot: Node, axe_only := false) -> void:
	var tag := "VERIFY axeready"
	await bot.admin("hour 12")
	await bot.settled()
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line(tag + ": headless (not a row)")
		return
	Net.set_camera_low(true, false)
	await bot.seconds(0.5)
	_look_zoom(bot, view)
	await bot.until(func() -> bool: return bot.seen().any(func(e: GridEntity) -> bool: return is_instance_valid(e) and String(e.name).begins_with("Foe")), 15.0)
	bot.log_line("%s set up: in %s at %s; %s; the server %s" % [tag, bot.zone(), bot.cell(), _hands_line(bot), bot.server_lines("[test] foe ").slice(-2)])
	await _ar_one(bot, view, "giant_axe", 1)
	if not axe_only:
		await _ar_one(bot, view, "tomb_sledge", 2)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


## A whole-slot move within my own slots (the pack panel's drag), waited on.
func _ab_move(bot: Node, from_slot: int, to_slot: int) -> bool:
	var me: GridEntity = bot.me()
	var what := str(me.slots[from_slot])
	World.command(me, "transfer", {"from": str(me.get_path()), "from_slot": from_slot, "to": str(me.get_path()), "to_slot": to_slot})
	return await bot.until(func() -> bool: return str(bot.me().slots[to_slot]) == what and to_slot < bot.me().slots.size(), 4.0)


## My first empty pack square, else -1.
func _ab_free(bot: Node) -> int:
	for i: int in World.pack_slots(bot.me()):
		if i < bot.me().slots.size() and str(bot.me().slots[i]).is_empty():
			return i
	return -1


## The hand square's read: item, count, note.
func _ab_hand(bot: Node, slot: int) -> Dictionary:
	var me: GridEntity = bot.me()
	if me == null:
		return {"item": "", "count": -1, "note": "no body"}
	var counts: Variant = me.get("slot_counts")
	var notes: Variant = me.get("slot_notes")
	# GridEntity.slot_counts is a PackedInt32Array and slot_notes a PackedStringArray (look_arrows619 read -1/"?" taking them for Arrays).
	var nc: int = (counts as PackedInt32Array).size() if counts is PackedInt32Array else -1
	var nn: int = (notes as PackedStringArray).size() if notes is PackedStringArray else -1
	return {"item": str(me.slots[slot]) if slot < me.slots.size() else "", "count": int((counts as PackedInt32Array)[slot]) if slot < nc else -1,
		"note": str((notes as PackedStringArray)[slot]) if slot < nn else "?"}


## One bundle of [param item] laid on the ground at my cell by a player's moves: the bow put by, the bundle in the right hand, dropped.
func _ab_lay(bot: Node, tag: String, item: String) -> Vector2i:
	bot.log_line("%s console: %s" % [tag, await bot.admin("give Tourbot %s" % item)])
	await bot.seconds(1.5)
	var at := _slot_exact(bot, item)
	var bow_by := -1
	if str(bot.me().slots[Items.RIGHT_HAND]) == "bow":
		bow_by = _ab_free(bot)
		await _ab_move(bot, Items.RIGHT_HAND, bow_by)
	at = _slot_exact(bot, item)
	if at >= 0 and at != Items.RIGHT_HAND:
		await _ab_move(bot, at, Items.RIGHT_HAND)
	World.command(bot.me(), "drop", {})
	await bot.until(func() -> bool: return str(bot.me().slots[Items.RIGHT_HAND]).is_empty(), 4.0)
	var cell: Vector2i = bot.cell()
	if bow_by >= 0:
		await _ab_move(bot, bow_by, Items.RIGHT_HAND)
	bot.log_line("%s laid %s at %s: hands %s" % [tag, item, cell, _hands_line(bot)])
	return cell


func _arrows619(bot: Node) -> void:
	var tag := "VERIFY arrows619"
	await bot.admin("hour 12")
	await bot.settled()
	var view: Node = bot.main.get("_client3d")
	bot.log_line("%s console: %s" % [tag, await bot.admin("give Tourbot bow")])
	await bot.seconds(1.5)
	if str(bot.me().slots[Items.RIGHT_HAND]) != "bow" and _slot_exact(bot, "bow") >= 0:
		await _ab_move(bot, _slot_exact(bot, "bow"), Items.RIGHT_HAND)
	var start: Vector2i = bot.cell()
	# The two bundles to pick up later, laid 2 and 4 cells south.
	await bot.walk_to(start + Vector2i(0, 2), 0, 20.0)
	var plain_at := await _ab_lay(bot, tag, "arrows")
	await bot.walk_to(start + Vector2i(0, 8), 0, 30.0)  # 6 from the plain one: at 2 apart, step 3's pick took both (look_arrows619).
	var flame_at := await _ab_lay(bot, tag, "flame_arrows")
	await bot.walk_to(start, 0, 20.0)
	# Arm the bow: three bundles, one pack square, moved whole onto the off hand.
	bot.log_line("%s console: %s" % [tag, await bot.admin("give Tourbot arrows 3")])
	await bot.seconds(1.5)
	var off: int = Items.LEFT_HAND  # items 11-14: the hand the bow isn't in; World.bundle_slot answers only once a bundle is there.
	var sq := _slot_exact(bot, "arrows")
	bot.log_line("%s the pack: arrows at square %d, count %s; the off hand %d" % [tag, sq, _ab_hand(bot, sq) if sq >= 0 else {}, off])
	if sq >= 0 and sq != off:
		await _ab_move(bot, sq, off)
	var armed: int = int(World.call("bundle_slot", bot.me())) if World.has_method("bundle_slot") else -2
	bot.log_line("%s armed: World.bundle_slot %d (want %d)" % [tag, armed, off])
	bot.expect(armed == off, "%s: the bow armed, World.bundle_slot is the off hand (%d) (one client)" % [tag, armed])
	bot.main.pack_panel.shown = true
	if view != null:
		Net.set_camera_low(true, false)
		_look_zoom(bot, view)
	await bot.seconds(1.0)
	# 1.
	var h1 := _ab_hand(bot, off)
	bot.log_line("%s 1 (joined): the hand %s; %s; camera %s m" % [tag, h1, _hands_line(bot), _dh_cam_m(bot)])
	await bot.still("arrows_1_three")
	bot.expect(h1["item"] == "arrows" and int(h1["count"]) == 3 and "of 10" in str(h1["note"]), "%s 1: three bundles of plain arrows are one square in the off hand, count 3, its note a bundle's condition (%s) (one client)" % [tag, h1])
	# 3. The plain bundle picked up with the bow out.
	await bot.walk_to(plain_at, 0, 20.0)
	World.command(bot.me(), "pick_up", {"near": true})
	await bot.until(func() -> bool: return int(_ab_hand(bot, off)["count"]) != 3, 5.0)
	await bot.seconds(0.8)
	var h3 := _ab_hand(bot, off)
	bot.log_line("%s 3 (joined): the hand %s; right %s; the ground here %s; camera %s m" % [tag, h3, bot.me().slots[Items.RIGHT_HAND], bot.server_lines("Player1").slice(-3), _dh_cam_m(bot)])
	await bot.still("arrows_3_picked")
	bot.expect(h3["item"] == "arrows" and int(h3["count"]) == 4 and str(bot.me().slots[Items.RIGHT_HAND]) == "bow", "%s 3: a plain bundle picked up with the bow out joins the hand's square, count 4, the bow kept (%s) (one client)" % [tag, h3])
	# 2. Blunt knocks from a hammer robber.
	await bot.walk_to(start, 0, 20.0)
	var c0 := int(_ab_hand(bot, off)["count"])
	var n0 := str(_ab_hand(bot, off)["note"])
	bot.log_line("%s 2 console: %s" % [tag, await bot.admin("foes Tourbot")])
	var notes_seen: Array = [n0]
	var t0: int = bot.now_msec()
	var moved_back := false
	while bot.now_msec() - t0 < 120000:
		await bot.seconds(0.5)
		if int(bot.me().hp) < 10:
			await bot.admin("hp Tourbot 20")
		var hn := _ab_hand(bot, off)
		if str(hn["note"]) != str(notes_seen[-1]):
			notes_seen.append(str(hn["note"]))
		# The first bundle at 0 goes to the back: the note jumps back up to the next one's (fresh) condition.
		if notes_seen.size() >= 2 and "10 of 10" in str(hn["note"]) and not "10 of 10" in str(notes_seen[-2]):
			moved_back = true
			break
	var h2 := _ab_hand(bot, off)
	var knocks: Array = bot.server_lines("strikes Player1")
	bot.log_line("%s 2 (joined): the notes in turn %s; the hand now %s; %d blows on me; camera %s m" % [tag, notes_seen, h2, knocks.size(), _dh_cam_m(bot)])
	await bot.still("arrows_2_worn")
	bot.expect(moved_back and int(h2["count"]) == c0, "%s 2: blunt knocks wear the first bundle to 0, it goes to the back, the note shows the next one's condition, the count stays %d (%s) (one client)" % [tag, c0, h2])
	var foe: GridEntity = null
	for e: GridEntity in bot.seen():
		if is_instance_valid(e) and String(e.name).begins_with("Foe") and int(e.hp) > 0:
			foe = e
	var drew := false
	if foe != null:
		var pup := _fl_puppet(view, bot.me()) if view != null else null
		# A plain left click with a bow walks (Main, 583 amended); Shift draws: Main._raise_off_hand, as Shift does, then the release looses.
		bot.main.set("_pick_grid", Vector2(foe.tile))
		bot.main._raise_off_hand(bot.me())
		var td: int = bot.now_msec()
		while bot.now_msec() - td < 4000 and not drew:
			await bot.frames(1)
			drew = pup != null and str(pup.get_meta("bow_state", "")) in ["draw", "hold", "loose"]
		await bot.seconds(0.6)
		if bot.me() != null:
			bot.main._lower_off_hand(bot.me())
		bot.log_line("%s 2 the bow at %s: drew %s; my server lines %s" % [tag, foe.name, drew, bot.server_lines("Player1").slice(-4)])
	bot.expect(drew, "%s 2: the bow still draws with the worn bundle at the back (one client)" % tag)
	# 4. The flame bundle picked up with the bow out.
	# Kept alive (look_arrows619b died here to the brute and came back in the wilds), in short hops that stay on the screen.
	await bot.admin("hp Tourbot 20")
	for hop in 12:
		if bot.me() == null or bot.cell() == flame_at:
			break
		var d: Vector2i = flame_at - bot.cell()
		await bot.walk_to(bot.cell() + Vector2i(clampi(d.x, -2, 2), clampi(d.y, -2, 2)), 0, 6.0)
		if bot.me() != null and int(bot.me().hp) < 12:
			await bot.admin("hp Tourbot 20")
	bot.log_line("%s 4: at %s for the flame bundle at %s, hp %s, in %s" % [tag, bot.cell(), flame_at, bot.me().hp if bot.me() != null else "-", bot.zone()])
	# items 11-17: the whole-stack swap is the single pick-up (a click on the bundle: "pick_up" with its cell, no "near"); F's sweep never swaps.
	World.command(bot.me(), "pick_up", {"cell": [flame_at.x, flame_at.y]})
	await bot.until(func() -> bool: return str(_ab_hand(bot, off)["item"]) != "arrows", 5.0)
	await bot.seconds(0.8)
	var h4 := _ab_hand(bot, off)
	var down: Array = bot.server_lines("arrows").slice(-4)
	bot.log_line("%s 4 (joined): the hand %s; right %s; the plain stack in my slots %s; server %s; camera %s m" % [tag, h4, bot.me().slots[Items.RIGHT_HAND], _slot_exact(bot, "arrows"), down, _dh_cam_m(bot)])
	await bot.still("arrows_4_flame")
	bot.expect(h4["item"] == "flame_arrows" and _slot_exact(bot, "arrows") < 0 and str(bot.me().slots[Items.RIGHT_HAND]) == "bow", "%s 4: flame arrows picked up with the bow out: the plain stack put down, the flame bundle in hand (%s) (one client)" % [tag, h4])
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


const LV_REFUGE := Vector2i(75, 143)  # npc 11-14: the carpenter's ruined barn, radius 3.
const LV_STORE := Vector2i(192, 195)  # wilds/store's ground, radius 4: within 5 counts as home.


## The door notes my client holds for this zone: tile -> text.
func _lv_notes(bot: Node) -> Dictionary:
	var all: Variant = bot.main.get("zone_notes")
	var here: Variant = (all as Dictionary).get(bot.zone(), {}) if all is Dictionary else {}
	return here if here is Dictionary else {}


## The resident [param who_name] as my client holds them, else null.
func _lv_body(bot: Node, who_name: String) -> GridEntity:
	for e: GridEntity in World.get_entities():
		if is_instance_valid(e) and e is Resident and str(e.get("person")) == who_name:
			return e
	return null


## The camera as a still sees it: metres and zoom.
func _sg_cam(bot: Node) -> String:
	var view: Node = bot.main.get("_client3d")
	return "camera %s m, zoom %s" % [_dh_cam_m(bot), view.get("zoom") if view != null else "-"]


## Walked toward [param to] in legs of about 20 cells, waiting for [param who_name] to catch up when over 8 cells behind; a log of each leg.
func _sg_lead(bot: Node, to: Vector2i, stop: int, who_name: String) -> Array:
	var out: Array = []
	for leg in 12:
		var left := World.distance(bot.cell(), to)
		if left <= stop:
			break
		var f := minf(1.0, 20.0 / float(maxi(left, 1)))
		var step := Vector2i(roundi(bot.cell().x + (to.x - bot.cell().x) * f), roundi(bot.cell().y + (to.y - bot.cell().y) * f))
		await bot.walk_to(step if left > 20 else to, stop if left <= 20 else 3, 60.0)
		var her := _lv_body(bot, who_name)
		out.append("%s: me %s, %s %s (%d off)" % [leg, bot.cell(), who_name, her.tile if her != null else "-", World.distance(her.tile, bot.cell()) if her != null else -1])
		if her != null and World.distance(her.tile, bot.cell()) > 8:
			await bot.until(func() -> bool: return _lv_body(bot, who_name) != null and World.distance(_lv_body(bot, who_name).tile, bot.cell()) <= 4, 20.0)
	return out


func _sought613(bot: Node) -> void:
	var tag := "VERIFY sought613"
	await bot.admin("hour 12")
	await bot.settled()
	await _town_in(bot)
	var view: Node = bot.main.get("_client3d")
	if view != null:
		_look_zoom(bot, view)
	# Staging by the clock (the coordinator 11-17): every word line with its game day; the first naming a forest place is the look's.
	var forest: Dictionary = Level.load_level("forest")
	var fplaces: Dictionary = forest.get("places", {})
	var day_was: String = await bot.admin("hour")
	bot.log_line("%s console: %s; %s" % [tag, day_was, await bot.admin("day_minutes 1")])
	var t_seek: int = bot.now_msec()
	var known: Dictionary = {}
	var cook_line := ""
	var fkey := ""
	while bot.now_msec() - t_seek < 480000 and cook_line == "":
		await bot.seconds(0.5)
		var days: Array = bot.server_lines("[towns] day ")
		var day := str(days[-1]).get_slice("[towns] day ", 1).get_slice(" ", 0) if not days.is_empty() else "0"
		for l: String in bot.server_lines(" was seen "):
			if known.has(l):
				continue
			known[l] = day
			bot.log_line("%s the town's word, game day %s, %.0f s in: %s" % [tag, day, (bot.now_msec() - t_seek) / 1000.0, l.strip_edges()])
			for key: String in fplaces:
				var nm := str((fplaces[key] as Dictionary).get("name", "")) if fplaces[key] is Dictionary else ""
				if cook_line == "" and nm != "" and nm.to_lower() in l.get_slice(" was seen ", 1).to_lower():
					cook_line = l
					fkey = key
	var mins := day_was.get_slice("a day takes ", 1).get_slice(" ", 0)
	bot.log_line("%s staging over after %.0f s: the word lines %s; the day lines %s; console back: %s" % [tag, (bot.now_msec() - t_seek) / 1000.0, known, bot.server_lines("[towns] day ").slice(-4).map(func(l: String) -> String: return l.strip_edges().left(140)), await bot.admin("day_minutes %s" % (mins if mins.is_valid_float() else "24"))])
	if cook_line == "":
		bot.log_line("%s verdict: NOT STAGED, no search into a forest place in 8 minutes at day_minutes 1; server script errors %d" % [tag, bot.server_lines("SCRIPT ERROR").size()])
		bot.expect(false, "%s: staging: a search into a forest place within 8 minutes (not staged: the staging's, not the take)" % tag)
		return
	var who_name := cook_line.get_slice("word is ", 1).get_slice(" the ", 0).strip_edges()
	var trade := cook_line.get_slice("word is ", 1).get_slice(" the ", 1).get_slice(" was seen ", 0).strip_edges()
	await bot.admin("hour 12")
	# 1. The note in the wilds.
	await bot.until(func() -> bool: return not _lv_notes(bot).is_empty(), 30.0)
	var notes := _lv_notes(bot)
	var note_at := Vector2i(-1, -1)
	for k: Variant in notes:
		if note_at.x < 0 or who_name in str(notes[k]) or "Away" in str(notes[k]):
			note_at = k
	var note_read := ""
	if note_at.x >= 0:
		await bot.walk_to(note_at, 0, 60.0)
		await bot.seconds(1.0)
		bot.main._tap_e(bot.me())
		await bot.seconds(1.2)
		var sheet: Variant = bot.main.get("note_sheet")
		note_read = "shown %s; on screen %s" % [(sheet as CanvasItem).visible if sheet is CanvasItem else "-", bot.texts().filter(func(t: String) -> bool: return str(notes.get(note_at, "-")).left(12) in t).slice(0, 3)]
	bot.log_line("%s 1 (joined): the notes %s; read at %s (me %s): %s; %s the %s sought at %s (%s); %s" % [tag, notes, note_at, bot.cell(), note_read, who_name, trade, fkey, cook_line.get_slice(" was seen ", 1).strip_edges(), _sg_cam(bot)])
	await bot.still("sought_1_note")
	bot.expect(note_at.x >= 0 and note_read.begins_with("shown true"), "%s 1: the sought's door note is there and read with E (\"%s\") (one client)" % [tag, notes.get(note_at, "")])
	await _close_panels(bot)
	# 2. Found in the thick wood.
	var at: Vector2i = _rs_cell(fplaces.get(fkey, {}))
	bot.log_line("%s console: %s" % [tag, await bot.admin("move Tourbot %d %d forest" % [at.x + 4, at.y])])
	await bot.until(func() -> bool: return bot.zone() == "forest" and World.distance(bot.cell(), at) <= 6, 30.0)
	await bot.settled()
	await bot.until(func() -> bool: return _lv_body(bot, who_name) != null, 15.0)
	var her := _lv_body(bot, who_name)
	bot.log_line("%s 2: %s at %s (%d from %s); me at %s in %s" % [tag, who_name, her.tile if her != null else "NOT SEEN", World.distance(her.tile, at) if her != null else -1, fkey, bot.cell(), bot.zone()])
	if not bot.expect(her != null and World.distance(her.tile, at) <= 6, "%s 2: %s waits within 6 cells of %s (one client)" % [tag, who_name, fkey]):
		return
	await bot.walk_to(her.tile, 1, 20.0)
	bot.log_line("%s 2 (joined): before the click, %s" % [tag, _sg_cam(bot)])
	await bot.still("sought_2_found")
	var n_heard: int = bot.heard.size()
	var t_click: int = bot.now_msec()
	bot.main._talk_to(bot.me(), her)
	var led: bool = await bot.until(func() -> bool: return bot.heard.slice(n_heard).any(func(l: Dictionary) -> bool: return "Lead on" in str(l["text"])), 6.0)
	var said: Array = bot.heard.slice(n_heard).map(func(l: Dictionary) -> String: return "+%d ms %s: \"%s\"" % [int(l["msec"]) - t_click, l["speaker"], l["text"]])
	bot.log_line("%s 2 (joined): one click: %s; server %s" % [tag, said, bot.server_lines("[sought] %s" % who_name).slice(-2)])
	await _close_panels(bot)
	bot.expect(led and not said.any(func(t: String) -> bool: return "Not now" in t), "%s 2: one click and %s follows, \"Lead on.\", no refusal (%s) (one client)" % [tag, who_name, said])
	# 3. To the forest's link to the wilds, and across.
	var link := Vector2i(-1, -1)
	for l: Variant in forest.get("links", []):
		if l is Dictionary and str((l as Dictionary).get("to_map", "")) == "wilds" and (l as Dictionary).get("at") is Array:
			var c := Vector2i(int(l["at"][0]), int(l["at"][1]))
			if link.x < 0 or World.distance(c, bot.cell()) < World.distance(link, bot.cell()):
				link = c
	if not bot.expect(link.x >= 0, "%s 3: the forest has a link to the wilds (%s)" % [tag, link]):
		return
	var t_walk: int = bot.now_msec()
	var legs: Array = await _sg_lead(bot, link, 2, who_name)
	her = _lv_body(bot, who_name)
	bot.log_line("%s 3 (joined): at the link %s after %.0f s: me %s, %s %s (%d off); legs %s; %s" % [tag, link, (bot.now_msec() - t_walk) / 1000.0, bot.cell(), who_name, her.tile if her != null else "-", World.distance(her.tile, bot.cell()) if her != null else -1, legs, _sg_cam(bot)])
	await bot.still("sought_3_link_forest")
	await bot.click(link)
	var crossed: bool = await bot.until(func() -> bool: return bot.zone() == "wilds", 15.0)
	var t_cross: int = bot.now_msec()
	var arrive: Vector2i = bot.cell()
	var came: bool = crossed and await bot.until(func() -> bool: return _lv_body(bot, who_name) != null and World.distance(_lv_body(bot, who_name).tile, bot.cell()) <= 6, 60.0)
	var late_s: float = (bot.now_msec() - t_cross) / 1000.0
	her = _lv_body(bot, who_name)
	bot.log_line("%s 3 (joined): I crossed %s, into %s at %s; %s %s on the wilds side %.1f s after me, at %s (%d off); the server %s; %s" % [tag, crossed, bot.zone(), arrive, who_name, "CAME" if came else "NOT SEEN", late_s, her.tile if her != null else "-", World.distance(her.tile, bot.cell()) if her != null else -1,
		bot.server_lines(who_name).slice(-4).map(func(l: String) -> String: return l.strip_edges().left(160)), _sg_cam(bot)])
	await bot.still("sought_3_link_wilds")
	bot.expect(crossed, "%s 3: I cross the forest's link into the wilds (one client)" % tag)
	bot.expect(came, "%s 3: %s follows me across the link (on the wilds side %.1f s after me, within 6 cells) (one client)" % [tag, who_name, late_s])
	if not came:
		bot.log_line("%s verdict (joined, one client): the crossing failed, reported as is; server script errors %d" % [tag, bot.server_lines("SCRIPT ERROR").size()])
		return
	# 4. To the store.
	var n_home: int = bot.heard.size()
	var t_home: int = bot.now_msec()
	var legs2: Array = await _sg_lead(bot, RS_STORE, 2, who_name)
	await bot.until(func() -> bool: return not bot.server_lines("[sought] %s the %s is home" % [who_name, trade]).is_empty(), 30.0)
	var homes: Array = bot.server_lines("[sought] %s the %s is home" % [who_name, trade])
	var want := "I am the %s you sent for." % trade
	await bot.until(func() -> bool: return bot.heard.slice(n_home).any(func(l: Dictionary) -> bool: return "you sent for" in str(l["text"])), 8.0)
	var home_said: Array = bot.heard.slice(n_home).map(func(l: Dictionary) -> String: return "+%d ms %s: \"%s\"" % [int(l["msec"]) - t_home, l["speaker"], l["text"]])
	her = _lv_body(bot, who_name)
	bot.log_line("%s 4 (joined): walked %.0f s, legs %s; me %s (%d from the store), %s at %s; server %s; said %s; %s" % [tag, (bot.now_msec() - t_home) / 1000.0, legs2, bot.cell(), World.distance(bot.cell(), RS_STORE), who_name, her.tile if her != null else "-", homes, home_said, _sg_cam(bot)])
	await bot.still("sought_4_home")
	bot.expect(not homes.is_empty() and "brought by a player" in str(homes[0]), "%s 4: led within 5 of the store, \"[sought] %s the %s is home in ..., brought by a player\" (one client)" % [tag, who_name, trade])
	bot.expect(home_said.any(func(t: String) -> bool: return want in t), "%s 4: %s says \"%s\" (%s) (one client)" % [tag, who_name, want, home_said])
	# 5. The note down.
	await bot.until(func() -> bool: return not _lv_notes(bot).has(note_at), 10.0)
	bot.log_line("%s 5 (joined): the notes now %s" % [tag, _lv_notes(bot)])
	bot.expect(not _lv_notes(bot).has(note_at), "%s 5: the door note is taken down once they're home (one client)" % tag)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


func _leaver613(bot: Node) -> void:
	var tag := "VERIFY leaver613"
	await bot.admin("hour 12")
	await bot.settled()
	await _town_in(bot)  # The town's first turn (step 300): its settled folk in.
	_rs_t0 = bot.now_msec()
	_rs_heard = bot.heard.size()
	_rs_told = bot.told.size()
	_rs_shown = []
	var view: Node = bot.main.get("_client3d")
	if view != null:
		_look_zoom(bot, view)
	var lines: Array = bot.server_lines("[leaver] ")
	bot.log_line("%s the server's leaver lines %s; its own leave %s" % [tag, lines, bot.server_lines("low too long").slice(0, 3)])
	var who_name := ""
	for l: String in lines:
		if " leaves " in l and " (carpenter)" in l:
			who_name = l.get_slice("[leaver] ", 1).get_slice(" (", 0).strip_edges()
	if not bot.expect(who_name != "", "%s: --test-leaver=carpenter sent a carpenter off (%s) (one client)" % [tag, lines]):
		return
	# 1. The door note, read with E.
	var notes := _lv_notes(bot)
	var note_at := Vector2i(-1, -1)
	for k: Variant in notes:
		if "Away" in str(notes[k]):
			note_at = k
	bot.log_line("%s 1: the zone's notes %s" % [tag, notes])
	var note_read := ""
	if note_at.x >= 0:
		await bot.walk_to(note_at, 0, 60.0)
		await bot.seconds(1.0)
		bot.main._tap_e(bot.me())
		await bot.seconds(1.2)
		var sheet: Variant = bot.main.get("note_sheet")
		note_read = "shown %s; on screen %s" % [(sheet as CanvasItem).visible if sheet is CanvasItem else "-", bot.texts().filter(func(t: String) -> bool: return "Away" in t or "note" in t.to_lower()).slice(0, 4)]
		bot.log_line("%s 1 (joined): at the note's cell %s (me %s): %s; camera %s m" % [tag, note_at, bot.cell(), note_read, _dh_cam_m(bot)])
		await bot.still("leaver_1_note")
	bot.expect(note_at.x >= 0 and "Away" in note_read and "true" in note_read.left(12), "%s 1: a note on the door, \"Away ...\", read with E before she's found (%s) (one client)" % [tag, note_read])
	await _close_panels(bot)
	# 2. The rumour, from a townsperson greeted.
	bot.log_line("%s console: %s" % [tag, await bot.admin("move Tourbot %d %d wilds" % [SQUARE.x, SQUARE.y])])
	await bot.until(func() -> bool: return bot.cell() == SQUARE, 10.0)
	await bot.settled()
	var rumour := ""
	var greeted: Array = [who_name]
	for k in 2:
		var tp: GridEntity = null
		for e: GridEntity in bot.seen():
			if e is Resident and not str(e.get("person")) in greeted and not str(e.get("person")) in ["", "Rolf", "Snagfin"] and str(e.get("activity")) != "sleep" and World.distance(e.tile, bot.cell()) <= 60:
				tp = e
				break
		if tp == null:
			break
		greeted.append(str(tp.get("person")))
		var opened := await _ak_open(bot, tp)
		await _rs_wait(bot, 4.0)
		for line: String in _rs_shown:
			if who_name in line and "has gone off" in line:
				rumour = line
		bot.log_line("%s 2 (joined): greeted %s (%s): window %s; the rumour %s" % [tag, bot.label(tp), tp.get("trade"), opened, rumour if rumour != "" else "not yet"])
		if rumour != "":
			await bot.still("leaver_2_rumour")
			break
		await _close_panels(bot)
		await _rs_wait(bot, 2.0)
	bot.expect(rumour != "", "%s 2: a townsperson greeted says \"%s the carpenter has gone off, ... they say.\" before she's found (one client)" % [tag, who_name])
	await _close_panels(bot)
	# 3. Found at the refuge: one click, "Lead on."
	bot.log_line("%s console: %s" % [tag, await bot.admin("move Tourbot %d %d wilds" % [LV_REFUGE.x + 4, LV_REFUGE.y])])
	await bot.until(func() -> bool: return World.distance(bot.cell(), LV_REFUGE) <= 6, 15.0)
	await bot.settled()
	await bot.until(func() -> bool: return _lv_body(bot, who_name) != null, 15.0)
	var her := _lv_body(bot, who_name)
	bot.log_line("%s 3: %s at %s (%d from the barn), activity %s; me at %s" % [tag, who_name, her.tile if her != null else "NOT SEEN", World.distance(her.tile, LV_REFUGE) if her != null else -1, her.get("activity") if her != null else "-", bot.cell()])
	if not bot.expect(her != null and World.distance(her.tile, LV_REFUGE) <= 3, "%s 3: %s waits within 3 cells of the ruined barn (one client)" % [tag, who_name]):
		return
	await bot.walk_to(her.tile, 1, 20.0)
	await bot.still("leaver_3_found")
	var n_heard: int = bot.heard.size()
	var t_click: int = bot.now_msec()
	bot.main._talk_to(bot.me(), her)
	var led: bool = await bot.until(func() -> bool: return bot.heard.slice(n_heard).any(func(l: Dictionary) -> bool: return "Lead on" in str(l["text"])), 6.0)
	var said: Array = bot.heard.slice(n_heard).map(func(l: Dictionary) -> String: return "+%d ms %s: \"%s\"" % [int(l["msec"]) - t_click, l["speaker"], l["text"]])
	bot.log_line("%s 3 (joined): one click: %s" % [tag, said])
	await _close_panels(bot)
	bot.expect(led and not said.any(func(t: String) -> bool: return "Not now" in t), "%s 3: one click and %s follows, \"Lead on.\", no refusal (%s) (one client)" % [tag, who_name, said])
	# 4. Led home.
	var n_home: int = bot.heard.size()
	var t_walk: int = bot.now_msec()
	var steps_log: Array = []
	var walked := false
	for leg in 6:
		var to := LV_STORE if leg == 5 else Vector2i(LV_REFUGE.x + (LV_STORE.x - LV_REFUGE.x) * (leg + 1) / 6, LV_REFUGE.y + (LV_STORE.y - LV_REFUGE.y) * (leg + 1) / 6)
		walked = await bot.walk_to(to, 2 if leg == 5 else 4, 90.0)
		her = _lv_body(bot, who_name)
		steps_log.append("%s: me %s, she %s (%d off)" % [leg, bot.cell(), her.tile if her != null else "-", World.distance(her.tile, bot.cell()) if her != null else -1])
		if her != null and World.distance(her.tile, bot.cell()) > 8:
			await bot.until(func() -> bool: return _lv_body(bot, who_name) != null and World.distance(_lv_body(bot, who_name).tile, bot.cell()) <= 4, 20.0)
	bot.log_line("%s 4: the walk home %.0f s: %s" % [tag, (bot.now_msec() - t_walk) / 1000.0, steps_log])
	var home_line := ""
	await bot.until(func() -> bool: return not bot.server_lines("[sought] %s the carpenter is home" % who_name).is_empty(), 30.0)
	var homes: Array = bot.server_lines("[sought] %s the carpenter is home" % who_name)
	home_line = str(homes[0]) if not homes.is_empty() else ""
	await bot.until(func() -> bool: return bot.heard.slice(n_home).any(func(l: Dictionary) -> bool: return "Thank you for coming out after me" in str(l["text"])), 8.0)
	var home_said: Array = bot.heard.slice(n_home).map(func(l: Dictionary) -> String: return "+%d ms %s: \"%s\"" % [int(l["msec"]) - t_walk, l["speaker"], l["text"]])
	her = _lv_body(bot, who_name)
	bot.log_line("%s 4 (joined): me %s (%d from the store), she %s; server %s; said %s; camera %s m" % [tag, bot.cell(), World.distance(bot.cell(), LV_STORE), her.tile if her != null else "-", home_line, home_said, _dh_cam_m(bot)])
	await bot.still("leaver_4_home")
	bot.expect(home_line != "", "%s 4: led within 5 of the store, she's home (\"[sought] %s the carpenter is home ...\") (one client)" % [tag, who_name])
	bot.expect(home_said.any(func(t: String) -> bool: return "Home, then. Thank you for coming out after me." in t), "%s 4: she says \"Home, then. Thank you for coming out after me.\" (%s) (one client)" % [tag, home_said])
	# 5. After: the note gone, her among the folk.
	await bot.until(func() -> bool: return not _lv_notes(bot).values().any(func(t: Variant) -> bool: return "Away" in str(t)), 10.0)
	await bot.seconds(5.0)
	her = _lv_body(bot, who_name)
	var notes_after := _lv_notes(bot)
	bot.log_line("%s 5 (joined): the notes now %s; she at %s, activity %s; [leaver] back %s" % [tag, notes_after, her.tile if her != null else "-", her.get("activity") if her != null else "-", bot.server_lines("[leaver] %s back" % who_name)])
	await bot.still("leaver_5_after")
	bot.expect(not notes_after.values().any(func(t: Variant) -> bool: return "Away" in str(t)), "%s 5: the door note is taken down once she's home (one client)" % tag)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


func _drips(bot: Node) -> void:
	var tag := "VERIFY drips"
	await bot.admin("hour 12")
	bot.log_line("%s weather: %s" % [tag, (await bot.admin("weather clear 30")).left(200)])
	await bot.settled()
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line(tag + ": headless, no 3D view: nothing to see (not a row)")
		return
	Net.set_camera_low(true, false)  # The low camera at its nearest (0.4): the close-up still.
	await bot.seconds(0.5)
	_look_zoom(bot, view)
	# Wading: the nearest water cell drawn that I can stand in; none near the wilds' start (the pond is not wadeable), so the hills'
	# fords (776: its three streams fords throughout), moved to by the bridge (88,110).
	var wet_cells: Variant = view.get("_wet")
	var water := _dr_wade_cell(bot, view)
	var best := World.distance(water, bot.cell()) if water.x >= 0 else 61
	if water.x < 0:
		bot.log_line("%s wade: none to stand in within 60 in %s; console: %s" % [tag, bot.zone(), await bot.admin("move Tourbot 88 107 hills")])
		await bot.until(func() -> bool: return bot.zone() == "hills" and bot.me() != null, 30.0)
		await bot.settled()
		await bot.seconds(3.0)
		view = bot.main.get("_client3d")
		# No second "weather clear": the hills share the wilds' region (town_lands), and a new override blends from the spell's rain again.
		bot.log_line("%s weather in the hills: %s" % [tag, _dr_weather(bot, await bot.admin("weather"))])
		Net.set_camera_low(true, false)
		await bot.seconds(0.5)
		_look_zoom(bot, view)
		wet_cells = view.get("_fords")
		water = _dr_wade_cell(bot, view)
		best = World.distance(water, bot.cell()) if water.x >= 0 else 61
		bot.log_line("%s wade: in %s at %s, %d fords drawn" % [tag, bot.zone(), bot.cell(), (wet_cells as Dictionary).size() if wet_cells is Dictionary else -1])
	bot.log_line("%s wade: %d water cells drawn; the nearest I can stand in %s, %d off (within 60)" % [tag, (wet_cells as Dictionary).size() if wet_cells is Dictionary else -1, water, best])
	if water.x >= 0:
		await bot.walk_to(water, 0, 60.0)
		await bot.seconds(4.0)
		_look_zoom(bot, view)
		await bot.seconds(1.0)
		var in_w := _dr_read(bot, view, "wade: standing in the water")
		await bot.still("drips_wade_in")
		var dry := _dr_dry_near(view, bot.cell())
		bot.log_line("%s wade: in %s (drawn wet %s); dry land at %s" % [tag, bot.cell(), _dr_drawn_wet(view, bot.cell()), dry])
		await bot.walk_to(dry, 0, 20.0)
		await bot.seconds(2.0)
		_look_zoom(bot, view)
		await bot.seconds(1.0)
		var out_w := _dr_read(bot, view, "wade: just out on dry land")
		bot.expect(bot.cell() != water and not _dr_drawn_wet(view, bot.cell()), "%s: wading, stepped out onto dry land (%s from %s) (one client)" % [tag, bot.cell(), water])
		await bot.still("drips_wade_out")
		bot.expect(float(str(in_w.get("wet", "0")).to_float()) > 0.0 or float(str(out_w.get("wet", "0")).to_float()) > 0.0, "%s: wet by wading (one client)" % tag)
		bot.expect(bool(out_w.get("emitting", false)) or bool(in_w.get("emitting", false)), "%s: wading, the drips fall while wet near the camera (one client)" % tag)
		bot.expect(float(out_w.get("height", 0.0)) >= 0.25, "%s: wading, the drips from the hem, not the feet (%s m) (one client)" % [tag, out_w.get("height", "-")])
		# Dry only once no rain falls here: the override's clear blends in over a change.
		var no_rain := false
		var sky := ""
		for i in 25:
			sky = _dr_weather(bot, await bot.admin("weather"))
			if " rain 0.00" in sky:
				no_rain = true
				break
			await bot.seconds(5.0)
		bot.log_line("%s before drying: %s (no rain %s)" % [tag, sky, no_rain])
		bot.log_line(tag + " drying 100 s (DRY_SECONDS 90)")
		await bot.seconds(100.0)
		var dried := _dr_read(bot, view, "dried")
		bot.log_line("%s after drying: %s" % [tag, _dr_weather(bot, await bot.admin("weather"))])
		if not no_rain:
			bot.log_line(tag + ": dry again NOT TESTED: rain never read 0.00 here in 120 s")
		else:
			bot.expect(not _dr_drawn_wet(view, bot.cell()) and not bool(dried.get("emitting", false)), "%s: wading, dry again after 100 s out of the water (wet %s, emitting %s) (one client)" % [tag, dried.get("wet", "-"), dried.get("emitting", "-")])
	else:
		bot.log_line(tag + " wade: no water cell within 60 drawn here (the tour's own; the rain only)")
	# Rain.
	bot.log_line("%s weather: %s (on %s, drawn wet %s)" % [tag, _dr_weather(bot, await bot.admin("weather storm 10")), bot.cell(), _dr_drawn_wet(view, bot.cell())])
	await bot.seconds(50.0)
	_look_zoom(bot, view)
	await bot.seconds(1.0)
	var rain := _dr_read(bot, view, "rain: 50 s out in the storm")
	await bot.still("drips_rain")
	bot.expect(bool(rain.get("emitting", false)), "%s: rain, the drips fall while wet near the camera (one client)" % tag)
	bot.expect(not _dr_drawn_wet(view, bot.cell()), "%s: rain, read on dry land (%s), not in the water (one client)" % [tag, bot.cell()])
	bot.expect(float(rain.get("height", 0.0)) >= 0.5, "%s: rain, the drips from high on the body, not the feet (%s m; 0.85 in the wilds) (one client)" % [tag, rain.get("height", "-")])
	bot.log_line("%s weather after: %s" % [tag, _dr_weather(bot, await bot.admin("weather auto"))])
	bot.log_line(tag + " verdict (joined, one client): server script errors %d (the client's amount_ratio line is counted by the runner)" % bot.server_lines("SCRIPT ERROR").size())


func _fl_puppet(view: Node, e: GridEntity) -> Node3D:
	if e == null or not is_instance_valid(e):
		return null
	var pups: Variant = view.get("_puppets")
	return (pups as Dictionary).get(e.get_instance_id()) as Node3D if pups is Dictionary else null


func _fl_aim_off(view: Node, pup: Node3D) -> float:
	if pup == null or not is_instance_valid(pup):
		return -1.0
	var at: Vector3 = (view as Node3D).to_local(pup.global_position)
	var aim: Vector3 = view.get("_camera_target")
	return Vector2(at.x - aim.x, at.z - aim.z).length()


func _fl_near(view: Node) -> float:
	var consts: Dictionary = (view.get_script() as Script).get_script_constant_map()
	var reach: float = float(view.call("_view_reach")) if view.has_method("_view_reach") else -1.0
	return maxf(reach * float(consts.get("THROUGH_NEAR_AIM", NAN)), float(consts.get("THROUGH_NEAR_LEAST", NAN)))


## One reading, 3 frames after whatever changed; logged and returned.
func _fl_read(bot: Node, view: Node, label: String) -> Dictionary:
	await bot.frames(3)
	var p := _fl_puppet(view, bot.me())
	var w := _fl_puppet(view, bot.companion())
	var marked: Variant = view.get("_body_marked")
	var d := {
		"p_seen": p != null and p.has_meta("seen_through"), "w_seen": w != null and w.has_meta("seen_through"),
		"p_hidden": bool(view.get("_player_hidden")), "w_hidden": bool(view.get("_companion_hidden")),
		"p_off": _fl_aim_off(view, p), "w_off": _fl_aim_off(view, w), "near": _fl_near(view),
		"marked": (marked as Dictionary).size() if marked is Dictionary else -1,
		"p_rim": p != null and p.get_meta("outline", null) == view.get("_player_through"),
		"w_rim": w != null and w.get_meta("outline", null) == view.get("_companion_through"),
		"p": p != null, "w": w != null,
	}
	var her: GridEntity = bot.companion()
	bot.log_line("VERIFY fill623 %s: me at %s, her at %s; P seen %s hidden %s aim_off %.2f rim %s; W seen %s hidden %s aim_off %.2f rim %s; near %.2f; _body_marked %d; low %s zoom %s yaw %s pan %s; puppets P %s W %s" % [
		label, bot.cell(), her.tile if her != null else "-", d["p_seen"], d["p_hidden"], d["p_off"], d["p_rim"], d["w_seen"], d["w_hidden"], d["w_off"], d["w_rim"],
		d["near"], d["marked"], Net.get("camera_low"), view.get("zoom"), view.get("yaw"), view.get("pan"), d["p"], d["w"]])
	bot.expect(int(d["marked"]) == 0, "VERIFY fill623 %s: _body_marked 0 (body_marks off) (one client)" % label)
	return d


func _fl_stand_key(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = Keys.code("stand")
	event.physical_keycode = Keys.code("stand")
	event.pressed = down
	Input.parse_input_event(event)


func _fl_cam(bot: Node, view: Node, low: bool, z: float) -> void:
	Net.set_camera_low(low, false)
	await bot.seconds(0.5)
	if z <= 0.0:
		_look_zoom(bot, view)
	else:
		view.set("_zoom_to", z)
		view.set("zoom", z)
	await _fd_yaw(bot, view, 45.0)


## Case 1's spot: one cell outside the middle of each of H1's walls, the far side from the camera at yaw 45 first; the first where
## _player_hidden reads true, stood still. Returns it, or (-1, -1).
func _fl_spot(bot: Node, view: Node, rr: Rect2i) -> Vector2i:
	var c := rr.get_center()
	var sides: Array[Vector2i] = [Vector2i(c.x, rr.position.y - 1), Vector2i(rr.position.x - 1, c.y), Vector2i(c.x, rr.end.y), Vector2i(rr.end.x, c.y)]
	for yaw: float in [45.0, 0.0]:
		for at: Vector2i in sides:
			if not World.is_walkable(at):
				continue
			await bot.walk_to(at, 0, 25.0)
			await bot.settled()
			await _fd_yaw(bot, view, yaw)
			await bot.seconds(0.6)
			var hid := bool(view.get("_player_hidden"))
			bot.log_line("VERIFY fill623 spot try %s yaw %s: at %s, _player_hidden %s" % [at, yaw, bot.cell(), hid])
			if hid and bot.cell() == at:
				return at
	return Vector2i(-1, -1)


## Bow and arrows in hand (given by the console, moved from the pack as a drag does).
func _fl_bow(bot: Node) -> bool:
	bot.log_line("VERIFY fill623 give: %s; %s" % [await bot.admin("give Tourbot bow"), await bot.admin("give Tourbot arrows 20")])
	await bot.seconds(1.0)
	var mine: Player = bot.me()
	for hand: int in [Items.RIGHT_HAND, Items.LEFT_HAND]:
		if not str(mine.slots[hand]).is_empty() and str(mine.slots[hand]) not in ["bow", "arrows"]:
			var free := Array(Items.PACK_SLOTS).filter(func(i: int) -> bool: return str(mine.slots[i]).is_empty())
			if not free.is_empty():
				bot.main.pack_panel.drop(mine, hand, mine, int(free[0]))
				await bot.until(func() -> bool: return str(bot.me().slots[hand]).is_empty(), 3.0)
	for pair: Array in [["bow", Items.RIGHT_HAND], ["arrows", Items.LEFT_HAND]]:
		if str(bot.me().slots[int(pair[1])]) == pair[0]:
			continue
		var from := Array(bot.me().slots).find(pair[0])
		if from >= 0:
			World.command(bot.me(), "equip", {"slot": from})  # The pack's double-click (World.try_equip).
			await bot.until(func() -> bool: return str(bot.me().slots[int(pair[1])]) == pair[0], 4.0)
	await _close_panels(bot)
	bot.log_line("VERIFY fill623 hands: right %s, left %s; off hand %s" % [bot.me().slots[Items.RIGHT_HAND], bot.me().slots[Items.LEFT_HAND], World.off_hand(bot.me())])
	return World.off_hand(bot.me()) == "draw"


## Case 2: drawn and held 2.5 s, aimed 6 cells away from the camera (the camera's ground side read from the view); the reading at the end.
func _fl_draw(bot: Node, view: Node, label: String) -> Dictionary:
	var me: Player = bot.me()
	var cam: Camera3D = view.get("_camera") as Camera3D
	var away := Vector2(-1, -1)
	if cam != null:
		var pc: Vector3 = (view as Node3D).to_local(cam.global_position)
		var pm: Vector3 = (view as Node3D).to_local(_fl_puppet(view, me).global_position) if _fl_puppet(view, me) != null else Vector3.ZERO
		away = -Vector2(pc.x - pm.x, pc.z - pm.z).normalized()
	var aim := Vector2(me.tile) + away * 6.0
	bot.main.set("_aim_fixed", aim)
	bot.main.set("_pick_grid", aim)
	_fl_stand_key(true)
	await bot.frames(2)
	if str(bot.main.get("_stance")) != "draw":
		bot.main.call("_raise_off_hand", me)
	await bot.seconds(2.5)
	bot.log_line("VERIFY fill623 %s: drawing %s (raised %s), aimed toward %s (away from the camera %s)" % [label, str(bot.main.get("_stance")), bot.me().get("raised"), aim, away])
	var d := await _fl_read(bot, view, label)
	await _lk_snap(bot, "fill_" + label, "drawn, aimed away from the camera: the fill held")
	_fl_stand_key(false)
	World.command(bot.me(), "stance", {"kind": ""})
	bot.main.set("_stance", "")
	bot.main.set("_aim_fixed", Vector2(NAN, NAN))
	await bot.seconds(1.5)
	return d


## Case 3: I walk past H1 to points in the open round it; at each, up to 7 s for her to heel and stand behind its wall.
func _fl_heel(bot: Node, view: Node, rr: Rect2i, label: String) -> Dictionary:
	var pts: Array[Vector2i] = []
	for corner: Vector2i in [rr.position, Vector2i(rr.end.x, rr.position.y), rr.end, Vector2i(rr.position.x, rr.end.y)]:
		var out := corner + Vector2i(signi(corner.x - rr.get_center().x), signi(corner.y - rr.get_center().y)) * 3
		for along: Vector2i in [Vector2i(0, 0), Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
			var c := out + along
			if World.is_walkable(c) and not rr.has_point(c):
				pts.append(c)
				break
	for at: Vector2i in pts:
		var her: GridEntity = bot.companion()
		if her == null:
			bot.log_line("VERIFY fill623 %s: no companion of mine seen" % label)
			return {}
		await bot.walk_to(at, 0, 25.0)
		var t0: int = bot.now_msec()
		var last: Vector2i = her.tile
		var still_since: int = bot.now_msec()
		while bot.now_msec() - t0 < 7000:
			await bot.seconds(0.25)
			if not is_instance_valid(her):
				break
			if her.tile != last:
				last = her.tile
				still_since = bot.now_msec()
			if bool(view.get("_companion_hidden")) and bot.now_msec() - still_since >= 800:
				var d := await _fl_read(bot, view, label)
				d["at"] = at
				d["her_off"] = World.distance(her.tile, bot.cell())
				await _lk_snap(bot, "fill_" + label, "her teal fill through H1's wall, heeled %d off" % int(d["her_off"]))
				return d
		bot.log_line("VERIFY fill623 %s: at %s she stands at %s (%d off), _companion_hidden %s" % [label, bot.cell(), her.tile if is_instance_valid(her) else "-",
			World.distance(her.tile, bot.cell()) if is_instance_valid(her) else -1, view.get("_companion_hidden")])
	return {}


func _fill623(bot: Node) -> void:
	var tag := "VERIFY fill623"
	await bot.admin("hour 12")
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line(tag + " verdict: can't judge (no Client3D)")
		return
	# The view's own turn (801) swings away from a hidden player: off for the section, so the tour's yaw holds.
	var turn_was: Variant = Net.get("camera_turn")
	Net.set("camera_turn", false)
	bot.log_line("%s Net.camera_turn was %s, off for the section" % [tag, turn_was])
	await _close_panels(bot)
	var rect: Variant = _fl_h1()
	if not rect is Rect2i:
		bot.expect(false, tag + ": H1 found in the wilds' level")
		return
	var rr := rect as Rect2i
	var door := Vector2i(rr.get_center().x, rr.end.y + 1)
	bot.log_line("%s H1 %s; to its door side %s: %s; my companion %s" % [tag, rr, door, await bot.admin("move Tourbot %d %d wilds" % [door.x, door.y]), bot.label(bot.companion()) if bot.companion() != null else "NONE"])
	await bot.until(func() -> bool: return bot.zone() == "wilds" and World.distance(bot.cell(), door) <= 2, 10.0)
	await bot.settled()
	await bot.seconds(3.0)
	await _fl_cam(bot, view, true, 0.0)
	# 1. The house.
	var spot := await _fl_spot(bot, view, rr)
	var d1 := await _fl_read(bot, view, "1_house")
	await _lk_snap(bot, "fill_1_house", "behind H1's wall: my pale-blue fill through it")
	bot.expect(spot.x >= 0 and bool(d1["p_hidden"]), "%s 1 house: behind H1's wall, _player_hidden (one client)" % tag)
	bot.expect(bool(d1["p_seen"]) and bool(d1["p_rim"]), "%s 1 house: my fill on (seen_through, my through rim) (one client)" % tag)
	bot.expect(float(d1["p_off"]) >= 0.0 and float(d1["p_off"]) < 1.0, "%s 1 house: my aim_off under 1 (%.2f) (one client)" % [tag, float(d1["p_off"])])
	# 2. A drawn bow: low camera at its nearest, then the high one at zoom 0.5.
	if await _fl_bow(bot):
		for cam: Array in [[true, 0.0, "2_draw_low"], [false, 0.5, "2_draw_high05"]]:
			await _fl_cam(bot, view, bool(cam[0]), float(cam[1]))
			if spot.x >= 0 and bot.cell() != spot:
				await bot.walk_to(spot, 0, 15.0)
			var d2 := await _fl_draw(bot, view, str(cam[2]))
			if not bool(d2["p_hidden"]):
				bot.log_line("%s %s: not hidden on this camera at %s; no row" % [tag, cam[2], bot.cell()])
				continue
			var rise: float = float(view.call("box_rise")) if view.has_method("box_rise") else 0.0
			var lead_want := 4.0 * (1.0 - rise)
			bot.log_line("%s %s: box_rise %.2f, so the lead at most %.2f (864: the low camera's aim rises when close); aim_off %.2f" % [tag, cam[2], rise, lead_want, float(d2["p_off"])])
			bot.expect(float(d2["p_off"]) <= minf(4.0, float(d2["near"])) + 0.01, "%s %s: drawn, my aim_off at most 4 and under near (%.2f, near %.2f) (one client)" % [tag, cam[2], float(d2["p_off"]), float(d2["near"])])
			if lead_want >= 1.0:
				bot.expect(float(d2["p_off"]) >= 1.0, "%s %s: drawn, the lead shows (aim_off %.2f, at most %.2f here) (one client)" % [tag, cam[2], float(d2["p_off"]), lead_want])
			bot.expect(bool(d2["p_seen"]), "%s %s: drawn, my fill still on (one client)" % [tag, cam[2]])
	else:
		bot.log_line(tag + " 2: NOT TESTED: no bow and arrows in hand to draw (the lead comes only from a ranged draw; not a pass)")
	# 3. The companion heeling round H1: low camera, then the high one at 0.5 if the low hides nothing; the view's own turn as in play.
	Net.set("camera_turn", turn_was)
	await _fl_cam(bot, view, true, 0.0)
	var d3 := await _fl_heel(bot, view, rr, "3_heel_low")
	if d3.is_empty():
		await _fl_cam(bot, view, false, 0.5)
		d3 = await _fl_heel(bot, view, rr, "3_heel_high05")
	bot.expect(not d3.is_empty(), "%s 3 heel: she stood behind H1's wall from the camera (_companion_hidden) (one client)" % tag)
	if not d3.is_empty():
		bot.expect(bool(d3["w_seen"]) and bool(d3["w_rim"]), "%s 3 heel: her fill on (seen_through, her through rim) (one client)" % tag)
		bot.expect(float(d3["w_off"]) >= 0.0 and float(d3["w_off"]) <= float(d3["near"]), "%s 3 heel: her aim_off under near (%.2f, near %.2f) (one client)" % [tag, float(d3["w_off"]), float(d3["near"])])
	# 4. The 40-cell drag from case 1's spot: the view's own turn off again, back there by up to three walks, yaw 45.
	Net.set("camera_turn", false)
	if spot.x >= 0:
		for i in 3:
			if bot.cell() == spot:
				break
			await bot.walk_to(spot, 0, 25.0)
			await bot.settled()
			bot.log_line("%s 4: walk %d back to %s: at %s" % [tag, i + 1, spot, bot.cell()])
	await _fl_cam(bot, view, true, 0.0)
	await bot.seconds(1.5)
	var d4a := await _fl_read(bot, view, "4_before")
	view.set("_pan_home", false)
	view.set("pan", Vector3(40, 0, 0))
	await bot.seconds(0.5)
	var d4 := await _fl_read(bot, view, "4_pan40")
	await _lk_snap(bot, "fill_4_pan40", "panned 40 off: no ghost at the screen's edge")
	if bool(d4a["p_hidden"]):
		bot.expect(not bool(d4["p_seen"]) and not bool(d4["w_seen"]), "%s 4 pan 40: neither fill on (P %s, W %s) (one client)" % [tag, d4["p_seen"], d4["w_seen"]])
	else:
		bot.log_line("%s 4: NOT TESTED: not hidden before the pan at %s (yaw %s)" % [tag, bot.cell(), view.get("yaw")])
	view.set("pan", Vector3.ZERO)
	await bot.seconds(0.5)
	var d4b := await _fl_read(bot, view, "4_back")
	await _lk_snap(bot, "fill_4_back", "pan back at zero: my fill again")
	if bool(d4a["p_hidden"]):
		bot.expect(bool(d4b["p_seen"]) and bool(d4b["p_hidden"]), "%s 4 back: hidden and my fill on again (seen %s, hidden %s; before the pan seen %s) (one client)" % [tag, d4b["p_seen"], d4b["p_hidden"], d4a["p_seen"]])
	Net.set("camera_turn", turn_was)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d; stills %d (the client's SCRIPT ERROR count is in godot.log)" % [bot.server_lines("SCRIPT ERROR").size(), _look_n])


# --- lookossuary (dungeon 11-13: the Ossuary's lit way at the nearest zoom), joined -------------------------------------------

const OS_ARRIVE := Vector2i(50, 2)


## A cell from a torch row: Vector2i, [x, y], or a dictionary's "cell" / "at" / "tile".
func _os_cell(t: Variant) -> Vector2i:
	if t is Vector2i:
		return t
	if t is Vector2:
		return Vector2i(t)
	if t is Array and (t as Array).size() >= 2:
		return Vector2i(int(t[0]), int(t[1]))
	return _rs_cell(t)


## The yaw whose camera looks along [param way] (the camera's back is Vector2(1, 1) rotated by -yaw).
func _os_facing(way: Vector2) -> float:
	return fposmod(45.0 - rad_to_deg((-way).angle()), 360.0)


func _os_shot(bot: Node, view: Node, name: String, yaw: float, what: String) -> void:
	for key: String in ["yaw", "_yaw_step", "_ease_from", "_ease_to"]:
		view.set(key, yaw)
	view.set("_ease_t", 1.0)
	await bot.seconds(0.6)
	await _close_panels(bot)
	bot.log_line("VERIFY lookossuary %s: %s; at %s yaw %.0f; within 3: %s" % [name, what, bot.cell(), yaw, _rs_place_look(bot, bot.cell(), 3)])
	await _lk_snap(bot, "ossuary_" + name, what)


func _lookossuary(bot: Node) -> void:
	var tag := "VERIFY lookossuary"
	await bot.admin("hour 12")
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line(tag + " verdict: can't judge (no Client3D)")
		return
	bot.log_line(tag + " console: %s" % await bot.admin("regenerate now barrow_deep"))
	await bot.seconds(2.0)
	bot.log_line(tag + " console: %s" % await bot.admin("move Tourbot %d %d barrow_deep" % [OS_ARRIVE.x, OS_ARRIVE.y]))
	await bot.until(func() -> bool: return bot.zone() == "barrow_deep", 20.0)
	await bot.settled()
	await bot.seconds(1.5)
	var lvl: Array = bot.server_lines("[level] barrow_deep:")
	var last := str(lvl[-1]) if not lvl.is_empty() else ""
	var cells := int(last.get_slice("barrow_deep: ", 1).get_slice(" cells", 0)) if last != "" else -1
	var ents := int(last.get_slice("cells, ", 1).get_slice(" entities", 0)) if last != "" else -1
	# The [level] line may be the client's (Main prints it on a zone switch), so the client's own terrain and level too.
	var terr0: Variant = bot.main.get("_terrain")
	var floor_n: int = ((terr0 as Dictionary).get("floor", []) as Array).size() if terr0 is Dictionary and (terr0 as Dictionary).get("floor") is Array else ((terr0 as Dictionary).get("floor", {}) as Dictionary).size() if terr0 is Dictionary and (terr0 as Dictionary).get("floor") is Dictionary else -1
	var lv0: Variant = bot.main.get("level")
	var ent_n: int = ((lv0 as Dictionary).get("entities", []) as Array).size() if lv0 is Dictionary and (lv0 as Dictionary).get("entities") is Array else -1
	if cells < 0:
		cells = floor_n
	if ents < 0:
		ents = ent_n
	bot.log_line(tag + " my client: floor cells %d, level entities %d" % [floor_n, ent_n])
	bot.log_line(tag + " the level: %s (cells %d, entities %d); zone %s at %s" % ["\"%s\"" % last.strip_edges() if last != "" else "NO [level] barrow_deep LINE", cells, ents, bot.zone(), bot.cell()])
	if not bot.expect(bot.zone() == "barrow_deep" and cells > 715 and ents > 2, tag + ": a laid barrow_deep (over 715 cells and 2 entities) before any still"):
		return
	Net.set_camera_low(true, false)
	_look_zoom(bot, view)
	var terrain: Variant = bot.main.get("_terrain")
	var raw: Variant = (terrain as Dictionary).get("torches", []) if terrain is Dictionary else []
	var torches: Array = []
	if raw is Array:
		for t: Variant in raw:
			var c := _os_cell(t)
			if c.x >= 0:
				torches.append(c)
	# Pairs across the way: two torches about a row apart in y and 3 or more apart in x.
	var used: Dictionary = {}
	var mids: Array = []
	torches.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for i in torches.size():
		if used.has(i):
			continue
		for j in range(i + 1, torches.size()):
			if used.has(j):
				continue
			var a: Vector2i = torches[i]
			var b: Vector2i = torches[j]
			if absi(a.y - b.y) <= 2 and absi(a.x - b.x) >= 3:
				used[i] = true
				used[j] = true
				mids.append(Vector2i(roundi((a.x + b.x) / 2.0), roundi((a.y + b.y) / 2.0)))
				break
	mids.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return World.distance(a, OS_ARRIVE) < World.distance(b, OS_ARRIVE))
	bot.log_line(tag + " torches on my client: %d %s; pairs' midpoints (lit spots) %s" % [torches.size(), torches.slice(0, 30), mids])
	bot.expect(not mids.is_empty(), tag + ": torch pairs found on the client")
	var down := Vector2(mids[0] - OS_ARRIVE).normalized() if not mids.is_empty() and mids[0] != OS_ARRIVE else Vector2(0, 1)
	await _os_shot(bot, view, "arrival", _os_facing(down), "the arrival, facing down the way")
	var from: Vector2i = bot.cell()
	var n_spot := 0
	for m: Vector2i in mids:
		var way := Vector2(m - from)
		var steps := int(way.length() / 3.0)
		for k in range(1, steps):
			var c := from + Vector2i((way * (3.0 * k / way.length())).round())
			if World.is_walkable(c):
				await bot.walk_to(c, 1, 12.0)
				await _os_shot(bot, view, "way_%02d_%d_%d" % [n_spot, c.x, c.y], _os_facing(way), "between lit spots, facing down the way")
		await bot.walk_to(m, 1, 15.0)
		n_spot += 1
		for yaw: float in [0.0, 90.0, 180.0, 270.0]:
			await _os_shot(bot, view, "spot%02d_%d_%d_y%03d" % [n_spot, m.x, m.y, int(yaw)], yaw, "a lit spot (a torch pair's midpoint)")
		from = m
	if mids.size() >= 2:
		var on := Vector2(mids[-1] - mids[-2])
		await _os_shot(bot, view, "last_pair_to_hall", _os_facing(on), "the last pair, facing on toward the hall's door")
	bot.log_line(tag + " verdict (joined): server script errors %d; %d lit spots, %d stills" % [bot.server_lines("SCRIPT ERROR").size(), n_spot, _look_n])



# --- agnescol (ui 11-13: 802 amended (11), the person window after a long line), joined, 1536x864 ------------------------------

func _ac_rect(c: Variant) -> String:
	if not c is Control or not is_instance_valid(c):
		return "-"
	var r := (c as Control).get_global_rect()
	return "(%d, %d) %dx%d%s" % [r.position.x, r.position.y, r.size.x, r.size.y, "" if (c as Control).is_visible_in_tree() else " HIDDEN"]


## The window as it stands: logged, a still, and the expects. [param long_text] is a line that must be shown ("" for none).
func _ac_measure(bot: Node, who: String, take: int, long_text: String) -> void:
	var tag := "VERIFY agnescol"
	var bp: Node = bot.main.barter_panel
	var screen: Vector2 = bot.get_viewport().get_visible_rect().size
	var box: Variant = bp.get("_box")
	var title: Variant = bp.get("_title")
	var scroll: Variant = bp.get("_chat_scroll")
	var shown: Array = bp.call("chat_shown") if bp.has_method("chat_shown") else []
	var open: bool = bp.call("is_open")
	bot.log_line("%s %s click %d: the pack window shown %s; open panels %s" % [tag, who, take, bot.main.pack_panel.visible, _panels(bot)])
	bot.log_line("%s %s click %d (joined): open %s; screen %s; the box %s; the name %s \"%s\"; the chat %s (min height %s); the typing line %s; lines shown %s" % [tag, who, take, open,
		screen, _ac_rect(box), _ac_rect(title), (title as Label).text if title is Label else "-", _ac_rect(scroll),
		(scroll as Control).custom_minimum_size.y if scroll is Control else "-", _ac_rect(bp.get("_line")), shown])
	var still: String = await bot.still("agnescol_%s_click%d" % [who.to_lower(), take])
	_ac_stills += 1
	bot.log_line("%s %s click %d still: %s" % [tag, who, take, still])
	if not bot.expect(open and box is Control, "%s: %s's window open after click %d" % [tag, who, take]):
		return
	var br := (box as Control).get_global_rect()
	bot.expect(br.position.y >= 0.0, "%s: %s click %d, the window's top on screen (top %d)" % [tag, who, take, br.position.y])
	bot.expect(br.size.y <= screen.y * 0.5, "%s: %s click %d, the window under half the screen tall (%d of %d)" % [tag, who, take, br.size.y, screen.y])
	bot.expect(title is Label and (title as Label).text == who, "%s: %s click %d, the window is %s's (named \"%s\")" % [tag, who, take, who, (title as Label).text if title is Label else "-"])
	if title is Control:
		var tr := (title as Control).get_global_rect()
		bot.expect(tr.position.y >= 0.0 and (title as Control).is_visible_in_tree(), "%s: %s click %d, the name in view at the top (at %d)" % [tag, who, take, tr.position.y])
	if long_text != "":
		bot.expect(shown.any(func(l: Variant) -> bool: return long_text.left(30) in str(l)), "%s: %s click %d, her long line shown" % [tag, who, take])
	# ui's 802 amended (12): the reopen keeps the width.
	var units: float = br.size.x * 3840.0 / screen.x
	var line_c: Variant = bp.get("_say_row") if bp.get("_say_row") is Control else bp.get("_line")  # ui 11-14: the speech mark's row holds the field.
	var lw: float = (line_c as Control).get_global_rect().size.x if line_c is Control else -1.0
	var cw: float = (scroll as Control).get_global_rect().size.x if scroll is Control else -1.0
	bot.log_line("%s %s click %d (joined): the box %.0f px wide, %.0f of 3840 units; the typing line %.0f px, the chat %.0f px" % [tag, who, take, br.size.x, units, lw, cw])
	if take == 1:
		_ac_w[who] = br.size.x
	else:
		bot.expect(absf(br.size.x - float(_ac_w.get(who, -1.0))) <= 1.0, "%s: %s reopened, the box as wide as on the first open (%.0f px, first %.0f px)" % [tag, who, br.size.x, float(_ac_w.get(who, -1.0))])
		bot.expect(absf(units - 656.0) <= 8.0, "%s: %s reopened, the box 656 of 3840 units wide (%.0f)" % [tag, who, units])
		bot.expect(lw > 0.0 and absf(lw - cw) <= 2.0, "%s: %s reopened, the typing line as wide as the chat (%.0f px, chat %.0f px)" % [tag, who, lw, cw])
		if _ac_quiet:
			bot.expect(scroll is Control and (scroll as Control).is_visible_in_tree(), "%s: %s reopened quiet, the chat band shown (empty), as the mock (%s)" % [tag, who, _ac_rect(scroll)])
			bot.expect(shown.is_empty(), "%s: %s reopened, the chat empty (nothing said since; 802 clears on Close) %s" % [tag, who, shown])


# --- dock802 (ui 11-14: 802 amended (13), the townsperson's window docked at the foot, left of the pack), joined, 1536x864 ----------

## The window and the pack as they stand, in HUD units (3840 wide): logged; returned.
func _dk_read(bot: Node, label: String) -> Dictionary:
	var bp: Node = bot.main.barter_panel
	var screen: Rect2 = bot.get_viewport().get_visible_rect()
	var k := 3840.0 / screen.size.x
	var reserved := Rect2(Vector2(2128.0, 1056.0) + (screen.end * k - Vector2(3840.0, 2160.0)), Vector2(1672.0, 1064.0))
	var margin := float(UiTheme.constant("margin"))
	var box: Variant = bp.get("_box")
	var title: Variant = bp.get("_title")
	var scroll: Variant = bp.get("_chat_scroll")
	var close_c: Variant = bp.get("_close")
	var d := {"label": label, "open": bool(bp.call("is_open")), "trades": bool(bp.get("trades")), "talks": bool(bp.get("talks")),
		"pack": bool(bot.main.pack_panel.visible), "k": k, "screen_h": screen.size.y * k, "reserved": reserved, "margin": margin}
	if box is Control and (box as Control).is_visible_in_tree():
		var br := (box as Control).get_global_rect()
		d["box"] = Rect2(br.position * k, br.size * k)
		d["foot_gap"] = screen.size.y * k - (br.end.y * k)
		d["right_gap"] = reserved.position.x - br.end.x * k
	if title is Label:
		d["title"] = (title as Label).text
		d["title_face"] = str((title as Label).theme_type_variation)
		d["title_seen"] = (title as Label).is_visible_in_tree() and (title as Label).get_global_rect().position.y >= 0.0
	if scroll is Control:
		d["chat_shown"] = (scroll as Control).is_visible_in_tree()
		d["chat_h"] = (scroll as Control).get_global_rect().size.y * k
		d["chat_min"] = (scroll as Control).custom_minimum_size.y
	if close_c is Control:
		d["close_shown"] = (close_c as Control).is_visible_in_tree()
		var cr := (close_c as Control).get_global_rect()
		d["close"] = Rect2(cr.position * k, cr.size * k)
	var shown: Array = bp.call("chat_shown") if bp.has_method("chat_shown") else []
	d["lines"] = shown.size()
	bot.log_line("VERIFY dock802 %s (joined): %s; chat lines %s" % [label, d, shown.map(func(l: Variant) -> String: return str(l).left(60))])
	return d


## The rows every docked window keeps: one width, the foot on the margin, the right edge DOCK_GAP (24) left of the reserved rect.
func _dk_dock_rows(bot: Node, d: Dictionary, what: String) -> void:
	var tag := "VERIFY dock802"
	if not bot.expect(d.has("box"), "%s %s: the window drawn" % [tag, what]):
		return
	var b: Rect2 = d["box"]
	bot.expect(absf(b.size.x - 690.0) <= 2.0, "%s %s: 690 of 3840 units wide (ui-design's ruling: CHAT_WIDTH 600 and the glass's margins) (%.0f) (one client)" % [tag, what, b.size.x])
	bot.expect(absf(float(d["foot_gap"]) - float(d["margin"])) <= 4.0, "%s %s: its foot on the margin (%.0f from the foot, margin %.0f) (one client)" % [tag, what, float(d["foot_gap"]), float(d["margin"])])
	bot.expect(absf(float(d["right_gap"]) - 24.0) <= 4.0, "%s %s: its right edge 24 left of the pack's reserved rect (%.0f) (one client)" % [tag, what, float(d["right_gap"])])


## [param who] clicked from beside her, the window up (or 5 s); [param t0] returned through the dictionary with what was heard.
func _dk_click(bot: Node, who: String) -> Dictionary:
	var e: GridEntity = _find_person(bot, who)
	if e == null or not await _ac_beside(bot, e):
		bot.log_line("VERIFY dock802 %s: not seen or not reached" % who)
		return {}
	var t0: int = bot.now_msec()
	var pt: Vector2 = bot.call("screen_point", e.tile) if bot.has_method("screen_point") and bot.main.get("_client3d") != null and DisplayServer.get_name() != "headless" else Vector2.ZERO
	if is_nan(pt.x):
		# 935 amended (9): a cell behind the lens can't be clicked (look_dock802c, Agnes at (196,196)): the click's own talk message, logged as such.
		bot.log_line("VERIFY dock802 %s at %s has no point on the screen from %s: the talk sent as the click sends it" % [who, e.tile, bot.cell()])
		bot.main._talk_to(bot.me(), e)
	else:
		bot.click(e.tile)
	await bot.until(func() -> bool: return bot.main.barter_panel.is_open() and bot.main.barter_panel.get("_box") is Control and (bot.main.barter_panel.get("_box") as Control).is_visible_in_tree(), 5.0)
	await bot.seconds(1.5)
	var heard: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t0 and str(l["speaker"]) == who).map(func(l: Dictionary) -> String: return str(l["text"]))
	return {"t0": t0, "heard": heard}


func _dock802(bot: Node) -> void:
	var tag := "VERIFY dock802"
	await bot.admin("hour 11")
	bot.get_window().size = Vector2i(1536, 864)
	await bot.seconds(1.0)
	await bot.until(func() -> bool: return _find_person(bot, "Agnes") != null, 90.0)
	bot.main.pack_panel.shown = false
	await _ac_clear(bot)
	# (1) Agnes, twice.
	var c1 := await _dk_click(bot, "Agnes")
	var d1 := _dk_read(bot, "1 Agnes first click, heard %s" % [c1.get("heard", [])])
	var long_first: Array = (bot.main.barter_panel.call("chat_shown") as Array).filter(func(l: Variant) -> bool: return str(l).length() > 60)
	await bot.still("dock802_1_agnes_first")
	_dk_dock_rows(bot, d1, "1 Agnes first")
	bot.expect(bool(d1.get("chat_shown", false)) and int((bot.main.barter_panel.get_script() as Script).get_script_constant_map().get("CHAT_LINES", -1)) == 6, "%s 1: the chat band shown, six lines (%.0f units tall, min %s) (one client)" % [tag, float(d1.get("chat_h", -1.0)), d1.get("chat_min", "-")])
	bot.expect(str(d1.get("title", "")) == "Agnes" and str(d1.get("title_face", "")) == "Title", "%s 1: her name in the Title face (\"%s\", %s) (one client)" % [tag, d1.get("title", "-"), d1.get("title_face", "-")])
	var head_ok := d1.has("close") and d1.has("box") and bool(d1.get("close_shown", false)) and absf((d1["close"] as Rect2).end.x - (d1["box"] as Rect2).end.x) <= 64.0 and (d1["close"] as Rect2).position.y - (d1["box"] as Rect2).position.y <= 96.0
	bot.expect(head_ok, "%s 1: the close mark at the head's right end (%s in %s) (one client)" % [tag, d1.get("close", "-"), d1.get("box", "-")])
	await _ac_clear(bot)
	var c2 := await _dk_click(bot, "Agnes")
	var d2 := _dk_read(bot, "1 Agnes second click, heard %s" % [c2.get("heard", [])])
	await bot.still("dock802_1_agnes_again")
	bot.log_line("%s 1: said on the second click %s (a quiet reopen when empty)" % [tag, c2.get("heard", [])])
	bot.expect(d1.has("box") and d2.has("box") and (d1["box"] as Rect2).is_equal_approx(d2["box"]), "%s 1: the same box both times (%s, then %s) (one client)" % [tag, d1.get("box", "-"), d2.get("box", "-")])
	# (2) Her long line in the chat: the name in view, the box unmoved. Asked for: a line typed to her and sent.
	var typed: Variant = bot.main.barter_panel.get("_line")
	if typed is LineEdit:
		(typed as LineEdit).text = "Any news of the roads?"
		(typed as LineEdit).text_submitted.emit((typed as LineEdit).text)
		bot.log_line(tag + " 2: typed to her and sent: \"Any news of the roads?\"")
	await bot.until(func() -> bool: return (bot.main.barter_panel.call("chat_shown") as Array).any(func(l: Variant) -> bool: return str(l).length() > 60), 30.0)
	var d3 := _dk_read(bot, "2 a long line in the chat")
	await bot.still("dock802_2_long_line")
	var long_in: bool = (bot.main.barter_panel.call("chat_shown") as Array).any(func(l: Variant) -> bool: return str(l).length() > 60)
	bot.log_line("%s 2: on the first open her long lines %s; after the typed line, one over 60 now %s" % [tag, long_first.map(func(l: Variant) -> String: return str(l).left(100)), long_in])
	if not long_first.is_empty():
		# Her opening line was long: the first open is the long-line case; its box is the quiet reopen's (no line).
		bot.expect(bool(d1.get("title_seen", false)), "%s 2: a long line said (%d chars), her name still in view (one client)" % [tag, str(long_first[0]).length()])
		bot.expect(d1.has("box") and d2.has("box") and (d1["box"] as Rect2).is_equal_approx(d2["box"]), "%s 2: with the long line the window is the quiet reopen's rect, neither grown nor moved (%s, quiet %s) (one client)" % [tag, d1.get("box", "-"), d2.get("box", "-")])
	if long_in:
		bot.expect(bool(d3.get("title_seen", false)), "%s 2: a long reply, her name still in view (one client)" % tag)
		bot.expect(d3.has("box") and (d3["box"] as Rect2).is_equal_approx(d1["box"]), "%s 2: the window neither grows nor moves (%s, first %s) (one client)" % [tag, d3.get("box", "-"), d1.get("box", "-")])
	if long_first.is_empty() and not long_in:
		bot.log_line(tag + " 2: NOT TESTED: no line over 60 characters in her chat, on the first open or in 30 s after a typed line")
	# (3) A bare-shelf trader: the plain window, the pack not opened.
	bot.expect(not bool(d1.get("trades", true)) and not bool(d1.get("pack", true)), "%s 3: Agnes (bare shelf) opens as the plain window, the pack not opened by her (trades %s, pack %s) (one client)" % [tag, d1.get("trades", "-"), d1.get("pack", "-")])
	# (5a) Esc closes: a real key through the GUI (the typing line has the focus), not Main._unhandled_input directly.
	for pressed: bool in [true, false]:
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.physical_keycode = KEY_ESCAPE
		esc.pressed = pressed
		Input.parse_input_event(esc)
		await bot.frames(2)
	var focus_o: Control = bot.get_viewport().gui_get_focus_owner()
	bot.log_line("%s 5 Esc sent as a real key: the focus on %s; open after %s" % [tag, focus_o.get_path() if focus_o != null else "none", bot.main.barter_panel.is_open()])
	await bot.seconds(0.6)
	bot.expect(not bot.main.barter_panel.is_open(), "%s 5: Esc (a real key) closes the window (one client)" % tag)
	# (4) Snagfin stocked: a sword in my pack, so she buys.
	bot.log_line("%s 4 give: %s" % [tag, await bot.admin("give Tourbot sword")])
	await bot.until(func() -> bool: return _find_person(bot, "Snagfin") != null, 60.0)
	for pre_open: bool in [false, true]:
		await _ac_clear(bot)
		bot.main.pack_panel.shown = pre_open
		await bot.seconds(0.5)
		var lab := "4 Snagfin, the pack %s before" % ("open" if pre_open else "shut")
		await _dk_click(bot, "Snagfin")
		await bot.seconds(0.5)
		var d4 := _dk_read(bot, lab)
		var sheet: Variant = bot.main.barter_panel.get("sheet")
		bot.log_line("%s %s: her sheet %s" % [tag, lab, JSON.stringify(sheet).left(300) if sheet != null else "-"])
		await bot.still("dock802_4_snagfin_pack_%s" % ("open" if pre_open else "shut"))
		bot.expect(bool(d4.get("trades", false)) and bool(d4.get("pack", false)), "%s %s: her trade with the pack beside it (trades %s, pack %s) (one client)" % [tag, lab, d4.get("trades", "-"), d4.get("pack", "-")])
		_dk_dock_rows(bot, d4, lab)
		if d4.has("box"):
			bot.expect((d4["box"] as Rect2).end.x < (d4["reserved"] as Rect2).position.x, "%s %s: a gap between the window and the pack (one client)" % [tag, lab])
		# Her goods and the Buy above the chat, the typing line last (ui: the column is _line's parent).
		var bpn: Node = bot.main.barter_panel
		var line_n: Variant = bpn.get("_say_row") if bpn.get("_say_row") is Control else bpn.get("_line")  # ui 11-14: the mark and the field, the column's last.
		var grid_n: Variant = bpn.get("_grid")
		var foot_n: Variant = bpn.get("_foot_row")
		var chat_n: Variant = bpn.get("_chat_scroll")
		if line_n is Node and grid_n is Node and foot_n is Node and chat_n is Node:
			var column: Node = (line_n as Node).get_parent()
			var order := "grid %d (shown %s), Buy row %d (shown %s), chat %d, typing line %d of %d" % [(grid_n as Node).get_index(), (grid_n as CanvasItem).is_visible_in_tree(),
				(foot_n as Node).get_index(), (foot_n as CanvasItem).is_visible_in_tree(), (chat_n as Node).get_index(), (line_n as Node).get_index(), column.get_child_count()]
			bot.log_line("%s %s: the column %s" % [tag, lab, order])
			bot.expect((grid_n as Node).get_parent() == column and (grid_n as Node).get_index() < (chat_n as Node).get_index() and (foot_n as Node).get_index() < (chat_n as Node).get_index(),
				"%s %s: her goods and the Buy above the chat (%s) (one client)" % [tag, lab, order])
			bot.expect((line_n as Node).get_index() == column.get_child_count() - 1, "%s %s: the typing line last (%s) (one client)" % [tag, lab, order])
		else:
			bot.log_line("%s %s: the column's nodes not all found (_line %s, _grid %s, _foot_row %s, _chat_scroll %s)" % [tag, lab, line_n != null, grid_n != null, foot_n != null, chat_n != null])
	# The pack open, a plain person: it stays open.
	await _ac_clear(bot)
	bot.main.pack_panel.shown = true
	await bot.seconds(0.5)
	await _dk_click(bot, "Agnes")
	var d5 := _dk_read(bot, "4 Agnes with the pack open")
	await bot.still("dock802_4_agnes_pack_open")
	bot.expect(bool(d5.get("open", false)) and bool(d5.get("pack", false)), "%s 4: an open pack stays open when I talk to a plain person (one client)" % tag)
	# (5b) A real click on the close mark: closes, and does not walk me.
	var close_c: Variant = bot.main.barter_panel.get("_close")
	if close_c is Control and (close_c as Control).is_visible_in_tree():
		var vp: Viewport = bot.get_viewport()
		var at: Vector2 = vp.get_final_transform() * (close_c as Control).get_global_rect().get_center()
		var cell0: Vector2i = bot.cell()
		for pressed: bool in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = pressed
			ev.position = at
			ev.global_position = at
			Input.parse_input_event(ev)
			await bot.frames(2)
		await bot.seconds(1.5)
		var fr: Dictionary = bot.main.get("_free") if bot.main.get("_free") is Dictionary else {}
		var route: Array = fr.get("path", []) as Array
		bot.log_line("%s 5 the close mark clicked at window %s: open %s; me %s -> %s; my route %d cells" % [tag, at, bot.main.barter_panel.is_open(), cell0, bot.cell(), route.size()])
		await bot.still("dock802_5_after_close_mark")
		bot.expect(not bot.main.barter_panel.is_open(), "%s 5: a click on the close mark closes the window (one client)" % tag)
		bot.expect(bot.cell() == cell0 and route.is_empty(), "%s 5: the click on the close mark does not walk me (%s -> %s, route %d) (one client)" % [tag, cell0, bot.cell(), route.size()])
	else:
		bot.expect(false, tag + " 5: the close mark shown to click")
	await _close_panels(bot)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


# --- packwin (ui 11-14: 787 amended (6)'s bullet, the pack window clause by clause), joined, 1536x864 ------------------------------

## A real key through the viewport (press and release), as a player's.
func _pw_key(bot: Node, code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await bot.frames(2)


## A real left click at [param c]'s centre (through the viewport's final transform).
func _pw_click_control(bot: Node, c: Control) -> Vector2:
	var at: Vector2 = bot.get_viewport().get_final_transform() * c.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		Input.parse_input_event(ev)
		await bot.frames(2)
	return at


## The pack window read, clause by clause; [param label] names the open.
func _pw_read(bot: Node, label: String, satchel_worn: bool) -> void:
	var tag := "VERIFY packwin %s" % label
	var pp: Control = bot.main.pack_panel
	var sheet: Variant = pp.get("sheet")
	var prow: Variant = pp.get("_player_row")
	var ptitle: Variant = pp.get("_player_title")
	var close_c: Variant = pp.get("_close")
	if not bot.expect(pp.is_visible_in_tree() and sheet is Control and prow is Control, "%s: the pack window open (by the I key) (one client)" % tag):
		return
	var sh := sheet as Control
	var me: Player = bot.me()
	# (1) One window: the gear left of the pack, the pack 3 x 4, no figure.
	var pack_grid: GridContainer = null
	for ch: Node in (prow as Node).get_children():
		if ch is GridContainer and pack_grid == null:
			pack_grid = ch
	var kids: Array = sh.get_children().map(func(c: Node) -> String: return "%s:%s" % [c.get_class(), c.name])
	bot.log_line("%s (joined): the window %s (%s); the sheet %s, its children %s; the pack's grid %s columns, %d squares" % [tag, _ac_rect(pp), pp.get_class(),
		_ac_rect(sh), kids, pack_grid.columns if pack_grid != null else -1, pack_grid.get_child_count() if pack_grid != null else -1])
	bot.expect(sh.is_ancestor_of(pack_grid) == false and pp.is_ancestor_of(sh) and pp.is_ancestor_of(prow as Node), "%s 1: the gear and the pack in one window (one client)" % tag)
	bot.expect(sh.get_global_rect().end.x <= (prow as Control).get_global_rect().position.x + 1.0, "%s 1: the gear on the left, the pack on the right (one client)" % tag)
	bot.expect(pack_grid != null and pack_grid.columns == 4 and pack_grid.get_child_count() == 12, "%s 1: the pack three rows of four (one client)" % tag)
	bot.expect(sh.get_child_count() == 3, "%s 1: no body figure (the sheet holds its title, its grid and the load row only: %s) (one client)" % [tag, kids])
	# (2) The gear grid, four a line; each empty worn square's picture faint.
	var gear: Variant = sh.get("grid")
	var boxes: Dictionary = sh.get("boxes") if sh.get("boxes") is Dictionary else {}
	var empties: Array = []
	var wrong: Array = []
	for i: int in boxes.keys():
		var box: Control = boxes[i]
		if not box.visible:
			continue
		var item := str(me.slots[i]) if i < me.slots.size() else ""
		var faint: bool = box.call("empty_shown") if box.has_method("empty_shown") else false
		if item.is_empty():
			empties.append("%d %s" % [i, faint])
			if not faint:
				wrong.append("%d empty, no faint picture" % i)
		elif faint:
			wrong.append("%d holds %s yet shows the faint picture" % [i, item])
	bot.log_line("%s (joined): worn %s; empty squares (faint shown) %s" % [tag, boxes.keys().map(func(i: int) -> String: return "%d=%s" % [i, me.slots[i] if i < me.slots.size() else "-"]), empties])
	bot.expect(gear is GridContainer and (gear as GridContainer).columns == 4, "%s 2: the gear a plain grid, four a line (one client)" % tag)
	bot.expect(not empties.is_empty() and wrong.is_empty(), "%s 2: each empty worn square shows its faint picture, a filled one not (%d empty; wrong %s) (one client)" % [tag, empties.size(), wrong])
	# (3) Gear and Pack in the Title face.
	var gt: Variant = sh.get("title")
	bot.expect(gt is Label and (gt as Label).text == "Gear" and str((gt as Label).theme_type_variation) == "Title", "%s 3: \"Gear\" in the Title face (\"%s\", %s) (one client)" % [tag, (gt as Label).text if gt is Label else "-", (gt as Label).theme_type_variation if gt is Label else "-"])
	bot.expect(ptitle is Label and (ptitle as Label).text == "Pack" and str((ptitle as Label).theme_type_variation) == "Title", "%s 3: \"Pack\" in the Title face (\"%s\") (one client)" % [tag, (ptitle as Label).text if ptitle is Label else "-"])
	# (4) Load left of the weight bar.
	var lw: Variant = sh.get("load_word")
	var lb: Variant = sh.get("load_bar")
	bot.expect(lw is Label and (lw as Label).text == "Load" and (lw as Label).is_visible_in_tree() and lb is Control and (lw as Control).get_global_rect().end.x <= (lb as Control).get_global_rect().position.x + 1.0,
		"%s 4: \"Load\" left of the weight bar (%s, the bar %s) (one client)" % [tag, _ac_rect(lw), _ac_rect(lb)])
	# (5) The close mark at the head's right end, the gold chip left of it on its row.
	var gold_box: Variant = bot.main.shop_panel.get("_gold_box") if bot.main.get("shop_panel") != null else null
	if close_c is Control and ptitle is Control:
		var cr := (close_c as Control).get_global_rect()
		var head_r := ((ptitle as Control).get_parent() as Control).get_global_rect()
		bot.log_line("%s (joined): the close mark %s; the pack head %s; the gold chip %s" % [tag, _ac_rect(close_c), head_r, _ac_rect(gold_box)])
		bot.expect((close_c as Control).is_visible_in_tree() and absf(cr.end.x - head_r.end.x) <= 2.0, "%s 5: the close mark at the title row's right end (one client)" % tag)
		if gold_box is Control and (gold_box as Control).is_visible_in_tree():
			var gr := (gold_box as Control).get_global_rect()
			bot.expect(gr.end.x <= cr.position.x + 1.0 and gr.position.y < cr.end.y and gr.end.y > cr.position.y, "%s 5: the gold chip left of the close mark, on its row (one client)" % tag)
		else:
			bot.expect(false, "%s 5: the gold chip shown (one client)" % tag)
	# (6) The satchel's square.
	var bag_box: Variant = boxes.get(Items.BAG)
	var shown_cells := 0
	if gear is GridContainer:
		for c: Node in (gear as Node).get_children():
			if (c as CanvasItem).visible:
				shown_cells += 1
	bot.log_line("%s (joined): the satchel's square shown %s; the gear grid's shown squares %d (11 places)" % [tag, (bag_box as CanvasItem).visible if bag_box is CanvasItem else "-", shown_cells])
	if satchel_worn:
		bot.expect(bag_box is CanvasItem and (bag_box as CanvasItem).visible, "%s 6: a satchel worn, its square shown (one client)" % tag)
	else:
		bot.expect(bag_box is CanvasItem and not (bag_box as CanvasItem).visible and shown_cells == 10, "%s 6: no satchel worn, its square absent (the third line two cells; %d shown) (one client)" % [tag, shown_cells])


func _packwin(bot: Node) -> void:
	var tag := "VERIFY packwin"
	await bot.admin("hour 11")
	bot.get_window().size = Vector2i(1536, 864)
	await bot.seconds(1.0)
	await _close_panels(bot)
	bot.main.pack_panel.shown = false
	await bot.seconds(0.5)
	var bag_i := int(Items.BAG)
	# Open 1: as I come (nothing worn in the satchel's place).
	await _pw_key(bot, KEY_I)
	await bot.seconds(1.0)
	await _pw_read(bot, "1 bare", false)
	await bot.still("packwin_1_bare")
	# (5) A real click on the close mark: closes, no walk.
	var close_c: Variant = bot.main.pack_panel.get("_close")
	if close_c is Control:
		var cell0: Vector2i = bot.cell()
		var at := await _pw_click_control(bot, close_c as Control)
		await bot.seconds(1.5)
		var fr: Dictionary = bot.main.get("_free") if bot.main.get("_free") is Dictionary else {}
		var route: Array = fr.get("path", []) as Array
		bot.log_line("%s 5 the close mark clicked at window %s: the pack shown %s; me %s -> %s; route %d" % [tag, at, bot.main.pack_panel.visible, cell0, bot.cell(), route.size()])
		bot.expect(not bot.main.pack_panel.visible, "%s 5: a click on the close mark closes the pack (one client)" % tag)
		bot.expect(bot.cell() == cell0 and route.is_empty(), "%s 5: the click on the close mark does not walk me (%s -> %s, route %d) (one client)" % [tag, cell0, bot.cell(), route.size()])
	# Open 2: carrying a few things.
	for line: String in ["give Tourbot ration 2", "give Tourbot arrows 3", "give Tourbot sword"]:
		bot.log_line("%s give: %s" % [tag, await bot.admin(line)])
	await bot.seconds(1.0)
	await _pw_key(bot, KEY_I)
	await bot.seconds(1.0)
	await _pw_read(bot, "2 carrying", false)
	await bot.still("packwin_2_carrying")
	await _pw_key(bot, KEY_I)
	await bot.seconds(0.5)
	# Open 3: a satchel worn.
	bot.log_line("%s give: %s" % [tag, await bot.admin("give Tourbot satchel")])
	await bot.seconds(1.0)
	var from := Array(bot.me().slots).find("satchel")
	if from >= 0 and from != bag_i:
		World.command(bot.me(), "equip", {"slot": from})
		await bot.until(func() -> bool: return bot.me().slots.size() > bag_i and str(bot.me().slots[bag_i]) == "satchel", 4.0)
	bot.log_line("%s satchel: in slot %d of the bag's %d (%s)" % [tag, Array(bot.me().slots).find("satchel"), bag_i, bot.me().slots[bag_i] if bot.me().slots.size() > bag_i else "-"])
	await _pw_key(bot, KEY_I)
	await bot.seconds(1.0)
	if bot.me().slots.size() > bag_i and str(bot.me().slots[bag_i]) == "satchel":
		await _pw_read(bot, "3 satchel worn", true)
	else:
		bot.log_line(tag + " 6 worn: NOT TESTED: the satchel could not be worn (no satchel given, or equip refused)")
	await bot.still("packwin_3_satchel")
	await _close_panels(bot)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


var _ac_w: Dictionary = {}
var _ac_quiet := false
var _ac_stills := 0


## No window open: the person window closed outright, the rest by Esc.
func _ac_clear(bot: Node) -> void:
	var bp: Node = bot.main.barter_panel
	if bp.call("is_open"):
		bp.call("close")
		await bot.seconds(0.4)
	await _close_panels(bot)


## Beside [param e] (a free walkable cell next to her, never her own tile: walking onto a person's tile is a click on her).
func _ac_beside(bot: Node, e: GridEntity) -> bool:
	for attempt in 4:
		if not is_instance_valid(e):
			return false
		if World.distance(e.tile, bot.cell()) <= 2:
			return true
		var best := Vector2i(-1, -1)
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var c: Vector2i = e.tile + d
			var crowded: bool = bot.seen().any(func(o: GridEntity) -> bool: return o is Resident and o != e and is_instance_valid(o) and World.distance(o.tile, c) <= 1)
			if World.is_walkable(c) and World.get_entity_at(c) == null and not (crowded and attempt < 2) and (best.x < 0 or World.distance(c, bot.cell()) < World.distance(best, bot.cell())):
				best = c
		if best.x < 0:
			await bot.seconds(1.5)
			continue
		await bot.walk_to(best, 0, 25.0)
		await bot.until(func() -> bool: return is_instance_valid(e) and World.distance(e.tile, bot.cell()) <= 2, 3.0)
	return is_instance_valid(e) and World.distance(e.tile, bot.cell()) <= 2


func _ac_one(bot: Node, who: String) -> void:
	var tag := "VERIFY agnescol"
	await bot.until(func() -> bool: return _find_person(bot, who) != null, 90.0)
	var e: GridEntity = _find_person(bot, who)
	if not bot.expect(e != null, "%s: %s seen (by name)" % [tag, who]):
		return
	var said_before: Array = bot.heard.filter(func(l: Dictionary) -> bool: return str(l["speaker"]) == who).map(func(l: Dictionary) -> String: return str(l["text"]))
	bot.log_line("%s %s: %s at %s, me at %s; heard from her before any click of mine: %s" % [tag, who, e.name, e.tile, bot.cell(), said_before])
	for take: int in [1, 2]:
		await _ac_clear(bot)
		var right := false
		var t0: int = bot.now_msec()
		for attempt in 3:
			if not await _ac_beside(bot, e):
				bot.log_line("%s %s click %d: not within 2 of her (she at %s, me at %s)" % [tag, who, take, e.tile if is_instance_valid(e) else "-", bot.cell()])
				continue
			bot.log_line("%s %s click %d try %d: she at %s, me at %s (%d cells)" % [tag, who, take, attempt + 1, e.tile, bot.cell(), World.distance(e.tile, bot.cell())])
			var aim: Vector2i = e.tile
			var on_cell: Variant = World.get_entity_at(aim)
			var agnes: GridEntity = _find_person(bot, "Agnes")
			bot.click(aim)
			await bot.until(func() -> bool: return bot.main.barter_panel.is_open(), 5.0)
			var title: Variant = bot.main.barter_panel.get("_title")
			right = bot.main.barter_panel.is_open() and title is Label and (title as Label).text == who
			if right:
				break
			var held: Variant = bot.main.barter_panel.get("person")
			bot.log_line("%s %s click %d try %d (joined): the window opened is titled \"%s\", not hers; it holds %s; the clicked cell %s held %s at the click; Agnes at %s; the box %s, the chat %s (min height %s); open %s" % [
				tag, who, take, attempt + 1, (title as Label).text if title is Label else "-",
				"%s (%s)" % [(held as Node).name, held.get("person")] if held is Node and is_instance_valid(held) else str(held),
				aim, "%s (%s)" % [(on_cell as Node).name, (on_cell as Node).get("person")] if on_cell is Node and is_instance_valid(on_cell) else "nobody",
				agnes.tile if agnes != null else "-", _ac_rect(bot.main.barter_panel.get("_box")), _ac_rect(bot.main.barter_panel.get("_chat_scroll")),
				(bot.main.barter_panel.get("_chat_scroll") as Control).custom_minimum_size.y if bot.main.barter_panel.get("_chat_scroll") is Control else "-", bot.main.barter_panel.is_open()])
			await bot.still("agnescol_%s_wrong%d_%d" % [who.to_lower(), take, attempt + 1])
			await _ac_clear(bot)
		var long_line := ""
		if who == "Agnes":
			await bot.until(func() -> bool: return bot.heard.any(func(l: Dictionary) -> bool: return str(l["speaker"]) == who and int(l["msec"]) >= t0 and str(l["text"]).length() > 60), 8.0)
			for l: Dictionary in bot.heard:
				if str(l["speaker"]) == who and str(l["text"]).length() > 60:
					long_line = str(l["text"])
			if take == 1:
				bot.log_line("%s: her rumour (a long line) said after my click: %s (a note, not a row: 802 amended (12)'s check clicks her with nothing new to say)" % [tag,
					bot.heard.any(func(l: Dictionary) -> bool: return str(l["speaker"]) == who and int(l["msec"]) >= t0 and str(l["text"]).length() > 60)])
		await bot.seconds(1.2)
		var since: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t0 and str(l["speaker"]) == who)
		_ac_quiet = since.is_empty()
		bot.log_line("%s %s click %d heard since: %s" % [tag, who, take, bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t0).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], l["text"]])])
		await _ac_measure(bot, who, take, long_line if take == 1 else "")


func _agnescol(bot: Node) -> void:
	var tag := "VERIFY agnescol"
	await bot.admin("hour 11")
	bot.get_window().size = Vector2i(1536, 864)
	await bot.seconds(1.0)
	bot.log_line(tag + " window %s, viewport %s" % [bot.get_window().size, bot.get_viewport().get_visible_rect().size])
	for who: String in ["Agnes", "Snagfin"]:
		await _ac_one(bot, who)
	await _close_panels(bot)
	bot.log_line(tag + " verdict (joined): server script errors %d; %d stills" % [bot.server_lines("SCRIPT ERROR").size(), _ac_stills])



# --- lookplate (ui-design 11-13: 865 amended (2), the plate with its head), joined, the nearest zoom ---------------------------------

## Each shown plate's body: [ename, clip, list (FOLLOW, HOLD, LOW or -), plate px over the head, plate px over its stand, shift m,
## in frame]. Read off Client3D._plates as the HUD last drew them (never name_plates() itself: it eases).
func _pt_bodies(bot: Node) -> Array:
	var out: Array = []
	var view: Node = bot.main.get("_client3d")
	var cam: Camera3D = bot.get_viewport().get_camera_3d()
	if view == null or cam == null:
		return out
	var puppets: Dictionary = view.get("_puppets") if view.get("_puppets") is Dictionary else {}
	# Constants are no properties: read off the script.
	var consts: Dictionary = (view.get_script() as Script).get_script_constant_map() if view.get_script() != null else {}
	var lift: float = float(consts.get("NAME_LIFT", 0.0))
	var follow: Array = consts.get("PLATE_FOLLOW_CLIPS", [])
	var hold: Array = consts.get("PLATE_HOLD_CLIPS", [])
	var low: Array = consts.get("PLATE_LOW_CLIPS", [])
	var plates: Array = view.get("_plates") if view.get("_plates") is Array else []
	for row: Variant in plates:
		if not row is Dictionary:
			continue
		var id := int((row as Dictionary).get("key", 0))
		var puppet: Node3D = puppets.get(id) as Node3D
		if puppet == null or not is_instance_valid(puppet):
			continue
		var clip := ""
		if puppet.has_meta("rig"):
			var rig: Object = puppet.get_meta("rig")
			if rig != null and rig.has_method("playing"):
				clip = str(rig.call("playing"))
		var head_y := NAN
		var sk: Array = puppet.find_children("*", "Skeleton3D", true, false)
		if not sk.is_empty():
			var skel := sk[0] as Skeleton3D
			var b := skel.find_bone("Head")
			if b >= 0:
				var hp: Vector3 = skel.global_transform * skel.get_bone_global_pose(b).origin
				head_y = cam.unproject_position(hp).y
		var label := puppet.get_node_or_null("Name") as Label3D
		var stand_y: float = cam.unproject_position(label.global_position - Vector3.UP * lift).y if label != null else NAN
		var at: Vector2 = (row as Dictionary).get("at", Vector2(-1, -1))
		var shift: Vector3 = (row as Dictionary).get("shift", Vector3.ZERO)
		var vs: Vector2 = bot.get_viewport().get_visible_rect().size
		out.append([str(puppet.get_meta("entity_name", puppet.name)), clip, "FOLLOW" if clip in follow else ("HOLD" if clip in hold else ("LOW" if clip in low else "-")),
			head_y - at.y, stand_y - at.y, snappedf(shift.y, 0.01), at.x >= 0 and at.x <= vs.x and at.y >= 0 and at.y <= vs.y])
	return out


func _pt_line(b: Array) -> String:
	return "%s clip %s (%s): plate %.0f px over the head, %.0f px over its stand, shift %.2f m%s" % [b[0], b[1] if b[1] != "" else "-", b[2], b[3], b[4], b[5], "" if b[6] else " (off frame)"]


## A still now, labelled with [param case], and each plate's body in it logged.
func _pt_snap(bot: Node, case: String, n: int) -> void:
	var view: Node = bot.main.get("_client3d")
	var z0: Variant = view.get("zoom") if view != null else null
	if view != null:
		var consts: Dictionary = (view.get_script() as Script).get_script_constant_map()
		var nearest: float = float(consts.get("LOW_ZOOM_MIN", 0.4)) if bool(Net.get("camera_low")) else float(consts.get("ZOOM_MIN", 0.5))
		if absf(float(z0) - nearest) > 0.01:
			view.set("_zoom_to", nearest)
			view.set("zoom", nearest)
			await bot.frames(2)
	var bodies := _pt_bodies(bot)
	var name := "plate_%s_%d" % [case, n]
	await _lk_snap(bot, name, "case %s; zoom %s (was %s), low camera %s" % [case, view.get("zoom") if view != null else "-", z0, Net.get("camera_low")])
	for b: Array in bodies:
		bot.log_line("VERIFY lookplate %s %s (joined): %s" % [name, case, _pt_line(b)])


## Up to [param most] s, every 0.1 s: a body whose clip [param want] accepts, in frame, shot (up to [param shots] stills, 0.4 s apart).
func _pt_wait(bot: Node, case: String, want: Callable, most: float, shots := 3) -> int:
	var t0: int = bot.now_msec()
	var n := 0
	var last := -10000
	var seen: Dictionary = {}
	while bot.now_msec() - t0 < int(most * 1000.0) and n < shots:
		for b: Array in _pt_bodies(bot):
			seen[b[1]] = true
			if b[6] and want.call(str(b[1])) and bot.now_msec() - last >= 400:
				n += 1
				last = bot.now_msec()
				await _pt_snap(bot, case, n)
				break
		await bot.seconds(0.1)
	bot.log_line("VERIFY lookplate %s: %d stills in %.0f s; clips seen %s" % [case, n, (bot.now_msec() - t0) / 1000.0, seen.keys()])
	return n


const PT_KNELT: Array[String] = ["Kneel_Work", "Fixing_Kneeling", "Crouch_Idle", "PickUp_Kneeling"]


## Every case at once for up to [param most] s: [param cases] {case: Callable(clip) -> bool}; [param got] counts stills per case
## (at most [param per] each, 0.4 s apart per case). Ends early when every case has its stills.
func _pt_watch(bot: Node, cases: Dictionary, got: Dictionary, most: float, per := 2) -> void:
	var t0: int = bot.now_msec()
	var last: Dictionary = {}
	var seen: Dictionary = {}
	while bot.now_msec() - t0 < int(most * 1000.0):
		if cases.keys().all(func(k: String) -> bool: return int(got.get(k, 0)) >= per):
			break
		var shot := false
		for b: Array in _pt_bodies(bot):
			seen[b[1]] = true
			if not b[6]:
				continue
			for k: String in cases:
				if int(got.get(k, 0)) < per and (cases[k] as Callable).call(str(b[1])) and bot.now_msec() - int(last.get(k, -10000)) >= 400:
					got[k] = int(got.get(k, 0)) + 1
					last[k] = bot.now_msec()
					await _pt_snap(bot, k, int(got[k]))
					if k == "kneeler":
						_pt_probe(bot, "still plate_kneeler_%d" % int(got[k]), cases[k])  # ui-design 11-13: every skeleton, the [ROW] one, with each kneeler still
					shot = true
					break
			if shot:
				break
		await bot.seconds(0.1)
	bot.log_line("VERIFY lookplate watch %s: %.0f s; stills so far %s; clips seen %s" % [cases.keys(), (bot.now_msec() - t0) / 1000.0, got, seen.keys()])


func _lookplate(bot: Node) -> void:
	var tag := "VERIFY lookplate"
	var got: Dictionary = {}
	var walk := func(c: String) -> bool: return c.begins_with("Walk") or c.begins_with("Jog") or c.begins_with("Run")
	var sit := func(c: String) -> bool: return c.begins_with("Sitting")
	var knelt := func(c: String) -> bool: return c in PT_KNELT
	var tired := func(c: String) -> bool: return c == "Idle_Tired"
	# Umbrage's square mid-morning: the townsfolk at their spots (sat, knelt, walking).
	await bot.admin("hour 11")
	var spot := _lk_run(3)
	await _pl_go(bot, spot["at"] if not spot.is_empty() else SQUARE + Vector2i(0, 6))
	await _lk_cam(bot, NAN, true)
	await _pt_watch(bot, {"walker": walk, "sitter": sit, "kneeler": knelt, "tired": tired}, got, 60.0)
	# Me as the walker: six cells on, my own plate in each still.
	if int(got.get("walker", 0)) < 2 and not spot.is_empty():
		bot.walk_to(spot["at"] + (spot["way"] as Vector2i) * 3, 0, 8.0)
		await _pt_watch(bot, {"walker": walk}, got, 4.0)
	# Me tired: hurt under a third and standing (Idle_Tired); my companion kneels to bind me.
	await bot.seconds(1.0)
	bot.log_line("%s console: %s" % [tag, await bot.admin("hp Tourbot %d" % maxi(1, int(int(bot.me().get("max_hp")) * 0.2)))])
	await _pt_watch(bot, {"tired": tired, "kneeler": knelt}, got, 25.0)
	await bot.admin("hp Tourbot %d" % int(bot.me().get("max_hp")))
	# Sitters, if the square gave none: the Mughouse at noon, then evening.
	for hour: int in [12, 19]:
		if int(got.get("sitter", 0)) >= 2:
			break
		await bot.admin("hour %d" % hour)
		if bot.zone() != "umbrage_tavern":
			bot.log_line("%s console: %s" % [tag, await bot.admin("zone move Tourbot umbrage_tavern")])
			await bot.until(func() -> bool: return bot.zone() == "umbrage_tavern", 20.0)
			await bot.seconds(2.0)
			await _lk_cam(bot, NAN, true)
		await _pt_watch(bot, {"sitter": sit, "walker": walk}, got, 45.0)
	# The forest camp trader asleep on his bedroll (campbed's C1, 00:30); shot 1.5 s after his Sleep clip is first seen.
	await bot.admin("hour 0.5")
	bot.log_line("%s console: %s" % [tag, await bot.admin("move Tourbot 150 38 forest")])
	if await bot.until(func() -> bool: return bot.zone() == "forest", 20.0):
		await bot.seconds(3.0)
		await _lk_cam(bot, NAN, true)
		var sleep := func(c: String) -> bool: return "Sleep" in c or c == "Lie"
		await bot.until(func() -> bool: return _pt_bodies(bot).any(func(b: Array) -> bool: return sleep.call(str(b[1]))), 20.0)
		await bot.seconds(1.5)
		await _pt_watch(bot, {"sleeper": sleep}, got, 20.0)
	bot.log_line(tag + " verdict (joined): server script errors %d; stills per case %s" % [bot.server_lines("SCRIPT ERROR").size(), got])


## The plate's skeleton for each shown body whose clip [param want] accepts: one line each (ui-design's kneel probe).
func _pt_probe(bot: Node, label: String, want: Callable) -> int:
	var view: Node = bot.main.get("_client3d")
	if view == null:
		return 0
	var puppets: Dictionary = view.get("_puppets") if view.get("_puppets") is Dictionary else {}
	var rows: Dictionary = view.get("_plate_rows") if view.get("_plate_rows") is Dictionary else {}
	var n := 0
	for id: Variant in rows:
		var puppet: Node3D = puppets.get(id) as Node3D
		if puppet == null or not is_instance_valid(puppet) or not puppet.has_meta("rig"):
			continue
		var rig: Object = puppet.get_meta("rig")
		var clip := str(rig.call("playing")) if rig != null and rig.has_method("playing") else ""
		if not want.call(clip):
			continue
		n += 1
		var row: Dictionary = rows[id]
		var held := int(row.get("skeleton", 0))
		var skels: Array = puppet.find_children("*", "Skeleton3D", true, false)
		var sk_list: Array = skels.map(func(k: Node) -> String: return "%s%s" % [str(puppet.get_path_to(k)), " [ROW]" if k.get_instance_id() == held else ""])
		var skel := instance_from_id(held) as Skeleton3D if held != 0 else null
		var bone := int(row.get("bone", -1))
		var idle: Vector3 = row.get("idle", Vector3.ZERO)
		var head_local := NAN
		var head_world := NAN
		var drop_world := NAN
		if skel != null and bone >= 0:
			var hp: Vector3 = skel.get_bone_global_pose(bone).origin
			head_local = hp.y
			head_world = (skel.global_transform * hp).y
			drop_world = head_world - (skel.global_transform * idle).y
		var player: AnimationPlayer = rig.get("player") as AnimationPlayer if rig != null else null
		var top := -INF
		for m: Node in puppet.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.is_visible_in_tree():
				var box: AABB = mi.global_transform * mi.get_aabb()
				top = maxf(top, box.end.y)
		var other: Array = []
		for k: Node in skels:
			var ks := k as Skeleton3D
			var kb := ks.find_bone("Head")
			if kb >= 0:
				other.append("%s Head world y %.2f" % [k.name, (ks.global_transform * ks.get_bone_global_pose(kb)).origin.y])
		bot.log_line("VERIFY lookplate PROBE %s %s (joined): clip %s, base %s; player %s at %.2f s of %s; skeletons %s; the row's Head pose y %.3f, idle y %.3f, drop %.3f (skeleton space), world drop %.3f; Head world y %.2f, meshes' top %.2f, puppet y %.2f; each skeleton's Head %s; shift %s; upper clip %s, upper blend %s" % [
			label, str(puppet.get_meta("entity_name", puppet.name)), clip, rig.call("base_clip") if rig.has_method("base_clip") else "-",
			player.current_animation if player != null else "-", player.current_animation_position if player != null and player.is_playing() else -1.0,
			player.current_animation_length if player != null and player.is_playing() else -1.0, sk_list, head_local, idle.y, idle.y - head_local if not is_nan(head_local) else NAN,
			-drop_world, head_world, top, puppet.global_position.y, other, row.get("shift", "-"), rig.call("upper_clip") if rig.has_method("upper_clip") else "-",
			(rig.get("tree") as AnimationTree).get("parameters/upper/blend_amount") if rig.get("tree") is AnimationTree else "-"])
	return n


# --- draugrwall (combat 11-13: 603 amended (9), the draugr's spin into a wall), joined, --test-foe=draugr --test-hp ------------------

func _dw_foe(bot: Node) -> GridEntity:
	var best: GridEntity = null
	for e: GridEntity in bot.seen():
		if is_instance_valid(e) and e.spawned and int(e.hp) > 0 and not e is Player and not e is Companion and not e is Resident \
				and (e is Draugr or "raugr" in str(e.name) or "raugr" in str(e.get("kind")) or str(e.name).begins_with("Foe")):
			if best == null or World.distance(e.tile, bot.cell()) < World.distance(best.tile, bot.cell()):
				best = e
	return best


## A cell to stand on: walkable and free, the cell south of it no floor (the wall), the cell north of it walkable (for him); near [param near].
func _dw_spot(near: Vector2i, avoid: Vector2i) -> Vector2i:
	for rr in range(0, 14):
		for dx in range(-rr, rr + 1):
			for dy in range(-rr, rr + 1):
				if maxi(absi(dx), absi(dy)) != rr:
					continue
				var c: Vector2i = near + Vector2i(dx, dy)
				if c == avoid or not World.is_walkable(c) or World.get_entity_at(c) != null:
					continue
				if World.is_walkable(c + Vector2i(0, 1)) or not World.is_walkable(c + Vector2i(0, -1)):
					continue
				return c
	return Vector2i(-1, -1)


func _dw_line(bot: Node) -> Array:
	return bot.server_lines("push: Draugr")


## One take: up to [param tries] tries to line him up north of me with the wall behind, two blows, the tell taken standing.
func _dw_take(bot: Node, kit: String, tries: int) -> void:
	var tag := "VERIFY draugrwall"
	for attempt in tries:
		var me: Player = bot.me()
		var foe := _dw_foe(bot)
		if me == null or foe == null:
			bot.log_line("%s %s try %d: me %s, the draugr %s" % [tag, kit, attempt + 1, me != null, foe != null])
			await bot.seconds(2.0)
			continue
		# Back on his seat, peaceable: provoked again.
		if bool(foe.get("peaceable")):
			await _dw_provoke(bot, foe, "%s try %d" % [kit, attempt + 1])
			await bot.seconds(5.0)  # Time to rise and come.
			bot.log_line("VERIFY draugrwall %s try %d: 5 s after the provoke he is at %s, stamina %s of %s, backing_off %s, peaceable %s" % [kit, attempt + 1, foe.tile,
				foe.get("stamina"), foe.get("max_stamina"), foe.get("backing_off"), foe.get("peaceable")])
			continue
		# Lined up: him at my (x, y-1), the wall at my (x, y+1).
		if not (foe.tile == me.tile + Vector2i(0, -1) and not World.is_walkable(me.tile + Vector2i(0, 1))):
			var want := foe.tile + Vector2i(0, 1)
			if not (World.is_walkable(want) and not World.is_walkable(want + Vector2i(0, 1)) and (World.get_entity_at(want) == null or World.get_entity_at(want) == me)):
				want = Vector2i(-1, -1)  # Not a wall cell under him: I hold mine and he comes.
			bot.log_line("%s %s try %d: me at %s, the draugr at %s; to %s" % [tag, kit, attempt + 1, me.tile, foe.tile, want])
			if want.x >= 0:
				await bot.walk_to(want, 0, 10.0)
			await bot.seconds(0.6)
			continue
		await bot.admin("hp Tourbot 20")
		await bot.seconds(0.3)
		var pushes0: int = _dw_line(bot).size()
		var hurt0: int = bot.server_lines("hurt").size()
		var at_me: Vector2i = me.tile
		var at_him: Vector2i = foe.tile
		var hp0 := int(me.hp)
		bot.log_line("%s %s try %d (joined): lined up, me at %s, the draugr at %s, the wall at %s (floor %s); my hp %d, my stamina %s of %s, my mass %s, my armour slot %s; his stamina %s of %s" % [
			tag, kit, attempt + 1, at_me, at_him, at_me + Vector2i(0, 1), World.is_walkable(at_me + Vector2i(0, 1)), hp0, me.get("stamina"), me.get("max_stamina"),
			me.get("mass"), _dw_armour(bot), foe.get("stamina"), foe.get("max_stamina")])
		# Two blows inside 3 s, then stand.
		bot.click(foe.tile)
		await bot.seconds(1.1)
		if is_instance_valid(foe):
			bot.click(foe.tile)
		await bot.seconds(0.4)
		bot.main.set("_pick_grid", Vector2(-1000, -1000))
		var hp_min := hp0
		var t0: int = bot.now_msec()
		while bot.now_msec() - t0 < 5000 and _dw_line(bot).size() == pushes0:
			if bot.me() != null:
				hp_min = mini(hp_min, int(bot.me().hp))
			await bot.frames(1)
		var pushed: bool = _dw_line(bot).size() > pushes0
		await bot.seconds(0.9)
		var me2: Player = bot.me()
		var hp1 := int(me2.hp) if me2 != null else -1
		var after: Vector2i = me2.tile if me2 != null else Vector2i(-1, -1)
		await _lk_snap(bot, "draugrwall_%s_%d" % [kit, attempt + 1], "after the spin")
		var lines: Array = _dw_line(bot).slice(pushes0)
		bot.log_line("%s %s try %d (joined): spin %s; me %s -> %s (%d cells); hp %d -> %d (least seen %d before the push); server %s; hurt %s" % [tag, kit, attempt + 1,
			"SEEN" if pushed else "none in 5 s", at_me, after, World.distance(at_me, after), hp0, hp1, hp_min, lines, bot.server_lines("hurt").slice(hurt0).slice(0, 4)])
		if not pushed:
			await bot.seconds(3.0)
			continue
		var want_left := 3 if kit == "bare" else 5
		bot.expect(lines.any(func(l: String) -> bool: return "stopped_by=wall" in l), "%s %s: the wall stops his push (stopped_by=wall) (one client)" % [tag, kit])
		# The spin's own cost: the hurt lines on the push's tick.
		var tick_m := RegEx.create_from_string("^\\[tick (\\d+)\\]").search(str(lines[0]) if not lines.is_empty() else "")
		var push_tick := tick_m.get_string(1) if tick_m != null else "?"
		var cost := 0
		var other: Array = []
		var loses := RegEx.create_from_string("loses (\\d+) to")
		for h: String in bot.server_lines("hurt").slice(hurt0):
			var m := loses.search(h)
			if h.begins_with("[tick %s]" % push_tick) and m != null:
				cost += int(m.get_string(1))
			else:
				other.append(h.left(120))
		bot.log_line("%s %s (joined): the spin's own cost on tick %s: %d (20 - %d = %d); hp %d -> %d; other blows since the top-up %s" % [tag, kit, push_tick, cost, cost, 20 - cost, hp0, hp1, other])
		bot.expect(cost == 17 if kit == "bare" else (cost == 14 or cost == 15), "%s %s: the spin and the wall cost %s of a rested 20 (%d) (one client)" % [tag, kit, "17, 3 left (Jeff's pin)" if kit == "bare" else "14 to 15, 5 to 6 left (combat: impact 6 or 7 on a rounding edge)", cost])
		return
	bot.expect(false, "%s %s: his spin into the wall seen in %d tries" % [tag, kit, tries])


## He sits peaceable on his seat till provoked (a click only talks): his deal's ":refuse" taken, as a player does ("He laughs, and
## rises to strike."); if none is offered, one click on him (a strike provokes). Logged till he is not peaceable.
func _dw_provoke(bot: Node, foe: GridEntity, label: String) -> void:
	if not Net.message_received.is_connected(_ba_msg):
		Net.message_received.connect(_ba_msg)
	var offers := await _ba_ask(bot, foe)
	var refuse: Dictionary = {}
	for o: Variant in offers:
		if o is Dictionary and str((o as Dictionary).get("id", "")).ends_with(":refuse"):
			refuse = o
	var t0: int = bot.now_msec()
	if not refuse.is_empty():
		World.command(bot.me(), "offer", {"id": str(refuse.get("id")), "gold": 0})
	else:
		await bot.click(foe.tile)
	await bot.until(func() -> bool: return is_instance_valid(foe) and not bool(foe.get("peaceable")), 6.0)
	bot.log_line("VERIFY draugrwall provoked %s (joined): he at %s; his offers %s; %s; told %s; heard %s; peaceable now %s" % [label, foe.tile if is_instance_valid(foe) else "-",
		offers.map(func(o: Dictionary) -> String: return "%s [%s]" % [o.get("title"), o.get("id")]), ("refused " + str(refuse.get("title"))) if not refuse.is_empty() else "no refuse offered: clicked him",
		bot.told_since(t0).map(func(l: Dictionary) -> String: return str(l["text"])),
		bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t0).map(func(l: Dictionary) -> String: return str(l["text"]).left(100)), foe.get("peaceable") if is_instance_valid(foe) else "-"])


## His hall line as I hear it since [param t0]: the first line holding "Hall", or "".
## His deal window as my screen has it: shown, and its first texts.
func _bb_deal(bot: Node) -> Dictionary:
	var panel: Variant = bot.main.get("deal_panel")
	if not panel is Control or not is_instance_valid(panel):
		return {"shown": false, "texts": []}
	var c := panel as Control
	return {"shown": c.is_visible_in_tree(), "texts": (bot.texts(c) as Array).slice(0, 4).map(func(t: String) -> String: return t.left(60))}


## The deal window at the dock (ui_test _test_deal_window's reading) and the speaker's bubble anchor clear of it; a still for voice.
func _bb_dock(bot: Node, tag: String, who: String, speaker: GridEntity, still_name: String) -> void:
	var panel: Variant = bot.main.get("deal_panel")
	if not panel is Control or not (panel as Control).is_visible_in_tree():
		bot.expect(false, "%s: %s's window open at the dock (it isn't open) (one client)" % [tag, who])
		return
	var dock := (panel as Control).get_global_rect()
	var screen: Rect2 = bot.get_viewport().get_visible_rect()
	# By name, so the section parses on a build before 629 amended (3) (its reserved_rect is new there).
	var pack_script: GDScript = load("res://render/pack_panel.gd")
	var has_rect := pack_script != null and pack_script.get_script_method_list().any(func(m: Dictionary) -> bool: return str(m["name"]) == "reserved_rect")
	var reserved: Rect2 = pack_script.call("reserved_rect", screen) if has_rect else Rect2()
	var gap := float((load("res://render/barter_panel.gd") as GDScript).get_script_constant_map().get("DOCK_GAP", 0))
	if not has_rect:
		bot.log_line("%s %s: no PackPanel.reserved_rect on this build (before 629 amended (3)); the dock row NOT TESTED" % [tag, who])
		await bot.still(still_name)
		return
	var foot := float(UiTheme.constant("margin"))
	var view: Node = bot.main.get("_client3d")
	var anchor: Variant = view.call("bubble_anchor", speaker.get_instance_id()) if view != null and is_instance_valid(speaker) else null
	bot.log_line("%s %s's window (joined): dock %s; screen %s; the pack's reserved rect %s (DOCK_GAP %s, foot margin %s); his bubble anchor %s; camera %s m; reads %s" % [tag, who, dock, screen.size, reserved, gap, foot,
		anchor, _dh_cam_m(bot), (bot.texts(panel) as Array).slice(0, 4).map(func(t: String) -> String: return t.left(60))])
	await bot.still(still_name)
	# voice 11-14: the pack open beside the window, so "left of the pack" is shown, not only measured.
	var pack_was: bool = bool(bot.main.pack_panel.shown)
	bot.main.pack_panel.shown = true
	await bot.seconds(0.6)
	var dock_p := (panel as Control).get_global_rect()
	var pack_rect: Rect2 = (bot.main.pack_panel as Control).get_global_rect() if bot.main.pack_panel is Control else Rect2()
	bot.log_line("%s %s's window with the pack open (joined): window shown %s, dock %s; the pack %s" % [tag, who, (panel as Control).is_visible_in_tree(), dock_p, pack_rect])
	await bot.still(still_name + "_pack")
	bot.expect((panel as Control).is_visible_in_tree() and absf(dock_p.end.x - (reserved.position.x - gap)) < 2.0, "%s: %s's window stays at its dock with the pack open beside it (right edge %.0f) (one client)" % [tag, who, dock_p.end.x])
	bot.main.pack_panel.shown = pack_was
	await bot.seconds(0.4)
	bot.expect(absf(dock.end.x - (reserved.position.x - gap)) < 2.0 and absf(dock.end.y - (screen.end.y - foot)) < 2.0 and not dock.intersects(reserved),
		"%s: %s's window at the foot of the screen, left of the pack (right edge %.0f, want %.0f; foot %.0f, want %.0f; clear of the pack %s) (one client)" % [tag, who, dock.end.x, reserved.position.x - gap, dock.end.y, screen.end.y - foot, not dock.intersects(reserved)])
	if anchor is Vector2:
		bot.expect(not dock.has_point(anchor), "%s: %s's speech bubble points outside his window (anchor %s) (one client)" % [tag, who, anchor])
	else:
		bot.log_line("%s %s: his bubble anchor not on screen (%s), the bubble row not judged" % [tag, who, anchor])


func _bossbar(bot: Node, window_row := false) -> void:
	var tag := "VERIFY bossbar"
	await bot.admin("hour 12")
	# ui's dock take: the knight's window first, in the upper barrow, at its dock (his quest marked done so he deals).
	if window_row and await _k2_go(bot, "barrow"):
		bot.log_line(tag + " console: %s" % await bot.admin("mark Tourbot barrow_quest"))
		await bot.seconds(2.0)
		var kn: GridEntity = bot.find("AstralKnight")
		if kn != null:
			await bot.walk_to(kn.tile, 2, 40.0)
			await bot.click(kn.tile)
			await bot.seconds(2.5)
			await _bb_dock(bot, tag, "the knight", kn, "bossbar_w0_knight_window")
			bot.press("close")
			await bot.seconds(1.0)
		else:
			bot.log_line(tag + " no knight in the barrow (the knight's window NOT TESTED)")
	# The circle's way in: the dead seal his Hall (666) until struck down.
	await _ci_go(bot, Vector2i(49, 6), "barrow_deep")
	await _ci_dead(bot)
	if not await _ci_go(bot, CI_THRONE + Vector2i(0, -6), "barrow_deep"):
		bot.log_line(tag + " the deep walk stopped at %s: the dead again, then the walk again" % bot.cell())
		await _ci_dead(bot)
		await _ci_go(bot, CI_THRONE + Vector2i(0, -6), "barrow_deep")
	var seen0 := _dw_foe(bot)
	if seen0 != null:
		await bot.walk_to(seen0.tile, 3, 30.0)
	await bot.seconds(3.0)
	bot.log_line("%s in his Hall? at %s in %s, %d from his seat %s" % [tag, bot.cell(), bot.zone(), World.distance(bot.cell(), CI_THRONE), CI_THRONE])
	if not bot.expect(seen0 != null, tag + ": the draugr seen from his Hall (the tour's own way in)"):
		return
	var foe := _dw_foe(bot)
	var bar0 := _ci_bar(bot)
	bot.log_line("%s seated (joined): bar %s; the draugr %s" % [tag, bar0, ("%s peaceable %s resting %s gone %s" % [foe.tile, foe.get("peaceable"), (foe as Draugr).resting(), foe.get("gone")]) if foe is Draugr else "NOT seen"])
	await bot.still("bossbar_0_seated")
	var up := bar0
	if not bool(bar0["shown"]) and foe != null:
		await _dw_provoke(bot, foe, "bossbar")
		await bot.admin("hp Tourbot 20")
		await bot.seconds(2.0)
		up = _ci_bar(bot)
		bot.log_line("%s provoked (joined): bar %s; the draugr at %s" % [tag, up, foe.tile if is_instance_valid(foe) else "-"])
		await bot.still("bossbar_1_up")
	bot.expect(bool(up["shown"]), "%s: the boss bar is up while he stands against me, before the rest (one client)" % tag)
	await bot.admin("hp Tourbot 20")
	# His deal window up before the rest (ui's dock take: it closes when he no longer holds it).
	var deal0 := _bb_deal(bot)
	if window_row and not bool(deal0["shown"]) and is_instance_valid(foe):
		await bot.click(foe.tile)
		await bot.seconds(2.0)
		deal0 = _bb_deal(bot)
	bot.log_line("%s his deal window before the rest (joined): %s" % [tag, deal0])
	if window_row:
		bot.expect(bool(deal0["shown"]), "%s: his deal window open before the rest (the precondition) (one client)" % tag)
		if bool(deal0["shown"]) and is_instance_valid(foe):
			await _bb_dock(bot, tag, "the draugr", foe, "bossbar_w1_draugr_window")
	bot.log_line("%s rest: %s" % [tag, await bot.admin("rest draugr")])
	await bot.seconds(2.0)
	var bar2 := _ci_bar(bot)
	bot.log_line("%s after the rest (joined): bar %s; the draugr %s" % [tag, bar2, ("%s resting %s gone %s" % [foe.tile, (foe as Draugr).resting(), foe.get("gone")]) if is_instance_valid(foe) and foe is Draugr else "gone from my client"])
	await bot.still("bossbar_2_rested")
	bot.expect(bool(bar2["there"]) and not bool(bar2["shown"]), "%s: the boss bar leaves the screen once he rests (one client)" % tag)
	var deal2 := _bb_deal(bot)
	bot.log_line("%s his deal window after the rest (joined): %s" % [tag, deal2])
	if window_row:
		bot.expect(bool(deal0["shown"]) and not bool(deal2["shown"]), "%s: his deal window closes once he rests (one client)" % tag)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


func _dh_line(bot: Node, t0: int) -> String:
	for l: Dictionary in bot.heard:
		if int(l["msec"]) >= t0 and "Hall" in str(l["text"]):
			return "%s: %s" % [l["speaker"], l["text"]]
	return ""


## The camera's distance from my body, in metres (-1 headless): every close look names it (coordinator 11-14).
func _dh_cam_m(bot: Node) -> float:
	var view: Node = bot.main.get("_client3d")
	if view == null or bot.me() == null:
		return -1.0
	var pup := _fl_puppet(view, bot.me())
	var cam: Variant = view.get("_camera")
	return snappedf((cam as Node3D).global_position.distance_to(pup.global_position), 0.1) if cam is Node3D and pup != null else -1.0


func _drhall(bot: Node) -> void:
	var n := _vb_bot(bot)
	var two := bool(bot.get("_two_bots"))
	var me_name := "Tourbot" if n == 1 else "Tourbot2"
	var tag := "VERIFY drhall bot%d" % n
	if n == 1:
		await bot.admin("hour 12")
		if two and not await bot.wait_mark("joined2", 180.0):
			bot.expect(false, tag + ": bot 2 joined")
			return
	else:
		bot.mark("joined2")
		if not await bot.wait_mark("b1_in", 240.0):
			return
	var t0: int = bot.now_msec()
	# The dead seal his Hall (666): a console move there lands at the mouth. In the circle's way; bot 2 after bot 1, the dead down.
	if n == 1:
		await _ci_go(bot, Vector2i(49, 6), "barrow_deep")
		t0 = bot.now_msec()
		await _ci_dead(bot)
		if not await _ci_go(bot, CI_THRONE + Vector2i(0, -6), "barrow_deep"):
			bot.log_line(tag + " the deep walk stopped at %s: the dead again, then the walk again" % bot.cell())
			await _ci_dead(bot)
			await _ci_go(bot, CI_THRONE + Vector2i(0, -6), "barrow_deep")
	else:
		bot.log_line("%s console: %s" % [tag, await bot.admin("move %s 50 6 barrow_deep" % me_name)])
		await bot.until(func() -> bool: return bot.zone() == "barrow_deep" and bot.me() != null, 30.0)
		await bot.settled()
		t0 = bot.now_msec()
		await _ci_go(bot, CI_THRONE + Vector2i(1, -6), "barrow_deep")
	bot.log_line("%s in his Hall? at %s in %s, %d from his seat %s; camera %s m" % [tag, bot.cell(), bot.zone(), World.distance(bot.cell(), CI_THRONE), CI_THRONE, _dh_cam_m(bot)])
	var got: bool = await bot.until(func() -> bool: return not _dh_line(bot, t0).is_empty(), 30.0)
	var line := _dh_line(bot, t0)
	await _lk_snap(bot, "drhall_line_bot%d" % n, "his hall line as heard: %s" % line)
	bot.log_line("%s (joined): in %s at %s; his hall line %s; on screen %s; all heard since %s" % [tag, bot.zone(), bot.cell(), line if got else "NOT heard in 30 s",
		bot.texts().filter(func(t: String) -> bool: return "Hall" in t).map(func(t: String) -> String: return t.left(120)),
		bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t0).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], str(l["text"]).left(100)])])
	bot.expect(got and ("%s?" % me_name) in line or (got and me_name in line and not "Player" in line), "%s: his hall line names me by my plate's name, %s (one client)" % [tag, me_name])
	bot.expect(got and not RegEx.create_from_string("Player\\d").search(line), "%s: no \"Player<n>\" in his hall line (one client)" % tag)
	if not two:
		bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())
		return
	if n == 1:
		bot.mark("b1_in")
		if not await bot.wait_mark("b2_in", 180.0):
			return
		var foe := _dw_foe(bot)
		if foe != null:
			await _dw_provoke(bot, foe, "drhall")
		bot.mark("refused")
		await bot.wait_mark("heard2", 30.0)
	else:
		bot.mark("b2_in")
		if not await bot.wait_mark("refused", 90.0):
			return
		var t1: int = bot.now_msec() - 3000
		await bot.seconds(6.0)
		var told: Array = bot.told_since(t1).map(func(l: Dictionary) -> String: return str(l["text"]))
		var heard: Array = bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= t1).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], l["text"]])
		await _lk_snap(bot, "drhall_refused_bot2", "Tourbot refused the draugr: what Tourbot2 sees")
		bot.log_line("%s (joined, two clients): after Tourbot's refusal, told %s; heard %s; on screen %s" % [tag, told, heard,
			bot.texts().filter(func(t: String) -> bool: return "refuse" in t.to_lower()).map(func(t: String) -> String: return t.left(120))])
		bot.expect(told.any(func(t: String) -> bool: return "Tourbot refuses the draugr" in t) or bot.texts().any(func(t: String) -> bool: return "Tourbot refuses the draugr" in t),
			"%s: \"Tourbot refuses the draugr...\" reaches the other player (two clients)" % tag)
		bot.mark("heard2")
	bot.log_line(tag + " verdict (joined, two clients): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


func _dw_armour(bot: Node) -> String:
	var me: Player = bot.me()
	if me == null:
		return "-"
	var slots: Array = Array(me.get("slots"))
	var i: int = Items.ARMOUR
	return str(slots[i]) if i >= 0 and i < slots.size() else "(slot %s of %s)" % [i, slots]


func _draugrwall(bot: Node, kits: Array = ["bare", "plate"]) -> void:
	var tag := "VERIFY draugrwall"
	await bot.admin("hour 12")
	# Combat's setup is barrow_deep's: row 77, the wall south of his seat (49,75).
	if bot.zone() != "barrow_deep":
		bot.log_line("%s console: %s" % [tag, await bot.admin("move Tourbot 50 77 barrow_deep")])
		await bot.until(func() -> bool: return bot.zone() == "barrow_deep", 20.0)
		await bot.settled()
		await bot.seconds(2.0)
	bot.log_line("%s in %s at %s" % [tag, bot.zone(), bot.cell()])
	# A sword in my right hand.
	if str(bot.me().slots[Items.RIGHT_HAND]) != "sword":
		var have := _slot_of(bot, "sword")
		if have < 0:
			bot.log_line("%s give: %s" % [tag, await bot.admin("give Tourbot sword")])
			await bot.seconds(1.0)
			have = _slot_of(bot, "sword")
		if have >= 0 and have != Items.RIGHT_HAND:
			World.command(bot.me(), "equip", {"slot": have})  # The pack's double-click (World.try_equip).
			await bot.until(func() -> bool: return str(bot.me().slots[Items.RIGHT_HAND]) == "sword", 4.0)
	bot.log_line("%s my hands: right %s, left %s" % [tag, bot.me().slots[Items.RIGHT_HAND], bot.me().slots[Items.LEFT_HAND]])
	await bot.until(func() -> bool: return _dw_foe(bot) != null, 30.0)
	var foe := _dw_foe(bot)
	# Row 77 nearest his seat first.
	var seat_spot := Vector2i(-1, -1)
	for x: int in [48, 50, 47, 51, 46, 52, 45, 53, 54]:
		var c := Vector2i(x, 77)
		if seat_spot.x < 0 and World.is_walkable(c) and not World.is_walkable(c + Vector2i(0, 1)) and (World.get_entity_at(c) == null or World.get_entity_at(c) == bot.me()):
			seat_spot = c
	if seat_spot.x >= 0:
		await bot.walk_to(seat_spot, 0, 15.0)
		await bot.settled()
	bot.log_line("%s on row 77 at %s (wanted %s); he at %s, peaceable %s, resting %s" % [tag, bot.cell(), seat_spot, foe.tile if foe != null else "-",
		foe.get("peaceable") if foe != null else "-", (foe as Draugr).resting() if foe is Draugr else "-"])
	# Provoked as a player does: his deal refused.
	if foe != null and bool(foe.get("peaceable")):
		await _dw_provoke(bot, foe, "start")
	bot.log_line("%s the draugr %s at %s (kind %s), me at %s; my armour slot %s" % [tag, foe.name if foe != null else "-", foe.tile if foe != null else "-", foe.get("kind") if foe != null else "-", bot.cell(), _dw_armour(bot)])
	# Combat's setup: row 77, x 45..54 but not 49, him straight north at (x, 76).
	var spot := Vector2i(-1, -1)
	for x: int in range(45, 55):
		var c := Vector2i(x, 77)
		if x == 49 or not World.is_walkable(c) or World.get_entity_at(c) != null:
			continue
		if spot.x < 0 or (foe != null and World.distance(c, foe.tile) < World.distance(spot, foe.tile)):
			spot = c
	if spot.x < 0:
		spot = _dw_spot(bot.cell(), foe.tile if foe != null else Vector2i(-1, -1))
	bot.log_line("%s first spot %s (row 77's: %s; the cell south of it floor %s)" % [tag, spot, spot.y == 77, World.is_walkable(spot + Vector2i(0, 1))])
	if spot.x >= 0:
		await bot.walk_to(spot, 0, 20.0)
	if "bare" in kits:
		await _dw_take(bot, "bare", 10)
	if not "plate" in kits:
		bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())
		return
	# He is spent after a spin and backs off to his seat: up to 90 s for his breath back before the plate take.
	if "bare" in kits:
		var t0: int = bot.now_msec()
		await bot.until(func() -> bool: return _dw_foe(bot) != null and float(_dw_foe(bot).get("stamina")) >= 0.9 * float(_dw_foe(bot).get("max_stamina")), 90.0)
		var f2 := _dw_foe(bot)
		bot.log_line("%s his breath back after %.0f s: stamina %s of %s, at %s" % [tag, (bot.now_msec() - t0) / 1000.0, f2.get("stamina") if f2 != null else "-", f2.get("max_stamina") if f2 != null else "-", f2.tile if f2 != null else "-"])
	# In plate: plate_armour in the armour slot.
	bot.log_line("%s give: %s" % [tag, await bot.admin("give Tourbot plate_armour")])
	await bot.seconds(1.0)
	var slots: Array = Array(bot.me().get("slots"))
	var at := slots.find("plate_armour")
	if at >= 0:
		World.command(bot.me(), "equip", {"slot": at})
		await bot.seconds(1.0)
	bot.log_line("%s plate: the armour slot %s, my mass %s" % [tag, _dw_armour(bot), bot.me().get("mass")])
	await bot.seconds(4.0)
	await _dw_take(bot, "plate", 10)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


# --- knight2 (Jeff 11-13 17:57 on v0.1.214: two of Sir Athelstan in the crypt), joined ------------------------------------------

## The knights my client holds here and the bodies drawn with a knight's plate; a still when more than one. The count.
func _k2_count(bot: Node, label: String) -> int:
	var tag := "VERIFY knight2"
	var knights: Array = []
	for e: GridEntity in bot.seen():
		if e is AstralKnight or "astral" in str(e.get("kind")).to_lower():
			knights.append("%s at %s (label \"%s\", spawned %s, id %d)" % [e.name, e.tile, bot.label(e), e.spawned, e.get_instance_id()])
	# Each knight's own body (Client3D._puppets by his entity id) and its plate: the generation's knight has his own name (saturn: "Sir Leofric
	# the Silent"), so a plate is never matched by its words.
	var drawn: Array = []
	var view: Node = bot.main.get("_client3d")
	var pups: Dictionary = view.get("_puppets") if view != null and view.get("_puppets") is Dictionary else {}
	for e: GridEntity in bot.seen():
		if e is AstralKnight:
			var pk: Node3D = pups.get(e.get_instance_id()) as Node3D
			# The plates are the HUD's rows (ui-design: name_plates(), keyed by the puppet's instance id, with "text"), not a Label3D.
			var rows: Array = Array(view.call("name_plates")) if view != null and view.has_method("name_plates") else (Array(view.get("_plates")) if view != null and view.get("_plates") != null else [])
			var mine: Array = rows.filter(func(row: Variant) -> bool: return row is Dictionary and pk != null and int((row as Dictionary).get("key", -1)) in [pk.get_instance_id(), e.get_instance_id()])
			drawn.append("%s: body %s at %s shown %s, plate %s" % [e.name, pk.name if pk != null else "NONE", Vector2(pk.global_position.x, pk.global_position.z) if pk != null else "-", pk.is_visible_in_tree() if pk != null else false,
				"%d row(s) %s" % [mine.size(), mine.map(func(row: Dictionary) -> String: return "\"%s\" at %s" % [row.get("text", "?"), row.get("at", "?")])] if not mine.is_empty() else "none (of %d plate rows)" % rows.size()])
	bot.log_line("VERIFY knight2 %s: Client3D %s; each knight's body %s" % [label, "present" if view != null else "ABSENT (headless draws none)", drawn])
	if view != null and view.has_method("name_plates"):
		bot.log_line("VERIFY knight2 %s: the plates shown here (ui-design: whose names show indoors) %s" % [label, Array(view.call("name_plates")).map(func(row: Variant) -> String: return str((row as Dictionary).get("text", "?")) if row is Dictionary else str(row))])
	drawn = []
	if view != null:
		for c: Node in view.get_children():
			var plate := c.get_node_or_null("Name") as Label3D
			if c is Node3D and plate != null and ("Athelstan" in plate.text or "knight" in plate.text.to_lower()):
				drawn.append("%s [%s] \"%s\" at (%.1f, %.1f) shown %s" % [c.name, c.get_meta("entity_name", "-"), plate.text, (c as Node3D).global_position.x, (c as Node3D).global_position.z, (c as Node3D).is_visible_in_tree()])
	bot.log_line("%s %s (joined) in %s: %d knight(s) %s; %d body(ies) drawn with a knight's plate %s" % [tag, label, bot.zone(), knights.size(), knights, drawn.size(), drawn])
	if knights.size() > 1 or drawn.size() > 1:
		await _lk_snap(bot, "knight2_%s" % label, "%d knights, %d drawn" % [knights.size(), drawn.size()])
	return knights.size()


func _k2_go(bot: Node, zone: String) -> bool:
	bot.log_line("VERIFY knight2 console: %s" % await bot.admin("zone move Tourbot %s" % zone))
	var ok: bool = await bot.until(func() -> bool: return bot.zone() == zone, 30.0)
	await bot.seconds(4.0)
	return ok


func _knight2(bot: Node) -> void:
	var tag := "VERIFY knight2"
	var phase := 1
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tour-phase="):
			phase = int(arg.trim_prefix("--tour-phase="))
	await bot.admin("hour 11")
	# K2_SEED=1 (dungeon's recipe, step 1, on 7dcdc2b23): the barrow entered and counted, then the tour ends and the server saves.
	if OS.get_environment("K2_SEED") == "1":
		if await _k2_go(bot, "barrow"):
			await _k2_count(bot, "seed_barrow")
		await bot.seconds(5.0)
		bot.log_line(tag + " seed verdict (joined): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())
		return
	var when := "fresh" if phase == 1 else "after_restart"
	var counts: Dictionary = {}
	for zone: String in ["barrow", "barrow_deep"]:
		if await _k2_go(bot, zone):
			counts["%s_%s" % [when, zone]] = await _k2_count(bot, "%s_%s" % [when, zone])
	if phase == 1:
		for zone: String in ["barrow", "barrow_deep"]:
			bot.log_line(tag + " console: %s" % await bot.admin("regenerate now %s" % zone))
		for zone: String in ["barrow", "barrow_deep"]:
			if await _k2_go(bot, zone):
				counts["regenerated_%s" % zone] = await _k2_count(bot, "regenerated_%s" % zone)
	# His window with his quest marked done by the console (no remains on this build without the fight).
	if await _k2_go(bot, "barrow"):
		if phase == 1:
			bot.log_line(tag + " console: %s" % await bot.admin("mark Tourbot barrow_quest"))
			await bot.seconds(2.0)
		var k: GridEntity = bot.find("AstralKnight")
		if k != null:
			await bot.walk_to(k.tile, 2, 40.0)
			var since: int = bot.now_msec()
			await bot.click(k.tile)
			await bot.seconds(2.5)
			var panel: Control = bot.main.deal_panel
			bot.log_line("%s %s his window (joined, quest marked done): at %s, spawned %s, hp %s; window %s reads %s; buttons %s; heard %s" % [tag, when, k.tile, k.spawned, k.get("hp"),
				"up" if panel != null and panel.is_visible_in_tree() else "not up", bot.texts(panel).map(func(t: String) -> String: return t.left(90)) if panel != null else [],
				bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"])), bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], str(l["text"]).left(90)])])
			await _lk_snap(bot, "knight2_%s_window" % when, "his window")
			bot.press("close")
		else:
			bot.log_line(tag + " no knight in the barrow to talk to")
	bot.log_line(tag + " verdict %s (joined): server script errors %d; knights %s" % [when, bot.server_lines("SCRIPT ERROR").size(), counts])


# --- fall912 (perf 11-13: 912, drawn and followed at once after a far bring-back), joined, the low camera ------------------------

## My body as drawn now: {has, shown, off (its x/z from my tile), cam (the camera target's from my tile), near (bodies within 3 shown)}.
func _f9_state(bot: Node) -> Dictionary:
	var view: Node = bot.main.get("_client3d")
	var me: Player = bot.me()
	var out := {"has": false, "shown": false, "off": -1.0, "cam": -1.0, "near": 0, "tile": Vector2i(-1, -1)}
	if view == null or me == null:
		return out
	out["tile"] = me.tile
	var puppets: Dictionary = view.get("_puppets") if view.get("_puppets") is Dictionary else {}
	var pup: Node3D = puppets.get(me.get_instance_id()) as Node3D
	if pup != null and is_instance_valid(pup):
		out["has"] = true
		out["shown"] = pup.is_visible_in_tree()
		out["off"] = Vector2(pup.global_position.x - me.tile.x, pup.global_position.z - me.tile.y).length()
	var ct: Variant = view.get("_camera_target")
	if ct is Vector3:
		out["cam"] = Vector2((ct as Vector3).x - me.tile.x, (ct as Vector3).z - me.tile.y).length()
	var near := 0
	for id: Variant in puppets:
		var q: Node3D = puppets[id] as Node3D
		if q != null and is_instance_valid(q) and q.is_visible_in_tree() and Vector2(q.global_position.x - me.tile.x, q.global_position.z - me.tile.y).length() <= 3.0:
			near += 1
	out["near"] = near
	return out


## From [param t0] (a move or a fall just sent), up to 30 s for my entity anew and standing (or, [param kept_ok], my same entity at
## [param want] within 2), then per frame up to 8 s: drawn, the camera on me, both; stills at 0, 300, 700 ms and at both.
func _f9_track(bot: Node, label: String, before: int, t0: int, from: Vector2i, want: Vector2i, kept_ok: bool) -> void:
	var tag := "VERIFY fall912"
	var back_ms := -1
	var back_frame := -1
	var drawn_ms := -1
	var cam_ms := -1
	var both_ms := -1
	var frame := 0
	var anew := false
	var hidden := 0
	var marks: Array = [0, 300, 700]
	var states: Array = []
	while bot.now_msec() - t0 < 30000:
		await bot.frames(1)
		frame += 1
		var me: Player = bot.me()
		if back_ms < 0:
			if me != null and me.get_instance_id() != before and int(me.hp) > 0:
				anew = true
			elif not (kept_ok and me != null and me.get_instance_id() == before and World.distance(me.tile, want) <= 2):
				continue
			back_ms = bot.now_msec() - t0
			back_frame = frame
		var since: int = bot.now_msec() - t0 - back_ms
		var st := _f9_state(bot)
		var drawn: bool = bool(st["has"]) and bool(st["shown"]) and float(st["off"]) <= 1.5
		var on_me: bool = float(st["cam"]) >= 0.0 and float(st["cam"]) <= 1.5
		if bool(st["has"]) and not bool(st["shown"]):
			hidden += 1
		if drawn and drawn_ms < 0:
			drawn_ms = since
		if on_me and cam_ms < 0:
			cam_ms = since
		if drawn and on_me and both_ms < 0:
			both_ms = since
			await _lk_snap(bot, "fall912_%s_both" % label, "%d ms after; %s" % [since, st])
		if frame - back_frame < 12 or frame % 10 == 0:
			states.append("f%d %d ms: has %s shown %s off %.1f cam %.1f near %d" % [frame - back_frame, since, st["has"], st["shown"], st["off"], st["cam"], st["near"]])
		if not marks.is_empty() and since >= int(marks[0]):
			await _lk_snap(bot, "fall912_%s_%04dms" % [label, since], "%d ms after; %s" % [since, st])
			marks.pop_front()
		if (marks.is_empty() and both_ms >= 0 and since > 1500) or since > 8000:
			break
	bot.log_line("%s %s (joined, one client): my entity %s, there %d ms after the order at %s (%d from %s); from then, my body drawn at the new place at %d ms, the camera on me at %d ms, both at %d ms (-1 = never in 8 s); low camera %s" % [
		tag, label, "ANEW (a re-join)" if anew else ("KEPT (a living move)" if back_ms >= 0 else "never there"), back_ms, bot.cell(), World.distance(bot.cell(), from), from, drawn_ms, cam_ms, both_ms, Net.get("camera_low")])
	bot.log_line("%s %s frames: %s" % [tag, label, states.slice(0, 40)])
	# perf's 912 rows (the after): my body drawn the frame the camera reaches me, and never made but hidden. On v0.1.214 both fail.
	bot.expect(both_ms >= 0 and both_ms - cam_ms <= 34, "%s %s: my body drawn by the frame the camera reaches me (camera %d ms, both %d ms) (one client)" % [tag, label, cam_ms, both_ms])
	bot.expect(hidden == 0, "%s %s: my body never made but hidden (%d frames hidden) (one client)" % [tag, label, hidden])


## One placement at [param at] by the console (tracked: the lock case if it moves me living), then a fall there (the cull case).
func _f9_fall(bot: Node, label: String, at: Vector2i, temple: Vector2i) -> void:
	var tag := "VERIFY fall912"
	await _lk_cam(bot, NAN, true)
	bot.main.set("_pick_grid", Vector2(-1000, -1000))
	var from: Vector2i = bot.cell()
	var before0: int = bot.me().get_instance_id()
	var t_move: int = bot.now_msec()
	bot.log_line("%s %s console: %s" % [tag, label, await bot.admin("move Tourbot %d %d wilds" % [at.x, at.y])])
	await _f9_track(bot, label + "_place", before0, t_move, from, at, true)
	await bot.until(func() -> bool: return bot.me() != null and World.distance(bot.cell(), at) <= 2, 20.0)
	await bot.seconds(4.0)
	await _lk_cam(bot, NAN, true)
	bot.main.set("_pick_grid", Vector2(-1000, -1000))
	var fell_at: Vector2i = bot.cell()
	var view: Node = bot.main.get("_client3d")
	bot.log_line("%s %s: I stand at %s, %d cells from the temple's bring-back %s; low camera %s, zoom %s; my body %s" % [tag, label, fell_at, World.distance(fell_at, temple), temple,
		Net.get("camera_low"), view.get("zoom") if view != null else "-", _f9_state(bot)])
	await bot.until(func() -> bool: return bot.me() != null and not bool(bot.me().get("protected")), 25.0)  # The arrival shelter (661, 60 ticks) over before the blow (coordinator 11-14).
	var before: int = bot.me().get_instance_id()
	var t0: int = bot.now_msec()
	bot.log_line("%s %s fall: %s" % [tag, label, await bot.admin("hp Tourbot 0")])
	await _f9_track(bot, label + "_fall", before, t0, fell_at, temple, false)
	await bot.seconds(2.0)


func _fall912(bot: Node) -> void:
	var tag := "VERIFY fall912"
	await bot.admin("hour 11")
	await _lk_cam(bot, NAN, true)
	# The temple's bring-back cell: a fall where I stand.
	var before: int = bot.me().get_instance_id()
	bot.log_line(tag + " to the temple: %s" % await bot.admin("hp Tourbot 0"))
	if not bot.expect(await bot.until(func() -> bool: return bot.me() != null and bot.me().get_instance_id() != before and int(bot.me().hp) > 0, 120.0), tag + ": back at the temple"):
		return
	await bot.seconds(3.0)
	var temple: Vector2i = bot.cell()
	bot.log_line(tag + " the temple's bring-back cell %s" % temple)
	for want: Array in [["near25", 25], ["far42", 42]]:
		var at := Vector2i(-1, -1)
		for d: int in [int(want[1]), int(want[1]) + 1, int(want[1]) - 1, int(want[1]) + 2]:
			for v: Vector2i in [Vector2i(d, 0), Vector2i(-d, 0), Vector2i(0, d), Vector2i(0, -d)]:
				var c: Vector2i = temple + v
				if World.is_walkable(c) and World.get_entity_at(c) == null and Companion.building_at(c).is_empty():
					at = c
					break
			if at.x >= 0:
				break
		if not bot.expect(at.x >= 0, "%s: a walkable outdoor cell %d off the temple" % [tag, want[1]]):
			continue
		await _f9_fall(bot, str(want[0]), at, temple)
	bot.log_line(tag + " verdict (joined, one client): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


## The kneeler case alone, probed (ui-design 11-13).
func _lookplate_kneel(bot: Node) -> void:
	var tag := "VERIFY lookplate"
	var got: Dictionary = {}
	var knelt := func(c: String) -> bool: return c in PT_KNELT or c.begins_with("Kneel")
	await bot.admin("hour 11")
	var spot := _lk_run(3)
	await _pl_go(bot, spot["at"] if not spot.is_empty() else SQUARE + Vector2i(0, 6))
	await _lk_cam(bot, NAN, true)
	for take: int in [1, 2]:
		await bot.until(func() -> bool: return bot.companion() != null and World.distance(bot.companion().tile, bot.cell()) <= 2, 15.0)
		bot.log_line("%s kneel take %d console: %s" % [tag, take, await bot.admin("hp Tourbot %d" % maxi(1, int(int(bot.me().get("max_hp")) * 0.5)))])
		var first: bool = await bot.until(func() -> bool: return _pt_bodies(bot).any(func(b: Array) -> bool: return knelt.call(str(b[1]))), 20.0)
		if not first:
			bot.log_line("%s kneel take %d: no kneel clip in 20 s" % [tag, take])
			continue
		var t0: int = bot.now_msec()
		var i := 0
		while bot.now_msec() - t0 < 3000:
			_pt_probe(bot, "take%d_%.2fs" % [take, (bot.now_msec() - t0) / 1000.0], knelt)
			if i in [2, 6, 10]:
				got["kneeler"] = int(got.get("kneeler", 0)) + 1
				await _pt_snap(bot, "kneeler", int(got["kneeler"]))
				_pt_probe(bot, "still plate_kneeler_%d" % int(got["kneeler"]), knelt)
			i += 1
			await bot.seconds(0.25)
		await bot.admin("hp Tourbot %d" % int(bot.me().get("max_hp")))
		await bot.seconds(6.0)
	bot.log_line(tag + " kneel verdict (joined): server script errors %d; stills %s" % [bot.server_lines("SCRIPT ERROR").size(), got])


## A robber beside me (--test-foe): his swings and dodges, my clicks on him drawing them; hp topped.
func _lookplate_fight(bot: Node) -> void:
	var tag := "VERIFY lookplate"
	await bot.admin("hour 12")
	await _lk_cam(bot, NAN, true)
	var got := {"swing": 0, "dodge": 0}
	var t0: int = bot.now_msec()
	var last := -10000
	var seen: Dictionary = {}
	var view: Node = bot.main.get("_client3d")
	var own_in := false
	while bot.now_msec() - t0 < 150000 and (got["swing"] < 3 or got["dodge"] < 3):
		if bot.me() != null and int(bot.me().hp) < 14:
			await bot.admin("hp Tourbot 20")
		var foe: GridEntity = bot.nearest_foe(6)
		if foe != null and bot.now_msec() - last > 1200:
			last = bot.now_msec()
			bot.click(foe.tile)
		for b: Array in _pt_bodies(bot):
			var c := str(b[1])
			seen["%s %s" % [str(b[0]).rstrip("0123456789"), c]] = true
			own_in = own_in or str(b[0]).begins_with("Player")
			var blow := ["Stab", "Attack", "Slash", "Bash", "Sweep", "Chop", "Lunge", "Punch", "Strike"].any(func(w: String) -> bool: return w in c)
			var k := "swing" if blow else ("dodge" if c.begins_with("Dodge") or c == "Roll" or c == "Jump_Land" else "")
			if k != "" and b[6] and int(got[k]) < 3:
				got[k] = int(got[k]) + 1
				await _pt_snap(bot, k, int(got[k]))
				break
		await bot.frames(2)
	bot.log_line(tag + " fight verdict (joined): server script errors %d; stills %s in %.0f s; my own body among the plates %s (own_name_on_hud %s); clips seen %s" % [
		bot.server_lines("SCRIPT ERROR").size(), got, (bot.now_msec() - t0) / 1000.0, own_in, view.get("own_name_on_hud") if view != null else "-", seen.keys()])



# --- circle (dungeon 11-13: the full circle on its switch-on), joined, --test-hp with a run marker, no companions -----------------

const CI_BIER := Vector2i(38, 8)  # building.burial_table, cells 38-40 x 8-9, in the barrow (the First Hall)
const CI_THRONE := Vector2i(49, 75)  # building.throne in barrow_deep, facing (0, -1)
const CI_FROM_DEEP := Vector2i(31, 8)
const CI_BROTHER := "Sir Ansel the Faithful"  # one of barrow_deep's level.json "knights" (dungeon's example)


## My pack's holy remains: [slot, uid] each.
func _ci_remains(bot: Node) -> Array:
	var out: Array = []
	var me: Player = bot.me()
	if me == null:
		return out
	var slots: Array = Array(me.get("slots"))
	for i: int in slots.size():
		if str(slots[i]) == "holy_remains":
			out.append([i, World.slot_uid(me, i)])
	return out


## The Ossuary's dead (666: the Hall's door held with ossuary_dead while any stands) struck one by one by the test verb, nearest
## first; the door's lock before and after.
func _ci_dead(bot: Node) -> void:
	var tag := "VERIFY circle"
	var struck := 0
	for i in 40:
		var left: Array = bot.seen().filter(func(e: GridEntity) -> bool: return is_instance_valid(e) and e is Monster and not e is Draugr and e.spawned and int(e.hp) > 0)
		if left.is_empty():
			break
		left.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return World.distance(a.tile, bot.cell()) < World.distance(b.tile, bot.cell()))
		var m: Monster = left[0]
		var nm: String = str(bot.main.call("monster_name", m)) if bot.main.has_method("monster_name") else str(m.get("given_name"))
		var m_at: Vector2i = m.tile  # read before the strike: the struck body is freed (saturn, verify.gd:9642)
		var said: String = await bot.admin("strike Tourbot %s" % nm)
		bot.log_line("%s the dead: %d standing; strike %s at %s: %s" % [tag, left.size(), nm, m_at, said])
		if "none struck" in said:
			bot.log_line("%s the dead: %s at %s could not be struck by name; stopped" % [tag, nm, m_at])
			break
		struck += 1
		await bot.seconds(0.3)
	await bot.seconds(3.0)
	# dungeon: the zone's dead come back one at a time after it wakes; one more round for any risen since.
	for i in 3:
		var risen: Array = bot.seen().filter(func(e: GridEntity) -> bool: return is_instance_valid(e) and e is Monster and not e is Draugr and e.spawned and int(e.hp) > 0)
		if risen.is_empty():
			break
		var rm: Monster = risen[0]
		var rn: String = str(bot.main.call("monster_name", rm)) if bot.main.has_method("monster_name") else str(rm.get("given_name"))
		var r_at: Vector2i = rm.tile
		bot.log_line("%s the dead: risen since, strike %s at %s: %s" % [tag, rn, r_at, await bot.admin("strike Tourbot %s" % rn)])
		struck += 1
		await bot.seconds(3.0)
	var left2: Array = bot.seen().filter(func(e: GridEntity) -> bool: return is_instance_valid(e) and e is Monster and not e is Draugr and e.spawned and int(e.hp) > 0)
	bot.log_line("%s the dead (joined): %d struck, %d still standing %s" % [tag, struck, left2.size(), left2.map(func(e: GridEntity) -> String: return "%s at %s" % [e.name, e.tile]).slice(0, 8)])


func _ci_charges(bot: Node) -> String:
	var me: Player = bot.me()
	var pp: Node = bot.main.pack_panel
	return "charges %s of room %s; the pack shows %s" % [me.get("charges") if me != null else "-", me.get("charge_room") if me != null else "-",
		pp.call("charges_shown") if pp != null and pp.has_method("charges_shown") else "-"]


## The bier on my client: BierRemains and its BierCandleLight, shown or not.
func _ci_bier(bot: Node) -> Dictionary:
	var rem: Array = bot.main.find_children("BierRemains", "", true, false)
	var candle: Array = bot.main.find_children("BierCandleLight", "", true, false)
	return {"remains": rem.size(), "remains_shown": rem.any(func(n: Node) -> bool: return n is Node3D and (n as Node3D).is_visible_in_tree()),
		"candle": candle.size(), "candle_shown": candle.any(func(n: Node) -> bool: return n is Node3D and (n as Node3D).is_visible_in_tree())}


func _ci_heard(bot: Node, since: int, words: String) -> bool:
	return bot.heard.any(func(l: Dictionary) -> bool: return int(l["msec"]) >= since and words in str(l["text"])) or not bot.told_since(since, words).is_empty()


func _ci_since(bot: Node, since: int) -> Array:
	return bot.heard.filter(func(l: Dictionary) -> bool: return int(l["msec"]) >= since).map(func(l: Dictionary) -> String: return "%s: %s" % [l["speaker"], str(l["text"]).left(90)]) + \
		bot.told_since(since).map(func(l: Dictionary) -> String: return "told: %s" % str(l["text"]).left(90))


## Into [param zone] at [param at] by the console, then settled.
func _ci_go(bot: Node, at: Vector2i, zone: String) -> bool:
	var tag := "VERIFY circle"
	if bot.zone() == zone and World.distance(bot.cell(), at) <= 3:
		return true
	if bot.zone() == zone:
		# Within a zone by walking (dungeon, circle 31e35af1b: a console move re-joined me, Player1 -> Player2, and orders went to the old body).
		bot.log_line(tag + " walk in %s from %s to %s" % [zone, bot.cell(), at])
		await bot.walk_to(at, 2, 120.0)
		bot.log_line(tag + " now in %s at %s" % [bot.zone(), bot.cell()])
		return World.distance(bot.cell(), at) <= 6
	bot.log_line(tag + " go %s %s: %s" % [zone, at, await bot.admin("move Tourbot %d %d %s" % [at.x, at.y, zone])])
	# The console places by the template's floor: a laid level may put me at its arrival (circle 31e35af1b: (40,2) for (39,13)); walked on from there.
	await bot.until(func() -> bool: return bot.zone() == zone and bot.me() != null, 30.0)
	await bot.seconds(2.0)
	if bot.zone() == zone and World.distance(bot.cell(), at) > 3:
		bot.log_line(tag + " placed at %s, %d from %s: walking on" % [bot.cell(), World.distance(bot.cell(), at), at])
		await bot.walk_to(at, 2, 90.0)
	bot.log_line(tag + " now in %s at %s" % [bot.zone(), bot.cell()])
	return bot.zone() == zone and bot.me() != null and World.distance(bot.cell(), at) <= 6


## The quest taken, the band down, the turn-in and the card's line, then the paid fight below (the blessing). STUB (dungeon to name the
## honest test way): logs what it does; true when I stand blessed with an amulet.
func _ci_ready(bot: Node) -> bool:
	var tag := "VERIFY circle"
	if not await _ci_go(bot, Vector2i(39, 13), "barrow"):
		return false
	var knight: GridEntity = bot.find("AstralKnight")
	if not bot.expect(knight != null, tag + ": the knight in the First Hall"):
		return false
	bot.log_line(tag + " the knight at %s (dungeon: (39, 10))" % knight.tile)
	await bot.walk_to(knight.tile, 2, 30.0)
	await bot.click(knight.tile)
	await bot.seconds(2.0)
	bot.log_line(tag + " the knight's rows: %s" % [bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"]))])
	bot.press("Prove")
	await bot.seconds(2.0)
	bot.press("close")
	var quest: Dictionary = bot.me().get("quest") if bot.me() != null else {}
	bot.log_line(tag + " quest taken: %s" % JSON.stringify(quest).left(400))
	if not bot.expect(not quest.is_empty(), tag + ": the knight's quest taken"):
		return false
	# The band: each named one the tracker lists struck down by me (dungeon's "strike", the game's own end and _quest_credit).
	for round in 3:
		var left: Array = []
		for item: Dictionary in (bot.me().get("quest") as Dictionary).get("items", []):
			if not bool(item.get("done", false)):
				left.append(str(item.get("name", "")))
		if left.is_empty():
			break
		for who: String in left:
			bot.log_line(tag + " strike %s: %s" % [who, await bot.admin("strike Tourbot %s" % who)])
			await bot.seconds(1.0)
		await bot.seconds(2.0)
	quest = bot.me().get("quest") if bot.me() != null else {}
	bot.log_line(tag + " quest at the turn-in: %s" % JSON.stringify(quest).left(400))
	bot.expect(bool(quest.get("ready", false)), tag + ": every named one down by my strikes: the quest ready to hand in")
	# The turn-in at the knight; the quest goes on to the remains (the card's line).
	await bot.walk_to(knight.tile, 2, 30.0)
	var since: int = bot.now_msec()
	await bot.click(knight.tile)
	await bot.seconds(2.0)
	var rows: Array = bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"]))
	bot.log_line(tag + " the knight's rows, the quest ready: %s" % [rows])
	var handed: bool = bot.press("put down") or bot.press("robbers")
	await bot.seconds(3.0)
	quest = bot.me().get("quest") if bot.me() != null else {}
	var card: String = JSON.stringify(quest)
	bot.log_line(tag + " turn-in (joined): pressed %s; the quest after %s; heard %s" % [handed, card.left(400), _ci_since(bot, since)])
	bot.expect(handed, tag + ": the knight's window has the turn-in row (%s)" % [rows])
	var step := _ci_step(bot)
	bot.expect(step in card, tag + ": after the turn-in the card reads \"%s\"" % step)
	await bot.still("circle_card_after_turn_in")
	bot.press("close")
	# The paid fight below: gold, the least deal at the draugr, then my strike in his Hall: he yields and blesses (World.bless -> barrow_won).
	bot.log_line(tag + " gold: %s" % await bot.admin("gold Tourbot 10"))
	await _ci_go(bot, Vector2i(49, 6), "barrow_deep")
	await _ci_dead(bot)
	if not await _ci_go(bot, CI_THRONE + Vector2i(0, -6), "barrow_deep"):
		bot.log_line(tag + " the deep walk stopped at %s: the dead again, then the walk again" % bot.cell())
		await _ci_dead(bot)
		if not await _ci_go(bot, CI_THRONE + Vector2i(0, -6), "barrow_deep"):
			return false
	await bot.until(func() -> bool: return bot.find("raugr") != null, 20.0)
	var draugr: GridEntity = bot.find("raugr")
	if not bot.expect(draugr != null, tag + ": the draugr in barrow_deep"):
		return false
	bot.log_line(tag + " the draugr at %s, me at %s" % [draugr.tile, bot.cell()])
	await bot.walk_to(draugr.tile, 2, 30.0)
	var pacts0: int = bot.server_lines("pact taken").size()
	await bot.click(draugr.tile)
	await bot.seconds(2.0)
	var drows: Array = bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"]))
	bot.log_line(tag + " the draugr's rows: %s; purse %d" % [drows, int(bot.main.gold)])
	var paid: bool = bot.press("easy") or bot.press("Easy") or bot.press("10")
	await bot.until(func() -> bool: return bot.server_lines("pact taken").size() > pacts0, 6.0)
	bot.log_line(tag + " deal (joined): pressed %s; server %s; purse %d" % [paid, bot.server_lines("pact taken").slice(pacts0), int(bot.main.gold)])
	bot.expect(bot.server_lines("pact taken").size() > pacts0, tag + ": the least deal paid at the draugr ([draugr] pact taken)")
	bot.press("close")
	var rem0: int = _ci_remains(bot).size()
	since = bot.now_msec()
	bot.log_line(tag + " strike the draugr: %s" % await bot.admin("strike Tourbot the draugr"))
	await bot.until(func() -> bool: return _ci_remains(bot).size() > rem0, 8.0)
	await bot.seconds(1.5)
	bot.log_line(tag + " the yield (joined): heard %s; remains %s; %s" % [_ci_since(bot, since), _ci_remains(bot), _ci_charges(bot)])
	bot.expect(_ci_heard(bot, since, "You are blessed, and take up the Encolpion Amulet, uncharged"), tag + ": the draugr yields and I am blessed, the amulet taken up uncharged")
	bot.expect(bot.me() != null and int(bot.me().get("charges")) == 0 and int(bot.me().get("charge_room")) == 25, tag + ": the amulet 0 of 25 after the easy win (%s)" % _ci_charges(bot))
	bot.expect(_ci_remains(bot).size() > rem0, tag + ": this generation's remains in my pack from the fight")
	await bot.still("circle_yield")
	return int(bot.me().get("charge_room")) > 0 if bot.me() != null and bot.me().get("charge_room") != null else false


## One lay at the bier by [param how] ("click", "e" or "row"), [param words] the knight's words expected (its start).
## The card's step after the turn-in: Main.ALTAR_STEP where it is (896 amended (4): "Bring his remains to his bier"), else the old words.
func _ci_step(bot: Node) -> String:
	var consts: Dictionary = (bot.main.get_script() as Script).get_script_constant_map()
	return str(consts.get("ALTAR_STEP", "Bring his remains to the altar"))


## Whether this build carries C's follow-up (896 amended (4)): Main.ALTAR_STEP present.
func _ci_followup(bot: Node) -> bool:
	return (bot.main.get_script() as Script).get_script_constant_map().has("ALTAR_STEP")


## The boss bar as my screen has it: shown, and its title.
func _ci_bar(bot: Node) -> Dictionary:
	var bar: Variant = bot.main.get("boss_bar")
	if not bar is CanvasItem:
		return {"shown": false, "title": "-", "there": false}
	var b := bar as CanvasItem
	var boss: Variant = b.get("boss")
	return {"shown": b.visible, "title": str(b.get("_name")), "there": true, "boss": str((boss as Node).name) if boss is Node and is_instance_valid(boss) else "-"}


func _ci_lay(bot: Node, how: String, words: String, blessed: bool, whose := "") -> void:
	var tag := "VERIFY circle"
	if not await _ci_go(bot, Vector2i(39, 12), "barrow"):
		return
	var knight: GridEntity = bot.find("AstralKnight")
	var held: Array = _ci_remains(bot)
	var ch0 := int(bot.me().get("charges")) if bot.me() != null and bot.me().get("charges") != null else -1
	var laid0: int = bot.server_lines("[relic] the remains of").size()
	bot.log_line(tag + " lay by %s: remains held %s; %s; the knight remains_laid %s; the bier %s" % [how, held, _ci_charges(bot),
		knight.get("remains_laid") if knight != null else "-", _ci_bier(bot)])
	if not bot.expect(not held.is_empty(), "%s: lay by %s, remains in my pack first" % [tag, how]):
		return
	# Beside the bier: a free cell next to it, the knight's own cell left alone.
	var beside := Vector2i(-1, -1)
	for c: Vector2i in [Vector2i(37, 8), Vector2i(37, 9), Vector2i(41, 8), Vector2i(41, 9), Vector2i(38, 7), Vector2i(39, 7), Vector2i(40, 7), Vector2i(38, 10), Vector2i(40, 10)]:
		if World.is_walkable(c) and World.get_entity_at(c) == null:
			beside = c
			break
	await bot.walk_to(beside if beside.x >= 0 else CI_BIER, 0 if beside.x >= 0 else 1, 30.0)
	bot.log_line(tag + " lay by %s: I stand at %s (beside cell %s), %d from the bier's cell %s" % [how, bot.cell(), beside, World.distance(bot.cell(), CI_BIER), CI_BIER])
	var m: Node = bot.main
	var q: Dictionary = bot.me().get("quest") if bot.me() != null and bot.me().get("quest") is Dictionary else {}
	var bier_r: Variant = m.call("knights_altar", "barrow") if m.has_method("knights_altar") else null
	var beside_ok: Variant = m.call("_beside_rect", bot.me().tile, bier_r) if m.has_method("_beside_rect") and bier_r is Rect2i else null
	bot.log_line(tag + " lay by %s, the client's send test (Main._altar_click, aea809552: the quest's ready step or holy remains in the pack): altar_turn_in %s, quest ready %s, the bier %s, me beside it %s, me %s (%s) -> %s" % [how, m.get("altar_turn_in"), q.get("ready", false), bier_r, beside_ok,
		bot.me().name, bot.me().tile, "SENDS altar" if bool(m.get("altar_turn_in")) and (bool(q.get("ready", false)) or not _ci_remains(bot).is_empty()) and beside_ok == true else "a click or E here SENDS NOTHING (it walks)"])
	bot.log_line(tag + " lay by %s, the quest %s" % [how, JSON.stringify(q).left(300)])
	var since: int = bot.now_msec()
	match how:
		"click":
			await bot.click(CI_BIER)
		"e":
			await bot.key(KEY_E, CI_BIER)
		"row":
			await bot.click(knight.tile)
			await bot.seconds(2.0)
			var rows: Array = bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"]))
			bot.log_line(tag + " lay by row: the knight's rows %s" % [rows])
			var pressed: bool = bot.press("remains") or bot.press("Lay") or bot.press("lay")
			bot.expect(pressed, "%s: the knight's window has the lay row (%s)" % [tag, rows])
	bot.log_line(tag + " lay by %s: after the input, Main._altar_wanted %s" % [how, bot.main.get("_altar_wanted")])
	var done: bool = await bot.until(func() -> bool: return bot.server_lines("[relic] the remains of").size() > laid0, 10.0)
	await bot.seconds(2.0)
	var left: Array = _ci_remains(bot)
	var ch1 := int(bot.me().get("charges")) if bot.me() != null and bot.me().get("charges") != null else -1
	var lines: Array = bot.server_lines("[relic] the remains of")
	bot.log_line(tag + " lay by %s (joined): server %s; remains held %s; %s; heard since %s" % [how, lines.slice(laid0) if done else "no [relic] line", left, _ci_charges(bot), _ci_since(bot, since)])
	bot.expect(done, "%s: lay by %s, the server lays them ([relic] line)" % [tag, how])
	bot.expect(left.size() == held.size() - 1, "%s: lay by %s, the remains leave my pack (%d -> %d)" % [tag, how, held.size(), left.size()])
	bot.expect(_ci_heard(bot, since, words), "%s: lay by %s, the knight says \"%s...\"" % [tag, how, words])
	# (1) My party line for the laying (896 amended (4)): "You lay <whose> remains on the bier."
	var lay_told: Array = bot.told_since(since).map(func(l: Dictionary) -> String: return str(l["text"])).filter(func(t: String) -> bool: return "remains on the bier" in t)
	bot.log_line("%s lay by %s (joined): told me %s" % [tag, how, lay_told])
	if _ci_followup(bot):
		if whose.is_empty():
			bot.expect(lay_told.any(func(t: String) -> bool: return t.begins_with("You lay Sir ") and t.ends_with("'s remains on the bier.") and not CI_BROTHER in t),
				"%s: lay by %s, told \"You lay Sir <my knight>'s remains on the bier.\" (one client)" % [tag, how])
		else:
			bot.expect(lay_told.has("You lay %s's remains on the bier." % whose), "%s: lay by %s, told \"You lay %s's remains on the bier.\" (one client)" % [tag, how, whose])
	if blessed:
		bot.expect(ch1 == ch0 + 5, "%s: lay by %s, my amulet charged by 5, an easy-tier relic (%d -> %d)" % [tag, how, ch0, ch1])
	var bier := _ci_bier(bot)
	bot.log_line(tag + " lay by %s: the knight remains_laid %s; the bier on my client %s" % [how, knight.get("remains_laid") if is_instance_valid(knight) else "-", bier])
	if bot.main.get("_client3d") == null:
		bot.log_line("%s lay by %s: headless, no 3D view: the bier's remains and candle are not drawn here (not a row)" % [tag, how])
	else:
		bot.expect(bool(bier["remains_shown"]), "%s: lay by %s, the remains shown on the bier (my client)" % [tag, how])
		bot.expect(bool(bier["candle_shown"]), "%s: lay by %s, the bier's candle lit (my client)" % [tag, how])
	await bot.still("circle_bier_%s" % how)
	bot.press("close")
	await bot.seconds(1.0)


## Phase 2 (TOUR_PHASES=2, the server restarted on phase 1's save; b48b8b54e's fix): the remains still on the bier, his window DONE_LAID.
func _circle_after_restart(bot: Node) -> void:
	var tag := "VERIFY circle restart"
	await bot.admin("hour 11")
	bot.log_line(tag + " console: %s" % await bot.admin("zone move Tourbot barrow"))
	await bot.until(func() -> bool: return bot.zone() == "barrow" and bot.me() != null, 30.0)
	await bot.seconds(3.0)
	await bot.walk_to(Vector2i(39, 12), 1, 90.0)
	var k: GridEntity = null
	for e: GridEntity in bot.seen():
		if e is AstralKnight:
			k = e
	bot.log_line("%s (joined) in %s at %s: the knight %s; remains_laid on my client %s; the bier drawn %s; the server's laid lines %s" % [tag, bot.zone(), bot.cell(),
		"%s at %s" % [k.name, k.tile] if k != null else "NONE", k.get("remains_laid") if k != null else "-", _ci_bier(bot) if bot.main.get("_client3d") != null else "headless (no 3D view)",
		bot.server_lines("remains").slice(0, 6)])
	if not bot.expect(k != null, tag + ": the knight in the First Hall after the restart"):
		return
	if bot.main.get("_client3d") != null:
		bot.expect(bool(_ci_bier(bot)["remains_shown"]), tag + ": after the restart the remains still lie on the bier (my client)")
	await bot.walk_to(k.tile, 2, 40.0)
	var since: int = bot.now_msec()
	await bot.click(k.tile)
	await bot.seconds(2.5)
	var panel: Control = bot.main.deal_panel
	var words: Array = bot.texts(panel) if panel != null else []
	bot.log_line("%s his window: %s; buttons %s; heard %s" % [tag, words.map(func(t: String) -> String: return t.left(90)), bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"])), _ci_since(bot, since)])
	bot.expect(words.any(func(t: String) -> bool: return "My bones are home" in t) or _ci_heard(bot, since, "My bones are home"), tag + ": after the restart he says DONE_LAID (\"My bones are home. Go well.\")")
	await bot.still("circle_restart_window")
	bot.press("close")
	bot.log_line(tag + " verdict (joined): server script errors %d" % bot.server_lines("SCRIPT ERROR").size())


func _circle(bot: Node) -> void:
	var tag := "VERIFY circle"
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--tour-phase=2":
			await _circle_after_restart(bot)
			return
	await bot.admin("hour 11")
	var blessed: bool = await _ci_ready(bot)
	bot.log_line(tag + " blessed with room: %s; %s" % [blessed, _ci_charges(bot)])
	# Aldous hands remains given him back and sends me to the altar (896 amended (1)).
	if _ci_remains(bot).is_empty():
		bot.log_line(tag + " relic (this generation's): %s" % await bot.admin("relic Tourbot"))
		await bot.until(func() -> bool: return not _ci_remains(bot).is_empty(), 5.0)
	if await _ci_go(bot, Vector2i(189, 199), "wilds"):
		await bot.until(func() -> bool: return _find_person(bot, "Aldous") != null, 20.0)
		var aldous: GridEntity = _find_person(bot, "Aldous")
		if bot.expect(aldous != null, tag + ": Aldous seen"):
			# By the hand (dungeon 11-13): his temple's counter (a Chest, temple true) opened by a click from beside it, the remains dragged
			# into it (Main._transfer: "transfer" to the counter, World.reaches); Main._relic_handed gives them to him, the remains kept.
			var counters: Array = bot.seen().filter(func(e: GridEntity) -> bool: return is_instance_valid(e) and e is Chest and bool(e.get("temple")))
			counters.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return World.distance(a.tile, aldous.tile) < World.distance(b.tile, aldous.tile))
			var counter: GridEntity = counters[0] if not counters.is_empty() else null
			bot.log_line(tag + " Aldous at %s; the temple's counter %s" % [aldous.tile, "%s at %s" % [counter.name, counter.tile] if counter != null else "NONE seen"])
			var held: Array = _ci_remains(bot)
			var since: int = bot.now_msec()
			if bot.expect(counter != null, tag + ": the temple's counter (offering table) by Aldous"):
				await bot.walk_to(counter.tile, 1, 30.0)
				await bot.click(counter.tile)
				await bot.seconds(2.0)
				bot.log_line(tag + " the counter clicked from %s (%d off): its window up %s; texts %s" % [bot.cell(), World.distance(bot.cell(), counter.tile),
					bot.main.get("_chest_open") if bot.main.get("_chest_open") != null else "-", bot.texts().slice(0, 8)])
				await bot.still("circle_counter_open")
				if not held.is_empty():
					bot.log_line(tag + " Aldous: transfer from %s slot %d to the counter %s" % [bot.me().get_path(), int(held[0][0]), counter.get_path()])
					bot.main._transfer(bot.me(), int(held[0][0]), counter, -1)
			await bot.until(func() -> bool: return _ci_heard(bot, since, "You came back, and whole"), 6.0)
			bot.log_line(tag + " Aldous given %s (joined): heard %s; remains held after %s" % [held, _ci_since(bot, since), _ci_remains(bot)])
			bot.expect(_ci_heard(bot, since, "You came back, and whole"), tag + ": Aldous hands the remains back and sends me to the knight's altar")
			bot.expect(_ci_remains(bot).size() == held.size(), tag + ": the remains kept after Aldous (%d -> %d)" % [held.size(), _ci_remains(bot).size()])
			await bot.still("circle_aldous")
			bot.press("close")
	# The three lays: the quest's own (blessed: "I am home"), his own again ("Home again"), a brother's ("Not my bones").
	await _ci_lay(bot, "row", "I am home", blessed)
	bot.log_line(tag + " relic (his own again): %s" % await bot.admin("relic Tourbot"))
	await bot.until(func() -> bool: return not _ci_remains(bot).is_empty(), 5.0)
	await _ci_lay(bot, "click", "Home again" if blessed else "You have not yet stood before", blessed)
	bot.log_line(tag + " relic (a brother's): %s" % await bot.admin("relic Tourbot %s" % CI_BROTHER))
	await bot.until(func() -> bool: return not _ci_remains(bot).is_empty(), 5.0)
	await _ci_lay(bot, "e", "Not my bones" if blessed else "You have not yet stood before", blessed, CI_BROTHER)
	# (2) The boss bar by his seat, before and after "rest draugr" (896 amended (4): gone once he rests).
	if await _ci_go(bot, CI_THRONE + Vector2i(0, -3), "barrow_deep"):
		await bot.seconds(2.0)
		var bar0 := _ci_bar(bot)
		bot.log_line("%s boss bar before the rest (joined): %s; the draugr %s" % [tag, bar0, bot.seen().filter(func(e: GridEntity) -> bool: return e is Draugr).map(func(e: GridEntity) -> String:
			return "%s resting %s gone %s" % [e.tile, (e as Draugr).resting(), e.get("gone")])])
		await bot.still("circle_bossbar_before")
	bot.log_line(tag + " rest: %s" % await bot.admin("rest draugr"))
	if bot.zone() == "barrow_deep":
		await bot.seconds(2.0)
		var bar1 := _ci_bar(bot)
		bot.log_line("%s boss bar after the rest (joined): %s" % [tag, bar1])
		await bot.still("circle_bossbar_after")
		if _ci_followup(bot):
			bot.expect(bool(bar1["there"]) and not bool(bar1["shown"]), "%s: the boss bar is off the screen once the draugr rests (one client)" % tag)
	# The throne: the draugr at rest (yielded above; "rest" again, logged), a sit sends me to the First Hall's from_deep.
	if await _ci_go(bot, CI_THRONE + Vector2i(0, -2), "barrow_deep"):
		var t0: int = bot.now_msec()
		await bot.click(CI_THRONE)
		for sec in 12:
			var fr: Dictionary = bot.main.get("_free") if bot.main.get("_free") is Dictionary else {}
			bot.log_line(tag + " throne walk %ds: at %s, Main._throne_wanted %s, the route %d cells %s, seated %s" % [sec, bot.cell(), bot.main.get("_throne_wanted"),
				(fr.get("path", []) as Array).size(), (fr.get("path", []) as Array).slice(0, 4), bot.me().get("seated") if bot.me() != null else "-"])
			if bot.me() != null and str(bot.me().get("seated")) == "throne":
				break
			await bot.seconds(1.0)
		bot.log_line(tag + " throne clicked: at %s, Main._throne_wanted %s, the draugr gone %s; heard %s" % [bot.cell(), bot.main.get("_throne_wanted"),
			bot.seen().filter(func(e: GridEntity) -> bool: return e is Draugr).map(func(e: GridEntity) -> String: return "%s gone %s" % [e.tile, e.get("gone")]), _ci_since(bot, t0)])
		var sat: bool = await bot.until(func() -> bool: return bot.me() != null and str(bot.me().get("seated")) == "throne", 4.0)
		var sat_ms: int = bot.now_msec() - t0
		await bot.still("circle_throne_seated")
		var sent: bool = await bot.until(func() -> bool: return bot.zone() == "barrow", 12.0)
		var sent_ms: int = bot.now_msec() - t0
		await bot.seconds(1.5)
		bot.log_line(tag + " throne (joined): stood at %s; seated %s at %d ms; in %s at %s at %d ms" % [CI_THRONE, sat, sat_ms, bot.zone(), bot.cell(), sent_ms])
		bot.expect(sat, tag + ": the throne seats me (Player.seated \"throne\")")
		bot.expect(sent and World.distance(bot.cell(), CI_FROM_DEEP) <= 2, "%s: the throne sends me to the First Hall's from_deep %s (at %s)" % [tag, CI_FROM_DEEP, bot.cell()])
		await bot.still("circle_throne_arrived")
	bot.log_line(tag + " verdict (joined): server script errors %d; %s" % [bot.server_lines("SCRIPT ERROR").size(), _ci_charges(bot)])



# --- compreturn (companions 11-13): a companion reaching her player after he comes back far from her, joined -------------------

var _cr_last: Dictionary = {}


## Every shown label naming her (her name without the trailing digits a re-spawned node may take): 2D labels and buttons (her card,
## the party list) and 3D labels (her plate), keyed "<class> <path tail> \"text\"", valued its instance id.
func _cr_labels(bot: Node) -> Dictionary:
	var out: Dictionary = {}
	var pet: GridEntity = _cr_pet(bot)
	var who := str(pet.get("person")) if pet != null and str(pet.get("person")) != "" and pet.get("person") != null else ""
	if who == "" and pet != null:
		who = str(pet.name).rstrip("0123456789")
	if who == "":
		return out
	for n: Node in bot.main.find_children("*", "", true, false):
		var text := ""
		var shown := false
		if n is Label:
			text = (n as Label).text
			shown = (n as Label).is_visible_in_tree()
		elif n is Button:
			text = (n as Button).text
			shown = (n as Button).is_visible_in_tree()
		elif n is RichTextLabel:
			text = (n as RichTextLabel).get_parsed_text()
			shown = (n as RichTextLabel).is_visible_in_tree()
		elif n is Label3D:
			text = (n as Label3D).text
			shown = (n as Label3D).is_visible_in_tree()
		if shown and who in text and text.length() < 80:
			var path := str(n.get_path())
			out["%s %s \"%s\"" % [n.get_class(), path.substr(maxi(0, path.length() - 60)), text.strip_edges().left(40)]] = n.get_instance_id()
	return out


func _cr_pet(bot: Node) -> GridEntity:
	for e: GridEntity in bot.seen():
		if e is Companion and is_instance_valid(e) and e.spawned:
			return e
	return null


var _cp_added: Dictionary = {}
var _cp_post_usec := 0
var _cp_post_prev := 0


## The camera's aim as a tile (Client3D._camera_target: x/z are the grid's), and its distance from my cell.
func _cp_aim(bot: Node) -> String:
	var view: Node = bot.main.get("_client3d")
	var t: Variant = view.get("_camera_target") if view != null else null
	if not t is Vector3:
		return "aim ?"
	var at := Vector2i(roundi((t as Vector3).x), roundi((t as Vector3).z))
	return "aim %s (%d from my cell)" % [at, World.distance(at, bot.cell())]


func _cp_on_added(n: Node) -> void:
	var key := n.scene_file_path.get_file() if n.scene_file_path != "" else n.get_class()
	_cp_added[key] = int(_cp_added.get(key, 0)) + 1


func _cp_on_post_draw() -> void:
	_cp_post_prev = _cp_post_usec
	_cp_post_usec = Time.get_ticks_usec()


## perf's state for a gap: compiles, the view's build, the arrival card, nodes, the camera.
func _cp_state(bot: Node) -> Dictionary:
	var view: Node = bot.main.get("_client3d")
	var card: Node = bot.main.get("arrival_card")
	var cam: Camera3D = bot.get_viewport().get_camera_3d()
	var fill: Variant = view.get("_fill_jobs") if view != null else null
	var old: Variant = view.get("_old_rooms") if view != null else null
	return {
		"pc": [Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)],
		"build": "building_room %s, ground_filling %s, _fill_jobs %s, _old_rooms %s, the arrival card showing %s" % [view.get("building_room") if view != null else "-", view.get("ground_filling") if view != null else "-",
			(fill as Variant).size() if fill is Array or fill is Dictionary else "-", (old as Variant).size() if old is Array or old is Dictionary else "-", card.get("showing") if card != null else "-"],
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"cam": cam.global_position if cam != null else Vector3.ZERO,
		"added": _cp_added.duplicate(),
	}


func _cp_gap_line(before: Dictionary, after: Dictionary, last_ms: int, ms: int, resume_usec: int) -> String:
	var pc_names := ["canvas", "mesh", "surface", "draw", "specialization"]
	var pc: Array = []
	for i in 5:
		pc.append("%s +%d" % [pc_names[i], int(after["pc"][i]) - int(before["pc"][i])])
	var add: Dictionary = {}
	for k: String in after["added"]:
		var d: int = int(after["added"][k]) - int((before["added"] as Dictionary).get(k, 0))
		if d > 0:
			add[k] = d
	var keys: Array = add.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(add[a]) > int(add[b]))
	var cam_a: Vector3 = before["cam"]
	var cam_b: Vector3 = after["cam"]
	return "gap %d..%d ms (%d ms): (1) pipeline compiles %s; (2) before [%s], after [%s]; (3) nodes %+d, added %s; (4) on the frame after: TIME_PROCESS %.1f ms, TIME_PHYSICS_PROCESS %.1f ms; the last post-draw before the resume %.1f ms before it, the post-draw before that %.1f ms earlier; the camera moved %.2f m ((%.1f, %.1f) -> (%.1f, %.1f))" % [
		last_ms, ms, ms - last_ms, pc, before["build"], after["build"], int(after["nodes"]) - int(before["nodes"]),
		keys.slice(0, 5).map(func(k: String) -> String: return "%s %d" % [k, add[k]]),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		(resume_usec - _cp_post_usec) / 1000.0, (_cp_post_usec - _cp_post_prev) / 1000.0, cam_a.distance_to(cam_b), cam_a.x, cam_a.z, cam_b.x, cam_b.z]


## Her drawn bodies now: every Client3D child whose "Name" plate names her, [node name, x, z, shown]; and my own puppet's [x, z, shown].
func _cr_drawn(bot: Node, who: String) -> Dictionary:
	var view: Node = bot.main.get("_client3d")
	var hers: Array = []
	var mine: Array = []
	var mine_all: Array = []
	if view == null or who == "":
		return {"hers": hers, "mine": mine, "mine_all": mine_all}
	for c: Node in view.get_children():
		if String(c.name).begins_with("Corpse_"):
			continue  # A fallen body, the death look (the coordinator 11-14): counted apart (_cr_corpse_watch), never a second living body.
		# Hers by the puppet's "entity_name" meta (companions: node names are cosmetic; a puppet made while the old one waits to be
		# freed is "@Node3D@n"), or by a plate naming her. Shown = the puppet and, when it has one, its plate.
		var plate: Label3D = c.get_node_or_null("Name") as Label3D
		var ename := str(c.get_meta("entity_name", "")) if c.has_meta("entity_name") else ""
		if c is Node3D and (ename.rstrip("0123456789") == who or (ename == "" and plate != null and who in plate.text)):
			var n3 := c as Node3D
			var cam: Camera3D = bot.get_viewport().get_camera_3d()
			var in_frame: bool = cam != null and cam.is_position_in_frustum(n3.global_position + Vector3(0, 0.9, 0))
			hers.append(["%s [%s]" % [c.name, ename], n3.global_position.x, n3.global_position.z, n3.is_visible_in_tree() and (plate == null or plate.is_visible_in_tree()), in_frame])
		elif c is Node3D and ename.rstrip("0123456789") == "Player":
			var m3 := c as Node3D
			var cam_m: Camera3D = bot.get_viewport().get_camera_3d()
			mine_all.append(["%s [%s]" % [c.name, ename], m3.global_position.x, m3.global_position.z, m3.is_visible_in_tree(), cam_m != null and cam_m.is_position_in_frustum(m3.global_position + Vector3(0, 0.9, 0))])
	var pups: Dictionary = view.get("_puppets")
	if bot.me() != null and pups != null:
		var mp: Node3D = pups.get(bot.me().get_instance_id())
		if mp != null and is_instance_valid(mp):
			mine = [mp.global_position.x, mp.global_position.z, mp.is_visible_in_tree()]
	return {"hers": hers, "mine": mine, "mine_all": mine_all}


## The 6 s after I'm back somewhere, every frame: her entity (tile, position), her drawn bodies and plates, my own drawn body; stills
## held in memory and saved after (a save mid-run stalls the frames being timed).
func _cr_track(bot: Node, label: String, her_before: Vector2i) -> void:
	var tag := "VERIFY compreturn"
	var pet0: GridEntity = _cr_pet(bot)
	var who := str(pet0.name).rstrip("0123456789") if pet0 != null else "Rhea"
	var t0: int = bot.now_msec()
	var marks: Array = [0, 150, 300, 500, 680, 1067, 1415, 2000, 4000]
	var shots: Array = []
	var frames := 0
	var my_first := -1
	var near_ms := -1
	var stale: Array = []
	var stale_in := 0
	var stale_late := 0
	var double: Array = []
	var none_after_me := 0
	var none_spans: Array = []
	var none_from := -1
	var nodes_seen: Dictionary = {}
	var double_in: Array = []
	var mine_double: Array = []
	var names: Dictionary = {}
	var ent_first := ""
	var gaps: Array = []
	var last_ms := 0
	var me_was := "-"
	var placed_frame := -1  # 911's row in frames (the coordinator 11-14).
	var near_frame := -1
	var my_first_frame := -1
	var max_gap := 0
	var gap_before_her := 0
	var gap_after_drawn := 0  # (a): the longest gap after the first frame both bodies are drawn.
	var both_frame := -1
	var return_ms := 0  # The return frame: the gap ending on the first frame both bodies are drawn.
	var blinks_late := 0  # (b): frames after hers is first shown with none of her shown.
	_cp_added.clear()
	var tree := bot.get_tree()
	if not tree.node_added.is_connected(_cp_on_added):
		tree.node_added.connect(_cp_on_added)
	if not RenderingServer.frame_post_draw.is_connected(_cp_on_post_draw):
		RenderingServer.frame_post_draw.connect(_cp_on_post_draw)
	var st_last: Dictionary = _cp_state(bot)
	while bot.now_msec() - t0 < 6000:
		await bot.frames(1)
		var resume_usec := Time.get_ticks_usec()
		frames += 1
		var ms: int = bot.now_msec() - t0
		var this_gap: int = ms - last_ms
		max_gap = maxi(max_gap, this_gap)
		if both_frame >= 0:
			gap_after_drawn = maxi(gap_after_drawn, this_gap)
		var d0: Dictionary = _cr_drawn(bot, who)
		var me_now := "NONE" if (d0["mine"] as Array).is_empty() else ("shown" if bool(d0["mine"][2]) else "HIDDEN")
		var st_now: Dictionary = _cp_state(bot)
		if ms - last_ms > 100:
			gaps.append("%d..%d ms (%d ms; me %s -> %s; %s, low camera %s)" % [last_ms, ms, ms - last_ms, me_was, me_now, _cp_aim(bot), Net.get("camera_low")])
			bot.log_line(tag + " %s (joined, one client) perf: %s" % [label, _cp_gap_line(st_last, st_now, last_ms, ms, resume_usec)])
		st_last = st_now
		last_ms = ms
		me_was = me_now
		var pet: GridEntity = _cr_pet(bot)
		if pet != null:
			names[str(pet.name)] = int(names.get(str(pet.name), 0)) + 1
			if placed_frame < 0 and (Iso.local_to_grid(pet.position) - Vector2(pet.tile)).length() <= 1.5:
				placed_frame = frames
			if ent_first == "":
				ent_first = "%d ms: entity position %s, tile %s" % [ms, _ll_fmt(Iso.local_to_grid(pet.position)), pet.tile]
		var d: Dictionary = _cr_drawn(bot, who)
		var hers: Array = d["hers"]
		var mine: Array = d["mine"]
		var shown: Array = hers.filter(func(h: Array) -> bool: return bool(h[3]))
		for h: Array in hers:
			if not nodes_seen.has(h[0]):
				nodes_seen[h[0]] = "%s first at %d ms (%.1f, %.1f)%s" % [h[0], ms, h[1], h[2], "" if h[3] else " hidden"]
		var me_shown: bool = not mine.is_empty() and bool(mine[2])
		if me_shown and my_first < 0:
			my_first = ms
			my_first_frame = frames
		for h: Array in shown:
			if her_before.x >= 0 and Vector2(float(h[1]) - her_before.x, float(h[2]) - her_before.y).length() <= 1.5 and World.distance(her_before, bot.cell()) > 3:
				stale.append("%d ms %s at (%.1f, %.1f)" % [ms, h[0], h[1], h[2]])
				stale_in += 1 if bool(h[4]) else 0
				stale_late += 1 if frames > 1 else 0
			if near_ms < 0 and me_shown and Vector2(float(h[1]) - float(mine[0]), float(h[2]) - float(mine[1])).length() <= 2.0:
				near_ms = ms
				near_frame = frames
				gap_before_her = this_gap
		var mine_in: Array = (d["mine_all"] as Array).filter(func(h: Array) -> bool: return bool(h[3]) and bool(h[4]))
		if mine_in.size() >= 2:
			mine_double.append("%d ms %s" % [ms, mine_in.map(func(h: Array) -> String: return "%s (%.1f, %.1f)" % [h[0], h[1], h[2]])])
		if shown.size() >= 2:
			double.append("%d ms %s" % [ms, shown.map(func(h: Array) -> String: return "%s (%.1f, %.1f)%s" % [h[0], h[1], h[2], " IN FRAME" if h[4] else " off frame"])])
			if shown.filter(func(h: Array) -> bool: return bool(h[4])).size() >= 2:
				double_in.append("%d ms" % ms)
		if both_frame < 0 and my_first_frame >= 0 and near_frame >= 0:
			both_frame = frames
			return_ms = this_gap
		if my_first >= 0 and shown.is_empty():
			none_after_me += 1
			blinks_late += 1 if near_frame >= 0 else 0
			if none_from < 0:
				none_from = ms
		elif none_from >= 0:
			none_spans.append("%d..%d ms" % [none_from, ms])
			none_from = -1
		if not marks.is_empty() and ms >= int(marks[0]):
			while not marks.is_empty() and ms >= int(marks[0]):
				marks.pop_front()
			var note := _cp_aim(bot) + "; %d ms: her entity %s, tile %s; her drawn %s; me drawn %s at %s" % [ms, "%s at %s" % [pet.name, _ll_fmt(Iso.local_to_grid(pet.position))] if pet != null else "NOT SEEN", pet.tile if pet != null else Vector2i(-1, -1),
				hers.map(func(h: Array) -> String: return "%s (%.1f, %.1f)%s%s" % [h[0], h[1], h[2], "" if h[3] else " HIDDEN", " IN FRAME" if h[4] else " off frame"]), "(%.1f, %.1f)%s" % [mine[0], mine[1], "" if mine[2] else " HIDDEN"] if not mine.is_empty() else "NONE", bot.cell()]
			bot.log_line(tag + " %s %s" % [label, note])
			shots.append(["compreturn_%s_%04dms" % [label, ms], bot.get_viewport().get_texture().get_image(), note])
	if none_from >= 0:
		none_spans.append("%d..6000 ms" % none_from)
	if tree.node_added.is_connected(_cp_on_added):
		tree.node_added.disconnect(_cp_on_added)
	if RenderingServer.frame_post_draw.is_connected(_cp_on_post_draw):
		RenderingServer.frame_post_draw.disconnect(_cp_on_post_draw)
	for sh: Array in shots:
		var img: Image = sh[1]
		if img != null and not img.is_empty():
			img.save_png(str(bot.out_dir).path_join("%s.png" % sh[0]))
	bot.log_line(tag + " %s (joined, one client): frame gaps over 100 ms %s" % [label, gaps if not gaps.is_empty() else "none"])
	bot.log_line(tag + " %s (joined, one client): two of MY bodies in frame at once in %d frames %s" % [label, mine_double.size(), mine_double.slice(0, 3) + mine_double.slice(-1) if not mine_double.is_empty() else []])
	bot.log_line(tag + " %s (joined, one client): %d frames in 6 s; her entity first %s; her body's entity names %s; my body first drawn at %d ms; hers shown within 2 of mine from %d ms; her drawn nodes %s; shown at her old spot %s in %d frames %s; two of her shown at once in %d frames %s (%s); after mine is drawn, frames with no plate of hers shown %d %s" % [
		label, frames, ent_first, names, my_first, near_ms, nodes_seen.values(), her_before, stale.size(), stale.slice(0, 4), double.size(), double.slice(0, 4), ("from %s to %s" % [double[0].get_slice(" ", 0), double[-1].get_slice(" ", 0)] if not double.is_empty() else "never") + "; both IN FRAME in %d frames %s" % [double_in.size(), double_in.slice(0, 3) + double_in.slice(-1) if not double_in.is_empty() else []], none_after_me, none_spans.slice(0, 6)])
	# 911's return row in frames, with the frame gap and her frames after mine logged beside it (the coordinator 11-14).
	var after_placed := near_frame - placed_frame if near_frame >= 0 and placed_frame >= 0 else -1
	var after_mine := near_frame - my_first_frame if near_frame >= 0 and my_first_frame >= 0 else -1
	var gap_cap := 100
	bot.log_line(tag + " %s (joined, one client) frames: her entity placed at frame %d, her body shown within 2 of mine at frame %d (%d after placed), mine first at frame %d (hers %d frames after mine); the gap before her first frame %d ms; the longest gap %d ms (cap %d)" % [
		label, placed_frame, near_frame, after_placed, my_first_frame, after_mine, gap_before_her, max_gap, gap_cap])
	if label.begins_with("fall"):
		bot.expect(after_placed >= 0 and after_placed <= 1, tag + ": %s: her body shown within 2 of mine on the first frame after her entity is placed (%d frames after; %d frames after mine; gap there %d ms) (one client)" % [label, after_placed, after_mine, gap_before_her])
		bot.log_line(tag + " %s (joined, one client) the return frame: %d ms (the gap ending on frame %d, the first with both bodies drawn); the longest gap after it %d ms; plate missing %d frames before her first, %d after" % [label, return_ms, both_frame, gap_after_drawn, none_after_me - blinks_late, blinks_late])
		bot.expect(both_frame >= 0 and gap_after_drawn <= gap_cap, tag + ": %s: no frame gap over %d ms after both our bodies are drawn (longest %d ms) (one client)" % [label, gap_cap, gap_after_drawn])
		if label == "fall":
			bot.expect(return_ms <= 400, tag + ": fall: the first return frame (her puppet's cold build) no longer than 400 ms (%d ms) (one client)" % return_ms)
		else:
			bot.log_line(tag + " %s: the return frame %d ms, logged; its bound waits the coordinator (11-14), not a row" % [label, return_ms])
	_cr_last = {"blinks_late": blinks_late, "blinks_early": none_after_me - blinks_late, "mine_double": mine_double.size(), "names": names.keys(), "at_old": stale.size(), "at_old_in": stale_in, "at_old_late": stale_late, "double": double.size(), "double_in": double_in.size(), "blinks": none_after_me, "near_after_me": near_ms - my_first if near_ms >= 0 and my_first >= 0 else -1}


## fall3: the ordinary camera at its FARTHEST zoom; I walk about 11 cells from the temple, she follows, I fall; back at the temple she
## is re-sent from 9-12 off, an old spot the frame holds at this zoom.
func _cr_fall_far(bot: Node, tag: String) -> void:
	await _cr_fall_off(bot, tag, "fall3_far", false, true)
	bot.expect(int(_cr_last.get("double_in", 1)) == 0, tag + ": fall3 (farthest zoom, her old spot in frame): never two of her IN FRAME at once (one client)")
	# pc-character 11-13: fall2 again under the low camera (a body is drawn only within NEAR_TILES of the camera's aim).
	await _cr_fall_off(bot, tag, "fall4_low", true, false)
	bot.expect(int(_cr_last.get("double_in", 1)) == 0, tag + ": fall4 (low camera, nearest): never two of her IN FRAME at once (one client)")
	# companions 11-13: the worst case, her old spot straight up-screen at the farthest zoom.
	await _cr_fall_off(bot, tag, "fall5_ahead", false, true, true)
	bot.expect(int(_cr_last.get("double_in", 1)) == 0, tag + ": fall5 (farthest zoom, her old spot straight up-screen): never two of her IN FRAME at once (one client)")


func _cr_fall_off(bot: Node, tag: String, label: String, low: bool, farthest: bool, ahead := false) -> void:
	var view: Node = bot.main.get("_client3d")
	if view == null:
		return
	Net.set_camera_low(low, false)
	var consts: Dictionary = (view.get_script() as Script).get_script_constant_map()
	var far: float = float(consts.get("ZOOM_MAX", 1.1)) if farthest else (float(consts.get("LOW_ZOOM_MIN", 0.4)) if low else float(consts.get("ZOOM_MIN", 0.5)))
	view.set("_zoom_to", far)
	view.set("zoom", far)
	await bot.seconds(1.0)
	var temple: Vector2i = bot.cell()
	var off := Vector2i(-1, -1)
	var cands: Array = [temple + Vector2i(11, 0), temple + Vector2i(-11, 0), temple + Vector2i(0, 11), temple + Vector2i(0, -11), temple + Vector2i(8, 8), temple + Vector2i(-8, 8)]
	if ahead:
		# Up-screen: the camera's forward, flattened onto the ground (x/z are the grid's).
		var cam0: Camera3D = bot.get_viewport().get_camera_3d()
		var fwd := Vector2(-cam0.global_transform.basis.z.x, -cam0.global_transform.basis.z.z).normalized() if cam0 != null else Vector2(0, -1)
		cands = []
		for dist: int in [11, 10, 12, 9, 13]:
			for side: int in [0, 1, -1, 2, -2]:
				var v := fwd * dist + Vector2(-fwd.y, fwd.x) * side
				cands.append(temple + Vector2i(roundi(v.x), roundi(v.y)))
	for c: Vector2i in cands:
		for k in (1 if ahead else 3):
			var cc: Vector2i = c + Vector2i(k, 0)
			if World.is_walkable(cc):
				off = cc
				break
		if off.x >= 0:
			break
	if off.x >= 0:
		await bot.walk_to(off, 0, 25.0)
		await bot.until(func() -> bool: return _cr_pet(bot) != null and World.distance(_cr_pet(bot).tile, bot.cell()) <= 2, 20.0)
		await bot.seconds(1.5)
	var pet: GridEntity = _cr_pet(bot)
	var where: Vector2i = bot.cell()
	if ahead:
		var cam1: Camera3D = bot.get_viewport().get_camera_3d()
		bot.log_line(tag + " %s: up-screen cell chosen %s (from the temple %s, %d off); I stand at %s, she at %s" % [label, off, temple, World.distance(off, temple) if off.x >= 0 else -1, where, pet.tile if pet != null else Vector2i(-1, -1)])
	bot.log_line(tag + " %s (low camera %s, zoom %.2f): the temple %s, me at %s (%d from it), she at %s; console: %s" % [label, Net.get("camera_low"), float(view.get("zoom")), temple, where, World.distance(where, temple),
		pet.tile if pet != null else Vector2i(-1, -1), await bot.admin("hp Tourbot 0")])
	var me_before: int = bot.me().get_instance_id() if bot.me() != null else 0
	if not await bot.until(func() -> bool: return bot.me() != null and bot.me().get_instance_id() != me_before and int(bot.me().hp) > 0, 120.0):
		bot.log_line(tag + " %s: not back within 120 s" % label)
		return
	view.set("_zoom_to", far)
	view.set("zoom", far)
	if ahead and pet != null:
		var cam2: Camera3D = bot.get_viewport().get_camera_3d()
		var spot := Vector3(pet.tile.x, 0.9, pet.tile.y)
		var vs: Vector2 = bot.get_viewport().get_visible_rect().size
		var sp: Vector2 = cam2.unproject_position(spot) if cam2 != null else Vector2(-1, -1)
		bot.log_line(tag + " %s: back at %s; her old spot %s on screen at (%.2f, %.2f) of the view (0..1 is inside), in the frustum %s" % [label, bot.cell(), pet.tile, sp.x / vs.x, sp.y / vs.y, cam2.is_position_in_frustum(spot) if cam2 != null else false])
	await _cr_track(bot, label, pet.tile if pet != null else Vector2i(-1, -1))
	bot.log_line(tag + " %s: two of her shown in %d frames, both in frame in %d" % [label, int(_cr_last.get("double", -1)), int(_cr_last.get("double_in", -1))])


## After a fall: my fallen body (Corpse_Player<n>, Client3D._fall) watched till it goes, up to 15 s more: when it was last seen, that it
## sank and went (the coordinator 11-14: a corpse that never goes would be a fault). Times are from this call (the 6 s track before it).
func _cr_corpse_watch(bot: Node, tag: String, label: String) -> void:
	var view: Node = bot.main.get("_client3d")
	if view == null:
		return
	var t0: int = bot.now_msec()
	var seen := false
	var last_ms := -1
	var low_y := INF
	var at := ""
	while bot.now_msec() - t0 < 15000:
		var corpses: Array = view.get_children().filter(func(c: Node) -> bool: return String(c.name).begins_with("Corpse_Player") and c is Node3D)
		if not corpses.is_empty():
			seen = true
			last_ms = bot.now_msec() - t0
			var n3 := corpses[0] as Node3D
			low_y = minf(low_y, n3.global_position.y)
			at = "(%.1f, %.1f)" % [n3.global_position.x, n3.global_position.z]
		elif seen:
			break
		await bot.seconds(0.1)
	var gone: bool = seen and bot.now_msec() - t0 < 15000
	bot.log_line("%s %s my corpse (joined): seen %s at %s; last seen %d ms after the 6 s track (so about %.1f s after I was back); gone %s; lowest y %s" % [tag, label, seen, at, last_ms,
		6.0 + last_ms / 1000.0, gone, low_y])
	if seen:
		bot.expect(gone, "%s: %s my fallen body sinks and goes (last seen %.1f s after I was back; CORPSE_SECONDS 8) (one client)" % [tag, label, 6.0 + last_ms / 1000.0])


func _compahead(bot: Node) -> void:
	var tag := "VERIFY compahead"
	await bot.admin("hour 11")
	if not bot.expect(await bot.until(func() -> bool: return _cr_pet(bot) != null, 20.0), tag + ": my companion seen"):
		return
	# To the temple first: a fall where I stand (she beside me, so no far re-send), back at the temple.
	var me_before: int = bot.me().get_instance_id()
	bot.log_line(tag + " to the temple: %s" % await bot.admin("hp Tourbot 0"))
	if not bot.expect(await bot.until(func() -> bool: return bot.me() != null and bot.me().get_instance_id() != me_before and int(bot.me().hp) > 0, 120.0), tag + ": back at the temple"):
		return
	await bot.until(func() -> bool: return _cr_pet(bot) != null and World.distance(_cr_pet(bot).tile, bot.cell()) <= 2, 20.0)
	await bot.seconds(2.0)
	await _cr_fall_off(bot, tag, "fall5_ahead", false, true, true)
	bot.expect(int(_cr_last.get("double_in", 1)) == 0, tag + ": fall5 (farthest zoom, her old spot straight up-screen): never two of her IN FRAME at once (one client)")
	bot.expect(int(_cr_last.get("mine_double", 1)) == 0, tag + ": fall5: never two of my LIVING bodies IN FRAME at once, a lying Corpse_ apart (one client)")
	await _cr_corpse_watch(bot, tag, "fall5")
	bot.log_line(tag + " verdict (joined, one client): server script errors %d; two of her shown %d frames, both in frame %d" % [bot.server_lines("SCRIPT ERROR").size(), int(_cr_last.get("double", -1)), int(_cr_last.get("double_in", -1))])


func _compreturn(bot: Node) -> void:
	var tag := "VERIFY compreturn"
	await bot.admin("hour 11")
	await bot.until(func() -> bool: return _cr_pet(bot) != null, 20.0)
	var pet: GridEntity = _cr_pet(bot)
	if not bot.expect(pet != null, tag + ": my companion seen"):
		return
	var view: Node = bot.main.get("_client3d")
	if view != null:
		Net.set_camera_low(true, false)
		_look_zoom(bot, view)
	# (1) The move: 40+ cells off on walkable ground. The console's move re-joins me there "(back)", a return of its own.
	var far := Vector2i(-1, -1)
	for c: Vector2i in [pet.tile + Vector2i(-45, 0), pet.tile + Vector2i(0, -45), pet.tile + Vector2i(45, 0), pet.tile + Vector2i(0, 45), pet.tile + Vector2i(-35, -35)]:
		for r in 4:
			var cc: Vector2i = c + Vector2i(r, r)
			if World.is_walkable(cc):
				far = cc
				break
		if far.x >= 0:
			break
	var her_at: Vector2i = pet.tile
	var home: Vector2i = bot.cell()
	bot.log_line(tag + " before the move: me at %s, she at %s; console: %s" % [home, her_at, await bot.admin("move Tourbot %d %d wilds" % [far.x, far.y])])
	await bot.until(func() -> bool: return bot.me() != null and World.distance(bot.cell(), far) <= 1, 10.0)
	bot.log_line(tag + " moved: me %s at %s (%d cells from where she stood); the server %s" % [bot.me().name if bot.me() != null else "-", bot.cell(), World.distance(bot.cell(), her_at),
		bot.server_lines("[net] Tourbot").slice(-2) + bot.server_lines("[spawn] ").slice(-3)])
	await _cr_track(bot, "move", her_at)
	await bot.until(func() -> bool: return bot.me() != null and not bool(bot.me().get("protected")), 25.0)  # The arrival shelter (661, 60 ticks) over before the blow (coordinator 11-14).
	# (2) The fall: she has come to me (or not); I fall here and come back at the temple, far from her.
	pet = _cr_pet(bot)
	var her_fall: Vector2i = pet.tile if pet != null else Vector2i(-1, -1)
	var where: Vector2i = bot.cell()
	var zone_fell: String = bot.zone()
	bot.log_line(tag + " before the fall: me at %s in %s, she at %s; console: %s" % [where, zone_fell, her_fall, await bot.admin("hp Tourbot 0")])
	var back: bool = await bot.until(func() -> bool: return bot.me() != null and World.distance(bot.cell(), where) > 6, 120.0)
	if not bot.expect(back, tag + ": I came back away from where I fell"):
		return
	bot.log_line(tag + " back in %s (fell in %s: %s): me %s at %s (tick %d), %d cells from where she stood; the server %s" % [bot.zone(), zone_fell, "the same zone" if bot.zone() == zone_fell else "ANOTHER ZONE", bot.me().name, bot.cell(), World.tick, World.distance(bot.cell(), her_fall) if her_fall.x >= 0 else -1,
		bot.server_lines("[spawn] ").slice(-4)])
	bot.log_line(tag + " (a note, not a row: the temple is %d cells from where she stood)" % (World.distance(bot.cell(), her_fall) if her_fall.x >= 0 else -1))
	await _cr_track(bot, "fall", her_fall)
	bot.expect(int(_cr_last.get("at_old_in", 1)) == 0 and int(_cr_last.get("at_old_late", 1)) == 0, tag + ": after the fall no body of hers at her old spot in frame, and none at all after the first frame (the coordinator 11-14; %d frames, %d in frame, %d after the first) (one client)" % [int(_cr_last.get("at_old", -1)), int(_cr_last.get("at_old_in", -1)), int(_cr_last.get("at_old_late", -1))])
	bot.expect(int(_cr_last.get("double", 1)) == 0, tag + ": after the fall never two of her shown at once (one client)")
	bot.expect(int(_cr_last.get("blinks_late", 1)) == 0 and int(_cr_last.get("blinks_early", 2)) <= 1, tag + ": after my body is drawn, her plate shown in every frame but the one frame before her body is first shown (the coordinator 11-14, (b)) (one client)")
	# The 200 ms row is now in frames, in _cr_track at every fall (the coordinator 11-14).
	# 705 amended (2): brought back on the temple's west doorstep (189,201), she is put on my side of the door, never in at (190,201).
	var pet_side := _cr_pet(bot)
	if pet_side != null:
		var mine_in := Companion.building_at(bot.cell())
		var hers_in := Companion.building_at(pet_side.tile)
		bot.log_line("%s her return cell (joined): me at %s (in %s), she at %s (in %s), %d apart" % [tag, bot.cell(), mine_in.get("slot", "outdoors") if not mine_in.is_empty() else "outdoors",
			pet_side.tile, hers_in.get("slot", "outdoors") if not hers_in.is_empty() else "outdoors", World.distance(bot.cell(), pet_side.tile)])
		bot.expect(pet_side.tile != Vector2i(190, 201) and (not mine_in.is_empty() or hers_in.is_empty()), "%s: brought back, she stands on my side of the temple's door, not inside (she %s, me %s) (one client)" % [tag, pet_side.tile, bot.cell()])
	# The coordinator 11-13: what a player sees on being brought back at the temple with the ORDINARY camera (camera_low off, its
	# default) at the nearest zoom: a second fall at the temple, the same 6 s of frames and stills (no rows; the rows above stand).
	var view2: Node = bot.main.get("_client3d")
	if view2 != null:
		Net.set_camera_low(false, false)
		_look_zoom(bot, view2)
	await bot.seconds(1.0)
	# companions 11-13: her old spot IN VIEW. I walk about 11 cells from the temple, she follows, I fall there: back at the temple
	# she is re-sent from 9-12 cells off (past REJOIN_NEAR 8), where the old puppet (DEPARTED_SECONDS 0.5) would still show.
	var temple: Vector2i = bot.cell()
	var off := Vector2i(-1, -1)
	for c: Vector2i in [temple + Vector2i(11, 0), temple + Vector2i(-11, 0), temple + Vector2i(0, 11), temple + Vector2i(0, -11), temple + Vector2i(8, 8), temple + Vector2i(-8, 8)]:
		for k in 3:
			var cc: Vector2i = c + Vector2i(k, 0)
			if World.is_walkable(cc):
				off = cc
				break
		if off.x >= 0:
			break
	if off.x >= 0:
		await bot.walk_to(off, 0, 25.0)
		await bot.until(func() -> bool: return _cr_pet(bot) != null and World.distance(_cr_pet(bot).tile, bot.cell()) <= 2, 20.0)
		await bot.seconds(1.5)
	var pet2: GridEntity = _cr_pet(bot)
	var where2: Vector2i = bot.cell()
	bot.log_line(tag + " fall2 set up: the temple %s, me now at %s (%d from it), she at %s (%d from the temple)" % [temple, where2, World.distance(where2, temple),
		pet2.tile if pet2 != null else Vector2i(-1, -1), World.distance(pet2.tile, temple) if pet2 != null else -1])
	bot.log_line(tag + " fall2 (ordinary camera, low %s, zoom %.2f): me at %s, she at %s; console: %s" % [Net.get("camera_low"), float(view2.get("zoom")) if view2 != null and view2.get("zoom") != null else -1.0, where2,
		pet2.tile if pet2 != null else Vector2i(-1, -1), await bot.admin("hp Tourbot 0")])
	# Back at the temple again: my body re-joined (the same cell is possible), so wait for my entity to change.
	var me_before: int = bot.me().get_instance_id() if bot.me() != null else 0
	if await bot.until(func() -> bool: return bot.me() != null and bot.me().get_instance_id() != me_before and int(bot.me().hp) > 0, 120.0):
		await _cr_track(bot, "fall2_ordinary", pet2.tile if pet2 != null else Vector2i(-1, -1))
		bot.log_line(tag + " fall2: two of her shown in %d frames, both in frame in %d" % [int(_cr_last.get("double", -1)), int(_cr_last.get("double_in", -1))])
		bot.expect(int(_cr_last.get("double_in", 1)) == 0, tag + ": fall2 (nearest zoom): never two of her IN FRAME at once (one client)")
		await _cr_fall_far(bot, tag)
	else:
		bot.log_line(tag + " fall2: not back within 120 s")
	bot.log_line(tag + " verdict (joined): server script errors %d; the server's waited lines %s" % [bot.server_lines("SCRIPT ERROR").size(), bot.server_lines("waited at")])



# --- longburst (combat 11-13): a burst of stills round each landing of my axe, joined ------------------------------------------

func _lb_gap(bot: Node, foe_name: String) -> float:
	for e: GridEntity in bot.seen():
		if is_instance_valid(e) and String(e.name) == foe_name and bot.me() != null:
			return (Iso.local_to_grid(e.position) - Iso.local_to_grid(bot.me().position)).length()
	return -1.0


func _longburst(bot: Node) -> void:
	var tag := "VERIFY longburst"
	await bot.admin("hour 10")
	var me_name := str(bot.me().name)
	if str(World.wielded(bot.me())) != "battle_axe":
		bot.log_line(tag + " console: %s" % await bot.admin("give Tourbot battle_axe"))
		await bot.seconds(1.5)
		var ax := _slot_exact(bot, "battle_axe")
		if ax >= 0 and ax != Items.RIGHT_HAND:
			bot.main.pack_panel.drop(bot.me(), ax, bot.me(), Items.RIGHT_HAND)
			await bot.seconds(1.0)
	bot.log_line(tag + " console (the hp verb): %s" % await bot.admin("hp %s 20" % me_name))
	var is_foe := func(e: GridEntity) -> bool: return String(e.name).begins_with("Foe") and not e is Player and is_instance_valid(e) and int(e.get("hp")) > 0
	await bot.until(func() -> bool: return bot.seen().any(is_foe), 15.0)
	var delay := int(World.display_delay_ticks)
	bot.log_line(tag + " set up: %s; the foes %s; display delay %d ticks" % [_hands_line(bot), bot.seen().filter(is_foe).map(func(e: GridEntity) -> String: return "%s %s" % [bot.label(e), e.tile]), delay])
	if not bot.expect(bot.seen().any(is_foe), tag + ": a test foe seen"):
		return
	var view: Node = bot.main.get("_client3d")
	if view != null:
		Net.set_camera_low(true, false)
		_look_zoom(bot, view)
	var wind_key := "windup: %s winds up at " % me_name
	# (4) every "winding" of mine as my client gets it: [ms, ticks, World.tick].
	_lb_winds.clear()
	var on_wind := func(_dir: Vector2i, ticks: int) -> void: _lb_winds.append([Time.get_ticks_msec(), ticks, World.tick])
	if bot.me().has_signal("winding"):
		bot.me().winding.connect(on_wind)
	# (6) the ping: ENet's round trip to the server, and an admin call's.
	var rtt := -1
	var mp: MultiplayerPeer = bot.multiplayer.multiplayer_peer
	if mp is ENetMultiplayerPeer:
		var sp: ENetPacketPeer = (mp as ENetMultiplayerPeer).get_peer(1)
		if sp != null:
			rtt = int(sp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	var a0: int = Time.get_ticks_msec()
	await bot.admin("hour 10")
	bot.log_line(tag + " (6) ping: ENet round trip %d ms; an admin call %d ms; the server on 127.0.0.1" % [rtt, Time.get_ticks_msec() - a0])
	var seen_winds: Dictionary = {}
	var done: Array = []
	var last_click := 0
	var t0: int = bot.now_msec()
	var long_n := 0
	var plain_n := 0
	while bot.now_msec() - t0 < 200000 and bot.me() != null and (long_n < 4 or plain_n < 2) and done.size() < 10:
		await bot.frames(1)
		if bot.me() == null:
			break
		if int(bot.me().hp) < 8:
			await bot.admin("hp %s 20" % me_name)
		var foes: Array = bot.seen().filter(is_foe)
		if foes.is_empty():
			await bot.seconds(1.0)
			if bot.seen().filter(is_foe).is_empty():
				break
			continue
		foes.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return World.distance(a.tile, bot.cell()) < World.distance(b.tile, bot.cell()))
		var him: GridEntity = foes[0]
		var now: int = bot.now_msec()
		var d := World.distance(him.tile, bot.cell())
		if d <= 2 and now - last_click > 900:
			last_click = now
			bot.click(him.tile)
		elif d > 2 and now - last_click > 1500:
			last_click = now
			bot.main._move_click(bot.me(), him.tile)
		for l: String in bot.server_lines(wind_key):
			if seen_winds.has(l):
				continue
			seen_winds[l] = true
			var n := int(l.get_slice("[tick ", 1).get_slice("]", 0))
			var after := l.get_slice(wind_key, 1)
			var foe_name := after.get_slice(",", 0).strip_edges()
			var k := int(after.get_slice(", ", 1).get_slice(" ticks", 0))
			var land := n + k
			if World.tick - delay > land - 1:
				bot.log_line(tag + " wind-up at tick %d on %s, lands %d: read at drawn tick %d, too late for L-1; skipped" % [n, foe_name, land, World.tick - delay])
				continue
			var row: Dictionary = await _lb_watch(bot, view, foe_name, land, delay, done.size() + 1)
			row["strike"] = bot.server_lines("[tick %d] windup: %s at (" % [land, me_name]).slice(0, 1)
			var is_long: bool = float(row.get("gap_at_l", -1.0)) >= 1.9
			if is_long:
				long_n += 1
			else:
				plain_n += 1
			done.append(row)
			bot.log_line(tag + " (joined) landing %d on %s (%s): %s; the strike line %s" % [done.size(), foe_name, "LONG, drawn gap 1.9+" if is_long else "ordinary", row["line"], row["strike"]])
			break
	bot.log_line(tag + " verdict (joined): server script errors %d; %d landings watched, %d long (drawn gap 1.9+ at L), %d ordinary; his reaction leads my lowest axe head by more than 2 frames in %d; my strikes %d; display delay %d" % [
		bot.server_lines("SCRIPT ERROR").size(), done.size(), long_n, plain_n, done.filter(func(r: Dictionary) -> bool: return int(r.get("lead", -99)) > 2).size(),
		bot.server_lines("windup: %s at (" % me_name).size(), delay])
	bot.expect(not done.is_empty(), tag + ": a landing watched frame by frame")
	if bot.me() != null and bot.me().has_signal("winding") and bot.me().winding.is_connected(on_wind):
		bot.me().winding.disconnect(on_wind)


var _lb_winds: Array = []


## One landing at L, every frame from now to drawn L+8: the drawn gap, my axe head's lowest point, his first reaction (a hit clip on
## his rig, a rock of his Body, or the struck news on the client, whichever first). Stills held in memory at drawn L-1..L+4 and saved
## after: a save mid-swing would stall the frames being timed.
func _lb_watch(bot: Node, view: Node, foe_name: String, land: int, delay: int, k: int) -> Dictionary:
	var puppets: Dictionary = view.get("_puppets") if view != null else {}
	var combat_at: Dictionary = view.get("_combat_at") if view != null else {}
	var hit_clips: Array = ["Hit_Chest", "Hit_Head", "Hit_Shoulder_L", "Hit_Shoulder_R"]
	var him: GridEntity = null
	for e: GridEntity in bot.seen():
		if is_instance_valid(e) and String(e.name) == foe_name:
			him = e
	var my_pup: Node3D = puppets.get(bot.me().get_instance_id()) if bot.me() != null else null
	var his_pup: Node3D = puppets.get(him.get_instance_id()) if him != null else null
	var hand: Node3D = null
	if my_pup != null and my_pup.has_meta("sockets"):
		hand = (my_pup.get_meta("sockets") as Dictionary).get("hand_r")
	var his_body: Node3D = his_pup.get_node_or_null("Body") as Node3D if his_pup != null else null
	var body_rest: Vector3 = his_body.position if his_body != null else Vector3.ZERO
	var him_id: int = him.get_instance_id() if him != null else 0
	var news_before: int = int(combat_at.get(him_id, -1))
	var low_y := INF
	var low: Array = []
	var react: Array = []
	var first_l: Array = []
	var gap_at_l := -1.0
	var shots: Array = []
	var want: Array = [-1, 0, 1, 2, 3, 4]
	var frames: Array = []
	var wind: Array = _lb_winds[-1] if not _lb_winds.is_empty() else []
	var my_rig: Variant = my_pup.get_meta("rig") if my_pup != null and my_pup.has_meta("rig") else null
	var rig_off: int = Time.get_ticks_msec() - AnimRig.now_msec()  # the rig's clock to the ticks clock
	var contact: Array = []
	var gap_contact := -1.0
	var gap_contact15 := -1.0
	while World.tick - delay <= land + 8 and bot.me() != null:
		await bot.frames(1)
		var f := Engine.get_process_frames()
		var ms := Time.get_ticks_msec()
		var drawn := World.tick - delay
		var gap := _lb_gap(bot, foe_name)
		if my_rig != null and contact.is_empty():
			var c_ms: int = int(my_rig.get("contact_msec"))
			if c_ms > 0 and c_ms + rig_off > int(wind[0] if not wind.is_empty() else 0):
				contact = [c_ms + rig_off, str(my_rig.call("playing"))]
		if not contact.is_empty() and gap_contact < 0.0 and ms >= int(contact[0]):
			gap_contact = gap
		if not contact.is_empty() and gap_contact15 < 0.0 and ms >= int(contact[0]) + 150:
			gap_contact15 = gap
		if drawn >= land and first_l.is_empty():
			first_l = [f, ms, drawn, World.tick]
			gap_at_l = gap
		# My axe head: the lowest point of what my right hand holds (its meshes' world boxes).
		if hand != null and is_instance_valid(hand):
			var y := INF
			for m: Node in hand.find_children("*", "VisualInstance3D", true, false):
				var vi := m as VisualInstance3D
				var box: AABB = vi.global_transform * vi.get_aabb()
				y = minf(y, box.position.y)
			if y < low_y:
				low_y = y
				low = [f, ms, drawn, World.tick]
		# His reaction: whichever shows first.
		if react.is_empty() and his_pup != null and is_instance_valid(his_pup):
			var rig: Variant = his_pup.get_meta("rig") if his_pup.has_meta("rig") else null
			var clip: String = str(rig.call("playing")) if rig != null else ""
			var why := ""
			if clip in hit_clips:
				why = "hit clip %s" % clip
			elif his_body != null and is_instance_valid(his_body) and (his_body.position - body_rest).length() > 0.01:
				why = "his Body rocked %.3f" % (his_body.position - body_rest).length()
			elif him_id != 0 and int(combat_at.get(him_id, -1)) != news_before:
				why = "the struck news (thud timer and flinch timer set)"
			if why != "":
				react = [f, ms, drawn, World.tick, why]
		if not want.is_empty() and drawn >= land + int(want[0]):
			while not want.is_empty() and drawn >= land + int(want[0]):
				want.pop_front()
			var img := bot.get_viewport().get_texture().get_image()
			shots.append(["lb%d_t%d_L%+d_%s" % [k, land, drawn - land, "hold" if drawn < land else "strike"], img, f, drawn, gap])
		frames.append(f)
	var saved: Array = []
	for sh: Array in shots:
		var path: String = str(bot.out_dir).path_join("%s.png" % sh[0])
		var img2: Image = sh[1]
		if img2 != null and not img2.is_empty() and img2.save_png(path) == OK:
			saved.append("%s (frame %d, drawn tick %d, gap %.2f)" % [sh[0], sh[2], sh[3], sh[4]])
	var lead := -99
	if not react.is_empty() and not low.is_empty():
		lead = int(low[0]) - int(react[0])
	var line4 := "(4) my winding arrived %s; (5) my rig's strike contact %s; drawn gaps: at the first frame with World.tick = L + delay %.2f, at my rig's contact %.2f, at contact + 150 ms (his drawn contact) %.2f; " % [
		"at %d ms, %d ticks, World.tick %d (so contact due %d ms)" % [wind[0], wind[1], wind[2], int(wind[0]) + int(wind[1]) * 100] if not wind.is_empty() else "NOT SEEN",
		"at %d ms (%s), %+d ms from the winding" % [contact[0], contact[1], int(contact[0]) - int(wind[0])] if not contact.is_empty() and not wind.is_empty() else ("at %d ms (%s)" % contact if not contact.is_empty() else "NOT READ"),
		gap_at_l, gap_contact, gap_contact15]
	var line := line4 + "L %d; (1) the first frame drawing tick L: %s; (2) his reaction: %s; (3) my axe head lowest: %s; (2) leads (3) by %s frames; drawn gap at L %.2f; frames %d..%d; stills %s" % [
		land, "frame %d, %d ms (server tick %d then)" % [first_l[0], first_l[1], first_l[3]] if not first_l.is_empty() else "-",
		"frame %d, %d ms, drawn tick %d (server tick %d), by %s" % react if not react.is_empty() else "NOT SEEN",
		"frame %d, %d ms, drawn tick %d (server tick %d)" % low if not low.is_empty() else "NOT READ (no hand socket)", str(lead) if lead > -99 else "-", gap_at_l,
		frames.min() if not frames.is_empty() else -1, frames.max() if not frames.is_empty() else -1, saved]
	return {"line": line, "gap_at_l": gap_at_l, "lead": lead}


## combat 11-13: the two bodies on this frame, for whether Client3D._told_reach found her (it looks only at his tile + facing).
func _lc_bodies(bot: Node, src: GridEntity) -> String:
	var view: Node = bot.main.get("_client3d")
	var pups: Dictionary = view.get("_puppets") if view != null else {}
	var me: GridEntity = bot.me()
	var mine: Node3D = pups.get(me.get_instance_id()) if me != null else null
	var his: Node3D = pups.get(src.get_instance_id()) if src != null and is_instance_valid(src) else null
	var out := "; BODIES: my free_pos %s, my tile %s, my puppet %s" % [me.get("free_pos") if me != null else "-", me.tile if me != null else "-",
		"(%.3f, %.3f)" % [mine.global_position.x, mine.global_position.z] if mine != null else "-"]
	if src != null and is_instance_valid(src):
		out += "; his tile %s, facing %s, the cell he faces holds %s" % [src.tile, src.facing, World.get_entity_at(src.tile + src.facing).name if World.get_entity_at(src.tile + src.facing) != null else "nothing"]
		if his != null:
			out += "; his puppet (%.3f, %.3f), off his cell (%.3f, %.3f), %.3f" % [his.global_position.x, his.global_position.z, his.global_position.x - src.tile.x, his.global_position.z - src.tile.y,
				Vector2(his.global_position.x - src.tile.x, his.global_position.z - src.tile.y).length()]
		if his != null and mine != null:
			out += "; puppets centre to centre %.3f" % Vector2(his.global_position.x - mine.global_position.x, his.global_position.z - mine.global_position.z).length()
		# crouch_open3: the roots never move; a told thrust tweens the puppet's "Body" child (_told_strike, _steady_rock).
		var hb: Node3D = his.get_node_or_null("Body") as Node3D if his != null else null
		var mb: Node3D = mine.get_node_or_null("Body") as Node3D if mine != null else null
		if hb != null:
			out += "; his Body (%.3f, %.3f), off his cell %.3f" % [hb.global_position.x, hb.global_position.z, Vector2(hb.global_position.x - src.tile.x, hb.global_position.z - src.tile.y).length()]
		if mb != null:
			out += "; my Body (%.3f, %.3f)" % [mb.global_position.x, mb.global_position.z]
		if hb != null and mb != null:
			out += "; Bodies centre to centre %.3f" % Vector2(hb.global_position.x - mb.global_position.x, hb.global_position.z - mb.global_position.z).length()
	return out



# --- campbed (npc 11-13: 799 amended (3), a camp trader on his bedroll), joined, the forest by night ----------------------------

## A camp's trader on my client (npc 11-13: camp_trader isn't replicated): a Resident whose person is "a trader" (his place's
## name, his plate) within [param reach] of [param near], the nearest.
func _cb_trader(bot: Node, near: Vector2i, reach := 6) -> GridEntity:
	var best: GridEntity = null
	for e: GridEntity in bot.seen():
		if e is Resident and is_instance_valid(e) and str(e.get("person")) == "a trader" and World.distance(e.tile, near) <= reach 				and (best == null or World.distance(e.tile, near) < World.distance(best.tile, near)):
			best = e
	return best


## His body as drawn: the puppet's height over the ground, where its head bone lies from its origin (a compass word), its activity.
func _cb_body(bot: Node, e: GridEntity, bed: Vector2i) -> String:
	if e == null or not is_instance_valid(e):
		return "NOT SEEN"
	var view: Node = bot.main.get("_client3d")
	var pups: Dictionary = view.get("_puppets") if view != null else {}
	var pup: Node3D = pups.get(e.get_instance_id())
	var out := "%s at %s (bed %s: %s), activity %s, facing %s" % [e.get("person"), e.tile, bed, "ON IT" if e.tile == bed else "off it", e.get("activity"), e.get("facing")]
	if pup == null:
		return out + "; no puppet"
	var ground: float = float(view.call("_height_in", e.tile, Vector2(e.tile))) if view.has_method("_height_in") else NAN
	out += "; puppet y %.3f, the ground at his cell %.3f (%.3f over it)" % [pup.global_position.y, ground, pup.global_position.y - ground]
	var sk: Skeleton3D = null
	for c: Node in pup.find_children("*", "Skeleton3D", true, false):
		sk = c as Skeleton3D
		break
	if sk != null and sk.find_bone("Head") >= 0:
		var head: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
		var hips: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin if sk.find_bone("Hips") >= 0 else pup.global_position
		var flat := Vector2(head.x - hips.x, head.z - hips.z)
		var word := "east" if absf(flat.x) >= absf(flat.y) and flat.x > 0 else "west" if absf(flat.x) >= absf(flat.y) else "south" if flat.y > 0 else "north"
		out += "; head bone %.2f over the hips' height %.2f, the head %s of the hips by %.2f (x %.2f, z %.2f): %s" % [head.y, hips.y, word, flat.length(), flat.x, flat.y,
			"LYING" if absf(head.y - hips.y) < 0.35 else "UPRIGHT"]
	return out


func _cb_rolls_near(bot: Node, at: Vector2i) -> Array:
	var out: Array = []
	var f := FileAccess.open("res://levels/forest/level.json", FileAccess.READ)
	if f == null:
		return out
	var d: Variant = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		return out
	for piece: Variant in ((d as Dictionary).get("terrain", {}) as Dictionary).get("decor", []):
		if piece is Array and (piece as Array).size() >= 5 and str(piece[4]) == "bedroll":
			var c := Vector2i(int(piece[0]), int(piece[1]))
			if World.distance(c, at) <= 3:
				out.append("%s step (%d, %d)" % [c, int(piece[2]), int(piece[3])])
	return out


func _campbed(bot: Node) -> void:
	var tag := "VERIFY campbed"
	var view: Node = bot.main.get("_client3d")
	# C1 at 00:30.
	var first: String = await bot.admin("hour 0.4")
	var day_was := first.get_slice("a day takes ", 1).get_slice(" minutes", 0)
	bot.log_line(tag + " console: %s" % first)
	bot.log_line(tag + " console: %s" % await bot.admin("move Tourbot 148 38 forest"))
	await bot.until(func() -> bool: return bot.zone() == "forest", 30.0)
	await bot.settled()
	if view != null:
		Net.set_camera_low(true, false)
		_look_zoom(bot, view)
	var c1_bed := Vector2i(152, 39)  # 793 amended (1), 98c6da2e0: was (153,38)
	await bot.until(func() -> bool: return _cb_trader(bot, Vector2i(153, 37)) != null, 20.0)
	var t1: GridEntity = _cb_trader(bot, Vector2i(153, 37))
	if not bot.expect(t1 != null, tag + ": C1's trader seen"):
		return
	await bot.until(func() -> bool: return is_instance_valid(t1) and t1.tile == c1_bed and str(t1.get("activity")) == "sleep", 45.0)
	bot.log_line(tag + " C1 at hour %.2f: %s; bedrolls within 3 of his bed %s (the decor's)" % [DayNight.hour(DayNight.now()), _cb_body(bot, t1, c1_bed), _cb_rolls_near(bot, c1_bed)])
	bot.expect(is_instance_valid(t1) and t1.tile == c1_bed, tag + ": C1's trader on his bedroll's cell (153,38) at 00:30")
	for yaw: float in [0.0, 90.0, 180.0, 270.0]:
		for key: String in ["yaw", "_yaw_step", "_ease_from", "_ease_to"]:
			view.set(key, yaw)
		view.set("_ease_t", 1.0)
		await bot.seconds(0.6)
		await _close_panels(bot)
		var note := "C1 at hour %.2f, yaw %d: %s" % [DayNight.hour(DayNight.now()), int(yaw), _cb_body(bot, t1, c1_bed)]
		bot.log_line(tag + " " + note)
		await _lk_snap(bot, "campbed_c1_y%03d" % int(yaw), note)
	var lying: bool = "LYING" in _cb_body(bot, t1, c1_bed)
	var east: bool = "the head east" in _cb_body(bot, t1, c1_bed)
	bot.expect(lying, tag + ": C1's trader lying down")
	bot.expect(east, tag + ": C1's trader's head at the bedroll's east end")
	# C3: the captive across his spell.
	bot.log_line(tag + " console: %s" % await bot.admin("hour 1"))
	bot.log_line(tag + " console: %s" % await bot.admin("day_minutes 24"))
	bot.log_line(tag + " console: %s" % await bot.admin("move Tourbot 101 63 forest"))
	await bot.until(func() -> bool: return World.distance(bot.cell(), Vector2i(101, 63)) <= 1, 15.0)
	await bot.settled()
	var cap := Vector2i(101, 66)
	var c3_bed := Vector2i(98, 71)  # 793 amended (1), 98c6da2e0: was (100,71)
	await bot.until(func() -> bool: return _cb_trader(bot, Vector2i(101, 68)) != null, 20.0)
	var t3: GridEntity = _cb_trader(bot, Vector2i(101, 68))
	if not bot.expect(t3 != null, tag + ": C3's trader seen"):
		return
	var left := 0
	var slept := 0
	var samples: Array = []
	var shot := false
	var t0: int = bot.now_msec()
	while bot.now_msec() - t0 < 240000:
		var h: float = DayNight.hour(DayNight.now())
		if not is_instance_valid(t3):
			t3 = _cb_trader(bot, Vector2i(101, 68))
		var at: Vector2i = t3.tile if t3 != null else Vector2i(-1, -1)
		var act := str(t3.get("activity")) if t3 != null else "-"
		samples.append("%.2f %s %s" % [h, at, act])
		if t3 != null and World.distance(at, cap) > 1:
			left += 1
		if t3 != null and act == "sleep":
			slept += 1
		if not shot and h >= 3.0:
			shot = true
			for yaw: float in [0.0, 180.0]:
				for key: String in ["yaw", "_yaw_step", "_ease_from", "_ease_to"]:
					view.set(key, yaw)
				view.set("_ease_t", 1.0)
				await bot.seconds(0.6)
				var note := "C3 at hour %.2f, yaw %d: %s" % [DayNight.hour(DayNight.now()), int(yaw), _cb_body(bot, t3, cap)]
				bot.log_line(tag + " " + note)
				await _lk_snap(bot, "campbed_c3_y%03d" % int(yaw), note)
		if h >= 4.5 and h < 12.0:
			break
		await bot.seconds(10.0)
	bot.log_line(tag + " C3 the held trader each 10 s (hour, cell, activity): %s" % [samples])
	bot.expect(left == 0, tag + ": C3's held trader never more than a cell from his captive place (101,66) (off it %d samples)" % left)
	bot.expect(slept == 0, tag + ": C3's held trader never asleep (asleep %d samples)" % slept)
	bot.log_line(tag + " console: %s" % await bot.admin("day_minutes %s" % day_was))
	bot.log_line(tag + " verdict (joined): server script errors %d; C1 lying %s, head east %s; C3 off his place %d, asleep %d of %d samples" % [
		bot.server_lines("SCRIPT ERROR").size(), lying, east, left, slept, samples.size()])


## Decision 950 joined (the coordinator, after ui-design's firstfight2: Y did nothing on her dig line): a new
## player's chain ended with noes, they walk to den 1's stand on road 6 (175, 235) and hear the pick; her dig line
## arms Y on their client (Main.lead_offer_stands). "y": Y pressed (a parsed key) and she leads by the "dig" walk;
## "no": a typed no ends it; "lapse": unanswered, it lapses. In each, no second dig line in the same hearing
## (DIG950_STAY_S more at the stand). Needs the dens laid and the first fight on (a look stack); with no digger
## heard it fails at its line.
const DIG950_STAND := Vector2i(175, 235)
const DIG950_STAY_S := 120.0


func _dig950(bot: Node, mode: String) -> void:
	var tag := "VERIFY dig950 " + mode
	bot.log_line(tag + " setup: %s; %s" % [await bot.admin("day_minutes 100000"), await bot.admin("hour 12")])
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	var pet_path := str(pet.get_path()) if pet != null else ""
	var deck: Array = FirstSteps.lines("dig_heard", "").map(func(l: Variant) -> String: return str(l).strip_edges())
	var is_dig := func(text: String) -> bool: return text.strip_edges() in deck
	var t0: int = bot.now_msec()
	# Her chain ended as a player ends it: a no to each offer of hers (not the dig line), till chain_end or 240 s.
	var answered := 0
	while (bot.now_msec() - t0) / 1000.0 < 240.0 and bot.server_lines("[firststeps] chain_end").is_empty():
		await bot.seconds(1.0)
		var heard: Array = bot.heard_from(pet_path, t0)
		while answered < heard.size():
			var text := str(heard[answered].get("text", ""))
			answered += 1
			if text.strip_edges().ends_with("?") and not is_dig.call(text):
				await bot.seconds(2.0)
				bot.main._send_chat("No, not now.")
	bot.log_line(tag + " chain: %s" % [bot.server_lines("[firststeps]").map(func(l: String) -> String: return l.strip_edges())])
	var walked: bool = await bot.walk_to(DIG950_STAND, 0, 90.0)
	var at_ms: int = bot.now_msec()
	bot.log_line(tag + " walked to %s: %s, at %s; her at %s" % [DIG950_STAND, walked, bot.cell(), bot.companion().tile if bot.companion() != null else "none"])
	var dig_lines := func() -> Array:
		return bot.heard_from(pet_path, t0).filter(func(h: Dictionary) -> bool: return is_dig.call(str(h.get("text", ""))))
	await bot.until(func() -> bool: return not dig_lines.call().is_empty(), 60.0)
	var first: Array = dig_lines.call()
	var line := str(first[0].get("text", "")) if not first.is_empty() else ""
	await bot.seconds(0.5)
	var armed: bool = bot.main.lead_offer_stands()
	var hint: String = bot.main.offer_words()
	bot.log_line(tag + " her line %s (%.1f s after the stand); Y armed %s; the HUD's line \"%s\"; server %s" % [
		("\"%s\"" % line) if line != "" else "NEVER", (bot.now_msec() - at_ms) / 1000.0, armed, hint, bot.server_lines("dig_heard")])
	bot.expect(line != "", tag + ": her dig line heard at den 1's stand")
	bot.expect(armed and hint != "", tag + ": her dig line arms Y on the joined client (%s)" % hint)
	var end_ms: int = bot.now_msec()
	match mode:
		"y":
			var key_code := int(Keys.bound.get("yes", Keys.DEFAULTS.get("yes", KEY_Y)))
			for pressed: bool in [true, false]:
				var ev := InputEventKey.new()
				ev.keycode = key_code as Key
				ev.physical_keycode = key_code as Key
				ev.pressed = pressed
				Input.parse_input_event(ev)
				await bot.frames(2)
			var led: bool = await bot.until(func() -> bool: return bot.me() != null and not str(bot.me().led_by).is_empty(), 10.0)
			var walk_lines: Array = bot.server_lines("[firststeps]").filter(func(l: String) -> bool: return "dig" in l)
			bot.log_line(tag + " Y pressed: led %s (led_by %s); her lines since %s; server %s" % [led, bot.me().led_by if bot.me() != null else "", bot.heard_from(pet_path, end_ms).map(func(h: Dictionary) -> String: return str(h.get("text", ""))), walk_lines])
			bot.expect(led and not bot.server_lines("lapse dig").size() > 0, tag + ": Y on her dig line: she leads (the dig walk), no lapse")
			var near: bool = await bot.until(func() -> bool: return bot.companion() != null and World.distance(bot.companion().tile, DIG950_STAND) >= 4, 30.0)
			bot.log_line(tag + " she set off: %s, at %s" % [near, bot.companion().tile if bot.companion() != null else "none"])
			bot.expect(near, tag + ": she walks off toward the digging")
		"no":
			await bot.seconds(2.0)
			bot.main._send_chat("No.")
			await bot.until(func() -> bool: return not bot.server_lines("no dig").is_empty(), 10.0)
			bot.log_line(tag + " no said: server %s; her lines since %s" % [bot.server_lines("no dig"), bot.heard_from(pet_path, end_ms).map(func(h: Dictionary) -> String: return str(h.get("text", "")))])
			bot.expect(bot.server_lines("no dig").size() == 1 and not bot.main.lead_offer_stands(), tag + ": a no ends her offer once, Y no longer armed")
		"lapse":
			var lapsed: bool = await bot.until(func() -> bool: return not bot.server_lines("lapse dig").is_empty(), 130.0)
			bot.log_line(tag + " lapse: %s after %.1f s: %s" % [lapsed, (bot.now_msec() - end_ms) / 1000.0, bot.server_lines("lapse dig")])
			bot.expect(lapsed and bot.server_lines("lapse dig").size() == 1, tag + ": unanswered, her offer lapses once")
	if mode != "y":
		var stay_ms: int = bot.now_msec()
		while bot.now_msec() - stay_ms < int(DIG950_STAY_S * 1000.0):
			await bot.seconds(1.0)
			if bot.cell() != DIG950_STAND:
				await bot.walk_to(DIG950_STAND, 0, 20.0)
	var all: Array = dig_lines.call()
	bot.log_line(tag + " verdict: her dig lines %d (%s); dig_heard on the server %d; lapses %d; noes %d; her lines all %s" % [all.size(),
		all.map(func(h: Dictionary) -> String: return str(h.get("text", ""))), bot.server_lines("dig_heard").size(), bot.server_lines("lapse dig").size(),
		bot.server_lines("no dig").size(), bot.heard_from(pet_path, t0).map(func(h: Dictionary) -> String: return str(h.get("text", "")))])
	bot.expect(all.size() == 1 and bot.server_lines("dig_heard").size() == 1, tag + ": one dig line in the hearing, never offered again (%d, %d)" % [all.size(), bot.server_lines("dig_heard").size()])


# --- settle917 (TASK 32, companions; 917's held line read joined, the coordinator's ruling of 12-08): TOUR_ONLY=settle917 with
# TOUR_SERVER_ARGS="--test-foe=robber:bold+robber:bold+robber:bold,sword+shield,3,around,held --test-hp --run-marker=917": her
# chain ended with noes, three robbers round the player, who holds back 20 s, then fights; each warning of hers once
# (her flank shout), no idle line in the fight, her first idle line 10 s or more after the last foe falls ----------

const S917_HOLD_S := 20.0  # I hold back this long once the ring is laid (told blows come while she is beside me), then fight it out.
const S917_FIGHT_MOST_S := 180.0  # Past this the rest are struck down (the strike verb), so the fight ends at a known line.
const S917_LISTEN_S := 150.0  # Listened after the last fall.


## Her lines heard since [param t0], each {s, text, msec}.
func _s917_lines(bot: Node, pet_path: String, t0: int) -> Array:
	var lines: Array = []
	for l: Dictionary in bot.heard:
		if int(l["msec"]) >= t0 and str(l.get("entity", "")) == pet_path:
			lines.append({"s": (int(l["msec"]) - t0) / 1000.0, "text": str(l["text"]), "msec": int(l["msec"])})
	return lines


## The server tick nearest after line [param index] of the server's log, or before it ("[tick N]" lines).
func _s917_tick_near(all: Array[String], index: int) -> Vector2i:
	var rx := RegEx.create_from_string("^\\[tick (\\d+)\\]")
	var before := -1
	var after := -1
	for i in range(index, -1, -1):
		var m := rx.search(all[i])
		if m != null:
			before = int(m.get_string(1))
			break
	for i in range(index, all.size()):
		var m := rx.search(all[i])
		if m != null:
			after = int(m.get_string(1))
			break
	return Vector2i(before, after)


## Every line of her first steps' decks (companion_traits.json first_steps "decks"): idle lines, never a warning.
func _s917_deck_lines(value: Variant, out: Dictionary) -> void:
	if value is String:
		out[str(value).strip_edges()] = true
	elif value is Array:
		for each: Variant in value:
			_s917_deck_lines(each, out)
	elif value is Dictionary:
		for key: Variant in value:
			_s917_deck_lines(value[key], out)


## What [param text], a line of hers, warns of, by the deck it comes from: her flank shout's (flank_says,
## flank_says_no_wall, any temperament's) is "a flank: foes on them from where no facing of their shield covers
## all"; "" for any other line.
func _s917_warned_of(text: String) -> String:
	for key: String in ["flank_says", "flank_says_no_wall"]:
		var deck: Variant = CompanionCard.tables().get(key, {})
		if deck is Dictionary:
			for kind: String in deck:
				if kind.begins_with("_"):
					continue
				var lines: Variant = deck[kind]
				if (lines is Array and text.strip_edges() in lines) or (lines is String and text.strip_edges() == lines):
					return "a flank: foes on them from where no facing of their shield covers all"
	return ""


func _settle917(bot: Node) -> void:
	var tag := "VERIFY settle917"
	await bot.admin("hour 10")
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	var pet: GridEntity = bot.companion()
	var pet_path := str(pet.get_path()) if pet != null else ""
	var t0: int = bot.now_msec()
	var me_name := str(bot.me().name)
	var log0: int = bot.server_lines("").size()
	var idle_decks := {}
	_s917_deck_lines(FirstSteps.table().get("decks", {}), idle_decks)
	bot.log_line(tag + " start: companion %s; me at %s; %d first-steps deck lines read as idle" % [_fk_her(bot), bot.cell(), idle_decks.size()])
	# Her newcomer chain ended as a player ends it: a no to each offer of hers, till it ends or 240 s.
	var answered := 0
	var noes := 0
	while (bot.now_msec() - t0) / 1000.0 < 240.0:
		await bot.seconds(1.0)
		var lines := _s917_lines(bot, pet_path, t0)
		while answered < lines.size():
			var text := str(lines[answered]["text"])
			answered += 1
			if text.strip_edges().ends_with("?"):
				await bot.seconds(2.0)
				bot.main._send_chat("No, not now.")
				noes += 1
				bot.log_line(tag + " she asked at %.1f s: \"%s\"; I said no (%d)" % [lines[answered - 1]["s"], text, noes])
		if bot.server_lines("[firststeps] chain_end").size() > 0:
			await bot.seconds(20.0)
			break
	bot.log_line(tag + " the chain: %d noes; its server lines %s" % [noes, bot.server_lines("[firststeps]").map(func(l: String) -> String: return l.strip_edges())])
	await bot.until(func() -> bool: return bot.companion() != null and World.distance(bot.companion().tile, bot.cell()) <= 2, 20.0)
	bot.log_line(tag + " held: %s; she %s; console: %s" % [await bot.admin("hp %s 20" % me_name), _fk_her(bot), await bot.admin("foes %s" % me_name)])
	var foes_ms: int = bot.now_msec()
	var foes_index: int = bot.server_lines("").size()
	await bot.until(func() -> bool: return bot.seen().filter(_fk_foe).size() >= 1, 10.0)
	var ring: Array[String] = []
	for e: GridEntity in bot.seen().filter(_fk_foe):
		if str(e.name).begins_with("Foe"):  # The test's ring (--test-foe), not a rabbit in sight.
			ring.append(str(e.name))
	bot.log_line(tag + " ring at %.1f s: %s" % [(foes_ms - t0) / 1000.0, bot.seen().filter(_fk_foe).map(func(e: GridEntity) -> String: return "%s %s" % [bot.label(e), e.tile])])
	var emptied := RegEx.create_from_string("^\\[tick (\\d+)\\] slots: (Foe\\d*) emptied")
	# The fight: I hold back S917_HOLD_S, then strike whatever stands beside me, till none stands (or the most).
	var heard_from: int = _s917_lines(bot, pet_path, t0).size()
	var said_in_fight: Array = []  # {s, tick, text, told}
	var last_click := 0
	var topped := 0
	var none_since := -1
	var fall_ms := -1
	var fall_tick := -1
	var struck: Array[String] = []
	while true:
		await bot.seconds(0.25)
		if bot.me() == null:
			break
		var all: Array[String] = bot.server_lines("")
		var lines := _s917_lines(bot, pet_path, t0)
		while heard_from < lines.size():
			var l: Dictionary = lines[heard_from]
			heard_from += 1
			# The client's own tick as she is heard: the server's log is written buffered, so its newest lines
			# are not in the file yet (run 5's tick fields read 0); what was told before is read after the listen.
			said_in_fight.append({"s": l["s"], "tick": World.tick, "text": str(l["text"]).strip_edges(), "told": ""})
		if int(bot.me().hp) < 10:
			await bot.admin("hp %s 20" % me_name)
			topped += 1
		# A foe falls when the server empties its slots ("[tick N] slots: Foe2 emptied"): its body stays in view.
		var fallen := {}
		for i in range(foes_index, all.size()):
			var m := emptied.search(all[i])
			if m != null:
				fallen[m.get_string(2)] = int(m.get_string(1))
		var alive: Array = bot.seen().filter(func(e: GridEntity) -> bool: return ring.has(str(e.name)) and not fallen.has(str(e.name)))
		if alive.is_empty() or ring.all(func(n: String) -> bool: return fallen.has(n)):
			if none_since < 0:
				none_since = bot.now_msec()
				fall_tick = World.tick
			if bot.now_msec() - none_since > 2000:
				fall_ms = none_since
				break
			continue
		none_since = -1
		var since: float = (bot.now_msec() - foes_ms) / 1000.0
		if since > S917_FIGHT_MOST_S:
			for e: GridEntity in alive:
				struck.append(await bot.admin("strike %s %s" % [me_name, e.name]))
			await bot.seconds(1.0)
			continue
		if since < S917_HOLD_S:
			continue
		var beside: Array = alive.filter(func(e: GridEntity) -> bool: return World.distance(e.tile, bot.cell()) <= 1)
		if not beside.is_empty() and bot.now_msec() - last_click > 900:
			last_click = bot.now_msec()
			bot.click((beside[0] as GridEntity).tile)
	var fight_lines: Array = said_in_fight.filter(func(l: Dictionary) -> bool: return fall_ms < 0 or l["s"] * 1000.0 <= fall_ms - t0)
	var listen_from: int = bot.now_msec()
	while bot.now_msec() - listen_from < int(S917_LISTEN_S * 1000.0):
		await bot.seconds(1.0)
	# What each line of hers warned of, by its deck (her flank shout's, companion_traits.json flank_says): read on
	# the client, as the ticks are, since the server writes its log buffered and its fight lines may not be in the
	# file yet even after the listen (run 5's and its rerun's server fields read nothing).
	for l: Dictionary in fight_lines:
		l["told"] = _s917_warned_of(str(l["text"]))
	bot.log_line(tag + " the fight: from %.1f s to %s; held back %.0f s; hp topped %d times; struck %s; the last foe gone at tick %d (the client's)" % [
		(foes_ms - t0) / 1000.0, ("%.1f s" % ((fall_ms - t0) / 1000.0)) if fall_ms >= 0 else "NEVER", S917_HOLD_S, topped, struck, fall_tick])
	for l: Dictionary in fight_lines:
		bot.log_line(tag + " in the fight, tick %d (%.1f s): \"%s\"; it warned of: %s" % [l["tick"], l["s"], l["text"], l["told"] if l["told"] != "" else "nothing named (not a warning deck's line)"])
	var everything := _s917_lines(bot, pet_path, t0)
	var after: Array = []
	for l: Dictionary in everything:
		bot.log_line(tag + " she said at %.1f s: \"%s\"" % [l["s"], l["text"]])
		if fall_ms >= 0 and int(l["msec"]) > fall_ms:
			after.append(l)
	var is_idle := func(text: String) -> bool:
		return idle_decks.has(text.strip_edges()) or "I've a mind to" in text or "Shall I take us" in text
	# Twice: the same line for the same blow told; idle in the fight; her first idle line after the last fall.
	var twice: Array = []
	var seen_pairs := {}
	for l: Dictionary in fight_lines:
		var key := "%s | %s" % [l["text"], l["told"]]
		if seen_pairs.has(key) and not key in twice:
			twice.append(key)
		seen_pairs[key] = true
	var idle_in: Array = fight_lines.filter(func(l: Dictionary) -> bool: return is_idle.call(l["text"])).map(func(l: Dictionary) -> String: return l["text"])
	var first_idle: Dictionary = {}
	for l: Dictionary in after:
		if is_idle.call(str(l["text"])):
			first_idle = l
			break
	var first_any: Dictionary = after[0] if not after.is_empty() else {}
	var idle_gap: float = (int(first_idle["msec"]) - fall_ms) / 1000.0 if not first_idle.is_empty() else S917_LISTEN_S
	var any_gap: float = (int(first_any["msec"]) - fall_ms) / 1000.0 if not first_any.is_empty() else S917_LISTEN_S
	bot.log_line(tag + " verdict (joined): server script errors %d; her lines in the fight %d (warned twice %s; idle %s); the last foe gone at tick %d; her first line after it %s, %.1f s after; her first idle line after it %s, %.1f s after; %s" % [
		bot.server_lines("SCRIPT ERROR").size(), fight_lines.size(), twice, idle_in, fall_tick,
		("\"%s\"" % first_any["text"]) if not first_any.is_empty() else "none", any_gap,
		("\"%s\"" % first_idle["text"]) if not first_idle.is_empty() else "none in %.0f s" % S917_LISTEN_S, idle_gap,
		"PASS" if fall_ms >= 0 and not fight_lines.is_empty() and twice.is_empty() and idle_in.is_empty() and idle_gap >= 10.0 else "FAIL"])
	bot.expect(fall_ms >= 0 and not fight_lines.is_empty(), tag + ": a fight that ended, with warnings of hers in it (%d lines)" % fight_lines.size())
	bot.expect(twice.is_empty(), tag + ": no blow told warned of twice (%s)" % [twice])
	bot.expect(idle_in.is_empty(), tag + ": no idle line of hers inside the fight (%s)" % [idle_in])
	bot.expect(idle_gap >= 10.0, tag + ": her first idle line 10 s or more after the last foe fell (%.1f s)" % idle_gap)

# --- chase699 (TASK 24, 12-08: the coordinator's ask for 699 amended (3)'s held bullet), joined, one client ----------------------
# TOUR_SERVER_ARGS="--test-hp --test-foe=great_bear,sword,1,held --no-companions" (remote_shot.sh: --server-args the same).
## The click chase held at a told blow's edge (699 amended (3), (5)): a great bear laid 3 cells east of me on open ground by the
## console's "foes" (--test-foe ... held), a sword in my hand, my companion kept out (--no-companions) so its blows are told at me.
## Each try: I click the bear (bot.click, a parsed press) and walk in; when its told blow covers my cell (the cell a blow strikes,
## World.struck_cell_at) I step out by the keys held away from it (as a player dodges), then click it again at once while the tell
## is live. Logged at each step: the foe's kind and the told blow's name (Main.telegraphs' "kind"), whether my chase holds
## (Main._free "chase_held"), my centre and its cell against the red, my facing against the way to the bear; stills at the low
## camera (zoom 0.4 on odd tries, 1.0 on even) at the hold, when the tell is spent and at my swing. My swing is the server's own
## line ("windup: <me> at ... strikes Foe", after the tell's tick), the drawn strike's clip by name beside it where a rig draws me.
## The bear swipes every 2 s, so its next tell may come before my swing; each is logged. A try is GOOD when the chase held outside
## the red, facing the bear (within 45 degrees at the hold's last frame), and a swing of mine followed within CH_SWING_S of the tell's
## end; else what was missing. "VERIFY chase699 verdict: n GOOD of m tries".
const CH_FROM := Vector2i(228, 207)
const CH_TRIES := 6
const CH_KEYS: Array = ["w", "a", "s", "d", "wa", "wd", "sa", "sd"]
const CH_SWING_S := 6.0


## The ticks of my strikes on the test foe after [param tick], by the server's windup lines.
## The server's lines holding [param what], their ticks after [param tick], in order.
func _ch_lines(bot: Node, what: String, tick: int, also: String = "") -> Array:
	var out: Array = []
	for l: String in bot.server_lines(what):
		var t := l.get_slice("[tick ", 1).get_slice("]", 0).to_int()
		if t > tick and (also == "" or also in l):
			out.append(t)
	return out


func _ch_swings(bot: Node, tick: int) -> Array:
	var out: Array = []
	for l: String in bot.server_lines("strikes Foe"):
		var t := l.get_slice("[tick ", 1).get_slice("]", 0).to_int()
		if t > tick and "windup: " in l:
			out.append(t)
	return out


func _ch_bear(bot: Node) -> GridEntity:
	var near: GridEntity = null
	for body: GridEntity in bot.seen(""):
		if body is Monster and String(body.name).begins_with("Foe") and (near == null or World.distance(body.tile, bot.cell()) < World.distance(near.tile, bot.cell())):
			near = body
	return near


## A told cell as a cell, whatever the wire gave (Vector2i, Vector2, [x, y]); (-9999, -9999) for none.
func _ch_cell(c: Variant) -> Vector2i:
	if c is Vector2i:
		return c
	if c is Vector2:
		return Vector2i((c as Vector2).round())
	if c is Array and (c as Array).size() >= 2:
		return Vector2i(int(c[0]), int(c[1]))
	return Vector2i(-9999, -9999)


## The live tells (Main.telegraphs): {id: kind}.
func _ch_tells(bot: Node) -> Dictionary:
	var out := {}
	var tells: Dictionary = bot.main.get("telegraphs")
	for id: Variant in tells:
		out[id] = str((tells[id] as Dictionary).get("kind", "?"))
	return out


## My centre as the free body draws it (the hold's own "at"), or my tile's.
func _ch_at(bot: Node) -> Vector2:
	var me: Variant = bot.me()
	var own: Variant = me.get("free_view") if me != null else null
	return own.shown(me) if own is Main.FreeNet.Own else Vector2(bot.cell())


## The keys (wasd, at the camera's yaw) whose way points most along [param away].
func _ch_keys_away(view: Node, away: Vector2) -> String:
	var yaw: float = float(view.get("yaw")) if view != null else 0.0
	var best := "s"
	var best_dot := -INF
	for k: String in CH_KEYS:
		var d := Main.wasd_vector(Main.key_vector(k), yaw).normalized().dot(away.normalized())
		if d > best_dot:
			best_dot = d
			best = k
	return best


## Clicks pressed and not pressed by _ch_click this run (the coordinator's 12-10 ask after chase699m: every try pressed).
var _ch_pressed := 0
var _ch_unframed := 0


## A click on the bear as a player makes it (the coordinator's ask after chase699m, 12-10: four tries pressed nothing, the bear off
## the frame at zoom 0.4): drawn, when its cell has no point on the screen the camera is turned, a quarter of a half turn at a time
## (Client3D's yaw, as Q and E turn it), until it has; then the bot's own press at that point. Never a press made up at a cell: one
## still off the frame after a whole turn is logged and not pressed. Headless (no screen) it is the bot's click as before.
func _ch_click(bot: Node, view: Node, label: String) -> bool:
	var bear := _ch_bear(bot)
	if bear == null:
		return false
	if DisplayServer.get_name() != "headless" and view != null and is_nan(bot.screen_point(bear.tile).x):
		var yaw0: float = float(view.get("yaw"))
		var framed := false
		for k in range(1, 8):
			var yaw := yaw0 + k * PI / 4.0
			for key: String in ["yaw", "_yaw_step", "_ease_from", "_ease_to"]:
				view.set(key, yaw)
			view.set("_ease_t", 1.0)
			await bot.frames(2)
			bear = _ch_bear(bot)
			if bear != null and not is_nan(bot.screen_point(bear.tile).x):
				framed = true
				bot.log_line("%s: the bear at %s off the frame; the camera turned %d eighth(s) (yaw %.2f to %.2f), now on the screen at %s" % [label,
					bear.tile, k, yaw0, yaw, bot.screen_point(bear.tile)])
				break
		if not framed:
			_ch_unframed += 1
			bot.log_line("%s: the bear at %s OFF THE FRAME at every yaw: NOT PRESSED (%d so far)" % [label, bear.tile if bear != null else Vector2i(-1, -1), _ch_unframed])
			return false
	_ch_pressed += 1
	await bot.click(bear.tile)
	return true


## My rig's strike clip while it plays ("" when none).
func _ch_strike(bot: Node, view: Node) -> String:
	var pup: Variant = _fl_puppet(view, bot.me()) if view != null and bot.me() != null else null
	var rig: Variant = (pup as Node3D).get_meta("rig") if pup is Node3D and (pup as Node3D).has_meta("rig") else null
	return (rig as AnimRig).playing() if rig is AnimRig and (rig as AnimRig).striking() else ""


func _chase699(bot: Node) -> void:
	var tag := "VERIFY chase699"
	bot.log_line("%s console: %s" % [tag, await bot.admin("hour 12")])
	await _pl_go(bot, CH_FROM)
	await bot.settled()
	await bot.seconds(1.0)
	var view: Node = bot.main.get("_client3d")
	bot.log_line("%s in hand %s; console: %s" % [tag, World.wielded(bot.me()), str(await bot.admin("foes Tourbot")).strip_edges()])
	await bot.until(func() -> bool: return _ch_bear(bot) != null, 10.0)
	var bear := _ch_bear(bot)
	if bear == null:
		bot.log_line("%s verdict (joined, one client): server script errors %d; NO test foe (TOUR_SERVER_ARGS needs --test-foe=great_bear,sword,1,held)" % [tag,
			bot.server_lines("SCRIPT ERROR").size()])
		bot.expect(false, tag + ": a test foe laid")
		return
	var kind: String = bot.label(bear)
	bot.log_line("%s the foe %s, \"%s\" (--test-foe=great_bear), at %s; me at %s" % [tag, bear.name, kind, bear.tile, bot.cell()])
	var good := 0
	var tries := 0
	var verdicts: Array = []
	var controls0: String = Net.controls
	var t_all: int = bot.now_msec()
	while tries < CH_TRIES and bot.now_msec() - t_all < 240000:
		bear = _ch_bear(bot)
		if bear == null and bot.me() != null:
			bot.log_line("%s the bear down: another laid, console: %s" % [tag, str(await bot.admin("foes Tourbot")).strip_edges()])
			await bot.until(func() -> bool: return _ch_bear(bot) != null, 10.0)
			bear = _ch_bear(bot)
		if bear == null or bot.me() == null:
			bot.log_line("%s the bear or I gone (bear %s, me %s): stopped" % [tag, bear, bot.me()])
			break
		if int(bot.me().get("hp")) < 25:
			bot.log_line("%s console (my hp %s): %s" % [tag, bot.me().get("hp"), str(await bot.admin("hp Tourbot 60 max")).strip_edges()])
		var zoom := 0.4 if tries % 2 == 0 else 1.0
		await _lk_cam(bot, NAN, true)
		if view != null:
			view.set("_zoom_to", zoom)
			view.set("zoom", zoom)
		# Walk in by a click, until a told blow covers my cell (up to 15 s, clicked again each second).
		var tell_id: Variant = null
		var seen_tells := {}
		var t0: int = bot.now_msec()
		var last_click := -100000
		while tell_id == null and bot.now_msec() - t0 < 15000:
			if bot.now_msec() - last_click > 1000 and _ch_bear(bot) != null:
				last_click = bot.now_msec()
				await _ch_click(bot, view, "%s try %d walking in" % [tag, tries + 1])
			await bot.frames(1)
			var mine0 := World.struck_cell_at(_ch_at(bot))
			var tells_now: Dictionary = bot.main.get("telegraphs")
			for id: Variant in tells_now:
				var cells: Array = ((tells_now[id] as Dictionary).get("cells", []) as Array).map(_ch_cell)
				if not seen_tells.has(id):
					seen_tells[id] = true
					bot.log_line("%s try %d: a told %s (id %s), its cells %s; me %s (centre %s)" % [tag, tries + 1, (tells_now[id] as Dictionary).get("kind", "?"), id,
						cells.slice(0, 8), mine0, _ch_at(bot)])
				if tell_id == null and mine0 in cells:
					tell_id = id
		if tell_id == null or _ch_bear(bot) == null:
			bot.log_line("%s try %d: no told blow covered my cell in 15 s (tells live %s)" % [tag, tries + 1, _ch_tells(bot)])
			tries += 1
			verdicts.append("try %d NO TELL" % tries)
			continue
		tries += 1
		var label := "%s try %d (zoom %.1f)" % [tag, tries, zoom]
		var move: String = _ch_tells(bot).get(tell_id, "?")
		var tdata: Dictionary = (bot.main.get("telegraphs") as Dictionary).get(tell_id, {})
		bot.log_line("%s: the %s's told %s (id %s, lands tick %s, %d cells) covers me at %s (centre %s), tick %d" % [label, kind, move, tell_id,
			tdata.get("lands_tick", "-"), (tdata.get("cells", []) as Array).size(), World.struck_cell_at(_ch_at(bot)), _ch_at(bot), World.tick])
		# Out by the keys, away from the bear, until my cell is out of the red (most 0.9 s).
		var away := _ch_at(bot) - World.body_centre(_ch_bear(bot))
		var keys := _ch_keys_away(view, away)
		Net.controls = "wasd"
		bot.main.set("test_keys_held", keys)
		var t_key: int = bot.now_msec()
		await bot.until(func() -> bool: return not (bot.main.call("told_cells") as Dictionary).has(World.struck_cell_at(_ch_at(bot))), 0.9)
		await bot.seconds(0.1)
		bot.main.set("test_keys_held", "")
		Net.controls = controls0
		var out_red := not (bot.main.call("told_cells") as Dictionary).has(World.struck_cell_at(_ch_at(bot)))
		bot.log_line("%s: keys \"%s\" held %.2f s: my centre %s, its cell %s %s; the tell %s" % [label, keys, (bot.now_msec() - t_key) / 1000.0, _ch_at(bot),
			World.struck_cell_at(_ch_at(bot)), "OUT of the red" if out_red else "STILL IN the red", "live" if _ch_tells(bot).has(tell_id) else "spent"])
		if _ch_bear(bot) != null:
			await _ch_click(bot, view, label + " after the keys")
		var t_click: int = bot.now_msec()
		var click_tick: int = World.tick
		var off_before := 0
		# Watch: the hold, the tell's end, my swing.
		var held_at := -1.0
		var held_in_red := false
		var face_off := -1.0
		var spent_at := -1.0
		var spent_tick := -1
		var face_first := -1.0
		var tells_after: Array = []
		var swing_at := -1.0
		var swing_clip := ""
		var free: Dictionary = bot.main.get("_free")
		var said_at := -1.0
		var window_lines := 0
		var armed_from := -1.0
		var armed_most := 0.0
		while bot.now_msec() - t_click < 18000:
			await bot.frames(1)
			var t: float = (bot.now_msec() - t_click) / 1000.0
			free = bot.main.get("_free")
			var holding := bool(free.get("chase_held", false))
			# Armed in reach with no swing yet (the coordinator's measure: none over 3 s).
			if swing_at < 0.0 and bool(free.get("chase_armed", false)):
				armed_from = t if armed_from < 0.0 else armed_from
				armed_most = maxf(armed_most, t - armed_from)
			else:
				armed_from = -1.0
			# The coordinator's ask (12-09, the Lenovo's try 5: the chase on, never held, no swing for 6 s, the bear two cells off): in
			# any window with the chase on, no hold and no swing yet, a line each 0.5 s, so a window like it is read, not guessed.
			# 12-09's headless runs: at a charge's end the chase was off in 5 of 5 charges and no swing came; so the window's lines also
			# run with the chase off, named so ("chase OFF"), while no swing has come.
			# 12-09, combat's TASK 36 take (697 amended (1)): from the click to her swing, held or not, so the chase is read on through
			# the throw and the stagger; a line with the chase OFF before her swing is counted.
			if swing_at < 0.0 and _ch_bear(bot) != null and (said_at < 0.0 or t - said_at >= 0.5):
				said_at = t
				window_lines += 1
				var chased: Variant = free.get("chase")
				var path: Variant = free.get("path")
				off_before += 1 if chased == null else 0
				bot.log_line("%s: WINDOW %.2f s (chase %s, %s, no swing): my centre %s (tile %s), the bear at %s (centre %s), %.2f apart (cells %d); the chase on %s; held %s; path %s; my clip %s; tells live %s; tick %d" % [
					label, t, "on" if chased != null else "OFF", "HELD" if holding else "no hold", _ch_at(bot), bot.cell(), _ch_bear(bot).tile, World.body_centre(_ch_bear(bot)), _ch_at(bot).distance_to(World.body_centre(_ch_bear(bot))),
					World.distance(bot.cell(), _ch_bear(bot).tile), (chased as Node).name if chased is Node else str(chased), free.get("chase_held", false),
					(path as Array).size() if path is Array else str(path), _ch_clip(bot, view), _ch_tells(bot), World.tick])
			if holding and _ch_bear(bot) != null:
				var mine := World.struck_cell_at(_ch_at(bot))
				# Counted only on a frame the server does not hold her (no push's slide: chase699n try 4's set-up swipe pushed her through
				# the next tell's cells while held; combat's reading, the coordinator's mend of 12-10).
				var own_v: Variant = bot.me().get("free_view")
				var slid: bool = own_v is Main.FreeNet.Own and (own_v as Main.FreeNet.Own).held_by_server(bot.me())
				if not slid:
					held_in_red = held_in_red or (bot.main.call("told_cells") as Dictionary).has(mine)
				var to_bear := World.body_centre(_ch_bear(bot)) - _ch_at(bot)
				var f := Vector2(bot.me().facing)
				var off := rad_to_deg(absf(f.angle_to(to_bear))) if f != Vector2.ZERO and to_bear != Vector2.ZERO else 180.0
				face_off = off  # The hold's last frame (its first may still read the keys' way).
				if face_first < 0.0:
					face_first = off
				if held_at < 0.0:
					held_at = t
					bot.log_line("%s: the chase HOLDS %.2f s after the click: my centre %s, its cell %s, the red's cells %s; facing %s, %.0f degrees off the bear at %s" % [label, t,
						_ch_at(bot), mine, "has mine" if held_in_red else "not mine", bot.me().facing, off, _ch_bear(bot).tile])
					await _lk_snap(bot, "chase699_t%d_hold" % tries, "%s: held at the edge of the %s's told %s, facing %.0f degrees off it" % [label, kind, move, off])
			if spent_at < 0.0 and not _ch_tells(bot).has(tell_id):
				spent_at = t
				spent_tick = World.tick
				bot.log_line("%s: the told %s spent %.2f s after the click (held %s); the chase on %s, held %s" % [label, move, t, held_at >= 0.0, free.get("chase") != null,
					free.get("chase_held", false)])
				await _lk_snap(bot, "chase699_t%d_spent" % tries, "%s: the told %s spent" % [label, move])
			if spent_at >= 0.0:
				for id: Variant in _ch_tells(bot):
					if id != tell_id and not "%s" % id in tells_after.map(func(x: String) -> String: return x.get_slice(" ", 0)):
						tells_after.append("%s %s at %.2f s" % [id, _ch_tells(bot)[id], t])
			var strike := _ch_strike(bot, view)
			if swing_at < 0.0 and (not _ch_swings(bot, click_tick).is_empty() or (spent_at >= 0.0 and strike != "")):
				swing_at = t
				swing_clip = strike if strike != "" else "(no rig drawn: the server's tick %s)" % [_ch_swings(bot, click_tick).slice(0, 1)]
				# The drawn clip starts at her wind-up, before the server's strike line (chase699m: clip at tick 301, strike 303): the wind-up
				# ticks here, her blows in the SWINGS line below.
				bot.log_line("%s: my swing %.2f s after the click (%.2f s after the tell's end): the server's wind-ups after the click %s, its strikes so far %s, the drawn clip %s" % [label, t, t - spent_at,
					_ch_lines(bot, "winds up at Foe", click_tick), _ch_swings(bot, click_tick), strike if strike != "" else "-"])
				await _lk_snap(bot, "chase699_t%d_swing" % tries, "%s: my swing, clip %s" % [label, swing_clip])
			# After her first swing, CH_AFTER_S more, so a second swing or wind-up from the one click is seen.
			if (swing_at >= 0.0 and t - swing_at >= CH_AFTER_S) or (swing_at < 0.0 and spent_at >= 0.0 and t - spent_at > CH_SWING_S):
				break
		# Her swings per click, from the server's own lines (its log, read as it is written): "windup: Player1 at .. strikes Foe" (a blow
		# let go) and "windup: Player1 winds up at Foe" (a wind-up begun), after the click's tick; the charge's landing is the last
		# "push: Foe -> " line before her first blow.
		var end_tick: int = World.tick
		# A blow is "windup: Player1 at .. strikes Foe" or ".. strikes the air" (a whiff ends the chase too, 697 amended (1)); the
		# charge lands where its rush ends on a body: "rush: Foe ends at .. : body".
		var strikes := _ch_lines(bot, "windup: ", click_tick, " strikes ")
		var whiffs := _ch_lines(bot, "windup: ", click_tick, " strikes the air")
		var winds := _ch_lines(bot, "winds up at Foe", click_tick)
		var pushes := _ch_lines(bot, "push: Foe -> ", click_tick)
		var rushes := _ch_lines(bot, "rush: Foe ends", click_tick, ": body")
		var first: int = strikes[0] if not strikes.is_empty() else -1
		var landed := -1
		for k: int in rushes:
			if landed < 0 and k in pushes:
				landed = k
		var more_strikes: Array = strikes.filter(func(k: int) -> bool: return k > first) if first >= 0 else []
		var more_winds: Array = winds.filter(func(k: int) -> bool: return k > first) if first >= 0 else []
		bot.log_line("%s SWINGS: the charge %s; after the click (tick %d): her blows at ticks %s (at the air %s), her wind-ups at %s, the pushes on her at %s; landing to her first blow %s; in the %.1f s after her first blow (ticks %d to %d): %d more blow(s), %d more wind-up(s): %s; WINDOW lines with the chase OFF before her blow: %d of %d; armed with no swing at most %.2f s%s" % [
			label, ("landed (tick %d)" % landed) if landed >= 0 else "did not land on me", click_tick, strikes, whiffs, winds, pushes,
			("%d ticks" % (first - landed)) if landed >= 0 and first > landed else ("her blow came first (tick %d)" % first) if landed >= 0 and first >= 0 else "-", CH_AFTER_S, first, end_tick, more_strikes.size(), more_winds.size(),
			"ONE swing for the click" if first >= 0 and more_strikes.is_empty() and more_winds.is_empty() else "NO swing" if first < 0 else "MORE THAN ONE", off_before, window_lines,
			armed_most, " (OVER 3 s)" if armed_most > 3.0 else ""])
		var ok := held_at >= 0.0 and not held_in_red and face_off >= 0.0 and face_off <= 45.0 and swing_at >= 0.0 and swing_at - spent_at <= CH_SWING_S
		var why: Array = []
		if held_at < 0.0:
			why.append("NO HOLD" + (" (I was still in the red after the keys)" if not out_red else " (the walk ahead never met the red while it was live)" if spent_at >= 0.0 else ""))
		if held_in_red:
			why.append("held IN the red")
		if held_at >= 0.0 and face_off > 45.0:
			why.append("facing %.0f degrees off the bear at the hold's end (%.0f at its start)" % [face_off, face_first])
		if spent_at < 0.0:
			why.append("the tell not spent in 10 s")
		elif swing_at < 0.0:
			why.append("no swing of mine within %.0f s of the tell's end (its next tells %s)" % [CH_SWING_S, tells_after])
		good += 1 if ok else 0
		verdicts.append("try %d %s %s%s" % [tries, move, "GOOD" if ok else "NOT GOOD", "" if ok else " (" + "; ".join(why) + ")"])
		bot.log_line("%s verdict: %s; the %s's told %s; held at %s s, spent at %s s, my swing at %s s (%s); facing at the hold's start %.0f, its end %.0f degrees off; tells after %s" % [label, "GOOD" if ok else "NOT GOOD: " + "; ".join(why),
			kind, move, "%.2f" % held_at if held_at >= 0.0 else "-", "%.2f" % spent_at if spent_at >= 0.0 else "-", "%.2f" % swing_at if swing_at >= 0.0 else "-",
			swing_clip if swing_clip != "" else "-", face_first, face_off, tells_after])
		await bot.seconds(1.0)
	bot.main.set("test_keys_held", "")
	Net.controls = controls0
	bot.log_line("%s verdict (joined, one client): server script errors %d; %d GOOD of %d tries; clicks pressed %d, not pressed (off the frame) %d; %s" % [tag,
		bot.server_lines("SCRIPT ERROR").size(), good, tries, _ch_pressed, _ch_unframed, verdicts])
	bot.expect(_ch_unframed == 0, tag + ": every click pressed (%d off the frame)" % _ch_unframed)
	bot.expect(good > 0, tag + ": the chase held at a told blow's edge, facing the foe, and swung after (%d of %d)" % [good, tries])



# --- chasebent (TASK 24, 12-10: the coordinator's ask after combat's 697 amended (1) landed), joined, one client --------------------
# TOUR_SERVER_ARGS="--test-hp --test-foe=brute:still+great_bear,sword,1,held --no-companions" (remote_shot.sh: --server-args the same).
## controls_test _test_free_chase_bent on a real client: per try, from a stand of my own (CH_FROM, then 6 cells south each try) the
## console's "foes" lays a still brute 4 east of me and the great bear 5 east (392 amended (13)), and I click the bear at once, so my
## walk bends round the still one. Logged: the route Main planned at the click, each cell walked, her chase each 0.5 s (on, held,
## armed, owed) till her blow and CB_AFTER_S after, the moment the blow came owed (Main._free "chase_owed"; her client's own
## "[chase] her step ... its order dropped on the server, the blow owed" line is in client.log), the server's blows and wind-ups after
## the click; a still at the click's half second and at her blow (zoom 1.0, the low camera). Then both struck down by the console.
## "VERIFY chasebent try n: BENT|STRAIGHT, owed yes|no, blows [ticks]"; the verdict wants no server script error and a blow.
const CB_TRIES := 4
const CB_WATCH_S := 12.0
const CB_AFTER_S := 4.0


func _cb_still(bot: Node) -> GridEntity:
	var near: GridEntity = null
	for body: GridEntity in bot.seen(""):
		if body is Monster and String(body.name).begins_with("Still") and (near == null or World.distance(body.tile, bot.cell()) < World.distance(near.tile, bot.cell())):
			near = body
	return near


func _chasebent(bot: Node) -> void:
	var tag := "VERIFY chasebent"
	bot.log_line("%s console: %s" % [tag, await bot.admin("hour 12")])
	var view: Node = bot.main.get("_client3d")
	var rows: Array = []
	var blows_all := 0
	for k in CB_TRIES:
		var from := CH_FROM + Vector2i(0, 6 * k)
		await _pl_go(bot, from)
		await bot.settled()
		await bot.seconds(1.0)
		if bot.me() != null and int(bot.me().get("hp")) < 60:
			bot.log_line("%s console: %s" % [tag, str(await bot.admin("hp Tourbot 60 max")).strip_edges()])
		bot.log_line("%s try %d: me at %s, in hand %s; console: %s" % [tag, k + 1, bot.cell(), World.wielded(bot.me()), str(await bot.admin("foes Tourbot")).strip_edges()])
		await bot.until(func() -> bool: return _ch_bear(bot) != null and _cb_still(bot) != null, 10.0)
		var bear := _ch_bear(bot)
		var still := _cb_still(bot)
		if bear == null or still == null:
			bot.log_line("%s try %d: NOT LAID (bear %s, still %s): TOUR_SERVER_ARGS needs --test-foe=brute:still+great_bear,sword,1,held" % [tag, k + 1, bear, still])
			rows.append("try %d NOT LAID" % (k + 1))
			continue
		var me0: Vector2i = bot.cell()
		bot.log_line("%s try %d: me at %s, the still %s \"%s\" at %s, the bear %s \"%s\" at %s; %s" % [tag, k + 1, me0, still.name, bot.label(still), still.tile,
			bear.name, bot.label(bear), bear.tile, "all three on my row" if still.tile.y == me0.y and bear.tile.y == me0.y else "NOT on one row"])
		await _lk_cam(bot, NAN, true)
		if view != null:
			view.set("_zoom_to", 1.0)
			view.set("zoom", 1.0)
		var click_tick: int = World.tick
		await _ch_click(bot, view, "%s try %d" % [tag, k + 1])
		var t_click: int = bot.now_msec()
		await bot.frames(2)
		var free: Dictionary = bot.main.get("_free")
		var planned: Variant = free.get("path")
		bot.log_line("%s try %d: clicked the bear at %s (tick %d): the chase %s; the route planned %s" % [tag, k + 1, bear.tile, click_tick,
			"on" if free.get("chase") != null else "OFF", planned])
		var walked: Array = [bot.cell()]
		var owed_at := -1.0
		var swing_at := -1.0
		var said_at := -1.0
		var snapped := false
		while bot.now_msec() - t_click < int(CB_WATCH_S * 1000.0):
			await bot.frames(1)
			var t: float = (bot.now_msec() - t_click) / 1000.0
			free = bot.main.get("_free")
			if bot.cell() != walked[-1]:
				walked.append(bot.cell())
			if owed_at < 0.0 and bool(free.get("chase_owed", false)):
				owed_at = t
				bot.log_line("%s try %d: the blow OWED %.2f s after the click, me at %s (centre %s), the bear at %s, tick %d" % [tag, k + 1, t, bot.cell(), _ch_at(bot),
					str(_ch_bear(bot).tile) if _ch_bear(bot) != null else "-", World.tick])
			if not snapped and t >= 0.5:
				snapped = true
				await _lk_snap(bot, "chasebent_t%d_walk" % (k + 1), "%s try %d: 0.5 s after the click, the still one at %s" % [tag, k + 1, still.tile])
			if swing_at < 0.0 and (said_at < 0.0 or t - said_at >= 0.5):
				said_at = t
				var chased: Variant = free.get("chase")
				var path: Variant = free.get("path")
				bot.log_line("%s try %d: WINDOW %.2f s (chase %s, %s, %s, %s): me %s (centre %s), the bear at %s, %d cells; path %s; tick %d" % [tag, k + 1, t,
					"on" if chased != null else "OFF", "HELD" if free.get("chase_held", false) else "no hold", "armed" if free.get("chase_armed", false) else "not armed",
					"owed" if free.get("chase_owed", false) else "not owed", bot.cell(), _ch_at(bot), str(_ch_bear(bot).tile) if _ch_bear(bot) != null else "-",
					World.distance(bot.cell(), _ch_bear(bot).tile) if _ch_bear(bot) != null else -1, (path as Array).size() if path is Array else str(path), World.tick])
			if swing_at < 0.0 and not _ch_swings(bot, click_tick).is_empty():
				swing_at = t
				bot.log_line("%s try %d: her blow %.2f s after the click (server tick %s)" % [tag, k + 1, t, _ch_swings(bot, click_tick).slice(0, 1)])
				await _lk_snap(bot, "chasebent_t%d_blow" % (k + 1), "%s try %d: her blow, clip %s" % [tag, k + 1, _ch_strike(bot, view)])
			if swing_at >= 0.0 and t - swing_at >= CB_AFTER_S:
				break
		var strikes := _ch_lines(bot, "windup: ", click_tick, " strikes ")
		var whiffs := _ch_lines(bot, "windup: ", click_tick, " strikes the air")
		var winds := _ch_lines(bot, "winds up at Foe", click_tick)
		var bent := walked.any(func(c: Vector2i) -> bool: return c.y != me0.y)
		blows_all += 1 if not strikes.is_empty() else 0
		var row := "try %d: %s, owed %s, blows %s (at the air %s), wind-ups %s" % [k + 1, "BENT" if bent else "STRAIGHT", ("yes at %.2f s" % owed_at) if owed_at >= 0.0 else "no",
			strikes, whiffs, winds]
		rows.append(row)
		bot.log_line("%s %s; the cells walked %s; %s" % [tag, row, walked, "ONE blow for the click" if strikes.size() == 1 else "NO blow" if strikes.is_empty() else "MORE THAN ONE"])
		# Both struck down by the server's own names (Main.monster_name: "the great bear", the brute "the orc"; the strike takes the
		# nearest), so no bear of a try before stands in the next one's line (bears left alive: 12-10's first headless run).
		for who: String in ["the great bear", "the orc"]:
			bot.log_line("%s try %d: console: %s" % [tag, k + 1, str(await bot.admin("strike Tourbot %s" % who)).strip_edges()])
		await bot.seconds(1.0)
	bot.log_line("%s verdict (joined, one client): server script errors %d; %d of %d tries with a blow; %s" % [tag, bot.server_lines("SCRIPT ERROR").size(), blows_all, CB_TRIES, rows])
	bot.expect(bot.server_lines("SCRIPT ERROR").is_empty(), tag + ": no server script error")
	bot.expect(blows_all > 0, tag + ": her blow came on a bent walk (%d of %d)" % [blows_all, CB_TRIES])


# --- pedlar711 (TASK 24, 12-08: the coordinator's ask for 711 amended (3)'s held bullet), joined, one client ---------------------
# TOUR_SERVER_ARGS="--test-hp --test-visitor=pedlar --day-minutes=3" (remote_shot.sh: --server-args the same); about 20 tour minutes.
## My body's base clip by name (the puppet's rig), or "-" (headless draws no rig).
func _ch_clip(bot: Node, view: Node) -> String:
	if view == null or bot.me() == null:
		return "-"
	var pup: Variant = _fl_puppet(view, bot.me())
	var rig: Variant = (pup as Node3D).get_meta("rig") if pup is Node3D and (pup as Node3D).has_meta("rig") else null
	return str((rig as AnimRig).base_clip()) if rig is AnimRig else "-"


## The pedlar comes into Umbrage by the road from the south-west and goes out the same way (711 amended (3)). (TASK 24's first runs:
## at 3 minutes a day the hours ran past his day and he lodged in the Mughouse, never drawn outside; now the day is set back to 90
## minutes at the join, below, his stay already counted.) --test-visitor=pedlar
## (711 amended (2)) makes him at boot at the road's way out (PD_WAY, the Held's link), walking in; a stay is 1 to 3 game days
## counted in steps when he is made, so --day-minutes=3 at boot makes it 3 to 9 minutes (the console's day_minutes later would not
## shorten it). A client joins after the server's boot, so the walk in is met partway. My client draws only the bodies near me, and
## the console's "bodies" lists no townsfolk, so I look for him along the road: console moves (named) to points on the line from the
## way to his stand (the server's "[test] --test-visitor" line names the stand), from the way inward, until my client draws him;
## where it first does is logged ("first seen at"). Then each second a still and his tile, me moved by the console beside him whenever he is over
## PD_KEEP from me (each move logged: the stills follow him, the walk is his), until he stands at his stall (still 10 s). Then I
## wait by his stall until he leaves it, and do the same each second until he is gone from my client. The walk out is WHOLE when no
## gap between his logged tiles is over 2 cells and he goes within a cell of the way; else NOT WHOLE, with where it broke. The
## hour is set to 11 by the console before each walk (the hour moves no stay: World.steps runs on).
const PD_WAY := Vector2i(130, 244)
const PD_KEEP := 6
const PD_STAY_MOST_S := 900.0
const PD_SWEEP := 5


func _pd_him(bot: Node) -> GridEntity:
	for e: GridEntity in bot.seen():
		# bot.label reads "<node> <name> <kind>" ("Resident_visitor_visitor_wilds_store_1 Jory Resident"): a pedlar's name as a word of it.
		if e is Resident and Array(bot.label(e).split(" ")).any(func(w: String) -> bool: return w in PEDLAR_NAMES):
			return e
	return null


## The townsfolk my client draws within 10 of me: "label (class) at tile".
func _pd_folk(bot: Node) -> Array:
	var out: Array = []
	for e: GridEntity in bot.seen(""):
		if not e is Player and not e is Monster and World.distance(e.tile, bot.cell()) <= 10:
			out.append("%s (%s) at %s" % [bot.label(e), e.get_class() if e.get_script() == null else (e.get_script() as Script).get_global_name(), e.tile])
	return out


## His stand's cell from the server's "[test] --test-visitor: ... his stand [P: (x, y), S: ...]" line, or (-1, -1).
func _pd_stand(line: String) -> Vector2i:
	var p := line.get_slice("[P: (", 1).get_slice(")", 0)
	return Vector2i(p.get_slice(",", 0).to_int(), p.get_slice(",", 1).strip_edges().to_int()) if p.contains(",") else Vector2i(-1, -1)


## Him found by console moves along the line from the way to [param stand], PD_SWEEP points from the way inward; true once drawn.
func _pd_sweep(bot: Node, tag: String, stand: Vector2i) -> bool:
	for k in PD_SWEEP + 1:
		if _pd_him(bot) != null:
			return true
		var at := Vector2i((Vector2(PD_WAY) + (Vector2(stand) - Vector2(PD_WAY)) * (float(k) / PD_SWEEP)).round())
		bot.log_line("%s looking along the road, %d of %d: console: %s" % [tag, k, PD_SWEEP, str(await bot.admin("move Tourbot %d %d wilds" % [at.x, at.y])).strip_edges()])
		await bot.until(func() -> bool: return _pd_him(bot) != null, 2.0)
	return _pd_him(bot) != null


## Me moved by the console to a free cell beside [param at] (named: the stills follow him; the walk is his).
func _pd_keep_up(bot: Node, tag: String, at: Vector2i) -> void:
	var near := at + Vector2i(2, 2)
	bot.log_line("%s me moved beside him (%s -> near %s): %s" % [tag, bot.cell(), at, str(await bot.admin("move Tourbot %d %d wilds" % [near.x, near.y])).strip_edges()])
	await bot.until(func() -> bool: return World.distance(bot.cell(), at) <= PD_KEEP + 2, 4.0)


## Each second a still, and his tile each time my client draws it on a new cell (every frame between), while [param go_on] says so,
## up to [param most] s; his tiles back, in order.
func _pd_follow(bot: Node, tag: String, name: String, most: float, go_on: Callable) -> Array:
	var tiles: Array = []
	var t0: int = bot.now_msec()
	var n := 0
	while bot.now_msec() - t0 < most * 1000.0:
		var him := _pd_him(bot)
		if not go_on.call(him):
			break
		if him != null:
			if tiles.is_empty() or tiles[-1] != him.tile:
				tiles.append(him.tile)
			if World.distance(him.tile, bot.cell()) > PD_KEEP:
				await _pd_keep_up(bot, tag, him.tile)
		n += 1
		await _lk_snap(bot, "%s_%03d" % [name, n], "%s: him %s (%s), %d from me" % [tag, him.tile if him != null else "NOT SEEN",
			bot.label(him) if him != null else "-", World.distance(him.tile, bot.cell()) if him != null else -1])
		var t1: int = bot.now_msec()
		while bot.now_msec() - t1 < 1000:
			await bot.frames(1)
			var h2 := _pd_him(bot)
			if h2 != null and (tiles.is_empty() or tiles[-1] != h2.tile):
				tiles.append(h2.tile)
	return tiles


## The largest gap between two of [param tiles] in a row, and the index after it.
func _pd_gap(tiles: Array) -> Array:
	var most := 0
	var at := -1
	for i in range(1, tiles.size()):
		var d := World.distance(tiles[i - 1], tiles[i])
		if d > most:
			most = d
			at = i
	return [most, at]


func _pedlar711(bot: Node) -> void:
	var tag := "VERIFY pedlar711"
	var made: Array = bot.server_lines("--test-visitor: a pedlar comes")
	# His stay was counted in steps at --day-minutes=3 (3 to 9 minutes); the day back to 90 minutes at once, so the hour holds at 11
	# (by day he keeps the town side, not the Mughouse: Main._inn_town_side) and his first two game hours (enter_at) last 7.5 minutes.
	bot.log_line("%s the server: %s; console: %s; %s" % [tag, made if not made.is_empty() else "NO pedlar made (TOUR_SERVER_ARGS needs --test-hp --test-visitor=pedlar)",
		await bot.admin("day_minutes 90"), await bot.admin("hour 11")])
	await bot.settled()
	var stand := _pd_stand(str(made[0]) if not made.is_empty() else "")
	bot.log_line("%s at the join: his stand %s, the way %s; my client %s; me at %s; the server's towns: %s" % [tag, stand, PD_WAY,
		_pd_him(bot).tile if _pd_him(bot) != null else "does not draw him", bot.cell(), bot.server_lines("the pedlar").slice(-2)])
	# The walk in whole: me by the way, the zone rebuilt (the console's "zone reset wilds", the R key's reset): a visitor in his first two
	# game hours is made again at the way (enter_at) and walks in.
	await _pl_go(bot, PD_WAY + Vector2i(3, -3))
	await bot.settled()
	var me0_id: int = bot.me().get_instance_id() if bot.me() != null else 0
	bot.log_line("%s console (the zone rebuilt, so he is made at the way again): %s" % [tag, str(await bot.admin("zone reset wilds")).left(80)])
	await bot.until(func() -> bool: return bot.me() != null and bot.me().get_instance_id() != me0_id, 30.0)
	await bot.until(func() -> bool: return _pd_him(bot) != null, 10.0)
	if _pd_him(bot) == null and stand.x >= 0:
		bot.log_line("%s not drawn by the way after the rebuild: looking along the road" % tag)
		await _pd_sweep(bot, tag, stand)
	await _lk_cam(bot, NAN, true)
	var view: Node = bot.main.get("_client3d")
	if view != null:
		view.set("_zoom_to", 1.0)
		view.set("zoom", 1.0)
	var first := _pd_him(bot)
	var first_at: Variant = first.tile if first != null else null
	bot.log_line("%s first seen at %s (%s), %d from the way" % [tag, first_at if first_at != null else "-", bot.label(first) if first != null else "NOT SEEN",
		World.distance(first_at, PD_WAY) if first_at != null else -1])
	var stood := {"at": Vector2i(-1, -1), "since": bot.now_msec()}
	var walk_in: Array = await _pd_follow(bot, tag + " in", "pedlar711_in", 300.0, func(h: Variant) -> bool:
		if h == null:
			return bot.now_msec() - int(stood["since"]) < 10000
		if (h as GridEntity).tile != stood["at"]:
			stood["at"] = (h as GridEntity).tile
			stood["since"] = bot.now_msec()
		return bot.now_msec() - int(stood["since"]) < 10000)
	var stall: Vector2i = stood["at"]
	var gap_in := _pd_gap(walk_in)
	bot.log_line("%s walk in: %d tiles from %s to %s (where he stood 10 s), the most between two %d cells; %s" % [tag, walk_in.size(),
		walk_in[0] if not walk_in.is_empty() else "-", stall, gap_in[0], walk_in])
	# Wait by his stall for him to leave it.
	var t_wait: int = bot.now_msec()
	var left := false
	var said := -1
	var seen_wait: Array = []  # His tile each time my client draws it on a new cell while I wait: the walk out's start, from the stall.
	while bot.now_msec() - t_wait < PD_STAY_MOST_S * 1000.0 and not left:
		var h := _pd_him(bot)
		if h == null and stall.x < 0 and stand.x >= 0:
			stall = stand
			bot.log_line("%s never seen walking in: waiting at his stand %s" % [tag, stand])
		if h == null and stall.x >= 0 and World.distance(bot.cell(), stall) > PD_KEEP:
			await _pd_keep_up(bot, tag, stall)
		var minute := int((bot.now_msec() - t_wait) / 60000.0)
		if minute != said:
			said = minute
			bot.log_line("%s waiting %d min: him %s; townsfolk my client draws within 10 of me %s" % [tag, minute, h.tile if h != null else "NOT SEEN",
				_pd_folk(bot)])
		var t1: int = bot.now_msec()
		while bot.now_msec() - t1 < 1000 and not left:
			await bot.frames(1)
			var h2 := _pd_him(bot)
			if h2 != null and (seen_wait.is_empty() or seen_wait[-1] != h2.tile):
				seen_wait.append(h2.tile)
			left = h2 != null and stall.x >= 0 and World.distance(h2.tile, stall) > 3
	bot.log_line("%s he %s after %.0f s, at %s; console: %s" % [tag, "LEFT his stall" if left else "did NOT leave his stall", (bot.now_msec() - t_wait) / 1000.0,
		_pd_him(bot).tile if _pd_him(bot) != null else "-", await bot.admin("hour 11")])
	var walk_out: Array = []
	if left:
		# From his last cell within 1 of the stall, drawn while I waited, so the walk out is judged from the stall itself.
		var from := 0
		for k in seen_wait.size():
			if World.distance(seen_wait[k], stall) <= 1:
				from = k
		walk_out = seen_wait.slice(from)
		var unseen := {"since": 0}
		var followed: Array = await _pd_follow(bot, tag + " out", "pedlar711_out", 400.0, func(h: Variant) -> bool:
			if h != null:
				unseen["since"] = 0
				return true
			if int(unseen["since"]) == 0:
				unseen["since"] = bot.now_msec()
			return bot.now_msec() - int(unseen["since"]) < 3000)
		for c: Variant in followed:
			if walk_out.is_empty() or walk_out[-1] != c:
				walk_out.append(c)
	var gap_out := _pd_gap(walk_out)
	var last: Variant = walk_out[-1] if not walk_out.is_empty() else null
	var went: Array = bot.server_lines("the pedlar goes on")
	var gone_by_way: bool = last != null and World.distance(last, PD_WAY) <= 1 and _pd_him(bot) == null
	var whole: bool = left and gone_by_way and int(gap_out[0]) <= 2
	# The line's own claim (711 amended (3): he goes out "the same way"; the coordinator, 12-09, from the Lenovo's stills: in by the road
	# along y 239, out over the meadow): each cell of the walk out within 1 of a cell of the walk in or of a road cell (Main._on_road,
	# the zone's terrain roads, my client's level); the first that is neither is named.
	# The roads from the level as the game parses it (Level.load_level's terrain "roads", the curves Main._on_road reads on the server;
	# a client's World.zone.main has none: 12-09's first run read 0), each curve's cells by its width (Curves.cells).
	var road_cells := {}
	var road_n := 0
	for road: Dictionary in (Level.load_level("wilds").get("terrain", {}) as Dictionary).get("roads", []):
		road_n += 1
		for each: Vector2i in Curves.cells(road["curve"], false):
			road_cells[each] = true
	# From the square's road end (the coordinator, 12-09: "from the square's road end to the way"): the cells before the first that
	# is within 1 of a road or the walk in (his stall to the road) are named and not judged.
	var neither: Array = []
	var met := false
	var before_road: Array = []
	for c: Vector2i in walk_out:
		var near := false
		for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			if (c + d) in walk_in or road_cells.has(c + d):
				near = true
				break
		met = met or near
		if not met:
			before_road.append(c)
		elif not near:
			neither.append(c)
	var same_way: bool = left and road_n > 0 and walk_in.size() > 0 and met and neither.is_empty()
	bot.log_line("%s the walk out meets a road or the walk in at its cell %d (%s); before it, from his stall, not judged: %s" % [tag, before_road.size(),
		walk_out[before_road.size()] if met else "never", before_road])
	bot.log_line("%s the way out against the way in: %d of %d cells out are neither within 1 of the walk in nor of a road (the level's roads %d, %d cells); %s%s" % [tag,
		neither.size(), walk_out.size(), road_n, road_cells.size(), "the first %s" % [neither[0]] if not neither.is_empty() else "none", (", all: %s" % [neither]) if not neither.is_empty() else ""])
	var why: Array = []
	if not left:
		why.append("he never left his stall in %.0f s" % PD_STAY_MOST_S)
	elif not gone_by_way:
		why.append("last seen at %s, %d from the way; my client %s; the server's towns %s" % [last, World.distance(last, PD_WAY) if last != null else -1,
			"still draws him" if _pd_him(bot) != null else "does not draw him", went])
	if int(gap_out[0]) > 2:
		why.append("a gap of %d cells before his tile %d (%s)" % [gap_out[0], gap_out[1], walk_out[int(gap_out[1])]])
	bot.log_line("%s walk out: %d tiles from %s to %s, the most between two %d cells; %s" % [tag, walk_out.size(), walk_out[0] if not walk_out.is_empty() else "-",
		last, gap_out[0], walk_out])
	bot.log_line("%s verdict (joined, one client): server script errors %d; walk in %d tiles, first seen at %s; the walk out %s%s" % [tag,
		bot.server_lines("SCRIPT ERROR").size(), walk_in.size(), first_at if first_at != null else "-", "WHOLE" if whole else "NOT WHOLE", "" if whole else " (" + "; ".join(why) + ")"]
		+ ("; THE SAME WAY" if same_way else "; NOT THE SAME WAY (%s)" % ("the first cell off both %s" % [neither[0]] if not neither.is_empty() else "no walk in, no walk out or no roads read")))
	bot.expect(whole, tag + ": the pedlar walked out from his stall to the way and was gone there")
	bot.expect(same_way, tag + ": he went out the same way he came in (the walk in reversed or a road under him, each cell within 1)")


# --- mugdoor (TASK 24, 12-08: Jeff's report "mughouse, 1 entry is buggy, often you end up in the shell", your_reports.md row) -----
## The Mughouse's door in and out, as a player goes, on EACH of its link cells: main's levels/wilds/level.json gives the Mughouse
## (buildings/27, I1) two link cells into umbrage_tavern (level_links [3, 8] and [4, 8]) and umbrage_tavern two back to the wilds
## ([5, 14] and [6, 14]); the cells are read from my client's level (main.level's links), never typed here (the coordinator's mend,
## 12-09: Jeff's "1 entry" may be one of the two). For each link cell each way: MD_EACH tries by a click on it (bot.click, a parsed
## press, at its point on the screen; in from a start a few cells off, MD_STARTS, out from where I stand inside), MD_EACH by W held
## onto it from the cell before it (straight, keys "wasd" at the camera's yaw pointing most along the step), and one by W held
## diagonally across the pair (from the cell before the OTHER link cell onto this one, as a player drifts). In and out alternate;
## a try begun in the wrong zone (after a failed one) is set up by the console, named. After each: the zone and the cell I stand on,
## the last cell my client drew me on before the zone changed ("left by"), whether I stand inside a building's footprint in the
## wilds (the empty shell: Companion.building_at) and the seconds; a still at the low camera, named for its cell.
## A try is IN or OUT when the zone changed and I stand outside any building's footprint in the wilds (out) or in umbrage_tavern
## (in); SHELL in the Mughouse's footprint in the wilds; STAYED when the zone did not change in MD_MOST s; ELSEWHERE in another zone.
## "VERIFY mugdoor verdict": per link cell its tries and IN/OUT, SHELL, STAYED and ELSEWHERE, and by click, W and W across; the
## tour fails on any SHELL; the coordinator judges on the per-cell counts.
const MD_EACH := 3
const CH_AFTER_S := 6.0
const MD_AIM := 3
const MD_DRIFT_S := 4.0
const MD_MOST := 6.0
const MD_STARTS: Array = [Vector2i(183, 207), Vector2i(182, 211), Vector2i(184, 209), Vector2i(181, 205), Vector2i(185, 212)]


## Every link cell in my client's level to [param zone], in order.
func _md_links(bot: Node, zone: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for l: Variant in bot.main.level.get("links", []):
		if l is Dictionary and str((l as Dictionary).get("to_map", "")) == zone:
			var c: Vector2i = (l as Dictionary).get("tile", Vector2i(-1, -1))
			if c.x >= 0 and not c in out:
				out.append(c)
	out.sort()
	return out


## The cell before link cell [param c]: its side neighbour across the pair's line (not along it), walkable and not a link cell; in
## the wilds the side away from the building's middle (the Mughouse's footprint takes in its doorstep, so "outside any footprint"
## found none: 12-09's first mended run walked from 3 cells off); (-1, -1) if none.
func _md_before(c: Vector2i, cells: Array[Vector2i], wilds: bool) -> Vector2i:
	var axis := Vector2i(1, 0)
	for o: Vector2i in cells:
		if o != c:
			axis = Vector2i(signi(o.x - c.x), signi(o.y - c.y))
	var normal := Vector2i(axis.y, axis.x)
	var rect := Rect2i()
	if wilds:
		for q: Vector2i in [c, c + normal, c - normal]:
			var bld: Dictionary = Companion.building_at(q)
			if bld.get("rect") is Rect2i:
				rect = bld["rect"]
				break
	var best := Vector2i(-1, -1)
	for n: Vector2i in [normal, -normal]:
		var b := c + n
		if not World.is_walkable(b) or b in cells:
			continue
		if best.x < 0 or (rect.has_area() and Vector2(b).distance_to(Vector2(rect.get_center())) > Vector2(best).distance_to(Vector2(rect.get_center()))):
			best = b
	return best


## My cell each frame while I am in [param zone0], into [param seen]["last"], until [param seen]["done"]: run without await beside
## the try (a click's walk awaits its own arrival, so a check after it never sees the cells between).
func _md_track(bot: Node, zone0: String, seen: Dictionary) -> void:
	while not bool(seen.get("done", false)):
		if bot.zone() == zone0 and bot.me() != null:
			seen["last"] = bot.cell()
		await bot.frames(1)


## Where I stand after a try, in words, and its kind: IN, OUT, SHELL or STAYED.
func _md_after(bot: Node, zone0: String, wanted: String) -> Array:
	var b: Dictionary = Companion.building_at(bot.cell()) if bot.zone() == "wilds" else {}
	var kind := "STAYED"
	if bot.zone() != zone0:
		kind = ("IN" if bot.zone() == wanted else "ELSEWHERE") if wanted == "umbrage_tavern" else ("OUT" if b.is_empty() else "SHELL")
	elif zone0 == "wilds" and not b.is_empty():
		kind = "SHELL"
	return [kind, "%s at %s%s" % [bot.zone(), bot.cell(), (" inside %s %s" % [b.get("slot", "?"), b.get("rect", "")]) if not b.is_empty() else ""]]


## The door leaf's drawn centre over link cell [param c] at mid height (the door's own pick volume, Client3D's "Pick" area: its edge's
## half, the ground to the frame's height), on the screen; NaN when none is drawn near it or it is off the screen (headless: no camera).
func _md_leaf_point(view: Node, c: Vector2i) -> Vector2:
	var cam: Variant = view.get("_camera") if view != null else null
	if not cam is Camera3D:
		return Vector2(NAN, NAN)
	var ground: Vector3 = view.to_global(view.call("_tile_position", c))
	var best: Variant = null
	var doorways: Dictionary = view.get("_doorways")
	for key: Vector3i in doorways:
		for area: Node in (doorways[key] as Node).find_children("Pick*", "Area3D", true, false):
			if area.get_meta("door", null) != key or area.get_child_count() == 0:
				continue
			var at: Vector3 = (area.get_child(0) as Node3D).global_position
			var flat := Vector2(at.x - ground.x, at.z - ground.z).length()
			if flat <= 1.0 and (best == null or flat < Vector2((best as Vector3).x - ground.x, (best as Vector3).z - ground.z).length()):
				best = at
	if best == null or (cam as Camera3D).is_position_behind(best):
		return Vector2(NAN, NAN)
	var point: Vector2 = (cam as Camera3D).unproject_position(best)
	return point if view.get_viewport().get_visible_rect().has_point(point) else Vector2(NAN, NAN)


## A press at screen [param point] as bot.click makes one (Main's own handler, the event's own position: Main picks through it,
## 935 amended (9)), for a point that is no cell's ground point (the door leaf as drawn).
func _md_press_point(bot: Node, point: Vector2, grid: Vector2) -> void:
	for pressed: bool in [true, false]:
		bot.main.set("_pick_grid", grid)
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		bot.main.call("_unhandled_input", event)
		if pressed:
			await bot.frames(1)


## The Mughouse's footprint and its doorstep, from the level as the game parses it (Level.load_level, not play): building 27's rect
## and blocks, whether each link cell's doorstep (outward) and the cell behind it (inward) are floor (the terrain's "floor": what the
## console's move and the walk stand on), in the footprint, or under a decor piece; and over every wilds building with an inside,
## how many have doorsteps that are not floor.
func _md_level_line(bot: Node, tag: String) -> void:
	var parsed := Level.load_level("wilds")
	var floor_cells := {}
	for cell: Vector2i in parsed.get("terrain", {}).get("floor", []):
		floor_cells[cell] = true
	var decor_cells := {}
	for d: Variant in parsed.get("decor", []):
		if d is Dictionary and (d as Dictionary).get("cell") is Vector2i:
			decor_cells[(d as Dictionary)["cell"]] = str((d as Dictionary).get("kind", (d as Dictionary).get("piece", "?")))
	var link_cells := {}
	for l: Variant in parsed.get("links", []):
		if l is Dictionary and (l as Dictionary).get("tile") is Vector2i:
			link_cells[(l as Dictionary)["tile"]] = str((l as Dictionary).get("to_map", ""))
	var houses := 0
	var steps_off := 0
	var named: Array = []
	for b: Dictionary in parsed.get("buildings", []):
		var cells := Level.building_cells(b)
		var own := {}
		for c: Vector2i in cells:
			own[c] = true
		var doors: Array = []
		for c: Vector2i in link_cells:
			if own.has(c) or World.distance(c, (b["rect"] as Rect2i).get_center()) <= maxi((b["rect"] as Rect2i).size.x, (b["rect"] as Rect2i).size.y):
				if own.has(c):
					doors.append(c)
		if doors.is_empty():
			continue
		houses += 1
		var facing: Vector2i = b.get("facing", Vector2i(0, 1))
		var off: Array = []
		for c: Vector2i in doors:
			var step: Vector2i = c + facing
			if own.has(step) or not floor_cells.has(step):
				off.append("%s (%s, %s%s)" % [step, "floor" if floor_cells.has(step) else "not floor", "in the footprint" if own.has(step) else "outside the footprint",
					(", decor " + decor_cells[step]) if decor_cells.has(step) else ""])
		if not off.is_empty():
			steps_off += 1
		if str(b.get("code", "")) == "I1" or named.size() < 3 and not off.is_empty():
			named.append("%s %s rect %s facing %s: links %s; doorsteps in the footprint or not floor %s; behind %s" % [b.get("code", "?"), b.get("slot", "?"), b["rect"], facing, doors, off,
				doors.map(func(c: Vector2i) -> String: return "%s %s%s" % [c - facing, "floor" if floor_cells.has(c - facing) else "not floor", " footprint" if own.has(c - facing) else ""])])
	bot.log_line("%s LEVEL (Level.load_level(\"wilds\"), not play): %d buildings with a link on their footprint; %d with a doorstep (the cell beyond a link cell, by its facing) inside their own footprint or not floor (a cell in a shell's footprint is set outside its door at an arrival: Main._out_of_shell, 811 amended (8)); %s" % [
		tag, houses, steps_off, named])


func _mugdoor(bot: Node) -> void:
	var tag := "VERIFY mugdoor"
	bot.log_line("%s console: %s" % [tag, await bot.admin("hour 12")])
	await _pl_go(bot, MD_STARTS[0])
	await bot.settled()
	await _lk_cam(bot, NAN, true)
	var view: Node = bot.main.get("_client3d")
	if view != null:
		view.set("_zoom_to", 1.0)
		view.set("zoom", 1.0)
	var ins := _md_links(bot, "umbrage_tavern")
	bot.log_line("%s the Mughouse's link cells into umbrage_tavern in my client's level: %s" % [tag, ins])
	var plan_in: Array = []
	for c: Vector2i in ins:
		for k in MD_EACH:
			plan_in.append_array([{"in": true, "how": "click", "cell": c}, {"in": true, "how": "W", "cell": c}])
		plan_in.append({"in": true, "how": "W across", "cell": c})
	var plan_out: Array = []  # Made once I first stand inside, from that level's links.
	var tally := {}  # "<zone> <cell>" -> {tries, good, SHELL, STAYED, ELSEWHERE, click, W, W across (good/tries)}
	var tries: Array = []
	var controls0: String = Net.controls
	var n := 0
	var i_in := 0
	var i_out := 0
	var safety := 0
	while (i_in < plan_in.size() or plan_out.is_empty() or i_out < plan_out.size()) and safety < 80:
		safety += 1
		var going_in: bool = bot.zone() == "wilds"
		if going_in and i_in >= plan_in.size():
			bot.log_line("%s set up by the console (an out try owed): %s" % [tag, await bot.admin("move Tourbot 5 13 umbrage_tavern")])
			await bot.settled()
			await bot.seconds(1.0)
			continue
		if not going_in and plan_out.is_empty():
			var outs := _md_links(bot, "wilds")
			bot.log_line("%s umbrage_tavern's link cells back to the wilds in my client's level: %s" % [tag, outs])
			for c: Vector2i in outs:
				for k in MD_EACH:
					plan_out.append_array([{"in": false, "how": "W", "cell": c}, {"in": false, "how": "click", "cell": c}])
				plan_out.append({"in": false, "how": "W across", "cell": c})
			if plan_out.is_empty():
				bot.log_line("%s NO link back to the wilds in my client's level" % tag)
				break
		if not going_in and i_out >= plan_out.size():
			bot.log_line("%s set up by the console (an in try owed): %s" % [tag, await bot.admin("move Tourbot %d %d wilds" % [MD_STARTS[0].x, MD_STARTS[0].y])])
			await bot.settled()
			await bot.seconds(1.0)
			continue
		var t: Dictionary = plan_in[i_in] if going_in else plan_out[i_out]
		if going_in:
			i_in += 1
		else:
			i_out += 1
		n += 1
		var cells: Array[Vector2i] = ins if going_in else _md_links(bot, "wilds")
		var cell: Vector2i = t["cell"]
		var how: String = t["how"]
		var zone0: String = bot.zone()
		var other := cell
		for o: Vector2i in cells:
			if o != cell:
				other = o
		var start := Vector2i(-1, -1)
		if how == "click":
			if going_in:
				start = MD_STARTS[(n / 2) % MD_STARTS.size()]
				await _lp_walk(bot, start, 0, 20.0)
		else:
			start = _md_before(cell if how == "W" else other, cells, going_in)
			if start.x >= 0 and bot.cell() != start:
				await _lp_walk(bot, start, 0, 20.0)
			if start.x >= 0 and bot.cell() != start:
				# The click did not bring me there. 12-09's runs: a click on the Mughouse's doorstep ((179, 208), (179, 209)) left me
				# on (181, 208), and the console's move there lands on (181, 208) too ("nearest walkable"), though my client draws me
				# over (179, 208) walking in. So the cell before is the first along the door's normal, outward, that the console puts me
				# on exactly; each named in the log.
				var on: Variant = World.get_entity_at(start)
				var step := start - (cell if how == "W" else other)
				var first := start
				for k in 4:
					var cand: Vector2i = first + step * k
					var said: String = str(await bot.admin("move Tourbot %d %d %s" % [cand.x, cand.y, zone0])).strip_edges()
					await bot.until(func() -> bool: return bot.cell() == cand, 3.0)
					bot.log_line("%s %d: the click to the cell before %s left me on %s (on it: %s); console to %s: %s; I stand on %s" % [tag, n,
						first, bot.cell(), bot.label(on) if on != null else "nobody", cand, said, bot.cell()])
					if bot.cell() == cand:
						start = cand
						break
		await bot.seconds(0.5)
		var from: Vector2i = bot.cell()
		if how != "click" and from != start:
			bot.log_line("%s %d: NOT at the cell before (%s), I stand on %s" % [tag, n + 0, start, from])
		var t0: int = bot.now_msec()
		var keys := ""
		var seen := {"last": from, "done": false}
		_md_track(bot, zone0, seen)
		if how == "click":
			await _lp_walk(bot, cell, 0, MD_MOST)
		else:
			keys = _ch_keys_away(view, Vector2(cell - bot.cell()))
			Net.controls = "wasd"
			bot.main.set("test_keys_held", keys)
		await bot.until(func() -> bool: return bot.zone() != zone0, MD_MOST)
		seen["done"] = true
		var took: float = (bot.now_msec() - t0) / 1000.0
		bot.main.set("test_keys_held", "")
		Net.controls = controls0
		await bot.settled()
		await bot.seconds(0.8)
		var after := _md_after(bot, zone0, "umbrage_tavern" if going_in else "wilds")
		var good: bool = after[0] == ("IN" if going_in else "OUT")
		var key := "%s %s" % [zone0, cell]
		var row: Dictionary = tally.get(key, {"tries": 0, "good": 0, "SHELL": 0, "STAYED": 0, "ELSEWHERE": 0, "click": [0, 0], "W": [0, 0], "W across": [0, 0]})
		row["tries"] = int(row["tries"]) + 1
		row["good"] = int(row["good"]) + (1 if good else 0)
		if after[0] in ["SHELL", "STAYED", "ELSEWHERE"]:
			row[after[0]] = int(row[after[0]]) + 1
		row[how] = [int(row[how][0]) + (1 if good else 0), int(row[how][1]) + 1]
		tally[key] = row
		bot.log_line("%s %d %s %s onto %s %s: from %s%s; left by %s: %s after %.1f s, %s" % [tag, n, "in" if going_in else "out", how, zone0, cell, from,
			(", keys \"%s\"" % keys) if keys != "" else "", seen["last"], after[0], took, after[1]])
		await _lk_snap(bot, "mugdoor_%02d_%s_%s_%d_%d" % [n, "in" if going_in else "out", how.replace(" ", "_"), cell.x, cell.y],
			"%s %d %s %s onto %s: left by %s, %s, %s" % [tag, n, "in" if going_in else "out", how, cell, seen["last"], after[0], after[1]])
		tries.append("%d %s %s %s %s" % [n, "in" if going_in else "out", how, cell, after[0]])
		if after[0] == "SHELL" or after[0] == "STAYED" or after[0] == "ELSEWHERE":
			# Back to a known start by the console, named, so the next try is a player's again.
			var back := "move Tourbot %d %d wilds" % [MD_STARTS[0].x, MD_STARTS[0].y] if going_in or after[0] == "SHELL" else "move Tourbot 5 13 umbrage_tavern"
			bot.log_line("%s %d: back by the console: %s" % [tag, n, await bot.admin(back)])
			await bot.settled()
			await bot.seconds(1.0)
	# The door as a player sees it (the coordinator, 12-09): per link cell into umbrage_tavern, MD_AIM presses at the door leaf's drawn
	# centre, on its doorstep cell and on the footprint cell behind it, each from two starts (straight on, and from the side along the
	# wall). Each: the cell the pick resolved to (Client3D.mouse_grid through the press's point), the walk's target (Main's
	# _click_ground_cell), where I end and after how long, IN, SHELL, STAYED or ELSEWHERE, and a still. Back by the console, named.
	await _md_level_line(bot, tag)
	if bot.zone() != "wilds":
		bot.log_line("%s aimed: set up by the console: %s" % [tag, await bot.admin("move Tourbot %d %d wilds" % [MD_STARTS[0].x, MD_STARTS[0].y])])
		await bot.settled()
	var aimed := {}
	var an := 0
	# Each cell's starts and aims read here, in the wilds (12-09's first run read the second cell's inside the tavern, off the map).
	var plans := {}
	for c: Vector2i in ins:
		var other := c
		for o: Vector2i in ins:
			if o != c:
				other = o
		var axis := Vector2i(signi(other.x - c.x), signi(other.y - c.y))
		var out_n := _md_before(c, ins, true) - c
		plans[c] = {"starts": {"straight": c + out_n * 4, "side": c + out_n * 2 - axis * 4}, "targets": {"doorstep": c + out_n, "behind": c - out_n}}
		bot.log_line("%s aimed: link cell %s, outward %s: starts %s, aims %s" % [tag, c, out_n, plans[c]["starts"], plans[c]["targets"]])
	for c: Vector2i in ins:
		var starts: Dictionary = plans[c]["starts"]
		var targets: Dictionary = plans[c]["targets"]
		for what: String in ["leaf", "doorstep", "behind"]:
			for from_name: String in ["straight", "side"]:
				for k in MD_AIM:
					an += 1
					var start: Vector2i = starts[from_name]
					var said: String = str(await bot.admin("move Tourbot %d %d wilds" % [start.x, start.y])).strip_edges()
					await bot.settled()
					await bot.seconds(0.6)
					var label := "%s aimed %d %s of %s from %s (%s)" % [tag, an, what, c, from_name, bot.cell()]
					var point := Vector2(NAN, NAN)
					var cell_aim := Vector2i(-1, -1)
					if what == "leaf":
						point = _md_leaf_point(view, c)
					else:
						cell_aim = targets[what]
						point = bot.screen_point(cell_aim) if DisplayServer.get_name() != "headless" else Vector2(NAN, NAN)
					if what == "leaf" and is_nan(point.x):
						bot.log_line("%s: NOT RUN: no door leaf drawn on the screen over %s (%s); console: %s" % [label, c,
							"headless: no camera" if DisplayServer.get_name() == "headless" else "none within 1 of it, or off the screen", said])
						var row0: Dictionary = aimed.get("%s %s" % [c, what], {})
						row0["NOT RUN"] = int(row0.get("NOT RUN", 0)) + 1
						aimed["%s %s" % [c, what]] = row0
						continue
					# What the game makes of the press, read the way Main reads it (press_at, then mouse_grid; _click_ground_cell).
					var grid := Vector2(cell_aim)
					if not is_nan(point.x):
						view.set("press_at", point)
						grid = view.call("mouse_grid")
						view.set("press_at", Vector2(INF, INF))
					var picked := Vector2i(roundi(grid.x), roundi(grid.y)) if not is_nan(grid.x) else Vector2i(-1, -1)
					var goal: Vector2i = bot.main.call("_click_ground_cell", grid)
					var zone0: String = bot.zone()
					var t0: int = bot.now_msec()
					var seen := {"last": bot.cell(), "done": false}
					_md_track(bot, zone0, seen)
					if what == "leaf":
						await _md_press_point(bot, point, grid)
					else:
						await bot.click(cell_aim)
					await bot.until(func() -> bool: return bot.zone() != zone0, MD_MOST)
					seen["done"] = true
					var took: float = (bot.now_msec() - t0) / 1000.0
					await bot.settled()
					await bot.seconds(0.8)
					var after := _md_after(bot, zone0, "umbrage_tavern")
					var row: Dictionary = aimed.get("%s %s" % [c, what], {})
					row[after[0]] = int(row.get(after[0], 0)) + 1
					aimed["%s %s" % [c, what]] = row
					bot.log_line("%s: pressed at %s; the pick %s (grid %s); the walk's target %s; left by %s: %s after %.1f s, %s" % [label,
						"(%.0f, %.0f)" % [point.x, point.y] if not is_nan(point.x) else "the cell (headless)", picked, grid, goal, seen["last"], after[0], took, after[1]])
					await _lk_snap(bot, "mugdoor_aim_%02d_%s_%d_%d_%s" % [an, what, c.x, c.y, from_name], "%s: %s, %s" % [label, after[0], after[1]])
	# The drift (the coordinator, 12-09): W held along the wall line across the doorstep row, from the north and from the south, on the
	# column just outside the footprint and on the doorstep column itself, MD_DRIFT_S at most or until the zone changes. Each: every
	# cell my client drew me on (footprint cells marked *), where I end, IN, SHELL, STAYED or ELSEWHERE, and a still.
	var drifts := {}
	if ins.size() == 2:
		var c0: Vector2i = ins[0]
		var c1: Vector2i = ins[1]
		var along := Vector2i(signi(c1.x - c0.x), signi(c1.y - c0.y))
		var out_n: Vector2i = (plans[c0]["targets"]["doorstep"] as Vector2i) - c0  # Read in the wilds, before the aims (I may stand inside now).
		for col: int in [2, 1]:
			for from_end: String in ["north", "south"]:
				var lead: Vector2i = c0 if from_end == "north" else c1
				var dir: Vector2i = -along if from_end == "north" else along
				var start: Vector2i = lead + out_n * col + dir * 4
				var going: Vector2i = -dir
				if bot.zone() != "wilds":
					await bot.admin("move Tourbot %d %d wilds" % [MD_STARTS[0].x, MD_STARTS[0].y])
					await bot.settled()
				var said: String = str(await bot.admin("move Tourbot %d %d wilds" % [start.x, start.y])).strip_edges()
				await bot.settled()
				await bot.seconds(0.6)
				var label := "%s drift from the %s along %s (aimed start %s, I stand on %s)" % [tag, from_end, "the doorstep column" if col == 1 else "the column outside",
					start, bot.cell()]
				var zone0: String = bot.zone()
				var cells: Array = []
				var keys := _ch_keys_away(view, Vector2(going))
				Net.controls = "wasd"
				bot.main.set("test_keys_held", keys)
				var t0: int = bot.now_msec()
				while bot.now_msec() - t0 < int(MD_DRIFT_S * 1000.0) and bot.zone() == zone0:
					await bot.frames(1)
					if bot.zone() == zone0 and bot.me() != null and (cells.is_empty() or cells[-1] != str(bot.cell()) and cells[-1] != str(bot.cell()) + "*"):
						cells.append(str(bot.cell()) + ("*" if not Companion.building_at(bot.cell()).is_empty() else ""))
				var took: float = (bot.now_msec() - t0) / 1000.0
				bot.main.set("test_keys_held", "")
				Net.controls = controls0
				await bot.settled()
				await bot.seconds(0.8)
				var after := _md_after(bot, zone0, "umbrage_tavern")
				drifts["%s %s" % [from_end, "doorstep column" if col == 1 else "outside column"]] = after[0]
				bot.log_line("%s: console %s; keys \"%s\" held toward %s for %.1f s: cells %s; %s, %s" % [label, said, keys, going, took, cells, after[0], after[1]])
				await _lk_snap(bot, "mugdoor_drift_%s_col%d" % [from_end, col], "%s: %s, %s" % [label, after[0], after[1]])
	bot.log_line("%s drift verdict: %s" % [tag, drifts])
	var aim_lines: Array = []
	for key: String in aimed:
		aim_lines.append("%s: %s" % [key, aimed[key]])
	bot.log_line("%s aimed verdict: per link cell and aim (counts of IN, SHELL, STAYED, ELSEWHERE, NOT RUN): %s" % [tag, "; ".join(aim_lines)])
	var shell := 0
	var per: Array = []
	for key: String in tally:
		var r: Dictionary = tally[key]
		shell += int(r["SHELL"])
		per.append("%s: %d tries, %s %d, SHELL %d, STAYED %d, ELSEWHERE %d (click %d/%d, W %d/%d, W across %d/%d)" % [key, r["tries"],
			"IN" if key.begins_with("wilds") else "OUT", r["good"], r["SHELL"], r["STAYED"], r["ELSEWHERE"], r["click"][0], r["click"][1], r["W"][0], r["W"][1],
			r["W across"][0], r["W across"][1]])
	bot.log_line("%s verdict (joined, one client): server script errors %d; per link cell: %s; tries %s" % [tag, bot.server_lines("SCRIPT ERROR").size(),
		"; ".join(per), tries])
	bot.expect(ins.size() == 2, tag + ": the Mughouse has two link cells into umbrage_tavern in my client's level (%s)" % [ins])
	for key: String in aimed:
		shell += int((aimed[key] as Dictionary).get("SHELL", 0))
	for key: String in drifts:
		shell += 1 if drifts[key] == "SHELL" else 0
	bot.expect(shell == 0, tag + ": never in the Mughouse's empty shell (%d of %d tries, %d aimed)" % [shell, n, an])


# --- crypt666 (TASK 24, 12-08: the coordinator's ask for 666 amended (2)'s held bullet), joined, TWO clients ------------------------
# remote_shot.sh --tour verify --tour-only crypt666 --tour-bots 2 --server-args "--test-hp" (tour.sh here joins one client: bot 1 then
# says so and ends). The fallen knight's three party lines name another player by the name their plate shows (666 amended (2),
# World.shown_name): the doer (K6_DOER: bot 1, Tourbot, since TASK 41; bot 2 in TASK 24's runs) takes up his task, its band is
# struck down by the console's "strike <doer> <name>" (test-only, the game's own end and quest credit, as the circle's), it turns the
# quest in at him and lays his remains (the console's "relic <doer>", test-only, a stand-in for the fight's) on the bier by his row;
# the watcher (the other bot: bot 2, the SECOND joined client) stands in the First Hall beside him and, after each step (the doer's
# marks k6_take, k6_turn, k6_lay), reads the lines told to it since that name the doer, and nothing else, beside the plate its client
# draws over the doer's body; a still each, crypt666_bot<watcher>_<mark>. GOOD when each of the three lines came and begins with that
# plate's name.
const K6_HALL := Vector2i(39, 13)
## The bot that takes the task, proves its strength and lays the remains (TASK 41, 12-12: the line watched on the SECOND joined
## client's screen, so bot 1 does and bot 2 watches; TASK 24's runs had it the other way).
const K6_DOER := 1
const K6_LINES: Array = [["k6_take", "takes up the fallen knight's task"], ["k6_turn", "has proven their strength to the fallen knight"],
	["k6_lay", "remains on the bier"]]


## Bot 2's own name (--name), as the console names it.
func _k6_me(bot: Node) -> String:
	return "Tourbot2" if _vb_bot(bot) == 2 else "Tourbot"


## Into the First Hall by the console (my own name), then walked beside the knight.
func _k6_hall(bot: Node, tag: String, off: Vector2i) -> GridEntity:
	bot.log_line("%s console: %s" % [tag, await bot.admin("move %s %d %d barrow" % [_k6_me(bot), K6_HALL.x + off.x, K6_HALL.y + off.y])])
	await bot.until(func() -> bool: return bot.zone() == "barrow" and bot.me() != null, 30.0)
	await bot.settled()
	await bot.seconds(2.0)
	var knight: GridEntity = bot.find("AstralKnight")
	if knight != null:
		await bot.walk_to(knight.tile + off, 1, 30.0)
	bot.log_line("%s in %s at %s; the knight %s" % [tag, bot.zone(), bot.cell(), knight.tile if knight != null else "NOT SEEN"])
	return knight


## The knight clicked as a player clicks him (bot.click), then the first of [param rows] pressed; what was up logged.
func _k6_row(bot: Node, tag: String, knight: GridEntity, rows: Array) -> bool:
	await bot.walk_to(knight.tile, 2, 30.0)
	await bot.click(knight.tile)
	await bot.seconds(2.0)
	var up: Array = bot.buttons().map(func(b: Dictionary) -> String: return str(b["text"]))
	var pressed := false
	for r: String in rows:
		if not pressed:
			pressed = bot.press(r)
	await bot.seconds(2.0)
	bot.log_line("%s the knight's rows %s: pressed %s (%s)" % [tag, up, pressed, rows])
	bot.press("close")
	return pressed


func _crypt666(bot: Node) -> void:
	var n := _vb_bot(bot)
	var tag := "VERIFY crypt666 bot%d" % n
	if not bot.has_method("tour_bot") or not bool(bot.get("_two_bots")):
		bot.log_line("%s verdict: NOT RUN: one client (tour.sh joins one; remote_shot.sh --tour-bots 2 joins Tourbot2)" % tag)
		bot.expect(false, tag + ": a second client joined (remote_shot.sh --tour-bots 2)")
		return
	await bot.admin("hour 11")
	var other_name := "Tourbot" if n == 2 else "Tourbot2"
	if n == K6_DOER:
		if not await bot.wait_mark("k6_watching", 300.0):
			bot.expect(false, tag + ": bot %d watching in the First Hall" % (3 - n))
			return
		var knight := await _k6_hall(bot, tag, Vector2i(0, 1))
		if knight == null:
			bot.expect(false, tag + ": the knight in the First Hall")
			return
		await bot.wait_mark("k6_near", 60.0)
		# 1. The task taken.
		await _k6_row(bot, tag + " take", knight, ["Prove"])
		bot.mark("k6_take")
		# The band struck down by the console for me (test-only), as the circle's.
		for round in 3:
			var left: Array = []
			for item: Dictionary in ((bot.me().get("quest") if bot.me() != null else {}) as Dictionary).get("items", []):
				if not bool(item.get("done", false)):
					left.append(str(item.get("name", "")))
			if left.is_empty():
				break
			for who: String in left:
				bot.log_line("%s strike %s: %s" % [tag, who, await bot.admin("strike %s %s" % [_k6_me(bot), who])])
				await bot.seconds(1.0)
			await bot.seconds(2.0)
		await bot.wait_mark("k6_read_take", 60.0)
		# 2. The quest turned in.
		await _k6_row(bot, tag + " turn in", knight, ["put down", "robbers"])
		bot.mark("k6_turn")
		await bot.wait_mark("k6_read_turn", 60.0)
		# 3. His remains laid.
		bot.log_line("%s relic: %s" % [tag, await bot.admin("relic %s" % _k6_me(bot))])
		await bot.seconds(2.0)
		await _k6_row(bot, tag + " lay", knight, ["remains", "Lay", "lay"])
		bot.mark("k6_lay")
		await bot.wait_mark("k6_read_lay", 60.0)
		bot.log_line("%s verdict (joined, two clients): server script errors %d; the quest after %s" % [tag, bot.server_lines("SCRIPT ERROR").size(),
			JSON.stringify(bot.me().get("quest") if bot.me() != null else {}).left(200)])
		return
	# The watcher (TASK 41, 12-12: bot 2, the second joined client): beside the knight, reading what is told to me of the other.
	var knight1 := await _k6_hall(bot, tag, Vector2i(2, 0))
	await _lk_cam(bot, NAN, true)
	var view: Node = bot.main.get("_client3d")
	bot.mark("k6_watching")
	await bot.until(func() -> bool: return bot.seen().any(func(e: GridEntity) -> bool: return e is Player and e != bot.me() and e.spawned), 60.0)
	var other: GridEntity = null
	for e: GridEntity in bot.seen():
		if e is Player and e != bot.me() and e.spawned:
			other = e
	var pup: Variant = _fl_puppet(view, other) if view != null and other != null else null
	var label3d: Variant = (pup as Node).get_node_or_null("Name") if pup is Node else null
	var plate: String = (label3d as Label3D).text if label3d is Label3D else (bot.label(other) if other != null else "")
	bot.log_line("%s: %s at %s, %d from me; the plate my client draws over it \"%s\"" % [tag, other_name, other.tile if other != null else "NOT SEEN",
		World.distance(other.tile, bot.cell()) if other != null else -1, plate])
	bot.mark("k6_near")
	var got := 0
	for row: Array in K6_LINES:
		var since: int = bot.now_msec()
		var marked: bool = await bot.wait_mark(row[0], 240.0)
		await bot.until(func() -> bool: return bot.told_since(since).any(func(l: Dictionary) -> bool: return other_name in str(l["text"]) and str(row[1]) in str(l["text"])), 6.0)
		var lines: Array = bot.told_since(since).filter(func(l: Dictionary) -> bool: return other_name in str(l["text"])).map(func(l: Dictionary) -> String: return str(l["text"]))
		var hit: Array = lines.filter(func(t: String) -> bool: return str(row[1]) in t)
		var ok: bool = not hit.is_empty() and not plate.is_empty() and (hit[0] as String).begins_with(plate)
		got += 1 if ok else 0
		bot.log_line("%s %s (bot %d marked %s): the lines told to me naming %s %s; \"...%s\" %s" % [tag, row[0], 3 - n, marked, other_name, lines, row[1],
			"CAME, beginning with the plate's name" if ok else ("came but NOT beginning with the plate \"%s\"" % plate if not hit.is_empty() else "did NOT come")])
		await _lk_snap(bot, "crypt666_bot%d_%s" % [n, row[0]], "%s %s: %s" % [tag, row[0], hit[0] if not hit.is_empty() else "no line"])
		bot.mark("k6_read_%s" % str(row[0]).trim_prefix("k6_"))
	bot.log_line("%s verdict (joined, two clients): server script errors %d; %d of 3 of the knight's lines named %s by its plate; the knight %s" % [tag,
		bot.server_lines("SCRIPT ERROR").size(), got, other_name, knight1.tile if knight1 != null else "NOT SEEN"])
	bot.expect(got == 3, tag + ": each of the knight's three lines names the other player by their plate (%d of 3)" % got)


# --- mugside (TASK 24, 12-10: the coordinator's ask after mugdoor_aim) ---------------------------------------------------------
# From each stand north of the Mughouse door along its wall, with the low camera at zoom 1.0 and the yaw the game sets:
# (a) every drawn door pick within MS_NEAR of the door's link cells, its screen point (or why none), and a press at that point the
# way the bot clicks (Main's own handler, the event at the point), with the cell it picks; (b) the route Main made for it (its
# _free path) and every cell walked, where I end; (c) the same by keys: toward the door, and along the wall to the door's row
# then in. One still at each end. Lines only; no cause from code. TOUR_SERVER_ARGS="--test-hp"; about 8 tour minutes.
const MS_STANDS: Array = [Vector2i(180, 204), Vector2i(180, 205), Vector2i(180, 206), Vector2i(179, 206), Vector2i(180, 207)]
const MS_NEAR := 3.0
const MS_I1_RECT := Rect2i(170, 205, 10, 8)  # I1's rect in the level (mugdoor's LEVEL line).


func _ms_where(bot: Node) -> String:
	var c: Vector2i = bot.cell()
	var b: Dictionary = Companion.building_at(c) if bot.zone() == "wilds" else {}
	return "%s at %s%s%s" % [bot.zone(), c, " (in I1's level footprint)" if bot.zone() == "wilds" and MS_I1_RECT.has_point(c) else "",
		(" (Companion.building_at: %s)" % b.get("slot", "?")) if not b.is_empty() else ""]


func _ms_kind(body: Variant) -> String:
	if not body is GridEntity:
		return "-"
	var script: Script = (body as GridEntity).get_script()
	var kind: String = String(script.get_global_name()) if script != null else ""
	return kind if kind != "" else (body as GridEntity).get_class()


func _ms_stand(bot: Node, s: Vector2i) -> String:
	if bot.zone() != "wilds":
		await bot.admin("move Tourbot 183 207 wilds")
		await bot.settled()
		await bot.seconds(0.8)
	var said: String = str(await bot.admin("move Tourbot %d %d wilds" % [s.x, s.y])).strip_edges()
	await bot.settled()
	await bot.seconds(1.0)
	return "console \"%s\"; I stand %s" % [said, _ms_where(bot)]


## Every drawn door pick near the link cells: [door key, its centre's nearest cell, world centre, the screen point or NaN, why not].
func _ms_doors(view: Node, links: Array[Vector2i]) -> Array:
	var out: Array = []
	if view == null:
		return out
	var cam: Variant = view.get("_camera")
	var doorways: Dictionary = view.get("_doorways")
	var grounds := {}
	for x in range(166, 186):
		for y in range(200, 218):
			grounds[Vector2i(x, y)] = view.to_global(view.call("_tile_position", Vector2i(x, y)))
	for key: Vector3i in doorways:
		var node := doorways[key] as Node3D
		for area: Node in node.find_children("Pick*", "Area3D", true, false):
			if area.get_meta("door", null) != key or area.get_child_count() == 0:
				continue
			var at: Vector3 = (area.get_child(0) as Node3D).global_position
			var near_link := INF
			for c: Vector2i in links:
				var g: Vector3 = grounds[c]
				near_link = minf(near_link, Vector2(at.x - g.x, at.z - g.z).length())
			if near_link > MS_NEAR:
				continue
			var nearest := Vector2i(-1, -1)
			var best := INF
			for c: Vector2i in grounds:
				var g: Vector3 = grounds[c]
				var d := Vector2(at.x - g.x, at.z - g.z).length()
				if d < best:
					best = d
					nearest = c
			var point := Vector2(NAN, NAN)
			var why := ""
			if not cam is Camera3D:
				why = "no camera (headless)"
			elif not node.is_visible_in_tree():
				why = "its doorway is not drawn (hidden)"
			elif (cam as Camera3D).is_position_behind(at):
				why = "behind the lens"
			else:
				var p: Vector2 = (cam as Camera3D).unproject_position(at)
				if view.get_viewport().get_visible_rect().has_point(p):
					point = p
				else:
					why = "off the screen at (%.0f, %.0f)" % [p.x, p.y]
			out.append([key, nearest, at, point, why, near_link])
	return out


## Cells walked until the zone changes or [param most] s pass, from now; [cells, seconds].
func _ms_walk(bot: Node, most: float, stop: Callable = Callable()) -> Array:
	var zone0: String = bot.zone()
	var cells: Array = [str(bot.cell())]
	var t0: int = bot.now_msec()
	while bot.now_msec() - t0 < int(most * 1000.0) and bot.zone() == zone0:
		await bot.frames(1)
		if bot.zone() == zone0 and bot.me() != null and cells[-1] != str(bot.cell()):
			cells.append(str(bot.cell()))
		if stop.is_valid() and bool(stop.call()):
			break
	return [cells, (bot.now_msec() - t0) / 1000.0]


func _mugside(bot: Node) -> void:
	var tag := "VERIFY mugside"
	bot.log_line("%s console: %s" % [tag, await bot.admin("hour 12")])
	await _pl_go(bot, Vector2i(183, 207))
	await bot.settled()
	await _lk_cam(bot, NAN, true)
	var view: Node = bot.main.get("_client3d")
	if view != null:
		view.set("_zoom_to", 1.0)
		view.set("zoom", 1.0)
	var links := _md_links(bot, "umbrage_tavern")
	bot.log_line("%s the Mughouse's link cells into umbrage_tavern: %s; the low camera %s, zoom 1.0, yaw %s (the game's)" % [tag, links,
		Net.get("camera_low"), view.get("yaw") if view != null else "-"])
	var controls0: String = Net.controls
	Net.test_click_log = true  # Main's own "[click]" line per press: what it picked (935 amended (8)).
	var rows: Array = []
	for s: Vector2i in MS_STANDS:
		var here := "%s from %s" % [tag, s]
		# (a) and (b): the door as drawn, pressed.
		var stood := await _ms_stand(bot, s)
		var doors := _ms_doors(view, links)
		var lines: Array = []
		for d: Array in doors:
			lines.append("door %s (nearest cell %s, %.2f from a link cell's ground): %s" % [d[0], d[1], d[5],
				"on the screen at (%.0f, %.0f)" % [(d[3] as Vector2).x, (d[3] as Vector2).y] if not is_nan((d[3] as Vector2).x) else "NOT on the screen: " + str(d[4])])
		bot.log_line("%s: %s; the drawn door picks within %.0f of the link cells: %s" % [here, stood, MS_NEAR, lines if not lines.is_empty() else "NONE"])
		var on_screen: Array = doors.filter(func(d: Array) -> bool: return not is_nan((d[3] as Vector2).x))
		var presses: Array = []
		for d: Array in on_screen:
			presses.append(["door %s" % d[0], d[3]])
		if presses.is_empty():
			# No door on the screen: the link cells' own ground points, if a player could press them (else NOT RUN).
			for c: Vector2i in links:
				var p: Vector2 = bot.screen_point(c) if DisplayServer.get_name() != "headless" else Vector2(NAN, NAN)
				presses.append(["link cell %s's ground" % c, p, c])
		for pr: Array in presses:
			if bot.zone() != "wilds" or bot.cell() != s:
				stood = await _ms_stand(bot, s)
			var what: String = pr[0]
			var point: Vector2 = pr[1]
			var grid := Vector2(NAN, NAN)
			if not is_nan(point.x):
				view.set("press_at", point)
				grid = view.call("mouse_grid")
				view.set("press_at", Vector2(INF, INF))
			elif DisplayServer.get_name() == "headless" and pr.size() > 2:
				grid = Vector2(pr[2] as Vector2i)
			else:
				bot.log_line("%s: click on %s NOT RUN: it has no point on the screen" % [here, what])
				rows.append("%s %s: NOT RUN" % [s, what])
				continue
			# What the press picks, read as Main reads it (a body under the press's point, else the body on the picked cell, else the
			# cell), and where every companion stands at the press (by kind; never a name).
			var under: Variant = null
			if not is_nan(point.x):
				view.set("press_at", point)
				under = bot.main.call("_entity_under_mouse")
				view.set("press_at", Vector2(INF, INF))
			var pick_cell := Vector2i(roundi(grid.x), roundi(grid.y))
			var on_cell: Variant = World.get_entity_at(pick_cell)
			var picked_what := ("a %s at %s, under the press's point" % [_ms_kind(under), (under as GridEntity).tile]) if under is GridEntity else 				("a %s on the picked cell %s" % [_ms_kind(on_cell), pick_cell]) if on_cell is GridEntity else "the cell %s (no body)" % pick_cell
			var comps: Array = []
			for b: GridEntity in bot.seen(""):
				if b is Companion:
					comps.append("a Companion at %s (%d from %s)" % [b.tile, World.distance(b.tile, links[0]), links[0]])
			bot.log_line("%s: the press on %s picks %s; companions at the press: %s" % [here, what, picked_what, comps if not comps.is_empty() else "none seen"])
			var zone0: String = bot.zone()
			if not is_nan(point.x):
				await _md_press_point(bot, point, grid)
			else:
				await bot.click(pr[2] as Vector2i)
			await bot.frames(2)
			var free: Dictionary = bot.main.get("_free")
			var path: Variant = free.get("path")
			var route: String = str((path as Array).slice(0, 24)) + (" (%d cells)" % (path as Array).size()) if path is Array else str(path)
			var walked := await _ms_walk(bot, MD_MOST)
			await bot.settled()
			await bot.seconds(0.8)
			var after := _md_after(bot, zone0, "umbrage_tavern")
			bot.log_line("%s: click on %s, pressed at %s; Main's _pick_grid after it %s (the press's pick, mouse_grid %s); its route %s; walked %s in %.1f s; %s, %s" % [here, what,
				"(%.0f, %.0f)" % [point.x, point.y] if not is_nan(point.x) else "the cell (headless)", bot.main.get("_pick_grid"), grid, route,
				walked[0], walked[1], after[0], _ms_where(bot)])
			rows.append("%s click %s: %s" % [s, what, after[0]])
			await _lk_snap(bot, "mugside_%d_%d_click_%s" % [s.x, s.y, what.replace(" ", "_").replace("(", "").replace(")", "").replace(",", "")],
				"%s: click on %s: %s, %s" % [here, what, after[0], _ms_where(bot)])
		# (c) keys: toward the door's nearer link cell; then along the wall to its row, then in.
		for how: String in ["toward the door", "along the wall, then in"]:
			stood = await _ms_stand(bot, s)
			var link: Vector2i = links[0] if links.size() < 2 or Vector2(s).distance_to(Vector2(links[0])) <= Vector2(s).distance_to(Vector2(links[1])) else links[1]
			var zone0: String = bot.zone()
			Net.controls = "wasd"
			var legs: Array = []
			var cells: Array = []
			var took := 0.0
			if how == "toward the door":
				var keys := _ch_keys_away(view, Vector2(link - s))
				bot.main.set("test_keys_held", keys)
				legs.append("\"%s\" toward %s" % [keys, Vector2(link - s).normalized()])
				var w := await _ms_walk(bot, 4.0)
				cells = w[0]
				took = w[1]
			else:
				var down := Vector2(0, signf(link.y - s.y)) if link.y != s.y else Vector2(0, 1)
				var keys1 := _ch_keys_away(view, down)
				bot.main.set("test_keys_held", keys1)
				var w1 := await _ms_walk(bot, 3.0, func() -> bool: return bot.cell().y == link.y)
				var keys2 := _ch_keys_away(view, Vector2(-1, 0))
				bot.main.set("test_keys_held", keys2)
				var w2: Array = [[], 0.0]
				if bot.zone() == zone0:
					w2 = await _ms_walk(bot, 3.0)
				legs.append("\"%s\" toward %s for %.1f s to row %d, then \"%s\" toward (-1, 0) for %.1f s" % [keys1, down, w1[1], link.y, keys2, w2[1]])
				cells = (w1[0] as Array) + (w2[0] as Array)
				took = float(w1[1]) + float(w2[1])
			bot.main.set("test_keys_held", "")
			Net.controls = controls0
			await bot.settled()
			await bot.seconds(0.8)
			var after := _md_after(bot, zone0, "umbrage_tavern")
			bot.log_line("%s: keys %s (%s): walked %s in %.1f s; %s, %s" % [here, how, legs, cells, took, after[0], _ms_where(bot)])
			rows.append("%s keys %s: %s" % [s, how, after[0]])
			await _lk_snap(bot, "mugside_%d_%d_keys_%s" % [s.x, s.y, "toward" if how == "toward the door" else "along"], "%s: keys %s: %s, %s" % [here, how, after[0], _ms_where(bot)])
	Net.test_click_log = false
	bot.log_line("%s verdict (joined, one client): server script errors %d; %s" % [tag, bot.server_lines("SCRIPT ERROR").size(), rows])
	bot.expect(bot.server_lines("SCRIPT ERROR").is_empty(), tag + ": no server script error")



# --- TASK 41, 12-12 (the coordinator's (1)): her trail, for Jeff's "companion trails you still in a zig zag" ---------------------------

## Her trail (TASK 41 (1), Jeff's open report "companion trails you still in a zig zag which is quite obvious to me visually"): three
## walks chosen from the level near Umbrage (_tr_walks: a straight road and a diagonal over open ground off the roads, every cell
## within TR_CLEAR of the run walkable and each TR_FAR from the level's buildings (12-12's first run walked the road by the houses:
## the lens in a wall), and
## across the square through SQUARE), each walked twice, at the low camera's
## nearest zoom (0.4) and at 1.0, clicked ahead as a player clicks (_lw_click; the click scheme is a new player's). The camera is my
## own low one, turned so the walk runs down the screen and across it at 45 degrees (toward the lens: she trails behind me, farther
## from the lens than I am, her sideways steps along the screen's other diagonal); of the two such yaws the first whose lens is clear
## at the start (_lens_faults on me and on her) is taken. A still each TR_SNAP_MS from the click to TR_AFTER_S after I stop
## (trail_<walk>_z<04|10>_NN): each drawn frame's image kept in memory and written after the walk, so taking them never stalls my
## walk (the first Lenovo run, 12-12: a still written in the walk cost 0.4 to 0.7 s and my client's own walk stood through it, 0.6
## cells/s). Her cells and mine read each frame, with the tick, from the client's copy of the server's (her tile as the server sends
## it, mine my client's own: the released build prints no cell path); per walk her path and mine, her steps, her sideways offset from
## my line at each of her cells (+ to the right of the way), my pace by ticks and the longest frame; then over the whole walk and
## after my first TR_LEAD cells, each one's turns (a change in the step's way), her largest sideways offset and how often it changes
## side.
const TR_RUN := 16
const TR_LEAD := 4
const TR_SNAP_MS := 250
const TR_AFTER_S := 2.0
const TR_ZOOMS := [0.4, 1.0]
const TR_NEAR := 80
const TR_CLEAR := 2
const TR_FAR := 8


func _trail41(bot: Node) -> void:
	var tag := "VERIFY trail41"
	await bot.admin("hour 12")
	await bot.settled()
	await bot.until(func() -> bool: return bot.companion() != null, 30.0)
	if bot.companion() == null:
		bot.log_line("%s verdict: NO COMPANION drawn in 30 s" % tag)
		bot.expect(false, tag + ": a companion")
		return
	var view: Node = bot.main.get("_client3d")
	var rows: Array = []
	var walks := _tr_walks(bot, tag)
	for w: Dictionary in walks:
		for z: float in TR_ZOOMS:
			rows.append(await _tr_walk(bot, view, tag, w, z))
	bot.log_line("%s verdict (joined, one client): %d of 3 walks found; server script errors %d; %s" % [tag, walks.size(),
		bot.server_lines("SCRIPT ERROR").size(), " | ".join(rows)])
	bot.expect(walks.size() == 3, tag + ": all three walks found")
	bot.expect(bot.server_lines("SCRIPT ERROR").is_empty(), tag + ": no server script error")


## The three walks from the level, each {name, from, to}, each logged; one not found is logged NOT FOUND and left out.
func _tr_walks(bot: Node, tag: String) -> Array:
	var out: Array = []
	var road := {}
	for r: Dictionary in (Level.load_level("wilds").get("terrain", {}) as Dictionary).get("roads", []):
		for c: Vector2i in Curves.cells(r["curve"], false):
			road[c] = true
	var near_b := {}
	var open := func(c: Vector2i) -> bool: return World.is_walkable(c) and Companion.building_at(c).is_empty()
	# The level's buildings where its file lays them (its "buildings" rows' "at"): the joined client's building_at and walkable read the
	# houses by the square as open ground (12-12: the road's run began a cell from hut H2), so the runs keep TR_FAR from each.
	var ats: Array = []
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://levels/wilds/level.json"))  # Level.load_level's has none.
	for b: Dictionary in ((raw as Dictionary).get("buildings", []) if raw is Dictionary else []):
		var at: Variant = b.get("at")
		if at is Vector2i or at is Vector2:
			ats.append(Vector2i(roundi(at.x), roundi(at.y)))
		elif at is Array and (at as Array).size() == 2:
			ats.append(Vector2i(roundi(float(at[0])), roundi(float(at[1]))))
	var clear := func(c: Vector2i) -> bool:
		if not near_b.has(c):
			var none := true
			for dx in range(-TR_CLEAR, TR_CLEAR + 1):
				for dy in range(-TR_CLEAR, TR_CLEAR + 1):
					if none and not World.is_walkable(c + Vector2i(dx, dy)):
						none = false
			for at: Vector2i in ats:
				if none and World.distance(c, at) < TR_FAR:
					none = false
			near_b[c] = none
		return near_b[c]
	var cardinal: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var diagonal: Array = [Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]
	var found: Array = [["road", _tr_line(bot, cardinal, func(c: Vector2i) -> bool: return road.has(c) and open.call(c) and clear.call(c))],
		["diagonal", _tr_line(bot, diagonal, func(c: Vector2i) -> bool: return open.call(c) and not road.has(c) and clear.call(c))],
		["square", _tr_across(bot, open)]]
	bot.log_line("%s: the level's roads %d cells, its buildings %d (each run kept %d from them)" % [tag, road.size(), ats.size(), TR_FAR])
	for f: Array in found:
		var d: Dictionary = f[1]
		if d.is_empty():
			bot.log_line("%s %s: NOT FOUND within %d of %s" % [tag, f[0], TR_NEAR, SQUARE])
			continue
		d["name"] = f[0]
		bot.log_line("%s %s: from %s to %s (%d cells, the route %d steps; %d from %s)" % [tag, f[0], d["from"], d["to"],
			World.distance(d["from"], d["to"]), World.walk_path(d["from"], d["to"], bot.me()).size(), World.distance(d["from"], SQUARE), SQUARE])
		out.append(d)
	return out


## The nearest start to SQUARE with TR_RUN cells one of [param ways] each passing [param ok], my own route along it the line itself:
## {from, to}, or {}.
func _tr_line(bot: Node, ways: Array, ok: Callable) -> Dictionary:
	for r in range(0, TR_NEAR + 1):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var at: Vector2i = SQUARE + Vector2i(dx, dy)
				if not ok.call(at):
					continue
				for way: Vector2i in ways:
					var all := true
					for k in range(1, TR_RUN + 1):
						if not ok.call(at + way * k):
							all = false
							break
					if not all:
						continue
					var route: Array[Vector2i] = World.walk_path(at, at + way * TR_RUN, bot.me())
					var straight := route.size() == TR_RUN
					for c: Vector2i in route:
						var d: Vector2i = c - at
						straight = straight and d == way * maxi(absi(d.x), absi(d.y))
					if straight:
						return {"from": at, "to": at + way * TR_RUN}
	return {}


## Across the square through SQUARE: the two ends at most TR_RUN / 2 out on the axis (of the four) whose route bends least: {from, to}.
func _tr_across(bot: Node, open: Callable) -> Dictionary:
	var best := {}
	var best_bend := 1 << 20
	for axis: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
		var a := Vector2i(-1, -1)
		var b := Vector2i(-1, -1)
		for r in range(TR_RUN / 2, 3, -1):
			if a.x < 0 and open.call(SQUARE - axis * r):
				a = SQUARE - axis * r
			if b.x < 0 and open.call(SQUARE + axis * r):
				b = SQUARE + axis * r
		if a.x < 0 or b.x < 0:
			continue
		var n: int = World.walk_path(a, b, bot.me()).size()
		if n > 0 and n - World.distance(a, b) < best_bend:
			best_bend = n - World.distance(a, b)
			best = {"from": a, "to": b}
	return best


## The yaw (of 0, 45 .. 315) at which [param walk] goes most nearly the screen's way [param keys] (Main.wasd_vector: x right, y up).
func _tr_yaw(walk: Vector2, keys: Vector2) -> float:
	var best := 0.0
	var best_dot := -2.0
	for k in 8:
		var y := 45.0 * k
		var d := Main.wasd_vector(keys, y).normalized().dot(walk.normalized())
		if d > best_dot:
			best_dot = d
			best = y
	return best


## One walk of _trail41's at [param zoom]: its stills, cells and figures logged; its row for the verdict.
func _tr_walk(bot: Node, view: Node, tag: String, w: Dictionary, zoom: float) -> String:
	var wname: String = w["name"]
	var from: Vector2i = w["from"]
	var to: Vector2i = w["to"]
	var zn := "z%02d" % roundi(zoom * 10)
	var label := "%s %s %s" % [tag, wname, zn]
	await _pl_go(bot, from)
	await bot.settled()
	var pet: GridEntity = bot.companion()
	var near := false
	var yaw := 0.0
	var start_faults: Array = []
	for keys: Vector2 in [Vector2(1, -1), Vector2(-1, -1)]:
		yaw = _tr_yaw(Vector2(to - from), keys)
		await _lk_cam(bot, yaw, true)
		if view != null:
			view.set("_zoom_to", zoom)
			view.set("zoom", zoom)
		pet = bot.companion()
		near = await bot.until(func() -> bool: return is_instance_valid(pet) and World.distance(pet.tile, bot.cell()) <= 2, 10.0)
		await bot.seconds(1.0)
		start_faults = _lens_faults(bot, view, bot.me(), yaw) + (_lens_faults(bot, view, pet, yaw) if is_instance_valid(pet) else [])
		bot.log_line("%s: the view %s (the walk down the screen and %s), yaw %s: the lens %s" % [label, keys, "right" if keys.x > 0 else "left", yaw,
			"clear" if start_faults.is_empty() else "NOT clear: " + "; ".join(start_faults)])
		if start_faults.is_empty():
			break
	if not is_instance_valid(pet):
		bot.log_line("%s: NOT WALKED: no companion drawn" % label)
		return "%s %s: NOT WALKED (no companion)" % [wname, zn]
	var line := Vector2(to - from).normalized()
	var side := func(c: Vector2i) -> float: return line.cross(Vector2(c - from))
	bot.log_line("%s: from %s to %s, me at %s, her at %s (%s), camera low %s, yaw %s, zoom %s" % [label, from, to, bot.cell(), pet.tile,
		"within 2" if near else "NOT within 2 after 10 s", Net.get("camera_low"), view.get("yaw") if view != null else "-", view.get("zoom") if view != null else "-"])
	var mine: Array = [[World.tick, bot.cell()]]
	var hers: Array = [[World.tick, pet.tile]]
	var jumps := 0
	var grabs: Array = []  # [name, image, note], written after the walk
	var drawn := DisplayServer.get_name() != "headless" and view != null
	var clicked := await _lw_click(bot, to, Vector2i(-1, -1), label)
	var next_click: int = bot.now_msec() + 300
	var t0: int = bot.now_msec()
	var last_frame: int = t0
	var longest := 0
	var n := 0
	var stood_at := -1
	while bot.now_msec() - t0 < 20000 and is_instance_valid(pet):
		if drawn:
			await RenderingServer.frame_post_draw
		else:
			await bot.frames(1)
		var now: int = bot.now_msec()
		longest = maxi(longest, now - last_frame)
		last_frame = now
		if bot.cell() != mine[-1][1]:
			mine.append([World.tick, bot.cell()])
		if pet.tile != hers[-1][1]:
			if World.distance(pet.tile, hers[-1][1]) > 1:
				jumps += 1
			hers.append([World.tick, pet.tile])
		if now - t0 >= TR_SNAP_MS * n:
			n += 1
			var faults := _lens_faults(bot, view, pet, yaw)
			var note := "%s: %.2f s from the click, tick %d, %s; me at %s, her at %s, her sideways %+.2f from my line, %d cells from me%s" % [label,
				(now - t0) / 1000.0, World.tick, _lw_clips(bot, view), bot.cell(), pet.tile, side.call(pet.tile), World.distance(pet.tile, bot.cell()),
				"" if faults.is_empty() else "; VOID: " + "; ".join(faults)]
			var still := "trail_%s_%s_%02d" % [wname, zn, n]
			if drawn:
				grabs.append([still, bot.get_viewport().get_texture().get_image(), note])
			else:
				bot.log_line("still %s: skipped (headless); %s" % [still, note])
		if stood_at < 0 and bot.cell() == to:
			stood_at = now
		if stood_at >= 0 and now - stood_at >= int(TR_AFTER_S * 1000.0):
			break
		if stood_at < 0 and clicked != to and now >= next_click and (clicked.x < 0 or World.distance(bot.cell(), clicked) <= 2):
			clicked = await _lw_click(bot, to, clicked, label)
			next_click = bot.now_msec() + 300
	var stills := 0
	for g: Array in grabs:
		var path: String = str(bot.out_dir).path_join("%s.png" % g[0])
		var image: Image = g[1]
		var error := image.save_png(path) if image != null and not image.is_empty() else ERR_UNAVAILABLE
		stills += 1 if error == OK else 0
		bot.log_line("still %s: %s (grabbed in the walk, written after it); %s" % [g[0], path if error == OK else "FAILED %d" % error, g[2]])
	grabs.clear()
	if not is_instance_valid(pet):
		bot.log_line("%s: her body freed mid-walk" % label)
	var offs: Array = hers.map(func(h: Array) -> float: return snappedf(side.call(h[1]), 0.01))
	var moved_ticks: int = int(mine[-1][0]) - int(mine[min(1, mine.size() - 1)][0])
	var pace := (mine.size() - 2) / (moved_ticks / float(World.TICK_RATE)) if mine.size() > 2 and moved_ticks > 0 else 0.0
	bot.log_line("%s: my path %d cells, %d turns, %s at the end (%s), my pace %.2f cells/s by ticks, the longest frame %d ms: [tick, cell] %s" % [label,
		mine.size() - 1, _tr_turns(mine), bot.cell(), "stood %.2f s after the click" % ((stood_at - t0) / 1000.0) if stood_at >= 0 else "NEVER REACHED %s in 20 s" % to,
		pace, longest, mine])
	bot.log_line("%s: her path %d cells, %d jumps over a cell; her steps %s; [tick, cell] %s" % [label, hers.size() - 1, jumps, _tr_steps(hers), hers])
	bot.log_line("%s: her sideways from my line %s -> %s (+ right of the way) at each of her cells %s; %d stills" % [label, from, to, offs, stills])
	# The whole walk, and the walk after my first TR_LEAD cells (she starts beside me, at times a step ahead on the line: her first
	# steps are her falling in behind, not her trail).
	var lead_tick: int = int(mine[TR_LEAD][0]) if mine.size() > TR_LEAD else 1 << 30
	var rows: Array = []
	for part: Array in [["whole walk", 0], ["after my first %d cells (from tick %d)" % [TR_LEAD, lead_tick], lead_tick]]:
		var hs: Array = hers.filter(func(h: Array) -> bool: return int(h[0]) >= int(part[1]))
		var ms: Array = mine.filter(func(m: Array) -> bool: return int(m[0]) >= int(part[1]))
		var f := _tr_figures(hs, side)
		var row := "her %d cells %d turns (mine %d cells %d turns), her largest sideways %+.2f at %s, side changes %d" % [maxi(hs.size() - 1, 0),
			_tr_turns(hs), maxi(ms.size() - 1, 0), _tr_turns(ms), f["largest"], f["at"], f["flips"]]
		bot.log_line("%s: %s: %s" % [label, part[0], row])
		rows.append(row)
	return "%s %s: %s, pace %.2f; whole: %s; steady: %s; stills %d" % [wname, zn, "stood at its end" if stood_at >= 0 else "NOT AT ITS END", pace, rows[0],
		rows[1], stills]


## Her largest sideways offset ([param side] of a cell) over a [tick, cell] path, where, and how often it changes side (offsets under
## 0.5 count for no side): {largest, at, flips}.
func _tr_figures(path: Array, side: Callable) -> Dictionary:
	var largest := 0.0
	var at := Vector2i(-1, -1)
	var flips := 0
	var last_sign := 0
	for h: Array in path:
		var o: float = side.call(h[1])
		if absf(o) > absf(largest) or at.x < 0:
			largest = o
			at = h[1]
		var sg := 0 if absf(o) < 0.5 else signi(roundi(o))
		if sg != 0 and last_sign != 0 and sg != last_sign:
			flips += 1
		if sg != 0:
			last_sign = sg
	return {"largest": largest, "at": at, "flips": flips}


## The turns of a [tick, cell] path: each step whose way (the step's sign in x and y) differs from the step before it.
func _tr_turns(path: Array) -> int:
	var turns := 0
	var last := Vector2i.ZERO
	for k in range(1, path.size()):
		var d: Vector2i = (path[k][1] as Vector2i) - (path[k - 1][1] as Vector2i)
		var way := Vector2i(signi(d.x), signi(d.y))
		if last != Vector2i.ZERO and way != last:
			turns += 1
		last = way
	return turns


## A [tick, cell] path's steps by the compass (N is -y, E is +x), "-" for none.
func _tr_steps(path: Array) -> String:
	var names := {Vector2i(0, -1): "N", Vector2i(1, -1): "NE", Vector2i(1, 0): "E", Vector2i(1, 1): "SE", Vector2i(0, 1): "S", Vector2i(-1, 1): "SW",
		Vector2i(-1, 0): "W", Vector2i(-1, -1): "NW"}
	var out: Array = []
	for k in range(1, path.size()):
		var d: Vector2i = (path[k][1] as Vector2i) - (path[k - 1][1] as Vector2i)
		out.append(names.get(Vector2i(signi(d.x), signi(d.y)), "?"))
	return " ".join(out) if not out.is_empty() else "-"


# --- TASK 41, 12-12 (the coordinator's (4)): a kobold digger at its burrow beside me and a goblin, "does it read too small" ------------

## The digger nearest den 1's stand (DIG950_STAND) at its burrow, with monsters stilled (TOUR_SERVER_ARGS "--test-hp --still-monsters
## --no-companions --test-foe=imp,sword,1,held": none notices or idles, so it stays at work and nobody is hunted; the imp is the goblin,
## Client3D's MODELS "imp"). The row from the level (its burrow at a copse's edge): two open cells beside it, as nearly opposite as
## there are, the goblin's g (with g - (3, 0) open: the console's "foes Tourbot", test-only, lays the foe three east of me) and mine m.
## First stills of it at work from where the console sets me down (asked three cells out past m), then I walk (clicked) to g - (3, 0),
## the imp is laid, I walk to m; me | digger |
## goblin, shot side-on from both sides at zoom 1.0 and 0.4 (dig41_<at_work|row>_z<10|04>_y<yaw>). Each still logs the three cells, its pose and clips, the
## digger at work or not, and each body's drawn box height (its meshes' boxes in the pose drawn, rest boxes for skinned ones: a guide).
func _dig41(bot: Node) -> void:
	var tag := "VERIFY dig41"
	await bot.admin("hour 12")
	await _pl_go(bot, DIG950_STAND)
	await bot.settled()
	var view: Node = bot.main.get("_client3d")
	await bot.until(func() -> bool: return _dg_find(bot, DIG950_STAND) != null, 20.0)
	var dig := _dg_find(bot, DIG950_STAND)
	if dig == null:
		var kinds: Array = bot.seen().filter(func(e: GridEntity) -> bool: return e is Monster and World.distance(e.tile, bot.cell()) <= 40).map(
			func(e: GridEntity) -> String: return "%s %s" % [(e as Monster).spawn_spec.get("kind", "?"), e.tile])
		bot.log_line("%s verdict: NO DIGGER seen from %s (monsters within 40: %s)" % [tag, bot.cell(), kinds])
		bot.expect(false, tag + ": a digger seen by den 1")
		return
	var consts: Dictionary = (view.get_script() as Script).get_script_constant_map() if view != null else {}
	var models: Dictionary = consts.get("MODELS", {})
	bot.log_line("%s: the digger at %s, its burrow %s, %d from me at %s; at work %s, pose %s, alert %s; drawn as %s (MODELS height %s), the goblin imp (MODELS height %s)" % [
		tag, dig.tile, (dig as Monster).burrow_cell(), World.distance(dig.tile, bot.cell()), bot.cell(), Monster.at_work(dig as Monster, 99.0), dig.get("pose"),
		dig.get("alert"), Monster.drawn_kind(Monster.DIGGER_KIND), (models.get(Monster.drawn_kind(Monster.DIGGER_KIND), {}) as Dictionary).get("height", "?"),
		(models.get("imp", {}) as Dictionary).get("height", "?")])
	var shots := 0
	# Its body is made again after each console move of mine (a move rebuilds the room): found again by its cell each time.
	var dig_at: Vector2i = dig.tile
	# The row from the level (its burrow is at a copse's edge): the goblin's cell g and mine m, each open and beside it, as nearly
	# opposite as there are; g's cell three west of it open too (the console lays the foe three east of me).
	var open := func(c: Vector2i) -> bool: return World.is_walkable(c) and Companion.building_at(c).is_empty() and c != dig_at
	var g := Vector2i(-1, -1)
	var m := Vector2i(-1, -1)
	var best := -1
	for dg: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, -1), Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(-1, 0)]:
		if not open.call(dig_at + dg) or not open.call(dig_at + dg - Vector2i(3, 0)):
			continue
		for dm: Vector2i in [-dg, Vector2i(-dg.x, 0), Vector2i(0, -dg.y), Vector2i(-dg.y, dg.x), Vector2i(dg.y, -dg.x)]:
			if dm == Vector2i.ZERO or dm == dg or not open.call(dig_at + dm):
				continue
			var score := (dg - dm).length_squared()
			if score > best:
				best = score
				g = dig_at + dg
				m = dig_at + dm
	bot.log_line("%s: the row planned: me %s, the digger %s, the goblin %s (laid from %s)%s" % [tag, m, dig_at, g, g - Vector2i(3, 0),
		"" if best >= 0 else ": NO two open cells beside it"])
	var side_yaw := _dg_side_yaw(Vector2(g - m) if best >= 0 else Vector2(1, 0))
	await _pl_go(bot, (m if best >= 0 else dig_at) + (m - dig_at) * 3)
	await bot.settled()
	bot.log_line("%s: set down at %s (asked %s), %d from it" % [tag, bot.cell(), (m if best >= 0 else dig_at) + (m - dig_at) * 3, World.distance(bot.cell(), dig_at)])
	dig = _dg_find(bot, dig_at)
	for z: float in [1.0, 0.4]:
		shots += 1 if await _dg_snap(bot, view, tag, "at_work", z, side_yaw, dig, null) else 0
	# The console sets me down clear of a monster (12-12 headless: asked beside it, set 6 to 9 cells off): the last cells walked, clicked.
	if best >= 0:
		bot.log_line("%s: walked to %s: %s, at %s" % [tag, g - Vector2i(3, 0), await bot.walk_to(g - Vector2i(3, 0), 0, 30.0), bot.cell()])
	bot.log_line("%s console: %s" % [tag, str(await bot.admin("foes Tourbot")).strip_edges()])
	var m_at: Vector2i = m if best >= 0 else dig_at + Vector2i(-1, 0)
	bot.log_line("%s: walked to %s: %s, at %s" % [tag, m_at, await bot.walk_to(m_at, 0, 30.0), bot.cell()])
	await bot.settled()
	await bot.until(func() -> bool: return _dg_find(bot, dig_at) != null and _dg_imp(bot, dig_at) != null, 10.0)
	await bot.seconds(1.0)
	dig = _dg_find(bot, dig_at)
	var imp := _dg_imp(bot, dig_at)
	bot.log_line("%s: the row: me %s, the digger %s, the goblin %s" % [tag, bot.cell(), dig.tile if dig != null and is_instance_valid(dig) else "NOT SEEN",
		imp.tile if imp != null else "NOT SEEN"])
	for z: float in [1.0, 0.4]:
		for y: float in [side_yaw, fmod(side_yaw + 180.0, 360.0)]:
			shots += 1 if await _dg_snap(bot, view, tag, "row", z, y, dig, imp) else 0
	bot.log_line("%s verdict (joined, one client): server script errors %d; the goblin %s; %d stills" % [tag, bot.server_lines("SCRIPT ERROR").size(),
		"laid beside it" if imp != null and is_instance_valid(imp) and World.distance(imp.tile, dig_at) <= 1 else "NOT beside it", shots])
	bot.expect(imp != null, tag + ": the goblin laid")
	bot.expect(bot.server_lines("SCRIPT ERROR").is_empty(), tag + ": no server script error")


## The digger the client draws nearest [param near], or null.
func _dg_find(bot: Node, near: Vector2i) -> GridEntity:
	var best: GridEntity = null
	for e: GridEntity in bot.seen():
		if e is Monster and str((e as Monster).spawn_spec.get("kind", "")) == Monster.DIGGER_KIND and e.spawned and (best == null
				or World.distance(e.tile, near) < World.distance(best.tile, near)):
			best = e
	return best


## The test-laid imp nearest [param at], within 6 of it, or null.
func _dg_imp(bot: Node, at: Vector2i) -> GridEntity:
	var best: GridEntity = null
	for e: GridEntity in bot.seen():
		if e is Monster and str((e as Monster).spawn_spec.get("kind", "")) == "imp" and World.distance(e.tile, at) <= 6 and (
				best == null or World.distance(e.tile, at) < World.distance(best.tile, at)):
			best = e
	return best


## The yaw (of 0, 45 .. 315) at which [param row] runs most nearly across the screen to the right: the row seen side-on.
func _dg_side_yaw(row: Vector2) -> float:
	var best := 0.0
	var best_dot := -2.0
	for k in 8:
		var d := Main.wasd_vector(Vector2(1, 0), 45.0 * k).normalized().dot(row.normalized())
		if d > best_dot:
			best_dot = d
			best = 45.0 * k
	return best


## A drawn body's height: the top of its visible meshes' boxes over their bottom (skinned meshes by their rest boxes), NAN if none.
func _dg_height(view: Node, who: GridEntity) -> float:
	var pup := _fl_puppet(view, who) if view != null else null
	if pup == null:
		return NAN
	var top := -INF
	var bottom := INF
	for n: Node in pup.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		top = maxf(top, box.end.y)
		bottom = minf(bottom, box.position.y)
	return top - bottom if top > bottom else NAN


func _dg_snap(bot: Node, view: Node, tag: String, what: String, zoom: float, yaw: float, dig: GridEntity, imp: GridEntity) -> bool:
	await _lk_cam(bot, yaw, true)
	if view != null:
		view.set("_zoom_to", zoom)
		view.set("zoom", zoom)
	await bot.seconds(0.8)
	var faults := _lens_faults(bot, view, dig if dig != null and is_instance_valid(dig) else bot.me(), yaw)
	var name := "dig41_%s_z%02d_y%03d" % [what, roundi(zoom * 10), int(yaw)]
	var path := await _lk_snap(bot, name, "%s %s: me %s (drawn %.2f m), the digger %s (drawn %.2f m, at work %s, pose %s), the goblin %s (drawn %.2f m); zoom %s, yaw %s%s" % [
		tag, what, bot.cell(), _dg_height(view, bot.me()), dig.tile if dig != null and is_instance_valid(dig) else "NOT SEEN",
		_dg_height(view, dig) if dig != null and is_instance_valid(dig) else NAN, Monster.at_work(dig as Monster, 99.0) if dig != null and is_instance_valid(dig) else false,
		dig.get("pose") if dig != null and is_instance_valid(dig) else "-",
		imp.tile if imp != null and is_instance_valid(imp) else "-", _dg_height(view, imp) if imp != null and is_instance_valid(imp) else NAN,
		view.get("zoom") if view != null else "-", view.get("yaw") if view != null else "-", "" if faults.is_empty() else "; VOID: " + "; ".join(faults)])
	return path != ""


# --- TASK 41, 12-12 (the coordinator's (5)): a house's door lantern and its windows at noon, evening and night (489 amended (9)) -----

## The lived-in house (Client3D._house_lights' row with a door lantern, not a trade's) nearest SQUARE: I stand LM_BACK cells out from
## its front cell, the low camera turned to look at its front (up the screen), and at each of LM_HOURS (the console's hour) shoot at
## zoom 1.0 and 0.4 (lamp41_h<hour>_z<10|04>). Each still logs the hour and the sun, the house's lit answer (_window_lit of its row),
## its light, its lantern's flame and pane (emission on, its energy), and each of its windows' glows (shown, and _window_lit of its
## row). A still is read at the game's own pick: HOUSE_LIGHT_PICK and the lamps' update both pass before it (LM_WAIT_S).
const LM_HOURS := [12, 18, 19, 20, 21, 23]
const LM_BACK := 3
const LM_WAIT_S := 3.0


func _lamp41(bot: Node) -> void:
	var tag := "VERIFY lamp41"
	await bot.admin("hour 12")
	await _pl_go(bot, SQUARE + Vector2i(0, 3))
	await bot.settled()
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line("%s verdict: can't judge (no Client3D)" % tag)
		return
	var house: Array = []
	var lights: Dictionary = view.get("_house_lights")
	for at: Vector2i in lights:
		var e: Array = lights[at]
		if e.size() > 8 and not bool(e[8]) and e[7] != null and is_instance_valid(e[7]) and (house.is_empty()
				or World.distance((e[2] as Rect2i).get_center(), SQUARE) < World.distance((house[2] as Rect2i).get_center(), SQUARE)):
			house = e
	if house.is_empty():
		bot.log_line("%s verdict: NO lived-in house with a door lantern drawn (%d house lights)" % [tag, lights.size()])
		bot.expect(false, tag + ": a lived-in house's door lantern")
		return
	var rect: Rect2i = house[2]
	var front: Vector2i = house[6]
	var out := Vector2(front) - Vector2(rect.position) - Vector2(rect.size - Vector2i.ONE) * 0.5
	var way := Vector2i(signi(roundi(out.x)), signi(roundi(out.y)))
	var stand := front
	for k in range(LM_BACK, 0, -1):
		if World.is_walkable(front + way * k) and Companion.building_at(front + way * k).is_empty():
			stand = front + way * k
			break
	var yaw := 0.0
	var best := -2.0
	for k in 8:
		var d := Main.wasd_vector(Vector2(0, 1), 45.0 * k).normalized().dot(-Vector2(way).normalized())
		if d > best:
			best = d
			yaw = 45.0 * k
	bot.log_line("%s: the house %s (row %s), its front cell %s, out %s; I stand at %s, yaw %s (looking at its front)" % [tag, rect, house[1], front, way, stand, yaw])
	await _pl_go(bot, stand)
	await bot.settled()
	var shots := 0
	var rows: Array = []
	for h: int in LM_HOURS:
		bot.log_line("%s console: %s" % [tag, str(await bot.admin("hour %d" % h)).strip_edges()])
		await bot.seconds(LM_WAIT_S)
		for z: float in [1.0, 0.4]:
			await _lk_cam(bot, yaw, true)
			view.set("_zoom_to", z)
			view.set("zoom", z)
			await bot.seconds(LM_WAIT_S)
			var state := _lm_state(view, house)
			var faults := _lens_faults(bot, view, bot.me(), yaw)
			var path := await _lk_snap(bot, "lamp41_h%02d_z%02d" % [h, roundi(z * 10)], "%s hour %d: %s; zoom %s, yaw %s%s" % [tag, h, state, view.get("zoom"),
				view.get("yaw"), "" if faults.is_empty() else "; VOID: " + "; ".join(faults)])
			shots += 1 if path != "" else 0
			if z == 1.0:
				rows.append("h%d: %s" % [h, state])
	bot.log_line("%s verdict (joined, one client): server script errors %d; %d stills; %s" % [tag, bot.server_lines("SCRIPT ERROR").size(), shots, " | ".join(rows)])
	bot.expect(bot.server_lines("SCRIPT ERROR").is_empty(), tag + ": no server script error")


## The house's lamp state as drawn now: the clock, its lit answer, its light, the lantern's flame and pane, its windows' glows.
func _lm_state(view: Node, house: Array) -> String:
	var now := DayNight.now()
	var hour := DayNight.hour(now)
	var sun := DayNight.elevation(now)
	var lit: bool = view.call("_window_lit", house[1], hour, sun)
	var light: Variant = house[0]
	var flame: Variant = house[5]
	var pane: StandardMaterial3D = view.call("lamp_pane", house[7]) if house[7] != null and is_instance_valid(house[7]) else null
	var glows: Array = []
	for g: Array in (view.get("_glows") as Array):
		if is_instance_valid(g[0]) and str((g[1] as Array)[1]) == str((house[1] as Array)[1]):
			glows.append("%s %s" % ["shown" if (g[0] as Node3D).visible else "HIDDEN", "lit" if bool(view.call("_window_lit", g[1], hour, sun)) else "out"])
	return "clock %.2f h, sun %.2f; the house lit %s; its light %s; the lantern's flame %s, pane %s; its windows %d: %s" % [hour, sun, lit,
		"shown" if light is Node3D and is_instance_valid(light) and (light as Node3D).visible else "hidden",
		"shown" if flame is Node3D and is_instance_valid(flame) and (flame as Node3D).visible else "hidden",
		("emission %s x%.2f" % [pane.emission_enabled, pane.emission_energy_multiplier]) if pane != null else "none", glows.size(), glows]


# --- TASK 41, 12-12 (the coordinator's (3)): close stills of each kind of creature, several kinds a run ---------------------------------

## lookfoe's ring (_lk_ring: 8 stills round it at the nearest zoom, low) of every test-laid creature, several kinds a run (TASK 41's
## regular pass: 21 kinds in three runs, not 21): TOUR_SERVER_ARGS "--map=hills --test-foe=<kind>+<kind>...,sword,<n> --still-monsters
## --no-companions" lays them 3, 11, 19 .. cells east of my start (none notices or idles); each is stood beside (_lk_stand_by) and
## ringed, nearest first, its stills foe_<kind>_*, its kind from its own spawn record. A kind the server named and I could not stand by
## is said.
func _lookfoes41(bot: Node) -> void:
	var tag := "VERIFY lookfoes41"
	await bot.admin("hour 12")
	var view: Node = bot.main.get("_client3d")
	if view == null:
		bot.log_line(tag + " verdict: can't judge (no Client3D)")
		return
	Net.set_camera_low(true, false)
	await _close_panels(bot)
	_look_zoom(bot, view)
	await bot.settled()
	var laid: Array = bot.server_lines("[test] foe ")
	var want := laid.size()
	var is_foe := func(e: GridEntity) -> bool: return String(e.name).begins_with("Foe") and e is Monster and e.spawned
	await bot.until(func() -> bool: return bot.seen().filter(is_foe).size() >= want, 20.0)
	var foes: Array = bot.seen().filter(is_foe)
	bot.log_line("%s: the server laid %d: %s; I see %d: %s" % [tag, want, laid.map(func(l: String) -> String: return l.get_slice("[test] ", 1).get_slice(" (", 0)),
		foes.size(), foes.map(func(e: GridEntity) -> String: return "%s %s at %s" % [e.name, (e as Monster).spawn_spec.get("kind", "?"), e.tile])])
	var rings: Array = []
	var missed: Array = []
	for v: Variant in foes:
		if not is_instance_valid(v):
			continue
		var foe := v as GridEntity
		var kind := str((foe as Monster).spawn_spec.get("kind", "foe"))
		if await _lk_stand_by(bot, foe) and is_instance_valid(foe):
			await _lk_ring(bot, view, "foe_%s" % kind, foe)
			rings.append(kind)
		else:
			missed.append(kind)
			bot.log_line("%s couldn't stand beside %s (%s) at %s (me at %s)" % [tag, foe.name if is_instance_valid(foe) else "-", kind,
				foe.tile if is_instance_valid(foe) else "-", bot.cell()])
	bot.log_line("%s verdict (joined): server script errors %d; %d of %d laid ringed (8 stills each, the nearest zoom, low): %s; not ringed %s" % [tag,
		bot.server_lines("SCRIPT ERROR").size(), rings.size(), want, rings, missed])
	bot.expect(want > 0 and rings.size() == want, "%s: every laid kind ringed (%d of %d)" % [tag, rings.size(), want])
	bot.expect(bot.server_lines("SCRIPT ERROR").is_empty(), tag + ": no server script error")
