class_name Economy
extends RefCounted
## What things cost in a town, the players' own gold, and trade between
## them and the town (decision 280). Server only; World keeps one
## (World.economy), made by Main at boot from the snapshot ("economy":
## to_dict).
##
## Prices are worked out when asked, never stored. An item's value is its
## catalog "value", else what it is made from (made.from, each resource at
## rules' "value", each thing at its own value) and the work in it
## (made.steps / 600 x rules' "labour"), else its yield, else 1. The town's
## need scales it: short of what it wants (rules' "wants" by tag, more while
## it is threatened; "comfort" for raws) dearer up to "trade".max_factor,
## plenty cheaper down to min_factor.
##
## A player buys from a shop at its price, from their own gold: what its
## materials are worth and the sale tax on the rest go to the treasury (the
## stockpile's gold), and the rest to the purse of the resident who made it
## (the treasury's if no one did; decision 353 amended). The town buys
## from a player only what it is short of, at buy_ratio of its own price,
## and only while its treasury stays above gold_floor; the buy tax stays in
## the treasury. A player's gold is theirs: nothing takes it but buying.

## A town's count of residents on the dole changed (decision 353).
## Hidden types (npc's 393) with a rules entry of their own here: buy and
## sell factors on their trade, and a scoundrel's repay share.
const TYPE_RULES: Array[String] = ["merchant", "scoundrel"]
signal dole_changed(town: String, count: int)
## A purse changed, whatever moved it (a sale, a quest's reward, the dole, a
## commission, a starter ware...): World relays it as gold_changed, so the
## owner's client is told every time (ui, playtest on v0.1.195: Rolf's
## buttons stayed grey for a player with gold).
signal purse_changed(player_id: String, gold: int)
## Player [param player_id] gave [param gold] toward [param town]'s
## [param kind] (decision 499): Main thanks them in town experience
## ([param xp]).
signal contributed(town: String, player_id: String, kind: String, gold: int, xp: int)
## Caravan [param id] of [param town] sold its goods at [param market] for
## [param proceeds], [param wages] of it to its members (decision 504,
## for npc's road news: whether the wagon sold well).
signal caravan_sold(id: String, town: String, market: String, proceeds: int, wages: int)
## A wanderer is due at pond [param pond], where player [param player_id]
## has been fishing a while (decision 805, the core loop's first slice):
## enemy-ai spawns [param kind] ("boar" on a player's first visit, then
## ponds.wanderer.then; "wolf" a pair) out of sight with a goal at
## [param at], the cell their cast was made at (pond_cast). Once per pond
## per player a game day, from Economy.tick.
signal wanderer_due(pond: String, player_id: String, kind: String, at: Vector2i)
## Player [param player_id] was refused at [param town]'s smith for [param short] ore the town lacks
## (835, from note_wanted, as World.counter_order refuses): the moment, for companions' dig want
## (TASK 63, the interface agreed with companions). Sim state only: no log line.
signal ore_noted(town: String, player_id: String, short: int)

const PATH := "res://levels/economy.json"
const TREASURY := "the town"
const SELL := "sell"
const BUY := "buy"
## A counter's fence state (586): the fence's by day, by night; "" any
## other counter.
const FENCE_DAY := "day"
const FENCE_NIGHT := "night"
## A thing made of things is valued that many steps down at most.
const MAX_DEPTH := 4

var rules := {}
var stockpile: Stockpile
var production: Production
## () -> int: the World's steps.
var clock := Callable()
## () -> Dictionary: id -> definition (Items' by default), what prices read.
var catalog := Callable()
## (town, player id) -> bool: whether [param town]'s regard of the player
## reads "trusted" (Towns.regard_word; set by Main; 831). Never while unset.
var trusted_of := Callable()
## (town, building kind) -> bool: whether it stands (Towns', set by Main),
## for a need met at a building. None stands while unset.
var building_stands := Callable()
## (town) -> {kind, job, steps, needs}: what the town's next build lacks
## (Towns.shortfall, set by Main; decision 499). {} while unset.
var shortfall := Callable()
## (town) -> bool: whether a town's first harvest is still to come
## (Towns.before_harvest, set by Main; 652): its caravans keep
## founding.keep_days of food a head till then. Never while unset.
var before_harvest := Callable()
## (town) -> [{id, market, eta (world ticks), risk (0..1)}]: the trade
## routes from the town to a market (maps' TradeRoutes, set by Main;
## decision 504). None while unset.
var trade_routes := Callable()
## (route_id, cargo {items, goods, members}, from_end) -> caravan id, ""
## for none: TradeRoutes.send, set by Main.
var send_caravan := Callable()
## Town -> how many it fed or let go hungry, as last told (dole_changed).
var _dole := {}

## Player id -> gold.
var _purses: Dictionary[String, int] = {}
## Player id -> [{step, count, why, gold}], the last LOG_SIZE changes.
var _log: Dictionary[String, Array] = {}
## Town -> resource -> the last price a unit the store paid for it
## (decision 498): a maker never buys under it.
var _paid: Dictionary = {}
## Hauler id -> the step they last carried a load (who carries next).
var _hauled: Dictionary = {}
## Where players' gifts went, by town (fund_use; 918 amended (1)'s soak, never saved).
var _fund_use: Dictionary = {}
## Place -> gold the outside trade fronted it to pay players in full when its
## treasury ran dry (826, Jeff: "town shouldn't owe players"): the NPC side's
## debt, never shown to a player; repaid by _repay_trade (its gold above
## gold_floor, once its workers are paid) and the caravan's takings.
var _trade_debt: Dictionary = {}
## Place -> {gold, day}: the outside trade's credit for paying players there
## (826, the coordinator's capped, refilling credit): trade_credit.per_day a
## game day, up to trade_credit.most, a day's refill paying any trade debt first.
var _trade_purse: Dictionary = {}
## Maker id -> the step their apprentice's wage was last paid (498 amended).
var _apprentice_paid: Dictionary = {}
## Town -> building id -> gold players gave toward it, not yet spent (499).
var _funds: Dictionary = {}
## Caravan id -> {town, route, market, risk, eta, members, goods, home}:
## the town's caravans on the road (504; home true on the way back).
var _caravans: Dictionary = {}
## Market id -> resource -> how much it bought lately (its price falls).
var _bought: Dictionary = {}
## The day (now / day_steps) caravans were last thought of, and the
## market's buying last eased.
var _trade_day := -1
## The temple's alms by town (decision 546): the offerings for being
## brought back, paying the priest's wage first, the rest the altar's.
var _alms: Dictionary = {}
## The gold laid below at the barrow's altar by town (546), and the day it
## last went down (-1: never).
var _below: Dictionary = {}
var _down_day: Dictionary = {}
## The day of the last wage floor turn (decision 528), -1 before the first.
var _floor_day := -1
## The grave robbers' purse by barrow level (580, economy's side), and the
## day they last lifted from the altars.
var _bands: Dictionary = {}
var _band_day := -1
## What each worker the town owes is owed for: worker id -> [resource]
## (522 amended: the head build's suppliers paid first).
var _owed_what: Dictionary = {}
## Each import on the shelf's landed cost: uid -> gold (decision 514).
var _landed: Dictionary = {}
## A rich resident's want the shelf couldn't meet, a commission for the
## next caravan (514 amended): town -> worker id.
var _commissions: Dictionary = {}
## The game day each town first had a priest (546 amended (2)): {town: day}; saved.
var _priest_since: Dictionary = {}
## Each pond's fish (805): {pond place id: {fish, day}}, the day its count
## was last refilled to; saved.
var _ponds: Dictionary = {}
## Who is fishing where (805): {pond: {player id: {since, last}}}, the step
## their first cast of this visit and their latest; not saved.
var _anglers: Dictionary = {}
## Wanderers sent (805): {pond: {player id: {count, day}}}; saved.
var _wandered: Dictionary = {}
## The players who have had the stall's first free ware (856): {player id:
## true}; saved as "first_free".
var _first_free: Dictionary = {}
## The workings' yield (835): {place: {period, quota, mined}}, the sacks
## its seams hold this period and how many were dug; saved.
var _workings: Dictionary = {}
## A player's ore wanted at a town's smith (835): {town: {player id:
## {ore, day}}}, a reforge refused for the ore it lacks; sim state only,
## never a log line; saved.
var _wanted: Dictionary = {}
## The workings' upkeep (835 amended (3)): {town: {period, smith, kept, used}}; saved.
var _upkeep: Dictionary = {}
## Camp traders (799): camp place id -> {stock {item: count}, purse, restocked (day)}.
var _camp_traders: Dictionary = {}
const LOG_SIZE := 50


func _init(saved := {}, with_stockpile: Stockpile = null, with_production: Production = null, with_clock := Callable(),
		with_rules := {}, with_catalog := Callable()) -> void:
	clock = with_clock
	stockpile = with_stockpile if with_stockpile != null else Stockpile.new({}, with_clock)
	production = with_production if with_production != null else Production.new({}, stockpile, null, with_clock, with_rules)
	rules = with_rules if not with_rules.is_empty() else Production.read_rules(PATH)
	catalog = with_catalog if with_catalog.is_valid() else Economy.items_defs
	from_dict(saved)


## Every item definition, by id.
static func items_defs() -> Dictionary:
	var out := {}
	for id: String in Items.ids():
		out[id] = Items.def(id)
	return out


## [param amount] of gold changing hands in a [param kind] of transaction
## ("sale", "buy", "trade", "wage": rules' "tax"), split [to the town, to
## the payee]: the tax rounded down, the payee the rest.
static func taxed(amount: int, kind: String, with_rules: Dictionary) -> Array[int]:
	var classes: Dictionary = with_rules.get("tax_class", {})
	var taxes: Dictionary = with_rules.get("tax", {})
	# A class with no rate of its own (rules before tax_class) pays tax.sale.
	var rate := float(classes[kind]) if classes.has(kind) else float(taxes.get(kind, taxes.get("sale", 0.0) if kind in GOODS_CLASSES else 0.0))
	var cut := int(floor(amount * rate))
	return [cut, amount - cut]


const GOODS_CLASSES: Array[String] = ["staple", "made", "luxury"]


## The tax class a sale of thing [param id] pays (decision 498; Jeff: "taxes
## can be most higher on luxury goods which the rich prefer then wages are
## paid by town"): "luxury" for a thing tagged luxury, "staple" for food and
## the raw resources, "made" for the rest. Rates in economy.json tax_class.
static func goods_class(id: String) -> String:
	var tags: Array = Items.def(id).get("tags", []) if not Items.def(id).is_empty() else []
	if "luxury" in tags:
		return "luxury"
	if "food" in tags or id in Stockpile.RESOURCES or not Items.yield_of(id).is_empty():
		return "staple"
	return "made"


func now() -> int:
	return int(clock.call()) if clock.is_valid() else 0


# --- The healer's care (decision 584 amended) --------------------------------------

## The ways into a healer's care: the bypass, handed at his hut (gold, herbs,
## antlers), and his first errand done (quest, npc's).
const CARE_WAYS: Array[String] = ["gold", "herbs", "antlers", "quest"]
## The ways that count as his first errand done, opening his further
## errands (npc's chain): five herbs, however handed.
const CARE_QUEST_WAYS: Array[String] = ["herbs", "quest"]


## What a healer's hut takes for his care (rules' return.care; Jeff: "5
## herbs, 5 antlers or 10 gold to bypass the quest"), {retainer, herbs,
## antlers, sick, word_days}: any one puts a player in his care at once.
## sick and word_days (npc's kin errand) only at a hut in a town
## ([param in_town]); a hut out in the land (Hob's) asks the rest alone.
func care_rule(in_town: bool) -> Dictionary:
	var rule: Dictionary = rules.get("return", {}).get("care", {})
	return {"retainer": int(rule.get("retainer", 10)), "herbs": int(rule.get("herbs", 5)), "antlers": int(rule.get("antlers", 5)),
		"sick": int(rule.get("sick", 1)) if in_town else 0, "word_days": int(rule.get("word_days", 1)) if in_town else 0}


## [param had] (a record's way in, "" for none) after [param way]: the way
## kept, "" if [param way] changes nothing. His first errand done upgrades a
## paid way (gold, antlers) to it; nothing else replaces a way in.
static func care_after(had: String, way: String) -> String:
	if way not in CARE_WAYS:
		return ""
	if had.is_empty():
		return way
	if way in CARE_QUEST_WAYS and had not in CARE_QUEST_WAYS:
		return way
	return ""


# --- Players' gold -------------------------------------------------------------------

## [param player_id]'s gold.
func gold(player_id: String) -> int:
	return int(_purses.get(player_id, 0))


## Gives [param player_id] [param amount] gold (taken, for an amount under
## 0, never below none) for [param why] ("purse", "sold sword"...): their
## gold now.
func add_gold(player_id: String, amount: int, why := "") -> int:
	if player_id.is_empty():
		return 0
	var had := gold(player_id)
	var now_gold := maxi(had + amount, 0)
	_purses[player_id] = now_gold
	var lines: Array = _log.get(player_id, [])
	lines.append({"step": now(), "count": now_gold - had, "why": why, "gold": now_gold})
	if lines.size() > LOG_SIZE:
		lines.pop_front()
	_log[player_id] = lines
	print(World.masked("[economy] a player %s %s %d gold (%s): %d now, step %d" % [Companion.tag(player_id), "got" if now_gold >= had else "spent",
		absi(now_gold - had), why if why != "" else "no reason said", now_gold, now()]))
	purse_changed.emit(player_id, now_gold)
	return now_gold


## [param from_id] gives [param to_id] [param amount] gold (decision 614,
## Jeff: gold is traded in game, never an item): a transfer between the two
## records, so no gold leaves the world; each log names the other
## ([param from_name], [param to_name]). A purse may be a companion's,
## "companion:<keeper id>". The amount given: 0, and nothing moves, for
## an amount under 1, over what [param from_id] has, or to themselves.
func give_gold(from_id: String, to_id: String, amount: int, from_name := "", to_name := "") -> int:
	if from_id.is_empty() or to_id.is_empty() or from_id == to_id or amount < 1 or amount > gold(from_id):
		return 0
	add_gold(from_id, -amount, "gave to %s" % (to_name if not to_name.is_empty() else to_id))
	add_gold(to_id, amount, "given by %s" % (from_name if not from_name.is_empty() else from_id))
	return amount


## The purse id of [param keeper_id]'s companion (614).
static func companion_purse(keeper_id: String) -> String:
	return "companion:%s" % keeper_id


## [param player_id]'s last changes of gold, oldest first.
func gold_log(player_id: String) -> Array:
	return _log.get(player_id, []).duplicate(true)


# --- Prices --------------------------------------------------------------------------

## What [param id] is worth, before the town's need: at least 1.
func value_of(id: String, cat := {}, depth := 0) -> int:
	if cat.is_empty():
		cat = catalog.call()
	var def: Dictionary = cat.get(id, {})
	if def.has("value") and int(def["value"]) > 0:
		return int(def["value"])
	var values: Dictionary = rules.get("value", {})
	var made: Variant = def.get("made", {})
	if made is Dictionary and not made.is_empty() and depth < MAX_DEPTH:
		var total := 0.0
		var from: Dictionary = made.get("from", {})
		for what: String in from:
			var each := float(values.get(what, 1)) if what in Stockpile.RESOURCES or not cat.has(what) \
					else float(value_of(what, cat, depth + 1))
			total += each * int(from[what])
		total += float(made.get("steps", 0)) / 600.0 * float(rules.get("labour", 1))
		return maxi(roundi(total), 1)
	var yields: Variant = def.get("yield", {})
	if yields is Dictionary and not yields.is_empty():
		var total := 0.0
		for what: String in yields:
			total += float(values.get(what, 1)) * int(yields[what])
		return maxi(roundi(total), 1)
	return 1


## How short [param town] is of [param id]: 0..1 short of what it wants
## (1 for none at all), under 0 for more than it wants (-1 for twice as
## much, or for something it does not want at all).
func short_of(town: String, id: String, cat := {}) -> float:
	if cat.is_empty():
		cat = catalog.call()
	var def: Dictionary = cat.get(id, {})
	var yields: Variant = def.get("yield", {})
	if yields is Dictionary and not yields.is_empty():
		var most := -1.0
		for what: String in yields:
			most = maxf(most, _short(stockpile.count(town, what), production.comfort(town, what)))
		return most
	var wants: Dictionary = rules.get("wants", {})
	var extra: Dictionary = rules.get("uneasy_extra", {}) if production.tier(town) == Production.DEFEND else {}
	var have := _gear_by_tag(town, cat)
	var most := -1.0
	for tag: Variant in Production.want_tags(id, def.get("tags", []), rules):  # As the wants read them (954).
		if wants.has(tag):
			most = maxf(most, _short(int(have.get(tag, 0)), int(wants[tag]) + int(extra.get(tag, 0))))
	return most


static func _short(have: int, want: int) -> float:
	if want <= 0:
		return -1.0
	return clampf(float(want - have) / want, -1.0, 1.0)


## [param town]'s gear (store and shop) counted by tag.
func _gear_by_tag(town: String, cat: Dictionary) -> Dictionary:
	var out := {}
	var uids := stockpile.items(town)
	uids.append_array(stockpile.shop(town))
	for uid in uids:
		var id := stockpile.book.id_of(uid)
		for tag: Variant in Production.want_tags(id, cat.get(id, {}).get("tags", []), rules):  # 954.
			out[str(tag)] = int(out.get(str(tag), 0)) + 1
	return out


## The need's scale on a price: up to max_factor when short of all of it,
## down to min_factor for plenty.
func factor(short: float) -> float:
	var trade: Dictionary = rules.get("trade", {})
	var most := float(trade.get("max_factor", 2.0))
	var least := float(trade.get("min_factor", 0.5))
	return 1.0 + short * (most - 1.0) if short >= 0.0 else 1.0 + -short * (least - 1.0)


## What [param town] asks for [param id] in its shop ([param side] SELL),
## or pays a player for one (BUY: buy_ratio of that, before the buy tax).
## At least 1.
func price(town: String, id: String, side := SELL, cat := {}) -> int:
	if cat.is_empty():
		cat = catalog.call()
	var asked := maxi(roundi(value_of(id, cat) * factor(short_of(town, id, cat))), 1)
	if side == BUY:
		return maxi(int(floor(asked * float(rules.get("trade", {}).get("buy_ratio", 0.5)))), 1)
	return asked


## What [param id]'s materials are worth, before the town's need: its
## recipe's from (each resource at rules' "value", each thing at its own
## value); 0 for a thing not made.
func materials(id: String, cat := {}) -> int:
	if cat.is_empty():
		cat = catalog.call()
	var made: Variant = cat.get(id, {}).get("made", {})
	if not made is Dictionary or made.is_empty():
		return 0
	var values: Dictionary = rules.get("value", {})
	var total := 0.0
	var from: Dictionary = made.get("from", {})
	for what: String in from:
		var each := float(values.get(what, 1)) if what in Stockpile.RESOURCES or not cat.has(what) 				else float(value_of(what, cat, 1))
		total += each * int(from[what])
	return roundi(total)


## A player's sale refused for a kind the town wants but holds enough of now, and for a kind no want of the town's
## covers (TASK 77, voice's words: "those" the kind, "for now" since it buys again once its stock falls).
const ENOUGH := "the town has enough of those for now"
const NO_USE := "the town has no use for that"


## Whether [param town] would buy [param id] from a player now, and why
## not: "" for yes.
func refuses(town: String, id: String, cat := {}) -> String:
	if cat.is_empty():
		cat = catalog.call()
	if not cat.has(id):
		return NO_USE
	var yields: Variant = cat[id].get("yield", {})
	if yields is Dictionary and yields.has("gold"):
		return "gold is given, not sold: donate it to the town"
	if rules.get("maker_only", {}).has(id):
		return str(rules["maker_only"][id])  # Only its maker buys it (562: the herbs).
	if _wants_none(id, cat):
		return NO_USE  # A looted pick (954), a bandaging kit (TASK 77): no want of the town's is of its kind, so never "enough".
	if short_of(town, id, cat) <= 0.0:
		return ENOUGH
	return ""  # Never "can't pay" (826): a player's sale is paid in full (pay_for_player).


## Whether [param id] is a thing (no raw's yield) none of whose wanted tags is one of the town's wants, so the town
## never wants it: one whose only wanted tags economy.json's want_tags_not strips (954: the pick), or one of no wanted
## kind at all (TASK 77: the bandaging kit, tool and medical; a crown). A raw is judged by its comfort ("enough").
func _wants_none(id: String, cat: Dictionary) -> bool:
	var wants: Dictionary = rules.get("wants", {})
	var def: Dictionary = cat.get(id, {})
	if def.get("yield", {}) is Dictionary and not (def.get("yield", {}) as Dictionary).is_empty():
		return false
	return not Production.want_tags(id, def.get("tags", []), rules).any(func(tag: Variant) -> bool: return wants.has(tag))


## [param town]'s shop, for a shop panel: [{uid, id, price}] by uid.
func goods(town: String, fence := "", player_id := "") -> Array[Dictionary]:
	var cat: Dictionary = catalog.call()
	var out: Array[Dictionary] = []
	var uids := stockpile.shop(town)
	uids.sort()
	for uid in uids:
		var id := stockpile.book.id_of(uid)
		out.append({"uid": uid, "id": id, "price": shop_price(town, uid, fence, player_id, cat)})
	return out


## What player [param player_id] pays [param town]'s shop for [param uid]
## (831): its price, the fence's by day where he marks up (marks_up), a
## trusted player's (trusted_buy) wherever he doesn't.
func shop_price(town: String, uid: int, fence := "", player_id := "", cat := {}) -> int:
	var asked := fence_markup(item_price(town, uid, cat), fence)
	if marks_up(fence) or not trusted(town, player_id):
		return asked
	return _trusted_buy_of(town, stockpile.book.id_of(uid), asked, cat, player_id)


## A trusted player's price for one [param id] asked at [param asked]
## (831): trusted_buy, but never down to what the town would pay them back
## for one (its offer, its tanner's trophy price, its store's for the raw),
## so buying it and selling it back makes no gold; never over asked.
func _trusted_buy_of(town: String, id: String, asked: int, cat := {}, player_id := "") -> int:
	return mini(asked, maxi(trusted_buy(asked), _paid_back(town, id, cat, player_id) + 1))


## The most [param town] pays for one [param id] (831): to anyone, or to
## player [param player_id] where they get the trusted 10% on a hand-in
## (a trophy at its tanner's: trusted_sell, not shelved).
func _paid_back(town: String, id: String, cat := {}, player_id := "") -> int:
	if cat.is_empty():
		cat = catalog.call()
	var most := Economy.taxed(price(town, id, BUY, cat), "buy", rules)[1] if refuses(town, id, cat).is_empty() else 0
	if not trophy_trade(id).is_empty():
		var give := trophy_price(id)
		if never_sold_back(id, cat):
			give = trusted_sell(town, player_id, id, give, cat, false)  # Never clamped: no loop back here.
		most = maxi(most, give)
	if id in Stockpile.RESOURCES:
		most = maxi(most, bank_price(town, "", id, 1))
	var yields: Variant = cat.get(id, {}).get("yield", {})
	if yields is Dictionary and not (yields as Dictionary).is_empty():
		var banked := 0
		for what: String in yields:
			banked += bank_price(town, "", what, int(yields[what]))
		most = maxi(most, banked)
	return most


