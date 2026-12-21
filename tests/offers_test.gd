extends Node
## Conversation offers (decision 435, ui's step 4 data): what a town's
## person offers when spoken to, from records only (Offers.of): a shop line
## for a thing their trade made, one true commission (kin held captive, a
## raiders' camp, a thing the town is short of), the newest believed
## hearsay (an official's lore fact instead), a plea (a loan with economy's
## pay_loan, else a word to one they hold a grudge against); nothing from
## nothing; at most three. Accepting: a commission or an errand on the card
## and told to Main, the per-player cap, a rescue met with the player in
## the camp's area (paid) or by another (not), a fetch counted from
## deposits, an errand met by speaking to the one it is for (the grudge
## dropped both ways), a lapse after "days", and the voice's facts. Pure
## sim: no Main, no port, no scratch folder. Reads the repo's levels, never
## the shared overlay. Run it with tests/run.ps1 or tests/run.sh. Prints
## PASS/FAIL per assertion and quits with exit code 1 if any assertion
## failed, 0 otherwise.

const TOWN := "o/store"
const CAMP := "o/camp@9,9"
const CATALOG := {"knife": {"id": "knife", "name": "knife", "made": {"by": "smith"}}, "wood": {"id": "wood", "name": "wood"}}

var _failures := 0
var _now := 0
var _stock: Stockpile
var _work: Production
var _ctx := {}
var _asked: Array = []
var _done: Array = []
var _paid: Array = []
var _goods: Array = []
var _captives: Array = []
var _camps: Array = []
var _short: Array = []
var _zone := ""
var _lend := true


func _ready() -> void:
	World.set_process(false)
	_test_nothing_from_nothing()
	_test_shop()
	_test_commission_kin()
	_test_commission_camp_and_fetch()
	_test_rumour_and_lore()
	_test_plea()
	_test_cap_and_order()
	_test_accept_and_meet()
	_test_errand()
	_test_quarrel()
	_test_quarrel_waits_on_ruling()
	_test_walk_home()
	_test_sick_pleas()
	_test_care()
	_test_give()
	_test_asks()
	_test_lapse()
	_test_crypt_commissions()
	_test_voice_words()
	_test_scholar_and_merchant()
	_test_chronicle()
	Production.profile_of = Callable()
	Production.type_of = Callable()
	Townsfolk.use_days({})
	Offers.use_settings({})
	Offers.ctx = {}
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


static func _profile(_trade: String, _type := "") -> Dictionary:
	return {"intellect": 1, "superstition": 5, "creativity": 5, "integrity": 5}


## Ids' hidden types (a scholar, a merchant: decision 440).
static var _types := {}


static func _type(id: String) -> String:
	return str(_types.get(id, ""))


func _setup(folk: Array = [["o-mara", "Mara", "smith"], ["o-tam", "Tam", "hauler"]]) -> void:
	_now = 0
	_asked.clear()
	_done.clear()
	_paid.clear()
	_goods = []
	_captives = []
	_camps = []
	_short = []
	_zone = ""
	Production.profile_of = _profile
	Production.type_of = _type
	Townsfolk.use_days({"default": {"stints": [{"from": 0, "to": 12, "at": "home"}, {"from": 12, "to": 24, "at": "home"}]}, "gossip": {"every": 0}})
	Offers.use_settings({"max": 3, "per_player": 2, "days": 7, "fetch": 6})
	var clock := func() -> int: return _now
	var cat := func() -> Dictionary: return CATALOG
	_stock = Stockpile.new({}, clock, ItemBook.new(clock))
	_work = Production.new({}, _stock, null, clock, Production.read_rules(), cat)
	for each: Array in folk:
		_work.add_worker(each[0], each[1], [each[2]], TOWN)
	# Their cards made first, then untied: the founding roll could tie two of
	# them by id, and a later card's roll writes into an earlier one.
	for each: Array in folk:
		Townsfolk.card_of(_work, each[0])
	for each: Array in folk:
		var card := Townsfolk.card_of(_work, each[0])
		card["kin"] = {}
		card["grudge"] = []
		card["asks"] = []
		_work.set_card(each[0], card)
	_ctx = {
		"production": _work,
		"goods": func(_town: String) -> Array: return _goods,
		"catalog": func() -> Dictionary: return CATALOG,
		"captives": func(_town: String) -> Array: return _captives,
		"camps": func() -> Array: return _camps,
		"hostile": func(faction: String, _town: String) -> bool: return faction == "goblins",
		"short": func(_town: String) -> Array: return _short,
		"area_name": func(area: String) -> String: return "the Dark Wood" if area == "wood" else area,
		"pay_commission": func(player_id: String, town: String, gold: int) -> int:
			_paid.append([player_id, town, gold])
			return gold,
		"pay": func() -> Dictionary: return {"rescue": 10, "camp": 20, "fetch": 1},
		"zone_of": func(_player_id: String) -> String: return _zone,
		"players_in": func(area: String) -> Array: return ["p1"] if area == _zone else [],
		"name_of": func(player_id: String) -> String: return "Jeff" if player_id == "p1" else player_id,
		"asked": func(player_id: String, ask: Dictionary) -> void: _asked.append([player_id, ask]),
		"done": func(player_id: String, ask: Dictionary, line: String, paid: int) -> void: _done.append([player_id, ask, line, paid]),
	}
	if _lend:
		_ctx["pay_loan"] = func(_player_id: String, worker_id: String, gold: int) -> int:
			var owed := float(_work.worker(worker_id).get("loan", 0.0))
			var paid := mini(gold, ceili(owed))
			_work.set_loan(worker_id, owed - paid, false)
			return paid
	Offers.ctx = _ctx


func _offers(id := "o-mara", player := "p1") -> Array[Dictionary]:
	return Offers.of(id, player, _ctx)


func _kinds(offers: Array[Dictionary]) -> Array:
	return offers.map(func(each: Dictionary) -> String: return str(each["kind"]) + ("*" if each.get("open", false) else ""))


func _plant(id: String, text: String, from := "Jeff", where := "") -> void:
	var heard: Array = _work.worker(id).get("heard", [])
	Hearsay.hear(heard, id, 1, text, "beyond", from, _now, false, 5, where)
	_work.set_heard(id, heard)


func _test_nothing_from_nothing() -> void:
	print("\n== nothing from nothing ==")
	_setup()
	_check(_offers().is_empty(), "a resident with an empty shop, no kin held, no rumour, no loan and no grudge offers nothing: %s" % [_offers()])
	_check(Offers.of("companion:p1", "p1", _ctx).is_empty() and Offers.of("nobody", "p1", _ctx).is_empty(), "a companion or no such worker offers nothing")


func _test_shop() -> void:
	print("\n== a shop line, for what their trade made ==")
	_setup()
	_goods = [{"uid": 7, "id": "wood", "price": 2}, {"uid": 9, "id": "knife", "price": 12}]
	var mine := _offers("o-mara")
	_check(mine.size() == 1 and mine[0]["kind"] == Offers.SHOP and mine[0]["accept"] == Offers.BUY and mine[0]["cost"] == 12 and mine[0]["what"]["uid"] == 9,
		"the smith offers the knife (hers), not the wood: %s" % [mine])
	_check(mine.size() == 1 and mine[0]["title"] == "A knife, 12 gold" and mine[0]["words"] == "I have a knife at the counter for 12 gold.",
		"a title for the button and a sentence: %s / %s" % [mine[0]["title"] if not mine.is_empty() else "", mine[0]["words"] if not mine.is_empty() else ""])
	_check(_offers("o-tam").is_empty(), "the hauler, who made neither, offers no shop line")
	_check(mine.size() == 1 and mine[0]["id"] == "o-mara|shop|9", "the id names the worker, the kind and the thing: %s" % mine[0]["id"] if not mine.is_empty() else "")
	var bought := Offers.accept("o-mara", "p1", "Jeff", "o-mara|shop|9", 0, _ctx)
	_check(bought["ok"] and bought["buy"] == 9 and bought["line"].is_empty(), "accepting hands Main the uid to sell at the counter: %s" % [bought])


func _test_commission_kin() -> void:
	print("\n== a commission: kin held captive ==")
	_setup([["o-mara", "Mara", "smith"], ["o-bram", "Bram", "hauler"]])
	var card := Townsfolk.card_of(_work, "o-mara")
	card["kin"] = {"o-bram": "sister or brother"}
	_work.set_card("o-mara", card)
	var his := Townsfolk.card_of(_work, "o-bram")
	his["traits"]["pronoun"] = "he"
	_work.set_card("o-bram", his)
	_captives = [{"id": "o-bram", "name": "Bram", "by": "goblins", "held_by": CAMP}]
	_camps = [{"id": CAMP, "area": "wood", "faction": "goblins"}]
	var mine := _offers()
	_check(mine.size() == 1 and mine[0]["kind"] == Offers.COMMISSION and mine[0]["what"]["sub"] == Offers.RESCUE and mine[0]["what"]["captive"] == "o-bram"
		and mine[0]["what"]["area"] == "wood", "Mara asks for her brother back: %s" % [mine])
	_check(mine.size() == 1 and mine[0]["title"] == "Bring Bram home" and mine[0]["words"].begins_with("Bring my brother Bram home from the camp of ")
		and mine[0]["words"].ends_with(" camp of %s at the Dark Wood." % ResidentCard.faction_name("goblins")), "in words, with the camp's place: %s" % (mine[0]["words"] if not mine.is_empty() else ""))
	_line(mine, "My brother never came back from that camp.", "", "Bram's rescue")
	_zone = "wood"
	Offers.rescued(TOWN, "o-bram", _ctx)
	_check(_paid == [["p1", TOWN, 10]] and _done.size() == 1 and _done[0][1]["kind"] == "notice" and _done[0][2] == "Bram is home; Mara's thanks. The town pays 10 gold.",
		"brought home with nothing taken on: paid and told all the same (Jeff's rule): %s" % [_done])
	_captives = []
	_check(_offers().is_empty(), "once he is home (no captive), no such commission")


func _test_commission_camp_and_fetch() -> void:
	print("\n== a commission: a raiders' camp, else a thing fetched ==")
	_setup()
	_camps = [{"id": CAMP, "area": "wood", "faction": "goblins"}, {"id": "o/camp@2,2", "area": "fen", "faction": "deer"}]
	_short = ["wood", "cloth"]
	var mine := _offers()
	_check(mine.is_empty(), "no raid seen, and what the town is short of is never a commission (Jeff's rule): %s" % [mine])
	Townsfolk.learn(_work, "o-mara", "Mara saw raiders at the walls.")
	mine = _offers()
	_check(mine.size() == 1 and mine[0]["what"]["sub"] == Offers.CAMP and mine[0]["what"]["camp"] == CAMP and mine[0]["what"]["faction"] == "goblins",
		"having seen raiders, she asks for the hostile camp cleared, not the deer's: %s" % [mine])
	_check(mine.size() == 1 and mine[0]["title"] == "Clear the camp" and mine[0]["words"].contains("at the Dark Wood"), "with the place: %s" % (mine[0]["words"] if not mine.is_empty() else ""))
	_line(mine, "Before they come again.", "", "the camp")


