class_name FirstSteps
extends RefCounted
## Decision 945 (Jeff, 2026-11-15: "use the companion help the beginner guide
## lost players"; the coordinator's package "the first five minutes"): her
## guide for a newcomer and a lost player, one per companion, live (nothing
## here is saved but [member card], her record's "first_steps").
##
## A newcomer's chain (CHAIN): after her first words (929) she proposes the
## Mughouse's door, then, for a player with no rod, Rolf's stall for one
## while he keeps it (945 amended (4)), then the pond (her wish), then, with a catch in the
## pack, its taker (the store window's pointer, Main.depot_pointer's rule);
## each a yes leads to. Then she offers, one a lull, when the server sees a
## player at a loss (Main._first_steps_signal); asked "where now?" she gives
## two true choices. Every line is a deck's (companion_traits.json
## "first_steps" "decks", voice's words, lore's facts); the server picks the
## place and keeps the offer, so a yes leads whatever the mind would say.
## Off ("on": false) until the package is whole.

## The chain's steps, in order.
const CHAIN: Array[String] = ["mughouse", "rod", "pond", "catch"]
## A player asking her where to go: "where now?", "what now?", "I'm lost".
const ASK_WAY := "(?i)\\b(where (now|to|next|should (we|i) go|shall (we|i) go|do (we|i) go)|what now|what (should|shall|do|can) (we|i) do|what'?s there to do|i'?m lost|show me (a)?round)\\b"
## A no to her offer.
const NO := "(?i)^\\W*(no|nah|nope|not now|not yet|no thanks|later|maybe later|another time|i'?d rather not|let'?s not|i'?m fine|i'?m good)\\b"

## The places she offers a player at a loss or asked, in her order of
## choosing (choice.<kind>, go.<kind>), and the words that name each in a
## player's line (an asked offer's second choice taken by naming it).
const PLACES: Array[String] = ["mughouse", "pond", "healer", "temple", "barrow"]
const PLACE_WORDS := {"mughouse": ["mughouse", "inn", "tavern", "ale", "fire"], "pond": ["pond", "fish", "fishing", "pool"],
	"healer": ["healer", "healer's", "medicine man", "hut", "remedies"], "temple": ["temple", "priest"],
	"barrow": ["barrow", "mound", "door"], "rod": ["rod", "rods", "stall", "rolf"]}
## Her directions' places' words (TASK 105 fault 2), read beside PLACE_WORDS only while they are on (words_of).
const OUT_WORDS := {"hills": ["hills", "hollowfell", "iron", "ore"]}
## The chain's steps whose offer, left to lapse, is made once more at her next
## lull before the step passes (945 amended (4): one missed bubble never loses
## a new player the rest of the chain).
const AGAIN_STEPS: Array[String] = ["rod", "pond"]

## Tests: 1 on, 0 off, -1 the JSON's "on".
static var forced := -1

## Her record's "first_steps" ({done: [step], ended, noes: {kind: n},
## days: {place: [day]}, bed}); {} for a companion who never had a chain
## (one met before 945): she has no chain, the rest stands.
var card: Dictionary = {}
## Her offer standing: {kind, place, tick, chain: step or "", unasked}; {}
## for none.
var offer: Dictionary = {}
## When the next chain step may be proposed (-1 not yet set).
var next_chain_tick := -1
## Her first words said at (929), for the first step's beat.
var first_words_tick := -1
## Unasked offers' ticks this hour (the rate), the last one's, and how many
## lapsed unanswered in a row (two: none till he moves or speaks).
var unasked_ticks: Array[int] = []
var last_unasked_tick := -100000
var lapses := 0
var lapse_tile := Vector2i(-99999, -99999)
var lapse_spoke := -100000
## A no quiets every unasked offer till this tick.
var quiet_until := -100000
## A first-steps walk her player stepped off: {goal, tick}; {} for none.
var stray: Dictionary = {}
## The deck lines said last, by key (never the same twice running).
var said_last: Dictionary = {}
## Her player came back out of a building (the Mughouse) since its step.
var was_inside := false