## Whether [param town] gives player [param player_id] its trusted prices
## (831): town_regard.trusted_price.on and its regard of them "trusted".
func trusted(town: String, player_id: String) -> bool:
	if player_id.is_empty() or not trusted_of.is_valid() or not bool(_trusted_rule().get("on", false)):
		return false
	return bool(trusted_of.call(town, player_id))


func _trusted_rule() -> Dictionary:
	return rules.get("town_regard", {}).get("trusted_price", {})


## A trusted player's price for what costs [param asked] (831): asked x
## trusted_price.buy, at least 1 gold off from 2 up; 1 stays 1.
func trusted_buy(asked: int) -> int:
	if asked < 2:
		return asked
	return mini(asked - 1, floori(asked * float(_trusted_rule().get("buy", 0.9))))


## What [param town] pays player [param player_id] for one [param id]
## whose plain price is [param plain] (831): a trusted player's is plain x
## trusted_price.sell, at least 1 gold more from 2 up. On a good the town
## never sells back ([param shelved] false and never_sold_back: a raw
## banked, a trophy at its tanner's) that is the whole of it (the
## coordinator's ruling (b)), but under the trusted price of any one of it
## a counter sale left on the shelf; on any other, always under what they would
## pay for one at that counter (_trusted_buy_of), so no buy and sell back
## makes gold. Never under plain.
func trusted_sell(town: String, player_id: String, id: String, plain: int, cat := {}, shelved := true) -> int:
	if plain < 2 or not trusted(town, player_id):
		return plain
	var up := maxi(plain + 1, ceili(plain * float(_trusted_rule().get("sell", 1.1))))
	if not shelved and never_sold_back(id, cat):
		# A trophy sold at the counter sits on the shelf (gear): while one is
		# there, under what a trusted player would pay for it.
		for uid in stockpile.shop(town):
			if stockpile.book.id_of(uid) == id:
				up = mini(up, trusted_buy(item_price(town, uid, cat)) - 1)
		return maxi(plain, up)
	var asked := price(town, id, SELL, cat)
	return maxi(plain, mini(up, _trusted_buy_of(town, id, asked, cat, player_id) - 1))


## Whether no shop ever sells [param id] (an item or a resource) to a
## player once a town has it (831, ruling (b)): a raw one banked or a
## trophy given in. Not when it is made (Production shelves it) or a
## luxury (caravans shelve it), nor when what it yields is also yielded by
## such a made or imported thing (a cloth bolt's cloth). Gear sold at the
## counter goes onto its shelf: those calls pass shelved.
func never_sold_back(id: String, cat := {}) -> bool:
	if cat.is_empty():
		cat = catalog.call()
	if _shelvable(id, cat):
		return false
	var yields: Dictionary = {id: 1} if id in Stockpile.RESOURCES else cat.get(id, {}).get("yield", {})
	if yields.is_empty():
		return not trophy_trade(id).is_empty()
	for other: String in cat:
		if not _shelvable(other, cat):
			continue
		var theirs: Variant = cat[other].get("yield", {})
		if theirs is Dictionary:
			for what: String in yields:
				if (theirs as Dictionary).has(what):
					return false
	return true


func _shelvable(id: String, cat: Dictionary) -> bool:
	var made: Variant = cat.get(id, {}).get("made")
	return (made is Dictionary and not (made as Dictionary).is_empty()) or is_luxury(id, cat)


## What [param town] would pay for each of [param ids] (the things a player
## carries): id -> gold paid, the tax taken; the ones it won't buy left out.
func offers(town: String, ids: Array, player_id := "") -> Dictionary:
	var cat: Dictionary = catalog.call()
	var out := {}
	for id: Variant in ids:
		var key := str(id)
		if not key.is_empty() and not out.has(key) and refuses(town, key, cat).is_empty():
			out[key] = trusted_sell(town, player_id, key, Economy.taxed(price(town, key, BUY, cat), "buy", rules)[1], cat,
				(cat.get(key, {}).get("yield", {}) as Dictionary).is_empty())
	return out


## Barter's offers (decision 560): what [param town] pays for each of
## [param ids], the tax taken, and how many it takes at that price before
## it has enough: id -> {gold, up_to}; the ones it won't buy left out.
func buys(town: String, ids: Array, player_id := "") -> Dictionary:
	var cat: Dictionary = catalog.call()
	var paid := offers(town, ids, player_id)
	var out := {}
	for id: String in paid:
		out[id] = {"gold": int(paid[id]), "up_to": up_to(town, id, cat)}
	return out


## How many [param id] [param town] takes before it has enough of it: for
## a raw good the most of its yields that fit under rules' "comfort", for
## gear the most room under any of its tags' "wants". At least 1 for a
## thing it is short of now, 0 for one it is not.
func up_to(town: String, id: String, cat := {}) -> int:
	if cat.is_empty():
		cat = catalog.call()
	if short_of(town, id, cat) <= 0.0:
		return 0
	var def: Dictionary = cat.get(id, {})
	var most := 1
	var yields: Variant = def.get("yield", {})
	if yields is Dictionary and not yields.is_empty():
		for what: String in yields:
			var room := production.comfort(town, what) - stockpile.count(town, what)
			if room > 0 and int(yields[what]) > 0:
				most = maxi(most, ceili(float(room) / int(yields[what])))
		return most
	var wants: Dictionary = rules.get("wants", {})
	var extra: Dictionary = rules.get("uneasy_extra", {}) if production.tier(town) == Production.DEFEND else {}
	var have := _gear_by_tag(town, cat)
	for tag: Variant in Production.want_tags(id, def.get("tags", []), rules):  # 954.
		if wants.has(tag):
			most = maxi(most, int(wants[tag]) + int(extra.get(tag, 0)) - int(have.get(tag, 0)))
	return most


## What [param town] pays for grave goods (decision 560: the coordinator's
## ruling, Jeff's to move): the merchant takes them fenced, at half the
## town's price [param paid] (at least 1); the other half stays in the
## treasury.
static func fenced(paid: int, factor := 0.5) -> int:
	return maxi(floori(paid * factor), 1)


# --- The fence (decision 586: Snagfin) ------------------------------------------

## The fence's rules (economy.json "fence"): {by (a settled resident's
## id), factor, day_markup}.
func fence_rule() -> Dictionary:
	var rule: Variant = rules.get("fence", {})
	return rule if rule is Dictionary else {}


## The fence's worker id, if he is in his town now ("" if none, or away).
func fence_by() -> String:
	var by := str(fence_rule().get("by", ""))
	var who := production.worker(by) if not by.is_empty() else {}
	return by if not who.is_empty() and not bool(who.get("away", false)) else ""


## Whether it is night (dark under the open sky): the fence buys then.
func is_night() -> bool:
	return DayNight.daylight(now()) < DayNight.DARK_LIGHT


## What the fence pays for a thing the town would pay [param paid] for.
func fence_price(paid: int) -> int:
	return Economy.fenced(paid, float(fence_rule().get("factor", 0.5)))


## [param asked] marked up at the fence's counter by day where he marks
## up (marks_up), else as asked.
func fence_markup(asked: int, fence: String) -> int:
	return ceili(asked * float(fence_rule().get("day_markup", 1.0))) if marks_up(fence) else asked


## Whether goods at a counter in fence state [param fence] are dear and its
## trusted prices off (586 amended (1), the coordinator's ruling (a), Jeff's
## to undo): by day, and only where fence.day_markup_at says. "own": a
## counter of his own, and he has none yet (his night fencing rides the
## town's store counter), so never today; "store": the town's store counter
## he fronts, as 586 built it. Missing: "own".
func marks_up(fence: String) -> bool:
	return fence == FENCE_DAY and str(fence_rule().get("day_markup_at", "own")) == "store"


## Why grave goods aren't bought at a counter whose fence state is
## [param fence] ("" bought: the fence's at night).
static func fence_refuses(fence: String) -> String:
	return "" if fence == FENCE_NIGHT else "not by day" if fence == FENCE_DAY else "won't buy that"


# --- A maker barters (decision 562, barter's phase 2) ------------------------------

## The trades of worker [param worker_id]'s recipes' materials: resource ->
## how many their shelf's worth of makes uses (each recipe of their trade
## its "stock", else shop_cap, times its from).
func maker_materials(worker_id: String, cat := {}) -> Dictionary:
	if cat.is_empty():
		cat = catalog.call()
	var trades: Array = production.worker(worker_id).get("trades", [])
	var at := production.workshop_of(worker_id)
	var out := {}
	for id: String in cat:
		var made: Variant = cat[id].get("made", {})
		if not made is Dictionary or str(made.get("by", "")) not in trades or not production.makes(at, id):
			continue
		var shelf := int(made.get("stock", rules.get("shop_cap", 6)))
		var from: Dictionary = made.get("from", {})
		for what: String in from:
			if what in Stockpile.RESOURCES:
				out[what] = int(out.get(what, 0)) + shelf * int(from[what])
	return out


## Worker [param worker_id]'s own make on their town's shelf, for the
## barter window: [{uid, id, price}] by uid, at maker_price; with what
## they inherited (sells_as_own).
func maker_goods(worker_id: String) -> Array[Dictionary]:
	var town := str(production.worker(worker_id).get("town", ""))
	var cat: Dictionary = catalog.call()
	var out: Array[Dictionary] = []
	for each in goods(town):
		if sells_as_own(worker_id, town, int(each["uid"]), cat):
			each["price"] = maker_price(town, int(each["uid"]), cat)
			out.append(each)
	return out


## Whether maker [param worker_id] sells [param uid] on [param town]'s
## shelf as their own (562 amended (8)): they made it, or a maker no longer
## among the town's workers did (a healer gone in old age, 759; one who
## left), of a thing their own trade makes. Never a living maker's of the
## town, nor the town's own stock (no maker).
func sells_as_own(worker_id: String, town: String, uid: int, cat := {}) -> bool:
	var maker := stockpile.maker_of(town, uid)
	if maker == worker_id:
		return true
	if maker.is_empty():
		return false
	var other := production.worker(maker)
	if not other.is_empty() and str(other.get("town", "")) == town:
		return false
	if cat.is_empty():
		cat = catalog.call()
	var made_by := str(cat.get(stockpile.book.id_of(uid), {}).get("made", {}).get("by", ""))
	return not made_by.is_empty() and made_by in production.worker(worker_id).get("trades", [])


## What a maker asks for their own make [param uid] at [param town]: the
## shop's price, never under its worth (value_of: the medicine man's potion
## 4, though his hut wants none of it).
func maker_price(town: String, uid: int, cat := {}) -> int:
	if cat.is_empty():
		cat = catalog.call()
	return maxi(item_price(town, uid, cat), value_of(stockpile.book.id_of(uid), cat))


## What maker [param worker_id] pays from their own purse for each of
## [param ids] (a player's things): only those yielding their recipes'
## materials, each yield at its value times the maker's own need (their
## shelf's worth of makes, less their store's: factor), id -> {gold,
## up_to}; up_to as many as that need takes and their purse pays for.
func maker_buys(worker_id: String, ids: Array) -> Dictionary:
	var cat: Dictionary = catalog.call()
	var who := production.worker(worker_id)
	var town := str(who.get("town", ""))
	var wants := maker_materials(worker_id, cat)
	var out := {}
	for raw: Variant in ids:
		var id := str(raw)
		var yields: Variant = cat.get(id, {}).get("yield", {})
		if id.is_empty() or out.has(id) or not yields is Dictionary or yields.is_empty():
			continue
		var gold := 0.0
		var most := 0
		for what: String in yields:
			if not wants.has(what):
				gold = 0.0
				break
			var have := stockpile.count(town, what)
			gold += float(rules.get("value", {}).get(what, 1)) * factor(_short(have, int(wants[what]))) * int(yields[what])
			most = maxi(most, ceili(float(int(wants[what]) - have) / maxi(int(yields[what]), 1)))
		var each := maxi(roundi(gold), 1)
		if gold <= 0.0 or most <= 0:
			continue
		# Whatever his purse (562 amended (9)): a swap settles only the
		# difference, and maker_quote says when he can't pay that.
		out[id] = {"gold": each, "up_to": most}
	return out


## A barter with maker [param worker_id] priced (decision 562), as
## barter_quote: [param gives] the player's things ([{id}]) bought from the
## maker's purse, [param takes] uids of their own make off their town's
## shelf at maker_price. {ok, gives, takes, balance, why}.
func maker_quote(worker_id: String, player_id: String, gives: Array, takes: Array) -> Dictionary:
	var cat: Dictionary = catalog.call()
	var town := str(production.worker(worker_id).get("town", ""))
	var out := {"ok": false, "gives": [], "takes": [], "balance": 0, "why": ""}
	var offered := maker_buys(worker_id, gives.map(func(give: Dictionary) -> String: return str(give["id"])))
	var counts := {}
	var paid := 0
	for give: Dictionary in gives:
		var id := str(give["id"])
		if bool(give.get("fenced", false)):
			out["why"] = Economy.fence_refuses("")  # Only the fence buys grave goods (586).
			return out
		counts[id] = int(counts.get(id, 0)) + 1
		if not offered.has(id) or int(counts[id]) > int(offered[id]["up_to"]):
			out["why"] = "%s has no use for that" % production.worker(worker_id).get("name", "they") if not offered.has(id) 					else "%s has enough of that" % production.worker(worker_id).get("name", "they")
			return out
		out["gives"].append(int(offered[id]["gold"]))
		paid += int(offered[id]["gold"])
	var cost := 0
	var shelf := stockpile.shop(town)
	for uid: int in takes:
		if uid not in shelf or takes.count(uid) > 1 or not sells_as_own(worker_id, town, uid, cat):
			out["why"] = "that is no longer for sale"
			return out
		var each := maker_price(town, uid, cat)
		out["takes"].append(each)
		cost += each
	if gold(player_id) + paid < cost:
		out["why"] = "not enough gold (%d)" % (cost - paid)
		return out
	# He pays for the gives from his purse and his hut's gold, with what the
	# takes bring him in the same swap (562 amended (9)); what those don't
	# cover the trade fronts (826: a player's sale is paid in full).
	out["balance"] = paid - cost
	out["ok"] = true
	return out


## Maker [param worker_id] buys a [param id] from [param player_id] for
## [param at] gold (priced by maker_quote) from their own purse: the
## maker's expense ("makers have more expense"), earned back as the maker's
## share of what they make of it. The thing is the caller's to bank in the
## maker's store. False, nothing paid, if they can't.
func maker_sell(worker_id: String, player_id: String, id: String, at: int) -> bool:
	_maker_pays(worker_id, at, "bought %s from a player" % id)
	add_gold(player_id, at, "sold %s to %s" % [id, production.worker(worker_id).get("name", "")])
	return true


## A maker's swap with [param player_id], priced by maker_quote (562
## amended (9)): [param gives] the player's things' ids, [param give_prices]
## what he pays for each; [param takes] uids off his shelf, [param
## take_prices] each. The takes are sold as ever (Economy._sale: the
## materials and tax, his labour); the player pays or is paid only the
## difference; he pays for the gives from his purse, then his hut's gold.
## All or nothing: false, nothing moved, if either side can't pay. The
## things are the caller's to move.
func maker_swap(worker_id: String, player_id: String, gives: Array, give_prices: Array, takes: Array, take_prices: Array) -> bool:
	var town := str(production.worker(worker_id).get("town", ""))
	var paid := 0
	for each: Variant in give_prices:
		paid += int(each)
	var cost := 0
	for i in takes.size():
		if int(takes[i]) not in stockpile.shop(town):
			return false
		cost += int(take_prices[i])
	if gold(player_id) + paid < cost:
		return false
	var name := str(production.worker(worker_id).get("name", ""))
	for i in takes.size():
		var uid := int(takes[i])
		var id := stockpile.book.id_of(uid)
		var maker := stockpile.maker_of(town, uid)
		stockpile.take_from_shop(town, uid, "sold:%s" % player_id)
		_sale(town, maker, id, int(take_prices[i]), "sale:%s" % player_id, "sold %s" % id, -1, int(_landed.get(uid, -1)))
		_landed.erase(uid)
		stockpile.book.note(uid, "bought", "by %s at %s for %d gold" % [player_id, town, int(take_prices[i])])
		production.note_sale(town, id, 1)
	if paid > 0:
		_maker_pays(worker_id, paid, "bought %s from a player" % ", ".join(PackedStringArray(gives.map(func(id: Variant) -> String: return str(id)))))
	if paid != cost:
		add_gold(player_id, paid - cost, "a trade with %s" % name)
	return true


## Whether [param worker_id]'s town is a place of their own (a healer's
## hut, 641), not a town's store: its gold is their working purse.
func _own_place(worker_id: String) -> bool:
	var town := str(production.worker(worker_id).get("town", ""))
	var place := production.holdings.place(town) if production.holdings != null else {}
	return not place.is_empty() and str(place.get("kind", "")) != Stockpile.KIND


## What maker [param worker_id] can pay with (562 amended (9)): their purse,
## and their hut's gold; never a town's treasury.
func maker_purse(worker_id: String) -> int:
	var purse := int(production.worker(worker_id).get("purse", 0))
	if _own_place(worker_id):
		purse += stockpile.count(str(production.worker(worker_id).get("town", "")), "gold")
	return purse


## Pays [param amount] for maker [param worker_id]: their purse first, then
## their hut's gold (pay_for_player at the hut), the rest fronted by the
## trade (826: a player's sale is paid in full). A town's maker never pays
## from its treasury (562 amended (9)): his shortfall is his own trade debt
## ("worker:" + id), repaid from his purse.
func _maker_pays(worker_id: String, amount: int, why: String) -> bool:
	if amount <= 0:
		return true
	var place := str(production.worker(worker_id).get("town", ""))
	var from_purse := mini(amount, int(production.worker(worker_id).get("purse", 0)))
	if from_purse > 0:
		production.spend(worker_id, from_purse, why)
	if amount > from_purse:
		var label := "%s (%s)" % [why, production.worker(worker_id).get("name", "")]
		if _own_place(worker_id):
			# His hut's gold is his working purse (562 amended (9)): all of it, then the trade.
			var from_hut := mini(amount - from_purse, stockpile.count(place, "gold"))
			if from_hut > 0 and not stockpile.take(place, "gold", from_hut, label):
				from_hut = 0
			pay_for_player(place, amount - from_purse - from_hut, label, false)
		else:
			pay_for_player(place, amount - from_purse, label, false, WORKER_DEBT + worker_id)
	return true


## What selling [param uid] off [param worker_id]'s shelf for [param price]
## brings them to pay with: all of it at a hut of their own (the materials
## and tax go to its store, the labour to their purse); in a town, their
## labour only (Economy._sale's split), none for a gone maker's.
func _maker_income(worker_id: String, uid: int, price: int) -> int:
	if _own_place(worker_id):
		return price
	var town := str(production.worker(worker_id).get("town", ""))
	if stockpile.maker_of(town, uid) != worker_id:
		return 0
	return price - _to_town(stockpile.book.id_of(uid), price, -1, int(_landed.get(uid, -1)))


## A barter at [param town]'s shop priced (decision 560): [param gives]
## the player's things ([{id, fenced}]), [param takes] uids off its shelf.
## {ok, gives: [gold each], takes: [gold each], balance (what the player
## gets, less what they pay), why}. All or nothing: each give the town
## would buy, no more of an id than up_to, each take still for sale, the
## treasury able to pay the gives above gold_floor, and [param player_id]
## able to pay the takes with what the gives bring. Each priced as its
## hover showed it: no bundle price.
func barter_quote(town: String, player_id: String, gives: Array, takes: Array, fence := "") -> Dictionary:
	var cat: Dictionary = catalog.call()
	var out := {"ok": false, "gives": [], "takes": [], "balance": 0, "why": ""}
	var ids: Array = gives.map(func(give: Dictionary) -> String: return str(give["id"]))
	var offered := buys(town, ids, "" if marks_up(fence) else player_id)
	# Grave goods are fenced at half the plain price, never a trusted one (586 amended (1)).
	var plain := offered if marks_up(fence) or not gives.any(func(give: Dictionary) -> bool: return bool(give.get("fenced", false))) 			else buys(town, ids, "")
	var counts := {}
	var paid := 0
	for give: Dictionary in gives:
		var id := str(give["id"])
		if bool(give.get("fenced", false)) and not Economy.fence_refuses(fence).is_empty():
			out["why"] = Economy.fence_refuses(fence)  # Only the fence, by night (586).
			return out
		if not offered.has(id):
			out["why"] = refuses(town, id, cat)
			if str(out["why"]).is_empty():
				out["why"] = "the town won't buy that"
			return out
		counts[id] = int(counts.get(id, 0)) + 1
		if int(counts[id]) > int(offered[id]["up_to"]):
			out["why"] = ENOUGH
			return out
		var gold_each := int(offered[id]["gold"])
		if bool(give.get("fenced", false)):
			gold_each = fence_price(int(plain[id]["gold"]))
		out["gives"].append(gold_each)
		paid += gold_each
	var cost := 0
	var shelf := stockpile.shop(town)
	for uid: int in takes:
		if uid not in shelf or takes.count(uid) > 1:
			out["why"] = "that is no longer for sale"
			return out
		var each := shop_price(town, uid, fence, player_id, cat)
		out["takes"].append(each)
		cost += each
	if gold(player_id) + paid < cost:
		out["why"] = "not enough gold (%d)" % (cost - paid)
		return out
	out["balance"] = paid - cost
	out["ok"] = true
	return out


# --- Trade ---------------------------------------------------------------------------

## [param player_id] buys [param uid] from [param town]'s shop at its price
## (or [param at], a barter's quoted price, decision 560): {ok, price, why}. On ok the thing is out of the shop, held by nothing
## (the caller puts it somewhere), the gold paid out.
func buy(player_id: String, town: String, uid: int, at := -1, fence := "") -> Dictionary:
	if uid not in stockpile.shop(town):
		return {"ok": false, "why": "that is no longer for sale"}
	var id := stockpile.book.id_of(uid)
	var cost := shop_price(town, uid, fence, player_id) if at < 0 else at
	if gold(player_id) < cost:
		return {"ok": false, "price": cost, "why": "not enough gold (%d)" % cost}
	var maker := stockpile.maker_of(town, uid)
	if not stockpile.take_from_shop(town, uid, "sold:%s" % player_id):
		return {"ok": false, "why": "that is no longer for sale"}
	add_gold(player_id, -cost, "bought %s" % id)
	_sale(town, maker, id, cost, "sale:%s" % player_id, "sold %s" % id, -1, int(_landed.get(uid, -1)))
	_landed.erase(uid)
	stockpile.book.note(uid, "bought", "by %s at %s for %d gold" % [player_id, town, cost])
	production.note_sale(town, id, 1)
	return {"ok": true, "price": cost, "id": id}