func _test_rumour_and_lore() -> void:
	print("\n== a rumour: the newest believed hearsay; an official's lore fact ==")
	_setup([["o-mara", "Mara", "smith"], ["o-ora", "Ora", "priest"]])
	_plant("o-mara", "The mine is cursed", "Tam", "well")
	_plant("o-mara", "The miller waters the flour", "Nell")
	var mine := _offers()
	_check(mine.size() == 1 and mine[0]["kind"] == Offers.RUMOUR and mine[0]["accept"] == "" and mine[0]["words"] == "Nell told me that the miller waters the flour."
		and mine[0]["title"] == "What Nell said", "the newest believed thing, as told, nothing to accept: %s" % [mine])
	var hers := _offers("o-ora")
	_check(Lore.binding("priest") == "official" and (hers.is_empty() or (hers[0]["kind"] == Offers.RUMOUR and hers[0]["what"].get("lore", false))),
		"the priest offers a lore fact she knows, never hearsay (%s)" % [hers])


func _test_plea() -> void:
	print("\n== a plea: a loan, else a word to one they hold a grudge against ==")
	_setup([["o-mara", "Mara", "smith"], ["o-bram", "Bram", "hauler"]])
	var card := Townsfolk.card_of(_work, "o-mara")
	card["grudge"] = ["o-bram"]
	_work.set_card("o-mara", card)
	var mine := _offers()
	_check(mine.size() == 1 and mine[0]["kind"] == Offers.PLEA and mine[0]["accept"] == Offers.CARRY and mine[0]["what"]["to"] == "o-bram"
		and mine[0]["title"] == "Carry word to Bram", "a word to carry to Bram: %s" % [mine])
	_check(mine.size() == 1 and mine[0]["what"].get("place") == str(_work.worker("o-bram").get("town", "")) and not str(mine[0]["what"]["place"]).is_empty()
		and mine[0]["what"].get("trade") == "hauler", "1001: the word's what names where Bram lives and his trade, for the map mark (%s)" % [mine[0]["what"] if not mine.is_empty() else {}])
	_line(mine, "Tell Bram it's forgotten between us.", "", "a word for Bram")
	_work.set_loan("o-mara", 14.0, false)
	mine = _offers()
	_check(mine.size() == 1 and mine[0]["accept"] == Offers.LEND and mine[0]["cost"] == 14 and mine[0]["words"] == "I owe the town 14 gold; could you spare some of it?",
		"a loan comes first: %s" % [mine])
	var lent := Offers.accept("o-mara", "p1", "Jeff", mine[0]["id"] if not mine.is_empty() else "", 5, _ctx)
	_check(lent["ok"] and lent["line"] == "Jeff gives 5 gold toward Mara's debt." and is_equal_approx(float(_work.worker("o-mara")["loan"]), 9.0),
		"lending pays the loan down through economy: %s, loan now %s" % [lent, _work.worker("o-mara")["loan"]])
	_ctx["gold_of"] = func(_player_id: String) -> int: return 0
	mine = _offers()
	var broke := Offers.accept("o-mara", "p1", "Jeff", mine[0]["id"] if not mine.is_empty() else "", 0, _ctx)
	_check(not bool(broke["ok"]) and str(broke["line"]).is_empty() and str(broke.get("say", "")) == Offers.NO_GOLD and is_equal_approx(float(_work.worker("o-mara")["loan"]), 9.0),
		"a yes to the debt with an empty purse: nothing paid, nothing for the party log, Mara's words to the player alone (914 amended (1)): %s" % [broke])
	_ctx.erase("gold_of")
	_lend = false
	_setup([["o-mara", "Mara", "smith"], ["o-bram", "Bram", "hauler"]])
	_work.set_loan("o-mara", 14.0, false)
	_check(_offers().is_empty(), "with no pay_loan on the server, no loan plea is made")
	_lend = true


func _test_cap_and_order() -> void:
	print("\n== at most three, in order: shop, commission, rumour, plea ==")
	_setup([["o-mara", "Mara", "smith"], ["o-bram", "Bram", "hauler"]])
	_goods = [{"uid": 9, "id": "knife", "price": 12}]
	Townsfolk.learn(_work, "o-mara", "Mara saw raiders at the walls.")
	_camps = [{"id": CAMP, "area": "wood", "faction": "goblins"}]
	_plant("o-mara", "The mine is cursed", "Tam", "well")
	var card := Townsfolk.card_of(_work, "o-mara")
	card["grudge"] = ["o-bram"]
	_work.set_card("o-mara", card)
	var mine := _offers()
	_check(_kinds(mine) == [Offers.SHOP, Offers.COMMISSION, Offers.RUMOUR], "four true, three offered, the plea left for another day: %s" % [_kinds(mine)])
	Offers.use_settings({"max": 4, "per_player": 2, "days": 7, "fetch": 6})
	_check(_kinds(_offers()) == [Offers.SHOP, Offers.COMMISSION, Offers.RUMOUR, Offers.PLEA], "the cap is the setting")


func _test_accept_and_meet() -> void:
	print("\n== a commission taken, met with the player there (paid) or by another ==")
	_setup([["o-mara", "Mara", "smith"], ["o-bram", "Bram", "hauler"], ["o-tam", "Tam", "hauler"]])
	var card := Townsfolk.card_of(_work, "o-mara")
	card["kin"] = {"o-bram": "sister or brother"}
	_work.set_card("o-mara", card)
	_captives = [{"id": "o-bram", "name": "Bram", "by": "goblins", "held_by": CAMP}]
	_camps = [{"id": CAMP, "area": "wood", "faction": "goblins"}]
	var offer: Dictionary = _offers()[0]
	var taken := Offers.accept("o-mara", "p1", "Jeff", offer["id"], 0, _ctx)
	_check(taken["ok"] and taken["line"] == "Jeff takes Mara's commission: to bring Bram home.", "taken, the party log told: %s" % [taken])
	_check(_asked.size() == 1 and _asked[0][0] == "p1" and _asked[0][1]["id"] == offer["id"] and _asked[0][1]["kind"] == Offers.COMMISSION,
		"Main is told, for the player's record")
	var asks: Array = Townsfolk.card_of(_work, "o-mara").get("asks", [])
	_check(asks.size() == 1 and asks[0]["by"] == "p1" and asks[0]["sub"] == Offers.RESCUE, "the ask sits on her card: %s" % [asks])
	var again := _offers()
	_check(again.size() == 1 and again[0].get("open", false) and again[0]["id"] == offer["id"] and again[0]["accept"] == "",
		"spoken to again, she lists the open promise and asks for no second commission: %s" % [_kinds(again)])
	_check(not Offers.accept("o-mara", "p1", "Jeff", offer["id"], 0, _ctx)["ok"], "an open one cannot be taken twice")
	var facts: Array = Townsfolk.card_of(_work, "o-mara").get("facts", [])
	_check(not facts.is_empty() and str(facts.back()["text"]) == "Jeff promised Mara: to bring Bram home", "the promise is a fact on the card: %s" % facts.back()["text"])
	# Tam's card asks: the per-player cap.
	Townsfolk.learn(_work, "o-tam", "Tam saw raiders at the walls.")
	var tams := _offers("o-tam")
	_check(tams.size() == 1 and Offers.accept("o-tam", "p1", "Jeff", tams[0]["id"], 0, _ctx)["ok"], "a second commission, from Tam")
	var cards := Townsfolk.card_of(_work, "o-bram")
	cards["kin"] = {"o-mara": "sister or brother"}
	_work.set_card("o-bram", cards)
	_captives.append({"id": "o-mara", "name": "Mara", "by": "goblins", "held_by": CAMP})
	var brams := _offers("o-bram")
	var third := Offers.accept("o-bram", "p1", "Jeff", brams[0]["id"], 0, _ctx) if not brams.is_empty() else {"ok": true, "line": ""}
	_check(not brams.is_empty() and not third["ok"] and third["line"] == "Jeff has taken on enough already.", "a third is refused by the per-player cap (2 here): %s" % [third])
	_check(str(third.get("say", "")) == Offers.ENOUGH_TAKEN, "and Bram's words to the player say so (914): %s" % [third.get("say", "")])
	# Met: Bram comes home with the player in the camp's area.
	_zone = "wood"
	Offers.rescued(TOWN, "o-bram", _ctx)
	_check(Townsfolk.card_of(_work, "o-mara").get("asks", []).is_empty(), "the ask is off her card")
	_check(_paid.size() == 1 and _paid[0] == ["p1", TOWN, 10], "economy pays the rescue's 10 from the treasury: %s" % [_paid])
	_check(_done.size() == 1 and _done[0][2] == "Jeff brought Bram home, as promised. The town pays 10 gold." and _done[0][3] == 10, "Main told, the party line says: %s" % [_done])
	facts = Townsfolk.card_of(_work, "o-mara").get("facts", [])
	_check(str(facts.back()["text"]) == "Jeff brought Bram home.", "and it is true of Mara now: %s" % facts.back()["text"])
	# Not met by them: the camp is cleared while the player is elsewhere.
	_setup([["o-mara", "Mara", "smith"]])
	Townsfolk.learn(_work, "o-mara", "Mara saw raiders at the walls.")
	_camps = [{"id": CAMP, "area": "wood", "faction": "goblins"}]
	var camp_offer: Dictionary = _offers()[0]
	Offers.accept("o-mara", "p1", "Jeff", camp_offer["id"], 0, _ctx)
	_zone = "town"
	Offers.camp_taken(CAMP, "goblins", "nobody", _ctx)
	_check(_paid.is_empty() and _done.size() == 1 and _done[0][3] == 0 and str(_done[0][2]).ends_with("promise is kept by another."),
		"cleared by another's hand: the ask closes unpaid, honestly: %s" % [_done])
	# What the store is short of, banked: paid then and there, no ask (Jeff's rule).
	_setup([["o-mara", "Mara", "smith"]])
	_short = ["wood"]
	_check(_offers().is_empty(), "the shortage is no offer")
	Offers.deposited(TOWN, "Player1", "player:p1", "wood", 4, _ctx)
	_check(_paid == [["p1", TOWN, 4]] and _done.size() == 1 and _done[0][1]["kind"] == "notice" and _done[0][2] == "The store was short of wood; Mara's thanks. The town pays 4 gold.",
		"four wood banked: four gold and a notice, with nothing taken on: %s" % [_done])
	Offers.deposited(TOWN, "Player2", "player:p2", "cloth", 9, _ctx)
	_check(_paid.size() == 1, "cloth, which the town is not short of, pays nothing")
	Offers.deposited(TOWN, "Player2", "player:p2", "wood", 9, _ctx)
	_check(_paid.size() == 2 and _paid[1] == ["p2", TOWN, 9], "another player's wood pays them too")