## What the server measures, once a second (Main._first_steps_sense).
var trail: Array[Array] = []  # [tick, tile]
var last_new_tick := 0
var cells_since_new := 0
var known := -1
var gold := -1
var zone := ""
var fought := -100000
var still_tile := Vector2i(-99999, -99999)
var still_since := -1
var hurt_since := -1
var hp := -1
## A no's kind quiet while its zone and hour hold ({kind: "zone|hour"}).
var no_where: Dictionary = {}
## The pond the chain's step led to ({} before): its catch step waits there.
var pond: Dictionary = {}
## The stall the chain's rod step led to ({} before, 945 amended (4)): the pond
## waits there for a rod bought.
var stall: Dictionary = {}
## Her chain holds its next offer till this tick (a lapsed offer's once more).
var again_tick := -100000
## A rising, from Main._on_returned: {kind, paid, tick}; {} for none.
var rise: Dictionary = {}
## Her guide for her free talk (945 amended (2), Main._first_guide): since when her player has read
## as lost (-1 not), and the places they have not found, nearest first, worked out at guide_at.
var lost_at := -1
var guide_unfound: Array[String] = []
var guide_at := -100000
## Her directions out (TASK 105 fault 2, out_on): when her next may come (-1: not set, after_s from now at her next
## look), and the sale of her player's catch she waits on by the stall ({tick, fish, area, cell, again}; {} for none).
## Both live: a join sets them afresh (the catch's step offered again if its fish are still in the pack).
var out_next := -1
var sell: Dictionary = {}


static func table() -> Dictionary:
	var t: Variant = CompanionCard.tables().get("first_steps", {})
	return t if t is Dictionary else {}


## The guide's rules for her free talk (945 amended (2)): "topics" (a place's kind -> its lore
## topic), "window_s", "share" and "every_s".
static func guide_rules() -> Dictionary:
	var g: Variant = table().get("guide", {})
	return g if g is Dictionary else {}


## Whether the package is switched on.
static func on() -> bool:
	return forced == 1 if forced >= 0 else table().get("on", false) == true


## Package "a first fight" (950): her line on hearing a digger's pick, with
## its own table (companion_traits.json "first_fight"), switch and rules;
## its offer, yes and no ride hers here (kind "dig"), so it needs neither
## package of the other on. Tests: 1 on, 0 off, -1 the JSON's "on".
static var fight_forced := -1


static func fight_table() -> Dictionary:
	var t: Variant = CompanionCard.tables().get("first_fight", {})
	return t if t is Dictionary else {}


static func fight_on() -> bool:
	return fight_forced == 1 if fight_forced >= 0 else fight_table().get("on", false) == true


static func fight_rule(key: String, otherwise: float) -> float:
	var rules: Variant = fight_table().get("rules", {})
	return float((rules as Dictionary).get(key, otherwise)) if rules is Dictionary else otherwise


## A rule's draft number ("rules").
static func rule(key: String, otherwise: float) -> float:
	var rules: Variant = table().get("rules", {})
	return float((rules as Dictionary).get(key, otherwise)) if rules is Dictionary else otherwise


## The ticks of a rule given in seconds.
static func ticks(key: String, otherwise: float) -> int:
	return roundi(rule(key, otherwise) * World.TICK_RATE)


## TASK 105 fault 2 (the coordinator's design, from playtest's t105 newcomer run: after the catch she offered
## nothing of the world beyond the square): her directions out after her chain, the sale ending the chain
## (companion_traits.json "first_steps" "out": its own switch, rules and rows). Tests: 1 on, 0 off, -1 the JSON's.
static var out_forced := -1


static func out_table() -> Dictionary:
	var t: Variant = table().get("out", {})
	return t if t is Dictionary else {}


## Whether her directions out are on: the package's switch and their own.
static func out_on() -> bool:
	return on() and (out_forced == 1 if out_forced >= 0 else out_table().get("on", false) == true)


static func out_ticks(key: String, otherwise: float) -> int:
	var rules: Variant = out_table().get("rules", {})
	return roundi(float((rules as Dictionary).get(key, otherwise) if rules is Dictionary else otherwise) * World.TICK_RATE)


## The rows, in the table's order ({row, spawn, area, name} or {row, kind}; "while" a gate); none while her directions
## are off, so nothing of them reaches her dests, her arrivals or her words (the coordinator's read of fdbe71067).
static func out_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not out_on():
		return out
	var rows: Variant = out_table().get("rows", [])
	for each: Variant in rows if rows is Array else []:
		if each is Dictionary and not str(each.get("row", "")).is_empty():
			out.append(each)
	return out


## Row [param row] ({} for none).
static func out_row(row: String) -> Dictionary:
	for each: Dictionary in out_rows():
		if str(each["row"]) == row:
			return each
	return {}


## Whether her directions out are open on her card: set when her chain's end is told while they are on.
func out_open() -> bool:
	return card.get("out") is Array


## Whether row [param row] was offered (each once).
func out_offered(row: String) -> bool:
	return out_open() and row in (card["out"] as Array)


func mark_out(row: String) -> void:
	if out_open() and not row in (card["out"] as Array):
		(card["out"] as Array).append(row)