## [param town] buys [param id] from [param player_id], if it would
## (refuses): {ok, paid, why}, the treasury paying, the buy tax kept in it;
## half that for grave goods ([param is_fenced], decision 560), or
## [param at] when given (a barter priced by barter_quote, its checks made).
## The thing itself is the caller's to bank (World._bank_thing, or the shop).
func sell(player_id: String, town: String, id: String, is_fenced := false, at := -1, fence := "") -> Dictionary:
	var cat: Dictionary = catalog.call()
	var why := Economy.fence_refuses(fence) if is_fenced and at < 0 else ""
	if why.is_empty():
		why = refuses(town, id, cat) if at < 0 else ""
	if not why.is_empty():
		return {"ok": false, "why": why}
	var pays: int = Economy.taxed(price(town, id, BUY, cat), "buy", rules)[1] if at < 0 else at
	if is_fenced and at < 0:
		pays = fence_price(pays)
	elif at < 0 and not marks_up(fence):
		pays = trusted_sell(town, player_id, id, pays, cat, (cat.get(id, {}).get("yield", {}) as Dictionary).is_empty())
	pay_for_player(town, pays, "bought:%s" % player_id)
	add_gold(player_id, pays, "sold %s" % id)
	return {"ok": true, "paid": pays, "id": id}


# --- Residents' trade (decision 353) -------------------------------------------------

## Each resident (a Production worker not away) meets their needs from
## their purse on the world tick, each need (rules' "folk" "needs") on its
## own clock: a meal (tags) is bought from the shop at its price (split as
## a player's buy: materials and tax to the treasury, the rest its
## maker's), only past keep_in_shop of them so players find one; else the
## store's food (its meat when it has none, decision 405) at its value x
## need, paid into the treasury. One short of
## gold borrows the rest from the town's bank (decision 354: _afford);
## only when the bank is empty, or they owe its cap, does the town feed
## them from the store (the dole), or they go hungry. A service is paid to
## a resident of its trade there (the trade tax to the treasury) or, for a
## building's (the inn's bed), to the treasury while it stands; one that
## can't be paid for or got waits till it is next due. Above rich_above
## gold, needs come due rich_every as often. Gold only moves: nothing here
## makes any. Each trade is a ledger line (Stockpile.note) and the
## worker's last_trade; Production.on_dole a signal.
func tick() -> void:
	_band_turn()
	_wanderer_turn()
	_upkeep_turn()
	_priest_turn()
	var folk: Dictionary = rules.get("folk", {})
	var needs: Dictionary = folk.get("needs", {})
	if needs.is_empty():
		return
	var cat: Dictionary = catalog.call()
	var at := now()
	_pay_head_first()
	var names: Array = needs.keys()
	names.sort()
	var skip: Dictionary = folk.get("skip", {})
	var towns := {}
	# At most folk.meets_per_tick workers have their due needs met in one tick;
	# the rest wait a tick (still due), so a world whose folk all came due
	# together spreads out on its own and the day's first tick no longer meets
	# every worker's meal, tools and mending at once (the day-turn cost).
	var most := int(folk.get("meets_per_tick", 0))
	var met := 0
	for id in production.worker_ids():
		var who := production.worker(id)
		if bool(who["away"]) or str(who["town"]).is_empty() or production.outside(id):
			continue
		towns[who["town"]] = true
		_bank_turn(id, str(who["town"]))
		_pay_owed(id, str(who["town"]))
		_apprentice_turn(id, str(who["town"]))
		var counted := false
		for need: String in names:
			var rule: Dictionary = needs[need]
			var every := int(rule.get("every", 0))
			if every <= 0 or who["trades"].any(func(trade: String) -> bool: return need in skip.get(trade, [])):
				continue
			var due := production.need_due(id, need)
			if due == 0:
				production.set_need_due(id, need, at + every)
				continue
			if at < due:
				continue
			if not counted:
				if most > 0 and met >= most:
					break
				counted = true
				met += 1
			_meet(id, need, rule, cat)
			var rich := folk.has("rich_above") and int(production.worker(id)["purse"]) > int(folk["rich_above"])
			production.set_need_due(id, need, at + maxi(int(every * (float(folk.get("rich_every", 1.0)) if rich else 1.0)), 1))
	_repay_trade()
	_drop_funds()
	_trade_turn(towns.keys())
	_floor_turn()
	for town: String in _dole:
		towns[town] = true
	var keys: Array = towns.keys()
	keys.sort()
	for town: String in keys:
		var count := production.on_dole(town)
		if count != int(_dole.get(town, 0)):
			_dole[town] = count
			dole_changed.emit(town, count)


## Herder [param herder_id] drives [param count] sheep into [param town]'s
## store (640, economy's side: Jeff's "herders exist as people"): the
## town buys as many as its treasury pays above gold_floor, at the store's
## buy price for sheep (raw_price x store.buy), never owing them (they are not
## the town's); with the gold they buy [param food] food from the store at
## raw_price for their own keep, eaten, so the gold comes back. The sheep
## bought.
func buy_drove(town: String, herder_id: String, count: int, food := 0) -> int:
	var who := production.worker(herder_id)
	if who.is_empty() or count < 1:
		return 0
	var unit := maxi(roundi(raw_price(town, "sheep") * float(rules.get("store", {}).get("buy", 1.0))), 1)
	var spare := stockpile.count(town, "gold") - int(rules.get("gold_floor", 0))
	var sold := mini(count, floori(float(spare) / unit))
	if sold < 1 or not stockpile.take(town, "gold", sold * unit, "a drove of %d sheep from %s" % [sold, who["name"]]):
		return 0
	stockpile.deposit(town, "sheep", sold, str(who["name"]), "a drove from the hills", herder_id)
	_pay(town, herder_id, sold * unit, "sale", "%d sheep sold to %s" % [sold, town])
	var eats := mini(food, stockpile.count(town, "food"))
	var each := raw_price(town, "food")
	eats = mini(eats, floori(float(production.worker(herder_id)["purse"]) / each))
	if eats > 0 and production.spend(herder_id, eats * each, "%d food for the hills" % eats):
		stockpile.take(town, "food", eats, "eaten by %s" % who["name"])
		stockpile.deposit(town, "gold", eats * each, str(who["name"]), "%d food sold to %s" % [eats, who["name"]])
	return sold


## What [param town]'s store asks a resident for one of resource
## [param what]: its value, scaled by how short of comfort the town is.
func raw_price(town: String, what: String) -> int:
	var value := float(rules.get("value", {}).get(what, 1))
	var short := _short(stockpile.count(town, what), production.comfort(town, what))
	return maxi(roundi(value * factor(short)), 1)


func _meet(id: String, need: String, rule: Dictionary, cat: Dictionary) -> void:
	if bool(rule.get("luxury", false)):
		_indulge(id, cat)
	elif rule.has("tags"):
		_eat(id, rule, cat)
	elif rule.has("building"):
		_stay(id, need, rule)
	elif rule.has("trade"):
		_hire(id, need, rule)


## The journal's line for one dole meal (613 amended (5), the coordinator's:
## the store's ledger alone held it, so the box's journal never showed a
## dole): [param town] and the food given ([param food]), never who ate it.
static func dole_line(town: String, food: String) -> String:
	return "[economy] %s: the town fed a resident with no gold (%s)" % [town, food]


func _eat(id: String, rule: Dictionary, cat: Dictionary) -> void:
	var who := production.worker(id)
	var town: String = who["town"]
	var stores: Array = rule["store"] if rule.get("store") is Array else [rule.get("store", "")]
	# Nobody borrows for the cook's meal while the store has food of its own
	# to sell them at cost (the balance run: the poor borrowed 4-5 gold a
	# meal and their loans only grew; decision 354 amended).
	var store_has := stores.any(func(each: Variant) -> bool: return not str(each).is_empty() and stockpile.has(town, str(each)))
	var tags: Array = rule["tags"]
	# Only the shop's food priced (perf's soak: goods() priced and sorted the
	# whole shop once a meal, residents x shop size, 15 ms of a 22 ms tick).
	var food: Array[Dictionary] = []
	for uid in stockpile.shop(town):
		var each_id := stockpile.book.id_of(uid)
		if cat.get(each_id, {}).get("tags", []).any(func(tag: Variant) -> bool: return tag in tags):
			food.append({"uid": uid, "id": each_id, "price": item_price(town, uid, cat)})
	if food.size() > int(rules.get("folk", {}).get("keep_in_shop", 0)):
		food.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["price"] < b["price"] or a["price"] == b["price"] and a["uid"] < b["uid"])
		var pick: Dictionary = food[0]
		var maker := stockpile.maker_of(town, pick["uid"])
		var base := int(pick["price"])
		var cost := _folk_price(base, id, maker)
		if _afford(id, town, cost, not store_has):
			var thing := Items.name_of(pick["id"])
			stockpile.take_from_shop(town, pick["uid"], "folk:%s" % id)
			stockpile.book.end(pick["uid"], "eaten", "by %s at %s" % [who["name"], town])
			production.spend(id, cost, "a %s" % thing)
			var seller := _sale(town, maker, pick["id"], cost, "folk:%s" % id, "sold a %s to %s" % [thing, who["name"]], base)
			production.note_meal(id, "bought")
			production.note_trade(id, "bought a %s" % thing, cost, seller)
			if seller != TREASURY:
				production.note_trade(maker, "sold a %s" % thing, cost, who["name"])
			stockpile.note(town, pick["id"], cost, "folk:%s" % id, "%s bought a %s from %s for %d gold" % [who["name"], thing, seller, cost])
			return
	# The store's food, or what stands in for it when there is none (the
	# hunt's meat, decision 405): the first of rule's "store" there is.
	var store := str(stores[0]) if not stores.is_empty() else ""
	for each: Variant in stores:
		if not str(each).is_empty() and stockpile.has(town, str(each)):
			store = str(each)
			break
	if not store.is_empty() and stockpile.has(town, store):
		var cost := _folk_price(raw_price(town, store), id, "")
		# One the town owes eats on that debt (353 amended (3); the coordinator: "the honest version of the
		# meal"), before borrowing from it: the store's food at its price, taken off what it owes them. No
		# gold moves; the debt is settled in food, not dropped, and the dole stays for one it owes nothing.
		var owed := int(production.worker(id).get("owed", 0))
		if cost > 0 and int(who["purse"]) < cost and owed >= cost:
			production.set_owed(id, owed - cost)
			if owed - cost <= 0:
				_owed_what.erase(id)
			stockpile.take(town, store, 1, "folk:%s" % id)
			stockpile.note(town, store, cost, "owed:%s" % id, "%s ate %s from the store against what the town owed them (%d gold, %d still owed)" % [who["name"], store, cost, owed - cost])
			production.note_meal(id, "store")
			production.note_trade(id, "ate %s from the store on what the town owed" % store, cost, TREASURY)
			return
		if _afford(id, town, cost):
			production.spend(id, cost, "%s from the store" % store)
			stockpile.take(town, store, 1, "folk:%s" % id)
			stockpile.deposit(town, "gold", cost, "folk:%s" % id, "%s bought %s from the store for %d gold" % [who["name"], store, cost])
			production.note_meal(id, "store")
			production.note_trade(id, "bought %s from the store" % store, cost, TREASURY)
			return
		stockpile.take(town, store, 1, "dole:%s" % id)
		stockpile.note(town, store, 0, "dole:%s" % id, "the town fed %s, who has no gold" % who["name"])
		print(dole_line(town, store))  # 613 amended (5): the journal's count of the dole, beside the day line's.
		production.note_meal(id, "dole")
		return
	if str(who["fed"]) != "hungry":
		stockpile.note(town, store, 0, "hungry:%s" % id, "%s went hungry: nothing to eat" % who["name"])
	production.note_meal(id, "hungry")


func _stay(id: String, need: String, rule: Dictionary) -> void:
	var who := production.worker(id)
	var town: String = who["town"]
	var fee := _folk_price(int(rule.get("fee", 0)), id, "")
	var what := str(rule.get("what", need))
	if fee <= 0 or not building_stands.is_valid() \
			or not building_stands.call(town, str(rule["building"])) or not _afford(id, town, fee, false):
		return
	production.spend(id, fee, what)
	var keeper := inn_takings(town, fee, "folk:%s" % id, "%s paid %d gold for %s" % [who["name"], fee, what]) 		if str(rule["building"]) == "inn" else ""
	if keeper.is_empty():
		stockpile.deposit(town, "gold", fee, "folk:%s" % id, "%s paid %d gold for %s" % [who["name"], fee, what])
	production.note_trade(id, what, fee, keeper if not keeper.is_empty() else TREASURY)


## The inn's takings, [param gold] paid at [param town]'s inn (a bed, a
## traveller's stay): with a taverner seated (buildings.inn.keeper), their
## "share" goes to the taverner's purse and the rest to the treasury; the
## taverner's worker id, or "" for none seated (the caller banks it all).
func inn_takings(town: String, gold: int, from: String, why: String) -> String:
	var rule: Dictionary = rules.get("buildings", {}).get("inn", {}).get("keeper", {})
	var trade := str(rule.get("trade", ""))
	if trade.is_empty() or gold <= 0:
		return ""
	for keeper in production.worker_ids(town):
		if trade in production.worker(keeper).get("trades", []):
			var theirs := int(floor(gold * float(rule.get("share", 0.5))))
			if gold - theirs > 0:
				stockpile.deposit(town, "gold", gold - theirs, from, "%s (the inn's share)" % why)
			if theirs > 0:
				production.pay(keeper, theirs, why)
			return keeper
	return ""


func _hire(id: String, need: String, rule: Dictionary) -> void:
	var who := production.worker(id)
	var town: String = who["town"]
	var fee := int(rule.get("fee", 0))
	var what := str(rule.get("what", need))
	var trade := str(rule["trade"])
	if fee <= 0:
		return
	# The one of that trade with the least gold, so it spreads.
	var best := ""
	var least := 0
	for other in production.worker_ids(town):
		var them := production.worker(other)
		if other == id or Production.off_work(them) or trade not in them["trades"]:
			continue
		if best.is_empty() or int(them["purse"]) < least:
			best = other
			least = int(them["purse"])
	var base := fee
	fee = _folk_price(base, id, best)
	# Never on a loan (353 amended (5); 353: "nothing goes into debt"): loans for
	# mending drained the treasury into the carpenter's purse (174 of 233 lent
	# in a 56-day soak). A service that can't be paid for waits; only meals borrow.
	if best.is_empty() or not _afford(id, town, fee, false):
		return
	production.spend(id, fee, what)
	var seller := _pay(town, best, fee, "trade", "%s for %s" % [what, who["name"]], base)
	production.note_trade(id, what, fee, seller)
	production.note_trade(best, "%s for %s" % [what, who["name"]], fee, who["name"])
	stockpile.note(town, need, fee, "folk:%s" % id, "%s paid %s %d gold for %s" % [who["name"], seller, fee, what])


## A made thing [param id] sold from [param town]'s shop for
## [param cost], made by worker [param maker] (decision 353 amended): what
## its materials are worth goes to the treasury (the town's food, ore and
## wood paid for), the sale tax on the rest too, and the maker the rest,
## their labour. All of it to the treasury for no such worker. Who was
## paid: the maker's name or TREASURY.
func _sale(town: String, maker: String, id: String, cost: int, by: String, why: String, base := -1, bought_for := -1) -> String:
	var worker := production.worker(maker) if not maker.is_empty() else {}
	if worker.is_empty():
		stockpile.deposit(town, "gold", cost, by, why)
		return TREASURY
	# An import the merchant paid [param bought_for] for (decision 514): the
	# tax on his margin only, the rest his.
	if bought_for >= 0:
		var cut := mini(Economy.taxed(maxi((base if base >= 0 else cost) - bought_for, 0), goods_class(id), rules)[0], cost)
		if cut > 0:
			stockpile.deposit(town, "gold", cut, "tax:sale", "%s: tax %d on the margin" % [why, cut])
		production.pay(maker, cost - cut, why)
		return str(worker["name"])
	# Materials and tax on the price before a merchant's factor (decision
	# 440, economy's side): the difference is the maker's alone.
	var listed := base if base >= 0 else cost
	# A maker who bought the materials (decision 498) keeps their share; the
	# town's meals were made on its account (store.town_account): its share.
	var bought: bool = production.buy_materials.is_valid() and not Items.def(id).get("tags", []).any(func(tag: Variant) -> bool:
		return str(tag) in rules.get("store", {}).get("town_account", []))
	var stuff := mini(materials(id), listed) if not bought else 0
	var split := Economy.taxed(listed - stuff, goods_class(id), rules)
	var to_town := mini(stuff + split[0], cost)
	if to_town > 0:
		stockpile.deposit(town, "gold", to_town, "tax:sale", "%s: materials %d, tax %d" % [why, stuff, split[0]])
	production.pay(maker, cost - to_town, why)
	return str(worker["name"])


## The town's share of a made thing [param id] sold for [param cost], as
## _sale splits it: an import's tax on the margin ([param bought_for] at or
## over 0), else its materials and the sale tax on the price before a
## merchant's factor ([param base]); never over the cost.
func _to_town(id: String, cost: int, base := -1, bought_for := -1) -> int:
	if bought_for >= 0:
		return mini(Economy.taxed(maxi((base if base >= 0 else cost) - bought_for, 0), goods_class(id), rules)[0], cost)
	var listed := base if base >= 0 else cost
	var bought: bool = production.buy_materials.is_valid() and not Items.def(id).get("tags", []).any(func(tag: Variant) -> bool:
		return str(tag) in rules.get("store", {}).get("town_account", []))
	var stuff := mini(materials(id), listed) if not bought else 0
	return mini(stuff + Economy.taxed(listed - stuff, goods_class(id), rules)[0], cost)


# --- The town's bank (decision 354) ------------------------------------------------

## Whether worker [param id] can pay [param cost] now: from their purse,
## or with rules' "bank", a loan from [param town]'s treasury (the town's
## bank) for the rest: interest added to what they owe (Production's
## "loan"), never past cap owed, never more than the bank holds, never to
## one working off a debt. False (nothing lent) if not: then the dole, or
## the need waits.
func _afford(id: String, town: String, cost: int, borrow := true) -> bool:
	var who := production.worker(id)
	var purse := int(who["purse"])
	if purse >= cost:
		return true
	var bank: Dictionary = rules.get("bank", {})
	if not borrow or bank.is_empty() or bool(who["working_off"]):
		return false
	var short := cost - purse
	var owed := float(who["loan"])
	var due := short * (1.0 + float(bank.get("interest", 0.0)))
	if owed + due > float(bank.get("cap", 0)) or not stockpile.take(town, "gold", short, "loan:%s" % id):
		return false
	production.pay(id, short, "a loan from the town")
	production.set_loan(id, owed + due)
	stockpile.note(town, "gold", short, "loan:%s" % id, "%s borrowed %d from the town (owes %d)" % [who["name"], short, ceili(owed + due)])
	return true


## A borrower's turn each tick: repay_share of their purse goes back to
## the bank; one who owes within a coin of the cap works it off as town
## labour, work_off a day (no gold moves: the bank is paid in work), till
## they owe work_off_until of the cap, said once in the ledger when it
## starts. A debt is never written off.
func _bank_turn(id: String, town: String) -> void:
	var bank: Dictionary = rules.get("bank", {})
	var who := production.worker(id)
	var owed := float(who["loan"])
	if bank.is_empty() or owed <= 0.0:
		return
	var share := float(bank.get("repay_share", 0.5))
	var by_type: Dictionary = rules.get(str(who.get("type", "")), {}) if str(who.get("type", "")) in TYPE_RULES else {}
	share = float(by_type.get("repay", share))  # A scoundrel's 0: he never pays back on his own.
	var back := mini(ceili(owed), ceili(int(who["purse"]) * share))
	if back > 0 and production.spend(id, back, "paying back the town"):
		owed = maxf(owed - back, 0.0)
		stockpile.deposit(town, "gold", back, "repay:%s" % id, "%s paid back %d to the town (owes %d)" % [who["name"], back, ceili(owed)])
	var cap := float(bank.get("cap", 0))
	var working := owed >= cap - 1.0 or bool(who["working_off"]) and owed > cap * float(bank.get("work_off_until", 0.5))
	if working:
		if not bool(who["working_off"]):
			stockpile.note(town, "labour", 0, "work_off:%s" % id, "%s works off the debt to the town hauling (owes %d)" % [who["name"], ceili(owed)])
		owed = maxf(owed - float(bank.get("work_off", 0)) * World.WORLD_TICK_STEPS / 54000.0, 0.0)
	production.set_loan(id, owed, working and owed > 0.0)


## [param amount] paid to worker [param payee] in [param town] for a
## [param kind] of transaction, the tax to the treasury (all of it, for no
## such worker): who was paid, their name or TREASURY.
func _pay(town: String, payee: String, amount: int, kind: String, why: String, base := -1) -> String:
	var worker := production.worker(payee) if not payee.is_empty() else {}
	if worker.is_empty():
		stockpile.deposit(town, "gold", amount, "folk", why)
		return TREASURY
	# The tax on the fee before a merchant's factor; the rest is the payee's.
	# A service earned while the payee's purse is above luxury.above pays
	# tax.trade_rich (decision 528, on Jeff's "taxes can be most higher on
	# luxury goods which the rich prefer then wages are paid by town").
	var tax_kind := kind
	if kind == "trade" and int(worker["purse"]) > int(rules.get("luxury", {}).get("above", 60)) and rules.get("tax", {}).has("trade_rich"):
		tax_kind = "trade_rich"
	var tax := mini(Economy.taxed(base if base >= 0 else amount, tax_kind, rules)[0], amount)
	if tax > 0:
		stockpile.deposit(town, "gold", tax, "tax:folk", why)
	production.pay(payee, amount - tax, why)
	return str(worker["name"])


# --- Merchants (decision 440, economy's side) --------------------------------------

## How worker [param worker_id]'s hidden type (npc's 393) bends their own
## trade on [param side] ("buy" or "sell"): the type's rules buy or sell for
## a type in TYPE_RULES (a merchant, a scoundrel: decision 492), 1
## for everyone else (and for no worker).
func folk_factor(worker_id: String, side: String) -> float:
	var type := str(production.worker(worker_id).get("type", "")) if not worker_id.is_empty() else ""
	if type not in TYPE_RULES:
		return 1.0
	return float(rules.get(type, {}).get(side, 1.0))


## [param base] as resident [param buyer] pays it to [param seller] (a
## worker, or "" for the town): each one's folk_factor, at least 1 gold
## for anything that cost some.
func _folk_price(base: int, buyer: String, seller: String) -> int:
	if base <= 0:
		return base
	return maxi(roundi(base * folk_factor(buyer, "buy") * folk_factor(seller, "sell")), 1)


# --- Gathered, hauled and paid for (decision 498) -----------------------------------