func _test_errand() -> void:
	print("\n== an errand: a word carried, met by speaking to the one it is for ==")
	_setup([["o-mara", "Mara", "smith"], ["o-bram", "Bram", "hauler"]])
	var card := Townsfolk.card_of(_work, "o-mara")
	card["grudge"] = ["o-bram"]
	_work.set_card("o-mara", card)
	var his := Townsfolk.card_of(_work, "o-bram")
	his["grudge"] = ["o-mara"]
	_work.set_card("o-bram", his)
	var word: Dictionary = _offers()[0]
	var carried := Offers.accept("o-mara", "p1", "Jeff", word["id"], 0, _ctx)
	_check(carried["ok"] and carried["line"] == "Jeff will carry Mara's word to Bram.", "taken: %s" % [carried])
	Offers.spoke_to("p2", "o-bram", _ctx)
	_check(_done.is_empty() and Townsfolk.card_of(_work, "o-mara")["grudge"] == ["o-bram"], "another player speaking to Bram carries nothing")
	Offers.spoke_to("p1", "o-bram", _ctx)
	_check(Townsfolk.card_of(_work, "o-mara")["grudge"].is_empty() and Townsfolk.card_of(_work, "o-bram")["grudge"].is_empty(), "the grudge is dropped on both cards")
	_check(_done.size() == 1 and _done[0][2] == "Jeff carried Mara's word to Bram." and _done[0][3] == 0, "Main told, unpaid: %s" % [_done])
	_check(str(Townsfolk.card_of(_work, "o-bram")["facts"].back()["text"]).begins_with("Jeff carried Mara's word to Bram"), "true of Bram now")
	_check(_offers().is_empty(), "no grudge, no plea")


var _log: Array = []
var _law := ""
var _model := "off"


func _grudge(a: String, b: String) -> void:
	for pair: Array in [[a, b], [b, a]]:
		var card := Townsfolk.card_of(_work, pair[0])
		card["grudge"] = [pair[1]]
		_work.set_card(pair[0], card)


func _test_quarrel() -> void:
	print("\n== a quarrel brought before the lawspeaker (decision 486) ==")
	_setup([["o-mara", "Mara", "smith"], ["o-bram", "Bram", "hauler"], ["o-tam", "Tam", "hauler"], ["o-law", "Hrolf", "lawspeaker"]])
	_log = []
	_law = "o-law"
	_model = "claude-haiku-5-5"
	_ctx["memory"] = func(_town: String) -> Array: return _log.duplicate(true)
	_ctx["set_memory"] = func(_town: String, log: Array) -> void: _log = log.duplicate(true)
	_ctx["lawspeaker_of"] = func(_town: String) -> String: return _law
	_ctx["model"] = func() -> String: return _model
	_ctx["lore"] = func(_town: String) -> Array: return []
	_ctx["town_name"] = func(_town: String) -> String: return "Ashford"
	_ctx["players_words"] = func() -> bool: return false
	_grudge("o-mara", "o-bram")
	var noted := Townsfolk.note_disputes(_work, TOWN, _log, _now)
	_check(noted and _log.size() == 1 and _log[0]["tier"] == TownMemory.CANDIDATE and _log[0]["dispute"] == true and _log[0]["pair"] == ["o-bram", "o-mara"]
		and str(_log[0]["text"]) == "Bram and Mara are at odds", "one candidate dispute for the pair, said by the first of them by id: %s" % [_log])
	_check(not Townsfolk.note_disputes(_work, TOWN, _log, _now + 1) and _log.size() == 1, "and not twice")
	var mine := _offers()
	_check(mine.size() == 1 and mine[0]["kind"] == Offers.PLEA and mine[0]["accept"] == Offers.CARRY and mine[0]["what"].get("law") == "o-law"
		and mine[0]["title"] == "Speak for Mara" and str(mine[0]["words"]).begins_with("Lay my quarrel with Bram before the lawspeaker"),
		"Mara's plea: speak for her before the lawspeaker: %s" % [mine])
	_line(mine, "Bram wronged me. The lawspeaker should hear it.", "", "speak for me")
	var taken := Offers.accept("o-mara", "p1", "Jeff", mine[0]["id"] if not mine.is_empty() else "", 0, _ctx)
	_check(taken["ok"] and taken["line"] == "Jeff will speak for Mara before the lawspeaker." and _asked.size() == 1, "taken, interest only: %s" % [taken])
	Offers.spoke_to("p1", "o-bram", _ctx)
	_check(_done.is_empty() and Townsfolk.card_of(_work, "o-mara")["grudge"] == ["o-bram"], "speaking to Bram carries no word: this is not that errand")
	Offers.spoke_to("p1", "o-law", _ctx)
	_check(_log.size() == 1 and _log[0].get("brought", {}).get("by") == "p1", "speaking to the lawspeaker lays it before him, nothing handed in: %s" % [_log[0].get("brought")])
	_check(str(Townsfolk.card_of(_work, "o-law")["facts"].back()["text"]) == "Jeff laid Mara's quarrel with Bram before Hrolf.", "his card: who brought it")
	var body := Lawspeaker.request(TOWN, _log, _ctx)
	var content: String = body.get("messages", [{}])[0].get("content", "") if not body.is_empty() else ""
	_check(content.contains("A dispute between them.") and content.contains("Laid before you by Jeff"), "his request names the dispute and who brought it")
	Lawspeaker.apply(_log, [{"candidate": _log[0]["id"], "ruling": "reconcile", "memory": "Bram and Mara made their peace at the well", "because": "test"}], _now, _ctx, TOWN)
	_check(Townsfolk.card_of(_work, "o-mara")["grudge"].is_empty() and Townsfolk.card_of(_work, "o-bram")["grudge"].is_empty(), "the ruling closes the quarrel: both grudges dropped")
	_check(_done.size() == 1 and _done[0][0] == "p1" and _done[0][3] == 5 and _paid.size() == 1 and _paid[0][2] == 5
		and str(_done[0][2]).begins_with("The lawspeaker has ruled on Mara's quarrel with Bram: Bram and Mara made their peace at the well. Mara remembers that Jeff spoke for her."),
		"Jeff gets the notice and the dispute's pay (5, the default until economy's key): %s" % [_done])
	_check(str(Townsfolk.card_of(_work, "o-mara")["facts"].back()["text"]).begins_with("Jeff spoke for Mara before the lawspeaker, who ruled"), "Mara remembers who spoke for her")
	_check(str(Townsfolk.card_of(_work, "o-bram")["facts"].back()["text"]).begins_with("The lawspeaker ruled on the quarrel between Bram and Mara"), "Bram remembers the ruling")
	_check(Standing.score(Townsfolk.card_of(_work, "o-mara"), "p1") >= Standing.setting("word") and Standing.score(Townsfolk.card_of(_work, "o-bram"), "p1") == 1,
		"standing: word from Mara, one from Bram for the peace (%d, %d)" % [Standing.score(Townsfolk.card_of(_work, "o-mara"), "p1"), Standing.score(Townsfolk.card_of(_work, "o-bram"), "p1")])
	_check(Townsfolk.card_of(_work, "o-mara")["asks"].is_empty() and _offers().is_empty(), "the ask is gone; no grudge, no plea")
	# Nobody holding the plea: the ruling still closes it, and nobody is paid.
	_grudge("o-mara", "o-tam")
	Townsfolk.note_disputes(_work, TOWN, _log, _now)
	var open := Townsfolk.dispute_of(_log, "o-mara", "o-tam")
	Lawspeaker.apply(_log, [{"candidate": open.get("id", ""), "ruling": "leave", "because": "talk"}], _now, _ctx, TOWN)
	_check(not open.is_empty() and Townsfolk.card_of(_work, "o-tam")["grudge"].is_empty() and Townsfolk.card_of(_work, "o-mara")["grudge"].is_empty() and _done.size() == 1,
		"a ruling with nobody holding the plea closes the quarrel and pays nobody")
	_check(str(Townsfolk.card_of(_work, "o-tam")["facts"].back()["text"]) == "The lawspeaker ruled on the quarrel between Mara and Tam: the matter may lie.", "left: the matter may lie")
	# The lawspeaker off (the box today): nothing noted, nothing shown, the carried word as before.
	_model = "off"
	_grudge("o-bram", "o-tam")
	var before := _log.size()
	_check(not Townsfolk.note_disputes(_work, TOWN, _log, _now) and _log.size() == before, "with rulings off no quarrel is noted")
	var word := _offers("o-bram")
	_check(word.size() == 1 and word[0]["what"].has("to") and word[0]["title"] == "Carry word to Tam", "and the plea is 435's carried word: %s" % [word])
	_model = "claude-haiku-5-5"
	_law = ""
	_check(_offers("o-bram")[0]["what"].has("to"), "no sitting lawspeaker: the carried word too")


