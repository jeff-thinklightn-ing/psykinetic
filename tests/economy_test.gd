extends Node
## Prices, players' gold and trade with the town (Economy, decision 280).
## First on a clock of its own with a test catalog and rules: what things
## are worth (a catalog value, what they are made of and the work in them, a
## yield); dearer when the town is short, cheaper with plenty; a purchase
## paid from the player's gold, the sale tax to the treasury and the rest to
## the resident who made it; the town buying only what it is short of, at
## half its price less the buy tax, and never below its gold floor; gold
## never taken but by buying; a restart keeps it. Then in a test town (made
## in code) with a shop counter: the panel shows the goods and the gold, the
## host buys a bandaging kit into the pack, sells a sack of ore by putting
## it in the counter, and is told why the town won't take a coin purse.
## Run it with tests/run.ps1 or tests/run.sh. Prints PASS/FAIL per assertion
## and quits with exit code 1 if any assertion failed, 0 otherwise.

const TOWN := "ec/store"
const CATALOG := {
	"sword": {"id": "sword", "tags": ["weapon"], "made": {"by": "smith", "from": {"ore": 3, "wood": 1}, "steps": 3000}},
	"crown": {"id": "crown", "tags": ["goods"], "value": 40},
	"ore_sack": {"id": "ore_sack", "tags": ["resource"], "yield": {"ore": 5}},
	"coin_purse": {"id": "coin_purse", "tags": ["resource"], "yield": {"gold": 10}},
}
const RULES := {
	"window": 6000, "tier_hold": 2, "starve_after": 3,
	"comfort": {"gold": 50, "ore": 20, "wood": 5, "cloth": 2, "food": 4},
	"wants": {"weapon": 2},
	"tiers": {}, "work_up": {}, "busy": {"quiet_below": 0, "busy_from": 100000},
	"tax": {"sale": 0.2, "buy": 0.1},
	"gold_floor": 20,
	"value": {"gold": 1, "food": 1, "wood": 1, "ore": 2, "cloth": 3},
	"labour": 1,
	"trade": {"buy_ratio": 0.5, "min_factor": 0.5, "max_factor": 2.0},
}

const ZONE := "ec_town"
const STORE := "ec_town/store"

var _failures := 0
var _now := 0
var _main: Node


func _ready() -> void:
	World.set_process(false)
	_test_prices()
	_test_buying()
	_test_selling()
	_test_pick_not_weapon()
	_test_counter_raws()
	_test_trusted_prices()
	_test_barter()
	_test_vendor()
	_test_workings_wanted()
	_test_camp_traders()
	var bank_boar_was := Wanderers.BANK_BOAR
	Wanderers.BANK_BOAR = false  # 805's rows, the flag off (983's own rows, _test_bank_boar, test it on).
	_test_upkeep()
	_test_ponds()
	Wanderers.BANK_BOAR = bank_boar_was
	_test_bank_boar()
	_test_maker_barter()
	_test_barrow_charges()
	_test_robbers_band()
	_test_restart()
	_test_give_gold()
	_test_print_names()
	await _test_in_town()
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _fresh() -> Economy:
	_now = 0
	var clock := func() -> int: return _now
	var book := ItemBook.new(clock)
	var stock := Stockpile.new({}, clock, book)
	stock.deposit(TOWN, "gold", 100, "test")
	var work := Production.new({}, stock, null, clock, RULES, func() -> Dictionary: return CATALOG)
	work.add_worker("bram", "Bram", ["smith"], TOWN, "rescued:bram")
	return Economy.new({}, stock, work, clock, RULES, func() -> Dictionary: return CATALOG)


func _shop_sword(economy: Economy) -> int:
	var uid := economy.stockpile.book.mint("sword", "made", "Bram at the forge")
	economy.stockpile.stock_shop(TOWN, uid, "Bram", "bram")
	return uid


func _test_prices() -> void:
	print("\n== what things are worth, and the town's need ==")
	var economy := _fresh()
	_check(economy.value_of("sword") == 12, "a sword: 3 ore (6) and a wood (1) and 3000 steps of work (5): 12 (%d)" % economy.value_of("sword"))
	_check(economy.value_of("crown") == 40 and economy.value_of("ore_sack") == 10 and economy.value_of("nothing") == 1,
		"a catalog value stands; a sack of 5 ore is worth 10; an unknown thing 1")
	_check(economy.price("ec/store", "sword") == 24, "no swords at all, 2 wanted: twice its value, 24 (%d)" % economy.price(TOWN, "sword"))
	_shop_sword(economy)
	_check(economy.price(TOWN, "sword") == 18, "one of two: half short, 18 (%d)" % economy.price(TOWN, "sword"))
	_shop_sword(economy)
	_check(economy.price(TOWN, "sword") == 12, "two of two: its value, 12")
	_shop_sword(economy)
	_shop_sword(economy)
	_check(economy.price(TOWN, "sword") == 6, "four, twice what it wants: half, 6 (%d)" % economy.price(TOWN, "sword"))
	_check(economy.price(TOWN, "crown") == 20, "a crown the town doesn't want: half its value, 20")
	_check(economy.price(TOWN, "ore_sack") == 20 and economy.price(TOWN, "ore_sack", Economy.BUY) == 10,
		"no ore, 20 wanted: a sack sells at 20, the town pays 10 before tax")


func _test_buying() -> void:
	print("\n== a player buys from the shop ==")
	var economy := _fresh()
	var uid := _shop_sword(economy)
	var deal := economy.buy("p1", TOWN, uid)
	_check(not deal["ok"] and economy.stockpile.shop(TOWN).has(uid), "no gold: refused, the sword stays (%s)" % [deal])
	_check(economy.add_gold("p1", 50, "purse") == 50, "a purse opened: 50 gold")
	_now = 700
	deal = economy.buy("p1", TOWN, uid)
	_check(deal["ok"] and deal["price"] == 18 and economy.gold("p1") == 32, "bought at 18: 32 left (%s, %d)" % [deal, economy.gold("p1")])
	_check(economy.materials("sword") == 7 and economy.stockpile.count(TOWN, "gold") == 109 and int(economy.production.worker("bram")["purse"]) == 9,
		"its materials (7: 3 ore, a wood) and the sale tax on the rest (2) to the treasury, 9 to Bram who made it (decision 353 amended; %d, %s)" % [economy.stockpile.count(TOWN, "gold"), economy.production.worker("bram")])
	_check(not economy.stockpile.shop(TOWN).has(uid) and economy.stockpile.book.at_of(uid) == ""
		and economy.stockpile.book.history(uid)["events"].any(func(event: Dictionary) -> bool: return event["kind"] == "bought"),
		"out of the shop, held by nothing until put somewhere, its history says bought")
	_check(economy.production.signals_of(TOWN, CATALOG)["sold"] == {"sword": 1}, "the town notes the sale (its workshops work it up)")
	_check(not economy.buy("p1", TOWN, uid)["ok"], "it can't be bought twice")
	var bought := economy.stockpile.book.mint("crown", "found", "test")
	economy.stockpile.stock_shop(TOWN, bought, "sold:p2")
	economy.buy("p1", TOWN, bought)
	_check(economy.stockpile.count(TOWN, "gold") == 129 and economy.gold("p1") == 12,
		"a crown no resident made (the town bought it): all 20 to the treasury")
	_check(economy.add_gold("p1", -50, "a test") == 0, "gold never goes below none")