## Worker [param id]'s [param what] x [param count] delivered to
## [param town]'s store (Production.deliver: the hunter's meat, the
## farmer's harvest, the woodcutter's wood, a maker's raw), bought at
## raw_price x store.buy (the shop's own table) from the treasury above
## gold_floor. Carried by the town's next hauler, if one is in, for
## haul.fee a load of haul.load, out of the gatherer's price; what the
## treasury can't pay now is owed them (Production "owed", paid first as
## gold comes in). Never refused for a debt (918 amended (1), the
## coordinator's ruling, 11-15: a town that can't pay doesn't lose its wood
## for it): the debt stops at the worker's Production.owed_ceiling, the rest
## let go; the delivery is taken all the same.
func deliver(town: String, id: String, what: String, count: int, why: String) -> bool:
	var who := production.worker(id)
	var store: Dictionary = rules.get("store", {})
	var unit := maxf(raw_price(town, what) * float(store.get("buy", 1.0)), maker_floor(town, id, what))
	var price := roundi(unit * count)
	if not stockpile.deposit(town, what, count, str(who["name"]), why, id):
		return false
	if not _paid.has(town):
		_paid[town] = {}
	_paid[town][what] = unit
	var haul: Dictionary = rules.get("haul", {})
	var hauler := _hauler_for(town, id, str(haul.get("trade", "")))
	var fee := 0
	if not hauler.is_empty():
		fee = mini(ceili(float(count) / maxi(int(haul.get("load", 5)), 1)) * int(haul.get("fee", 1)), price)
		_hauled[hauler] = now()
		_owe_or_pay(town, hauler, fee, "hauling %d %s" % [count, what], what)
	_owe_or_pay(town, id, price - fee, "%d %s delivered" % [count, what], what)
	return true


## The least [param town]'s store pays worker [param id] for one of raw
## [param what] they made from raws (decision 528, on 498; Jeff: "makers
## have more expense"): what its inputs cost at the store (as
## buy_materials asks) and store.make_margin for the job, over the job's
## yield. 0 for one they didn't make (a gatherer's, a player's), so the
## want's discount (raw_price) works only above it.
func maker_floor(town: String, id: String, what: String) -> float:
	var trades: Array = production.worker(id).get("trades", [])
	var cat: Dictionary = catalog.call()
	var sell := float(rules.get("store", {}).get("sell", 1.1))
	for item: String in cat:
		var made: Variant = cat[item].get("made", {})
		var yields := Items.yield_of(item)
		if not made is Dictionary or not yields.has(what) or str(made.get("by", "")) not in trades:
			continue
		var cost := float(rules.get("store", {}).get("make_margin", 0))
		var from: Dictionary = made.get("from", {})
		for input: String in from:
			if input not in Stockpile.RESOURCES:
				return 0.0
			cost += maxf(float(raw_price(town, input)), float(_paid.get(town, {}).get(input, 0.0))) * sell * int(from[input])
		return cost / maxi(int(yields[what]), 1)
	return 0.0


## [param amount] paid to worker [param id] from [param town]'s treasury
## above gold_floor, the rest owed them.
func _owe_or_pay(town: String, id: String, amount: int, why: String, what := "") -> void:
	if amount <= 0:
		return
	# A delivery the next build lacks: what players gave toward it pays first (499).
	var given := 0
	if not what.is_empty() and shortfall.is_valid():
		var short: Dictionary = shortfall.call(town)
		if short.get("needs", {}).has(what):
			given = _from_fund(town, str(short["kind"]), amount)
			if given > 0:
				_fund_used(town, "build", given)
				production.pay(id, given, "%s (given toward the %s)" % [why, short["kind"]])
	var paid := mini(amount - given, maxi(stockpile.count(town, "gold") - int(rules.get("gold_floor", 0)), 0))
	if paid > 0 and stockpile.take(town, "gold", paid, "paid:%s" % id):
		production.pay(id, paid, why)
	else:
		paid = 0
	paid += given
	if paid < amount:
		# Never past his ceiling (918 amended (1), the coordinator): past it he works for his keep, the rest let go.
		var had := int(production.worker(id).get("owed", 0))
		production.set_owed(id, mini(had + amount - paid, maxi(production.owed_ceiling(id), had)))
		if not why.begins_with("the town's wage floor"):
			production.note_earned(id, amount - paid)
		if not what.is_empty():
			var owed_for: Array = _owed_what.get_or_add(id, [])
			if what not in owed_for:
				owed_for.append(what)


## What the town owes worker [param id], paid as its treasury has gold
## above gold_floor, before anything else of theirs. Never from what players
## gave toward a build (918 amended (2): the town window's card says "toward
## the building", so a gift stays the building's; owed clears only from the
## treasury, under the ceiling).
func _pay_owed(id: String, town: String) -> void:
	var owed := int(production.worker(id).get("owed", 0))
	if owed <= 0:
		return
	var paid := mini(owed, maxi(stockpile.count(town, "gold") - int(rules.get("gold_floor", 0)), 0))
	if paid > 0 and stockpile.take(town, "gold", paid, "owed:%s" % id):
		production.pay(id, paid, "what the town owed")
		production.set_owed(id, owed - paid)
		owed -= paid
		if owed <= 0:
			_owed_what.erase(id)


## The town pays worker [param id] [param amount] for [param why] from its
## treasury above its floor, the rest owed them (Production's work on the
## town's account, 522 amended (2)); [param what] the resource it was for.
func owe_or_pay(town: String, id: String, amount: int, why: String, what := "") -> void:
	_owe_or_pay(town, id, amount, why, what)


## Once a day (decision 528; Jeff: "someone paid to do it", "wages are
## paid by town"): each resident of a trade in wage_floor.trades whose work
## earned them less than wage_floor.gold a day since the last turn is paid
## the rest by the town, from its treasury above its floor or owed them
## (as the head build's supplier first when their good is what it lacks:
## the trade's good in wage_floor.trades).
func _floor_turn() -> void:
	var rule: Dictionary = rules.get("wage_floor", {})
	var day := now() / maxi(DayNight.day_steps, 1)
	if rule.is_empty() or day == _floor_day:
		return
	var days := day - _floor_day if _floor_day >= 0 else 0
	_floor_day = day
	_acolyte_turn(days)
	var trades: Dictionary = rule.get("trades", {})
	for id in production.worker_ids():
		var who := production.worker(id)
		var earned := production.take_earned(id)
		var trade := ""
		for each: String in who["trades"]:
			if trades.has(each):
				trade = each
		# One away (gone with a player, a runner's errand) does no town work:
		# the town owes them no floor for those days.
		if days <= 0 or trade.is_empty() or str(who["town"]).is_empty() or bool(who.get("away", false)):
			continue
		var short := int(rule.get("gold", 0)) * days - earned
		if short <= 0:
			continue
		var town := str(who["town"])
		var owed := int(who.get("owed", 0))
		_owe_or_pay(town, id, short, "the town's wage floor", str(trades[trade]))
		var now_owed := int(production.worker(id).get("owed", 0)) - owed
		print(World.masked("[economy] %s the %s earned %d: the wage floor's %d more, %d paid and %d owed, step %d" % [who["name"], trade, earned, short,
			short - now_owed, now_owed, now()]))


# --- The temple's offering and the gold below (decision 546) -------------------------

## Player [param player_id] makes the offering for being brought back at
## [param town]'s temple (Jeff's crypt.md: "a gold offering, until
## blessed"): return.offering, or what they hold if less (they are brought
## back anyway), into the town's alms; nothing when [param waived] (the
## fallen carries return.waived_by, the draugr's mark). A companion's is
## her player's to pay. Spending, the only way a player loses gold. The
## gold paid.
func temple_offering(town: String, player_id: String, waived: bool, for_name := "") -> int:
	if waived or town.is_empty() or player_id.is_empty():
		return 0
	var paid := mini(int(rules.get("return", {}).get("offering", 0)), gold(player_id))
	if paid <= 0:
		return 0
	add_gold(player_id, -paid, "an offering at the temple%s" % (" for " + for_name if not for_name.is_empty() else ""))
	_alms[town] = int(_alms.get(town, 0)) + paid
	stockpile.note(town, "gold", paid, "alms:%s" % player_id, "alms at the temple, %d" % paid)
	return paid


## All the gold [param town] holds (770 amended (2)): its treasury and
## its residents' purses.
func town_gold(town: String) -> int:
	var gold := stockpile.count(town, "gold")
	for id in production.worker_ids(town):
		gold += int(production.worker(id).get("purse", 0))
	return gold


# --- Visitors (decision 711) -----------------------------------------------------------

## The market's trader at [param town] (770; a visitor [param entry] of a
## kind with "market"): gold from the outside world's markets, never minted
## in town. Buys the store's raws over comfort that the market wants (most
## wanted first, never a build's held materials, never maker_only) up to
## "load", at market_price as it falls with what the market has had; then
## shelf goods standing at their shelf cap (not a fence's, not a luxury),
## "goods" at most, at item_price, the maker paid as for any sale; none of
## it once the town's gold (its treasury and its residents' purses,
## town_gold) reaches "town_gold_most" (770 amended (2)). Then sells up to "sells" of
## what the store is short of among the market's sells, at market_price x
## trade.caravan.sell, while the treasury keeps its gold_floor. Words for
## the log; the console line carries the place ids and counts only.
func _trader(town: String, entry: Dictionary, rule: Dictionary) -> String:
	var market := str(rule["market"])
	var trade: Dictionary = rules.get("trade", {})
	var wants: Dictionary = trade.get("markets", {}).get(market, {}).get("wants", {})
	# The cap reads the whole town (770 amended (2)): the treasury passes what
	# it is paid on to its people, so a cap on it alone never bound (56 days:
	# the town's gold 154 to 449, in purses). Outside gold is what he pays.
	var most := int(rule.get("town_gold_most", 300))
	var had := town_gold(town)
	var cat: Dictionary = catalog.call()
	var held := {}
	var build: Dictionary = shortfall.call(town) if shortfall.is_valid() else {}
	if not build.is_empty():
		held = production.job(int(build.get("job", 0))).get("cost", {}).duplicate()
	var kinds: Array = wants.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return float(wants[a]) > float(wants[b]) or wants[a] == wants[b] and a < b)
	var bought := {}
	var paid := 0
	var room := int(rule.get("load", 20))
	for what: String in kinds:
		if room <= 0 or had + paid >= most:
			break
		# Never what the town eats (770 amended, the 56-day soak: a harvest's
		# surplus sold on went short the next, thin year, 204 meals hungry
		# against 22 with no trader), nor what only its makers use.
		if rules.get("maker_only", {}).has(what) or what in rule.get("never_buys", []):
			continue
		var spare := mini(stockpile.count(town, what) - production.comfort(town, what) - int(held.get(what, 0)), room)
		if spare <= 0:
			continue
		var gold := 0
		var count := 0
		for i in spare:
			var each := roundi(market_price(market, what, 0.0, i))
			if each < 1:
				break  # The market has its fill: nothing goes for nothing.
			if had + paid + gold + each > most:
				break
			gold += each
			count += 1
		if count <= 0 or not stockpile.take(town, what, count, "trader:%s" % entry.get("id", "")):
			continue
		stockpile.deposit(town, "gold", gold, "trader:%s" % entry.get("id", ""), "%d %s sold to the trader from %s, %d" % [count, what, market, gold])
		var kept := mini(gold, trade_debt(town))  # 826: he keeps it toward what the trade fronted.
		if kept > 0 and stockpile.take(town, "gold", kept, "credit:caravan"):
			_trade_debt[town] = trade_debt(town) - kept
			if trade_debt(town) <= 0:
				_trade_debt.erase(town)
		if not _bought.has(market):
			_bought[market] = {}
		_bought[market][what] = float(_bought[market].get(what, 0.0)) + count
		bought[what] = count
		paid += gold
		room -= count
	var goods := 0
	var shelf := stockpile.shop(town)
	shelf.sort()
	var on_shelf := {}
	for uid in shelf:
		var id := stockpile.book.id_of(uid)
		on_shelf[id] = int(on_shelf.get(id, 0)) + 1
	for uid in shelf:
		if goods >= int(rule.get("goods", 4)) or had + paid >= most:
			break
		var id := stockpile.book.id_of(uid)
		var made: Variant = cat.get(id, {}).get("made", {})
		if not made is Dictionary or made.is_empty() or is_luxury(id, cat):
			continue
		if int(on_shelf.get(id, 0)) < int(made.get("stock", rules.get("shop_cap", 6))):
			continue
		var cost := item_price(town, uid, cat)
		var maker := stockpile.maker_of(town, uid)
		if not stockpile.take_from_shop(town, uid, "trader:%s" % entry.get("id", "")):
			continue
		_sale(town, maker, id, cost, "sale:trader", "sold %s to the trader" % id, -1, int(_landed.get(uid, -1)))
		_landed.erase(uid)
		stockpile.book.note(uid, "bought", "by the trader from %s at %s for %d gold" % [market, town, cost])
		stockpile.book.place(uid, "")
		production.note_sale(town, id, 1)
		on_shelf[id] = int(on_shelf[id]) - 1
		bought[id] = int(bought.get(id, 0)) + 1
		paid += cost
		goods += 1
	var sold := {}
	var took := 0
	var left := int(rule.get("sells", 5))
	for what: Variant in trade.get("markets", {}).get(market, {}).get("sells", []):
		if left <= 0:
			break
		var key := str(what)
		if is_luxury(key, cat) or not key in Stockpile.RESOURCES:
			continue
		var short := production.comfort(town, key) - stockpile.count(town, key)
		var count := 0
		var cost := 0
		for i in mini(short, left):
			var each := maxi(roundi(market_price(market, key, 0.0) * float(trade.get("caravan", {}).get("sell", 1.2))), 1)
			if stockpile.count(town, "gold") - cost - each < int(rules.get("gold_floor", 0)):
				break
			cost += each
			count += 1
		if count <= 0 or not stockpile.take(town, "gold", cost, "trader:%s" % entry.get("id", "")):
			continue
		stockpile.deposit(town, key, count, "trader:%s" % entry.get("id", ""), "%d %s bought from the trader from %s, %d" % [count, key, market, cost])
		sold[key] = count
		took += cost
		left -= count
	if bought.is_empty() and sold.is_empty():
		return ""
	var n_bought := 0
	for what: String in bought:
		n_bought += int(bought[what])
	var n_sold := 0
	for what: String in sold:
		n_sold += int(sold[what])
	print("[economy] %s trader from %s: bought %d for %d, sold %d for %d, step %d" % [town, market, n_bought, paid, n_sold, took, now()])
	# Voice's words, the town's side: "the town sells 20 food and 4 hides for
	# 28 gold and buys 5 ore for 5 gold"; one side alone when only one.
	var words: Array[String] = []
	for what: String in bought:
		words.append(_dealt_words(what, int(bought[what])))
	var into: Array[String] = []
	for what: String in sold:
		into.append(_dealt_words(what, int(sold[what])))
	var said: Array[String] = []
	if not words.is_empty():
		said.append("sells %s for %d gold" % [_and_list(words), paid])
	if not into.is_empty():
		said.append("buys %s for %d gold" % [_and_list(into), took])
	return "the town " + " and ".join(said)


## [param count] of [param what] in the trader's line (770): a raw as a mass
## ("20 food"), a hide or a made thing counted ("4 hides", "1 sword").
static func _dealt_words(what: String, count: int) -> String:
	var words := what.replace("_", " ")
	if what in Stockpile.RESOURCES and what != "hide" or count == 1:
		return "%d %s" % [count, words]
	return "%d %ss" % [count, words]


## "a", "a and b", "a, b and c".
static func _and_list(parts: Array[String]) -> String:
	if parts.size() <= 1:
		return "".join(parts)
	return "%s and %s" % [", ".join(parts.slice(0, -1)), parts[-1]]


## What visitor [param entry] does as they come to [param town] (711; Towns'
## visitor_arrives): by their kind's rules (visitors.kinds), a stay at the
## inn ("inn": a gold range, where an inn stands), the store's spare raws
## bought ("raws": what it holds over comfort, "buys" at most, at
## raw_price) or an offering at the temple ("offering": a gold range, to
## its alms). Their gold comes with them from outside the world and what
## they buy leaves with them. Words for the log, "" for nothing.
func visitor_arrives(town: String, entry: Dictionary) -> String:
	var rule: Dictionary = rules.get("visitors", {}).get("kinds", {}).get(str(entry.get("kind", "")), {})
	var draw := RandomNumberGenerator.new()
	draw.seed = hash(str(entry.get("id", "")))
	var did: Array[String] = []
	var id := str(entry.get("id", ""))
	if rule.get("inn") is Array and building_stands.is_valid() and bool(building_stands.call(town, "inn")):
		var spent := draw.randi_range(int(rule["inn"][0]), int(rule["inn"][-1]))
		if spent > 0:
			var stay := "%s's stay at the inn, %d" % [entry.get("name", ""), spent]
			if inn_takings(town, spent, "visitor:%s" % id, stay).is_empty():
				stockpile.deposit(town, "gold", spent, "visitor:%s" % id, stay)
			did.append("a stay at the inn, %d gold" % spent)
	if rule.has("market"):
		var traded := _trader(town, entry, rule)
		if not traded.is_empty():
			did.append(traded)
	var left := int(rule.get("buys", 0))
	for what: Variant in rule.get("raws", []):
		var spare := mini(stockpile.count(town, str(what)) - production.comfort(town, str(what)), left)
		if spare <= 0:
			continue
		var paid := raw_price(town, str(what)) * spare
		stockpile.take(town, str(what), spare, "bought by %s the pedlar" % entry.get("name", ""))
		stockpile.deposit(town, "gold", paid, "visitor:%s" % id, "%d %s sold to %s, %d" % [spare, what, entry.get("name", ""), paid])
		did.append("%d %s bought for %d" % [spare, what, paid])
		left -= spare
	if rule.get("offering") is Array:
		var given := draw.randi_range(int(rule["offering"][0]), int(rule["offering"][-1]))
		if given > 0:
			_alms[town] = int(_alms.get(town, 0)) + given
			stockpile.note(town, "gold", given, "alms:%s" % id, "alms at the temple, %d" % given)
			did.append("an offering at the temple, %d gold" % given)
	return ", ".join(did)


## The starter vendor's sale (736; Jeff: "a vendor with the base weapons
## for 1g each"): [param item] one of rules' vendor.wares, at its own
## "price" if it has one (805: the fishing rod, 3), else vendor.price,
## from [param player_id]'s purse. Outside every town: no stock, no
## treasury, no tax; the gold leaves the world. The caller mints the wares
## and marks them starter (World.mark_starter), which no buyer takes back.
## {ok, say, gold (paid), count (how many one purchase gives)}.
func vendor_sale(player_id: String, item: String) -> Dictionary:
	var rule: Dictionary = rules.get("vendor", {})
	var line := _vendor_line(item)
	if line.is_empty():
		return {"ok": false, "say": "I've none of that.", "gold": 0, "count": 0}
	var cost := vendor_cost(player_id, item)
	if gold(player_id) < cost:
		return {"ok": false, "say": "That's %d gold, friend." % cost, "gold": 0, "count": 0}
	var say := "Yours. Look after it."  # What he takes back is the Donate tab's to say (852 amended (3)).
	if cost > 0:
		add_gold(player_id, -cost, "a starter %s" % item)
	elif first_free_for(player_id, item):
		_first_free[player_id] = true  # 856: once per player.
		say = str(rule.get("free_say", say))
	return {"ok": true, "say": say, "gold": cost, "count": maxi(int(line.get("count", 1)), 1)}


## The stall's wares line for [param item] (vendor.wares), {} for none.
func _vendor_line(item: String) -> Dictionary:
	for each: Variant in rules.get("vendor", {}).get("wares", []):
		if each is Dictionary and str(each.get("item", "")) == item:
			return each
	return {}


## What the stall asks [param player_id] for one [param item] (736; 856):
## the ware's own price, else vendor.price; 0 for vendor.first_free to a
## player who has never had it from him (first_free_for).
func vendor_cost(player_id: String, item: String) -> int:
	if first_free_for(player_id, item):
		return 0
	var rule: Dictionary = rules.get("vendor", {})
	return maxi(int(_vendor_line(item).get("price", rule.get("price", 1))), 0)


## Whether [param item] is the stall's first free ware (856, the
## coordinator's: a new player's first rod) and [param player_id] has not
## had it yet.
func first_free_for(player_id: String, item: String) -> bool:
	return not player_id.is_empty() and item == str(rules.get("vendor", {}).get("first_free", "")) and not _first_free.has(player_id) \
		and not _vendor_line(item).is_empty()


## What a pedlar asks for one [param item] (711): its value x merchant.sell,
## 1 at least; the price visitor_sale takes and the wares panel shows.
func visitor_price(item: String) -> int:
	return maxi(roundi(value_of(item) * float(rules.get("merchant", {}).get("sell", 1.15))), 1)


## Player [param player_id] buys one [param item] from pedlar [param entry]
## in [param town] (711; Towns.visitor_sell): its value x merchant.sell, the
## town's sale tax on it to the treasury, the rest away with the pedlar.
## {ok, say, gold (paid)}.
func visitor_sale(town: String, entry: Dictionary, player_id: String, item: String) -> Dictionary:
	var cost := visitor_price(item)
	if gold(player_id) < cost:
		return {"ok": false, "say": "That's %d gold, friend." % cost, "gold": 0}
	add_gold(player_id, -cost, "%s from %s the pedlar" % [item, entry.get("name", "")])
	var cut := mini(Economy.taxed(cost, goods_class(item), rules)[0], cost)
	if cut > 0:
		stockpile.deposit(town, "gold", cut, "tax:sale", "%s from a pedlar: tax %d" % [item, cut])
	return {"ok": true, "say": "Yours, for %d." % cost, "gold": cost}


## The acolyte lives on the alms (546 amended; the coordinator's ruling
## for Pip, Aldous's acolyte): each resident of return.acolyte.trade is
## paid return.acolyte.keep a day for [param days] days from their town's
## alms after the priest's share (altar_gold); what the alms can't keep,
## the treasury pays as it does the priest's wage, or owes it (never past
## store.owed_cap), after the officials (the temple's second man, the
## coordinator's ruling). Their loan stands as any resident's.
func _acolyte_turn(days: int) -> void:
	var rule: Dictionary = rules.get("return", {}).get("acolyte", {})
	if rule.is_empty() or days <= 0:
		return
	var trade := str(rule.get("trade", "acolyte"))
	for id in production.worker_ids():
		var who := production.worker(id)
		var town := str(who["town"])
		if trade not in who["trades"] or town.is_empty():
			continue
		var due := int(rule.get("keep", 1)) * days
		var keep := mini(due, altar_gold(town))
		if keep > 0:
			_alms[town] = alms(town) - keep
			production.pay(id, keep, "an acolyte's keep from the alms")
			print(World.masked("[economy] %s the %s is kept %d gold from %s's alms, %d left, step %d" % [who["name"], trade, keep, town, alms(town), now()]))
		var rest := mini(due - keep, maxi(int(rules.get("store", {}).get("owed_cap", 30)) - int(who.get("owed", 0)), 0))
		if rest > 0:
			_owe_or_pay(town, id, rest, "an acolyte's keep from the treasury")


## [param town]'s alms held at the temple.
func alms(town: String) -> int:
	return int(_alms.get(town, 0))