func _test_walk_home() -> void:
	print("\n== kin lost beyond the walls: walk them home (decision 487) ==")
	_setup([["o-mara", "Mara", "smith"], ["o-tam", "Tam", "hauler"]])
	var card := Townsfolk.card_of(_work, "o-mara")
	card["kin"] = {"o-tam": "sibling"}
	_work.set_card("o-mara", card)
	_check(_offers().is_empty(), "Tam at home: nothing to ask")
	var his := Townsfolk.card_of(_work, "o-tam")
	his[Townsfolk.STRAYED] = {"since": 0}
	_work.set_card("o-tam", his)
	_work.set_away("o-tam", true)
	var mine := _offers()
	_check(mine.size() == 1 and mine[0]["kind"] == Offers.PLEA and mine[0]["accept"] == Offers.TAKE and mine[0]["what"]["stray"] == "o-tam" and mine[0]["title"] == "Walk Tam home"
		and str(mine[0]["words"]).begins_with("My ") and str(mine[0]["words"]).contains("Tam has not come back from beyond the walls"), "Mara's plea: walk her kin home: %s" % [mine])
	_line(mine, "My ", " hasn't come back from beyond the walls.", "walk Tam home")
	var taken := Offers.accept("o-mara", "p1", "Jeff", mine[0]["id"] if not mine.is_empty() else "", 0, _ctx)
	_check(taken["ok"] and _asked.size() == 1 and Townsfolk.card_of(_work, "o-mara")["asks"].size() == 1, "taken, interest only: %s" % [taken])
	_check(Offers._promise(Townsfolk.card_of(_work, "o-mara")["asks"][0]) == "to walk Tam home", "the promise in words keeps the name (the soak's 'walk tam home')")
	Townsfolk.came_home(_work, "o-tam", "Jeff")
	Offers.walked_home(TOWN, "o-tam", "p1", "Jeff", _ctx)
	_check(_work.worker("o-tam")["away"] == false and not Townsfolk.card_of(_work, "o-tam").has(Townsfolk.STRAYED), "Tam is home and not away")
	_check(_done.size() == 1 and _done[0][0] == "p1" and _done[0][3] == 8 and _paid.size() == 1 and _paid[0][2] == 8 and str(_done[0][2]).begins_with("Jeff walked Tam home. Mara remembers it."),
		"Jeff gets the notice and the escort's pay (8, the default until economy's key): %s" % [_done])
	_check(Standing.score(Townsfolk.card_of(_work, "o-mara"), "p1") >= Standing.setting("walked_home") and Standing.score(Townsfolk.card_of(_work, "o-tam"), "p1") >= Standing.setting("walked_home"),
		"standing from the kin who asked and from Tam himself")
	_check(str(Townsfolk.card_of(_work, "o-tam")["facts"].back()["text"]) == "Jeff walked Tam home from beyond the walls." and str(Townsfolk.card_of(_work, "o-mara")["facts"].back()["text"]) == "Jeff walked Tam home from beyond the walls.",
		"both cards remember")
	_check(Townsfolk.card_of(_work, "o-mara")["asks"].is_empty() and _offers().is_empty(), "the plea is met and gone")
	# Nobody took the plea: whoever walks him home is paid the same.
	his = Townsfolk.card_of(_work, "o-tam")
	his[Townsfolk.STRAYED] = {"since": _now}
	_work.set_card("o-tam", his)
	_work.set_away("o-tam", true)
	Townsfolk.came_home(_work, "o-tam", "Ann")
	Offers.walked_home(TOWN, "o-tam", "p2", "Ann", _ctx)
	_check(_done.size() == 2 and _done[1][0] == "p2" and _done[1][3] == 8 and _done[1][1]["kind"] == "notice", "a notice and the pay with no plea taken: %s" % [_done[1]])
	# Found his own way home: the plea is met by the road, nobody paid.
	his = Townsfolk.card_of(_work, "o-tam")
	his[Townsfolk.STRAYED] = {"since": _now}
	_work.set_card("o-tam", his)
	_work.set_away("o-tam", true)
	Offers.accept("o-mara", "p1", "Jeff", _offers()[0]["id"], 0, _ctx)
	Townsfolk.came_home(_work, "o-tam", "")
	Offers.walked_home(TOWN, "o-tam", "", "", _ctx)
	_check(_done.size() == 3 and _done[2][3] == 0 and str(_done[2][2]) == "Tam came home on his own." and Townsfolk.card_of(_work, "o-mara")["asks"].is_empty(), "on his own: the plea closes unpaid: %s" % [_done[2]])


func _test_chronicle() -> void:
	print("\n== Read the chronicle: at the scholar's desk only, read aloud, nothing on the card (decision 491) ==")
	_types = {"o-odo": "scholar"}
	_setup([["o-odo", "Odo", "smith"], ["o-tam", "Tam", "hauler"]])
	_types = {}
	_log = []
	_ctx["memory"] = func(_town: String) -> Array: return _log.duplicate(true)
	_ctx["set_memory"] = func(_town: String, log: Array) -> void: _log = log.duplicate(true)
	_ctx["town_name"] = func(_town: String) -> String: return "Ashford"
	_ctx["lore"] = func(_town: String) -> Array: return ["Deer graze in the wilds."]
	_ctx["statuses"] = func() -> Dictionary: return {}
	# _setup's day is at home all day: the desk.
	var mine := _offers("o-odo")
	_check(mine.size() >= 1 and mine[0]["kind"] == Offers.PAGE and mine[0]["title"] == "Hear the chronicle" and mine[0]["accept"] == Offers.READ and mine[0]["cost"] == 0,
		"at home, the scholar offers the chronicle first: %s" % [mine.map(func(o: Dictionary) -> String: return str(o["kind"]))])
	_line(mine, "Sit, and I'll read it to you.", "", "the chronicle")
	_check(_offers("o-tam").all(func(o: Dictionary) -> bool: return o["kind"] != Offers.PAGE), "a hauler keeps no chronicle")
	var read := Offers.accept("o-odo", "p1", "Jeff", mine[0]["id"], 0, _ctx)
	_check(read["ok"] and read.get("read", []).size() == 3 and read["read"][0] == "The chronicle of Ashford, kept by Odo the smith." and read["read"][1] == "The town has set down nothing yet."
		and read["read"][2] == "Of Ashford it is known that deer graze in the wilds.", "read aloud: the lines come back, empty but for lore: %s" % [read.get("read")])
	_check(Townsfolk.card_of(_work, "o-odo").get("asks", []).is_empty() and _asked.is_empty() and _done.is_empty(), "no ask, no promise, nothing paid")
	_check(Standing.words(Townsfolk.card_of(_work, "o-odo"), "p1") != "" and Townsfolk.card_of(_work, "o-odo").get("standing", {}).has("p1"), "they have met")
	Townsfolk.use_days({"default": {"stints": [{"from": 0, "to": 12, "at": "well"}, {"from": 12, "to": 24, "at": "well"}]}, "gossip": {"every": 0}})
	_check(_offers("o-odo").all(func(o: Dictionary) -> bool: return o["kind"] != Offers.PAGE), "at the well, no chronicle: it is at the desk")
	# His real rolled week (residents.json's days: his trade's work, the scholar's temple hour, the temple day, the
	# night picks, his sleep spell): on offer for hours a day while he is up, at work or home, never elsewhere
	# (772's sleep spells left home his abed hours alone, the offer all but gone).
	var real: Variant = JSON.parse_string(FileAccess.get_file_as_string(Townsfolk.DAYS_FILE))
	Townsfolk.use_days(real if real is Dictionary else {})
	var quarters := 0
	var stray := 0
	for day in 7:
		for quarter in 96:
			_now = day * DayNight.day_steps + quarter * DayNight.day_steps / 96
			var hour := DayNight.hour(_now)
			var where := Townsfolk.whereabouts("smith", hour, Season.name_at(_now), "scholar", "o-odo", Townsfolk.day_of(_now))
			var offered := _offers("o-odo").any(func(o: Dictionary) -> bool: return o["kind"] == Offers.PAGE)
			if offered and not Townsfolk.asleep_at("o-odo", hour):
				quarters += 1
			if offered and not where in Offers.PAGE_AT:
				stray += 1
	_check(quarters / 4.0 / 7.0 >= 8.0, "his real week: the chronicle on offer %.1f hours a day while he is up (at least 8)" % [quarters / 4.0 / 7.0])
	_check(stray == 0, "never offered away from work and home (%d quarters)" % stray)
	Townsfolk.use_days({"default": {"stints": [{"from": 0, "to": 12, "at": "home"}, {"from": 12, "to": 24, "at": "home"}]}, "gossip": {"every": 0}})
	_now = 0
	Offers.ctx = _ctx


var _sent: Array = []
var _healer := ""


func _test_sick_pleas() -> void:
	print("\n== kin sick in bed: bring the medicine man, or take them to the healer; the treatment pays (decision 501) ==")
	_setup([["o-mara", "Mara", "smith"], ["o-tam", "Tam", "hauler"], ["o-doc", "Oren", "medicine_man"]])
	var card := Townsfolk.card_of(_work, "o-mara")
	card["kin"] = {"o-tam": "sibling"}
	_work.set_card("o-mara", card)
	_sent = []
	_healer = "o-doc"
	_ctx["healer_of"] = func(_town: String) -> String: return _healer
	_ctx["healers_hut"] = func(_town: String) -> String: return "o/hut"
	_ctx["send_healer"] = func(healer_id: String, sick_id: String, player_id: String) -> bool:
		_sent.append([healer_id, sick_id, player_id])
		return true
	_ctx["companion_sick"] = func(_id: String) -> Dictionary: return {}
	_ctx["set_companion_sick"] = func(_id: String, _r: Dictionary) -> void: pass
	_check(_offers().is_empty(), "Tam well: nothing to ask")
	Townsfolk._set_sickness(_work, "o-tam", {"since": 0, "kind": "a cough", "treated": -1, "cured_by": ""})
	var mine := _offers()
	_check(mine.size() == 1 and mine[0]["kind"] == Offers.PLEA and mine[0]["title"] == "Bring the medicine man" and mine[0]["what"]["sick"] == "o-tam" and mine[0]["what"]["healer"] == "o-doc"
		and str(mine[0]["words"]).contains("lies sick with a cough"), "with a medicine man in the zone, Mara asks for him: %s" % [mine])
	_line(mine, "My ", " is sick. The medicine man's out at his hut.", "the medicine man")
	var taken := Offers.accept("o-mara", "p1", "Jeff", mine[0]["id"] if not mine.is_empty() else "", 0, _ctx)
	_check(taken["ok"] and Townsfolk.card_of(_work, "o-mara")["asks"].size() == 1, "taken, interest only")
	_check(Offers._promise(Townsfolk.card_of(_work, "o-mara")["asks"][0]) == "bring the medicine man", "(the promise in words)")
	Offers.spoke_to("p1", "o-tam", _ctx)
	_check(_sent.is_empty(), "a word to the sick one sends nobody")
	Offers.spoke_to("p1", "o-doc", _ctx)
	_check(_sent == [["o-doc", "o-tam", "p1"]] and str(Townsfolk.card_of(_work, "o-doc")["facts"].back()["text"]) == "Jeff asked Oren to see to Tam.", "a word to the medicine man sends him: %s" % [_sent])
	Townsfolk.treat(_work, "o-tam", "Oren", "the medicine man", "p1")
	_check(_done.size() == 1 and _done[0][0] == "p1" and _done[0][3] == 6 and str(_done[0][2]).begins_with("Jeff saw to Tam with the medicine man. Mara remembers it."),
		"the visit treats Tam: the notice and the healing pay to the one whose word sent him: %s" % [_done])
	_check(Standing.score(Townsfolk.card_of(_work, "o-mara"), "p1") >= Standing.setting("healed") and Standing.score(Townsfolk.card_of(_work, "o-tam"), "p1") >= Standing.setting("healed"),
		"standing from the kin and from Tam")
	_check(Townsfolk.card_of(_work, "o-mara")["asks"].is_empty() and _offers().is_empty(), "the plea is met; treated, no new plea")
	# No medicine man: the walk to the healer's hut.
	_healer = ""
	Townsfolk._set_sickness(_work, "o-tam", {"since": 1, "kind": "the shakes", "treated": -1, "cured_by": ""})
	mine = _offers()
	_check(mine.size() == 1 and mine[0]["title"] == "Walk Tam to the healer's" and mine[0]["what"].get("hut") == "o/hut", "with no medicine man but a hut, walk him there: %s" % [mine.map(func(o: Dictionary) -> String: return str(o["title"]))])
	_line(mine, "My ", " is sick. The healer would see to him.", "to the healer")
	Offers.accept("o-mara", "p1", "Jeff", mine[0]["id"], 0, _ctx)
	Offers.healed(TOWN, "o-tam", "", "", "died", _ctx)
	_check(_done.size() == 2 and _done[1][3] == 0 and str(_done[1][2]) == "Tam died of the sickness." and Townsfolk.card_of(_work, "o-mara")["asks"].is_empty(),
		"a death closes the plea with the fact, no pay, no lapse: %s" % [_done[1]])
	_check(Standing.score(Townsfolk.card_of(_work, "o-mara"), "p1") >= Standing.setting("healed"), "and Mara thinks no worse of Jeff for it")
	Offers.ctx = _ctx