## Whether the noes to her directions stopped them for game day [param day] (the rule "noes", 2).
func out_stopped(day: int) -> bool:
	var noes: Variant = card.get("out_noes", {})
	var rules: Variant = out_table().get("rules", {})
	var most := int((rules as Dictionary).get("noes", 2)) if rules is Dictionary else 2
	return noes is Dictionary and int(noes.get("day", -1)) == day and int(noes.get("n", 0)) >= most


## A no to one of her directions on game day [param day].
func out_no(day: int) -> void:
	var noes: Variant = card.get("out_noes", {})
	if not noes is Dictionary or int(noes.get("day", -1)) != day:
		noes = {"day": day, "n": 0}
	noes["n"] = int(noes["n"]) + 1
	card["out_noes"] = noes


## The decks a yes answers (945 amended (3), the coordinator's terms): her chain's offers, her unasked
## ones, and her answer to "where to?" (joined from the choice.* clauses). Arrive, no, stray, chain_end
## and risen lines offer nothing.
const OFFER_DECKS: Array[String] = ["hurt", "bed", "sit"]
const OFFER_PREFIXES: Array[String] = ["offer.", "go.", "out."]
const ASKED_DECKS: Array[String] = ["asked", "asked_one"]
## The compiled pattern of offer_said, built once from the decks.
static var _offer_pattern: RegEx = null


## Whether [param text] is one of her first-steps offers as her player's client hears it (945 amended
## (3)): a line of an offer deck, any temperament's, its %s filled as the server fills it (the catch's
## taker, any words; an asked line's, one of the choice.* clauses, its first letter raised by joined, so
## the case is not read). The client arms Y by it beside
## Companion.LEAD_OFFER, so the deck's "Shall we ...?" offers take Y with no new field on her line.
## A want's walk offer is one too (835 amended (8)): a template's "says_none" (the ore's, Rolf's pick).
static func offer_said(text: String) -> bool:
	if _offer_pattern == null:
		var decks: Variant = table().get("decks", {})
		var choices: Array[String] = []
		var shapes: Array[String] = []
		if decks is Dictionary:
			for key: String in decks:
				if key.begins_with("choice."):
					for each: Variant in lines(key, ""):
						choices.append(_escaped(str(each)))
			var choice := "(" + "|".join(choices) + ")" if not choices.is_empty() else ".+"
			for key: String in decks:
				var asked := key in ASKED_DECKS
				if not (asked or key in OFFER_DECKS or OFFER_PREFIXES.any(func(p: String) -> bool: return key.begins_with(p))):
					continue
				var deck: Variant = decks[key]
				var all: Array = []
				if deck is Dictionary:
					for t: String in deck:
						all.append_array(deck[t] if deck[t] is Array else [deck[t]])
				else:
					all = lines(key, "")
				for each: Variant in all:
					shapes.append(_escaped(str(each)).replace("%s", choice if asked else ".+"))
		# Her dig line (950) is an offer too, its deck in the first fight's own table: Y takes it (maps-c4,
		# ui-design's firstfight2: Y did nothing on it).
		var fight: Variant = fight_table().get("decks", {})
		var dig: Variant = (fight as Dictionary).get("dig_heard") if fight is Dictionary else null
		var dig_all: Array = []
		if dig is Dictionary:
			for t: String in dig:
				if not t.begins_with("_"):
					dig_all.append_array(dig[t] if dig[t] is Array else [dig[t]])
		elif dig is Array:
			dig_all = dig
		elif dig is String:
			dig_all = [dig]
		for each: Variant in dig_all:
			shapes.append(_escaped(str(each)).replace("%s", ".+"))
		# 835 amended (8), playtest's t64_w2 (Y did nothing on it): a want's "says_none", her ore want's line
		# with no pick between them, offers Rolf's stall (Main._note_lead_offer keeps its yes on the server):
		# the client arms Y by it as by the decks, from the same table, so nothing new goes over the wire.
		for template: Variant in Companion.want_templates():
			if template is Dictionary and not str(template.get("says_none", "")).is_empty():
				var parts := Array(str(template["says_none"]).split("{player}")).map(func(part: String) -> String: return _escaped(part))
				shapes.append(".+".join(parts))
		_offer_pattern = RegEx.create_from_string("(?i)^(" + "|".join(shapes) + ")$" if not shapes.is_empty() else "(?!)")
	return _offer_pattern.search(text.strip_edges()) != null


## Whether [param text] is a line of her "no" deck, any temperament's (945 amended (3)): her offer withdrawn
## after her player's no, so the client takes its Y line down.
static func no_said(text: String) -> bool:
	var decks: Variant = table().get("decks", {})
	var deck: Variant = (decks as Dictionary).get("no") if decks is Dictionary else null
	var all: Array = []
	if deck is Dictionary:
		for t: String in deck:
			all.append_array(deck[t] if deck[t] is Array else [deck[t]])
	else:
		all = lines("no", "")
	var said := text.strip_edges().to_lower()
	return all.any(func(each: Variant) -> bool: return str(each).strip_edges().to_lower() == said)