## Production.wage_from: the priest's wage paid from [param town]'s alms
## first (decision 546), as far as they go; other officials' never. The
## part paid.
func wage_from_alms(town: String, _id: String, trade: String, wage: int) -> int:
	if trade != str(rules.get("return", {}).get("places", {}).get("temple", {}).get("trade", "priest")):
		return 0
	var paid := mini(wage, alms(town))
	_alms[town] = alms(town) - paid
	return paid


## The priest's wage for a day, kept back in the alms for him.
func _priest_day(town: String) -> int:
	var trade := str(rules.get("return", {}).get("places", {}).get("temple", {}).get("trade", "priest"))
	var rule: Dictionary = rules.get("official", {}).get(trade, {})
	if rule.is_empty() or not production.worker_ids(town).any(func(id: String) -> bool: return trade in production.worker(id)["trades"]):
		return 0
	return ceili(float(rule.get("wage", 0)) * DayNight.day_steps / maxf(float(rule.get("every", 54000)), 1.0))


## The altar's gold of [param town]: its alms above a day of the priest's
## wage, waiting to go down (npc's runner, 546).
func altar_gold(town: String) -> int:
	return maxi(alms(town) - _priest_day(town), 0)


## Takes the altar's gold of [param town] for a run down: the gold taken.
func take_altar(town: String) -> int:
	var taken := altar_gold(town)
	_alms[town] = alms(town) - taken
	return taken


## [param amount] laid at [param town]'s barrow altar (a run, or a player
## keeping Aldous's promise): the gold below, the day it went down.
func altar_down(town: String, amount: int) -> void:
	if amount <= 0:
		return
	_below[town] = below_gold(town) + amount
	_down_day[town] = now() / maxi(DayNight.day_steps, 1)
	print("[economy] %d gold laid at %s's altar below, %d there now, step %d" % [amount, town, below_gold(town), now()])


## The gold at [param town]'s barrow altar.
func below_gold(town: String) -> int:
	return int(_below.get(town, 0))


## The day gold last went down to [param town]'s altar, -1 for never
## (the creep reads it: enemy-ai's).
func last_down_day(town: String) -> int:
	return int(_down_day.get(town, -1))


## Whether [param town]'s alms have fallen short (546 amended (2); npc's 771
## amended (5), lore's crypt.dead_rise: the dead come up when the alms fall
## short): no gold gone down to its barrow altar for return.alms_short_days
## game days, counted from the day it first had a priest; a run, or a player
## keeping Aldous's promise, clears it. False for a town that never had one.
func alms_short(town: String) -> bool:
	_priest_turn()
	var since := last_down_day(town)
	if since < 0:
		since = int(_priest_since.get(town, -1))
	if since < 0:
		return false
	return now() / maxi(DayNight.day_steps, 1) - since > int(rules.get("return", {}).get("alms_short_days", 3))


## Notes the day each town first has a priest (alms_short counts from it).
func _priest_turn() -> void:
	var trade := str(rules.get("return", {}).get("places", {}).get("temple", {}).get("trade", "priest"))
	for id in production.worker_ids():
		var who := production.worker(id)
		var town := str(who.get("town", ""))
		if not town.is_empty() and trade in who.get("trades", []) and not _priest_since.has(town):
			_priest_since[town] = now() / maxi(DayNight.day_steps, 1)


## The draugr's deals (decision 573, economy's side): rules' return.field
## "deals", [{name, gold, charges}] from the least to the most, the gold a
## player gives him buying the highest step it reaches. [param field] is
## return.field.
static func deals(field: Dictionary) -> Array:
	var out: Array = []
	for each: Variant in field.get("deals", []):
		if each is Dictionary:
			out.append(each)
	return out


## The deal [param gold] buys: the highest step it reaches; {} under the least.
static func deal_for(gold: int, field: Dictionary) -> Dictionary:
	var best := {}
	for each: Dictionary in deals(field):
		if gold >= int(each.get("gold", 0)):
			best = each
	return best


## The charges deal [param deal] (a name: easy, normal, hard) gives; before
## 573 the rules' "uses" by difficulty, read one cut more.
static func field_tokens(deal: String, field: Dictionary) -> int:
	for each: Dictionary in deals(field):
		if str(each.get("name", "")) == deal:
			return int(each.get("charges", 0))
	return int(field.get("uses", {}).get(deal, 0))


## How hard deal [param deal] is: its place among the deals (0 the least);
## -1 for none.
static func _deal_rank(deal: String, field: Dictionary) -> int:
	var names: Array = deals(field).map(func(each: Dictionary) -> String: return str(each.get("name", "")))
	if names.is_empty():
		names = ["easy", "normal", "hard"]
	return names.find(deal)


## The most charges [param barrow] may hold: capacity_step for each step of
## the hardest deal beaten (25, 50, 75), and one more for each container
## (a named source, each once); 0 unblessed. Derived, never stored, so it
## follows the rules.
static func barrow_capacity(barrow: Dictionary, field: Dictionary) -> int:
	var rank := _deal_rank(str(barrow.get("best", "")), field)
	if rank < 0:
		return 0
	var containers: Variant = barrow.get("containers", [])
	return int(field.get("capacity_step", 25)) * (1 + rank + (containers.size() if containers is Array else 0))


## The draugr beaten at [param deal]: [param barrow] with best raised if
## the deal is harder (never lowered); the charges themselves go on the
## Draugr's Totem (573 amended: Main adds field_tokens(deal) with
## World.totem_add up to barrow_capacity). {barrow: the new record}.
static func barrow_won(barrow: Dictionary, deal: String, field: Dictionary) -> Dictionary:
	var out: Dictionary = {"best": str(barrow.get("best", "")),
		"containers": (barrow.get("containers", []) as Array).duplicate() if barrow.get("containers", []) is Array else []}
	if _deal_rank(deal, field) > _deal_rank(out["best"], field):
		out["best"] = deal
	return {"barrow": out}


## A saved barrow record as 573 keeps it: one from before ({uses, of,
## difficulty, day}) becomes {tokens: uses, best: difficulty, containers}
## ("easy" for a blessed one with uses and no difficulty).
static func barrow_migrated(saved: Dictionary) -> Dictionary:
	if saved.has("tokens") or saved.has("best") or saved.has("containers"):
		# 573's shape, with or without a count: since 573 amended the Draugr's
		# Totem holds the charges and the record keeps best and containers; a
		# "tokens" count still saved is kept for Main.migrate_totem on the join.
		var containers: Variant = saved.get("containers", [])
		var out := {"best": str(saved.get("best", "")),
			"containers": (containers as Array).map(func(each: Variant) -> String: return str(each)) if containers is Array else []}
		if saved.has("tokens"):
			out["tokens"] = maxi(int(saved["tokens"]), 0)
		return out
	var uses := maxi(int(saved.get("uses", 0)), 0)
	var best := str(saved.get("difficulty", ""))
	if best.is_empty() and (uses > 0 or saved.has("of")):
		best = "easy"
	return {"tokens": uses, "best": best, "containers": []}


## The robbers' rules (economy.json "robbers", 580 economy's side).
func _robbers() -> Dictionary:
	var rule: Variant = rules.get("robbers", {})
	return rule if rule is Dictionary else {}


## The gold the grave robbers of [param barrow] (a level) hold among them.
func band_gold(barrow: String) -> int:
	return int(_bands.get(barrow, 0))


## [param gold] into [param barrow]'s robbers' purse, from [param why].
func band_add(barrow: String, gold: int, why: String) -> void:
	if gold <= 0 or barrow.is_empty():
		return
	_bands[barrow] = band_gold(barrow) + gold
	print("[economy] the robbers of %s take %d gold (%s): %d now, step %d" % [barrow, gold, why, band_gold(barrow), now()])


## Once a game day the robbers lift robbers.altar_share of the gold below
## at every town's altar (the plunder: what angers the old gods in lore,
## the pilferers), into their purse.
func _band_turn() -> void:
	var rule := _robbers()
	var barrow := str(rule.get("barrow", ""))
	var day := now() / maxi(DayNight.day_steps, 1)
	if barrow.is_empty() or day == _band_day:
		return
	_band_day = day
	var towns: Array = _below.keys()
	towns.sort()
	for town: String in towns:
		band_add(barrow, lift_below(town, floori(below_gold(town) * float(rule.get("altar_share", 0.0)))), "%s's altar" % town)


## The thief's cut to the robbers (robbers.thief_cut of what he lifted):
## what [param thief] of [param production] pays from his purse to move it.
func thief_cut(production: Production, thief: String, lifted: int) -> int:
	var rule := _robbers()
	var cut := floori(lifted * float(rule.get("thief_cut", 0.0)))
	if cut <= 0 or not production.spend(thief, cut, "the robbers' cut"):
		return 0
	band_add(str(rule.get("barrow", "")), cut, "%s's cut" % production.worker(thief).get("name", thief))
	return cut


## A robber of [param barrow] fallen with [param standing] of the band up
## (him among them): his share of the purse, taken out of it, in whole
## gold (601 amended: a count on the ground, no longer whole purses) and at
## most robbers.most. 0 if empty.
func band_share(barrow: String, standing: int) -> int:
	var rule := _robbers()
	var share := mini(band_gold(barrow) / maxi(standing, 1), int(rule.get("most", 40)))
	if share <= 0:
		return 0
	_bands[barrow] = band_gold(barrow) - share
	print("[economy] a robber of %s falls with %d gold, %d left them, step %d" % [barrow, share, band_gold(barrow), now()])
	return share


## Robbers or a player lift [param amount] from [param town]'s altar: what
## was there to take.
func lift_below(town: String, amount: int) -> int:
	var taken := clampi(amount, 0, below_gold(town))
	_below[town] = below_gold(town) - taken
	if taken > 0:
		print("[economy] %d gold lifted from %s's altar below, %d left, step %d" % [taken, town, below_gold(town), now()])
	return taken


## Whether worker [param id] holds an official job the town pays
## (economy.json "official": the guard, the priest, the lawspeaker).
func is_official(id: String) -> bool:
	var official: Dictionary = rules.get("official", {})
	return production.worker(id).get("trades", []).any(func(trade: String) -> bool: return official.has(trade))


## Before anyone else, the treasury pays those it owes for what each
## town's next build lacks (522 amended, the coordinator: the tanner while
## the inn waits on leather), so the build isn't held up by a debt the
## town pays to others first. The rest are paid as before, in turn.
func _pay_head_first() -> void:
	# The town's officials before anyone (528 amended: "the town pays
	# official jobs"): what it owes them, from its treasury above its floor.
	for id in production.worker_ids():
		if is_official(id) and int(production.worker(id).get("owed", 0)) > 0:
			_pay_owed(id, str(production.worker(id)["town"]))
	if not shortfall.is_valid():
		return
	var ids: Array = _owed_what.keys()
	ids.sort()
	var lacking := {}
	for id: String in ids:
		var who := production.worker(id)
		if who.is_empty() or int(who.get("owed", 0)) <= 0:
			_owed_what.erase(id)
			continue
		var town := str(who["town"])
		if not lacking.has(town):
			lacking[town] = shortfall.call(town).get("needs", {})
		if (_owed_what[id] as Array).any(func(what: Variant) -> bool: return lacking[town].has(str(what))):
			_pay_owed(id, town)


## The hauler of [param town] to carry the next load (in town, not away,
## not [param gatherer]: the one who carried longest ago), "" for none.
func _hauler_for(town: String, gatherer: String, trade: String) -> String:
	if trade.is_empty():
		return ""
	var best := ""
	for id in production.worker_ids(town):
		var who := production.worker(id)
		if id == gatherer or Production.off_work(who) or production.outside(id) or trade not in who["trades"] or not str(who.get("master", "")).is_empty():
			continue
		if best.is_empty() or int(_hauled.get(id, -1)) < int(_hauled.get(best, -1)):
			best = id
	return best


## Player [param player_id] banks [param yields] (resource -> count) at
## [param town]'s store (Jeff: "players bank goods for gold"): bought as a
## gatherer's delivery, at raw_price x store.buy (call it before the goods
## are banked: the price reads the store as it was), paid in full now (826:
## pay_for_player). A resource only its maker buys (maker_only: the herbs,
## 562) is banked unpaid. The gold paid (the caller's to give).
func bank_sale(town: String, player_id: String, yields: Dictionary) -> int:
	var store: Dictionary = rules.get("store", {})
	var price := 0
	for what: String in yields:
		if rules.get("maker_only", {}).has(what):
			continue  # The town has no use for it: only its maker buys it (562).
		var unit := raw_price(town, what) * float(store.get("buy", 1.0))
		price += bank_price(town, player_id, what, int(yields[what]))
		if not _paid.has(town):
			_paid[town] = {}
		_paid[town][what] = unit
	pay_for_player(town, price, "bought:%s" % player_id)
	return price


## The recipes (sorted) whose makers buy item [param id] by Give (821
## amended: receives.inputs.recipes, each taking it as a non-resource input,
## not a raw with a yield); [] for none, or while the list is empty (off).
func input_recipes(id: String) -> Array[String]:
	var out: Array[String] = []
	if id.is_empty() or not Items.yield_of(id).is_empty() or id in Stockpile.RESOURCES:
		return out
	for recipe: Variant in rules.get("receives", {}).get("inputs", {}).get("recipes", []):
		var made: Variant = Items.def(str(recipe)).get("made")
		if made is Dictionary and (made.get("from", {}) as Dictionary).has(id) and str(recipe) not in out:
			out.append(str(recipe))
	out.sort()
	return out


## Every item some maker buys by Give (821 amended), sorted; [] while off.
func input_ids() -> Array[String]:
	var out: Array[String] = []
	for recipe: Variant in rules.get("receives", {}).get("inputs", {}).get("recipes", []):
		var made: Variant = Items.def(str(recipe)).get("made")
		if not made is Dictionary:
			continue
		for id: String in made.get("from", {}):
			if id not in out and Items.yield_of(id).is_empty() and id not in Stockpile.RESOURCES:
				out.append(id)
	out.sort()
	return out


## The trade that buys trophy [param id] by Give (821: receives.trophies,
## the tanner's pelts and bones), "" for none.
func trophy_trade(id: String) -> String:
	var trophies: Dictionary = rules.get("receives", {}).get("trophies", {})
	for trade: String in trophies:
		if not trade.begins_with("_") and trophies[trade] is Dictionary and (trophies[trade] as Dictionary).has(id):
			return trade
	return ""


## Every trophy a trade buys by Give (821), sorted.
func trophy_ids() -> Array[String]:
	var out: Array[String] = []
	var trophies: Dictionary = rules.get("receives", {}).get("trophies", {})
	for trade: String in trophies:
		if not trade.begins_with("_") and trophies[trade] is Dictionary:
			for id: String in trophies[trade]:
				if id not in out:
					out.append(id)
	out.sort()
	return out


## What trophy [param id] is for, in voice's words for the Give window
## ("tanning"): the trade's, or the stall keeper's ([param keeper]) "selling on".
func trophy_for(id: String, keeper := false) -> String:
	var trophies: Dictionary = rules.get("receives", {}).get("trophies", {})
	if keeper:
		return str(trophies.get("keeper", ""))
	var trade := trophy_trade(id)
	return str(trophies[trade][id]) if not trade.is_empty() else ""


## What one trophy [param id] fetches (821): its value x store.trophy, 1 at least.
func trophy_price(id: String) -> int:
	return maxi(roundi(value_of(id) * float(rules.get("store", {}).get("trophy", 0.5))), 1)


## What selling [param count] trophy [param id] to [param town] pays
## (821; 826: in full, at once): {gold}.
func trophy_outcome(town: String, player_id: String, id: String, count := 1) -> Dictionary:
	return {"gold": trusted_sell(town, player_id, id, trophy_price(id), {}, false) * count}


## What [param town]'s store pays player [param player_id] for [param count]
## of raw [param what] banked (bank_sale, bank_pays, Main.give_outcome): raw
## price x store.buy; a trusted player's each unit trusted_sell (831). None
## for a raw only its maker buys (maker_only, the herbs, 562; 826 amended (1):
## the Give row quoted 1 gold for herbs the give banked unpaid, playtest's
## joined storearrive): one price for the row and the give.
func bank_price(town: String, player_id: String, what: String, count: int) -> int:
	if rules.get("maker_only", {}).has(what):
		return 0
	var unit := raw_price(town, what) * float(rules.get("store", {}).get("buy", 1.0))
	var plain := roundi(unit * count)
	if count <= 0 or not trusted(town, player_id):
		return plain
	return maxi(plain, trusted_sell(town, player_id, what, roundi(unit), {}, false) * count)


## Player [param player_id] sells one trophy [param id] to [param town]
## (821, the Give to its tanner, a maker or the stall's keeper): paid
## trophy_price in full (826: pay_for_player). {gold (the caller's to give)}.
func trophy_sale(town: String, player_id: String, id: String) -> Dictionary:
	var out := trophy_outcome(town, player_id, id)
	pay_for_player(town, int(out["gold"]), "bought:%s" % player_id)
	return out


## [param amount] gold [param place] pays a player for what they sold it
## (826, Jeff: "town shouldn't owe players -- if you need to balance the
## economy for the npcs then do it another way"): its gold above gold_floor
## (what pays its own people stays theirs), then the outside trade's credit
## there (trade_purse: outside gold, refilled each day, capped); only past
## both is a trade debt booked (_trade_debt), an NPC-side debt no player
## sees, which the next refills pay first (_repay_trade). The player is paid
## in full by the caller. [param from_gold] false skips the place's gold (a
## town's maker never touches its treasury); [param debt_key] books the
## debt elsewhere (his own, "worker:" + id).
func pay_for_player(place: String, amount: int, why: String, from_gold := true, debt_key := "") -> void:
	if amount <= 0:
		return
	var paid := mini(amount, maxi(stockpile.count(place, "gold") - int(rules.get("gold_floor", 0)), 0)) if from_gold else 0
	if paid > 0 and not stockpile.take(place, "gold", paid, why):
		paid = 0
	var credit := _purse_of(place)
	var fronted := mini(amount - paid, int(credit["gold"]))
	if fronted > 0:
		credit["gold"] = int(credit["gold"]) - fronted
		paid += fronted
		stockpile.note(place, "gold", 0, "credit:" + why.get_slice(":", 0), "the trade paid %d gold for it (%d of its credit left)" % [fronted, int(credit["gold"])])
	if paid < amount:
		var key := place if debt_key.is_empty() else debt_key
		_trade_debt[key] = int(_trade_debt.get(key, 0)) + amount - paid
		stockpile.note(place, "gold", 0, "credit:" + why.get_slice(":", 0),
			"the trade fronted %d gold (%s); owed it %d" % [amount - paid, why.get_slice(":", 0), int(_trade_debt[key])])


## The trade-debt key of a town maker's own debt (826, _maker_pays).
const WORKER_DEBT := "worker:"


## The outside trade's credit at [param place] (826), refilled to today:
## trade_credit.per_day a game day since its last, paying any trade debt
## there first, the rest up to trade_credit.most. {gold, day}.
func _purse_of(place: String) -> Dictionary:
	var rule: Dictionary = rules.get("trade_credit", {})
	var day := now() / maxi(DayNight.day_steps, 1)
	var credit: Dictionary = _trade_purse.get_or_add(place, {"gold": int(rule.get("most", 120)), "day": day})
	var days := day - int(credit["day"])
	if days > 0:
		credit["day"] = day
		var fresh := days * int(rule.get("per_day", 60))
		var debt := trade_debt(place)
		if debt > 0:
			var back := mini(debt, fresh)
			fresh -= back
			_trade_debt[place] = debt - back
			if int(_trade_debt[place]) <= 0:
				_trade_debt.erase(place)
		credit["gold"] = mini(int(credit["gold"]) + fresh, int(rule.get("most", 120)))
	return credit


## What the outside trade's credit at [param place] holds now (826).
func trade_purse(place: String) -> int:
	return int(_purse_of(place)["gold"])


## What [param place] owes the outside trade (826): 0 for none.
func trade_debt(place: String) -> int:
	return int(_trade_debt.get(place, 0))


## Each place's trade debt repaid (826): its credit's day's refill first
## (_purse_of), then its gold above gold_floor, but only once none of its
## workers is owed: its people are paid first. A town maker's own
## ("worker:" + id) from half his purse, as a loan is.
func _repay_trade() -> void:
	for place: String in _trade_debt.keys():
		if place.begins_with(WORKER_DEBT):
			var maker := place.trim_prefix(WORKER_DEBT)
			var share := mini(int(_trade_debt[place]), int(production.worker(maker).get("purse", 0)) / 2)
			if production.worker(maker).is_empty():
				_trade_debt.erase(place)  # Gone: the trade writes it off.
			elif share > 0 and production.spend(maker, share, "repaid the trade"):
				_trade_debt[place] = int(_trade_debt[place]) - share
				if int(_trade_debt[place]) <= 0:
					_trade_debt.erase(place)
			continue
		_purse_of(place)
		if not _trade_debt.has(place):
			continue
		var owed_people := false
		for id: String in production.worker_ids(place):
			if int(production.worker(id).get("owed", 0)) > 0:
				owed_people = true
				break
		if owed_people:
			continue
		var back := mini(int(_trade_debt[place]), maxi(stockpile.count(place, "gold") - int(rules.get("gold_floor", 0)), 0))
		if back > 0 and stockpile.take(place, "gold", back, "credit:repaid"):
			_trade_debt[place] = int(_trade_debt[place]) - back
		if int(_trade_debt[place]) <= 0:
			_trade_debt.erase(place)


## What [param town]'s store would give player [param player_id] for each
## thing in [param slots] it buys as a delivery (768, the town window's
## "pays"; bank_sale's price): {id: {gold}}, gold one brings today, paid in
## full whatever the treasury holds (826: no up_to). Herbs (maker_only) and
## gear (a gift, unpaid) are left out.
func bank_pays(town: String, player_id: String, slots: Array) -> Dictionary:
	var out := {}
	var cat: Dictionary = catalog.call()
	for id: Variant in slots:
		if str(id).is_empty() or out.has(str(id)):
			continue
		var yields: Variant = cat.get(str(id), {}).get("yield", {})
		if not yields is Dictionary or (yields as Dictionary).is_empty():
			continue
		var gold := 0
		for what: String in yields:
			if rules.get("maker_only", {}).has(what) or what not in Stockpile.RESOURCES:
				gold = -1
				break
			gold += bank_price(town, player_id, what, int(yields[what]))
		if gold > 0:
			out[str(id)] = {"gold": gold}  # No up_to (826): never limited by the treasury.
	return out


# --- Players' contributions (decision 499) ------------------------------------------