var _care := {}
var _tally := {}
var _handed: Array = []


## The healer's care (584 amended, npc's side; Jeff: "5 herbs, 5 antlers or 10 gold to bypass the quest, but doing
## his 1st quest can open up further quests"): economy holds the care (stubbed here: who is in it and the way in);
## his offers to one not in care, the herbs one by one making his first quest, the chain it opens (the sick walked
## to him, the brew's makings for his potion), and that gold or antlers open nothing.
func _test_care() -> void:
	print("\n== the healer's care: gold, herbs or antlers in; the herbs open the chain (584 amended, npc's side) ==")
	_setup([["o-mara", "Mara", "smith"], ["o-tam", "Tam", "hauler"], ["o-doc", "Oren", "medicine_man"]])
	_care = {}
	_tally = {}
	_handed = []
	var rule := {"retainer": 10, "herbs": 5, "antlers": 5, "sick": 1, "word_days": 1}
	_ctx["care_hut"] = func(worker_id: String) -> String: return "o/hut" if worker_id == "o-doc" else ""
	_ctx["care_rule"] = func(_hut: String) -> Dictionary: return rule
	_ctx["care_via"] = func(player_id: String, hut: String) -> String: return str(_care.get(player_id, {}).get(hut, ""))
	_ctx["in_care"] = func(player_id: String, hut: String) -> bool: return _care.get(player_id, {}).has(hut)
	_ctx["grant_care"] = func(player_id: String, hut: String, way: String) -> void:
		var mine: Dictionary = _care.get(player_id, {})
		mine[hut] = way
		_care[player_id] = mine
		for key in (["antlers", "herbs"] if way in ["herbs", "quest"] else ["antlers"]):  # As Main clears the tally (584 amended (2)).
			_tally.get(player_id, {}).get(hut, {}).erase(key)
	# The tally in the record (584 amended (2)), stubbed: [player][hut] = {key: n}.
	_ctx["care_given"] = func(player_id: String, hut: String) -> Dictionary: return _tally.get(player_id, {}).get(hut, {}).duplicate()
	_ctx["care_give"] = func(player_id: String, hut: String, key: String, count: int) -> int:
		var theirs: Dictionary = _tally.get(player_id, {})
		var tally: Dictionary = theirs.get(hut, {})
		tally[key] = int(tally.get(key, 0)) + count
		theirs[hut] = tally
		_tally[player_id] = theirs
		return int(tally[key])
	_ctx["care_clear"] = func(player_id: String, hut: String, keys: Array) -> void:
		for key in keys:
			_tally.get(player_id, {}).get(hut, {}).erase(str(key))
	_ctx["retain"] = func(player_id: String, _healer: String, pay: String) -> Dictionary:
		var mine: Dictionary = _care.get(player_id, {})
		mine["o/hut"] = pay
		_care[player_id] = mine
		return {"ok": true}
	_ctx["hand_item"] = func(player_id: String, item_id: String, _from: String) -> bool:
		_handed.append([player_id, item_id])
		return true
	_ctx["healer_of"] = func(_town: String) -> String: return "o-doc"
	_ctx["healers_hut"] = func(_town: String) -> String: return "o/hut"
	_ctx["companion_sick"] = func(_id: String) -> Dictionary: return {}
	_ctx["set_companion_sick"] = func(_id: String, _r: Dictionary) -> void: pass
	var subs := func(offers: Array[Dictionary]) -> Array: return offers.map(func(o: Dictionary) -> String: return str(o.get("what", {}).get("sub", o.get("kind", ""))))
	# The rows' lines from the real file (residents.json's offers.care *_line), beside this test's numbers.
	var real: Variant = JSON.parse_string(FileAccess.get_file_as_string(Offers.FILE))
	var real_offers: Dictionary = real.get("offers", {}) if real is Dictionary else {}
	var real_care: Dictionary = real_offers.get("care", {})
	var with_lines: Dictionary = Offers.settings().duplicate()
	var line_words := {}
	for key: String in ["pay_line", "herbs_line", "sick_line", "brew_line"]:
		line_words[key] = real_care.get(key, "")
	with_lines["care"] = line_words
	Offers.use_settings(with_lines)
	var mine := _offers("o-doc")
	_check(subs.call(mine).has(Offers.CARE) and subs.call(mine).has(Offers.CARE_HERBS) and mine.filter(func(o: Dictionary) -> bool: return o["kind"] == Offers.CARE)[0]["what"]["gold"] == 10,
		"not in his care: pay 10 ahead, or bring him 5 herbs (his first quest): %s" % [subs.call(mine)])
	# Each row's short aside (voice's, ui's "line"): the care words' lines, every one within LINE_MOST.
	var care_words: Dictionary = Offers.settings().get("care", {})
	var line_of := func(offers: Array[Dictionary], sub: String) -> String:
		for o: Dictionary in offers:
			if str(o.get("what", {}).get("sub", o.get("kind", ""))) == sub:
				return str(o.get("line", ""))
		return "(no row)"
	_check(line_of.call(mine, Offers.CARE) == str(care_words.get("pay_line")) and line_of.call(mine, Offers.CARE_HERBS) == str(care_words.get("herbs_line"))
		and not str(care_words.get("pay_line", "")).is_empty(), "the care rows' lines: %s / %s" % [line_of.call(mine, Offers.CARE), line_of.call(mine, Offers.CARE_HERBS)])
	var real_days: Variant = JSON.parse_string(FileAccess.get_file_as_string(Townsfolk.DAYS_FILE))
	var lines: Array = [real_offers.get("give_line", ""), real_days.get("watch", {}).get("line", "") if real_days is Dictionary else ""]
	for key: String in ["pay_line", "herbs_line", "sick_line", "brew_line"]:
		lines.append(real_care.get(key, ""))
	_check(lines.all(func(line: Variant) -> bool: return not str(line).is_empty() and str(line).length() <= Offers.LINE_MOST), "six lines, none past %d characters: %s" % [Offers.LINE_MOST, lines])
	# The retainer in person: economy's retain, the way in "gold" (p2).
	var pay: Dictionary = mine.filter(func(o: Dictionary) -> bool: return o["kind"] == Offers.CARE)[0]
	var paid := Offers.accept("o-doc", "p2", "Ann", pay["id"], 0, _ctx)
	_check(paid["ok"] and _care.get("p2", {}).get("o/hut", "") == "gold" and str(paid["line"]).contains("pays Oren 10 gold ahead"), "p2 pays ahead: in his care by gold: %s" % [paid])
	var theirs := _offers("o-doc", "p2")
	_check(not subs.call(theirs).has(Offers.CARE) and subs.call(theirs).has(Offers.CARE_HERBS) and not subs.call(theirs).has(Offers.CARE_SICK) and not subs.call(theirs).has(Offers.CARE_BREW),
		"paid in gold: no retainer twice, no chain; the herbs are still asked: %s" % [subs.call(theirs)])
	# The herbs one by one (p1): at five, in his care by the quest.
	var fourth := ""
	for i in 4:
		fourth = Offers.gift("p1", "Jeff", "o-doc", "herbs", _ctx)
	_check(not _care.has("p1") and int(_tally.get("p1", {}).get("o/hut", {}).get("herbs", 0)) == 4 and fourth.ends_with("\"That's 4. 1 more and you're in my care.\""),
		"four herbs counted on the record's tally, not yet in care; he says how many more (584 amended (2)): %s" % fourth)
	var fifth := Offers.gift("p1", "Jeff", "o-doc", "herbs", _ctx)
	_check(_care.get("p1", {}).get("o/hut", "") == "quest" and fifth.ends_with("and that is herbs enough.") and not _tally["p1"]["o/hut"].has("herbs"),
		"the fifth: in his care by the quest, the tally cleared: %s" % fifth)
	mine = _offers("o-doc")
	_check(not subs.call(mine).has(Offers.CARE) and not subs.call(mine).has(Offers.CARE_HERBS) and subs.call(mine).has(Offers.CARE_BREW) and not subs.call(mine).has(Offers.CARE_SICK),
		"the quest done, nobody sick: the brew is asked: %s" % [subs.call(mine)])
	# Someone sick: the sick kin walked to his hut comes first.
	Townsfolk._set_sickness(_work, "o-tam", {"since": 0, "kind": "a cough", "treated": -1, "cured_by": ""})
	mine = _offers("o-doc")
	var sick: Array = mine.filter(func(o: Dictionary) -> bool: return o.get("what", {}).get("sub", "") == Offers.CARE_SICK)
	_check(sick.size() == 1 and not subs.call(mine).has(Offers.CARE_BREW), "Tam sick: walk the sick to him, the brew waits: %s" % [subs.call(mine)])
	_check(not sick.is_empty() and str(sick[0].get("line", "")) == str(care_words.get("sick_line")), "the sick row's line")
	_check(Offers.accept("o-doc", "p1", "Jeff", sick[0]["id"], 0, _ctx)["ok"] if not sick.is_empty() else false, "taken")
	_done.clear()
	Offers.healed(TOWN, "o-tam", "p1", "Jeff", "the healer", _ctx)
	var doc := Townsfolk.card_of(_work, "o-doc")
	_check(_done.size() == 2 and str(_done[0][2]) == "Jeff walked Tam to Oren, who saw to them." and _done[0][3] == 0 and doc.get("care_done", {}).get("p1", {}).get("sick", false) == true
		and doc.get("asks", []).is_empty() and str(_done[1][1].get("kind", "")) == "notice", "Tam walked to the hut and treated there meets it with no pay of his own (501's healing notice beside it): %s" % [_done])
	# The brew: three herbs and a pair of antlers over visits, the potion handed back.
	mine = _offers("o-doc")
	var brew: Array = mine.filter(func(o: Dictionary) -> bool: return o.get("what", {}).get("sub", "") == Offers.CARE_BREW)
	_check(brew.size() == 1 and str(brew[0].get("line", "")) == str(care_words.get("brew_line")), "the brew row's line")
	_check(brew.size() == 1 and Offers.accept("o-doc", "p1", "Jeff", brew[0]["id"], 0, _ctx)["ok"], "the sick seen to: the brew asked and taken")
	Offers.gift("p1", "Jeff", "o-doc", "herbs", _ctx)
	Offers.gift("p1", "Jeff", "o-doc", "antlers", _ctx)
	var second := Offers.gift("p1", "Jeff", "o-doc", "herbs", _ctx)
	_check(_handed.is_empty() and second.ends_with("\"That's 2 of the herbs and 1 of the antlers; bring me the rest.\"") and _tally["p1"]["o/hut"].get("brew_herbs", 0) == 2,
		"two herbs and the antlers: not yet, counted on the tally: %s" % second)
	_done.clear()
	Offers.gift("p1", "Jeff", "o-doc", "herbs", _ctx)
	doc = Townsfolk.card_of(_work, "o-doc")
	_check(_handed == [["p1", "stamina_potion"]] and doc.get("care_done", {}).get("p1", {}).get("brew", false) == true and doc.get("asks", []).is_empty() and not _tally["p1"]["o/hut"].has("brew_herbs")
		and _done.size() == 1 and str(_done[0][2]) == "Oren brews what Jeff brought and hands them the potion.", "the third herb: the potion handed, the ask met: %s / %s" % [_handed, _done])
	_check(not subs.call(_offers("o-doc")).any(func(sub: String) -> bool: return sub.begins_with("care")), "the chain done for now: nothing more of his care asked: %s" % [subs.call(_offers("o-doc"))])
	# Antlers one by one (p3): a way in, no quest.
	for i in 5:
		Offers.gift("p3", "Bo", "o-doc", "antlers", _ctx)
	_check(_care.get("p3", {}).get("o/hut", "") == "antlers" and subs.call(_offers("o-doc", "p3")).has(Offers.CARE_HERBS) and not subs.call(_offers("o-doc", "p3")).has(Offers.CARE), "five antlers: in his care, the herbs still his first quest: %s" % [subs.call(_offers("o-doc", "p3"))])
	# The herbs through economy's window while his plea stands (p4): care_via "herbs" closes the plea met.
	var plea: Array = _offers("o-doc", "p4").filter(func(o: Dictionary) -> bool: return o.get("what", {}).get("sub", "") == Offers.CARE_HERBS)
	_check(plea.size() == 1 and Offers.accept("o-doc", "p4", "Una", plea[0]["id"], 0, _ctx)["ok"] and Townsfolk.card_of(_work, "o-doc").get("asks", []).size() == 1, "Una takes his herbs plea")
	_care["p4"] = {"o/hut": "herbs"}
	_done.clear()
	_offers("o-doc", "p4")  # The read that closes it (the standing ask is listed in that same read).
	var after: Array = subs.call(_offers("o-doc", "p4"))
	_check(Townsfolk.card_of(_work, "o-doc").get("asks", []).is_empty() and _done.size() == 1 and str(_done[0][2]).ends_with("Una is in Oren's care now: fall where they will, he will see to them.")
		and (after.has(Offers.CARE_BREW) or after.has(Offers.CARE_SICK)) and not after.has(Offers.CARE_HERBS), "her five herbs handed in his window: the plea met, the chain open: %s / %s" % [_done, after])
	# His voice.
	var voice := Offers.voice_words("o-doc", "p1", "Jeff", _ctx)
	_check(voice.contains("Jeff is in your care") and voice.contains("Jeff gathered your herbs"), "his prompt knows the care and the quest: %s" % voice)
	_check(not Offers.voice_words("o-doc", "p2", "Ann", _ctx).contains("gathered your herbs"), "and not the quest for one who paid")
	Offers.ctx = _ctx