static func _escaped(text: String) -> String:
	var out := ""
	for c in text:
		out += "\\" + c if c in ".?*+()[]{}|^$\\" else c
	return out


## Deck [param key]'s lines for [param temperament]: its own list joined
## to the default's, or the default's alone.
static func lines(key: String, temperament: String) -> Array:
	var decks: Variant = table().get("decks", {})
	var deck: Variant = (decks as Dictionary).get(key) if decks is Dictionary else null
	if deck == null:
		var fight: Variant = fight_table().get("decks", {})
		deck = (fight as Dictionary).get(key) if fight is Dictionary else null  # A first fight's (950).
	if deck is Array:
		return deck
	if deck is String:
		return [deck]
	if not deck is Dictionary:
		return []
	var out: Array = (deck.get("default", []) as Array).duplicate() if deck.get("default") is Array else []
	if deck.get(temperament) is Array:
		out.append_array(deck[temperament])
	return out


## A line of deck [param key] for [param temperament], never the one said
## last of it; "" for an empty deck. [param pick] seeds which.
func line(key: String, temperament: String, pick: int) -> String:
	var all := lines(key, temperament)
	if all.is_empty():
		return ""
	var options := all.filter(func(each: Variant) -> bool: return str(each) != str(said_last.get(key, ""))) if all.size() > 1 else all
	var chosen := str(options[posmod(pick, options.size())])
	said_last[key] = chosen
	return chosen


## The chain's next step not yet done or passed; "" when it ended.
func next_step() -> String:
	if card.is_empty() or card.get("ended", false) == true:
		return ""
	var done: Array = card.get("done", [])
	for step: String in CHAIN:
		if not step in done:
			return step
	return ""


## Whether her chain still runs (a newcomer's, not ended).
func chain_running() -> bool:
	return not next_step().is_empty()


## Step [param step] done or passed: the next one's turn.
func pass_step(step: String) -> void:
	var done: Array = card.get_or_add("done", [])
	if not step in done:
		done.append(step)


func end_chain() -> void:
	if not card.is_empty():
		card["ended"] = true


## The noes said to offers of [param kind].
func noes(kind: String) -> int:
	return int((card.get("noes", {}) as Dictionary).get(kind, 0)) if card.get("noes") is Dictionary else 0


func add_no(kind: String) -> void:
	var all: Dictionary = card.get_or_add("noes", {})
	all[kind] = int(all.get(kind, 0)) + 1


## Asked (945): an offer kind's two noes are forgotten.
func clear_noes() -> void:
	card.erase("noes")


## The game days [param place] was reached on (at most three kept).
func days_at(place: String) -> Array:
	var days: Variant = (card.get("days", {}) as Dictionary).get(place, []) if card.get("days") is Dictionary else []
	return days if days is Array else []


## [param place] reached on game day [param day].
func reached(place: String, day: int) -> void:
	if card.is_empty():
		card["done"] = []
		card["ended"] = true  # A companion met before 945: no chain (nor its end told), her notices kept.
		card["told"] = true
	var all: Dictionary = card.get_or_add("days", {})
	var days: Array = all.get_or_add(place, [])
	if not day in days:
		days.append(day)
		while days.size() > 3:
			days.pop_front()


func reached_today(place: String, day: int) -> bool:
	return day in days_at(place)


## The words that name place [param kind]: PLACE_WORDS', and OUT_WORDS' while her directions are on.
static func words_of(kind: String) -> Array:
	return PLACE_WORDS.get(kind, OUT_WORDS.get(kind, []) if out_on() else [])


## The kinds of place her player's words can name (words_of's).
static func word_kinds() -> Array:
	return PLACE_WORDS.keys() + (OUT_WORDS.keys() if out_on() else [])


## Whether [param text] names place [param kind] (words_of).
static func names(text: String, kind: String) -> bool:
	var said := " %s " % Guide._plain(text)
	for word: String in words_of(kind):
		if " %s " % Guide._plain(word) in said:
			return true
	return false


## The chain's end once told (that they can ask her where to).
func end_told() -> bool:
	return card.get("told") == true


## Her asked answer (945): [param joiner] (an asked / asked_one line) with
## [param clauses] (choice.* clauses, lower case), the line's first letter
## capitalised (voice: "The Mughouse, ... Or the pond", but "I'd say the
## Mughouse", never a clause capitalised mid-line).
static func joined(joiner: String, clauses: Array[String]) -> String:
	var line := joiner % (clauses.slice(0, 2) if joiner.count("%s") > 1 else [clauses[0]])
	return line.left(1).to_upper() + line.substr(1)