## What [param town]'s next build still needs in gold, for a player who
## would give toward it (Jeff: "players bank goods for gold and if they want
## they spend gold later to help the town with upgrades and defences"):
## {kind, gold}: the materials the store lacks at what it pays for them
## (raw_price x store.buy) and the builder's fee, less what was given
## already. {} for no build waiting. Never what the town owes its people
## (918 amended (2): a figure under the building's name is the building's).
func contribution_wanted(town: String) -> Dictionary:
	var short: Dictionary = shortfall.call(town) if shortfall.is_valid() else {}
	if short.is_empty():
		return {}
	var buy := float(rules.get("store", {}).get("buy", 1.0))
	var gold := production.town_work_fee(int(short.get("steps", 0)))
	for what: String in short["needs"]:
		gold += ceili(raw_price(town, what) * buy * int(short["needs"][what]))
	gold -= fund(town, str(short["kind"]))
	return {"kind": str(short["kind"]), "gold": maxi(gold, 0)}


## Player [param player_id] gives up to [param amount] of their gold toward
## [param town]'s next build (decision 499): never more than it still
## needs (contribution_wanted) or they have. Kept in a fund for that build,
## not the treasury: it pays for deliveries of what the build lacks, then
## the builder's fee when it stands (settle_fund), the rest the town's; kept
## by the town if the plan is dropped. Never the town's debts to its people
## (918 amended (2)). Thanked in town experience, contribute.gold_per_xp gold a
## point (contributed). The gold given (the caller tells the player).
func contribute(town: String, player_id: String, amount: int) -> int:
	var wanted := contribution_wanted(town)
	var give := mini(mini(amount, int(wanted.get("gold", 0))), gold(player_id))
	if give <= 0:
		return 0
	var kind := str(wanted["kind"])
	add_gold(player_id, -give, "given toward the town's %s" % kind)
	if not _funds.has(town):
		_funds[town] = {}
	_funds[town][kind] = fund(town, kind) + give
	stockpile.note(town, "gold", 0, "given:%s" % player_id, "%s gave %d gold toward the %s" % [player_id, give, kind])
	var xp := maxi(give / maxi(int(rules.get("contribute", {}).get("gold_per_xp", 2)), 1), 1)
	contributed.emit(town, player_id, kind, give, xp)
	return give


## Gold given toward [param town]'s [param kind], not yet spent.
func fund(town: String, kind: String) -> int:
	return int(_funds.get(town, {}).get(kind, 0))


## Up to [param amount] of [param town]'s fund for [param kind] taken to
## pay with: what it took.
func _from_fund(town: String, kind: String, amount: int) -> int:
	var have := fund(town, kind)
	var took := mini(have, maxi(amount, 0))
	if took <= 0:
		return 0
	if have - took > 0:
		_funds[town][kind] = have - took
	else:
		_funds[town].erase(kind)
		if _funds[town].is_empty():
			_funds.erase(town)
	return took


## [param kind] built in [param town] (Production's settle_fund): its fund
## pays builder [param worker_id] up to [param fee], the rest goes to the
## treasury ("kept by the town"). The gold paid to the builder.
func settle_fund(town: String, kind: String, worker_id: String, fee: int) -> int:
	var paid := _from_fund(town, kind, fee)
	if paid > 0:
		_fund_used(town, "build", paid)
		production.pay(worker_id, paid, "building the %s (given toward it)" % kind)
	_keep_fund(town, kind, "built")
	return paid


## Where players' gifts to [param town] went since the boot (918 amended (1)'s
## soak, the coordinator's ask; never saved): {"build": gold, "kept": gold,
## "first_build": step} (the build: a delivery it lacked or its builder's
## fee; kept: the rest to the treasury). Since 918 amended (2) no gift pays
## the town's debts to its people.
func fund_use(town: String) -> Dictionary:
	return (_fund_use.get(town, {}) as Dictionary).duplicate()


func _fund_used(town: String, where: String, gold: int) -> void:
	var use: Dictionary = _fund_use.get_or_add(town, {})
	use[where] = int(use.get(where, 0)) + gold
	if where == "build" and not use.has("first_build"):
		use["first_build"] = now()


## What is left of [param town]'s fund for [param kind] goes to its treasury.
func _keep_fund(town: String, kind: String, why: String) -> void:
	var rest := _from_fund(town, kind, fund(town, kind))
	if rest > 0:
		_fund_used(town, "kept", rest)
		stockpile.deposit(town, "gold", rest, "given:%s" % kind, "what was given toward the %s, kept (%s)" % [kind, why])


## A fund whose build is no longer planned (no build job of it in its town)
## is the town's.
func _drop_funds() -> void:
	for town: String in _funds.keys():
		for kind: String in _funds[town].keys():
			var planned := production.jobs().any(func(id: int) -> bool:
				var each := production.job(id)
				return each["kind"] == "build" and each["town"] == town and each["recipe"] == kind)
			if not planned:
				_keep_fund(town, kind, "no longer planned")


# --- Caravans to market (decision 504, economy's side) -------------------------------

## Whether goods of [param kind] are food, which a raid on a caravan takes
## (TradeRoutes.is_food): the store's food and meat, or a thing tagged food.
func is_food(kind: String) -> bool:
	return kind in ["food", "meat"] or "food" in Items.def(kind).get("tags", [])


## Once a day: the markets' buying eases (trade.caravan.recover), and each
## of [param town_ids] with a route to a market and no caravan out may send
## one (_send_caravan).
func _trade_turn(town_ids: Array) -> void:
	var day := now() / maxi(DayNight.day_steps, 1)
	if day == _trade_day:
		return
	var ease := float(rules.get("trade", {}).get("caravan", {}).get("recover", 0.0)) * (day - _trade_day if _trade_day >= 0 else 0)
	_trade_day = day
	for market: String in _bought:
		for what: String in _bought[market]:
			_bought[market][what] = maxf(float(_bought[market][what]) - ease, 0.0)
	town_ids.sort()
	for town: String in town_ids:
		if not trade_routes.is_valid() or _caravans.values().any(func(each: Dictionary) -> bool: return each["town"] == town):
			continue
		for way: Dictionary in trade_routes.call(town):
			if _send_caravan(town, way):
				break


## What the market [param market] pays for one [param what] from a town
## over a route of [param risk] (Jeff's trade routes; the coordinator's
## approval): its value x the market's want x (1 + risk_premium x risk), x
## 1 / (1 + bought / saturation) as it has bought more of it lately. The
## castle market's gold has no end in phase 2: saturation is its only
## brake.
func market_price(market: String, what: String, risk: float, more := 0) -> float:
	var rule: Dictionary = rules.get("trade", {}).get("caravan", {})
	var want := float(rules.get("trade", {}).get("markets", {}).get(market, {}).get("wants", {}).get(what, 0.0))
	var bought := float(_bought.get(market, {}).get(what, 0.0)) + more
	return float(rules.get("value", {}).get(what, 1)) * want * (1.0 + float(rule.get("risk_premium", 0.0)) * risk) \
		/ (1.0 + bought / maxf(float(rule.get("saturation", 20)), 1.0))


## [param count] of [param what] sold at [param market], each unit at the
## price after the last: the gold.
func _sale_of(market: String, what: String, count: int, risk: float) -> int:
	var gold := 0.0
	for i in count:
		gold += market_price(market, what, risk, i)
	return roundi(gold)


## The trip wage of a caravan's [param members] over [param eta] world
## ticks each way: trade.caravan.wage a day each.
func _trip_wage(eta: int) -> int:
	var days := 2.0 * eta * World.WORLD_TICK_STEPS / maxf(float(DayNight.day_steps), 1.0)
	return ceili(float(rules.get("trade", {}).get("caravan", {}).get("wage", 0)) * days)


## [param town] sends a caravan over route [param way] if it pays: who
## goes (one free traveller of trade.caravan.goes, never the seated
## merchant, 471, and a free hauler: both away while on the road), the
## store's surplus the market wants most (above its comfort or
## trade.caravan.keep and what a queued build needs), up to
## trade.caravan.load each; only when what it would fetch beats the trip
## wages and risk x the load's value. True if it went.
func _send_caravan(town: String, way: Dictionary) -> bool:
	var rule: Dictionary = rules.get("trade", {}).get("caravan", {})
	var market := str(way["market"])
	var wants: Dictionary = rules.get("trade", {}).get("markets", {}).get(market, {}).get("wants", {})
	if wants.is_empty():
		return false
	var members: Array[String] = []
	var goes: Array = rule.get("goes", [])
	var hauler := str(rules.get("haul", {}).get("trade", "hauler"))
	for wanted: Array in [goes, [hauler]]:
		for id in production.worker_ids(town):
			var who := production.worker(id)
			if id in members or Production.off_work(who) or production.outside(id) or not str(who.get("master", "")).is_empty() \
					or not str(who.get("apprentice", "")).is_empty() or not who["trades"].any(func(trade: String) -> bool: return trade in wanted):
				continue
			members.append(id)
			break
	if members.is_empty():
		return false
	var build: Dictionary = shortfall.call(town) if shortfall.is_valid() else {}
	var held: Dictionary = (production.job(int(build.get("job", 0))).get("cost", {}) if not build.is_empty() else {}).duplicate()
	# And what the town makes what the build lacks from (the tanner's hides
	# for the inn's leather), so a caravan never sells it away.
	var lacking: Dictionary = build.get("needs", {})
	if not lacking.is_empty() and catalog.is_valid():
		var cat: Dictionary = catalog.call()
		for id: String in cat:
			var made: Variant = cat[id].get("made", {})
			var yields: Variant = cat[id].get("yield", {})
			if not made is Dictionary or not yields is Dictionary:
				continue
			for what: String in yields:
				if lacking.has(what) and int(yields[what]) > 0:
					var batches := ceili(float(lacking[what]) / int(yields[what]))
					var from: Dictionary = made.get("from", {})
					for input: String in from:
						held[input] = int(held.get(input, 0)) + int(from[input]) * batches
	var kinds: Array = wants.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return float(wants[a]) > float(wants[b]) or wants[a] == wants[b] and a < b)
	var room := int(rule.get("load", 10)) * members.size()
	var goods := {}
	var worth := 0.0
	var fetch := 0
	for what: String in kinds:
		var keep := maxi(production.comfort(town, what), int(rule.get("keep", 5))) + int(held.get(what, 0))
		if what == "food" and before_harvest.is_valid() and before_harvest.call(town):
			# A month's food a head till the first harvest is in (652).
			var founding: Dictionary = rules.get("founding", {})
			keep = maxi(keep, ceili(float(founding.get("keep_days", 0)) * float(founding.get("per_head_day", 1)) * production.worker_ids(town).size()))
		var spare := mini(stockpile.count(town, what) - keep, room)
		if spare <= 0 or float(wants[what]) <= 0.0:
			continue
		goods[what] = spare
		room -= spare
		worth += float(rules.get("value", {}).get(what, 1)) * spare
		fetch += _sale_of(market, what, spare, float(way["risk"]))
		if room <= 0:
			break
	var wages := _trip_wage(int(way["eta"])) * members.size()
	if goods.is_empty() or float(fetch) <= wages + float(way["risk"]) * worth:
		return false
	var order := _luxury_order(town, market, int(way["eta"]))
	for what: String in goods:
		stockpile.take(town, what, int(goods[what]), "caravan to %s" % market)
	for id in members:
		production.set_away(id, true)
	var caravan := str(send_caravan.call(str(way["id"]), {"items": [], "goods": goods, "members": members}, town)) if send_caravan.is_valid() else ""
	if caravan.is_empty():
		for what: String in goods:
			stockpile.deposit(town, what, int(goods[what]), "caravan", "a caravan that couldn't set out")
		for id in members:
			production.set_away(id, false)
		return false
	_caravans[caravan] = {"town": town, "route": str(way["id"]), "market": market, "risk": float(way["risk"]), "eta": int(way["eta"]),
		"members": members.duplicate(), "goods": goods.duplicate(), "home": false, "order": order}
	print("[economy] %s sends a caravan to %s with %s (%s), to fetch about %d gold, step %d" % [town, market, goods,
		", ".join(members.map(func(id: String) -> String: return str(production.worker(id).get("name", id)))), fetch, now()])
	return true


## TradeRoutes.caravan_arrived: one of the town's caravans at the market
## sells there (the proceeds, whole and untaxed, to the treasury, the trip
## wages paid from them; trade.caravan.buy_share of the rest buys what the
## store is shortest of, carried home); one home again unloads into the
## store and its people are back.
func caravan_arrived(id: String, route_id: String, at_end: String, cargo: Dictionary) -> void:
	if not _caravans.has(id):
		return
	var caravan: Dictionary = _caravans[id]
	_caravans.erase(id)
	var town := str(caravan["town"])
	var members: Array = cargo.get("members", [])
	if bool(caravan["home"]):
		for what: String in cargo.get("goods", {}):
			if is_luxury(what):
				_stock_import(town, what, int(cargo["goods"][what]), caravan)
				continue
			stockpile.deposit(town, what, int(cargo["goods"][what]), "caravan", "brought home from %s" % caravan["market"])
		for who: String in members:
			production.set_away(who, false)
		print("[economy] %s's caravan is home from %s with %s, step %d" % [town, caravan["market"], cargo.get("goods", {}), now()])
		return
	var market := at_end
	var rule: Dictionary = rules.get("trade", {}).get("caravan", {})
	var proceeds := 0
	for what: String in cargo.get("goods", {}):
		var count := int(cargo["goods"][what])
		proceeds += _sale_of(market, what, count, float(caravan["risk"]))
		if not _bought.has(market):
			_bought[market] = {}
		_bought[market][what] = float(_bought[market].get(what, 0.0)) + count
	var wage := _trip_wage(int(caravan["eta"]))
	var wages := 0
	for who: String in members:
		var paid := mini(wage, proceeds - wages)
		if paid > 0:
			production.pay(who, paid, "the trip to %s" % market)
			wages += paid
	var rest := proceeds - wages
	var home := {}
	var order: Dictionary = caravan.get("order", {})
	if not order.is_empty():
		home[str(order["id"])] = 1
		rest -= int(order["cost"])
		print("[economy] %s's caravan buys a %s at %s for %d gold, for %s, step %d" % [town, Items.name_of(str(order["id"])), market,
			int(order["cost"]), order.get("name", TREASURY), now()])
	var budget := floori(rest * float(rule.get("buy_share", 0.0)))
	var sells: Array = rules.get("trade", {}).get("markets", {}).get(market, {}).get("sells", [])
	var shortest := ""
	for what: String in sells:
		if is_luxury(what):
			continue
		var need := float(stockpile.count(town, what)) / maxf(float(production.comfort(town, what)), 1.0)
		if shortest.is_empty() or need < float(stockpile.count(town, shortest)) / maxf(float(production.comfort(town, shortest)), 1.0):
			shortest = what
	if not shortest.is_empty() and budget > 0 and rest > 0:
		var unit := float(rules.get("value", {}).get(shortest, 1)) * float(rule.get("sell", 1.2))
		var count := mini(floori(budget / maxf(unit, 0.01)), int(rule.get("load", 10)) * maxi(members.size(), 1))
		if count > 0:
			home[shortest] = count
			rest -= ceili(count * unit)
	if rest > 0:
		stockpile.deposit(town, "gold", rest, "trade:%s" % market, "sold %s at %s for %d (wages %d)" % [cargo.get("goods", {}), market, proceeds, wages])
	elif rest < 0:
		# The order cost more than the sale fetched: the rest from what the
		# merchant paid in on the going (decision 514).
		stockpile.take(town, "gold", mini(-rest, stockpile.count(town, "gold")), "trade:%s" % market)
	print("[economy] %s's caravan sells %s at %s for %d gold: %d in wages, %d to the treasury, %s bought to bring home, step %d" % [town,
		cargo.get("goods", {}), market, proceeds, wages, maxi(rest, 0), home, now()])
	caravan_sold.emit(id, town, market, proceeds, wages)
	if members.is_empty():
		return
	var back := str(send_caravan.call(route_id, {"items": [], "goods": home, "members": members}, market)) if send_caravan.is_valid() else ""
	if back.is_empty():
		_caravan_home(town, home, members, "no way back")
		return
	caravan["home"] = true
	caravan["goods"] = home
	caravan["members"] = members.duplicate()
	_caravans[back] = caravan


## Goods [param goods] and people [param members] of [param town]'s
## caravan home at once (no way to walk): unloaded, and back.
func _caravan_home(town: String, goods: Dictionary, members: Array, why: String) -> void:
	for what: String in goods:
		stockpile.deposit(town, what, int(goods[what]), "caravan", "a caravan home (%s)" % why)
	for who: String in members:
		production.set_away(str(who), false)


## TradeRoutes.caravan_raided: what a camp took (food and people only:
## Jeff's rule; the people already captives, Towns) is off the caravan.
func caravan_raided(id: String, _route_id: String, camp_id: String, taken: Dictionary) -> void:
	if not _caravans.has(id):
		return
	var caravan: Dictionary = _caravans[id]
	for who: Variant in taken.get("members", []):
		caravan["members"].erase(str(who))
	for what: String in taken.get("goods", {}):
		caravan["goods"][what] = int(caravan["goods"].get(what, 0)) - int(taken["goods"][what])
		if int(caravan["goods"][what]) <= 0:
			caravan["goods"].erase(what)
	print("[economy] %s's caravan is struck by %s, who take %s, step %d" % [caravan["town"], camp_id, taken, now()])


## TradeRoutes.caravan_lost: the goods are gone (never gold: none travels);
## with no way on, its people come home.
func caravan_lost(id: String, _route_id: String, why: String) -> void:
	if not _caravans.has(id):
		return
	var caravan: Dictionary = _caravans[id]
	_caravans.erase(id)
	if why != "taken":
		_caravan_home(str(caravan["town"]), {}, caravan["members"], why)
	print("[economy] %s's caravan is lost (%s), with %s, step %d" % [caravan["town"], why, caravan["goods"], now()])


## The town's caravans on the road: id -> {town, market, goods, members, home}.
func caravans() -> Dictionary:
	return _caravans.duplicate(true)


# --- Luxuries (decision 514) ---------------------------------------------------------

## Whether thing [param id] is a luxury (decision 514; Jeff: "luxury goods
## that traders seek, sell to the rich"): tagged "luxury", taxed at
## tax_class luxury.
func is_luxury(id: String, cat := {}) -> bool:
	if cat.is_empty():
		cat = catalog.call()
	return "luxury" in cat.get(id, {}).get("tags", [])


## The luxuries in [param town]'s shop.
func _luxuries(town: String) -> Array[int]:
	var cat: Dictionary = catalog.call()
	var out: Array[int] = []
	for uid in stockpile.shop(town):
		if is_luxury(stockpile.book.id_of(uid), cat):
			out.append(uid)
	return out


## [param town]'s rich: residents whose purse stands above luxury.above.
func rich(town: String) -> Array[String]:
	var above := int(rules.get("luxury", {}).get("above", 60))
	var out: Array[String] = []
	for id in production.worker_ids(town):
		if int(production.worker(id)["purse"]) > above:
			out.append(id)
	return out


## [param town]'s merchant (a resident of trade luxury.trade, in town and
## at work): "" for none.
func _merchant(town: String) -> String:
	var trade := str(rules.get("luxury", {}).get("trade", "merchant"))
	for id in production.worker_ids(town):
		var who := production.worker(id)
		if trade in who["trades"] and not Production.off_work(who) and not production.outside(id):
			return id
	return ""


## What one [param id] costs landed from a market [param eta] steps away:
## value x caravan.sell, dearer by luxury.carry a day of the round trip.
func landed_cost(id: String, eta: int) -> int:
	var days := 2.0 * eta * World.WORLD_TICK_STEPS / maxf(float(DayNight.day_steps), 1.0)
	var sell := float(rules.get("trade", {}).get("caravan", {}).get("sell", 1.2))
	return ceili(value_of(id) * sell * (1.0 + float(rules.get("luxury", {}).get("carry", 0.0)) * days))


## A going caravan's order (decision 514): one luxury the market sells, the
## kind the shop has fewest of, while the town has a rich resident and its
## shop under luxury.stock. The merchant pays its landed cost into the
## treasury now (on a loan under the bank's cap if he must), the caravan
## buys it out of the sale; with no merchant, or one who can't pay, the
## treasury orders it above its floor. {} for none.
func _luxury_order(town: String, market: String, eta: int) -> Dictionary:
	var rule: Dictionary = rules.get("luxury", {})
	if rule.is_empty() or rich(town).is_empty():
		return {}
	var shelf := _luxuries(town)
	if shelf.size() >= int(rule.get("stock", 3)):
		return {}
	var cat: Dictionary = catalog.call()
	var kinds: Array = rules.get("trade", {}).get("markets", {}).get(market, {}).get("sells", []).filter(func(what: Variant) -> bool:
		return is_luxury(str(what), cat))
	if kinds.is_empty():
		return {}
	var held := {}
	for uid in shelf:
		held[stockpile.book.id_of(uid)] = int(held.get(stockpile.book.id_of(uid), 0)) + 1
	kinds.sort_custom(func(a: String, b: String) -> bool:
		return int(held.get(a, 0)) < int(held.get(b, 0)) or int(held.get(a, 0)) == int(held.get(b, 0)) and a < b)
	# Among the kinds the shelf has fewest of, a different one each day.
	var fewest := kinds.filter(func(what: Variant) -> bool: return int(held.get(what, 0)) == int(held.get(kinds[0], 0)))
	var id := str(fewest[int(now() / maxi(DayNight.day_steps, 1)) % fewest.size()])
	var cost := landed_cost(id, eta)
	var merchant := _merchant(town)
	if not merchant.is_empty() and _afford(merchant, town, cost):
		production.spend(merchant, cost, "a %s ordered from %s" % [Items.name_of(id), market])
		stockpile.deposit(town, "gold", cost, "order:%s" % merchant, "%s ordered a %s from %s" % [production.worker(merchant)["name"], Items.name_of(id), market])
		return {"id": id, "cost": cost, "merchant": merchant, "name": str(production.worker(merchant)["name"])}
	# A commission (514 amended): the rich resident whose want found the
	# shelf empty pays the landed cost up front, into the treasury as the
	# order; the merchant fetches it with no gold of his own.
	var buyer := str(_commissions.get(town, ""))
	_commissions.erase(town)
	var them := production.worker(buyer)
	if not them.is_empty() and str(them["town"]) == town and int(them["purse"]) >= cost:
		var asks := _folk_price(maxi(ceili(cost * float(rule.get("markup", 1.0))), value_of(id, cat)), buyer, merchant)
		if int(them["purse"]) >= asks:
			production.spend(buyer, cost, "a %s commissioned from %s" % [Items.name_of(id), market])
			stockpile.deposit(town, "gold", cost, "commission:%s" % buyer, "%s commissioned a %s from %s" % [them["name"], Items.name_of(id), market])
			print(World.masked("[economy] %s commissions a %s from %s through %s, paying %d up front, step %d" % [them["name"], Items.name_of(id), market,
				production.worker(merchant).get("name", TREASURY), cost, now()]))
			return {"id": id, "cost": cost, "merchant": merchant, "name": str(production.worker(merchant).get("name", TREASURY)), "for": buyer}
	if stockpile.count(town, "gold") - cost < int(rules.get("gold_floor", 0)):
		return {}
	return {"id": id, "cost": cost, "merchant": "", "name": TREASURY}