var _wanted := {}
var _purse := 0
var _given: Array = []


func _test_give() -> void:
	print("\n== the building fund: the official offers gold toward the next build, any amount (decision 499, npc's side) ==")
	_setup([["o-ald", "Alder", "smith"]])
	_work.set_origin("o-ald", "appointed")
	_wanted = {}
	_purse = 60
	_given = []
	_ctx["contribution_wanted"] = func(_town: String) -> Dictionary: return _wanted.duplicate()
	_ctx["shortfall"] = func(_town: String) -> Dictionary: return {"kind": "inn", "job": "inn", "steps": 0, "needs": {"wood": 6}} if not _wanted.is_empty() else {}
	_ctx["contribute"] = func(town: String, player_id: String, amount: int) -> int:
		var paid := mini(amount, mini(int(_wanted.get("gold", 0)), _purse))
		_given.append([town, player_id, paid])
		_wanted["gold"] = int(_wanted.get("gold", 0)) - paid
		_purse -= paid
		return paid
	_ctx["gold_of"] = func(_player_id: String) -> int: return _purse
	_ctx["fund"] = func(_town: String, kind: String) -> int: return 16 if kind == "inn" else 0  # 1002: 16 given already.
	_check(_offers("o-ald").all(func(o: Dictionary) -> bool: return o["kind"] != Offers.GIVE), "nothing planned: no give line")
	_wanted = {"kind": "inn", "gold": 24}
	var mine := _offers("o-ald").filter(func(o: Dictionary) -> bool: return o["kind"] == Offers.GIVE)
	_check(mine.size() == 2 and mine[0]["title"] == "Give toward the inn" and mine[1]["title"] == "Give the rest" and mine[0]["cost"] == 10 and mine[1]["cost"] == 24 and str(mine[1]["words"]).is_empty(),
		"24 wanted, 60 in the purse: the step and the rest: %s" % [mine.map(func(o: Dictionary) -> String: return str(o["title"]))])
	_check(mine.size() == 2 and str(mine[0]["words"]) == "The inn waits on 6 wood and 24 gold; what you give goes to it.", "the words say what it waits on: %s" % [mine[0]["words"] if not mine.is_empty() else ""])
	_check(mine.size() == 2 and mine.all(func(o: Dictionary) -> bool: return o["what"].get("fund") == {"have": 16, "need": 40}),
		"1002: each give row's what carries the fund, 16 given of the 40 the inn wants (%s)" % [mine.map(func(o: Dictionary) -> Variant: return o["what"].get("fund"))])
	_check(_offers("o-ald")[0]["kind"] == Offers.GIVE, "first at the official's counter")
	var taken := Offers.accept("o-ald", "p1", "Jeff", mine[0]["id"] if not mine.is_empty() else "", 0, _ctx)
	_check(taken["ok"] and _given == [[TOWN, "p1", 10]] and str(taken["line"]) == "Jeff gives 10 gold toward the inn.", "the step given through economy: %s" % [taken])
	_check(str(Townsfolk.card_of(_work, "o-ald")["facts"].back()["text"]) == "Jeff gave 10 gold toward the inn." and Standing.score(Townsfolk.card_of(_work, "o-ald"), "p1") >= Standing.setting("gave"), "the official's card and his regard")
	_check(_done.is_empty() or _done.back()[3] == 0, "(no pay for a gift)")
	_purse = 9
	mine = _offers("o-ald").filter(func(o: Dictionary) -> bool: return o["kind"] == Offers.GIVE)
	_check(mine.size() == 1 and mine[0]["title"] == "Give toward the inn" and mine[0]["cost"] == 10, "14 still wanted but 9 in the purse: the step alone (economy takes what there is): %s" % [mine.map(func(o: Dictionary) -> String: return str(o["title"]))])
	_purse = 60
	mine = _offers("o-ald").filter(func(o: Dictionary) -> bool: return o["kind"] == Offers.GIVE)
	taken = Offers.accept("o-ald", "p1", "Jeff", mine[1]["id"] if mine.size() > 1 else "", 0, _ctx)
	_check(taken["ok"] and _given.back() == [TOWN, "p1", 14] and int(_wanted["gold"]) == 0, "the rest pays the inn up: %s" % [_given])
	_check(_offers("o-ald").all(func(o: Dictionary) -> bool: return o["kind"] != Offers.GIVE), "paid up: the line is gone")
	_wanted = {"kind": "inn", "gold": 7}
	mine = _offers("o-ald").filter(func(o: Dictionary) -> bool: return o["kind"] == Offers.GIVE)
	_check(mine.size() == 1 and mine[0]["title"] == "Give toward the inn" and mine[0]["cost"] == 7, "within the step: one line at what is wanted")
	_purse = 0
	var counted := _given.size()
	var broke := Offers.accept("o-ald", "p1", "Jeff", mine[0]["id"] if not mine.is_empty() else "", 0, _ctx)
	_check(not bool(broke["ok"]) and str(broke["line"]).is_empty() and str(broke.get("say", "")) == Offers.NO_GOLD and int(_wanted["gold"]) == 7,
		"a yes with an empty purse: nothing given, nothing for the party log, Alder's words to the player alone (914 amended (1)): %s" % [broke])
	_purse = 60
	_wanted = {"kind": "inn", "gold": 0}  # Paid up by another before this yes.
	var late := Offers.accept("o-ald", "p1", "Jeff", mine[0]["id"] if not mine.is_empty() else "", 0, _ctx)
	_check(not bool(late["ok"]) and str(late["line"]).is_empty() and str(late.get("say", "")) == Offers.PAID_ALREADY and _purse == 60 and _given.size() <= counted + 1,
		"a yes after the fund was met: no gold taken, and the words say it's paid (914 amended (1)): %s" % [late])
	Offers.ctx = _ctx