## The counter buys meat and hides as the depot banks them, up to their
## comfort (652 amended (3), economy.json's own rules); a town short of
## them still counts its store full for its surplus work.
## 954 (the coordinator's approval, from the digger's pick): economy.json's want_tags_not takes "weapon"
## from a pick's tags for the town's wants alone. Two picks on a shelf that wants two weapons: the counter
## still buys a sword and refuses a pick ("no use"), the gear count leaves them out, the smith short of
## weapons, never bidding the pick for that want; without the rule the two picks fill the want.
func _test_pick_not_weapon() -> void:
	print("
== a looted pick is no weapon to the town (954) ==")
	var cat := CATALOG.duplicate(true)
	cat["pick"] = {"id": "pick", "tags": ["weapon", "tool"], "made": {"by": "smith", "from": {"ore": 2, "wood": 1}, "steps": 2400}}
	var rules := RULES.duplicate(true)
	rules["want_tags_not"] = {"_": "test", "pick": ["weapon"]}
	for with_rule: bool in [true, false]:
		_now = 0
		var clock := func() -> int: return _now
		var book := ItemBook.new(clock)
		var stock := Stockpile.new({}, clock, book)
		stock.deposit(TOWN, "gold", 100, "test")
		var used := rules if with_rule else RULES
		var work := Production.new({}, stock, null, clock, used, func() -> Dictionary: return cat)
		work.add_worker("bram", "Bram", ["smith"], TOWN, "rescued:bram")
		var economy := Economy.new({}, stock, work, clock, used, func() -> Dictionary: return cat)
		for i in 2:
			stock.stock_shop(TOWN, book.mint("pick", "looted", "a digger"), "test")
		var counted := economy._gear_by_tag(TOWN, cat)
		var short: Dictionary = work.signals_of(TOWN, cat)["short"]
		if with_rule:
			_check(economy.refuses(TOWN, "pick") == "the town has no use for that" and not economy.offers(TOWN, ["pick"]).has("pick"),
				"two picks on the shelf: a third refused, \"the town has no use for that\" (%s)" % economy.refuses(TOWN, "pick"))
			_check(economy.refuses(TOWN, "sword").is_empty() and economy.offers(TOWN, ["sword"]).has("sword"),
				"and a sword still bought (%s)" % [economy.offers(TOWN, ["sword"])])
			_check(not counted.has("weapon") and int(counted.get("tool", 0)) == 2, "the gear counted: no weapon, two tools (%s)" % [counted])
			_check(is_equal_approx(float(short.get("weapon", 0.0)), 1.0), "the smith's town still wholly short of weapons (%s)" % [short])
			_check(not work._serves(TOWN, cat["pick"], "weapon", cat) and work._serves(TOWN, cat["sword"], "weapon", cat),
				"for the weapon want the smith takes the sword, never the pick")
			_check(economy.price(TOWN, "pick") == maxi(roundi(economy.value_of("pick", cat) * 0.5), 1),
				"a pick on the shelf asks what a thing the town has plenty of does: half its value (%d)" % economy.price(TOWN, "pick"))
		else:
			_check(int(counted.get("weapon", 0)) == 2 and not short.has("weapon") and economy.refuses(TOWN, "sword") == Economy.ENOUGH,
				"without the rule two picks fill the weapon want and the sword is refused, as before (%s, %s)" % [counted, economy.refuses(TOWN, "sword")])


func _test_counter_raws() -> void:
	print("\n== the counter buys meat and hides, up to comfort ==")
	_now = 0
	var clock := func() -> int: return _now
	var rules := Production.read_rules(Economy.PATH)
	var cat := {"meat": {"id": "meat", "tags": ["resource"], "yield": {"meat": 1}},
		"hide": {"id": "hide", "tags": ["resource"], "yield": {"hide": 1}}}
	var catalog := func() -> Dictionary: return cat
	var stock := Stockpile.new({}, clock, ItemBook.new(clock))
	stock.deposit(TOWN, "gold", 500, "test")
	var work := Production.new({}, stock, null, clock, rules, catalog)
	var economy := Economy.new({}, stock, work, clock, rules, catalog)
	var raws := economy.buys(TOWN, ["meat", "hide"])
	_check(raws.has("meat") and int(raws["meat"]["up_to"]) == 20 and raws.has("hide") and int(raws["hide"]["up_to"]) == 10,
		"none in store: the counter buys meat up to 20, hides up to 10 (%s)" % [raws])
	stock.deposit(TOWN, "meat", 20, "test")
	_check(economy.refuses(TOWN, "meat") == Economy.ENOUGH and economy.refuses(TOWN, "hide").is_empty(),
		"20 meat in store: no more meat; a hide still")
	for what: String in rules["comfort"]:
		if what not in ["meat", "hide"]:
			stock.deposit(TOWN, what, maxi(work.comfort(TOWN, what) - stock.count(TOWN, what), 0), "test")
	stock.take(TOWN, "meat", 20, "test")
	_check(work.signals_of(TOWN, cat)["full"], "every other raw at comfort, no meat or hides: the store still counts full (its surplus work goes on)")


func _test_selling() -> void:
	print("\n== the town buys what it is short of ==")
	var economy := _fresh()
	var deal := economy.sell("p1", TOWN, "ore_sack")
	_check(deal["ok"] and deal["paid"] == 9 and economy.gold("p1") == 9 and economy.stockpile.count(TOWN, "gold") == 91,
		"no ore: a sack bought for 10, 1 kept as the buy tax, 9 paid (%s)" % [deal])
	_check(economy.refuses(TOWN, "crown") == Economy.NO_USE, "a crown, no want of the town's its kind: refused, no use for it (986)")
	_check(economy.refuses(TOWN, "coin_purse").begins_with("gold is given"), "a coin purse: given, not sold")
	_check(economy.offers(TOWN, ["ore_sack", "crown", "", "ore_sack", "sword"]) == {"ore_sack": 9, "sword": 11},
		"what it would pay for what a player carries: ore 9, a sword 11 (%s)" % [economy.offers(TOWN, ["ore_sack", "crown", "sword"])])
	economy.stockpile.deposit(TOWN, "ore", 20, "test")
	_check(not economy.sell("p1", TOWN, "ore_sack")["ok"], "with 20 ore, it has enough")
	economy.stockpile.take(TOWN, "ore", 20, "test")
	economy.stockpile.take(TOWN, "gold", 65, "test")
	_check(economy.stockpile.count(TOWN, "gold") == 26 and economy.refuses(TOWN, "ore_sack").is_empty(),
		"26 gold, a floor of 20: it still buys ore (826: never \"can't pay\")")
	economy.stockpile.take(TOWN, "gold", 22, "test")
	var short := economy.sell("p1", TOWN, "ore_sack")
	var credit_most := int(economy.rules.get("trade_credit", {}).get("most", 120))
	var per_day := int(economy.rules.get("trade_credit", {}).get("per_day", 60))
	_check(short["ok"] and int(short["paid"]) == 9 and economy.stockpile.count(TOWN, "gold") == 4 and economy.trade_debt(TOWN) == 0
		and economy.trade_purse(TOWN) == credit_most - 9,
		"4 gold in the treasury, under its floor: the sack paid 9 in full from the trade's credit, the town's own gold untouched (%s, credit %d)" % [short, economy.trade_purse(TOWN)])
	economy._trade_purse[TOWN]["gold"] = 0
	economy.sell("p1", TOWN, "ore_sack")
	_check(economy.trade_debt(TOWN) == 9 and economy.gold("p1") >= 18, "its credit spent: still paid in full, a debt of 9 booked")
	_now += DayNight.day_steps
	economy._repay_trade()
	_check(economy.trade_debt(TOWN) == 0 and economy.trade_purse(TOWN) == per_day - 9 and economy.stockpile.count(TOWN, "gold") == 4,
		"a day on: the refill pays the debt first, %d left in credit, the town's gold untouched" % economy.trade_purse(TOWN))


## The starter vendor (736): one of the wares at vendor.price from the
## purse, the gold to nobody (no treasury), how many one buys; refused
## without the gold or for what it doesn't sell.
## 831: a trusted player pays a tenth less and gets a tenth more in that
## town, nobody else's price moves, and (the coordinator's condition) for
## every priced thing the trusted sell stays under the trusted buy at the
## same counter, so no buy and sell back prints gold: every item in the
## catalog walked, on an empty store and on one at comfort.
func _test_trusted_prices() -> void:
	print("
== 831: trusted prices, and no round trip ==")
	_now = 0
	var clock := func() -> int: return _now
	var rules := Production.read_rules(Economy.PATH)
	rules["town_regard"]["trusted_price"]["on"] = true
	var cat := Items.all()
	var book := ItemBook.new(clock)
	var stock := Stockpile.new({}, clock, book)
	stock.deposit(TOWN, "gold", 500, "test")
	var work := Production.new({}, stock, null, clock, rules, func() -> Dictionary: return cat)
	var economy := Economy.new({}, stock, work, clock, rules, func() -> Dictionary: return cat)
	_check(not economy.trusted(TOWN, "pt"), "no regard reader: nobody is trusted")
	economy.trusted_of = func(_town: String, player_id: String) -> bool: return player_id == "pt"
	_check(economy.trusted(TOWN, "pt") and not economy.trusted(TOWN, "p1") and not economy.trusted(TOWN, ""), "pt trusted, p1 not")
	var ids: Array = cat.keys()
	ids.sort()
	var bad: Array = []
	var better := 0
	for round in 2:
		if round == 1:
			for what: String in Stockpile.RESOURCES:
				stock.deposit(TOWN, what, maxi(work.comfort(TOWN, what) - stock.count(TOWN, what), 0), "test")
		var plain := economy.offers(TOWN, ids, "p1")
		var trusted := economy.offers(TOWN, ids, "pt")
		for id: String in ids:
			var buy_plain := economy.price(TOWN, id, Economy.SELL, cat)
			var buy_trusted := economy._trusted_buy_of(TOWN, id, buy_plain, cat, "pt")
			if buy_trusted > buy_plain:
				bad.append("%s buy %d -> %d" % [id, buy_plain, buy_trusted])
			if plain.has(id):
				if int(trusted[id]) < int(plain[id]):
					bad.append("%s sells for less trusted (%d < %d)" % [id, trusted[id], plain[id]])
				if int(trusted[id]) > int(plain[id]):
					better += 1
				if int(trusted[id]) >= buy_trusted and (int(trusted[id]) > int(plain[id]) or buy_trusted < buy_plain) and _on_a_shelf(economy, id, cat):
					bad.append("%s round trip: sell %d, buy %d" % [id, trusted[id], buy_trusted])
			if buy_trusted < buy_plain and buy_trusted <= economy._paid_back(TOWN, id, cat):
				bad.append("%s bought trusted at %d, sold back plain for %d" % [id, buy_trusted, economy._paid_back(TOWN, id, cat)])
		for what: String in Stockpile.RESOURCES:
			var each := economy.bank_price(TOWN, "pt", what, 1)
			if each > economy.bank_price(TOWN, "p1", what, 1) and not economy.never_sold_back(what, cat) and each >= economy._trusted_buy_of(TOWN, what, economy.price(TOWN, what, Economy.SELL, cat), cat, "pt"):
				bad.append("%s banked round trip: %d" % [what, each])
			if economy.bank_price(TOWN, "pt", what, 3) < economy.bank_price(TOWN, "p1", what, 3):
				bad.append("%s banked for less trusted" % what)
	_check(bad.is_empty() and better > 10, "every priced item, empty and at comfort: trusted never worse, %d sell better, no round trip (%s)" % [better, bad.slice(0, 6)])
	# Ruling (b): the whole 10% on what the town never sells back (a raw
	# banked, a trophy given in); every thing that can be on a shelf (made,
	# a luxury, or gear sold at the counter) still bought dearer than all a
	# trusted player gets back for it, by any road, empty and at comfort.
	var loops: Array = []
	var stock2 := Stockpile.new({}, clock, book)
	stock2.deposit(TOWN, "gold", 500, "test")
	var work2 := Production.new({}, stock2, null, clock, rules, func() -> Dictionary: return cat)
	var e2 := Economy.new({}, stock2, work2, clock, rules, func() -> Dictionary: return cat)
	e2.trusted_of = economy.trusted_of
	for round in 2:
		if round == 1:
			for what: String in Stockpile.RESOURCES:
				stock2.deposit(TOWN, what, maxi(work2.comfort(TOWN, what) - stock2.count(TOWN, what), 0), "test")
		for id: String in ids:
			if not _on_a_shelf(e2, id, cat):
				continue
			var unit := book.mint(id, "made", "test")
			stock2.stock_shop(TOWN, unit, "test", "")
			var buy := e2.shop_price(TOWN, unit, "", "pt", cat)
			var asked := e2.item_price(TOWN, unit, cat)
			var back := {"counter": int(e2.offers(TOWN, [id], "pt").get(id, 0)), "tanner": int(e2.trophy_outcome(TOWN, "pt", id)["gold"]) if not e2.trophy_trade(id).is_empty() else 0}
			var banked := 0
			for what: String in (cat[id].get("yield", {}) as Dictionary):
				banked += e2.bank_price(TOWN, "pt", what, int(cat[id]["yield"][what]))
			back["store"] = banked
			for road: String in back:
				if int(back[road]) >= buy and int(back[road]) > 0:
					var was := int(e2.offers(TOWN, [id], "p1").get(id, 0)) if road == "counter" else (e2.trophy_price(id) if road == "tanner" else 0)
					if road == "store":
						for what: String in (cat[id].get("yield", {}) as Dictionary):
							was += e2.bank_price(TOWN, "p1", what, int(cat[id]["yield"][what]))
					if int(back[road]) > was or buy < asked:
						loops.append("%s: buy %d, %s %d" % [id, buy, road, back[road]])
			stock2.take_from_shop(TOWN, unit, "test")
	_check(loops.is_empty(), "everything a shelf can hold, empty and at comfort: no road back pays a trusted player what it cost (%s)" % [loops.slice(0, 6)])
	var hide_plain := e2.bank_price(TOWN, "p1", "hide", 1)
	var claw_plain := e2.trophy_price("bear_claw")
	_check(e2.never_sold_back("hide", cat) and e2.bank_price(TOWN, "pt", "hide", 1) == maxi(hide_plain + 1, ceili(hide_plain * 1.1)),
		"a hide banked: the whole 10%% to pt (%d, plain %d)" % [e2.bank_price(TOWN, "pt", "hide", 1), hide_plain])
	_check(e2.never_sold_back("bear_claw", cat) and int(e2.trophy_outcome(TOWN, "pt", "bear_claw")["gold"]) == maxi(claw_plain + 1, ceili(claw_plain * 1.1)),
		"a bear claw at the tanner's: the whole 10%% to pt (%d, plain %d)" % [e2.trophy_outcome(TOWN, "pt", "bear_claw")["gold"], claw_plain])
	_check(not e2.never_sold_back("cloth", cat) and not e2.never_sold_back("leather", cat) and not e2.never_sold_back("sword", cat),
		"cloth (a bolt's yield), leather (made) and a sword (gear): sold back, still clamped")
	var claw_counter := int(e2.offers(TOWN, ["bear_claw"], "pt").get("bear_claw", 0))
	_check(claw_counter < e2._trusted_buy_of(TOWN, "bear_claw", e2.price(TOWN, "bear_claw", Economy.SELL, cat), cat, "pt"),
		"a bear claw sold at the counter goes on the shelf: clamped under its trusted buy (%d)" % claw_counter)
	var uid := book.mint("sword", "made", "test")
	stock.stock_shop(TOWN, uid, "test", "")
	var shelf := economy.item_price(TOWN, uid, cat)
	var rows := economy.goods(TOWN, "", "pt")
	_check(rows.size() == 1 and int(rows[0]["price"]) == economy.trusted_buy(shelf) and int(rows[0]["price"]) < shelf
		and int(economy.goods(TOWN, "", "p1")[0]["price"]) == shelf and int(economy.goods(TOWN)[0]["price"]) == shelf,
		"a sword on the shelf at %d: %d to pt, %d to anyone else" % [shelf, rows[0]["price"], shelf])
	# 586 amended (1): Snagfin's day markup only at a counter of his own (none yet); the store he fronts keeps its prices.
	_check(int(economy.goods(TOWN, Economy.FENCE_DAY, "pt")[0]["price"]) == economy.trusted_buy(shelf)
		and int(economy.goods(TOWN, Economy.FENCE_NIGHT, "pt")[0]["price"]) == economy.trusted_buy(shelf)
		and int(economy.goods(TOWN, Economy.FENCE_DAY, "p1")[0]["price"]) == shelf and int(economy.goods(TOWN, Economy.FENCE_NIGHT, "p1")[0]["price"]) == shelf,
		"at the store Snagfin fronts, by day and by night: %d to pt, %d to p1, no day markup (586 amended (1))" % [economy.trusted_buy(shelf), shelf])
	var pt_offers := economy.offers(TOWN, ids, "pt")
	var p1_offers := economy.offers(TOWN, ids, "p1")
	var graved := ""
	for id: String in ids:
		if graved.is_empty() and p1_offers.has(id) and int(pt_offers.get(id, 0)) > int(p1_offers[id]):
			graved = id
	var night_sale := economy.barter_quote(TOWN, "pt", [{"id": graved, "fenced": true}], [], Economy.FENCE_NIGHT)
	var plain_gold := int(economy.buys(TOWN, [graved], "").get(graved, {}).get("gold", -1))
	_check(not graved.is_empty() and night_sale["ok"] and int(night_sale["gives"][0]) == economy.fence_price(plain_gold)
		and economy.barter_quote(TOWN, "pt", [{"id": graved, "fenced": true}], [], Economy.FENCE_DAY)["why"] == "not by day",
		"pt's grave-goods %s by night: fenced at half the plain %d (%s), never the trusted price; refused by day, as before" % [graved, plain_gold, night_sale])
	economy.rules["fence"]["day_markup_at"] = "store"
	_check(int(economy.goods(TOWN, Economy.FENCE_DAY, "pt")[0]["price"]) == ceili(shelf * 1.3)
		and int(economy.goods(TOWN, Economy.FENCE_NIGHT, "pt")[0]["price"]) == economy.trusted_buy(shelf),
		"day_markup_at \"store\" (586 as built, one line of data): by day %d to pt, marked up and no trusted price; by night trusted" % ceili(shelf * 1.3))
	economy.rules["fence"]["day_markup_at"] = "own"
	economy.add_gold("pt", 100, "test")
	var deal := economy.buy("pt", TOWN, uid)
	_check(deal["ok"] and int(deal["price"]) == economy.trusted_buy(shelf), "pt buys it at the trusted price (%s)" % [deal])
	economy.rules["town_regard"]["trusted_price"]["on"] = false
	_check(not economy.trusted(TOWN, "pt") and economy.trusted_buy(10) == 9, "switched off: nobody is trusted")


## Whether thing [param id] can be on a town's shelf (831 ruling (b)'s
## test): made (Production), a luxury (caravans), or gear with no yield (a
## player's counter sale shelves it; a raw is banked).
func _on_a_shelf(economy: Economy, id: String, cat: Dictionary) -> bool:
	var made: Variant = cat.get(id, {}).get("made")
	return (made is Dictionary and not (made as Dictionary).is_empty()) or economy.is_luxury(id, cat) \
		or (cat.get(id, {}).get("yield", {}) as Dictionary).is_empty()


## 835: the ore a workings is wanted for, and its period's sacks.
func _test_workings_wanted() -> void:
	print("
== 835: the ore wanted from the workings, its sacks a period ==")
	var economy := _fresh()
	economy.rules = economy.rules.duplicate(true)
	economy.rules["comfort"] = {"ore": 20}
	economy.rules["buildings"] = {"forge": {"cost": {"wood": 10, "ore": 5}}}
	economy.rules["workings"] = {"on": true, "every_days": 3, "meet": 0.8, "deep_share": 0.5, "wanted_days": 3,
		"places": {"mine": {"zone": "mine", "from": [0, 0], "towns": [TOWN]}}}
	var forge := {"stands": false}
	economy.building_stands = func(_town: String, kind: String) -> bool: return kind == "forge" and forge["stands"]
	_check(economy.ore_wanted("mine") == 25, "an empty store, no forge: comfort 20 and the forge's 5 (%d)" % economy.ore_wanted("mine"))
	forge["stands"] = true
	economy.stockpile.deposit(TOWN, "ore", 10, "test")
	_check(economy.ore_wanted("mine") == 10, "a forge stands, 10 in store: 10 (%d)" % economy.ore_wanted("mine"))
	var job := economy.production.order_build(TOWN, "smithy", "carpenter", {"wood": 4, "ore": 6}, 100)
	_check(economy.ore_wanted("mine") == 16, "a build queued for 6 ore: 16 (%d)" % economy.ore_wanted("mine"))
	economy.production.cancel(job)
	var noted: Array = []
	var hear := func(town: String, player_id: String, short: int) -> void: noted.append([town, player_id, short])
	economy.ore_noted.connect(hear)
	economy.note_wanted(TOWN, "p1", 4)
	economy.note_wanted(TOWN, "p1", 3)
	economy.note_wanted(TOWN, "p1", 0)
	economy.ore_noted.disconnect(hear)
	_check(noted == [[TOWN, "p1", 4], [TOWN, "p1", 3]], "each note told as it is made, ore_noted (TASK 63, companions' hook); none for nothing short (%s)" % [noted])
	var with_note := economy.ore_wanted("mine")
	_check(economy.production.job(job).is_empty() and with_note == 13, "the build cancelled; a player 3 ore short at the smith, the newest note only: 13 (%d)" % with_note)
	_now = 4 * DayNight.day_steps
	var lapsed := economy.ore_wanted("mine")
	_check(lapsed == with_note - 3, "past wanted_days the note lapses (%d)" % lapsed)
	economy.note_wanted(TOWN, "p1", 3)
	economy.wanted_met(TOWN, "p1")
	_check(economy.ore_wanted("mine") == lapsed, "their reforge went through: met")
	_check(economy.ore_wanted("nowhere") == 0, "no such workings: 0")
	var plan := economy.workings_plan("mine")
	_check(int(plan["quota"]) == ceili(0.8 * lapsed / 5.0) and int(plan["mined"]) == 0,
		"this period's quota ceil(0.8 x %d / 5) = %d" % [lapsed, plan["quota"]])
	economy.workings_mined("mine")
	economy.stockpile.deposit(TOWN, "ore", 100, "test")
	plan = economy.workings_plan("mine")
	_check(int(plan["mined"]) == 1 and int(plan["quota"]) == ceili(0.8 * lapsed / 5.0), "one dug; the quota holds within its period though the store filled")
	var at := _now
	var back := _fresh()  # Sets _now 0.
	_now = at
	back.from_dict(JSON.parse_string(JSON.stringify(economy.to_dict())))
	_check(int(back._workings["mine"]["mined"]) == 1 and back._workings["mine"]["period"] == economy._workings["mine"]["period"],
		"saved and loaded: the period and its dug sack")
	_now += 3 * DayNight.day_steps
	plan = economy.workings_plan("mine")
	_check(int(plan["quota"]) == 1 and int(plan["mined"]) == 0, "next period, nothing wanted: at least 1 sack, none dug (%s)" % [plan])
	economy.rules["workings"]["on"] = false
	_check(not economy.workings_on(), "off: nothing wanted of it")


## 835 amended (3): the workings' upkeep, the town's own ore at each period's turn, its smith's counted toward
## it, the bonus while it is met; nothing while off or upkeep.ore 0.
func _test_upkeep() -> void:
	print("\n== 835 amended (3): the town's upkeep of ore, a period at a time, its smith's counted ==")
	var economy := _fresh()
	economy.rules = economy.rules.duplicate(true)
	economy.rules["workings"] = {"on": true, "every_days": 3, "meet": 0.8, "deep_share": 0.5, "wanted_days": 3,
		"upkeep": {"ore": 4, "bonus": 1.1}, "places": {"mine": {"zone": "mine", "from": [0, 0], "towns": [TOWN]}}}
	var work := economy.production
	work.add_workshop("ec/store:forge", "smith", TOWN)
	var job := {"workshop": "ec/store:forge", "worker": ""}
	var period := roundi(3 * DayNight.day_steps)
	var store := func() -> int: return economy.stockpile.count(TOWN, "ore")
	economy.stockpile.deposit(TOWN, "ore", 20, "test")
	economy._upkeep_turn()
	_check(store.call() == 20 and not bool(economy.upkeep_of(TOWN).get("kept", true)) and work._rate(job) == 1.0,
		"the first turn seen: nothing used, no bonus (%d ore, %s)" % [store.call(), economy.upkeep_of(TOWN)])
	economy._upkeep_turn()
	_check(store.call() == 20, "the same period: nothing again")
	_now += period
	economy._upkeep_turn()
	_check(store.call() == 16 and bool(economy.upkeep_of(TOWN)["kept"]) and is_equal_approx(work._rate(job), 1.1),
		"the next period's turn: 4 of its 20 ore used, the tools kept, its workshops at 1.1 (%d ore, rate %.2f)" % [store.call(), work._rate(job)])
	economy.stockpile.take(TOWN, "ore", 14, "test")
	_now += period
	economy._upkeep_turn()
	_check(store.call() == 0 and not bool(economy.upkeep_of(TOWN)["kept"]) and work._rate(job) == 1.0,
		"2 in store: the 2 used, never under 0 nor owed; not kept, the rate as without it (%d ore, rate %.2f)" % [store.call(), work._rate(job)])
	economy.stockpile.deposit(TOWN, "ore", 20, "test")
	work._note_taken(TOWN, "smith", "ore", 2)
	_now += period
	economy._upkeep_turn()
	_check(store.call() == 18 and bool(economy.upkeep_of(TOWN)["kept"]), "its smith took 2 this period: 2 more used, 4 in all, kept (%d ore)" % store.call())
	work._note_taken(TOWN, "smith", "ore", 12)
	work._note_taken(TOWN, "carpenter", "ore", 5)
	_now += period
	economy._upkeep_turn()
	_check(store.call() == 18 and bool(economy.upkeep_of(TOWN)["kept"]), "its smith took 12: none more used (the larger, never the sum); a carpenter's build ore not counted (%d ore)" % store.call())
	var back := Economy.new(JSON.parse_string(JSON.stringify(economy.to_dict())), economy.stockpile, work, economy.clock, economy.rules, economy.catalog)
	var work_back := Production.new(JSON.parse_string(JSON.stringify(work.to_dict())), economy.stockpile, null, economy.clock, RULES, func() -> Dictionary: return CATALOG)
	_check(back.upkeep_of(TOWN) == economy.upkeep_of(TOWN) and work_back.taken(TOWN, "smith", "ore") == 14 and is_equal_approx(float(work_back._towns[TOWN].get("bonus", 1.0)), 1.1),
		"saved and loaded: the turn, the smith's count and the bonus (%s)" % [back.upkeep_of(TOWN)])
	economy.rules["workings"]["upkeep"]["ore"] = 0
	_now += period
	economy._upkeep_turn()
	_check(store.call() == 18 and economy.upkeep_of(TOWN).is_empty() and work._rate(job) == 1.0, "upkeep.ore 0: nothing used, the bonus gone (%d ore)" % store.call())
	economy.rules["workings"]["upkeep"]["ore"] = 4
	economy.rules["workings"]["on"] = false
	for i in 3:
		_now += period
		economy._upkeep_turn()
	_check(store.call() == 18 and economy.upkeep_of(TOWN).is_empty() and work._rate(job) == 1.0, "the workings off: nothing at all (%d ore)" % store.call())
	var line: Dictionary = {}
	for entry: Dictionary in economy.stockpile.ledger(TOWN):
		if str(entry.get("by", "")).begins_with("upkeep"):
			line = entry
	_check(str(line.get("by", "")) == "upkeep: the town's tools and fittings" and str(line.get("from", "")).is_empty(), "its ledger line names no one (%s)" % [line])


func _test_vendor() -> void:
	print("
== the starter vendor: 1 gold, to nobody ==")
	var economy := _fresh()
	economy.rules = economy.rules.duplicate(true)
	economy.rules["vendor"] = Production.read_rules()["vendor"]
	economy.add_gold("p1", 3, "test")
	var treasury := economy.stockpile.count(TOWN, "gold")
	var sale := economy.vendor_sale("p1", "arrows")
	_check(sale["ok"] and int(sale["gold"]) == 1 and int(sale["count"]) == 1 and economy.gold("p1") == 2
		and economy.stockpile.count(TOWN, "gold") == treasury, "arrows for 1 gold, a bundle, no treasury's (%s)" % [sale])
	_check(not economy.vendor_sale("p1", "crown")["ok"] and economy.gold("p1") == 2, "not one of its wares: refused")
	_check(not economy.vendor_sale("p2", "sword")["ok"] and economy.gold("p2") == 0, "no gold: refused")
	economy.add_gold("p1", 1, "test")
	# 856: a player's first rod is free, once; offered and sold at 0, then at its 3.
	_check(economy.vendor_cost("p1", "fishing_rod") == 0 and economy.vendor_cost("p9", "fishing_rod") == 0 and economy.vendor_cost("p1", "sword") == 1
		and economy.vendor_cost("", "fishing_rod") == 3, "the first rod costs a new player nothing; the sword still 1; no player, its 3")
	var free := economy.vendor_sale("p1", "fishing_rod")
	_check(free["ok"] and int(free["gold"]) == 0 and int(free["count"]) == 1 and economy.gold("p1") == 3 and str(free["say"]) == "First one's on me.",
		"the first rod: free, his word on it (856; %s)" % [free])
	_check(economy.vendor_cost("p1", "fishing_rod") == 3 and economy.vendor_cost("p9", "fishing_rod") == 0, "once: his next rod 3, another player's first still free")
	var kept := Economy.new(JSON.parse_string(JSON.stringify(economy.to_dict())), economy.stockpile, economy.production, economy.clock, economy.rules, economy.catalog)
	_check(kept.vendor_cost("p1", "fishing_rod") == 3 and kept.vendor_cost("p9", "fishing_rod") == 0, "saved and loaded: who has had it stays")
	var rod := economy.vendor_sale("p1", "fishing_rod")
	_check(rod["ok"] and int(rod["gold"]) == 3 and economy.gold("p1") == 0, "Rolf's fishing rod: 3 gold (805; %s)" % [rod])
	_check(bool(economy.vendor_sale("p2", "fishing_rod")["ok"]) and economy.vendor_cost("p2", "fishing_rod") == 3 and economy.gold("p2") == 0,
		"a player with no gold gets his first rod all the same")
	economy.add_gold("p1", 8, "test")
	var cloak := economy.vendor_sale("p1", "cloak")
	_check(cloak["ok"] and int(cloak["gold"]) == 8 and economy.gold("p1") == 0, "Rolf's woollen cloak: 8 gold (788 amended; %s)" % [cloak])
	economy.add_gold("p1", 5, "test")
	var pick := economy.vendor_sale("p1", "pick")
	_check(pick["ok"] and int(pick["gold"]) == 5 and int(pick["count"]) == 1 and economy.gold("p1") == 0
		and economy.stockpile.count(TOWN, "gold") == treasury, "Rolf's pick: 5 gold, none of it the treasury's (479 amended; %s)" % [pick])
	economy.add_gold("p1", 5, "test")
	var kit := economy.vendor_sale("p1", "bandaging_kit")
	_check(kit["ok"] and int(kit["gold"]) == 5 and int(kit["count"]) == 1 and economy.gold("p1") == 0
		and economy.stockpile.count(TOWN, "gold") == treasury, "Rolf's bandaging kit: 5 gold, none of it the treasury's (736 amended (5); %s)" % [kit])


## A forest camp's trader (799, economy's side): stock drawn from his mix,
## kept until restock_days; sells at value x 1.15 (x 1.5 toll, x 0.8 for his
## freer), buys raws at value x 0.85 while his 30-gold purse lasts, gives his
## freer one ware; saved and loaded.
func _test_camp_traders() -> void:
	print("
== a camp trader: stock, prices, his purse, the gift (799) ==")
	var economy := _fresh()
	economy.rules = economy.rules.duplicate(true)
	economy.rules["camp_traders"] = Production.read_rules()["camp_traders"]
	economy.catalog = Economy.items_defs
	const CAMP := "forest/test_camp"
	var stock := economy.camp_stock(CAMP, "trader")
	_check(stock.size() >= 5 and stock.size() <= 6, "a trader camp shows 5 or 6 wares (%d)" % stock.size())
	_check(economy.camp_stock(CAMP, "trader") == stock, "asked again the same day: the same stock")
	_check(economy.camp_stock("forest/other_camp", "mixed").size() in [4, 5], "a mixed camp shows 4 or 5")
	_check(economy.camp_price(CAMP, "spice") == 14 and economy.camp_price(CAMP, "spice", true) == 21
		and economy.camp_price(CAMP, "spice", true, true) == 17 and economy.camp_price(CAMP, "spice", false, true) == 11,
		"spice (12): 14, tolled 21, tolled for his freer 17, freer 11")
	var item := str(stock[0]["item"])
	var had := int(stock[0]["count"])
	var cost := economy.camp_price(CAMP, item)
	var treasury := economy.stockpile.count(TOWN, "gold")
	var refused := economy.camp_sale(CAMP, "trader", "p1", item)
	_check(not refused["ok"] and refused["why"] == "gold" and str(refused["say"]).contains(str(cost)), "no gold: refused, the price said (%s)" % [refused])
	economy.add_gold("p1", 100, "test")
	var sold := economy.camp_sale(CAMP, "trader", "p1", item)
	_check(sold["ok"] and int(sold["price"]) == cost and economy.gold("p1") == 100 - cost
		and economy.stockpile.count(TOWN, "gold") == treasury, "bought one %s for %d, no town's gold (%s)" % [item, cost, sold])
	var left := 0
	for line: Dictionary in economy.camp_stock(CAMP, "trader"):
		if line["item"] == item:
			left = int(line["count"])
	_check(left == had - 1, "his stock one fewer (%d of %d)" % [left, had])
	for i in had:
		economy.camp_sale(CAMP, "trader", "p1", item)
	var none := economy.camp_sale(CAMP, "trader", "p1", item)
	_check(not none["ok"] and none["why"] == "stock", "sold out: refused")

	var wont := economy.camp_buy(CAMP, "trader", "p1", "spice", 1)
	_check(not wont["ok"] and wont["why"] == "wont" and int(wont["count"]) == 0, "spice: not a thing he buys")
	var before := economy.gold("p1")
	var hides := economy.camp_buy(CAMP, "trader", "p1", "hide", 20)
	_check(hides["ok"] and int(hides["count"]) == 5 and int(hides["gold"]) == 15 and economy.gold("p1") == before + 15,
		"20 hides at 3: he takes his day's 5, paid in full (826) (%s)" % [hides])
	var enough := economy.camp_buy(CAMP, "trader", "p1", "hide", 1)
	_check(not enough["ok"] and enough["why"] == "enough" and enough["say"] == "I've enough of that for now." and economy.camp_room(CAMP, "trader", "hide") == 0,
		"a sixth hide today: he has enough (%s)" % [enough])
	_check(economy.camp_buy(CAMP, "trader", "p1", "feathers", 30)["count"] == 5 and economy.camp_room(CAMP, "trader", "spice") == 0,
		"feathers: his own day's 5, not held back by the hides; spice he doesn't buy, no room")

	var again := Economy.new(economy.to_dict(), economy.stockpile, economy.production, economy.clock, economy.rules, economy.catalog)
	_check(again.camp_stock(CAMP, "trader") == economy.camp_stock(CAMP, "trader") and not again.camp_buy(CAMP, "trader", "p1", "hide", 1)["ok"],
		"saved and loaded: the same stock, still enough hides today")
	_now += DayNight.day_steps
	_check(economy.camp_room(CAMP, "trader", "hide") == 5, "a day on: he takes 5 hides again (%d)" % economy.camp_room(CAMP, "trader", "hide"))
	var pelt := economy.camp_buy(CAMP, "trader", "p1", "hill_cat_pelt", 1)
	_check(pelt["ok"] and int(pelt["gold"]) == 17 and economy.camp_room(CAMP, "trader", "hill_cat_pelt") == 4,
		"the hill cat's pelt: 17 gold, 4 more today (%s)" % [pelt])

	var gift := economy.camp_gift(CAMP, "trader")
	_check(not gift.is_empty() and economy.value_of(gift) <= 12, "freed, he gives a ware worth 12 at most (%s)" % gift)
	_check(economy.camp_captive(CAMP).is_empty(), "the captive's side is npc's")


## A pond's fish and its wanderer (805): 8 to start, a catch under 0.6
## takes one, refilled 2 a game day up to 8 and saved; a player fishing past
## wanderer.after gets one boar, then nothing more there that game day, and a
## later visit another; the stall's rod at its own price.
func _test_ponds() -> void:
	print("
== a pond: 8 fish, 2 a day back, a boar while you fish (805) ==")
	var economy := _fresh()
	economy.rules = economy.rules.duplicate(true)
	economy.rules["ponds"] = Production.read_rules()["ponds"]
	const POND := "wilds/test_pond"
	_check(economy.pond_fish(POND) == 8, "a new pond holds 8 fish")
	_check(not economy.pond_catch(POND, "p1", 0.7) and economy.pond_fish(POND) == 8, "a roll of 0.7: nothing, the pond keeps its fish")
	for i in 8:
		economy.pond_catch(POND, "p1", 0.1)
	_check(economy.pond_fish(POND) == 0 and not economy.pond_catch(POND, "p1", 0.0), "8 caught: the pond is empty and a good roll catches nothing")
	_now += DayNight.day_steps
	_check(economy.pond_fish(POND) == 2, "a game day on: 2 fish back (%d)" % economy.pond_fish(POND))
	_now += 10 * DayNight.day_steps
	_check(economy.pond_fish(POND) == 8, "ten days on: full at 8, no more")
	economy.pond_catch(POND, "p1", 0.1)
	var again := Economy.new(economy.to_dict(), economy.stockpile, economy.production, economy.clock, economy.rules, economy.catalog)
	_check(again.pond_fish(POND) == 7, "saved and loaded: 7 fish")
	# Jeff's crescent by Umbrage (805 amended (16)): 40, and 40 back a day; every other water 8 and 2.
	const CRESCENT := "wilds/pool_221_224"
	_check(economy.pond_fish(CRESCENT) == 40, "the crescent by Umbrage holds 40 fish (%d)" % economy.pond_fish(CRESCENT))
	for i in 40:
		economy.pond_catch(CRESCENT, "p1", 0.1)
	_check(economy.pond_fish(CRESCENT) == 0 and economy.pond_fish("wilds/reed_pond") == 8, "40 caught there: it is empty, another water still holds 8")
	_now += DayNight.day_steps
	_check(economy.pond_fish(CRESCENT) == 40 and economy.pond_fish(POND) == 8, "a game day on: the crescent full at 40 again, the other back to its 8 (%d)" % economy.pond_fish(CRESCENT))

	var sent: Array = []
	economy.wanderer_due.connect(func(pond: String, player_id: String, kind: String, at: Vector2i) -> void: sent.append([pond, player_id, kind, at]))
	economy.pond_cast(POND, "p1", Vector2i(32, 116))
	var start := _now
	while _now - start < 1500:
		_now += 300
		economy.pond_cast(POND, "p1")
		economy.tick()
	_check(sent == [[POND, "p1", "boar", Vector2i(32, 116)]], "fishing 2.5 minutes: one boar sent to the cast's cell (%s)" % [sent])
	for i in 6:
		_now += 300
		economy.pond_cast(POND, "p1")
		economy.tick()
	_check(sent.size() == 1, "fishing on: no second one")
	_now += 2000
	economy.tick()
	economy.pond_cast(POND, "p1")
	for i in 6:
		_now += 300
		economy.pond_cast(POND, "p1")
		economy.tick()
	_check(sent.size() == 1, "a new visit the same game day: none")
	_now += DayNight.day_steps
	economy.pond_cast(POND, "p1")
	for i in 6:
		_now += 300
		economy.pond_cast(POND, "p1")
		economy.tick()
	_check(sent.size() == 2 and str(sent[1][2]) in ["boar", "wolf"], "the next game day, a second visit: another (%s)" % [sent])

	economy.rules["vendor"] = {"price": 1, "wares": [{"item": "fishing_rod", "count": 1, "price": 3}, {"item": "arrows", "count": 1}]}
	economy.add_gold("p3", 5, "test")
	var rod := economy.vendor_sale("p3", "fishing_rod")
	_check(rod["ok"] and int(rod["gold"]) == 3 and economy.gold("p3") == 2 and int(economy.vendor_sale("p3", "arrows")["gold"]) == 1,
		"the stall's rod at its own 3 gold, arrows still 1 (%s)" % [rod])


## The bank boar, economy's side (983): with Wanderers.BANK_BOAR a visit's
## wanderer is due no sooner than its fisher's DUE_CATCHES catch (his own,
## not his companion's); one Wanderers could not bring (wanderer_missed,
## whatever the flag) leaves the visit unsent, due again at the next cast,
## and the pond's day unspent; overcome makes his casts bite sooner for the
## rest of that visit (pond_keen, World.cast_wait_most), and nothing else
## does. Flag off: every figure as before.
func _test_bank_boar() -> void:
	print("\n== the bank boar, economy's side: due at the third catch, a missed one unspent, the bite sooner once overcome (983) ==")
	var was := Wanderers.BANK_BOAR
	const POND := "wilds/boar_pond"
	var make := func() -> Economy:
		var made := _fresh()
		made.rules = made.rules.duplicate(true)
		made.rules["ponds"] = Production.read_rules()["ponds"]
		return made
	var after: Array = Production.read_rules()["ponds"]["wanderer"]["after"]
	var gap := int(Production.read_rules()["ponds"]["wanderer"]["visit_ends"])
	# A cast every 300 steps, its first [param caught] landing his own catch (a roll of 0.1 lands, 0.9 none) and the first
	# [param companion_caught] one of his companion's too; it stops at the turn that sends one.
	var fish_on := func(economy: Economy, sent: Array, casts: int, caught: int, companion_caught: int) -> void:
		var before := sent.size()
		for i in casts:
			_now += 300
			economy.pond_cast(POND, "p1", Vector2i(40, 40))
			economy.pond_catch(POND, "p1", 0.1 if i < caught else 0.9)
			if i < companion_caught:
				economy.pond_catch(POND, "p1", 0.1, false)
			economy.tick()
			if sent.size() > before:
				return

	Wanderers.BANK_BOAR = true
	var economy: Economy = make.call()
	var sent: Array = []
	economy.wanderer_due.connect(func(pond: String, player_id: String, kind: String, _at: Vector2i) -> void: sent.append([pond, player_id, kind]))
	economy.pond_cast(POND, "p1", Vector2i(40, 40))
	fish_on.call(economy, sent, int(after[-1]) / 300 + 4, 2, 3)
	_check(sent.is_empty(), "flag on: fishing past the timer's latest (%d steps) with two catches of his and three of his companion's, none due" % int(after[-1]))
	fish_on.call(economy, sent, 1, 1, 0)
	_check(sent == [[POND, "p1", "boar"]], "his third catch: the boar is due (%s)" % [sent])
	# 785 amended (2): its coming (Wanderers.come, answering wanderer_due) is timed as its own piece of the towns part.
	economy = make.call()
	sent = []
	var slow_come := func(_pond: String, _player_id: String, _kind: String, _at: Vector2i) -> void:
		sent.append(true)
		OS.delay_usec(20000)
	economy.wanderer_due.connect(slow_come)
	World.town_parts.clear()
	economy.pond_cast(POND, "p1", Vector2i(40, 40))
	fish_on.call(economy, sent, int(after[-1]) / 300 + 4, 3, 0)
	_check(sent.size() == 1 and int(World.town_parts.get(World.WANDERER_COMES, 0)) >= 20000,
		"its coming timed as its own piece, \"%s\" (%.1f ms for a 20 ms come)" % [World.WANDERER_COMES, World.town_parts.get(World.WANDERER_COMES, 0) / 1000.0])
	World.town_parts.clear()

	# A missed one (Wanderers.come could bring none and tells economy, as it does while wanderer_due is answered).
	economy = make.call()
	sent = []
	var missing := [true]
	# It holds the economy that holds it: let go after the row (a cycle leaks at exit).
	var as_wanderers: Callable = func(pond: String, player_id: String, kind: String, _at: Vector2i) -> void:
		sent.append([pond, player_id, kind])
		if missing[0]:
			economy.wanderer_missed(pond, player_id)
	economy.wanderer_due.connect(as_wanderers)
	economy.pond_cast(POND, "p1", Vector2i(40, 40))
	fish_on.call(economy, sent, int(after[-1]) / 300 + 1, 3, 0)
	var visit: Dictionary = economy._anglers.get(POND, {}).get("p1", {})
	_check(sent.size() == 1 and not bool(visit.get("sent", true)) and not economy._wandered.has(POND),
		"a missed one: the visit unsent, the pond's day and count not spent (%s, %s)" % [visit, economy._wandered])
	for i in 3:
		_now += 100
		economy.tick()
	_check(sent.size() == 1, "and not sent again till he casts (%d)" % sent.size())
	missing[0] = false
	_now += 100
	economy.pond_cast(POND, "p1", Vector2i(40, 40))
	economy.tick()
	_check(sent.size() == 2 and str(sent[1][2]) == "boar" and int(economy._wandered.get(POND, {}).get("p1", {}).get("count", 0)) == 1,
		"his next cast: due again, the first (a boar), and now the day counts it (%s, %s)" % [sent, economy._wandered])
	# One missed after an earlier day's: that record put back as it was.
	economy._wandered[POND]["p1"] = {"count": 3, "day": -5}
	var put_back: Dictionary = economy._wandered[POND]["p1"].duplicate()
	economy._anglers.clear()
	missing[0] = true
	economy.pond_cast(POND, "p1", Vector2i(40, 40))
	fish_on.call(economy, sent, int(after[-1]) / 300 + 1, 3, 0)
	_check(economy._wandered[POND]["p1"] == put_back, "missed after an earlier day's: that day's record as it was (%s)" % [economy._wandered[POND]["p1"]])
	missing[0] = false
	economy.wanderer_due.disconnect(as_wanderers)

	# The bite sooner (overcome), and only so.
	economy = make.call()
	var fisher := Player.new()
	fisher.player_id = "p1"
	var other := Player.new()
	other.player_id = "p2"
	economy.pond_cast(POND, "p1", Vector2i(40, 40))
	economy.pond_cast(POND, "p2", Vector2i(41, 40))
	_check(economy.pond_keen(POND, "p1") == 0.0, "before: his casts bite as the water's fish do")
	economy.wanderer_overcome("wanderer:%s:1" % POND, fisher, "driven off")
	var noon := 0.15
	_check(economy.pond_keen(POND, "p1") == Economy.BITE_SOONER_FEEDING and economy.pond_keen(POND, "p2") == 0.0
		and World.cast_wait_most(noon, economy.pond_keen(POND, "p1")) == World.FISH_WAIT_KEEN,
		"overcome: his casts there bite sooner, at most %d ticks for %d at midday (feeding %.2f); another fisher's not" % [
			World.cast_wait_most(noon, economy.pond_keen(POND, "p1")), World.fish_wait_most(noon), noon])
	_check(economy.pond_keen("wilds/reed_pond", "p1") == 0.0, "at another water, none")
	_now += gap - 10
	economy.pond_cast(POND, "p1")
	_check(economy.pond_keen(POND, "p1") == Economy.BITE_SOONER_FEEDING, "fishing on: still, the rest of the visit")
	_now += gap + 1
	_check(economy.pond_keen(POND, "p1") == 0.0, "the visit over (no cast for %d steps): it ends" % gap)
	economy.pond_cast(POND, "p1")
	_check(economy.pond_keen(POND, "p1") == 0.0, "and a new visit begins without it")
	economy.wanderer_overcome("wanderer:%s:2" % POND, other, "brought down")
	_check(economy.pond_keen(POND, "p2") == 0.0, "overcome for one whose visit had ended (walked away): nothing")

	# Flag off: every figure as today.
	Wanderers.BANK_BOAR = false
	economy = make.call()
	sent = []
	economy.wanderer_due.connect(func(pond: String, player_id: String, kind: String, _at: Vector2i) -> void: sent.append([pond, player_id, kind]))
	economy.pond_cast(POND, "p1", Vector2i(40, 40))
	fish_on.call(economy, sent, int(after[-1]) / 300 + 1, 0, 0)
	_check(sent == [[POND, "p1", "boar"]], "flag off: due at its timer with no catch at all (%s)" % [sent])
	economy = make.call()
	economy.pond_cast(POND, "p1", Vector2i(40, 40))
	economy.wanderer_overcome("wanderer:%s:1" % POND, fisher, "driven off")
	_check(economy.pond_keen(POND, "p1") == 0.0 and World.cast_wait_most(noon, 0.0) == World.fish_wait_most(noon),
		"flag off: no bite sooner, the wait as before (%d)" % World.cast_wait_most(noon, 0.0))
	economy = make.call()
	sent = []
	missing[0] = true
	as_wanderers = func(pond: String, player_id: String, kind: String, _at: Vector2i) -> void:
		sent.append([pond, player_id, kind])
		if missing[0]:
			economy.wanderer_missed(pond, player_id)
	economy.wanderer_due.connect(as_wanderers)
	economy.pond_cast(POND, "p1", Vector2i(40, 40))
	fish_on.call(economy, sent, int(after[-1]) / 300 + 1, 0, 0)
	_check(sent.size() == 1 and not economy._wandered.has(POND) and not bool(economy._anglers[POND]["p1"]["sent"]),
		"flag off, the mend still on: a missed one leaves the visit unsent and the day unspent")
	economy.wanderer_due.disconnect(as_wanderers)
	fisher.free()
	other.free()
	Wanderers.BANK_BOAR = was


func _test_barter() -> void:
	print("
== barter: what the town takes, how many, grave goods fenced, all or nothing (decision 560) ==")
	var economy := _fresh()
	var offered := economy.buys(TOWN, ["ore_sack", "sword", "crown", "ore_sack"])
	_check(offered == {"ore_sack": {"gold": 9, "up_to": 4}, "sword": {"gold": 11, "up_to": 2}},
		"ore at 9, four sacks to its 20; a sword at 11, two to its want; no crown (%s)" % [offered])
	_check(Economy.fenced(9) == 4 and Economy.fenced(1) == 1, "fenced: half, at least 1")
	var graves := [{"id": "ore_sack"}, {"id": "ore_sack", "fenced": true}]
	_check(economy.barter_quote(TOWN, "p1", graves, [])["why"] == "won't buy that", "grave goods at any counter but the fence's: won't buy (586)")
	_check(economy.barter_quote(TOWN, "p1", graves, [], Economy.FENCE_DAY)["why"] == "not by day", "at the fence's by day: not by day")
	var quote := economy.barter_quote(TOWN, "p1", graves, [], Economy.FENCE_NIGHT)
	_check(quote["ok"] and quote["gives"] == [9, 4] and quote["balance"] == 13, "at the fence's by night: 9 and 4 fenced, 13 to the player (%s)" % [quote])
	var five: Array = []
	for i in 5:
		five.append({"id": "ore_sack"})
	_check(economy.barter_quote(TOWN, "p1", five, [])["why"] == Economy.ENOUGH, "a fifth sack: past up_to, refused, enough of those for now (986)")
	_check(economy.barter_quote(TOWN, "p1", [{"id": "crown"}], [])["why"] == Economy.NO_USE, "a crown: refused, the town's own why (no use for it, 986)")
	var sword := _shop_sword(economy)
	quote = economy.barter_quote(TOWN, "p1", [{"id": "ore_sack"}], [sword])
	_check(not quote["ok"] and quote["why"] == "not enough gold (9)", "a sack (9) for a sword (18) with no gold: 9 short (%s)" % [quote])
	quote = economy.barter_quote(TOWN, "p1", [{"id": "ore_sack"}, {"id": "ore_sack"}], [sword])
	_check(quote["ok"] and quote["takes"] == [18] and quote["balance"] == 0, "two sacks for the sword: even (%s)" % [quote])
	_check(economy.barter_quote(TOWN, "p1", [], [sword, sword])["why"] == "that is no longer for sale", "one sword can't be taken twice")
	var sold := economy.sell("p1", TOWN, "ore_sack", false, 9)
	var again := economy.sell("p1", TOWN, "ore_sack", false, 9)
	var bought := economy.buy("p1", TOWN, sword, 18)
	_check(sold["paid"] == 9 and again["paid"] == 9 and bought["ok"] and bought["price"] == 18 and economy.gold("p1") == 0,
		"settled at the quoted prices, though the town's need moved between (%s, %s, %s)" % [sold, again, bought])
	var now_pays := int(economy.offers(TOWN, ["ore_sack"])["ore_sack"])
	_check(economy.sell("p1", TOWN, "ore_sack", true)["why"] == "won't buy that", "a grave goods sack at a counter: won't buy")
	_check(economy.sell("p1", TOWN, "ore_sack", true, -1, Economy.FENCE_NIGHT)["paid"] == Economy.fenced(now_pays),
		"at the fence's counter by night: fenced, half of %d" % now_pays)
	var with_fence: Dictionary = economy.rules.duplicate(true)
	with_fence["fence"] = Production.read_rules(Economy.PATH)["fence"]
	economy.rules = with_fence
	_check(economy.rules["fence"]["by"] == "snagfin" and float(economy.rules["fence"]["factor"]) == 0.5 and float(economy.rules["fence"]["day_markup"]) == 1.3
		and economy.rules["fence"]["day_markup_at"] == "own",
		"the fence's rules are economy.json's: Snagfin, half, 1.3 by day at a counter of his own (586 amended (1))")
	var other := _shop_sword(economy)
	var priced := func(fence: String) -> int: return int(economy.goods(TOWN, fence).filter(func(each: Dictionary) -> bool: return each["uid"] == other)[0]["price"])
	_check(priced.call(Economy.FENCE_DAY) == 18 and priced.call(Economy.FENCE_NIGHT) == 18 and not economy.marks_up(Economy.FENCE_DAY),
		"the store he fronts: 18 by day and by night (586 amended (1): he has no counter of his own yet)")
	economy.rules["fence"]["day_markup_at"] = "store"
	_check(priced.call(Economy.FENCE_DAY) == ceili(18 * 1.3) and priced.call(Economy.FENCE_NIGHT) == 18 and priced.call("") == 18,
		"day_markup_at \"store\": 18 marked up to %d by day; by night 18; any other counter 18" % ceili(18 * 1.3))
	economy.rules["fence"]["day_markup_at"] = "own"
	_check(economy.fence_by() == "", "no Snagfin in this town: no fence")
	economy.production.add_worker("snagfin", "Snagfin", ["merchant"], TOWN, "settled", "merchant")
	_check(economy.fence_by() == "snagfin", "Snagfin in town: the fence")
	economy.production.set_away("snagfin", true)
	_check(economy.fence_by() == "", "Snagfin away: none")
	economy.production.set_away("snagfin", false)
	var night_at := -1
	var noon_at := -1
	for step in range(0, DayNight.day_steps, maxi(DayNight.day_steps / 48, 1)):
		if night_at < 0 and DayNight.daylight(step) < DayNight.DARK_LIGHT:
			night_at = step
		if noon_at < 0 and DayNight.daylight(step) >= DayNight.DARK_LIGHT:
			noon_at = step
	_now = night_at
	var at_night := economy.is_night()
	_now = noon_at
	_check(at_night and not economy.is_night(), "night when it is dark under the sky (step %d), day when not (%d)" % [night_at, noon_at])
	economy.stockpile.take(TOWN, "gold", economy.stockpile.count(TOWN, "gold") - 25, "test")
	_check(economy.barter_quote(TOWN, "p1", [{"id": "ore_sack"}], [])["ok"], "25 gold over a floor of 20: the sack still bought (826: paid in full)")


## The medicine man's barter (decision 562; Jeff: "hob can have a stamina
## potion ... and trades for herbs - other npcs don't find herbs useful").
func _test_robbers_band() -> void:
	print("
== the grave robbers' purse (580, economy's side) ==")
	var robbers: Dictionary = Production.read_rules(Economy.PATH)["robbers"]
	_check(float(robbers["altar_share"]) == 0.5 and float(robbers["thief_cut"]) == 0.25 and int(robbers["most"]) == 40
		and robbers["kinds"] == ["robber", "robber_brute"] and robbers["barrow"] == "barrow", "the rules are economy.json's (%s)" % [robbers])
	var rules := RULES.duplicate(true)
	rules["robbers"] = robbers
	_now = 0
	var clock := func() -> int: return _now
	var stock := Stockpile.new({}, clock, ItemBook.new(clock))
	var work := Production.new({}, stock, null, clock, rules, func() -> Dictionary: return CATALOG)
	var economy := Economy.new({}, stock, work, clock, rules, func() -> Dictionary: return CATALOG)
	economy.altar_down(TOWN, 50)
	economy._band_turn()
	_check(economy.band_gold("barrow") == 25 and economy.below_gold(TOWN) == 25, "a day: the robbers lift half the altar's gold (%d, %d left)"
		% [economy.band_gold("barrow"), economy.below_gold(TOWN)])
	economy._band_turn()
	_check(economy.band_gold("barrow") == 25, "and once a day only")
	_now = DayNight.day_steps
	economy._band_turn()
	_check(economy.band_gold("barrow") == 37 and economy.below_gold(TOWN) == 13, "the next day half again (%d)" % economy.band_gold("barrow"))
	work.add_worker("nell", "Nell", ["weaver"], TOWN)
	work.pay("nell", 8, "test")
	_check(economy.thief_cut(work, "nell", 8) == 2 and int(work.worker("nell")["purse"]) == 6 and economy.band_gold("barrow") == 39,
		"the thief pays a quarter of his lift to the robbers (%d left him)" % int(work.worker("nell")["purse"]))
	_check(economy.band_share("barrow", 3) == 13 and economy.band_gold("barrow") == 26, "one of three falls: 39 / 3 is 13, whole gold (601 amended)")
	economy.band_add("barrow", 200, "test")
	_check(economy.band_share("barrow", 1) == 40, "at most 40 on one robber")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(economy.to_dict()))
	var loaded := Economy.new(saved, stock, work, clock, rules, func() -> Dictionary: return CATALOG)
	_check(loaded.band_gold("barrow") == 186 and loaded._band_day == 1, "the purse and its day saved (%d)" % loaded.band_gold("barrow"))
	_check(_fresh().band_share("barrow", 1) == 0, "no rules, no gold: empty pockets")


func _test_barrow_charges() -> void:
	print("== the draugr's deals and a player's charges (573, economy's side) ==")
	var field: Dictionary = Production.read_rules()["return"]["field"]
	_check(Economy.deal_for(9, field).is_empty(), "under 10 gold (Jeff: \"make it start at 10 gold\"): no deal")
	_check(Economy.deal_for(10, field).get("name") == "easy" and Economy.deal_for(99, field).get("name") == "normal"
		and Economy.deal_for(500, field).get("name") == "hard", "10 buys easy, 99 normal, 500 hard: the highest step reached")
	_check(Economy.field_tokens("easy", field) == 5 and Economy.field_tokens("normal", field) == 10 and Economy.field_tokens("hard", field) == 15,
		"charges by deal: 5, 10, 15")
	_check(Economy.field_tokens("normal", {"uses": {"normal": 7}}) == 7, "before the deals, the rules' uses read")
	var none := {}
	_check(Economy.barrow_capacity(none, field) == 0, "unblessed: no capacity")
	var barrow: Dictionary = Economy.barrow_won(none, "easy", field)["barrow"]
	_check(barrow == {"best": "easy", "containers": []}, "easy beaten: best easy, the charges the totem's (573 amended) (%s)" % [barrow])
	_check(Economy.barrow_capacity(barrow, field) == 25, "capacity 25")
	var won: Dictionary = Economy.barrow_won(barrow, "hard", field)["barrow"]
	_check(won["best"] == "hard" and Economy.barrow_capacity(won, field) == 75, "hard beaten: capacity 75")
	var after: Dictionary = Economy.barrow_won(won, "easy", field)["barrow"]
	_check(after["best"] == "hard", "an easier win never lowers best")
	var with_one: Dictionary = after.duplicate(true)
	with_one["containers"] = ["a boss"]
	_check(Economy.barrow_capacity(with_one, field) == 100, "a named container: 25 more")
	_check(Economy.barrow_migrated({"uses": 7, "of": 10, "difficulty": "normal", "day": 3}) == {"tokens": 7, "best": "normal", "containers": []},
		"a saved blessing migrates: uses to charges, its difficulty best")
	_check(Economy.barrow_migrated({"uses": 2, "of": 5}).get("best") == "easy", "blessed with no difficulty: easy")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(after))
	_check(Economy.barrow_migrated(saved) == after, "and a 573 record comes back as it was")


func _test_maker_barter() -> void:
	print("
== a maker barters: the medicine man's potions for herbs from his own purse (decision 562) ==")
	var cat := CATALOG.duplicate(true)
	cat["herbs"] = {"id": "herbs", "tags": ["resource"], "yield": {"herbs": 1}, "value": 1}
	cat["a_potion"] = {"id": "a_potion", "tags": ["medical", "drink"], "made": {"by": "medicine_man", "from": {"herbs": 3}, "steps": 600, "stock": 3}}
	cat["remedy"] = {"id": "remedy", "tags": ["medical"], "value": 4, "made": {"by": "medicine_man", "from": {"herbs": 2}, "steps": 600}}
	var rules := RULES.duplicate(true)
	rules["value"]["herbs"] = 1
	rules["shop_cap"] = 6
	rules["maker_only"] = {"herbs": "the medicine man buys herbs"}
	rules["first_when_sick"] = ["remedy"]
	_now = 0
	var clock := func() -> int: return _now
	var book := ItemBook.new(clock)
	var stock := Stockpile.new({}, clock, book)
	stock.deposit(TOWN, "gold", 100, "test")
	var catalog := func() -> Dictionary: return cat
	var work := Production.new({}, stock, null, clock, rules, catalog)
	work.add_worker("bram", "Bram", ["smith"], TOWN, "rescued:bram")
	work.add_worker("hob", "Hob", ["medicine_man"], TOWN, "rescued:hob")
	work.pay("hob", 10, "a test purse")
	var economy := Economy.new({}, stock, work, clock, rules, catalog)
	_check(economy.maker_materials("hob") == {"herbs": 21}, "his shelf's worth of makes: 3 potions of 3 herbs, 6 remedies of 2: 21 herbs (%s)" % [economy.maker_materials("hob")])
	var buys := economy.maker_buys("hob", ["herbs", "ore_sack", "herbs"])
	_check(buys == {"herbs": {"gold": 2, "up_to": 21}}, "herbs at 2 (none in store: twice their value), as many as his shelf needs, whatever his purse (562 amended (9)): 21; no ore (%s)" % [buys])
	_check(economy.refuses(TOWN, "herbs") == "the medicine man buys herbs" and not economy.offers(TOWN, ["herbs"]).has("herbs")
		and economy.bank_sale(TOWN, "p1", {"herbs": 3}) == 0, "the town won't buy herbs, nor pay for them banked")
	var potion := book.mint("a_potion", "made", "Hob")
	stock.stock_shop(TOWN, potion, "Hob", "hob")
	var sword := _shop_sword(economy)
	var goods := economy.maker_goods("hob")
	_check(goods.size() == 1 and int(goods[0]["uid"]) == potion, "his goods: his own potion, not Bram's sword (%s)" % [goods])
	_check(int(goods[0]["price"]) == 4, "at its worth, 4, though the town wants none (%s)" % [goods])
	var quote := economy.maker_quote("hob", "p1", [{"id": "herbs"}, {"id": "herbs"}], [potion])
	_check(quote["ok"] and quote["gives"] == [2, 2] and quote["takes"] == [4] and quote["balance"] == 0, "two herbs for a potion: even (%s)" % [quote])
	_check(economy.maker_quote("hob", "p1", [], [sword])["why"] == "that is no longer for sale", "Bram's sword is not his to sell")
	# 562 amended (8): a potion left by a keeper no longer here is his to sell; a living one's is not.
	var left := book.mint("a_potion", "made", "Old Tam")
	stock.stock_shop(TOWN, left, "Old Tam", "gone_tam")
	work.add_worker("ned", "Ned", ["medicine_man"], TOWN, "rescued:ned")
	var neds := book.mint("a_potion", "made", "Ned")
	stock.stock_shop(TOWN, neds, "Ned", "ned")
	var hobs: Array = economy.maker_goods("hob").map(func(each: Dictionary) -> int: return int(each["uid"]))
	_check(left in hobs and potion in hobs and neds not in hobs and sword not in hobs,
		"a gone keeper's potion is his to sell too; Ned's, a living maker's, is not (%s)" % [hobs])
	_check(economy.maker_quote("hob", "p1", [], [neds])["why"] == "that is no longer for sale", "nor can he be asked for Ned's")
	stock.take_from_shop(TOWN, left)
	stock.take_from_shop(TOWN, neds)
	work.remove_worker("ned")
	_check(economy.maker_quote("hob", "p1", [{"id": "ore_sack"}], [])["why"] == "Hob has no use for that", "ore: no use to him")
	_check(economy.maker_sell("hob", "p1", "herbs", 2) and int(work.worker("hob")["purse"]) == 8 and economy.gold("p1") == 2,
		"a herb bought from his purse: 8 left him, 2 to the player")
	# The workshop: up to its stock of potions, the remedy first while anyone is sick.
	work.add_workshop("hut", "medicine_man", TOWN)
	work.assign("hut", "hob")
	stock.deposit(TOWN, "herbs", 10, "test")
	var shop := work.workshop("hut")
	var wants: Array[String] = ["medical"]
	var signals := work.signals_of(TOWN, cat)
	_check(str(work._bid(shop, wants, signals, cat).get("recipe")) == "a_potion", "nobody sick: the potion first (by id)")
	work.set_card("bram", {"look": "test"})
	Townsfolk._set_sickness(work, "bram", {"kind": "a cough", "day": 0})
	_check(str(work._bid(shop, wants, signals, cat).get("recipe")) == "remedy", "Bram sick: the remedy first")
	for i in 2:
		stock.stock_shop(TOWN, book.mint("a_potion", "made", "Hob"), "Hob", "hob")
	_check(not work._serves(TOWN, cat["a_potion"], "medical", cat) and work._serves(TOWN, cat["remedy"], "medical", cat),
		"three potions on the shelf: its stock, no more made; remedies still")


func _test_restart() -> void:
	print("\n== a restart keeps players' gold and who made what ==")
	var economy := _fresh()
	economy.add_gold("p1", 40, "purse")
	var uid := _shop_sword(economy)
	var clock := func() -> int: return _now
	var saved: Array = JSON.parse_string(JSON.stringify([economy.stockpile.book.to_dict(), economy.stockpile.to_dict(),
		economy.production.to_dict(), economy.to_dict()]))
	var book := ItemBook.from_dict(saved[0], clock)
	var stock := Stockpile.new(saved[1], clock, book)
	var work := Production.new(saved[2], stock, null, clock, RULES, func() -> Dictionary: return CATALOG)
	var again := Economy.new(saved[3], stock, work, clock, RULES, func() -> Dictionary: return CATALOG)
	_check(again.gold("p1") == 40 and again.gold_log("p1").size() == 1, "the same gold and its log")
	_check(stock.maker_of(TOWN, uid) == "bram", "the shop still knows Bram made the sword")
	var odd := Economy.new({"purses": {"p1": -5, "p2": "lots", "p3": 7.0}}, stock, work, clock, RULES)
	_check(odd.gold("p1") == 0 and odd.gold("p2") == 0 and odd.gold("p3") == 7, "nonsense saved: under 0 and not numbers left out")


# --- In a town ----------------------------------------------------------------------

## ec_town: open stone; the store (a stockpile the town holds) at (5, 3),
## radius 2, its shop counter at (5, 2).
func _register_town() -> void:
	var rows: Array[String] = []
	for y in 10:
		rows.append("#".repeat(14) if y == 0 or y == 9 else "#" + ".".repeat(12) + "#")
	var markers := {Vector2i(2, 2): "start", Vector2i(5, 2): "chest"}
	Level.register(ZONE, Level.image_from_rows(rows, markers), null, {
		"name": "Economy town", "centre": [6, 4], "starts": [[2, 2]],
		"entities": [{"at": [5, 2], "name": "Counter", "props": {"shop": true}}],
		"places": {"store": {"at": [5, 3], "kind": "stockpile", "radius": 2, "holder": "town", "name": "the market"}},
	})


func _test_in_town() -> void:
	print("\n== in a town: the shop panel, buying and selling ==")
	Net.port = preload("res://tests/test_ports.gd").of(17795)
	Net.companions = false
	Net.state_path = preload("res://tests/test_ports.gd").scratch("economy_test_world.json")
	if FileAccess.file_exists(Net.state_path):
		DirAccess.remove_absolute(Net.state_path)
	_register_town()
	Net.map_name = ZONE
	_main = preload("res://main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	var names := Level.names()
	names.append(ZONE)
	World.holdings.rebind(WorldMap.build(names))
	for i in 3:
		World.step()
	var host: Player = _main._players.get(Net.local_id)
	var counter: Chest = null
	for entity in World.get_entities():
		if entity.name == "Counter":
			counter = entity
	_check(counter != null and counter.shop and World.shop_place(counter) == STORE, "the counter is a shop in the town's market")
	var me := host.player_id
	World.stockpile.deposit(STORE, "gold", 100, "test")
	var front := _front_counter(counter)  # 560 amended (2): the counter trades only while its merchant fronts it.
	var kit := World.items.mint("bandaging_kit", "made", "test")
	World.production.add_worker("wren", "Wren", ["cook"], STORE)
	World.stockpile.stock_shop(STORE, kit, "Wren", "wren")
	World._relocate(host, Vector2i(5, 3))
	_main.open_other(counter)
	var price := World.economy.value_of("bandaging_kit")  # 280 amended: the kit is worth 5; the town's need sets the price.
	var rows: Array = _main.shop_panel.rows_shown()
	if rows.size() == 1 and str(rows[0]).begins_with("bandaging kit ") and str(rows[0]).ends_with(" gold"):
		price = int(str(rows[0]).trim_prefix("bandaging kit ").trim_suffix(" gold"))
	_check(_main.shop_panel.shop == counter and rows.size() == 1 and price >= 1 and price < 10,
		"opened, the panel shows the kit at %d gold (%s)" % [price, rows])
	_check(_main.shop_panel.gold_shown() == "0 gold", "and the host's gold: none")
	_main._buy(counter, kit)
	_check(_main.shop_panel.why_shown() == "not enough gold (%d)" % price and host.slots[0] == "", "Buy with no gold: refused, said why")
	World.add_gold(me, 10, "purse")
	_check(_main.gold == 10 and _main.shop_panel.gold_shown() == "10 gold", "a purse opened: the client shows 10 gold")
	_main._buy(counter, kit)
	_check(host.slots[0] == "bandaging_kit" and World.slot_uid(host, 0) == kit and _main.gold == 10 - price,
		"bought: the kit in the host's pack, %d gold left (%s, %d)" % [10 - price, Array(host.slots), _main.gold])
	_check(_main.shop_panel.rows_shown().is_empty() and _main.shop_panel.why_shown() == "", "the panel: nothing left for sale")
	var ore := World.items.mint("ore_sack", "found", "test")
	World.put_item(host, host, 1, ore)
	_main.open_other(counter)
	_main._send_shop(host, counter)
	_check(_main.shop_panel._offer_label.text.contains("sack of ore 9 gold"), "the town would pay 9 for the sack of ore (%s)" % _main.shop_panel._offer_label.text)
	_check(World.try_transfer(host, host, 1, counter, 0), "the host puts the sack in the counter: sold")
	_check(host.slots[1] == "" and counter.slots[0] == "" and World.stockpile.count(STORE, "ore") == 5 and _main.gold == 19 - price,
		"the slot empty, the counter keeps nothing, 5 ore banked, %d gold (%d)" % [19 - price, _main.gold])
	var herbs := World.items.mint("herbs", "found", "test")  # 601 amended: no coin purse to refuse now.
	World.put_item(host, host, 1, herbs)
	_check(not World.try_transfer(host, host, 1, counter, 0) and host.slots[1] == "herbs"
		and _main.shop_panel.why_shown() == "the medicine man buys herbs", "herbs in the counter: refused, said why (only their maker buys them)")
	World.items.end(World.take_item(host, host, 1), "gone")
	# A stack sold (722: sacks stack 5): each unit sold and paid, none lost.
	var sacks := [World.items.mint("ore_sack", "found", "test"), World.items.mint("ore_sack", "found", "test")]
	World.put_item(host, host, 1, sacks[0])
	World.put_item(host, host, 1, sacks[1])
	var ore_was := World.stockpile.count(STORE, "ore")
	var gold_was: int = _main.gold
	_check(World.slot_count(host, 1) == 2 and World.try_transfer(host, host, 1, counter, 0) and host.slots[1] == ""
		and World.stockpile.count(STORE, "ore") == ore_was + 10 and _main.gold > gold_was,
		"a stack of 2 sacks sold: both banked (ore +10), paid for, the slot empty (%d -> %d gold)" % [gold_was, _main.gold])
	var sold_gold: int = _main.gold
	_main._save_state()
	_check(Snapshot.load(Net.state_path)["economy"]["purses"].get(me) == sold_gold, "the snapshot keeps the host's gold (%d)" % sold_gold)
	await _test_barter_in_town(host, counter)
	_test_counter_fronted(host, counter, front)
	_test_robber_falls(host)
	await _test_give_in_town(host)
	await _test_town_sheet(host)
	_test_drove()
	_test_makers_command()
	_test_towns_turn_timed()
	remove_child(_main)
	_main.free()
	World.clear_zones()
	World.economy = null
	DirAccess.remove_absolute(Net.state_path)
	Net.state_path = ""
	Net.map_name = ""
	Level.unregister(ZONE)


## The world tick's towns part by its pieces (785 amended (2)): each call in it timed into World.town_parts by
## a piece's name, the towns' turn by its own pieces, their sum within the part.
func _test_towns_turn_timed() -> void:
	print("\n== the towns part's pieces timed, by name (785 amended (2)) ==")
	World.tick_parts.clear()
	World.town_parts.clear()
	World.world_tick(0)
	var named := ["production", "towns: stages told", "economy", "townsfolk", "gossip", "offers", "raid groups", "trade",
		"towns: told", "towns: camps", "towns: herders", "towns: huts", "towns: people", "towns: builds"]
	var missing := named.filter(func(name: String) -> bool: return not World.town_parts.has(name))
	var sum := 0
	for name: String in World.town_parts:
		sum += World.town_parts[name]
	var whole := int(World.tick_parts.get(World.TOWNS_PART, 0))
	_check(missing.is_empty() and whole > 0 and sum <= whole,
		"each call a piece by name, the pieces within the part (%.1f of %.1f ms; missing %s)" % [sum / 1000.0, whole / 1000.0, missing])
	_check(World.town_parts.keys().all(func(name: String) -> bool: return not name.contains("/")),
		"piece names only, no town's (%s)" % [World.town_parts.keys()])
	World.tick_parts.clear()
	World.town_parts.clear()


## 560 amended (2): the town's merchant (Snagfin's worker, as _test_barter_in_town has him) fronting [param counter],
## his body on a free cell beside it, for the rows that trade there.
func _front_counter(counter: Chest) -> Resident:
	if World.production.worker("snagfin").is_empty():
		World.production.add_worker("snagfin", "Snagfin", ["merchant"], STORE, "settled", "merchant")
	var body := _main._spawn({"script": Main.RESIDENT, "shape": "capsule", "name": "Resident_ec_front", "label": "Snagfin, merchant",
		"tile": _main._nearest_free(counter.tile + Vector2i(1, -1))}) as Resident
	body.worker_id = "snagfin"
	body.town = STORE
	body.person = "Snagfin"
	body.trade = "merchant"
	_check(World.counter_fronted(counter) == body, "(Snagfin fronts the test town's counter, at %s)" % [body.tile])
	return body


## 560 amended (2) (TASK 74, the coordinator's ruling; Jeff's rule of 11-05, things go to a person, never a chest): a
## shop's counter trades only while its merchant fronts it (World.counter_fronted: awake, not away, within PERSON_REACH
## of it and in sight), or with him in person, awake. Nobody fronting: the key UNATTENDED, no goods and no rows, and
## nothing moves; asleep, his asleep line. Rows a-h, the counter's remaking work with them (a forge and a smith here).
func _test_counter_fronted(player: Player, counter: Chest, merchant: Resident) -> void:
	print("\n== a shop's counter trades only while its merchant fronts it (560 amended (2)) ==")
	var who: String = player.player_id
	var owner := World.owner_of(player)
	var path := str(counter.get_path())
	var others: Array = World.shop_merchants(counter).filter(func(body: Resident) -> bool: return body != merchant)
	for body: Resident in others:
		World.despawn(body)  # Snagfin's own body, settled here by _test_barter_in_town: one merchant for these rows.
	World._relocate(player, Vector2i(5, 3))
	World._relocate(merchant, _main._nearest_free(counter.tile + Vector2i(1, -1)))
	_check(World.shop_merchants(counter) == [merchant], "(one merchant for the rows; %d other bodies of his put away)" % others.size())
	var post := merchant.tile
	var stand := player.tile
	World.towns._town(STORE)["buildings"]["forge"] = {"kind": "forge", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	World.production.add_worker("smith:fronted", "Odo", ["smith"], STORE, "test")
	World.production.add_workshop(STORE + ":forge", "smith", STORE)
	World.production.assign(STORE + ":forge", "smith:fronted")
	var to_id: String = Items.reforge_targets("dagger")[0]
	var cost := Items.reforge_cost("dagger", to_id)
	for what: String in cost["from"]:
		World.stockpile.deposit(STORE, what, (int(cost["from"][what]) + 1) * 3)
	World.add_gold(who, 500, "test")
	var shelf := func() -> int:
		var kit := World.items.mint("bandaging_kit", "made", "test")
		World.stockpile.stock_shop(STORE, kit, "Snagfin", "snagfin")
		return kit
	var clear := func() -> void:
		for slot in player.slots.size():
			if World.slot_uid(player, slot) != 0:
				World.items.end(World.take_item(player, player, slot), "gone")
	var named := func(_slot: int) -> int:  # A named dagger in the first free pack slot.
		var uid := World.items.mint("dagger", "made", "test")
		for slot: int in World.pack_slots(player):
			if str(player.slots[slot]).is_empty():
				World.put_item(player, player, slot, uid)
				break
		World.items.set_name(uid, {"form": "holder_possessive", "holder": "Bo", "who": owner, "made_step": World.steps, "text": "Bo's dagger"}, "")
		return uid
	var party: Array[String] = []
	var heard := func(kind: String, data: Dictionary) -> void:
		if kind == "party":
			party.append(str(data.get("text", "")))
	Net.message_received.connect(heard)
	clear.call()
	# a. He fronts it: the look, a trade, a buy, a sale on the counter and its remaking work all go.
	var kit: int = shelf.call()
	World.command(player, "barter", {"shop": path})
	var asks := 0
	for each: Dictionary in _main.barter_data.get("goods", []):
		if int(each["uid"]) == kit:
			asks = int(each["price"])
	var gold := World.gold_of(who)
	World.command(player, "trade", {"shop": path, "give": [], "take": [kit], "gold": -asks})
	var traded: bool = _main.barter_data.get("why") == "" and World.slot_of_unit(player, kit) >= 0 and World.gold_of(who) == gold - asks
	var kit2: int = shelf.call()
	var bought := World.try_buy(player, counter, kit2)
	clear.call()
	var sack := World.items.mint("sword", "made", "test")  # Gear on the counter, sold onto the shelf (the store is full of ore).
	World.put_item(player, player, 2, sack)
	var sold := World.try_transfer(player, player, 2, counter, 0) and World.slot_of_unit(player, sack) < 0
	var first: int = named.call(0)
	World.command(player, "counter", {"counter": path, "do": "look"})
	var listed: bool = _main.counter_data.get("why") == "" and not (_main.counter_data.get("jobs", []) as Array).is_empty()
	var ordered := World.counter_order(player, counter, World.slot_of_unit(player, first), "reforge", to_id)
	_check(World.counter_fronted(counter) == merchant and asks > 0 and traded and bought and sold and listed and ordered == "",
		"a. he fronts it: the look prices the kit (%d), a trade, a buy and a sale on the counter move, the remaking listed and ordered (%s; %s)" % [asks, ordered,
			[traded, bought, sold, listed]])
	# e, first half: a thing done at the forge waits for them (as a finished job leaves it, held for its owner).
	clear.call()
	var waits: int = named.call(0)
	World.take_item(player, player, 0)
	var record := World.towns._town(STORE)
	if not record.get("held_for") is Dictionary:
		record["held_for"] = {}
	record["held_for"][owner] = [waits]
	_check(waits in World.towns.held(STORE, owner), "e. a thing done at the forge waits for them at the counter")
	# b. He walks 6 cells off, awake: the counter is unattended, every press refused, nothing moved, nothing said.
	var far := Vector2i(-1, -1)  # The free cell farthest from the counter with a free one beside it: out of its reach.
	for y in 10:
		for x in 14:
			var cell := Vector2i(x, y)
			var beside := World.DIRECTIONS.any(func(direction: Vector2i) -> bool: return World.is_free(cell + direction))
			if World.is_free(cell) and beside and (far.x < 0 or World.distance(cell, counter.tile) > World.distance(far, counter.tile)):
				far = cell
	World._relocate(merchant, far)
	var kit3: int = shelf.call()
	gold = World.gold_of(who)
	party.clear()
	World.command(player, "barter", {"shop": path})
	var look_why := str(_main.barter_data.get("why"))
	var goods: Array = _main.barter_data.get("goods", [])
	World.command(player, "trade", {"shop": path, "give": [], "take": [kit3], "gold": -asks})
	var trade_why := str(_main.barter_data.get("why"))
	World.command(player, "counter", {"counter": path, "do": "look"})
	var counter_why := str(_main.counter_data.get("why"))
	var rows := (_main.counter_data.get("jobs", []) as Array).size() + (_main.counter_data.get("waiting", []) as Array).size()
	var dagger: int = named.call(1)
	var order_why := World.counter_order(player, counter, World.slot_of_unit(player, dagger), "reforge", to_id)
	var collect_why := World.counter_collect(player, counter, waits)
	var sack2 := World.items.mint("sword", "made", "test")
	World.put_item(player, player, 2, sack2)
	var sold2 := World.try_transfer(player, player, 2, counter, 0)
	_check(far.x >= 0 and merchant.tile == far and World.distance(far, counter.tile) > World.PERSON_REACH and World.counter_fronted(counter) == null and look_why == World.UNATTENDED and goods.is_empty()
		and trade_why == World.UNATTENDED and kit3 in World.stockpile.shop(STORE) and World.gold_of(who) == gold and not World.try_buy(player, counter, kit3)
		and counter_why == World.UNATTENDED and rows == 0 and order_why != "" and World.slot_of_unit(player, dagger) >= 0
		and collect_why != "" and World.slot_of_unit(player, waits) < 0 and not sold2 and World.slot_of_unit(player, sack2) >= 0 and party.is_empty(),
		"b. he walks off, awake: look, trade, buy, the counter's look, order and collect, a sale on the counter: all refused, nothing moved, nothing said (%s, %s, %s, %s, %s, %s)"
			% [look_why, trade_why, counter_why, order_why, collect_why, party])
	# e, second half: the next morning he fronts it again, and the thing is collected from him.
	World._relocate(merchant, post)
	clear.call()
	_check(World.counter_collect(player, counter, waits) == "" and World.slot_of_unit(player, waits) >= 0,
		"e. he is back at his counter: the thing left at the forge is collected")
	# h. Within reach but a wall between: not fronting.
	var wall := Vector2i(-1, -1)
	for direction: Vector2i in World.DIRECTIONS:
		var beyond: Vector2i = counter.tile + direction * 2
		if World.is_free(counter.tile + direction) and World.is_free(beyond):
			wall = counter.tile + direction
			World._relocate(merchant, beyond)
			break
	World._solid[wall] = true
	var walled := World.counter_fronted(counter)
	World._solid.erase(wall)
	_check(wall != Vector2i(-1, -1) and walled == null and World.counter_fronted(counter) == merchant,
		"h. within reach with a wall between: not fronting; the wall gone, fronting (%s)" % [wall])
	# c. Asleep at his post: unattended and his asleep line said; in person with him asleep, refused too.
	var hour := DayNight.hour(DayNight.now())
	DayNight.set_hour(2.0)
	merchant.places["bed"] = Rect2i(merchant.tile, Vector2i.ONE)
	merchant.activity = "sleep"
	party.clear()
	World.command(player, "barter", {"shop": path})
	var asleep_why := str(_main.barter_data.get("why"))
	var lines: Array = Townsfolk.rules().get("asleep", [])
	var said := party.size() == 1 and lines.any(func(line: Variant) -> bool: return party[0] == str(line) % "Snagfin")
	World._relocate(merchant, far)
	for direction: Vector2i in World.DIRECTIONS:  # Beside him, far from the counter.
		if World.is_free(far + direction):
			World._relocate(player, far + direction)
			break
	var in_person := World.in_person(player, merchant) and not World.reaches(player, counter)
	_check(merchant.sleeping() and asleep_why == World.UNATTENDED and said and in_person and not World.barter_reach(player, counter),
		"c. asleep: the counter unattended, his asleep line said (%s); met in person asleep, refused (in person %s)" % [party, in_person])
	merchant.activity = ""
	merchant.places.erase("bed")
	DayNight.set_hour(hour)
	# d. Awake away from his counter, a player in person with him: the barter goes.
	World.command(player, "barter", {"shop": path})
	_check(not World.reaches(player, counter) and World.in_person(player, merchant) and _main.barter_data.get("why") == "",
		"d. awake, met in person away from his counter: the barter goes (%s)" % _main.barter_data.get("why"))
	# f. A look while he fronts it, then he walks off, then the trade: refused, nothing moved.
	World._relocate(merchant, post)
	World._relocate(player, stand)
	var kit4: int = shelf.call()
	World.command(player, "barter", {"shop": path})
	var open_why := str(_main.barter_data.get("why"))
	World._relocate(merchant, far)
	gold = World.gold_of(who)
	World.command(player, "trade", {"shop": path, "give": [], "take": [kit4], "gold": -asks})
	_check(open_why == "" and _main.barter_data.get("why") == World.UNATTENDED and kit4 in World.stockpile.shop(STORE) and World.gold_of(who) == gold,
		"f. the window open, he walks off, then the trade: refused, nothing moved (%s)" % _main.barter_data.get("why"))
	# g. A temple's counter, nobody at it: its work as before.
	counter.temple = true
	counter.shop = false
	_check(World.counter_reach(player, counter) and World.counter_view(player, counter)["kind"] == "temple",
		"g. a temple's counter with no keeper near: its work as before")
	counter.temple = false
	counter.shop = true
	World._relocate(merchant, post)
	World._relocate(player, stand)
	clear.call()
	World.production.remove_worker("smith:fronted")
	Net.message_received.disconnect(heard)


## Barter at the counter (decision 560): the "barter" message, a trade all
## or nothing through the "trade" command, grave goods fenced.
func _test_barter_in_town(host: Player, counter: Chest) -> void:
	print("
== in a town: barter at the counter ==")
	World.take_item(host, host, 1)
	# Starter gear (736): no counter takes it back.
	var starter := World.items.mint("sword", "made", "test")
	World.mark_starter(starter)
	World.put_item(host, host, 1, starter)
	World.command(host, "trade", {"shop": str(counter.get_path()), "give": [starter], "take": [], "gold": 0})
	_check(_main.barter_data.get("why") == World.STARTER_REFUSED and host.slots[1] == "sword", "starter gear: refused (%s)" % _main.barter_data.get("why"))
	# 986 (TASK 77): the window is told so: the starter row carries "refused", though "buys" prices swords.
	World.command(host, "barter", {"shop": str(counter.get_path())})
	var starter_rows: Array = _main.barter_data.get("pack", []).filter(func(row: Dictionary) -> bool: return int(row["uid"]) == starter)
	_check(starter_rows.size() == 1 and starter_rows[0].get("refused") == World.STARTER_REFUSED
			and not _main.barter_data.get("pack", []).any(func(row: Dictionary) -> bool: return int(row["uid"]) != starter and row.has("refused")),
		"the barter's pack row of starter gear: refused, its why; no other row marked (986; %s)" % [starter_rows])
	World.take_item(host, host, 1)
	# 986 (TASK 77 tail): the counter's barter says where what it won't take goes, as a person's offers do: a starter
	# bandaging kit to the stall's keeper, who does take it from the pack (Donate, for nothing).
	var vendor_had: Dictionary = World.economy.rules.get("vendor", {}).duplicate(true)
	World.economy.rules["vendor"] = {"towns": [STORE], "name": "Rolf", "price": 1, "wares": []}
	var starter_kit := World.items.mint("bandaging_kit", "made", "test")
	World.mark_starter(starter_kit)
	World.put_item(host, host, 1, starter_kit)
	World.command(host, "barter", {"shop": str(counter.get_path())})
	var points: Variant = _main.barter_data.get("points")
	var rolf_takes: Array = _main.person_takes(host, Offers.VENDOR + STORE).filter(func(row: Dictionary) -> bool: return int(row["uid"]) == starter_kit)
	_check(points is Dictionary and str(points.get("bandaging_kit", "")) == "That goes to Rolf at the stall."
			and rolf_takes.size() == 1 and bool(rolf_takes[0].get("starter", false)) and int(rolf_takes[0]["gold"]) == 0,
		"a starter kit at the counter: its barter's points say it goes to Rolf at the stall, and Rolf takes it (986; %s, %s)" % [points, rolf_takes])
	World.economy.rules["vendor"] = vendor_had
	World.take_item(host, host, 1)
	var kit := World.items.mint("bandaging_kit", "made", "test")
	World.stockpile.stock_shop(STORE, kit, "Wren", "wren")
	var ore := World.items.mint("ore_sack", "found", "test")
	World.items.mark_grave(ore, "Altar")
	World.put_item(host, host, 1, ore)
	World.command(host, "barter", {"shop": str(counter.get_path())})
	var told: Dictionary = _main.barter_data
	_check(told.get("fence") == "" and told.get("fenced", {}).is_empty(), "a counter not the fence's: no fence, nothing fenced (586)")
	var grave_rows: Array = told.get("pack", []).filter(func(row: Dictionary) -> bool: return int(row["uid"]) == ore)
	_check(grave_rows.size() == 1 and grave_rows[0].get("refused") == Economy.fence_refuses(""),
		"grave goods at a counter not the fence's: the row says refused, \"%s\" (986; %s)" % [Economy.fence_refuses(""), grave_rows])
	World.command(host, "trade", {"shop": str(counter.get_path()), "give": [ore], "take": [], "gold": 0})
	_check(_main.barter_data.get("why") == "won't buy that" and host.slots[1] == "ore_sack", "grave goods: won't buy (%s)" % _main.barter_data.get("why"))
	# Snagfin keeps this counter for the test (his settled entry moved here), by night.
	var days: Dictionary = Townsfolk.days().duplicate(true)
	days["settled"]["snagfin"]["town"] = STORE
	days["settled"]["snagfin"]["home"] = [counter.tile.x, counter.tile.y]
	Townsfolk.use_days(days)
	if World.production.worker("snagfin").is_empty():
		World.production.add_worker("snagfin", "Snagfin", ["merchant"], STORE, "settled", "merchant")
	var was_steps := World.steps
	while DayNight.daylight(World.steps) >= DayNight.DARK_LIGHT:
		World.steps += 600
	World.command(host, "barter", {"shop": str(counter.get_path())})
	told = _main.barter_data
	var paid := int(told.get("buys", {}).get("ore_sack", {}).get("gold", 0))
	var fenced := int(told.get("fenced", {}).get(ore, 0))
	var asks := 0
	for each: Dictionary in told.get("goods", []):
		if int(each["uid"]) == kit:
			asks = int(each["price"])
	_check(told.get("fence") == "night" and told.get("town") == STORE and paid > 0 and fenced == Economy.fenced(paid) and asks > 0
		and told.get("pack", []).any(func(each: Dictionary) -> bool: return int(each["uid"]) == ore and int(each["slot"]) == 1),
		"the message: the kit asked %d, the sack's %d fenced to %d, the sack in the pack at slot 1 (%s)" % [asks, paid, fenced, told])
	var gold := World.gold_of(host.player_id)
	World.command(host, "trade", {"shop": str(counter.get_path()), "give": [ore], "take": [kit], "gold": fenced - asks + 1})
	_check(_main.barter_data.get("why") == "the prices have moved" and host.slots[1] == "ore_sack" and World.gold_of(host.player_id) == gold,
		"a stale sum: refused, nothing moved (%s)" % _main.barter_data.get("why"))
	World.command(host, "trade", {"shop": str(counter.get_path()), "give": [ore], "take": [kit], "gold": fenced - asks})
	_check(_main.barter_data.get("why") == "" and World.gold_of(host.player_id) == gold + fenced - asks
		and World.slot_of_unit(host, kit) >= 0 and ore not in World.slot_uids(host) and kit not in World.stockpile.shop(STORE),
		"traded: the sack banked, the kit in the pack, %d gold (%s, %d)" % [gold + fenced - asks, Array(host.slots), World.gold_of(host.player_id)])
	# 856 amended (1), M3: the reply says what moved, and the player is told by floats.
	var kit_id: String = World.items.id_of(kit)
	_check(_main.barter_data.get("sold") == [{"id": "ore_sack", "count": 1, "gold": fenced}] and _main.barter_data.get("bought") == [{"id": kit_id, "count": 1, "gold": asks}],
		"the reply carries sold and bought (%s, %s)" % [_main.barter_data.get("sold"), _main.barter_data.get("bought")])
	var floats: Array = _main.rewards_given.slice(-2).map(func(each: Dictionary) -> Dictionary: return each["data"])
	_check(floats.size() == 2 and floats[0]["track"] == "gold" and int(floats[0]["amount"]) == fenced and str(floats[0]["words"]) == "Sold %s for %d gold" % [Main.thing_words("ore_sack", 1), fenced]
		and floats[1]["track"] == "item" and int(floats[1]["amount"]) == 1 and str(floats[1]["words"]).begins_with("Bought "), "and floated: the gold for the sale, the thing for the purchase (%s)" % [floats])
	_check(Main.thing_words("fish", 2) == "2 perch" and Main.thing_words("sword", 1) == "a sword" and Main.thing_words("sword", 2) == "2 swords"
		and Main.trade_done({"sold": [{"id": "fish", "gold": 1}, {"id": "fish", "gold": 1}], "bought": []}) == {"sold": [{"id": "fish", "count": 2, "gold": 2}], "bought": []},
		"the words: 2 perch, a sword, 2 swords; units counted by kind")
	# Playtest's TASK 64 run: the Store's foot said "Sold 2 sack of ores for 40 gold."; a name with a measure is counted by it.
	var ores := BarterPanel.sale_words("", "ore_sack", 2, 40)
	_check(Main.thing_words("ore_sack", 2) == "2 sacks of ore" and ores == "Sold 2 sacks of ore for 40 gold." and Main.thing_words("wood_bundle", 3) == "3 bundles of wood"
		and Main.thing_words("herbs", 2) == "2 bunches of herbs", "a measure counted: %s; %s; %s; %s" % [Main.thing_words("ore_sack", 2), ores, Main.thing_words("wood_bundle", 3), Main.thing_words("herbs", 2)])
	World.command(host, "barter", {"shop": str(counter.get_path())})
	_check(not _main.barter_data.has("sold") and not _main.barter_data.has("bought"), "a plain look carries neither")
	while DayNight.daylight(World.steps) < DayNight.DARK_LIGHT:
		World.steps += 600
	World.command(host, "barter", {"shop": str(counter.get_path())})
	_check(_main.barter_data.get("fence") == "day", "by day his counter says so (%s)" % _main.barter_data.get("fence"))
	World.steps = was_steps
	Townsfolk.use_days({})
	World._relocate(host, Vector2i(11, 7))
	World.command(host, "barter", {"shop": str(counter.get_path())})
	_check(_main.barter_data.get("why") == "too far from the counter", "away from the counter and any merchant: too far")
	await get_tree().process_frame


## A robber falls in the barrow (580, economy's side; the test's zone stands
## for it): his share of the band's purse lies where he fell as coin purses.
func _test_robber_falls(host: Player) -> void:
	print("
== a grave robber falls with gold on him ==")
	World.economy.rules["robbers"] = Production.read_rules(Economy.PATH)["robbers"].duplicate(true)
	World.economy.rules["robbers"]["barrow"] = World.zone.name
	var robbers: Array[GridEntity] = []
	for i in 2:
		robbers.append(_main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "kind": "robber", "name": "Robber%d" % i,
			"tile": _main._nearest_free(host.tile + Vector2i(3 + i, 2))}))
	_check(robbers.all(func(each: GridEntity) -> bool: return each != null), "two robbers stand")
	World.economy.band_add(World.zone.name, 50, "test")
	var at := robbers[0].tile
	World.damage(robbers[0], 999)
	_check(World.ground_gold(at) == 25 and World.economy.band_gold(World.zone.name) == 25 and not "coin_purse" in World.ground_at(at),
		"one of two falls: 25 gold where he fell, a count (601 amended), 25 left the band (%d)" % World.ground_gold(at))
	var none: GridEntity = _main._spawn({"script": "res://sim/monster.gd", "shape": "capsule", "kind": "skeleton", "name": "Bones",
		"tile": _main._nearest_free(host.tile + Vector2i(-3, 2))})
	var bones_at: Vector2i = none.tile
	var before := World.ground_gold(bones_at)
	World.damage(none, 999)
	_check(World.ground_gold(bones_at) == before and World.economy.band_gold(World.zone.name) == 25,
		"a skeleton carries none of it (%d)" % World.ground_gold(bones_at))
	World.damage(robbers[1], 999)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])


## 284 amended (3) (TASK 9, the coordinator's call, 2026-11-19): a server print carries no player's id. A
## whole id, alone or after a ledger's kind ("debt:<id>", a purse's "companion:<id>"), is printed as
## Companion.tag of it, the per-boot "#n" its companion is logged by (a count kept in memory); a
## companion staying in a town by the same tag, read from Production's workers, whatever zone the
## World holds. The ledger keeps by and from as written. Each row fails on main before it: these
## lines printed the id there.
class _Printed extends Logger:
	var lines: Array[String] = []

	func _log_message(message: String, _error: bool) -> void:
		lines.append(message)


func _test_print_names() -> void:
	print("\n== the economy's printed lines: no player's id; a staying companion by her player's tag ==")
	var economy := _fresh()
	var pid := "0f1e2d3c-4b5a-4968-8776-655443322110"  # A made-up id, Net.new_uuid's form.
	var tag := Companion.tag(pid)
	_check(Stockpile.log_name("debt:" + pid) == "debt:" + tag and Stockpile.log_name(pid) == tag
		and Stockpile.log_name("companion:" + pid) == "companion:" + tag and Stockpile.log_name("player:" + pid) == "player:" + tag and Stockpile.log_name("folk:bram") == "folk:bram"
		and Stockpile.log_name("given:" + pid) == "given:" + tag and Stockpile.log_name("companion:Wren") == "companion:Wren"
		and Stockpile.log_name("test") == "test", "a ledger's by: a whole id, alone or after its kind, as its tag; any other as it is")
	var short := "dev-host9"  # A made-up id of no uuid shape, as the server takes (net.gd: up to 64 letters).
	_check(Stockpile.log_name("debt:" + short) == "debt:" + Companion.tag(short) and Stockpile.log_name("sale:" + short) == "sale:" + Companion.tag(short)
		and Stockpile.log_name("player:" + short) == "player:" + Companion.tag(short) and Stockpile.log_name("sale:trader") == "sale:trader"
		and Stockpile.log_name("given:" + short) == "given:" + short and not Companion.tag(short) in [tag, ""],
		"after debt:, sale: or player: any id is tagged (sale:trader as it is); elsewhere only the uuid's shape")
	var upper := pid.to_upper()  # One key, one tag: the id as held, at a direct site and through masked alike.
	_check(Companion.tag(upper) != tag and Stockpile.log_name("debt:" + upper) == "debt:" + Companion.tag(upper)
		and World.mask_ids("paid by %s." % upper) == "paid by %s." % Companion.tag(upper),
		"an id in capitals: one tag at a direct site, in a ledger's by and through masked (%s, %s)" % [Companion.tag(upper), tag])
	var work := economy.production
	work.add_worker("companion:Wren", "Wren", ["farmer"], TOWN, "companion:Wren")
	work.set_origin("companion:Wren", "companion:" + pid)
	work.add_worker("companion:Ash", "Ash", ["farmer"], TOWN, "companion:Ash")
	_check(work.log_name("companion:Wren") == tag and work.log_name("bram") == "Bram" and work.log_name("companion:Ash").begins_with("#")
		and work.log_name("companion:Ash") != tag, "a staying companion by her player's tag, one with no player known by a number of her own; a resident by name")
	work.add_worker("priest:" + TOWN, "Osric", ["priest"], TOWN, "appointed")
	work.add_workshop(TOWN + ":temple", "priest", TOWN)
	work.assign(TOWN + ":temple", "priest:" + TOWN)
	var printed := _Printed.new()
	var was: Production = World.production
	World.production = work  # Not the zone's: the World's zone holds no companion here.
	OS.add_logger(printed)
	economy.add_gold(pid, 20, "test")
	work.set_loan("bram", 8.0)
	var paid := economy.pay_loan(pid, "bram", 8)
	var player_back := work.open_return(TOWN + ":temple", pid, "player")
	var hers_back := work.open_return(TOWN + ":temple", pid, "companion")
	var stayer_back := work.open_return(TOWN + ":temple", "companion:Wren", "resident")
	economy.stockpile.deposit(TOWN, "gold", 3, "folk:companion:Wren", "Wren bought food from the store for 3 gold")
	OS.remove_logger(printed)
	World.production = was
	var said := "\n".join(printed.lines)
	_check(paid == 8 and player_back > 0 and hers_back > 0 and stayer_back > 0, "the loan paid, three returns opened")
	_check(not pid in said.to_lower() and not pid.left(8) in said.to_lower(), "no printed line carries the id or its first letters:\n%s" % said)
	_check(("[stockpile] 8 gold banked at %s," % TOWN) in said and not "debt to the town" in said and not "debt:" in said,
		"the debt's banking: what, how many and where; no by and no from (835 amended (10))")
	_check(said.count("%s (player) to be brought back" % tag) == 1 and said.count("%s (companion) to be brought back" % tag) == 1
		and said.count("%s (resident) to be brought back" % tag) == 1, "a player, their companion and their staying companion brought back: one tag, the pair's")
	_check(not "Wren" in said and ("[stockpile] 3 gold banked at %s," % TOWN) in said and not "bought food" in said,
		"a staying companion's banking: no name, no by and no from, with the World's zone not hers (835 amended (10))")
	var last: Dictionary = economy.stockpile.ledger(TOWN).back()
	_check(last["by"] == "folk:companion:Wren" and last["from"] == "Wren bought food from the store for 3 gold", "the ledger keeps by and from as written (%s)" % [last])


## Giving gold (decision 614): a transfer between records, both logs naming
## the other; nothing for too much, none, or to oneself; a companion's purse.
func _test_give_gold() -> void:
	print("
== giving gold ==")
	var economy := _fresh()
	economy.add_gold("a", 30, "test")
	_check(economy.give_gold("a", "b", 12, "Ann", "Bo") == 12 and economy.gold("a") == 18 and economy.gold("b") == 12,
		"12 gold from Ann to Bo, no more and no less in the world")
	_check(economy.gold_log("a").back()["why"] == "gave to Bo" and economy.gold_log("b").back()["why"] == "given by Ann", "each log names the other")
	_check(economy.give_gold("a", "b", 19) == 0 and economy.give_gold("a", "b", 0) == 0 and economy.give_gold("a", "a", 5) == 0 and economy.gold("a") == 18,
		"nothing for more than she has, for none, or to herself")
	var pet := Economy.companion_purse("a")
	_check(pet == "companion:a" and economy.give_gold("a", pet, 8) == 8 and economy.give_gold(pet, "a", 3) == 3 and economy.gold(pet) == 5,
		"a companion's purse, given to and taken from")
	var again := Economy.new(economy.to_dict(), economy.stockpile, economy.production, economy.clock, RULES, func() -> Dictionary: return CATALOG)
	_check(again.gold(pet) == 5, "her purse saved")


## The town sheet (624, economy's side): the "town_sheet" command answered
## for the host's own town, its officials, needs and next stage, and refused
## for a town they don't know.
func _test_town_sheet(host: Player) -> void:
	print("
== the town sheet ==")
	World.towns.move_in(STORE, "aldo", "Aldo", "priest")
	World.production.set_owed("aldo", 3)
	var sheet: Dictionary = _main.ask_town_sheet(host, {"town": STORE})
	_check(not sheet.has("why") and sheet["treasury"] == World.stockpile.count(STORE, "gold") and sheet["population"] == World.towns.residents(STORE).size(),
		"answered for the host's town: its treasury and people (%s)" % sheet.get("why", ""))
	_check(sheet["officials"].any(func(each: Dictionary) -> bool: return each["name"] == "Aldo" and each["trade"] == "priest" and not each["paid"]),
		"the priest an official, owed so not paid (%s)" % [sheet["officials"]])
	var wood: Array = sheet["needs"].filter(func(each: Dictionary) -> bool: return each["id"] == "wood")
	var want := int(World.economy.rules["comfort"]["wood"])
	_check(wood.size() == 1 and wood[0]["bring"] == want - World.stockpile.count(STORE, "wood") and not sheet["needs"].any(func(each: Dictionary) -> bool: return each["id"] == "gold"),
		"wood wanted, as much as comfort lacks; gold never a need (%s)" % [sheet["needs"]])
	var next: Dictionary = sheet["next_stage"]
	_check(not next.is_empty() and next["needs"] == World.towns.stage_short(STORE, World.economy.rules["stages"][World.economy.rules["stages"].map(func(each: Dictionary) -> String: return each["name"]).find(next["stage"])]),
		"the next stage and what it lacks (%s)" % [next])
	_check(sheet["mood"] in ["safe", "uneasy", "on guard"] and sheet["season"] != "" and sheet["sought"] is Array, "the mood, season and sought")
	_check(sheet["strain"] == World.towns.strain(STORE) and sheet["strain"].has("days") and sheet["strain"].has("why"), "its strain toward falling (649): %s" % [sheet["strain"]])
	_check(_main.ask_town_sheet(host, {"town": "nowhere/store"}).get("why") == "you don't know that town", "a town they don't know: refused")
	await _test_town_window(host)
	_test_person_takes(host)
	_test_trophies(host)
	_test_charm_inputs(host)
	_test_truffles(host)
	_test_admin_stock(host)
	_test_admin_damage()
	_test_admin_owe(host)


## 826 amended (1): a Give row's gold is what the give pays (playtest's joined storearrive: herbs
## quoted 1 at Rolf's, banked unpaid). Every raw a player can carry, one at a time, given to its
## taker: the purse gains exactly the row's gold; herbs (maker_only) quote 0 and pay 0.
func _test_rows_pay_what_they_quote(host: Player, me: String) -> void:
	var checked: Array[String] = []
	var wrong: Array[String] = []
	var cat := Items.all()
	var ids: Array = cat.keys()
	ids.sort()
	for id: String in ids:
		var yields := Items.yield_of(id)
		if yields.is_empty() or str(yields.keys()[0]) == "gold" or str(yields.keys()[0]) not in Stockpile.RESOURCES:
			continue
		var raw := str(yields.keys()[0])
		var taker: String = _main.receiver_for(STORE, raw)
		if taker.is_empty() or not _main._hand_item(me, id, "test"):
			continue
		var rows: Array = _main.person_takes(host, taker).filter(func(row: Dictionary) -> bool: return row["what"] == id)
		if rows.is_empty():
			World.consume(host, World.slot_uid(host, Array(host.slots).find(id)), "test")
			continue
		var quote := int(rows[0]["gold"])
		var gold := World.gold_of(me)
		var who_name := "Rolf" if taker.begins_with(Offers.VENDOR) else str(World.production.worker(taker).get("name", ""))
		var given: Array = _main.give_to(host, taker, who_name, [int(rows[0]["uid"])])
		if given.is_empty():
			continue
		checked.append("%s %d" % [id, quote])
		if World.gold_of(me) - gold != quote:  # The row's gold is its whole stack's; the give gives the stack.
			wrong.append("%s quoted %d, paid %d" % [id, quote, World.gold_of(me) - gold])
	_check(wrong.is_empty() and checked.size() >= 4 and checked.any(func(each: String) -> bool: return each.begins_with("herbs ") or each.begins_with("herb")),
		"every raw's row quotes what its give pays (%s; wrong: %s)" % [checked, wrong])
	_check(World.economy.bank_price(STORE, me, "herbs", 1) == 0 and _main.give_outcome(STORE, me, "herbs", 1)["gold"] == 0,
		"herbs, only their maker buys: the row and the bank both 0")


## 856 (the coordinator's go): the stall's keeper takes fish at the store's
## price beside its own takers; the pointer and the takers name him; paid in
## full, banked in the larder, thanked as a hand-in. Without vendor.takes,
## as before.
func _test_keeper_takes_fish(host: Player, me: String) -> void:
	var rule: Dictionary = World.economy.rules["vendor"]
	_check(not _main.keeper_takes(STORE, "fish"), "no vendor.takes: the keeper takes no fish")
	rule["takes"] = ["fish"]
	for i in 3:
		_main._hand_item(me, "fish", "test")
	var rows: Array = _main.person_takes(host, Offers.VENDOR + STORE).filter(func(row: Dictionary) -> bool: return row["what"] == "fish")
	var pays := World.economy.bank_price(STORE, me, "fish", 1)
	_check(rows.size() == 1 and int(rows[0]["count"]) == 3 and rows[0]["raw"] == "fish" and int(rows[0]["gold"]) == 3 * pays and pays >= 1,
		"the keeper takes the perch, the whole stack, at the store's price (%d each; %s)" % [pays, rows])
	_check(_main.depot_pointer(STORE, "fish") == "That goes to Rolf at the stall.", "the pointer names him (%s)" % _main.depot_pointer(STORE, "fish"))
	_check(str(_main.takers_of(STORE).get("takers", {}).get("fish", {}).get("trade", "")) == "vendor", "the takers name him for fish (%s)" % [_main.takers_of(STORE).get("takers", {}).get("fish", {})])
	var gold := World.gold_of(me)
	var larder := World.stockpile.count(STORE, "fish")
	var given: Array = _main.give_to(host, Offers.VENDOR + STORE, "Rolf", [int(rows[0]["uid"])] if not rows.is_empty() else [])
	var thanks: Dictionary = _main.rewards_given.filter(func(each: Dictionary) -> bool: return each["player"] == me and each["data"]["track"] == "item").back()["data"]
	_check(given.size() == 3 and World.count_of(host, "fish") == 0 and World.gold_of(me) == gold + 3 * pays and World.stockpile.count(STORE, "fish") == larder + 3
		and str(thanks.get("words", "")).begins_with("Rolf takes") and int(thanks.get("gold", 0)) == 3 * pays,
		"given to Rolf: banked in the store, paid in full, thanked (%d given; %s)" % [given.size(), thanks])
	_check(_main._keeper_took_raw(Offers.VENDOR + STORE, _main._given_ids), "the keeper's word follows a fish he took (%s)" % [_main._given_ids])
	rule.erase("takes")
	# A stall buy floats as a counter's does (M3); his first rod in the offer's own words, never "for 0 gold".
	_main._trade_told(host, {"bought": [{"id": "fishing_rod", "count": 1, "gold": 0}]})
	var free_float: Dictionary = _main.rewards_given.back()["data"]
	_check(str(free_float.get("words", "")) == "Got a fishing rod, free" and str(free_float.get("track", "")) == "item" and str(free_float.get("trade", "")) == "bought",
		"the first rod's float: voice's free words, no gold in it, marked a trade (%s)" % [free_float])
	_test_held_take(host, me)


## 835 amended (9), playtest's W6 (a player's companion working as Umbrage's smith, and Rolf refused the
## sacks: "Ore goes to the smith, at the forge."): economy.json's vendor.takes has ore, so with a smith home,
## a resident's worker or a companion's, the stall's keeper still quotes and takes a sack of ore at the
## store's price, banked in the town's store as any hand-in (World.handed_in), and the pointer names him.
func _test_keeper_takes_ore(host: Player, me: String) -> void:
	var rule: Dictionary = World.economy.rules["vendor"]
	var shipped: Array = Production.read_rules(Economy.PATH)["vendor"].get("takes", [])
	_check("ore" in shipped, "economy.json's vendor.takes has ore (%s)" % [shipped])
	var handed := []
	var hear := func(place: String, _who: String, what: String, count: int, raw: bool, _short: float, _paid: int, _depot: bool) -> void:
		if raw and what == "ore":
			handed.append([place, count])
	World.handed_in.connect(hear)
	rule["takes"] = shipped.duplicate()
	rule["takes_say"] = Production.read_rules(Economy.PATH)["vendor"].get("takes_say")
	for smith: Array in [["ec_ore_smith", "a resident's worker"], ["companion:Cael", "a companion working as smith (W6)"]]:
		World.production.add_worker(smith[0], "Odo" if smith[0] == "ec_ore_smith" else "Cael", ["smith"], STORE,
			"placeholder" if smith[0] == "ec_ore_smith" else smith[0])
		var receiver: String = smith[0] if smith[0] == "ec_ore_smith" else Offers.VENDOR + STORE  # 835 amended (10): she is never the one.
		_check(_main.receiver_for(STORE, "ore") == receiver, "%s is home: ore's receiver is %s (%s)" % [smith[1], receiver, _main.receiver_for(STORE, "ore")])
		_main._hand_item(me, "ore_sack", "test")
		var rows: Array = _main.person_takes(host, Offers.VENDOR + STORE).filter(func(row: Dictionary) -> bool: return row["what"] == "ore_sack")
		_check(rows.size() == 1 and rows[0]["raw"] == "ore" and int(rows[0]["gold"]) >= 1,
			"%s home: the keeper quotes the sack at the store's price (%s)" % [smith[1], rows])
		_check(_main.depot_pointer(STORE, "ore_sack") == "That goes to Rolf at the stall.", "%s home: the pointer names Rolf (%s)" % [smith[1], _main.depot_pointer(STORE, "ore_sack")])
		var gold := World.gold_of(me)
		var store := World.stockpile.count(STORE, "ore")
		handed.clear()
		var given: Array = _main.give_to(host, Offers.VENDOR + STORE, "Rolf", [int(rows[0]["uid"])] if not rows.is_empty() else [])
		_check(given.size() == 1 and World.count_of(host, "ore_sack") == 0 and World.gold_of(me) == gold + (int(rows[0]["gold"]) if not rows.is_empty() else -1)
			and World.stockpile.count(STORE, "ore") == store + 5 and handed == [[STORE, 5]],
			"%s home: given to Rolf, 5 ore banked in the town's store, paid what was quoted, handed_in fired (ore %d -> %d; %s)"
				% [smith[1], store, World.stockpile.count(STORE, "ore"), handed])
		_check(_main._keeper_takes_line(Offers.VENDOR + STORE, _main._given_ids) == ORE_SAY and _main._given_ids == ["ore_sack"],
			"%s home: Rolf's ore line, not the fish's, is said of the ore (%s)" % [smith[1], _main._keeper_takes_line(Offers.VENDOR + STORE, _main._given_ids)])
		World.production.remove_worker(smith[0])
	World.handed_in.disconnect(hear)
	# His word by raw (economy.json takes_say: the fish's, and ore's since 835 amended (10)); a raw with none says
	# nothing; a plain string, older rules, is every raw's.
	var said: Variant = Production.read_rules(Economy.PATH)["vendor"].get("takes_say")
	rule["takes_say"] = said
	_check(said is Dictionary and _main._keeper_takes_line(Offers.VENDOR + STORE, ["fish"]) == "Fresh ones. I'll take those."
		and _main._keeper_takes_line(Offers.VENDOR + STORE, ["ore_sack"]) == ORE_SAY and _main._keeper_takes_line(Offers.VENDOR + STORE, ["fish", "ore_sack"]) == "Fresh ones. I'll take those.",
		"fish taken: his line, as before; ore taken: ore's; the first given that has one is said (%s)" % [said])
	# Once a visit for each raw (835 amended (11), playtest's W9): fish then ore within the quiet, both said;
	# a second ore within it, held; another player's first ore said; past the quiet, said again.
	var keeper := Offers.VENDOR + STORE
	var fish_lines: Array = _main._keeper_takes_lines(keeper, ["fish"])
	var ore_lines: Array = _main._keeper_takes_lines(keeper, ["ore_sack", "ore_sack"])
	_check(ore_lines == [["ore", ORE_SAY]] and _main._keeper_takes_lines(keeper, ["ore_sack", "fish", "ore_sack"]).size() == 2,
		"his lines by raw, each once, in the order given (%s)" % [ore_lines])
	var quiet_ids := ["ec_quiet_a", "ec_quiet_b"]
	var fish_said: String = _main._keeper_takes_due(quiet_ids[0], fish_lines)
	var ore_said: String = _main._keeper_takes_due(quiet_ids[0], ore_lines)
	var ore_again: String = _main._keeper_takes_due(quiet_ids[0], ore_lines)
	var both_again: String = _main._keeper_takes_due(quiet_ids[0], _main._keeper_takes_lines(keeper, ["fish", "ore_sack"]))
	var other: String = _main._keeper_takes_due(quiet_ids[1], ore_lines)
	_check(fish_said == "Fresh ones. I'll take those." and ore_said == ORE_SAY and ore_again == "" and both_again == "" and other == ORE_SAY,
		"fish then ore within the quiet: both said; ore again, and fish with ore, held; another player's first ore said (%s)"
			% [[fish_said, ore_said, ore_again, both_again, other]])
	_main._keeper_takes_at["%s|ore" % quiet_ids[0]] = World.tick - Main.KEEPER_TAKES_QUIET
	_check(_main._keeper_takes_due(quiet_ids[0], _main._keeper_takes_lines(keeper, ["fish", "ore_sack"])) == ORE_SAY,
		"past ore's quiet, his ore word again, the fish still held")
	for key: String in _main._keeper_takes_at.keys():
		if key.get_slice("|", 0) in quiet_ids:
			_main._keeper_takes_at.erase(key)
	rule["takes_say"] = {"fish": "Fresh ones. I'll take those."}
	_check(_main._keeper_takes_line(Offers.VENDOR + STORE, ["ore_sack"]) == "", "a raw he takes with no line of its own: nothing said")
	rule["takes_say"] = "Old words."
	_check(_main._keeper_takes_line(Offers.VENDOR + STORE, ["ore_sack"]) == "Old words.", "a plain takes_say is every raw's he takes")
	rule.erase("takes_say")
	rule.erase("takes")


## Rolf's line on ore taken (economy.json vendor.takes_say.ore, voice's; 835 amended (10)).
const ORE_SAY := "Hollowfell ore, is it? That's welcome."


## 835 amended (10) (TASK 67, the coordinator's ruling: the ore rule made general): a companion
## working in the town as carpenter or cook (companion_traits' trades) has no body a player can
## hand to, so the raws her trade takes go to the stall's keeper while no resident holds it:
## his quote, the pointer, the takers map and the pack's tooltip name him, and a Give banks it in
## the town's store, paid as quoted. A resident of the trade home again takes it back.
func _test_companion_trade_keeper(host: Player, me: String) -> void:
	print("\n== a companion's trade: the stall's keeper takes its raws till a resident holds it (835 amended (10)) ==")
	var receives: Dictionary = World.economy.rules["receives"]
	for row: Array in [["carpenter", "wood", "wood_bundle"], ["cook", "food", "food_sack"], ["cook", "meat", "meat"]]:
		var raw: String = row[1]
		var item: String = row[2]
		var set_away: Array[String] = []
		for who: Dictionary in World.production.town_workers(STORE):  # The test town's own takers of it, stood aside.
			if not bool(who["away"]) and (who["trades"] as Array).any(func(trade: Variant) -> bool: return trade in receives[raw]):
				World.production.set_away(str(who["id"]), true)
				set_away.append(str(who["id"]))
		World.production.add_worker("companion:Cael", "Cael", [row[0]], STORE, "companion:Cael")
		var label := "a companion %s, %s" % [row[0], raw]
		_check(_main.receiver_for(STORE, raw) == Offers.VENDOR + STORE, "%s: the receiver is the stall's keeper (%s)" % [label, _main.receiver_for(STORE, raw)])
		_check(_main.depot_pointer(STORE, item) == "That goes to Rolf at the stall.", "%s: the pointer names Rolf (%s)" % [label, _main.depot_pointer(STORE, item)])
		var takers: Dictionary = _main.takers_of(STORE)
		_check(str(takers["takers"].get(raw, {}).get("trade", "")) == "vendor" and Main.taker_line(takers, item) == "For Rolf at the stall",
			"%s: the takers map and the pack's tooltip name him (%s, %s)" % [label, takers["takers"].get(raw, {}), Main.taker_line(takers, item)])
		_main._hand_item(me, item, "test")
		var rows: Array = _main.person_takes(host, Offers.VENDOR + STORE).filter(func(each: Dictionary) -> bool: return each["what"] == item)
		_check(rows.size() == 1 and rows[0]["raw"] == raw, "%s: the keeper has a row for it (%s)" % [label, rows])
		var gold := World.gold_of(me)
		var had := World.stockpile.count(STORE, raw)
		var brings := int(Items.yield_of(item)[raw])
		var given: Array = _main.give_to(host, Offers.VENDOR + STORE, "Rolf", [int(rows[0]["uid"])] if not rows.is_empty() else [])
		_check(given.size() == 1 and World.count_of(host, item) == 0 and World.stockpile.count(STORE, raw) == had + brings
			and World.gold_of(me) == gold + (int(rows[0]["gold"]) if not rows.is_empty() else -1),
			"%s: given to Rolf, %d banked in the town's store, paid as quoted (%d -> %d)" % [label, brings, had, World.stockpile.count(STORE, raw)])
		World.production.add_worker("ec_comp_res", "Odo", [row[0]], STORE, "placeholder")
		_check(_main.receiver_for(STORE, raw) == "ec_comp_res" and _main.depot_pointer(STORE, item) != "That goes to Rolf at the stall."
			and str(_main.takers_of(STORE)["takers"].get(raw, {}).get("trade", "")) == row[0],
			"%s: a resident %s home again takes it back (%s, %s)" % [label, row[0], _main.receiver_for(STORE, raw), _main.depot_pointer(STORE, item)])
		_main._hand_item(me, item, "test")
		_check(_main.person_takes(host, Offers.VENDOR + STORE).filter(func(each: Dictionary) -> bool: return each["what"] == item).is_empty(),
			"%s: with the resident home the keeper has no row for it" % label)
		var left := Array(host.slots).find(item)
		if left >= 0:
			World.items.end(World.take_item(host, host, left), "gone")
		World.production.remove_worker("ec_comp_res")
		World.production.remove_worker("companion:Cael")
		for id: String in set_away:
			World.production.set_away(id, false)


## 856 amended (2) (the coordinator's, playtest's pelt in a fist): a trophy
## its buyer takes from the pack only, held in a hand with none in the pack,
## is named by held_take, so his window's word (receives.pointers.held,
## voice's) says so; in the pack it is a row and nothing is said; a raw held
## never counts.
func _test_held_take(host: Player, me: String) -> void:
	var buyer := str(_main.bought_by(STORE, "hill_cat_pelt").get("worker", ""))
	_check(not buyer.is_empty(), "someone in town buys the hill cat's pelt (%s)" % buyer)
	_check(not str(World.economy.rules["receives"]["pointers"].get("held", "")).is_empty(), "the held word is in the rules")
	var hand := Items.LEFT_HAND
	if not str(host.slots[hand]).is_empty():
		_check(false, "the left hand is free for the test (%s)" % host.slots[hand])
		return
	_main._hand_item(me, "hill_cat_pelt", "test")
	var at := Array(host.slots).find("hill_cat_pelt")
	if at != hand:
		World._move_units(host, host, at, host, hand, 1)
	var rows: Array = _main.person_takes(host, buyer).filter(func(row: Dictionary) -> bool: return row["what"] == "hill_cat_pelt")
	_check(str(host.slots[hand]) == "hill_cat_pelt" and rows.is_empty() and _main.held_take(host, buyer) == "hill_cat_pelt",
		"held in a hand: no row, and held_take names it (%s)" % [Array(host.slots)])
	_check(_main.held_take(host, "nobody_here").is_empty(), "nobody else is told of it")
	var room := -1
	for slot: int in World.pack_slots(host):
		if str(host.slots[slot]).is_empty():
			room = slot
			break
	if room >= 0:
		World._move_units(host, host, hand, host, room, 1)
		rows = _main.person_takes(host, buyer).filter(func(row: Dictionary) -> bool: return row["what"] == "hill_cat_pelt")
		_check(rows.size() == 1 and _main.held_take(host, buyer).is_empty(), "in the pack: his row, nothing said (%s)" % [rows])
	_main._hand_item(me, "hide", "test")
	var hide_at := Array(host.slots).find("hide")
	if hide_at >= 0 and str(host.slots[hand]).is_empty():
		World._move_units(host, host, hide_at, host, hand, 1)
	_check(_main.held_take(host, buyer).is_empty(), "a raw hide held never counts (taken from a hand already)")
	for id: String in ["hill_cat_pelt", "hide"]:
		var slot := Array(host.slots).find(id)
		if slot >= 0:
			World.items.end(World.take_item(host, host, slot), "gone")


## The give path's data (804's hand-in to people; ui's Give tab): wood goes
## to the town's carpenter alone, with what it does for the town and the gold;
## gear to the stall's keeper, never a starter ware; the keeper takes a raw
## nobody's trade takes.
func _test_person_takes(host: Player) -> void:
	print("
== giving to people: who takes what, and what it does (804's give path) ==")
	World.production.add_worker("give_cora", "Cora", ["carpenter"], STORE, "test")
	var carp: String = _main.receiver_for(STORE, "wood")
	_check(not carp.is_empty() and "carpenter" in World.production.worker(carp)["trades"], "wood goes to a carpenter (%s)" % carp)
	var me: String = _main._id_of_player(host)
	for i in 2:
		_main._hand_item(me, "wood_bundle", "test")
	var vendor: Dictionary = World.economy.rules.get("vendor", {}).duplicate(true)
	World.economy.rules["vendor"] = {"towns": [STORE], "name": "Rolf", "price": 1, "wares": []}
	_main._hand_item(me, "sword", "test")
	_main._hand_item(me, "dagger", "test", true)
	for hand: int in [Items.RIGHT_HAND, Items.LEFT_HAND]:  # Keepers take from the pack only (856 amended (2)); under 857's pack first the sword and dagger start in hands.
		if host.slots[hand] in ["sword", "dagger"] and World.free_pack_slot(host) >= 0:
			World.try_transfer(host, host, hand, host, World.free_pack_slot(host))
	var takes: Array = _main.person_takes(host, carp)
	var wood: Array = takes.filter(func(row: Dictionary) -> bool: return row["what"] == "wood_bundle")
	var had := World.stockpile.count(STORE, "wood")
	_check(wood.size() == 1 and int(wood[0]["count"]) >= 2 and int(wood[0]["uid"]) > 0 and int(wood[0]["have"]) == had + 5 * int(wood[0]["count"])
		and wood[0]["for"]["kind"] in ["build", "stores"] and not str(wood[0]["for"]["name"]).is_empty() and int(wood[0]["need"]) > 0
		and wood[0]["raw"] == "wood" and str(host.slots[int(wood[0]["slot"])]) == "wood_bundle",
		"the carpenter takes the wood: the stack, what it is for, have and need after (%s)" % [wood])
	_check((int(wood[0]["gold"]) > 0 and not wood[0].has("owed")) if not wood.is_empty() else false, "and the gold it pays, in full (826)")
	_check(not takes.any(func(row: Dictionary) -> bool: return row["what"] in ["sword", "dagger"]), "the carpenter takes no gear")
	var keeper: Array = _main.person_takes(host, Offers.VENDOR + STORE)
	var gift_row := func(what: String) -> bool:
		return keeper.any(func(row: Dictionary) -> bool: return row["what"] == what and int(row["gold"]) == 0 and (row["for"] as Dictionary).is_empty())
	# The starter dagger too, for nothing (807 amended (5): starter gear goes back to him, Donate).
	_check(gift_row.call("sword") and gift_row.call("dagger") and not keeper.any(func(row: Dictionary) -> bool: return row["what"] == "wood_bundle"),
		"the keeper takes the sword and the starter dagger as gifts, not the carpenter's wood (%s)" % [keeper.map(func(row: Dictionary) -> String: return row["what"])])
	var no_smith := not World.production.worker_ids(STORE).any(func(id: String) -> bool: return "smith" in World.production.worker(id)["trades"])
	_check(not no_smith or _main.receiver_for(STORE, "ore") == Offers.VENDOR + STORE, "ore with no smith in town: the keeper takes it")

	# The give (802 amended (2)): the wood to Cora, banked, thanked by name with "worker"; the sword
	# to her refused (not hers to take); then the sword to the keeper.
	var wood_uid := int(wood[0]["uid"]) if not wood.is_empty() else 0
	var sword_uid := int(keeper.filter(func(row: Dictionary) -> bool: return row["what"] == "sword")[0]["uid"])
	var stock := World.stockpile.count(STORE, "wood")
	var bundles := World.count_of(host, "wood_bundle")
	var given: Array = _main.give_to(host, carp, "Cora", [wood_uid, sword_uid])
	var thanks: Dictionary = _main.rewards_given.filter(func(each: Dictionary) -> bool: return each["player"] == me and each["data"]["track"] == "item").back()["data"]
	_check(given.size() == bundles and World.count_of(host, "wood_bundle") == 0 and World.stockpile.count(STORE, "wood") == stock + 5 * bundles
		and World.count_of(host, "sword") >= 1, "the whole stack of wood given and banked, the sword kept (%d given)" % given.size())
	_check(str(thanks.get("words", "")).begins_with("Cora takes ") and thanks.get("worker") == carp,
		"thanked by name, the reward naming her (%s)" % [thanks])
	var gift: Array = _main.give_to(host, Offers.VENDOR + STORE, "Rolf", [sword_uid])
	_check(gift.size() == 1 and _main.rewards_given.back()["data"].get("worker") == Offers.VENDOR + STORE
		and str(_main.rewards_given.back()["data"]["words"]).begins_with("Rolf takes"), "the sword to the keeper, a gift (%s)" % [_main.rewards_given.back()["data"]])
	_check(_main.give_to(host, carp, "Cora", [sword_uid]).is_empty(), "a thing no longer theirs: nothing given")

	# The store chest refuses players (802 amended (3)), saying who takes it, in voice's words.
	_check(_main.depot_pointer(STORE, "wood_bundle") == "Wood goes to the carpenter." and _main.depot_pointer(STORE, "sword") == "That goes to Rolf at the stall.",
		"the pointers: wood to the carpenter, gear to Rolf (%s, %s)" % [_main.depot_pointer(STORE, "wood_bundle"), _main.depot_pointer(STORE, "sword")])
	_test_keeper_takes_fish(host, me)
	_test_keeper_takes_ore(host, me)
	_test_companion_trade_keeper(host, me)
	_test_rows_pay_what_they_quote(host, me)
	# A thing held is never offered as a gift (802 amended (4); playtest's pick in hand).
	_main._hand_item(me, "sword", "test")
	var packed: int = Array(host.slots).find("sword")
	if packed != Items.RIGHT_HAND and str(host.slots[Items.RIGHT_HAND]).is_empty():
		World.try_transfer(host, host, packed, host, Items.RIGHT_HAND)
	var into_hand: bool = str(host.slots[Items.RIGHT_HAND]) == "sword"
	var offered: Array = _main.person_takes(host, Offers.VENDOR + STORE)
	_check(into_hand and str(host.slots[Items.RIGHT_HAND]) == "sword"
		and not offered.any(func(row: Dictionary) -> bool: return int(row["slot"]) == Items.RIGHT_HAND),
		"a sword in hand: not offered to the keeper (%s; slots %s)" % [offered.map(func(row: Dictionary) -> String: return "%s@%d" % [row["what"], row["slot"]]), Array(host.slots)])
	# The takers (802 amended (5)): who in town takes each raw, for ui's hint; sent once till it changes.
	var started := Time.get_ticks_usec()
	var takers: Dictionary = _main.takers_of(STORE)
	print("[test] takers_of(%s) took %d us" % [STORE, Time.get_ticks_usec() - started])
	var wood_taker: Dictionary = takers["takers"].get("wood", {})
	_check(takers["town"] == STORE and wood_taker.get("trade") == "carpenter" and wood_taker.get("name") == "Cora" and wood_taker.get("store") is bool
		and takers.get("gear", {}).get("trade") == "vendor" and takers["gear"].get("name") == "Rolf",
		"802 amended (5): the takers: wood to Cora the carpenter, gear to Rolf (%s)" % [takers])
	_check(takers["takers"].keys().all(func(raw: String) -> bool: return takers["takers"][raw]["store"] == (_main.give_outcome(STORE, "", raw, 1)["for"]["kind"] == "stores"))
		and takers.get("gear", {}).get("body") == (String(_main._resident_body(Offers.VENDOR + STORE).get_path()) if _main._resident_body(Offers.VENDOR + STORE) != null else ""),
		"each raw's store flag as give_outcome says, the bodies as found one by one (perf: built once)")
	var cora_id := ""
	for id: String in World.production.worker_ids(STORE):
		if World.production.worker(id)["name"] == "Cora":
			cora_id = id
	_check(is_same(_main.takers_of(STORE), _main.takers_of(STORE)), "802 amended (7): nothing changed, the last build again (not rebuilt)")
	World.production.set_away(cora_id, true)
	var away: Dictionary = _main.takers_of(STORE)
	World.production.set_away(cora_id, false)
	_check(away["takers"].get("wood", {}).get("name") != "Cora" and _main.takers_of(STORE)["takers"].get("wood", {}).get("name") == "Cora",
		"Cora away: built again, wood to another; home: to her again (%s)" % [away["takers"].get("wood", {})])
	# Each thing a build reads moves it (the coordinator: a stale stamp would name the wrong taker).
	_check(not _main.takers_of(STORE)["takers"].has("hide") or _main.takers_of(STORE)["takers"]["hide"].get("trade") != "tanner", "no tanner yet")
	World.production.add_worker("zz_stamp_tanner", "Wat", ["tanner"], STORE, "test")
	_check(_main.takers_of(STORE)["takers"].get("hide", {}).get("name") == "Wat", "a tanner hired: hide to him, built again")
	World.production.remove_worker("zz_stamp_tanner")
	_check(_main.takers_of(STORE)["takers"].get("hide", {}).get("name") != "Wat", "and gone again: not to him")
	var body := _main._spawn({"script": Main.RESIDENT, "shape": "capsule", "name": "Resident_stamp_cora", "label": "Cora, carpenter",
		"tile": _main._nearest_free(Vector2i(4, 4))}) as Resident
	body.worker_id = cora_id
	var with_body: Dictionary = _main.takers_of(STORE)["takers"].get("wood", {})
	World.despawn(body)
	var no_body: Dictionary = _main.takers_of(STORE)["takers"].get("wood", {})
	_check(str(with_body.get("body", "")).ends_with("Resident_stamp_cora") and not str(no_body.get("body", "")).ends_with("Resident_stamp_cora"),
		"her body spawned: its path; despawned: gone (%s, %s)" % [with_body.get("body"), no_body.get("body")])
	# The town's queued build (the temple here): a raw it lacks is for the build, enough of it for the stores.
	var short := World.towns.shortfall(STORE)
	var queued := World.production.job(int(short.get("job", 0)))
	var raw := ""
	for what: String in queued.get("cost", {}):
		if _main.takers_of(STORE)["takers"].has(what):
			raw = what
			break
	var cost := int(queued.get("cost", {}).get(raw, 0))
	var raw_had := World.stockpile.count(STORE, raw)
	if raw_had >= cost:
		World.stockpile.take(STORE, raw, raw_had - cost + 1, "test")
	_check(not raw.is_empty() and _main.takers_of(STORE)["takers"][raw]["store"] == false, "the %s lacks %s: it is for the build (%s)" % [short.get("kind"), raw, short])
	World.stockpile.deposit(STORE, raw, 1, "test")
	_check(_main.takers_of(STORE)["takers"][raw]["store"] == true, "one more %s in the store: the build lacks none, for the stores" % raw)
	World.stockpile.take(STORE, raw, 1, "test")
	_check(_main.takers_of(STORE)["takers"][raw]["store"] == false, "one taken again: for the build again")
	World.production.cancel(int(short["job"]))
	_check(_main.takers_of(STORE)["takers"][raw]["store"] == true, "the build gone: for the stores")
	World.production.order_build(STORE, str(short["kind"]), str(queued.get("trade", "carpenter")), queued.get("cost", {}), int(short.get("steps", 0)))
	_check(_main.takers_of(STORE)["takers"][raw]["store"] == false, "a build queued again that lacks it: for the build")
	if raw_had > World.stockpile.count(STORE, raw):
		World.stockpile.deposit(STORE, raw, raw_had - World.stockpile.count(STORE, raw), "test")
	_main._takers_sent.erase(Net.local_id)
	_main._takers_by_zone.clear()
	_main.takers_here = {}
	_main._tell_takers(Net.local_id, STORE.get_slice("/", 0))
	var first: Dictionary = _main.takers_here
	_main.takers_here = {}
	_main._tell_takers(Net.local_id, STORE.get_slice("/", 0))
	_check(first.get("town") == STORE and _main.takers_here.is_empty(), "told on entering, not again while the same (%s)" % [first.get("town")])
	World.economy.rules["vendor"] = {}
	_main._tell_takers(Net.local_id, STORE.get_slice("/", 0))
	_check(_main.takers_here.is_empty(), "within one pass the zone's takers are shared, not built again")
	_main._takers_by_zone.clear()  # The next pass (_tell_world clears it after each).
	_main._tell_takers(Net.local_id, STORE.get_slice("/", 0))
	_check(_main.takers_here.get("town") == STORE and not _main.takers_here.has("gear"), "told again when it changes: no stall, no gear")
	# 297 amended: the "town" message's residents' trades, sent again when they change.
	var trades_from := Time.get_ticks_usec()
	_main._tell_town_trades()
	print("[test] _tell_town_trades over %d towns took %d us" % [World.towns.ids().size(), Time.get_ticks_usec() - trades_from])
	_main.town_trades.erase(STORE)
	World.towns.move_in(STORE, "zz_trades_weaver", "Mabyn", "weaver")
	_main._tell_town_trades()
	_check((_main.town_trades.get(STORE, []) as Array).has("weaver") and _main.town_has_trade(STORE, "weaver") and not _main.town_has_trade(STORE, "fisherman"),
		"a weaver moves in: the town told again, its trades with her (%s)" % [_main.town_trades.get(STORE)])
	_check(_main._town_message(STORE).get("trades") == World.towns.resident_trades(STORE), "the town message carries the residents' trades")
	_main._tell_takers(Net.local_id, "nowhere")
	_check(_main.takers_here == {"town": "", "takers": {}}, "an area with no town: told so")
	_check(_main.depot_pointer(STORE, "sword") == "Nobody here takes that.", "no stall here: nobody takes gear")
	_main._hand_item(me, "wood_bundle", "test")
	var chest := Chest.new()
	chest.depot = true
	chest.tile = World.holdings.place(STORE)["cell"]
	chest.zone = host.zone
	var told: Array = []
	var hear := func(by: GridEntity, why: String) -> void: told.append(why)
	World.slot_refused.connect(hear)
	var slot := Array(host.slots).find("wood_bundle")
	var before := World.stockpile.count(STORE, "wood")
	_check(not World._bank(host, host, slot, chest) and World.stockpile.count(STORE, "wood") == before and host.slots[slot] == "wood_bundle"
		and told == ["Wood goes to the carpenter."], "a player's wood at the store chest: refused, kept, told who takes it (%s)" % [told])
	World.slot_refused.disconnect(hear)
	# 802 amended (18): a player's press on the store's depot opens nothing and walks nowhere (the residents' cell).
	_main.close_other()
	_main._open_pack(host, chest)
	_main.open_other(chest)
	_check(_main.pack_panel != null and _main.pack_panel.other != chest and _main._pack_wanted == null,
		"a player's press on the depot: no window opens, no walk to it (%s)" % [_main.pack_panel.other if _main.pack_panel != null else "no pack panel"])
	# Nor does it ask to be pressed: a click on it is a plain click (no open), E passes it by, and its hint (hints on) is empty.
	var hints_were := Net.hints
	Net.hints = true
	var hint: String = _main.context_hint_for(chest)
	Net.hints = hints_were
	_main._e_target = chest
	_main._tap_e(host)
	_main._e_target = null
	_check(not Main.opens_on_click(chest) and hint.is_empty() and _main.pack_panel.other != chest and _main._pack_wanted == null,
		"the depot asks no press: a click opens nothing, E passes it, no hint (%s, '%s')" % [Main.opens_on_click(chest), hint])
	chest.free()
	World.economy.rules["vendor"] = vendor


## Trophies bought by Give (821; the coordinator's ruling: the bear's loot
## needs a buyer the player can reach): with no tanner seated, Rolf at the
## stall buys a bear's claw at value x store.trophy, "for selling on"; with
## one, the tanner buys the pelt "for tanning" and Rolf no longer offers for
## it; the gold paid (in full, 826) reaches the player and the thanks; the
## takers' tooltip and the store chest's pointer name the tanner.
func _test_trophies(host: Player) -> void:
	print("\n== 821: trophies bought by Give ==")
	var me: String = _main._id_of_player(host)
	var economy: Economy = World.economy
	var vendor: Dictionary = economy.rules.get("vendor", {}).duplicate(true)
	economy.rules["vendor"] = {"towns": [STORE], "name": "Rolf", "price": 1, "wares": []}
	var away: Array[String] = []
	for id: String in World.production.worker_ids(STORE):
		if "tanner" in World.production.worker(id)["trades"] and not World.production.worker(id).get("away", false):
			World.production.set_away(id, true)  # Put back at the end.
			away.append(id)
	_check(economy.trophy_trade("bear_claw") == "tanner" and economy.trophy_trade("sword") == "" and economy.trophy_price("bear_claw") == 3
		and economy.trophy_price("bear_pelt") == 20, "the tanner's trophies, at half their worth: claw 3, pelt 20")
	for slot: int in [Items.PACK_SLOTS[0], Items.PACK_SLOTS[1]]:  # Room in the pack: a trophy in hand is never offered.
		if not str(host.slots[slot]).is_empty():
			World.take_item(host, host, slot)
	_main._hand_item(me, "bear_claw", "test")
	_main._hand_item(me, "bear_claw", "test")
	var held: int = Array(host.slots).find("bear_claw")
	if held not in Items.PACK_SLOTS:
		World.try_transfer(host, host, held, host, Items.PACK_SLOTS[0])  # Handed into a free hand: to the pack.
	_check(_main.trophy_taker(STORE, "bear_claw") == Offers.VENDOR + STORE, "no tanner seated: Rolf buys trophies")
	var rows: Array = _main.person_takes(host, Offers.VENDOR + STORE).filter(func(row: Dictionary) -> bool: return row["what"] == "bear_claw")
	var row: Dictionary = rows[0] if rows.size() == 1 else {}
	_check(row.get("for", {}).get("kind") == "maker" and row.get("for", {}).get("name") == "selling on" and row.get("raw") == ""
		and int(row.get("need", -1)) == 0 and int(row.get("gold", 0)) == 3 * int(row.get("count", 0)) and int(row.get("count", 0)) >= 2 and not row.has("owed"),
		"Rolf's row: for selling on, 3 gold a claw, paid in full (%s)" % [row])
	var purse := economy.gold(me)
	var given: Array = _main.give_to(host, Offers.VENDOR + STORE, "Rolf", [int(row.get("uid", 0))])
	var thanks: Dictionary = _main.rewards_given.filter(func(each: Dictionary) -> bool: return each["player"] == me and each["data"]["track"] == "item").back()["data"]
	_check(not row.is_empty() and given.size() == int(row.get("count", 0)) and economy.gold(me) == purse + int(row.get("gold", 0)) and int(thanks.get("gold", 0)) == int(row.get("gold", 0))
		and World.stockpile.count(STORE, "bear_claw") >= given.size(),
		"given: banked, paid what the row said, the thanks carrying it (%d gold; %s)" % [economy.gold(me) - purse, thanks])
	_check(_main.depot_pointer(STORE, "bear_claw") == "That goes to Rolf at the stall.", "the chest's pointer: to Rolf")
	World.production.add_worker("trophy_tan", "Tamsin", ["tanner"], STORE, "test")
	_main._hand_item(me, "bear_pelt", "test")
	_check(_main.trophy_taker(STORE, "bear_pelt") == "trophy_tan", "a tanner seated: the tanner buys them")
	_check(not _main.person_takes(host, Offers.VENDOR + STORE).any(func(each: Dictionary) -> bool: return each["what"] == "bear_pelt"), "and Rolf no longer offers for the pelt")
	var pelt: Array = _main.person_takes(host, "trophy_tan").filter(func(each: Dictionary) -> bool: return each["what"] == "bear_pelt")
	_check(pelt.size() == 1 and pelt[0]["for"]["name"] == "tanning" and int(pelt[0]["gold"]) == 20,
		"the tanner's row: for tanning, 20 gold (%s)" % [pelt])
	var takers: Dictionary = _main.takers_of(STORE)
	_check(Main.taker_entry(takers, "bear_pelt").get("trade") == "tanner" and Main.taker_entry(takers, "bear_pelt").get("name") == "Tamsin",
		"the pack's tooltip: the pelt to Tamsin the tanner (%s)" % [takers.get("trophies", {})])
	_check(_main.depot_pointer(STORE, "bear_pelt") == "Pelts and trophies go to the tanner.", "the chest's pointer: to the tanner (%s)" % _main.depot_pointer(STORE, "bear_pelt"))
	purse = economy.gold(me)
	var sold: Array = _main.give_to(host, "trophy_tan", "Tamsin", [int(pelt[0]["uid"]) if not pelt.is_empty() else 0])
	_check(sold.size() == 1 and World.count_of(host, "bear_pelt") == 0 and economy.gold(me) == purse + (int(pelt[0]["gold"]) if not pelt.is_empty() else -1),
		"the pelt to the tanner: banked and paid")
	World.production.remove_worker("trophy_tan")
	for id in away:
		World.production.set_away(id, false)
	economy.rules["vendor"] = vendor


## 780 amended (16), economy's side: the boar king's find. The Mughouse's
## taverner buys truffles by Give, "for the pot", at half their worth (821's
## trophy path; else Rolf, selling on); the forest camps' traders buy them by
## Sell; the tanner takes the boar king's hide and tusk.
func _test_truffles(host: Player) -> void:
	print("
== 780 amended (16): truffles, the boar king's hide and tusk ==")
	var me: String = _main._id_of_player(host)
	var economy: Economy = World.economy
	var vendor: Dictionary = economy.rules.get("vendor", {}).duplicate(true)
	economy.rules["vendor"] = {"towns": [STORE], "name": "Rolf", "price": 1, "wares": []}
	_check(Items.def("truffles").get("value", 0) == 8 and economy.trophy_trade("truffles") == "taverner" and economy.trophy_for("truffles") == "the pot"
		and economy.trophy_price("truffles") == 4, "truffles: the taverner's, for the pot, 4 gold (half of 8)")
	_check(economy.trophy_trade("boar_king_hide") == "tanner" and economy.trophy_for("boar_king_hide") == "tanning"
		and economy.trophy_trade("boar_king_tusk") == "tanner" and economy.trophy_for("boar_king_tusk") == "trimming leather"
		and economy.trophy_price("boar_king_hide") == 15 and economy.trophy_price("boar_king_tusk") == 5,
		"the boar king's hide (15, tanning) and tusk (5, trimming leather) go to the tanner")
	var camps := _fresh()
	camps.rules = camps.rules.duplicate(true)
	camps.rules["camp_traders"] = Production.read_rules()["camp_traders"]
	camps.catalog = Economy.items_defs
	_check(camps.camp_offer("truffles") == 7, "a camp trader buys truffles at 7 (%d)" % camps.camp_offer("truffles"))
	var away: Array[String] = []
	for id: String in World.production.worker_ids(STORE):
		if "taverner" in World.production.worker(id)["trades"] and not World.production.worker(id).get("away", false):
			World.production.set_away(id, true)  # Put back at the end.
			away.append(id)
	for slot: int in [Items.PACK_SLOTS[0], Items.PACK_SLOTS[1], Items.PACK_SLOTS[2]]:
		if not str(host.slots[slot]).is_empty():
			World.take_item(host, host, slot)
	_main._hand_item(me, "truffles", "test")
	_check(_main.trophy_taker(STORE, "truffles") == Offers.VENDOR + STORE, "no taverner seated: Rolf buys truffles")
	World.production.add_worker("truff_tav", "Tess", ["taverner"], STORE, "test")
	_check(_main.trophy_taker(STORE, "truffles") == "truff_tav", "a taverner seated: she buys them")
	_check(not _main.person_takes(host, Offers.VENDOR + STORE).any(func(each: Dictionary) -> bool: return each["what"] == "truffles"), "and Rolf no longer offers for them")
	var rows: Array = _main.person_takes(host, "truff_tav").filter(func(each: Dictionary) -> bool: return each["what"] == "truffles")
	_check(rows.size() == 1 and rows[0]["for"]["name"] == "the pot" and int(rows[0]["gold"]) == 4 * int(rows[0]["count"]),
		"her row: for the pot, 4 gold a truffle, paid in full (%s)" % [rows])
	_check(_main.depot_pointer(STORE, "truffles") == "That goes to the Mughouse.", "the chest's pointer: to the Mughouse (%s)" % _main.depot_pointer(STORE, "truffles"))
	var purse := economy.gold(me)
	var sold: Array = _main.give_to(host, "truff_tav", "Tess", [int(rows[0]["uid"]) if rows.size() == 1 else 0])
	_check(sold.size() == 1 and World.count_of(host, "truffles") == 0 and economy.gold(me) == purse + (int(rows[0]["gold"]) if rows.size() == 1 else -1)
		and World.stockpile.count(STORE, "truffles") >= 1, "given: banked, paid what the row said")
	World.production.remove_worker("truff_tav")
	for id in away:
		World.production.set_away(id, false)
	economy.rules["vendor"] = vendor


## 821 amended: a maker buys his own recipes' non-resource inputs by Give
## (the medicine man the claw, feathers and flint for the charm), before the
## tanner or Rolf; off while receives.inputs.recipes is empty; banked by id,
## the charm's bid follows once "charm" is wanted.
func _test_charm_inputs(host: Player) -> void:
	print("\n== 821 amended: a maker buys his own inputs ==")
	var me: String = _main._id_of_player(host)
	var economy: Economy = World.economy
	var inputs: Dictionary = economy.rules["receives"].get("inputs", {}).duplicate(true)
	var vendor: Dictionary = economy.rules.get("vendor", {}).duplicate(true)
	economy.rules["vendor"] = {"towns": [STORE], "name": "Rolf", "price": 1, "wares": []}
	var hut_lists: Dictionary = World.production.rules.get("return", {}).get("places", {}).get("healers_hut", {}).get("makes", {})
	_check(inputs.get("recipes", []) == ["bear_claw_charm", "bear_grease_draught"] and inputs.get("only_listed", []) == ["bear_claw_charm", "bear_grease_draught"]
		and World.production.rules.get("receives", {}).get("inputs", {}).get("only_listed", []) == inputs["only_listed"]
		and "charm" in World.production.rules.get("always_want", []) and "bear_claw_charm" in hut_lists.get("wilds", [])
		and "bear_grease_draught" in hut_lists.get("wilds", []) and "bear_claw_charm" not in hut_lists.get("_default", []),
		"switched on: both recipes bought for, made only where a list names them, the wilds hut's list naming both")
	var away: Array[String] = []
	for id: String in World.production.worker_ids(STORE):
		var trades: Array = World.production.worker(id)["trades"]
		if ("medicine_man" in trades or "tanner" in trades) and not World.production.worker(id).get("away", false):
			World.production.set_away(id, true)  # Put back at the end.
			away.append(id)
	_check(str(_main.bought_by(STORE, "bear_claw").get("worker", "")) == Offers.VENDOR + STORE, "no medicine man: the claw still Rolf's to buy (821)")
	# Lore's one medicine man (the coordinator's check): one seated in a town, at a shop with no
	# makes list (every recipe of his trade), with every part in the store, never bids the charm
	# or the draught, nor buys their parts; the claw goes to the tanner.
	var hut := "test_charm_hut"
	World.production.add_worker("charm_mm", "Probewort", ["medicine_man"], STORE, "test")
	World.production.add_workshop(hut, "medicine_man", STORE)
	World.production.assign(hut, "charm_mm")
	World.production.add_worker("charm_tan", "Tamsin", ["tanner"], STORE, "test")
	var parts: Array[int] = []
	for id: String in ["bear_claw", "feathers", "flint", "bear_grease"]:
		parts.append(World.items.mint(id, "found", "test"))
		World.stockpile.bank(STORE, parts.back(), "test")
	World.stockpile.deposit(STORE, "herbs", 4, "test")
	var cat_off := Production.items_catalog()
	var signals_off := World.production.signals_of(STORE, cat_off)
	var bid_off: Dictionary = World.production._bid(World.production.workshop(hut), ["charm", "medical", "goods"] as Array[String], signals_off, cat_off)
	_check(not World.production.makes(hut, "bear_claw_charm") and not World.production.makes(hut, "bear_grease_draught") and World.production.makes(hut, "remedy")
		and str(bid_off.get("recipe", "")) not in ["bear_claw_charm", "bear_grease_draught"],
		"a town's medicine man, his parts all in the store: neither the charm nor the draught (bid %s)" % [bid_off.get("recipe", "")])
	_check(str(_main.bought_by(STORE, "bear_claw").get("worker", "")) == "charm_tan" and _main.input_taker(STORE, "bear_claw").is_empty(),
		"nor buys the claw: still the tanner's (821)")
	World.production.remove_worker("charm_tan")
	for uid: int in parts:
		World.stockpile.take_item(STORE, uid, "test")
		World.items.end(uid, "gone")
	World.stockpile.take(STORE, "herbs", 4, "test")
	World.production.remove_worker("charm_mm")
	# The wilds hut's medicine man: the test shop given the wilds hut's makes list.
	var old_makes: Callable = World.production.workshop_makes
	var wilds_list: Array = hut_lists.get("wilds", [])
	World.production.workshop_makes = func(id: String) -> Array: return wilds_list if id == hut else (old_makes.call(id) if old_makes.is_valid() else [])
	_check(economy.input_ids() == ["bear_claw", "bear_grease", "feathers", "flint"] and economy.input_recipes("herbs").is_empty(),
		"on: the claw, grease, feathers and flint; herbs stay a raw (%s)" % [economy.input_ids()])
	_check(_main.input_taker(STORE, "feathers").is_empty() and _main.bought_by(STORE, "feathers").is_empty(), "no medicine man: nobody buys feathers")
	World.production.add_worker("charm_mm", "Probewort", ["medicine_man"], STORE, "test")
	World.production.assign(hut, "charm_mm")
	_check(_main.input_taker(STORE, "bear_claw") == ["charm_mm", "bear_claw_charm"] and _main.bought_by(STORE, "bear_claw")["for"] == "a bear's-claw charm",
		"the wilds hut's medicine man seated: he buys the claw, for a bear's-claw charm (%s)" % [_main.bought_by(STORE, "bear_claw")])
	for slot: int in [Items.PACK_SLOTS[0], Items.PACK_SLOTS[1], Items.PACK_SLOTS[2]]:
		if not str(host.slots[slot]).is_empty():
			World.take_item(host, host, slot)
	for id: String in ["bear_claw", "feathers", "flint"]:
		_main._hand_item(me, id, "test")
		var held: int = Array(host.slots).find(id)
		if held not in Items.PACK_SLOTS:
			World.try_transfer(host, host, held, host, Items.PACK_SLOTS[["bear_claw", "feathers", "flint"].find(id)])
	var rolf: Array = _main.person_takes(host, Offers.VENDOR + STORE).filter(func(row: Dictionary) -> bool: return row["what"] in ["bear_claw", "feathers", "flint"])
	_check(rolf.is_empty(), "Rolf no longer offers for them (%s)" % [rolf])
	var rows: Array = _main.person_takes(host, "charm_mm").filter(func(row: Dictionary) -> bool: return row["what"] in ["bear_claw", "feathers", "flint"])
	var paid := {}
	for row: Dictionary in rows:
		if row["for"].get("kind") == "maker" and row["for"].get("name") == "a bear's-claw charm" and int(row["count"]) == 1:
			paid[row["what"]] = int(row["gold"])
	_check(paid == {"bear_claw": 3, "feathers": 1, "flint": 1}, "his rows: for a bear's-claw charm, 3 for the claw, 1 each for feathers and flint (%s)" % [rows])
	var takers: Dictionary = _main.takers_of(STORE)
	_check(Main.taker_line(takers, "feathers") == "For the medicine man" and Main.taker_entry(takers, "bear_claw").get("name") == "Probewort",
		"the pack's tooltip: for the medicine man (%s)" % [takers.get("trophies", {})])
	var had := {}
	for id: String in ["bear_claw", "feathers", "flint"]:
		had[id] = World.stockpile.count(STORE, id)
	var purse := economy.gold(me)
	var given: Array = _main.give_to(host, "charm_mm", "Probewort", rows.map(func(row: Dictionary) -> int: return int(row["uid"])))
	var gold := 0
	for row: Dictionary in rows:
		gold += int(row["gold"])
	_check(given.size() == 3 and ["bear_claw", "feathers", "flint"].all(func(id: String) -> bool: return World.stockpile.count(STORE, id) == int(had[id]) + 1)
		and economy.gold(me) == purse + gold, "given: each banked by id, paid what the rows said (%d gold)" % (economy.gold(me) - purse))
	var cat := Production.items_catalog()
	var signals := World.production.signals_of(STORE, cat)
	var wants := World.production._wants(STORE, signals)
	var bid: Dictionary = World.production._bid(World.production.workshop(hut), ["charm"] as Array[String], signals, cat)
	_check("charm" in wants and str(bid.get("recipe", "")) == "bear_claw_charm", "with charm wanted, his bid: the charm from the store's parts (%s)" % [bid])
	World.production.remove_worker("charm_mm")
	World.production._workshops.erase(hut)
	_check(str(_main.bought_by(STORE, "bear_claw").get("worker", "")) == Offers.VENDOR + STORE, "no maker again: the claw back to Rolf (821)")
	World.production.workshop_makes = old_makes
	for id in away:
		World.production.set_away(id, false)
	economy.rules["vendor"] = vendor


## The admin's stock and give (709 amended; playtest's 804 tour): a store's
## raw and treasury set either way, logged as the admin's; new items handed a
## player; nonsense refused.
func _test_admin_stock(host: Player) -> void:
	print("
== the admin's stock and give (709 amended) ==")
	var reply: String = _main.admin_command("stock %s wood 3" % STORE)
	_check(World.stockpile.count(STORE, "wood") == 3, "stock wood 3: the store holds 3 wood (%s)" % reply)
	_main.admin_command("stock %s wood 41" % STORE)
	_main.admin_command("stock %s gold 0" % STORE)
	_check(World.stockpile.count(STORE, "wood") == 41 and World.stockpile.count(STORE, "gold") == 0, "raised to 41 wood, the treasury emptied")
	_check(_main.admin_command("stock %s crowns 2" % STORE).begins_with("stock: crowns isn't a raw")
		and _main.admin_command("stock nowhere/store wood 2").begins_with("stock: no town store")
		and _main.admin_command("stock %s wood -1" % STORE).begins_with("usage"), "a thing that isn't a raw, no such store, a count under 0: refused")
	var had := World.count_of(host, "wood_bundle")
	reply = _main.admin_command("give %s wood_bundle 4" % host.name)
	_check(World.count_of(host, "wood_bundle") == had + 4, "give: 4 bundles of wood in their pack (%s)" % reply)
	_check("wood_bundle" in _main.admin_command("give %s wood 2" % host.name), "a raw named: told what carries it")
	_check(_main.admin_command("give %s nothing_such 2" % host.name).begins_with("give: no item")
		and _main.admin_command("give nobody wood 2").begins_with("no player"), "no such item, no such player: refused")
	_main.admin_command("stock %s gold 100" % STORE)


## The test-only damage verb (566 amended (8)): unknown, string for string, without --test-hp beside
## --run-marker, and never in the help; with it, one standing building damaged as a raid damages it,
## nobody harmed, nothing taken, its repair left to the town's own next turn.
func _test_admin_damage() -> void:
	print("
== the test-only damage verb (566 amended (8)) ==")
	var had_hp := Net.test_hp
	var buildings: Dictionary = World.towns._town(STORE)["buildings"]
	var was: Variant = buildings.get("kitchen")
	buildings["kitchen"] = {"kind": "kitchen", "level": 1, "state": Towns.STANDING, "since": 0, "job": 0}
	Net.test_hp = false
	var shut: String = _main.admin_command("damage %s kitchen" % STORE)
	var nonsense: String = _main.admin_command("zqxverb %s kitchen" % STORE)
	_check(shut == nonsense.replace("zqxverb", "damage") and World.towns.building(STORE, "kitchen")["state"] == Towns.STANDING,
		"without --test-hp: the very reply an unknown word gets, nothing damaged (%s)" % shut)
	_check(not _main.admin_command("help").contains("damage"), "never in the help")
	Net.test_hp = true
	var residents := World.towns.residents(STORE)
	var stock := {}
	for what: String in Stockpile.RESOURCES:
		stock[what] = World.stockpile.count(STORE, what)
	var reply: String = _main.admin_command("damage %s kitchen" % STORE)
	var kitchen := World.towns.building(STORE, "kitchen")
	var same_stock := Stockpile.RESOURCES.all(func(what: String) -> bool: return World.stockpile.count(STORE, what) == int(stock[what]))
	_check(reply.begins_with("%s: the kitchen damaged (level 1)" % STORE) and kitchen["state"] == Towns.DAMAGED and int(kitchen["level"]) == 1
		and int(kitchen["since"]) == World.towns.now() and int(kitchen["job"]) == 0 and World.towns.residents(STORE) == residents and same_stock,
		"with it: the kitchen damaged at level 1, its repair not ordered by the verb, nobody moved, nothing taken (%s)" % reply)
	var refusals: Array[String] = [_main.admin_command("damage %s kitchen" % STORE), _main.admin_command("damage %s nowhere_hall" % STORE),
		_main.admin_command("damage nowhere/store kitchen"), _main.admin_command("damage %s" % STORE)]
	_check(refusals[0].begins_with("damage: the kitchen is damaged already") and refusals[1].begins_with("damage: the nowhere_hall is not built")
		and refusals[2].begins_with("damage: no town store") and refusals[3].begins_with("usage"), "damaged already, not built, no such store, no kind: refused (%s)" % [refusals])
	World.towns.tick()
	_check(int(World.towns.building(STORE, "kitchen")["job"]) != 0 or World.production.building_in(STORE),
		"the town's own next turn orders its repair (or holds it behind a build in hand)")
	Net.test_hp = had_hp
	var job := int(World.towns.building(STORE, "kitchen").get("job", 0))
	if job != 0:
		World.production.cancel(job)
	if was == null:
		buildings.erase("kitchen")
	else:
		buildings["kitchen"] = was


## The test-only owe verb (918 amended (3)): unknown, string for string, without --test-hp beside
## --run-marker, and never in the help; with it, what the town owes a resident read (no gold) or set,
## by name in any case, refused past their ceiling, for no such resident (a player is none) or store.
func _test_admin_owe(host: Player) -> void:
	print("\n== the test-only owe verb (918 amended (3)) ==")
	var had_hp := Net.test_hp
	var ids := World.production.worker_ids(STORE)
	_check(not ids.is_empty(), "a resident at %s to owe" % STORE)
	if ids.is_empty():
		return
	var id: String = ids[0]
	var who := str(World.production.worker(id)["name"])
	var was := int(World.production.worker(id).get("owed", 0))
	Net.test_hp = false
	var shut: String = _main.admin_command("owe %s %s 3" % [STORE, who])
	var nonsense: String = _main.admin_command("zqxverb %s %s 3" % [STORE, who])
	_check(shut == nonsense.replace("zqxverb", "owe") and int(World.production.worker(id).get("owed", 0)) == was,
		"without --test-hp: the very reply an unknown word gets, nothing owed (%s)" % shut)
	_check(not _main.admin_command("help").contains("owe "), "never in the help")
	Net.test_hp = true
	var ceiling := World.production.owed_ceiling(id)
	var gold := mini(3, ceiling)
	var set_reply: String = _main.admin_command("owe %s %s %d" % [STORE, who.to_upper(), gold])
	_check(set_reply == "%s: the town owes %s %d (was %d)" % [STORE, who, gold, was] and int(World.production.worker(id)["owed"]) == gold,
		"set by name in any case: %s" % set_reply)
	var read_reply: String = _main.admin_command("owe %s %s" % [STORE, who])
	_check(read_reply == "%s: the town owes %s %d" % [STORE, who, gold] and int(World.production.worker(id)["owed"]) == gold,
		"no gold: read, unchanged (%s)" % read_reply)
	var refusals: Array[String] = [_main.admin_command("owe %s %s %d" % [STORE, who, ceiling + 1]), _main.admin_command("owe %s %s 2" % [STORE, host.name]),
		_main.admin_command("owe nowhere/store %s 2" % who), _main.admin_command("owe %s" % STORE), _main.admin_command("owe %s %s -1" % [STORE, who])]
	_check(refusals[0] == "owe: %d is past %s's ceiling of %d" % [ceiling + 1, who, ceiling] and refusals[1].begins_with("owe: no resident")
		and refusals[2].begins_with("owe: no town store") and refusals[3].begins_with("usage") and refusals[4].begins_with("usage")
		and int(World.production.worker(id)["owed"]) == gold, "past the ceiling, a player, no such store, no name, below 0: refused, nothing moved (%s)" % [refusals])
	World.production.set_owed(id, was)
	Net.test_hp = had_hp


## The town window (768, economy's side): the sheet's new fields for the
## player at the store, Donate ("contribute") banking a thing the town is
## short of with the town's regard moved and the effect noted, the day's cap,
## and the refusal away from the store.
func _test_town_window(host: Player) -> void:
	print("\n== the town window (768) ==")
	var me := host.player_id
	var sheet: Dictionary = _main.ask_town_sheet(host, {"town": STORE})
	_check(sheet.get("at") == true and sheet["gold"] == World.gold_of(me) and sheet["pack"] == _main._pack_rows(host),
		"at the store: at, their gold, their pack as the barter lists it")
	_check(["stock", "pays", "build", "regard", "state", "asks", "recent"].all(func(key: String) -> bool: return sheet.has(key)) and not sheet.has("owed"),
		"every field there (%s)" % [sheet.keys()])
	var wood_row: Array = sheet["stock"].filter(func(row: Dictionary) -> bool: return row["id"] == "wood")
	_check(wood_row.size() == 1 and int(wood_row[0]["enough"]) >= int(World.economy.rules["comfort"]["wood"]) and wood_row[0]["item"] == "wood",
		"wood in stock: enough at least its comfort, drawn as wood (%s)" % [wood_row])
	_check(sheet["stock"].any(func(row: Dictionary) -> bool: return row["id"] == "weapon" and row.get("item") == "sword")
		and not sheet["stock"].any(func(row: Dictionary) -> bool: return row["id"] in ["gold", "herbs"]), "a weapon row drawn as a sword; no gold or herbs")
	# 954: a pick on the shelf is no weapon to the window's row (the real rules' want_tags_not).
	var weapons_had := int(sheet["stock"].filter(func(row: Dictionary) -> bool: return row["id"] == "weapon")[0]["have"])
	var shelf_pick := World.items.mint("pick", "looted", "test")
	World.stockpile.stock_shop(STORE, shelf_pick, "test")
	var with_pick: Dictionary = _main.ask_town_sheet(host, {"town": STORE})
	var weapons_now := int(with_pick["stock"].filter(func(row: Dictionary) -> bool: return row["id"] == "weapon")[0]["have"])
	_check(weapons_now == weapons_had, "954: a pick on the store's shelf leaves the window's weapon row as it was (%d, %d)" % [weapons_had, weapons_now])
	World.stockpile.take_from_shop(STORE, shelf_pick, "test")
	_check(sheet["regard"]["word"] == "" and sheet["regard"]["score"] == 0.0 and sheet["regard"]["last"] == 0, "a stranger to the town at first")
	# Wood short: a bundle donated is banked, paid in full, and moves its regard.
	_no_wood()
	var bundle := World.items.mint("wood_bundle", "found", "test")
	World.put_item(host, host, 1, bundle)
	sheet = _main.ask_town_sheet(host, {"town": STORE})
	_check(sheet["pays"].has("wood_bundle") and int(sheet["pays"]["wood_bundle"]["gold"]) > 0, "the bundle in pays (%s)" % [sheet["pays"]])
	var gold_was := World.gold_of(me)
	var given: Dictionary = _main.contribute(host, {"town": STORE, "give": [bundle], "gold": 0})
	_check(host.slots[1] == "" and World.stockpile.count(STORE, "wood") == 5 and int(given.get("paid", -1)) == World.gold_of(me) - gold_was,
		"donated: the slot empty, 5 wood banked, paid said (%s)" % given.get("paid"))
	var regard: Dictionary = given["regard"]
	_check(regard["word"] == "known" and regard["score"] > 0.0 and regard["last"] == 1 and regard["why"].back() == Towns.REGARD_SHORT % "wood",
		"the town's regard up for wood it was short of (%s)" % [regard])
	_check(given["recent"].back() == {"kind": "sold", "id": "wood", "amount": 5}, "noted among their recent effects (%s)" % [given["recent"]])
	# 804, economy's side: one rise and one thanks for the hand-in, shown.
	var sent: Array = _main.rewards_given.filter(func(each: Dictionary) -> bool: return each["player"] == me).slice(-3)
	var rise: Dictionary = sent[0]["data"] if sent.size() == 3 else {}
	_check(rise.get("track") == "regard" and rise.get("words") == Towns.REGARD_SHORT % "wood"
		and is_equal_approx(float(rise.get("amount", 0)), int(World.economy.rules["town_regard"]["short"]) / 2.0)
		and rise.get("step") == "known" and rise.get("big") == true and str(rise.get("banner", "")).ends_with(" knows you"),
		"804: the regard's rise sent, its words and amount; a stranger's first, a step bannered \"... knows you\" (%s)" % [rise])
	var thanks: Dictionary = sent[1]["data"] if sent.size() == 3 else {}
	_check(thanks.get("track") == "item" and thanks.get("of") == "the market" and thanks.get("words") == "The store takes 5 wood" and int(thanks.get("amount", 0)) == 5
		and int(thanks.get("gold", 0)) == int(given["paid"]) and thanks.get("bars", []).any(func(bar: Dictionary) -> bool: return bar["id"] == "wood" and int(bar["have"]) == 5)
		and thanks.get("place") == STORE and thanks.get("given") == {"wood": 5} and thanks.get("counted") == "5 wood",
		"804: then the store's thanks: its words, the count, the gold paid, wood's bar, the place and what was given (%s)" % [thanks])
	var pay: Dictionary = sent[2]["data"] if sent.size() == 3 else {}
	_check(pay.get("track") == "gold" and int(pay.get("amount", 0)) == int(given["paid"]) and pay.get("words") == Main.PAID_WORDS % int(given["paid"]),
		"804, economy's side: the gold paid floats as gold (%s)" % [pay])
	# Wood at its enough, under twice it: handed in (World.donate, thanked at the frame's end), a
	# half for what the town can use.
	var enough := int(_main.town_stock(STORE).filter(func(row: Dictionary) -> bool: return row["id"] == "wood")[0]["enough"])
	World.stockpile.deposit(STORE, "wood", enough - World.stockpile.count(STORE, "wood"), "test")
	var halves_was := int(World.towns.to_dict()[STORE]["regard"][me]["halves"])
	var handed := World.items.mint("wood_bundle", "found", "test")
	World.put_item(host, host, 1, handed)
	_check(World.donate(host, handed, STORE), "(a bundle handed in)")
	await get_tree().process_frame
	var used: Dictionary = World.towns.to_dict()[STORE]["regard"][me]
	_check(int(used["halves"]) == halves_was + int(World.economy.rules["town_regard"]["use"]) and used["why"].back() == Towns.REGARD_USE % "wood",
		"at its enough, under twice it: a half for wood the town can use (%s)" % [used["why"].back()])
	# The day's cap: two more short gifts move it only to day_most.
	for i in 2:
		_no_wood()
		var more := World.items.mint("wood_bundle", "found", "test")
		World.put_item(host, host, 1, more)
		_main.contribute(host, {"town": STORE, "give": [more], "gold": 0})
	var halves := int(World.towns.to_dict()[STORE]["regard"][me]["halves"])
	_check(halves == int(World.economy.rules["town_regard"]["day_most"]), "a day's gains capped at day_most halves (%d)" % halves)
	await _test_build_credit(host)
	# Away from the store: voice's refusal, nothing moved.
	var was := host.tile
	host.tile = Vector2i(-50, -50)
	var refused: Dictionary = _main.contribute(host, {"town": STORE, "give": [], "gold": 5})
	_check(refused.get("why") == Main.DONATE_AWAY and _main.ask_town_sheet(host, {"town": STORE}).get("at") == false
		and _main.ask_town_sheet(host, {"town": STORE})["pack"] == [], "away: refused in voice's words; the sheet not at, no pack")
	host.tile = was
	var treasury: int = World.stockpile.count(STORE, "gold")
	World.stockpile.take(STORE, "gold", treasury, "test")
	_main._hand_item(me, "hide", "test")
	var hide_uid: int = World.slot_uid(host, Array(host.slots).find("hide"))
	var count_before: int = _main.rewards_given.size()
	World.donate(host, hide_uid, STORE)
	await get_tree().process_frame
	var after: Array = _main.rewards_given.slice(count_before).map(func(each: Dictionary) -> Dictionary: return each["data"])
	var gold_floats: Array = after.filter(func(data: Dictionary) -> bool: return data["track"] == "gold")
	_check(after.any(func(data: Dictionary) -> bool: return data["track"] == "item" and data.get("counted") == "1 hide")
		and gold_floats.size() == 1 and not gold_floats[0].has("owed") and int(gold_floats[0]["amount"]) > 0 and World.stockpile.count(STORE, "gold") == 0,
		"826: an empty treasury: the hide thanked and paid in full, the trade's credit paying (%s)" % [after])
	World.stockpile.deposit(STORE, "gold", treasury, "test")
	World.economy._trade_debt.erase(STORE)  # The test's own debt: not left for later checks.


## 804 amended, the build credit: raws a queued build lacked, handed in,
## and gold given toward it are kept on its entry; when it stands, each
## giver is told in voice's words, and it keeps them as built_by.
func _test_build_credit(host: Player) -> void:
	var me := host.player_id
	World.towns.add_xp(STORE, 500, "test")
	var kind := ""
	for each: String in ["temple", "forge", "kitchen", "inn"]:
		if World.towns.unlock(STORE, each):
			kind = each
			break
	var short := World.towns.shortfall(STORE)
	_check(not kind.is_empty() and not short.is_empty(), "(a build begun and queued: %s, %s)" % [kind, short])
	if short.is_empty():
		return
	kind = str(short["kind"])
	var lacks: Dictionary = short["needs"]
	var raw := "ore" if lacks.has("ore") else str(lacks.keys()[0]) if not lacks.is_empty() else ""
	if not raw.is_empty():
		var sack := World.items.mint({"ore": "ore_sack", "wood": "wood_bundle"}.get(raw, "ore_sack"), "found", "test")
		World.put_item(host, host, 1, sack)
		World.donate(host, sack, STORE)
		await get_tree().process_frame
	# 918 amended (2): the card's "N of M" is the building's: M its whole (still wanted + given), the gift moving N
	# alone, never what the town owes its people.
	var card: Dictionary = _main.ask_town_sheet(host, {"town": STORE})["build"]
	var wanted := World.economy.contribution_wanted(STORE)
	_check(not card.is_empty() and int(card["wants"]) == int(wanted.get("gold", 0)) + World.economy.fund(STORE, kind),
		"the build card: wants is the %s's whole, %d (%s)" % [kind, int(card.get("wants", -1)), card])
	var owed_one: String = World.towns.residents(STORE)[0] if not World.towns.residents(STORE).is_empty() else ""
	var owed_was := int(World.production.worker(owed_one).get("owed", 0))
	if not owed_one.is_empty():
		World.production.set_owed(owed_one, owed_was + 9)
	var given := World.economy.contribute(STORE, me, 5) if World.gold_of(me) >= 5 else 0
	var card_after: Dictionary = _main.ask_town_sheet(host, {"town": STORE})["build"]
	_check(given == 5 and not owed_one.is_empty() and int(card_after.get("wants", -1)) == int(card.get("wants", -2))
		and int(card_after.get("fund", -1)) == int(card.get("fund", 0)) + 5,
		"9 owed %s and 5 given: M stays %d, the fund %d (%s)" % [owed_one, int(card.get("wants", -1)), int(card_after.get("fund", -1)), card_after])
	if not owed_one.is_empty():
		World.production.set_owed(owed_one, owed_was)
	var entry: Dictionary = World.towns.to_dict()[STORE]["buildings"].get(kind.trim_prefix(Towns.REPAIR), {})
	var by: Dictionary = entry.get("by", {}).get(me, {})
	_check((raw.is_empty() or int(by.get(raw, 0)) > 0) and (given == 0 or int(by.get("gold", 0)) == given),
		"what it lacked, handed in, and the gold given are credited to the build (%s)" % [by])
	World.towns._built(STORE, kind)
	var last: Dictionary = _main.rewards_given.back()["data"] if not _main.rewards_given.is_empty() else {}
	_check(last.get("track") == "deed" and last.get("big") == true and str(last.get("words", "")).begins_with("The %s stands, built with your " % Main._building_words(kind))
		and World.towns.to_dict()[STORE]["buildings"][kind].get("built_by", {}).has(me) and not World.towns.to_dict()[STORE]["buildings"][kind].has("by"),
		"when it stands, the giver told in a banner (%s); built_by kept" % last.get("words"))


func _no_wood() -> void:
	if World.stockpile.count(STORE, "wood") > 0:
		World.stockpile.take(STORE, "wood", World.stockpile.count(STORE, "wood"), "test")


## A herder's drove bought by the town (640, economy's side): as many as
## the treasury pays above gold_floor at the store's sheep price, the gold
## to the herder (taxed as a sale), never owed; then food bought for their
## keep, the gold back to the treasury.
func _test_drove() -> void:
	print("
== a herder's drove ==")
	var economy := World.economy
	var stock := World.stockpile
	World.production.add_worker("herder:test", "Grim", ["herder"], "nowhere/hut")
	var unit := maxi(roundi(economy.raw_price(STORE, "sheep") * float(economy.rules["store"]["buy"])), 1)
	var floor_gold := int(economy.rules.get("gold_floor", 0))
	var gold := stock.count(STORE, "gold")
	if gold > floor_gold + unit * 2:
		stock.take(STORE, "gold", gold - floor_gold - unit * 2, "test")
	var sheep := stock.count(STORE, "sheep")
	stock.deposit(STORE, "food", 5, "test")
	var food := stock.count(STORE, "food")
	_check(economy.buy_drove(STORE, "herder:test", 5, 0) == 2 and stock.count(STORE, "sheep") == sheep + 2 and stock.count(STORE, "gold") == floor_gold + int(Economy.taxed(unit * 2, "sale", economy.rules)[0])
		and int(World.production.worker("herder:test")["owed"]) == 0 and int(World.production.worker("herder:test")["purse"]) > 0,
		"a treasury with 2 sheep's worth over its floor buys 2 of 5, owing nothing (%d)" % stock.count(STORE, "sheep"))
	var purse := int(World.production.worker("herder:test")["purse"])
	var each := economy.raw_price(STORE, "food")
	stock.deposit(STORE, "gold", unit * 3, "test")
	var before := stock.count(STORE, "gold")
	var bought := economy.buy_drove(STORE, "herder:test", 1, 2)
	var ate := mini(2, floori(float(purse + unit) / each))
	_check(bought == 1 and stock.count(STORE, "food") == food - ate, "with the gold, food for their keep (%d eaten)" % (food - stock.count(STORE, "food")))
	_check(stock.count(STORE, "gold") == before - unit + int(Economy.taxed(unit, "sale", economy.rules)[0]) + ate * each, "the food's gold back to the treasury")
	World.production.remove_worker("herder:test")


## The "give_gold" command (614) in Main: to a second player beside the
## host, both told; refused out of reach, over the purse, to a resident.
func _test_give_in_town(host: Player) -> void:
	print("
== the give_gold command ==")
	_main._admit(4242, "11111111-0000-4000-8000-000000004242", "Bo")
	await get_tree().process_frame
	var bo: Player = null
	for entity in World.get_entities():
		if entity is Player and entity != host:
			bo = entity
	_check(bo != null, "a second player")
	if bo == null:
		return
	World._relocate(host, Vector2i(5, 3))
	World._relocate(bo, Vector2i(6, 3))
	var me := host.player_id
	World.add_gold(me, 20, "test")
	var had := World.gold_of(me)
	var bo_had := World.gold_of(bo.player_id)
	_check(_main.give_gold(host, {"to": str(bo.get_path()), "amount": 7}) == 7 and World.gold_of(me) == had - 7 and World.gold_of(bo.player_id) == bo_had + 7,
		"7 gold to Bo beside the host")
	_check(_main.give_gold(host, {"to": str(bo.get_path()), "amount": had + 1}) == 0 and World.gold_of(me) == had - 7, "not more than the host has")
	_check(_main.give_gold(host, {"from": str(bo.get_path()), "amount": 1}) == 0, "never taken from another player")
	World._relocate(bo, Vector2i(5 + World.COMPANION_REACH + 2, 3))
	_check(_main.give_gold(host, {"to": str(bo.get_path()), "amount": 1}) == 0 and World.gold_of(bo.player_id) == bo_had + 7, "nor out of reach")


## The console's "makers" (the coordinator's ask, after Hob's empty shelf):
## a maker's trade and town, their own make on the shelf counted, never a
## name; one with nothing says so; a smith's sword is not the medicine man's.
func _test_makers_command() -> void:
	print("\n== the console's makers: each maker's own goods on the shelf, by count, no names ==")
	var maker := "medicine_man:%s" % STORE
	var line := "medicine_man at %s" % STORE
	_check(World.production.add_worker(maker, "Probewort", ["medicine_man"], STORE, "test"), "(a medicine man in the town)")
	var empty: String = _main._makers_command(PackedStringArray(["makers", "medicine_man"]))
	_check("%s: nothing on the shelf" % line in empty and not "Probewort" in empty, "none made yet: nothing on the shelf (%s)" % empty)
	var potions := [World.items.mint("remedy", "made", "test"), World.items.mint("remedy", "made", "test")]
	for uid: int in potions:
		World.stockpile.stock_shop(STORE, uid, "Probewort", maker)
	var full: String = _main._makers_command(PackedStringArray(["makers"]))
	_check("%s: remedy x2" % line in full and not "Probewort" in full, "two remedies of his own, counted, his name kept out (%s)" % full)
	var town_line := Array(full.split("\n")).filter(func(each: String) -> bool: return each.begins_with("%s: shelf " % STORE))
	_check(town_line.size() == 1 and "remedy x2" in town_line[0] and "; store " in town_line[0], "the town's line: its whole shelf and its store's raws (%s)" % [town_line])
	_check(_main._makers_command(PackedStringArray(["makers", "no_such_trade"])) == "no makers matching no_such_trade", "a filter matching none says so")
	# A companion who stays to work for the town (767 amended): listed so, nameless.
	var stays := Townsfolk.COMPANION + "probe_stays"
	World.production.add_worker(stays, "Probehild", ["carpenter"], STORE, "test")
	World.towns._town(STORE)["residents"].append(stays)
	var with_her: String = _main._makers_command(PackedStringArray(["makers", "carpenter"]))
	_check("carpenter (a companion) at %s" % STORE in with_her and not "Probehild" in with_her, "a staying companion: '(a companion)', no name (%s)" % with_her)
	World.towns._town(STORE)["residents"].erase(stays)
	World.production.remove_worker(stays)
	for uid: int in potions:
		World.stockpile.take_from_shop(STORE, uid, "test")
		World.items.end(uid, "gone")
	World.production.remove_worker(maker)