## [param count] of luxury [param id] home with [param caravan]: minted,
## on the shelf as its orderer's (the merchant's, or the town's), each at
## its landed cost (_landed) for the margin's tax.
func _stock_import(town: String, id: String, count: int, caravan: Dictionary) -> void:
	var order: Dictionary = caravan.get("order", {})
	var merchant := str(order.get("merchant", "")) if str(order.get("id", "")) == id else ""
	if not production.worker(merchant).is_empty() and str(production.worker(merchant)["town"]) != town:
		merchant = ""
	var cost := int(order.get("cost", landed_cost(id, int(caravan.get("eta", 0)))))
	if str(order.get("id", "")) == id and not str(order.get("for", "")).is_empty() and count > 0:
		_deliver_commission(town, id, cost, str(order["for"]), merchant, caravan)
		count -= 1
	for i in count:
		var uid := stockpile.book.mint(id, "imported", "from %s" % caravan["market"])
		stockpile.stock_shop(town, uid, "caravan from %s" % caravan["market"], merchant)
		_landed[uid] = cost
		print(World.masked("[economy] %s puts a %s on the shelf at %s (landed %d, asks %d), step %d" % [production.worker(merchant).get("name", TREASURY),
			Items.name_of(id), town, cost, item_price(town, uid), now()]))


## A commissioned [param id] home: its buyer [param buyer] pays the rest of
## the merchant's price (landed x markup, at least its value, by their
## factors) over the [param cost] they paid up front; the luxury tax on his
## margin to the treasury, the rest his (all the treasury's with no
## merchant). A buyer gone or short of the rest: it goes on the shelf,
## what they paid the town's.
func _deliver_commission(town: String, id: String, cost: int, buyer: String, merchant: String, caravan: Dictionary) -> void:
	var uid := stockpile.book.mint(id, "imported", "from %s" % caravan["market"])
	var them := production.worker(buyer)
	var base := maxi(ceili(cost * float(rules.get("luxury", {}).get("markup", 1.0))), value_of(id))
	var asks := _folk_price(base, buyer, merchant)
	var rest := maxi(asks - cost, 0)
	if them.is_empty() or str(them["town"]) != town or not production.spend(buyer, rest, "the rest for a %s" % Items.name_of(id)):
		stockpile.stock_shop(town, uid, "caravan from %s" % caravan["market"], merchant)
		_landed[uid] = cost
		return
	var before := stockpile.count(town, "gold")
	var seller := TREASURY
	if production.worker(merchant).is_empty():
		if rest > 0:
			stockpile.deposit(town, "gold", rest, "commission:%s" % buyer, "the rest for a %s" % Items.name_of(id))
	else:
		var cut := mini(Economy.taxed(maxi(base - cost, 0), goods_class(id), rules)[0], rest)
		if cut > 0:
			stockpile.deposit(town, "gold", cut, "tax:sale", "a %s for %s: tax %d on the margin" % [Items.name_of(id), them["name"], cut])
		production.pay(merchant, rest - cut, "a %s for %s" % [Items.name_of(id), them["name"]])
		seller = str(production.worker(merchant)["name"])
	_owned(uid, buyer, id, asks, seller, merchant)
	print(World.masked("[economy] %s's commissioned %s is home: %d more to %s, %d of it tax to %s's treasury, step %d" % [them["name"], Items.name_of(id),
		rest, seller, stockpile.count(town, "gold") - before if seller != TREASURY else rest, town, now()]))


## What [param town]'s shop asks for [param uid]: its price, and an import
## never under its landed cost x luxury.markup, a luxury never under its
## value (no want of the town's sets it: the rich pay it whole).
func item_price(town: String, uid: int, cat := {}) -> int:
	var id := stockpile.book.id_of(uid)
	var asked := price(town, id, SELL, cat)
	if is_luxury(id, cat):
		asked = maxi(asked, value_of(id, cat))
	if _landed.has(uid):
		asked = maxi(asked, ceili(int(_landed[uid]) * float(rules.get("luxury", {}).get("markup", 1.0))))
	return asked


## A rich resident's daily want of a luxury (decision 514): above
## luxury.above gold, with chance (purse - above) / luxury.span, they buy
## the cheapest luxury on the shelf they can pay from their purse (never on
## a loan), not one they made. Wine and spice are enjoyed; one tagged as
## luxury.kept (the ring) is theirs to keep. The seller's sale pays the
## luxury tax (tax_class luxury) into the treasury: on the merchant's
## margin, on a made one's price.
func _indulge(id: String, cat: Dictionary) -> void:
	var rule: Dictionary = rules.get("luxury", {})
	var who := production.worker(id)
	var town := str(who["town"])
	var purse := int(who["purse"])
	var above := int(rule.get("above", 60))
	if rule.is_empty() or purse <= above:
		return
	var chance := minf(float(purse - above) / maxf(float(rule.get("span", 100)), 1.0), 1.0)
	if float(absi(hash([id, now(), "luxury"])) % 1000) / 1000.0 >= chance:
		return
	var best := 0
	var best_cost := 0
	var best_base := 0
	for uid in _luxuries(town):
		var maker := stockpile.maker_of(town, uid)
		if maker == id:
			continue
		var base := item_price(town, uid, cat)
		var cost := _folk_price(base, id, maker)
		if cost <= purse and (best == 0 or cost < best_cost or cost == best_cost and uid < best):
			best = uid
			best_cost = cost
			best_base = base
	if best == 0:
		if not _commissions.has(town):
			_commissions[town] = id
		return
	var what := stockpile.book.id_of(best)
	var thing := Items.name_of(what)
	var maker := stockpile.maker_of(town, best)
	var before := stockpile.count(town, "gold")
	stockpile.take_from_shop(town, best, "folk:%s" % id)
	production.spend(id, best_cost, "a %s" % thing)
	var seller := _sale(town, maker, what, best_cost, "folk:%s" % id, "sold a %s to %s" % [thing, who["name"]], best_base, int(_landed.get(best, -1)))
	_landed.erase(best)
	_owned(best, id, what, best_cost, seller, maker)
	print(World.masked("[economy] %s buys a %s from %s for %d gold, %d of it tax to %s's treasury, step %d" % [who["name"], thing, seller, best_cost,
		stockpile.count(town, "gold") - before if seller != TREASURY else 0, town, now()]))


## Luxury [param uid] ([param what]) is now resident [param id]'s, bought
## for [param cost] from [param seller] (made or stocked by
## [param maker]): kept if tagged luxury.kept, else enjoyed; the card's
## trade both ways.
func _owned(uid: int, id: String, what: String, cost: int, seller: String, maker: String) -> void:
	var who := production.worker(id)
	var town := str(who["town"])
	var thing := Items.name_of(what)
	var kept: Array = rules.get("luxury", {}).get("kept", [])
	if catalog.call().get(what, {}).get("tags", []).any(func(tag: Variant) -> bool: return tag in kept):
		stockpile.book.place(uid, "resident:%s" % id, id, str(who["name"]))
		stockpile.book.note(uid, "bought", "by %s at %s for %d gold" % [who["name"], town, cost])
	else:
		stockpile.book.end(uid, "enjoyed", "by %s at %s" % [who["name"], town])
	production.note_trade(id, "bought a %s" % thing, cost, seller)
	if seller != TREASURY and not maker.is_empty():
		production.note_trade(maker, "sold a %s" % thing, cost, who["name"])
	stockpile.note(town, what, cost, "folk:%s" % id, "%s bought a %s from %s for %d gold" % [who["name"], thing, seller, cost])


## A maker's apprentice (decision 498 amended; Jeff: "makers have more
## expense - raw material and apprentices"): a maker (Items.TRADES) whose
## purse has stood above apprentice.above for apprentice.days takes one,
## a resident of the apprentice.from trade (the hauler) with no
## master, who then works with them (their jobs apprentice.speed faster,
## Production) for apprentice.wage a day from the maker's purse; let go
## when the purse falls under apprentice.below or can't pay the day's wage.
func _apprentice_turn(id: String, town: String) -> void:
	var rule: Dictionary = rules.get("apprentice", {})
	var who := production.worker(id)
	if rule.is_empty() or not who["trades"].any(func(trade: String) -> bool: return trade in Items.TRADES):
		return
	var purse := int(who["purse"])
	var apprentice := str(who.get("apprentice", ""))
	if not apprentice.is_empty():
		var day := maxi(DayNight.day_steps, 1)
		var wage := int(rule.get("wage", 0))
		var due := now() - int(_apprentice_paid.get(id, now())) >= day
		var name := str(production.worker(apprentice).get("name", apprentice))
		if purse >= int(rule.get("below", 20)) and (not due or wage <= 0 or production.spend(id, wage, "%s's wage" % name)):
			if due:
				_apprentice_paid[id] = now()
				if wage > 0:
					production.pay(apprentice, wage, "an apprentice's wage")
			return
		production.set_apprentice(id, "")
		_apprentice_paid.erase(id)
		_say(town, id, "%s lets %s go" % [who["name"], name])
		return
	_apprentice_paid.erase(id)
	if purse <= int(rule.get("above", 60)):
		production.set_above_since(id, -1)
		return
	if not who.has("above_since"):
		production.set_above_since(id, now())
		return
	if now() - int(who["above_since"]) < int(float(rule.get("days", 3)) * maxi(DayNight.day_steps, 1)):
		return
	var from := str(rule.get("from", "hauler"))
	for other in production.worker_ids(town):
		var them := production.worker(other)
		if other == id or from not in them["trades"] or Production.off_work(them) or not str(them.get("master", "")).is_empty():
			continue
		if production.set_apprentice(id, other):
			production.set_above_since(id, -1)
			_apprentice_paid[id] = now()
			_say(town, id, "%s takes %s as an apprentice" % [who["name"], them["name"]])
			return


## An apprentice taken or let go: the town's ledger and the log.
func _say(town: String, id: String, what: String) -> void:
	stockpile.note(town, "gold", 0, "apprentice:%s" % id, what)
	print(World.masked("[economy] %s, step %d" % [what, now()]))


## Maker [param id] pays [param town]'s store for a job's materials
## ([param needs]: resource -> count): each at raw_price x store.sell, never
## under what the store last paid for it x store.sell, from their purse or
## a loan (the bank as for anything else). False, nothing taken, if they
## can't.
func buy_materials(town: String, id: String, needs: Dictionary) -> bool:
	var sell := float(rules.get("store", {}).get("sell", 1.1))
	var cost := 0
	for what: String in needs:
		var unit := maxf(float(raw_price(town, what)), float(_paid.get(town, {}).get(what, 0.0)))
		cost += ceili(unit * sell * int(needs[what]))
	if cost <= 0:
		return true
	if not _afford(id, town, cost) or not production.spend(id, cost, "materials from the store"):
		return false
	stockpile.deposit(town, "gold", cost, "materials:%s" % id, "%s bought %s for %d gold" % [production.worker(id)["name"], needs, cost])
	return true

## A healer's hut's keeper [param keeper] buys a mend's supplies
## [param needs] from [param town]'s store (733): only when the store holds
## them all, paid as any maker's materials (buy_materials), then taken to
## hut [param hut_id]'s own store, where the mend takes them. Whether.
func hut_supplies(town: String, hut_id: String, keeper: String, needs: Dictionary) -> bool:
	for what: String in needs:
		if not stockpile.has(town, what, int(needs[what])):
			return false
	if not buy_materials(town, keeper, needs):
		return false
	for what: String in needs:
		stockpile.take(town, what, int(needs[what]), "to the healer's hut %s" % hut_id)
		stockpile.deposit(hut_id, what, int(needs[what]), keeper, "a mend's supplies from %s" % town)
	return true


# --- The thief's fence (npc's thief, decision 461) --------------------------------

## A lifted [param what] (a resource) fenced through merchant
## [param merchant_id]: sold back to [param town]'s store at its raw price
## times [param factor], the treasury paying (never below gold_floor;
## nothing moves when it can't), the resource banked by the merchant, who
## keeps [param margin] of the gold, the thief [param thief_id] the rest.
## The gold paid in all.
func fence(town: String, merchant_id: String, thief_id: String, what: String, factor_given: float, margin: float) -> int:
	if what not in Stockpile.RESOURCES or production.worker(merchant_id).is_empty() or production.worker(thief_id).is_empty():
		return 0
	var price := maxi(roundi(raw_price(town, what) * factor_given), 1)
	if stockpile.count(town, "gold") - price < int(rules.get("gold_floor", 0)) or not stockpile.take(town, "gold", price, "dealer:%s" % merchant_id):
		return 0
	stockpile.deposit(town, what, 1, production.worker(merchant_id)["name"], "a dealer")
	var kept := clampi(roundi(price * clampf(margin, 0.0, 1.0)), 0, price)
	production.pay(merchant_id, kept, "dealt %s" % what)
	production.pay(thief_id, price - kept, "fenced %s" % what)
	return price


# --- For npc's offers (decision 435, economy's side) -------------------------------

## Player [param player_id] pays up to [param gold] of worker
## [param worker_id]'s loan to their town's bank: never more than they have
## or it owes. The loan lowered (Production.set_loan: loan_changed), the
## treasury paid, a ledger line. The gold paid.
func pay_loan(player_id: String, worker_id: String, gold_offered: int) -> int:
	var who := production.worker(worker_id)
	if who.is_empty() or player_id.is_empty():
		return 0
	var owed := float(who["loan"])
	var paid := mini(mini(gold_offered, gold(player_id)), ceili(owed))
	if paid <= 0:
		return 0
	var town := str(who["town"])
	add_gold(player_id, -paid, "paid %s's debt to %s" % [who["name"], town])
	stockpile.deposit(town, "gold", paid, "debt:%s" % player_id, "a player paid %d of %s's debt to the town" % [paid, who["name"]])  # Stored: no id, no tag; by prints "debt:#n" (284 amended (3)).
	var left := maxf(owed - paid, 0.0)
	production.set_loan(worker_id, left, bool(who["working_off"]) and left > 0.0)
	if left <= 0.0:
		stockpile.note(town, "gold", 0, "debt:%s" % player_id, "%s has paid the town's coffer back" % who["name"])
	return paid


## [param town] pays player [param player_id] [param gold_owed] for a
## commission met (rules' "commissions" say how much for what; npc's), in
## full (826: pay_for_player, the trade fronting what the treasury lacks).
## The gold paid.
func pay_commission(player_id: String, town: String, gold_owed: int) -> int:
	if player_id.is_empty() or gold_owed <= 0:
		return 0
	var paid := gold_owed
	pay_for_player(town, paid, "commission:%s" % player_id)
	add_gold(player_id, paid, "a commission from %s" % town)
	stockpile.note(town, "gold", -paid, "commission:%s" % player_id, "paid %s %d gold for a commission" % [player_id, paid])
	return paid


# --- Ponds (decision 805) ----------------------------------------------------------

## economy.json "ponds": {fish, refill, catch, wanderer}.
func pond_rule() -> Dictionary:
	return rules.get("ponds", {})


## Pond [param pond]'s fish now: ponds.fish to start, refilled ponds.refill
## a game day up to ponds.fish; a water of its own in ponds.at (805 amended
## (16): Jeff's crescent by Umbrage) has its own fish and refill. A water a
## fisher was taught at (916) holds and refills its "raise" more, and keeps
## "without", the fish it would hold without her, on the old rule.
func pond_fish(pond: String) -> int:
	var rule := pond_rule()
	var own: Variant = rule.get("at", {}).get(pond, {})
	if own is Dictionary and not (own as Dictionary).is_empty():
		rule = rule.merged(own, true)
	var most := int(rule.get("fish", 8))
	var refill := int(rule.get("refill", 2))
	var day := now() / maxi(DayNight.day_steps, 1)
	if not _ponds.has(pond):
		_ponds[pond] = {"fish": most, "day": day}
	var entry: Dictionary = _ponds[pond]
	if day > int(entry["day"]):
		var days := day - int(entry["day"])
		var raise := int(entry.get("raise", 0))
		entry["fish"] = mini(int(entry["fish"]) + days * (refill + raise), most + raise)
		if entry.has("without"):
			entry["without"] = mini(int(entry["without"]) + days * refill, most)
		entry["day"] = day
	return int(entry["fish"])


## A fisher was taught at pond [param pond] (916, the taught fisher): it holds
## and refills [param share] more a game day from now (the larger, if taught
## before), and begins its count without her at what it holds now, so a
## player there never finds fewer fish than before.
func pond_teach(pond: String, share: int) -> void:
	if pond.is_empty() or share <= 0:
		return
	var fish := pond_fish(pond)
	var entry: Dictionary = _ponds[pond]
	if not entry.has("without"):
		entry["without"] = fish
	var more := share - int(entry.get("raise", 0))
	if more > 0:
		entry["raise"] = share
		entry["fish"] = fish + more


## What a taught fisher takes from pond [param pond] (916): at most
## [param wanted], and only what it holds above its count without her (the
## coordinator's condition: teaching her never leaves a player fewer fish);
## 0 on a day it holds no more than that.
func pond_take(pond: String, wanted: int) -> int:
	if pond.is_empty() or wanted <= 0:
		return 0
	var fish := pond_fish(pond)
	var entry: Dictionary = _ponds[pond]
	var took := clampi(fish - int(entry.get("without", fish)), 0, wanted)
	entry["fish"] = fish - took
	return took


## Player [param player_id]'s cast at pond [param pond] ends (805; items'
## try_use "fish"): true, and one fish fewer in the pond, if it has any and
## [param roll] (0..1, randf() if left out) falls under ponds.catch. Every
## cast counts toward the visit that brings the wanderer. [param own]: the
## player's own catch, not a companion's for them (983: a visit counts its
## fisher's catches toward Wanderers.DUE_CATCHES).
func pond_catch(pond: String, player_id: String, roll := -1.0, own := true) -> bool:
	if pond.is_empty():
		return false
	_angling(pond, player_id)
	var fish := pond_fish(pond)
	if fish <= 0 or (roll if roll >= 0.0 else randf()) >= float(pond_rule().get("catch", 0.6)):
		return false
	_ponds[pond]["fish"] = fish - 1
	if _ponds[pond].has("without"):  # A player's catch is one the water without her would have lost too (916).
		_ponds[pond]["without"] = maxi(int(_ponds[pond]["without"]) - 1, 0)
	if own and _anglers.get(pond, {}).has(player_id):
		var visit: Dictionary = _anglers[pond][player_id]
		visit["catches"] = int(visit.get("catches", 0)) + 1
	return true


## Player [param player_id] casts at pond [param pond] from cell
## [param at] (805): call when a cast begins, so the wanderer's clock starts
## at the first; the wanderer is sent to the latest cell.
func pond_cast(pond: String, player_id: String, at := Vector2i.ZERO) -> void:
	if not pond.is_empty():
		_angling(pond, player_id, at)


func _angling(pond: String, player_id: String, cell := Vector2i.ZERO) -> void:
	if player_id.is_empty():
		return
	if not _anglers.has(pond):
		_anglers[pond] = {}
	var at := now()
	var gap := int(pond_rule().get("wanderer", {}).get("visit_ends", 1800))
	var visit: Dictionary = _anglers[pond].get(player_id, {})
	if visit.is_empty() or at - int(visit["last"]) > gap:
		var after: Array = pond_rule().get("wanderer", {}).get("after", [900, 1500])
		var wait := randi_range(int(after[0]), int(after[-1])) if not after.is_empty() else 1200
		visit = {"since": at, "due": at + wait, "sent": false, "catches": 0}
	elif visit.has("missed"):
		visit.erase("missed")  # 983: one that could not come is due again at this cast.
		visit["due"] = at
	visit["last"] = at
	if cell != Vector2i.ZERO:
		visit["at"] = cell
	_anglers[pond][player_id] = visit


## The wanderer's trigger (805): a player fishing at a pond since
## wanderer.after steps ago, who had none there this game day (nor in the
## last wanderer.cooldown days), gets one: "boar" first, then a pick from
## wanderer.then. A visit with no cast for wanderer.visit_ends steps is over.
func _wanderer_turn() -> void:
	if _anglers.is_empty():
		return
	var rule: Dictionary = pond_rule().get("wanderer", {})
	var at := now()
	var day := at / maxi(DayNight.day_steps, 1)
	for pond: String in _anglers.keys():
		var by: Dictionary = _anglers[pond]
		for player_id: String in by.keys():
			var visit: Dictionary = by[player_id]
			if at - int(visit["last"]) > int(rule.get("visit_ends", 1800)):
				by.erase(player_id)
				continue
			if bool(visit["sent"]) or at < int(visit["due"]) or visit.has("missed"):
				continue
			if Wanderers.BANK_BOAR and int(visit.get("catches", 0)) < Wanderers.DUE_CATCHES:
				continue  # 983: never in the first casts, no sooner than his DUE_CATCHES catch there.
			visit["sent"] = true
			var had: Dictionary = _wandered.get(pond, {}).get(player_id, {})
			if not had.is_empty() and day - int(had["day"]) < maxi(int(rule.get("cooldown", 1)), 1):
				continue
			visit["had"] = had.duplicate()  # What wanderer_missed puts back (983).
			var count := int(had.get("count", 0))
			var then: Array = rule.get("then", ["boar"])
			var kind := str(rule.get("first", "boar")) if count == 0 or then.is_empty() else str(then[randi() % then.size()])
			if not _wandered.has(pond):
				_wandered[pond] = {}
			_wandered[pond][player_id] = {"count": count + 1, "day": day}
			var coming := Time.get_ticks_usec()
			wanderer_due.emit(pond, player_id, kind, visit.get("at", Vector2i.ZERO))
			World.town_part(World.WANDERER_COMES, coming)  # Its coming timed as its own piece (785 amended (2)).
		if by.is_empty():
			_anglers.erase(pond)


## Wanderers could bring none for [param player_id] at pond [param pond]
## (983; World.wanderers calls this while its wanderer_due is answered): the
## visit unsent and due again at their next cast, the pond's day and count as
## they were before it (the _wandered record put back).
func wanderer_missed(pond: String, player_id: String) -> void:
	var visit: Dictionary = _anglers.get(pond, {}).get(player_id, {})
	if visit.is_empty() or not bool(visit.get("sent", false)) or not visit.has("had"):
		return
	visit["sent"] = false
	visit["missed"] = true
	var had: Dictionary = visit["had"]
	visit.erase("had")
	if had.is_empty():
		(_wandered.get(pond, {}) as Dictionary).erase(player_id)
		if _wandered.has(pond) and (_wandered[pond] as Dictionary).is_empty():
			_wandered.erase(pond)
	else:
		_wandered[pond][player_id] = had


## With Wanderers.BANK_BOAR (983), a fisher who overcame his visit's
## wanderer: his own casts there bite as the water's fish do at their
## keenest (Weather.fish_feeding 1, so World.FISH_WAIT_KEEN at most) for the
## rest of that visit. At midday (feeding 0.15) a wait of 12 to 25 s becomes
## 12 to 16 s: about 7 casts in 10 would have waited longer, so it is felt
## within two casts, and a short wait could come anyway (no guarantee). At
## dawn, dusk or in rain, when they feed keenly already, it adds little.
const BITE_SOONER_FEEDING := 1.0