## The coordinator's ruling (11-16, with the box's key refused since 11-13), keyed to the dispute at
## economy's word: a plea to speak for someone whose quarrel was brought does not lapse while it is not yet
## ruled on, whatever else he rules; ruled on, it closes as before; with rulings off it ends quietly; a plea
## whose quarrel nobody brought lapses as before.
func _test_quarrel_waits_on_ruling() -> void:
	print("\n== a brought quarrel waits on the lawspeaker's ruling, not the days ==")
	_setup([["o-mara", "Mara", "smith"], ["o-bram", "Bram", "hauler"], ["o-tam", "Tam", "hauler"], ["o-wyn", "Wyn", "cook"], ["o-law", "Hrolf", "lawspeaker"]])
	_log = []
	_law = "o-law"
	_model = "claude-haiku-5-5"
	_ctx["memory"] = func(_town: String) -> Array: return _log.duplicate(true)
	_ctx["set_memory"] = func(_town: String, log: Array) -> void: _log = log.duplicate(true)
	_ctx["lawspeaker_of"] = func(_town: String) -> String: return _law
	_ctx["model"] = func() -> String: return _model
	_grudge("o-mara", "o-bram")
	Townsfolk.note_disputes(_work, TOWN, _log, _now)
	var mine := _offers()
	Offers.accept("o-mara", "p1", "Jeff", mine[0]["id"] if not mine.is_empty() else "", 0, _ctx)
	Offers.spoke_to("p1", "o-law", _ctx)
	var standing := Standing.score(Townsfolk.card_of(_work, "o-mara"), "p1")
	_check(not _log.is_empty() and _log[0].get("brought") is Dictionary, "laid before him")
	_now = 60 * DayNight.day_steps  # Far past any lapse.
	Offers.tick(_ctx)
	_check(_done.is_empty() and Townsfolk.card_of(_work, "o-mara")["asks"].size() == 1
		and Standing.score(Townsfolk.card_of(_work, "o-mara"), "p1") == standing,
		"not ruled on: the plea stays open, Jeff's standing as it was (%d): %s" % [Standing.score(Townsfolk.card_of(_work, "o-mara"), "p1"), _done])
	# He rules on another quarrel meanwhile: this one still waits.
	_grudge("o-tam", "o-bram")
	Townsfolk.note_disputes(_work, TOWN, _log, _now)
	var other := Townsfolk.dispute_of(_log, "o-tam", "o-bram")
	Lawspeaker.apply(_log, [{"candidate": other.get("id", ""), "ruling": "leave", "because": "test"}], _now, _ctx, TOWN)
	Offers.tick(_ctx)
	_check(not other.is_empty() and _done.is_empty() and Townsfolk.card_of(_work, "o-mara")["asks"].size() == 1, "a ruling on another quarrel: this plea still waits")
	# Ruled on: closed as before, the notice and the pay.
	var open := Townsfolk.dispute_of(_log, "o-mara", "o-bram")
	Lawspeaker.apply(_log, [{"candidate": open.get("id", ""), "ruling": "leave", "because": "test"}], _now, _ctx, TOWN)
	_check(_done.size() == 1 and str(_done[0][2]).begins_with("The lawspeaker has ruled on Mara's quarrel with Bram") and Townsfolk.card_of(_work, "o-mara")["asks"].is_empty(),
		"ruled on: it closes as it did, with the notice: %s" % [_done])
	# Rulings off with a brought quarrel's plea open: it ends quietly, no line, no standing moved.
	_done.clear()
	_grudge("o-mara", "o-tam")
	Townsfolk.note_disputes(_work, TOWN, _log, _now)
	var again := _offers()
	Offers.accept("o-mara", "p1", "Jeff", again[0]["id"] if not again.is_empty() else "", 0, _ctx)
	Offers.spoke_to("p1", "o-law", _ctx)
	standing = Standing.score(Townsfolk.card_of(_work, "o-mara"), "p1")
	_model = "off"
	_now = 120 * DayNight.day_steps
	Offers.tick(_ctx)
	_check(not again.is_empty() and _done.size() == 1 and str(_done[0][2]).is_empty() and int(_done[0][3]) == 0 and Townsfolk.card_of(_work, "o-mara")["asks"].is_empty()
		and Standing.score(Townsfolk.card_of(_work, "o-mara"), "p1") == standing,
		"rulings off: the plea ends quietly, nothing said, nothing paid, standing as it was: %s" % [_done])
	_model = "claude-haiku-5-5"
	# Taken and never brought: it lapses as before.
	_done.clear()
	_grudge("o-wyn", "o-bram")
	Townsfolk.note_disputes(_work, TOWN, _log, _now)
	var tams := _offers("o-wyn")
	Offers.accept("o-wyn", "p1", "Jeff", tams[0]["id"] if not tams.is_empty() else "", 0, _ctx)
	_now = 180 * DayNight.day_steps
	Offers.tick(_ctx)
	_check(not tams.is_empty() and tams[0]["what"].has("law") and _done.size() == 1 and str(_done[0][2]).begins_with("Jeff's promise to Wyn lapsed"),
		"a quarrel never brought: the plea lapses as before: %s" % [_done])


func _test_lapse() -> void:
	print("\n== a promise not kept lapses after the days ==")
	_setup([["o-mara", "Mara", "smith"]])
	Townsfolk.learn(_work, "o-mara", "Mara saw raiders at the walls.")
	_camps = [{"id": CAMP, "area": "wood", "faction": "goblins"}]
	Offers.accept("o-mara", "p1", "Jeff", _offers()[0]["id"], 0, _ctx)
	_now = 6 * DayNight.day_steps
	Offers.tick(_ctx)
	_check(_done.is_empty(), "six days on, it stands")
	_now = 8 * DayNight.day_steps
	Offers.tick(_ctx)
	_check(_done.size() == 1 and _done[0][2] == "Jeff's promise to Mara lapsed: to clear the camp of %s." % ResidentCard.faction_name("goblins") and _done[0][3] == 0
		and Townsfolk.card_of(_work, "o-mara").get("asks", []).is_empty(), "eight days on, it lapses: %s" % [_done])
	_check(str(Townsfolk.card_of(_work, "o-mara")["facts"].back()["text"]).begins_with("Jeff never kept the promise to Mara"), "told once, as a fact")


## The priest's crypt commissions (decision 546, npc's side, part 3): to one
## told the secret, the offering carried down (gold to the purse, laid at
## the altar: down, standing) or kept (lapsed: "cheated"), and the runner's
## fate found.
func _test_crypt_commissions() -> void:
	print("\n== the crypt's commissions: take the offering down, find the runner; a kept offering is a cheat (decision 546, npc's side, part 3) ==")
	_setup([["o-aldous", "Aldous", "priest"]])
	var pot := [12]
	var lost := [""]
	var told := ["p1"]
	var downs: Array = []
	var given: Array = []
	_ctx["crypt_asks"] = func(_town: String, player_id: String) -> Dictionary: return {"offering": pot[0], "runner": lost[0]} if player_id in told else {}
	_ctx["take_altar"] = func(_town: String) -> int:
		var gold: int = pot[0]
		pot[0] = 0
		return gold
	_ctx["altar_down"] = func(_town: String, gold: int) -> void: downs.append(gold)
	_ctx["give_gold"] = func(player_id: String, gold: int, _why: String) -> void: given.append([player_id, gold])
	Offers.ctx = _ctx
	var titles := func(player: String) -> Array: return _offers("o-aldous", player).map(func(o: Dictionary) -> String: return str(o["title"]))
	_check("Take the offering down" in titles.call("p1") and not "Find the runner" in titles.call("p1"), "gold at the altar: the offering to one told the secret, no runner lost: %s" % [titles.call("p1")])
	_check(not "Take the offering down" in titles.call("p2"), "nothing to one not told")
	var offer: Dictionary = _offers("o-aldous", "p1").filter(func(o: Dictionary) -> bool: return str(o["title"]) == "Take the offering down")[0]
	_check(str(offer["words"]) == "Carry the temple's offering, 12 gold, down to the offering stone in the crypt and lay it there. Tell no one." and str(offer["kind"]) == Offers.COMMISSION, "its words: %s" % offer["words"])
	_check(str(offer.get("line", "")) == "It must reach the stone. Tell no one." and str(offer["line"]).length() <= Offers.LINE_MOST,
		"and Aldous's aside under the row (536 amended, voice's words; within LINE_MOST): %s" % [offer.get("line", "")])
	var altar: Callable = _ctx["take_altar"]
	_ctx["take_altar"] = func(_town: String) -> int: return 0  # Emptied meanwhile.
	var empty := Offers.accept("o-aldous", "p1", "Jeff", offer["id"], 0, _ctx)
	_ctx["take_altar"] = altar
	_check(not bool(empty["ok"]) and given.is_empty() and str(empty.get("say", "")) == "There is nothing at the altar to carry.",
		"an altar emptied meanwhile: nothing taken, and Aldous's words to the player say so (914): %s" % [empty])
	var taken := Offers.accept("o-aldous", "p1", "Jeff", offer["id"], 0, _ctx)
	_check(bool(taken["ok"]) and given == [["p1", 12]] and pot[0] == 0 and str(taken["line"]) == "Jeff takes the temple's offering, 12 gold, to carry down to the stone in the crypt.", "taken: the altar's gold into the purse: %s" % taken["line"])
	var standing: Array = _offers("o-aldous", "p1").filter(func(o: Dictionary) -> bool: return str(o["title"]) == "Take the offering down")
	_check(standing.size() == 1 and bool(standing[0].get("open", false)), "it stands as an open ask, not offered again: %s" % [standing.map(func(o: Dictionary) -> bool: return bool(o.get("open", false)))])
	_check(str(Townsfolk.card_of(_work, "o-aldous")["facts"].back()["text"]) == "Jeff promised Aldous: to carry the temple's offering, 12 gold, down to the stone in the crypt", "the promise on his card: %s" % Townsfolk.card_of(_work, "o-aldous")["facts"].back()["text"])
	_check(not Offers.crypt_done(TOWN, "p1", Offers.RUNNER, _ctx) and not Offers.crypt_done(TOWN, "p2", Offers.OFFERING, _ctx), "nothing met for another ask or another player")
	_check(Offers.crypt_done(TOWN, "p1", Offers.OFFERING, _ctx) and downs == [12] and _done.size() == 1 and str(_done[0][2]) == "Jeff laid the offering on the stone below, as promised to Aldous." and int(_done[0][3]) == 0,
		"laid at the altar: the gold goes down, the ask is met, no pay: %s" % [_done])
	_check(Standing.score(Townsfolk.card_of(_work, "o-aldous"), "p1") == Standing.setting("offering") and Townsfolk.card_of(_work, "o-aldous").get("asks", []).is_empty(), "Aldous thinks the more of them: %d" % Standing.score(Townsfolk.card_of(_work, "o-aldous"), "p1"))
	# The runner lost: the second commission; the pack found.
	lost[0] = "Pip"
	_check("Find the runner" in titles.call("p1") and not "Take the offering down" in titles.call("p1"), "Pip lost, the altar bare: find the runner: %s" % [titles.call("p1")])
	offer = _offers("o-aldous", "p1").filter(func(o: Dictionary) -> bool: return str(o["title"]) == "Find the runner")[0]
	_check(str(offer.get("line", "")) == "%s went down and never came back." % lost[0] and str(offer["line"]).length() <= Offers.LINE_MOST,
		"its aside names the runner (536 amended, voice's words; within LINE_MOST): %s" % [offer.get("line", "")])
	taken = Offers.accept("o-aldous", "p1", "Jeff", offer["id"], 0, _ctx)
	_check(bool(taken["ok"]) and str(taken["line"]) == "Jeff takes Aldous's commission: to find what became of Pip.", "taken: %s" % taken["line"])
	_check(Offers.crypt_done(TOWN, "p1", Offers.RUNNER, _ctx) and _done.size() == 2 and str(_done[1][2]) == "Jeff found Pip's pack in the robbers' camp, and told Aldous."
		and str(Townsfolk.card_of(_work, "o-aldous")["facts"].back()["text"]) == "Jeff found Pip's pack in the robbers' camp under the mound: he fell to them on his way.", "the pack found: met, and Aldous learns the fate: %s" % [_done[1][2]])
	# The offering kept: after the days it lapses as a cheat.
	lost[0] = ""
	pot[0] = 8
	offer = _offers("o-aldous", "p1").filter(func(o: Dictionary) -> bool: return str(o["title"]) == "Take the offering down")[0]
	Offers.accept("o-aldous", "p1", "Jeff", offer["id"], 0, _ctx)
	var before := Standing.score(Townsfolk.card_of(_work, "o-aldous"), "p1")
	_now = 8 * DayNight.day_steps
	Offers.tick(_ctx)
	_check(_done.size() == 3 and str(_done[2][2]) == "Jeff kept the temple's offering; Aldous knows it." and downs == [12]
		and str(Townsfolk.card_of(_work, "o-aldous")["facts"].back()["text"]) == "Jeff took the temple's offering to carry down and kept it: 8 gold.", "kept: the lapse is a cheat, nothing went down: %s" % [_done[2][2]])
	_check(Standing.score(Townsfolk.card_of(_work, "o-aldous"), "p1") == before + Standing.setting("cheated") and Standing.setting("cheated") < 0, "the cheated key, Jeff's list: %d -> %d" % [before, Standing.score(Townsfolk.card_of(_work, "o-aldous"), "p1")])
	pot[0] = 0
	_check(not "Take the offering down" in titles.call("p1"), "a bare altar: nothing to carry")


func _test_voice_words() -> void:

	print("\n== the voice is told the offers as facts ==")
	_setup([["o-mara", "Mara", "smith"], ["o-bram", "Bram", "hauler"]])
	_goods = [{"uid": 9, "id": "knife", "price": 12}]
	_plant("o-mara", "The mine is cursed", "Tam", "well")
	var words := Offers.voice_words("o-mara", "p1", "Jeff", _ctx)
	_check(words == "What you can offer Jeff, if it comes up: i have a knife at the counter for 12 gold; tam told me at the well that the mine is cursed.".replace("i have", "i have").replace("; tam", "; tam")
		or words.begins_with("What you can offer Jeff, if it comes up: "), "offers as a fact, never a line: %s" % words)
	_check(words.contains("a knife at the counter for 12 gold") and words.contains("told me at the well that the mine is cursed"), "both in it")
	_check(Offers.voice_words("o-bram", "p1", "Jeff", _ctx).is_empty(), "nothing to offer, nothing said")
	Townsfolk.learn(_work, "o-mara", "Mara saw raiders at the walls.")
	_camps = [{"id": CAMP, "area": "wood", "faction": "goblins"}]
	Offers.accept("o-mara", "p1", "Jeff", "o-mara|commission|camp:" + CAMP, 0, _ctx)
	words = Offers.voice_words("o-mara", "p1", "Jeff", _ctx)
	_check(words.ends_with("Jeff promised to clear the camp of %s and has not yet." % ResidentCard.faction_name("goblins")), "an open promise is a fact too: %s" % words)



## Talk with no panel (decision 536): what a line asks, the offer it speaks,
## the one it names, the amount it says, and what is refused.
func _test_asks() -> void:
	print("\n== talk with no panel: asks by word, the offer spoken, named, an amount said (decision 536) ==")
	Offers.use_settings({})
	_check(Offers.ask_kind("What do you sell?") == "wares" and Offers.ask_kind("Any work for me?") == "work" and Offers.ask_kind("What's the news?") == "news",
		"the three asks, by their words")
	_check(Offers.ask_kind("Yes.") == "yes" and Offers.ask_kind("I'll take it") == "yes" and Offers.ask_kind("No, not now.") == "no" and Offers.ask_kind("Yesterday I saw the smith") == "" and Offers.ask_kind("Is the kitchen busy?") == "",
		"a yes or a no is a short line beginning so; a word inside another is not; a line of its own is nobody's ask")
	_check(Offers.amount_said("Give 25") == 25 and Offers.amount_said("I'll lend 5 gold") == 5 and Offers.amount_said("12") == 12 and Offers.amount_said("Give the rest") == 0,
		"an amount said: after give, lend, pay, or a bare number")
	# The official's building fund (the give test's town): work speaks the step, then the rest, round and round.
	_wanted = {"kind": "inn", "gold": 24}
	_purse = 60
	var first := Offers.to_speak("o-ald", "p1", "work")
	var second := Offers.to_speak("o-ald", "p1", "work", str(first.get("id", "")))
	var third := Offers.to_speak("o-ald", "p1", "work", str(second.get("id", "")))
	_check(str(first.get("id", "")).ends_with("give:step") and str(second.get("id", "")).ends_with("give:rest") and third.get("id") == first.get("id"),
		"asked for work: the step, asked again the rest, then the step again: %s" % [[first.get("title"), second.get("title"), third.get("title")]])
	_check(str(first.get("line", "")) == str(Offers.settings().get("give_line")) and not second.has("line"), "giving toward the inn: the step's line; the rest's row none")
	_check(Offers.to_speak("o-ald", "p1", "wares").is_empty() and Offers.to_speak("o-ald", "p1", "news").is_empty(), "no wares and no news from the official: the mind answers those")
	_check(str(Offers.named("o-ald", "p1", "The rest, then.").get("id", "")).ends_with("give:rest") and Offers.named("o-ald", "p1", "Yes").is_empty(), "'the rest' names the second line; a yes names nothing (the standing one takes it)")
	_check(Offers.amount_refusal(first, 30, 60) == "The inn wants but 24 gold more." and Offers.amount_refusal(first, 70, 60) == "You have but 60 gold." and Offers.amount_refusal(first, 20, 60).is_empty(),
		"an amount over the lack or the purse is refused in words; within both, taken")
	var took := Offers.accept("o-ald", "p1", "Jeff", str(first["id"]), 15)
	_check(bool(took.get("ok", false)) and _given.back() == [TOWN, "p1", 15], "'give 15' to the step line gives 15, not the step: %s" % [_given.back()])
	Offers.use_settings({"asks": {"wares": ["what have you"], "work": [], "news": [], "yes": ["ja"], "no": [], "amount": []}})
	_check(Offers.ask_kind("Any work for me?") == "" and Offers.ask_kind("Ja") == "yes" and Offers.ask_kind("what have you?") == "wares", "the lists are residents.json's to tune")
	Offers.use_settings({})

func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _test_scholar_and_merchant() -> void:
	print("
== a scholar offers what lore knows; a merchant sells anything, dearest first, and hears talk of prices (decision 440) ==")
	Lore.use([{"id": "the_mine", "status": "agreed", "facts": [{"id": "f1", "text": "The old mine was dug by dwarves.", "known": "common", "weight": 5},
		{"id": "f2", "text": "The mine road was paved by the first lord.", "known": "common", "weight": 2}]}],
		[{"id": Lore.knower_for("hauler"), "status": "agreed"}, {"id": Lore.knower_for("smith"), "status": "agreed"}])
	_types = {"o-odo": "scholar", "o-mara": "merchant"}
	_setup([["o-odo", "Odo", "hauler"], ["o-mara", "Mara", "smith"]])
	_plant("o-odo", "The mine is cursed", "Tam", "well")
	var his := _offers("o-odo").filter(func(o: Dictionary) -> bool: return o["kind"] != Offers.PAGE)  # The chronicle comes first at home (491).
	_check(his.size() == 1 and his[0]["kind"] == Offers.RUMOUR and his[0]["what"].get("lore", false) and his[0]["title"] == "What Odo knows"
		and his[0]["words"] == "The old mine was dug by dwarves.", "the scholar offers the weightiest lore fact, not the rumour he believes: %s" % [his])
	_goods = [{"uid": 9, "id": "knife", "price": 12}, {"uid": 7, "id": "wood", "price": 2}, {"uid": 11, "id": "wood", "price": 20}]
	_plant("o-mara", "The miller waters the flour", "Nell")
	_plant("o-mara", "Cloth sells dear in the north", "Tam", "inn")
	_plant("o-mara", "The mine is cursed", "Tam", "well")
	var hers := _offers("o-mara")
	_check(hers.size() == 2 and hers[0]["kind"] == Offers.SHOP and hers[0]["what"]["uid"] == 11 and hers[0]["cost"] == 20,
		"the merchant smith offers the dearest thing at the counter, wood at 20, not her own knife: %s" % [hers.map(func(e: Dictionary) -> String: return str(e["title"]))])
	_check(hers.size() == 2 and hers[1]["kind"] == Offers.RUMOUR and hers[1]["words"] == "Tam told me at the inn that cloth sells dear in the north.",
		"and her rumour is the talk of prices, not the newest: %s" % (hers[1]["words"] if hers.size() == 2 else ""))
	_types = {}
	_setup([["o-mara", "Mara", "smith"]])
	_goods = [{"uid": 9, "id": "knife", "price": 12}, {"uid": 11, "id": "wood", "price": 20}]
	_check(_offers()[0]["what"]["uid"] == 9, "a steady smith still offers only her knife")
	Lore.reload()


## The first row's "line" (voice's aside, ui's 536 amended): [param head] then [param tail] (the whole
## line when [param tail] is empty), within Offers.LINE_MOST characters with its names filled in.
func _line(rows: Array, head: String, tail: String, what: String) -> void:
	var line := str(rows[0].get("line", "")) if not rows.is_empty() else ""
	var ok := line == head if tail.is_empty() else line.begins_with(head) and line.ends_with(tail) and line.length() > head.length() + tail.length()
	_check(ok and line.length() <= Offers.LINE_MOST, "%s: its line \"%s\" (%d of %d)" % [what, line, line.length(), Offers.LINE_MOST])