## Wanderers.overcome (983): wanderer [param id] ("wanderer:<pond>:<n>")
## driven off or brought down, [param fisher] a part in it. His visit at its
## pond, if he is still on it, bites sooner (pond_keen) till it ends. A
## bonus only: nothing for one he had no part in (never told) or a visit he
## has walked away from.
func wanderer_overcome(id: String, fisher: Player, _how: String) -> void:
	if not Wanderers.BANK_BOAR or not is_instance_valid(fisher):
		return
	var visit: Dictionary = _anglers.get(id.get_slice(":", 1), {}).get(fisher.player_id, {})
	if visit.is_empty() or now() - int(visit["last"]) > int(pond_rule().get("wanderer", {}).get("visit_ends", 1800)):
		return
	visit["keen"] = true


## How keenly the fish feed for player [param player_id]'s casts at pond
## [param pond] (983), over the water's own: BITE_SOONER_FEEDING on a visit
## whose wanderer he overcame, with BANK_BOAR; 0 otherwise.
func pond_keen(pond: String, player_id: String) -> float:
	if not Wanderers.BANK_BOAR:
		return 0.0
	var visit: Dictionary = _anglers.get(pond, {}).get(player_id, {})
	if visit.is_empty() or not bool(visit.get("keen", false)) \
			or now() - int(visit["last"]) > int(pond_rule().get("wanderer", {}).get("visit_ends", 1800)):
		return 0.0
	return BITE_SOONER_FEEDING


# --- Camp traders (799, economy's side) ------------------------------------------

## A camp's trader (799; npc's design, maps' forest camps): outside every
## town, no store, treasury, tax or regard. [param camp] is the camp's place
## id ("forest/loop_camp"), [param mix] its place's "mix" ("trader",
## "mixed"). Stock is drawn from rules' camp_traders.mixes[mix] and drawn
## again every restock_days game days, when his purse is set back to purse.
## Gold he takes leaves the world with his wares; gold he pays comes from
## outside it.
func camp_rule() -> Dictionary:
	return rules.get("camp_traders", {})


func _camp(camp: String, mix: String) -> Dictionary:
	var rule := camp_rule()
	var day := now() / maxi(DayNight.day_steps, 1)
	var entry: Dictionary = _camp_traders.get(camp, {})
	if not entry.is_empty() and day - int(entry.get("restocked", 0)) < maxi(int(rule.get("restock_days", 3)), 1):
		return entry
	var stock := {}
	var lines: Array = rule.get("mixes", {}).get(mix, {}).get("wares", [])
	var draw: Array = rule.get("mixes", {}).get(mix, {}).get("draw", [4, 6])
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%s:%d" % [camp, day])
	var pool: Array = lines.filter(func(line: Variant) -> bool: return line is Dictionary)
	var want := dice.randi_range(int(draw[0]), int(draw[-1])) if not draw.is_empty() else pool.size()
	while stock.size() < want and not pool.is_empty():
		var total := 0.0
		for line: Dictionary in pool:
			total += maxf(float(line.get("weight", 1)), 0.0)
		var roll := dice.randf() * total
		var pick := pool.size() - 1
		for i in pool.size():
			roll -= maxf(float(pool[i].get("weight", 1)), 0.0)
			if roll < 0.0:
				pick = i
				break
		var line: Dictionary = pool[pick]
		pool.remove_at(pick)
		stock[str(line["item"])] = maxi(int(line.get("count", 1)), 1)
	entry = {"stock": stock, "taken": {}, "taken_day": day, "restocked": day}
	_camp_traders[camp] = entry
	return entry


## What [param camp]'s trader has, for his wares panel: [{item, count,
## price}] at the plain price (camp_price with no toll and no freer; the
## caller asks camp_price for the price it shows a bandit-held camp at).
func camp_stock(camp: String, mix: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var stock: Dictionary = _camp(camp, mix)["stock"]
	for item: String in stock:
		if int(stock[item]) > 0:
			out.append({"item": item, "count": int(stock[item]), "price": camp_price(camp, item, false, false)})
	return out


## What [param camp]'s trader asks for one [param item]: its value x
## camp_traders.sell (merchant.sell's 1.15), x toll (1.5) where the camp's
## holders take their cut (C7, [param toll]), x freer (0.8) for the player
## who freed him ([param freer]); 1 at least.
func camp_price(_camp_id: String, item: String, toll := false, freer := false) -> int:
	var rule := camp_rule()
	var each := value_of(item) * float(rule.get("sell", rules.get("merchant", {}).get("sell", 1.15)))
	if toll:
		each *= float(rule.get("toll", 1.5))
	if freer:
		each *= float(rule.get("freer", 0.8))
	return maxi(roundi(each), 1)


## Player [param player_id] buys one [param item] from [param camp]'s
## trader at camp_price. {ok, price, say, why}: why "" when sold, else
## "stock" (none left), "gold" (too little).
func camp_sale(camp: String, mix: String, player_id: String, item: String, toll := false, freer := false) -> Dictionary:
	var words: Dictionary = camp_rule().get("say", {})
	var stock: Dictionary = _camp(camp, mix)["stock"]
	var cost := camp_price(camp, item, toll, freer)
	if int(stock.get(item, 0)) <= 0:
		return {"ok": false, "price": cost, "say": str(words.get("none", "I've none of that.")), "why": "stock"}
	if gold(player_id) < cost:
		return {"ok": false, "price": cost, "say": str(words.get("short", "That's %d gold, friend.")) % cost, "why": "gold"}
	add_gold(player_id, -cost, "%s from a camp trader" % item)
	stock[item] = int(stock[item]) - 1
	if int(stock[item]) <= 0:
		stock.erase(item)
	return {"ok": true, "price": cost, "say": str(words.get("sold", "Yours, for %d.")) % cost, "why": ""}


## How many more [param item] [param camp]'s trader takes today (826: his
## purse gone, a demand limit, camp_traders.per_day of each good a game day;
## "I've enough of that for now." past it): 0 for one he doesn't buy.
func camp_room(camp: String, mix: String, item: String) -> int:
	if camp_offer(item) <= 0:
		return 0
	var entry := _camp_today(camp, mix)
	return maxi(int(camp_rule().get("per_day", 5)) - int(entry["taken"].get(item, 0)), 0)


## [param camp]'s entry with its day's takings counted from today.
func _camp_today(camp: String, mix: String) -> Dictionary:
	var entry := _camp(camp, mix)
	var day := now() / maxi(DayNight.day_steps, 1)
	if int(entry.get("taken_day", -1)) != day or not entry.get("taken") is Dictionary:
		entry["taken"] = {}
		entry["taken_day"] = day
	entry.erase("purse")
	return entry


## What [param camp]'s trader pays for one [param item], or 0 where he
## doesn't buy it (not in camp_traders.buys): its value x buy (0.85), 1
## at least.
func camp_offer(item: String) -> int:
	var rule := camp_rule()
	if not item in rule.get("buys", []):
		return 0
	return maxi(roundi(value_of(item) * float(rule.get("buy", rules.get("merchant", {}).get("buy", 0.85)))), 1)


## Player [param player_id] sells [param count] [param item] to
## [param camp]'s trader: as many as he takes today (camp_room) at camp_offer
## each, paid in full with gold from outside the world (826).
## The caller takes [code]count[/code] of them from the player.
## {ok, gold (paid), count (taken), say, why}: why "" when bought, else
## "wont" (not a thing he buys), "purse" (no gold left for one).
func camp_buy(camp: String, mix: String, player_id: String, item: String, count := 1) -> Dictionary:
	var words: Dictionary = camp_rule().get("say", {})
	var each := camp_offer(item)
	if each <= 0 or count <= 0:
		return {"ok": false, "gold": 0, "count": 0, "say": str(words.get("wont", "I've no use for that.")), "why": "wont"}
	var entry := _camp_today(camp, mix)
	var taken := mini(count, camp_room(camp, mix, item))
	if taken <= 0:
		return {"ok": false, "gold": 0, "count": 0, "say": str(words.get("enough", "I've enough of that for now.")), "why": "enough"}
	var paid := taken * each
	entry["taken"][item] = int(entry["taken"].get(item, 0)) + taken
	add_gold(player_id, paid, "%d %s to a camp trader" % [taken, item])
	return {"ok": true, "gold": paid, "count": taken, "say": str(words.get("bought", "There's %d gold for it.")) % paid, "why": ""}


## The freed trader's thanks (799, C3 option A): one ware out of
## [param camp]'s stock, the dearest worth at most camp_traders.gift_most,
## taken from his stock; "" when he has none that fits. The caller gives it.
func camp_gift(camp: String, mix: String) -> String:
	var stock: Dictionary = _camp(camp, mix)["stock"]
	var most := int(camp_rule().get("gift_most", 12))
	var best := ""
	for item: String in stock:
		var worth := value_of(item)
		if int(stock[item]) > 0 and worth <= most and (best.is_empty() or worth > value_of(best)):
			best = item
	if best.is_empty():
		return ""
	stock[best] = int(stock[best]) - 1
	if int(stock[best]) <= 0:
		stock.erase(best)
	return best


## A captive's side of [param camp] (799): npc's ("camp_holds": held,
## freed_by); economy keeps nothing of it, so {}.
func camp_captive(_camp_id: String) -> Dictionary:
	return {}


# --- The workings' tight yield (835) ------------------------------------------------

## economy.json "workings": {on, every_days, meet, deep_share, wanted_days,
## places {place: {zone, from, towns}}}.
func workings_rule() -> Dictionary:
	return rules.get("workings", {})


## Whether the workings' yield rule holds (835; off: every seam as 769).
func workings_on() -> bool:
	return bool(workings_rule().get("on", false))


## The workings place whose seams are in zone [param zone_name], "" for none.
func workings_of_zone(zone_name: String) -> String:
	var places: Dictionary = workings_rule().get("places", {})
	for place: String in places:
		if places[place] is Dictionary and str(places[place].get("zone", "")) == zone_name:
			return place
	return ""


## The ore wanted from [param place] (835): over each town that draws on it,
## its comfort ore, the ore of every build it has queued and not begun, the
## forge's cost while no forge stands there and none is queued, and each
## player's ore short at its smith (note_wanted, within wanted_days), less
## the ore in its store; never under 0.
func ore_wanted(place: String) -> int:
	var spec: Dictionary = workings_rule().get("places", {}).get(place, {})
	var total := 0
	for each: Variant in spec.get("towns", []):
		var town := str(each)
		var want := int(rules.get("comfort", {}).get("ore", 0))
		var forge_queued := false
		if production != null:
			for id in production.jobs():
				var job := production.job(id)
				if job.get("kind") == "build" and job.get("town") == town and job.get("state") == "queued":
					want += int((job.get("cost", {}) as Dictionary).get("ore", 0))
					forge_queued = forge_queued or str(job.get("recipe", "")) == "forge"
		var forge: Dictionary = rules.get("buildings", {}).get("forge", {})
		if not forge_queued and not forge.is_empty() and not (building_stands.is_valid() and bool(building_stands.call(town, "forge"))):
			want += int((forge.get("cost", {}) as Dictionary).get("ore", 0))
		var day := now() / maxi(DayNight.day_steps, 1)
		var notes: Dictionary = _wanted.get(town, {})
		for who: String in notes.keys():
			if day - int(notes[who].get("day", 0)) > int(workings_rule().get("wanted_days", 3)):
				notes.erase(who)
			else:
				want += int(notes[who].get("ore", 0))
		total += maxi(want - stockpile.count(town, "ore"), 0)
	return total


## Player [param player_id] was refused a reforge at [param town]'s forge
## for [param short] ore it lacks (835; World.counter_order): kept as their
## ore wanted there, the newest only, for wanted_days. Sim state only.
func note_wanted(town: String, player_id: String, short: int) -> void:
	if town.is_empty() or player_id.is_empty() or short <= 0:
		return
	if not _wanted.has(town):
		_wanted[town] = {}
	_wanted[town][player_id] = {"ore": short, "day": now() / maxi(DayNight.day_steps, 1)}
	ore_noted.emit(town, player_id, short)


## Player [param player_id]'s reforge at [param town] went through (835):
## their ore wanted there is met.
func wanted_met(town: String, player_id: String) -> void:
	if _wanted.has(town):
		_wanted[town].erase(player_id)
		if _wanted[town].is_empty():
			_wanted.erase(town)


## [param place]'s yield this period (835): {period, quota, mined}. A new
## period (every_days game days) sets quota ceil(meet x ore_wanted / a
## sack's ore), at least 1, and mined 0.
func workings_plan(place: String) -> Dictionary:
	var rule := workings_rule()
	var period := now() / maxi(roundi(float(rule.get("every_days", 3)) * DayNight.day_steps), 1)
	var entry: Dictionary = _workings.get(place, {})
	if entry.is_empty() or int(entry.get("period", -1)) != period:
		var sack := maxi(int(Items.yield_of(Seam.ORE).get("ore", 5)), 1)
		var quota := maxi(ceili(float(rule.get("meet", 0.8)) * ore_wanted(place) / sack), 1)
		entry = {"period": period, "quota": quota, "mined": 0}
		_workings[place] = entry
	return entry.duplicate()


## The workings' upkeep (835 amended (3), the coordinator's lean (C), TASK 63): at each workings period's
## turn each of a place's towns uses up to upkeep.ore from its store for its own tools and fittings, never
## under 0, no debt, nothing of a player's; the ore its smith took for jobs over the period just ended counts
## toward it (the larger of the two, never the sum). A period whose upkeep was met (the smith's ore and the
## store's together reach upkeep.ore) gives its workshops upkeep.bonus (Production.set_tools_bonus); else 1.0
## as without it. Nothing while the workings are off or upkeep.ore is 0. The first turn a town is seen only
## notes where its smith's count stands. _upkeep: {town: {period, smith, kept, used}}.
func _upkeep_turn() -> void:
	var rule: Dictionary = workings_rule().get("upkeep", {})
	var ore := int(rule.get("ore", 0))
	if not workings_on() or ore <= 0 or production == null:
		for town: String in _upkeep:
			if production != null:
				production.set_tools_bonus(town, 1.0)
		_upkeep.clear()
		return
	var period := now() / maxi(roundi(float(workings_rule().get("every_days", 3)) * DayNight.day_steps), 1)
	var places: Dictionary = workings_rule().get("places", {})
	for place: String in places:
		for each: Variant in places[place].get("towns", []):
			var town := str(each)
			var smith := production.taken(town, "smith", "ore")
			var entry: Dictionary = _upkeep.get(town, {})
			if entry.is_empty():
				_upkeep[town] = {"period": period, "smith": smith, "kept": false}
				continue
			if int(entry["period"]) == period:
				continue
			var need := maxi(ore - (smith - int(entry["smith"])), 0)
			var used := mini(need, stockpile.count(town, "ore"))
			if used > 0:
				stockpile.take(town, "ore", used, "upkeep: the town's tools and fittings")
			var kept := used == need
			production.set_tools_bonus(town, float(rule.get("bonus", 1.0)) if kept else 1.0)
			_upkeep[town] = {"period": period, "smith": smith, "kept": kept, "used": used}
			print("[economy] %s: upkeep %d ore of %d (its smith's %d), tools %s, step %d" % [town, used, ore, smith - int(entry["smith"]),
				"kept" if kept else "not kept", now()])


## [param town]'s upkeep as last turned (835 amended (3)): {period, smith (its smith's ore all told then),
## kept, used (the store's ore it used)}; {} before its first.
func upkeep_of(town: String) -> Dictionary:
	return _upkeep.get(town, {}).duplicate()


## One sack dug at [param place]'s seams this period (835; World's
## _strike_seam).
func workings_mined(place: String) -> void:
	workings_plan(place)
	_workings[place]["mined"] = int(_workings[place]["mined"]) + 1


# --- Saving --------------------------------------------------------------------------

## For the snapshot: {purses: {player id: gold}, log}.
func to_dict() -> Dictionary:
	return {"purses": _purses.duplicate(), "log": _log.duplicate(true), "paid": _paid.duplicate(true), "hauled": _hauled.duplicate(),
		"trade_debt": _trade_debt.duplicate(), "trade_purse": _trade_purse.duplicate(true), "apprentice_paid": _apprentice_paid.duplicate(), "funds": _funds.duplicate(true),
		"caravans": _caravans.duplicate(true), "bought": _bought.duplicate(true), "trade_day": _trade_day, "floor_day": _floor_day, "alms": _alms.duplicate(), "below": _below.duplicate(), "down_day": _down_day.duplicate(), "bands": _bands.duplicate(), "band_day": _band_day, "landed": _landed.duplicate(), "owed_what": _owed_what.duplicate(true),
		"commissions": _commissions.duplicate(), "priest_since": _priest_since.duplicate(), "ponds": _ponds.duplicate(true), "wandered": _wandered.duplicate(true), "first_free": _first_free.duplicate(true),
		"workings": _workings.duplicate(true), "wanted": _wanted.duplicate(true), "upkeep": _upkeep.duplicate(true), "camp_traders": _camp_traders.duplicate(true)}


func from_dict(saved: Dictionary) -> void:
	var paid: Variant = saved.get("paid", {})
	if paid is Dictionary:
		for town: Variant in paid:
			if paid[town] is Dictionary:
				_paid[str(town)] = {}
				for what: Variant in paid[town]:
					_paid[str(town)][str(what)] = maxf(float(paid[town][what]), 0.0)
	var caravans: Variant = saved.get("caravans", {})
	if caravans is Dictionary:
		for id: Variant in caravans:
			if caravans[id] is Dictionary:
				_caravans[str(id)] = (caravans[id] as Dictionary).duplicate(true)
	var bought: Variant = saved.get("bought", {})
	if bought is Dictionary:
		for market: Variant in bought:
			if bought[market] is Dictionary:
				_bought[str(market)] = {}
				for what: Variant in bought[market]:
					_bought[str(market)][str(what)] = maxf(float(bought[market][what]), 0.0)
	_trade_day = int(saved.get("trade_day", -1))
	_floor_day = int(saved.get("floor_day", -1))
	_band_day = int(saved.get("band_day", -1))
	var bands: Variant = saved.get("bands", {})
	if bands is Dictionary:
		for barrow: Variant in bands:
			_bands[str(barrow)] = maxi(int(bands[barrow]), 0)
	for key: String in ["alms", "below", "down_day", "priest_since"]:
		var each: Variant = saved.get(key, {})
		if each is Dictionary:
			var into: Dictionary = {"alms": _alms, "below": _below, "down_day": _down_day, "priest_since": _priest_since}[key]
			for town: Variant in each:
				into[str(town)] = int(each[town])
	var owed_what: Variant = saved.get("owed_what", {})
	if owed_what is Dictionary:
		for id: Variant in owed_what:
			if owed_what[id] is Array:
				_owed_what[str(id)] = (owed_what[id] as Array).map(func(what: Variant) -> String: return str(what))
	var first_free: Variant = saved.get("first_free", {})
	if first_free is Dictionary:
		for who: Variant in first_free:
			_first_free[str(who)] = true
	for key: String in ["ponds", "wandered", "workings", "wanted", "upkeep"]:
		var each: Variant = saved.get(key, {})
		if each is Dictionary:
			var into: Dictionary = {"ponds": _ponds, "wandered": _wandered, "workings": _workings, "wanted": _wanted, "upkeep": _upkeep}[key]
			for pond: Variant in each:
				if each[pond] is Dictionary:
					into[str(pond)] = (each[pond] as Dictionary).duplicate(true)
	for town: String in _upkeep:
		var entry: Dictionary = _upkeep[town]
		_upkeep[town] = {"period": int(entry.get("period", 0)), "smith": int(entry.get("smith", 0)), "kept": bool(entry.get("kept", false))}
		if entry.has("used"):
			_upkeep[town]["used"] = int(entry["used"])
	var camps: Variant = saved.get("camp_traders", {})
	if camps is Dictionary:
		for camp: Variant in camps:
			var each: Variant = camps[camp]
			if each is Dictionary and each.get("stock") is Dictionary:
				var stock := {}
				for item: Variant in each["stock"]:
					stock[str(item)] = int(each["stock"][item])
				var taken := {}
				var was: Variant = each.get("taken", {})
				if was is Dictionary:
					for item: Variant in was:
						taken[str(item)] = int(was[item])
				_camp_traders[str(camp)] = {"stock": stock, "taken": taken, "taken_day": int(each.get("taken_day", -1)), "restocked": int(each.get("restocked", 0))}
		if not _camp_traders.is_empty():
			print("[economy] loaded %d camp traders" % _camp_traders.size())
	var commissions: Variant = saved.get("commissions", {})
	if commissions is Dictionary:
		for town: Variant in commissions:
			_commissions[str(town)] = str(commissions[town])
	var landed: Variant = saved.get("landed", {})
	if landed is Dictionary:
		for uid: Variant in landed:
			_landed[int(uid)] = int(landed[uid])
	var funds: Variant = saved.get("funds", {})
	if funds is Dictionary:
		for town: Variant in funds:
			if funds[town] is Dictionary:
				for kind: Variant in funds[town]:
					if int(funds[town][kind]) > 0:
						if not _funds.has(str(town)):
							_funds[str(town)] = {}
						_funds[str(town)][str(kind)] = int(funds[town][kind])
	var apprentice_paid: Variant = saved.get("apprentice_paid", {})
	if apprentice_paid is Dictionary:
		for id: Variant in apprentice_paid:
			_apprentice_paid[str(id)] = int(apprentice_paid[id])
	var purses_saved: Variant = saved.get("trade_purse", {})
	if purses_saved is Dictionary:
		for place: Variant in purses_saved:
			if purses_saved[place] is Dictionary:
				_trade_purse[str(place)] = {"gold": int(purses_saved[place].get("gold", 0)), "day": int(purses_saved[place].get("day", 0))}
	var trade_debt_saved: Variant = saved.get("trade_debt", {})
	if trade_debt_saved is Dictionary:
		for place: Variant in trade_debt_saved:
			if int(trade_debt_saved[place]) > 0:
				_trade_debt[str(place)] = int(trade_debt_saved[place])
	var hauled: Variant = saved.get("hauled", {})
	if hauled is Dictionary:
		for id: Variant in hauled:
			_hauled[str(id)] = int(hauled[id])
	var purses: Variant = saved.get("purses", {})
	if purses is Dictionary:
		for id: Variant in purses:
			var value: Variant = purses[id]
			if value is int or value is float:
				_purses[str(id)] = maxi(int(value), 0)
	# 826: what a town owed a player before (498's "player_owed") is paid into
	# their purse, quietly, and booked as the trade's credit to that town.
	var player_owed: Variant = saved.get("player_owed", {})
	if player_owed is Dictionary:
		for id: Variant in player_owed:
			if not player_owed[id] is Dictionary:
				continue
			for town: Variant in player_owed[id]:
				var due := int(player_owed[id][town])
				if due > 0:
					_purses[str(id)] = int(_purses.get(str(id), 0)) + due
					_trade_debt[str(town)] = int(_trade_debt.get(str(town), 0)) + due
	var lines: Variant = saved.get("log", {})
	if lines is Dictionary:
		for id: Variant in lines:
			if lines[id] is Array:
				_log[str(id)] = lines[id]
