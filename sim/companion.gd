class_name Companion
extends GridEntity
## A creature that belongs to a player. It obeys every rule a monster does;
## the sim carries out what she does through the same A*, try_move,
## try_attack everything else uses. No movement code of its own.
##
## Two parts decide what she does, and neither acts (docs/design.md, "The
## mind never acts"):
##
## The hands: a scripted tactical layer (_act) that picks her intent every
## tick from her stance (STAY_CLOSE, HOLD, PRESS, GUARD, PULL_BACK), the
## reflexes and the room. Her mind sets the stance, asked only on events
## that matter (_watch): an hp threshold crossed by her or her player, a
## new hostile next to either of them, a death in sight, a hostile first
## seen while calm. The ask is small: who she is, the situation in
## sentences, the standing instruction. In the INSTRUCTION_LOCK_TICKS
## after a new instruction only an hp threshold asks.
##
## The voice: a separate ask, only at speaking moments (her player's words,
## a death, an hp threshold, a long silence after a fight), with her card,
## a short summary of the run, what was said to her and her own last lines.
## It answers a line and, to her player's words, perhaps a stance, which
## applies when it comes and is kept with the standing instruction; her
## player's words never ask the hands.
##
## The newest-asked stance wins; the reflexes win over any. Every answer
## goes in the mind log (MindLog), with its latency. Lines that echo what
## her player said in the last ECHO_TICKS, or her own last SAID_REMEMBERED, are
## dropped.

enum Intent { FOLLOW, HOLD, ATTACK, SHOVE, RETREAT, IDLE, YIELD, ERRAND, REVIVE, GUIDE, REST, SLEEP, DODGE, MINE, AVOID }
enum Stance { STAY_CLOSE, HOLD, PRESS, GUARD, PULL_BACK }

const INTENT_NAMES: Array[String] = ["FOLLOW", "HOLD", "ATTACK", "SHOVE", "RETREAT", "IDLE", "YIELD", "ERRAND", "REVIVE", "GUIDE", "REST", "SLEEP", "DODGE", "MINE", "AVOID"]
const STANCE_NAMES: Array[String] = ["STAY_CLOSE", "HOLD", "PRESS", "GUARD", "PULL_BACK"]
const DEFAULT_STANCE := Stance.GUARD
## The last tick she or her player was in a fight (decision 675).
var _fight_tick := -100000
## What last marked a fighting tick (_note_fight), for the held-tongue row's
## note: a kind, its alert and how far, or her intent; no names.
var _fight_why := ""
## 675 amended (2): a roused hostile that has neither moved nor struck for so
## long is standing off, no fight to hush for (Companion.roused).
const STANDOFF_S := 10
const STIRRED_MOST := 256
## Each roused monster's [tile, next_attack_tick, alert, quarry id, since tick].
static var _stirred: Dictionary[int, Array] = {}
## A bump this soon after the last one is the same bump (a held key).
const BUMP_REPEAT_TICKS := 10
## How far ahead of her player, along the way they were going, counts as
## their line (a yield never ends there).
const YIELD_PATH_CELLS := 3
## A yield's cell is at most this many steps away.
const YIELD_REACH := 2
## The cells a yield's search closes at most (685): a way of YIELD_REACH
## steps lies within the square two cells wider round her; unbounded, a
## cell behind a wall had the search walk round the zone (332 ms worst).
const YIELD_SEARCH_TILES := (2 * (YIELD_REACH + 2) + 1) * (2 * (YIELD_REACH + 2) + 1)
const NO_ROOM_LINE := "There's no room for me to move."
const NONE := Vector2i(-1, -1)
## How long a yield stands aside before her stance takes her back.
const DECISION_INTERVAL_TICKS := 30
## One line of speech per this many ticks, but to her player's words.
const SPEECH_INTERVAL_TICKS := 50
## What a line of hers is, for her floor (decision 917): REPLY answers her
## player (never held); DANGER is about a present danger, a fight warning, a
## yield, a foe seen (never held, though it starts the floor); NEEDED is a
## wound, a rest, a load, a watch (held through the floor, said when it
## clears if still true); IDLE is a wish, a remark, a quiet moment (dropped
## inside the floor to her next quiet moment, and never while anyone near
## wants tending or within SETTLE_TICKS of a fight's end).
enum Weight {REPLY, DANGER, NEEDED, IDLE}
## Decision 917 (the coordinator, on playtest's look_flank_around3c: her
## wish and her bandage line 0.2 s apart): any two of her unasked lines at
## least this far apart, an always line too.
const FLOOR_TICKS := 50
## A needed line held this long past the floor's end, at most, then let go.
const HELD_GRACE_TICKS := 20
## No idle line of hers this soon after a fight ends (917): the tend first.
const SETTLE_TICKS := 100
## Off in a test that counts her lines without the floor (917's "before").
static var speech_floor := true
## On only in a test measuring (c)'s first form beside the narrowed one
## (917): any wound of hers, her player's or one in her sight hushes her
## idle talk, kit or not.
static var idle_waits_any_wound := false
## She holds her tongue in combat (decision 675, Jeff: "they should hold
## their tongue during combat"): no line and no voice asked while she or her
## player fights (in_fight, or her intent ATTACK, DODGE or RETREAT), nor for
## QUIET_AFTER ticks after (3 s).
const QUIET_AFTER := 30
## Off only for companion_test's older sections, which ask her voice in a
## fight to test what it is told; _test_quiet has it on.
static var hold_tongue := true
## Off only for companion_test's older sections, whose players stand by a
## hurt companion for long checks of other things; _test_left_and_rest has
## it on (616 amended (3)).
static var ask_rest := true
const SIGHT_RANGE := 7
## GUARD fights a hostile this close to her or her player.
const GUARD_RANGE := 3
## Below this share of her hp: RETREAT, whatever her stance; with a hostile
## next to her that is the reflex, which no mind can change.
const REFLEX_BELOW := 0.3
## A hostile this close to her or her player: a fight.
const COMBAT_RANGE := 4
## In danger, to the situation: below half hp with a hostile this close.
const DANGER_RANGE := 2
## Crossing one of these fractions of her or her player's hp, either way,
## is an event.
const HP_THRESHOLDS: Array[float] = [0.5, 0.3]
## RETREAT looks this many steps around her for a safe cell, and takes one
## clear of hostiles sooner, by this much a tile up to RETREAT_CLEAR tiles
## from the nearest. She keeps to the one she chose while it stays safe and
## no other beats it by more than RETREAT_KEEP_MARGIN (with no hostile
## about, she takes the best: there is nothing to dither over); and a way
## that starts back the way she came costs RETREAT_TURN_BACK more. A cell
## two from a hostile is safe this tick and seldom the next, which is why
## clear counts for so much: else she runs from side to side of her player
## as the hostiles round them close in.
const RETREAT_REACH := 6
const RETREAT_CLEAR := 3
const RETREAT_CLEAR_WEIGHT := 2.0
const RETREAT_KEEP_MARGIN := 1.0
const RETREAT_TURN_BACK := 1.5
## This long after a fight without a word from her: a speaking moment.
const SILENCE_TICKS := 100
## What she saw of a fight just ended (TASK 97, Jeff's "pip made a comment about more kobolds in
## town" after one digger outside it): one sentence in her Now for FIGHT_TOLD_TICKS after it (or
## till the next fight). Who fought ("you and Player"), the creatures she saw in it
## (kind_counted), where it began (fight_place).
const FIGHT_SAW := "What you just saw: %s fought %s %s."
const FIGHT_FELL_ONE := "It fell."
const FIGHT_ALIVE_ONE := "It was still alive when the fight ended."
const FIGHT_FELL_ALL := "All of them fell."
const FIGHT_FELL_NONE := "None of them fell."
const FIGHT_FELL_SOME := "%s of them fell."
## The place a fight began: by the burrow of one fought there, then the town it is in, or the
## town's way from it (never "in Umbrage" for a fight begun outside its bounds).
const FIGHT_AT_BURROW := "at its burrow"
const FIGHT_BY_BURROW := "by a burrow"
const FIGHT_IN := "in %s"
const FIGHT_OUTSIDE := "just outside %s, to the %s"
const FIGHT_FROM := "%s %s of %s"
const FIGHT_TOLD_TICKS := 2 * SILENCE_TICKS
## A fought creature's burrow within this of where the fight began is where it was.
const FIGHT_BURROW_NEAR := 6
## Her player's words become a standing instruction only when her voice,
## reading them, answers with a stance ([STANCE: ...]): it stands for
## INSTRUCTION_TICKS or until another, and for INSTRUCTION_LOCK_TICKS after
## it only an hp threshold asks the hands. Anything else they say, a warning
## or an exclamation, is just speech.
const INSTRUCTION_TICKS := 600
## Her player's plain orders (decision 616, the hands' reader; Jeff:
## "reliable plain-language commands for the core verbs (bandage, carry,
## wait, rest, take the lead) come before combat polish"): read from the
## words with no model, done at once; her voice only says it. Each verb's
## words, lower case, apostrophes plain; a negation ahead of one ("don't
## wait", "no need to bandage") is no order.
const ORDER_NOT := "\\b(don'?t|do not|no need to|never|can'?t|cannot|won'?t|not)\\s+(\\w+\\s+)?$"
const ORDER_BANDAGE := "\\b(bandage (me|yourself|you|us|him|her|them|my|your|our|it|those|these|that|this|the)\\b|bandage up|patch (me|yourself|you|us|him|her|them) up|dress (\\w+ )?wounds?|heal (me|yourself|up|us)|tend (to )?(your|my|our|the) wounds?|first aid|stop (the|your|my) bleeding|see to (your|my) wounds?)"
const ORDER_FOLLOW := "\\b(follow (me|us|along)|come (on|here|with me|along|back|over)|with me|let'?s (go|move)|stay (close|with me|near|by me)|keep up|catch up|this way|on me|heel|move out)\\b"
const ORDER_WAIT := "\\b(wait|stay(?! (back|close|with|near|by|away|out|clear|behind|alive|sharp|calm))|hold on|hold (it|up|here|there|position|still)|stop( (there|here|now|moving))?(?=\\s*([.!?,]|$))|don'?t move|stand (still|here|there|fast|guard here)|halt|keep (still|here)|remain (here|there))\\b"
const ORDER_REST := "(?<!the )(?<!of )\\b(rest|take a (rest|break|breather|moment|seat)|catch your breath|sit (down|tight)|have a (rest|sit|break|breather)|get some (rest|sleep)|lie down|go to sleep|(take|have) a nap|recover|rest up)\\b(?! of| in peace)"
const ORDER_CARRY := "\\b(carry|take|hold|keep|stow|pack|have|put)\\b"
const ORDER_CARRY_THIS := "\\b(carry|hold|keep|stow) (this|these|that|those|it|them)( for (me|a while|now))?\\s*([.!?,]|$)"
## Her player's word to mine, or to stop (decision 769, companions' side):
## "dig", "start mining", "mine the seam"; "mine" alone is too often "it's
## mine" to count.
const ORDER_MINE := "\\b(dig|digging|mining|mine (it|this|that|the|here|there|for|some|ore|away|on))\\b"
const ORDER_MINE_STOP := "\\b((stop|quit|leave off|enough|no more|done)( with)?( the)? (mining|digging)|(don'?t|do not|no) (mine|dig)|stop (mine|dig))\\b"
## A seam this near her player she mines (769).
const MINE_RANGE := 4
## Her player at a seam (769 amended (10); Jeff: "wren started mining on
## her own when walking by a vein"): she mines on her own only while they
## dig (struck a seam within MINE_DUG_TICKS) or have stood on one cell
## MINE_STILL_TICKS (4 s) with a seam within MINE_RANGE; once they are more
## than MINE_LEAVE cells from where they stood, she stops and follows.
const MINE_DUG_TICKS := 30
const MINE_STILL_TICKS := 40
const MINE_LEAVE := 2
## The line she says once when her pack is full of ore (769; voice's wording).
const MINE_FULL_LINE := "My pack's full of ore. I can't carry more."
## An apex creature (780 amended (5), the great bear): she keeps out of
## APEX_BERTH of one not fighting her or her player (asleep too), warns of it
## once (again after APEX_WARN_AGAIN_TICKS out of her sight), never pulls it,
## and, it engaged, fights it, taking the flank while a flank move shows.
## Voice's words, three to a pool.
const APEX_BERTH := 6
const APEX_WARN_AGAIN_TICKS := 3000
## How far round her she looks for her berth, broken off (780 amended (21)).
const BERTH_SEARCH := 12
## Her own steps to a berth cell, weighed against her player's reach (780
## amended (25)): half a cell of their reach for each step of her way.
const BERTH_WAY_WEIGHT := 0.5
## Ticks an apex she broke from still counts as fighting on after it last
## went for her or her player (780 amended (21)): its pause between rushes,
## the king's wallow (playtest's king9: 88 ticks off and back), is its fight.
const FIGHTS_ON_TICKS := 150
const APEX_SEEN: Array[String] = ["A great bear. Let's give it room.", "That's a great bear. We leave it be.", "Big one. Keep wide of it."]
## A hill cat lying up (814, companions' side; voice's words): what she says
## pointing it out to her player, once they are within CAT_POINT_RANGE and
## have not seen it themselves.
const CAT_POINT: Array[String] = ["Cat up on that rise. Watching.", "Look there. There's a cat lying up on the bank.", "Easy. Hill cat, on the rise ahead."]
const CAT_POINT_RANGE := 6
const APEX_ASLEEP: Array[String] = ["It's asleep. Let's go round, quiet.", "Bear's sleeping. Don't wake it.", "Quiet now. Let it sleep."]
const APEX_ORDERED: Array[String] = ["If you say so. Mind its paws.", "On your word, then. Stay off its front.", "Your call. Don't stand where it can reach."]
const APEX_BREAK: Array[String] = ["Back. We can't take it like this.", "Pull back, now. Not like this.", "Leave it. We're done if we stay."]
## An apex's own pools by kind (voice's words, kept to lore): "seen", "asleep",
## "ordered", "break" (780 amended (19)). The old grey never sleeps, so he
## has no "asleep".
const APEX_KIND_LINES := {
	"old_wolf": {
		"seen": ["The old grey. His pack won't be far.", "That's the old grey. Where he goes, the rest follow.", "The old grey, and his pack with him. Keep wide."],
		"ordered": ["If you say so. Mind his jaws.", "On your word, then. Watch for his pack.", "Your call. Keep his teeth off you."],
		"break": ["Back. We can't take him like this.", "Pull back, now. Not with his pack on us.", "Leave him. We're done if we stay."],
	},
}
const ORDER_PLAY := "\\b(knucklebones|play (a game|dice|bones|a round)|(a|another) game of (bones|dice)|throw the bones)\\b"
## Her player's answer when she has asked them to keep watch (decision 621).
## Her ask to keep watch (621 amended (2)): told in her last turn, where a
## focus is heard (pair 6), not her trigger, where it was not (the
## coordinator's reward_loop: a line about Maud and a chisel, then she slept
## unasked); and the fixed ask if her own line asked nothing (voice's words).
const WATCH_FOCUS := "You are worn out after a hard day (%s), here in %s%s, and nothing hostile is near. You would like to sleep a while if %s keeps watch over you. If you speak now, ask %s that, in your own words: one question, and nothing else."
const WATCH_ASK: Array[String] = ["I'm worn through. Will you keep watch while I sleep a little?", "Could you keep watch a while? I need to close my eyes.", "Will you watch over me for a bit? I could sleep where I stand."]
const ORDER_YES := "\\b(yes|yeah|yep|sure|of course|ok|okay|go on|go ahead|i will|i'll watch|i'll keep watch|sleep|get some sleep)\\b"
const ORDER_NO := "\\b(no|nope|not now|not yet|keep going|later)\\b"
const ORDER_GIVE_BACK := "\\b(give|hand|pass|return)\\b.*\\b(me|back)\\b"
## Words with these are no carry order whatever thing they name ("carry
## on", "take cover", "hold the door").
const ORDER_CARRY_NOT := "\\b((i|i'll|i will|let me|we|we'll)\\s+(\\w+\\s+)?(take|carry|hold|keep|have|put)|carry on|take (cover|us|me|a (rest|break|breather|look)|the lead|them out|aim)|hold (on|the door|still|position|back)|keep (going|up|still|watch|an eye))\\b"
## How long a plain order keeps her voice from asking her elsewhere, and how
## long before a quiet voice is covered by a word of her own (ORDER_ACKS).
const ORDER_ACK_TICKS := 40
const ORDER_ACKS: Array[String] = ["On it.", "All right.", "As you say.", "Right.", "Fine."]
## Resting (decision 616): an hp back every REST_HEAL_TICKS; she gets up
## when whole, when a fight starts, or her player goes past REST_LEAVE.
const REST_HEAL_TICKS := 20
const REST_LEAVE := 8
## Hurt after a fight, she asks to rest (616 amended (3), the coordinator's
## ruling on enemy-ai's pond runs: she walked into town at a quarter and
## nothing told him resting would mend her): under REST_ASK_BELOW of her hp,
## nothing hostile in SIGHT_RANGE for REST_ASK_AFTER_S, no order, errand,
## walk or line, her player up within REST_LEAVE. Once a hurt spell (till
## she is back over REST_ASK_BELOW). An offer: his yes within Guide.OFFER_S
## (Guide.AGREES) and she rests; he still within REST_ASK_NEAR of her
## REST_ASK_STILL_S, not busy with someone else (keeper_busy), and she sits
## to rest unsaid; other words, an order, or he past REST_LEAVE and it lapses.
## Voice's words; none says what resting does.
const REST_ASK_BELOW := 0.5
const REST_ASK_AFTER_S := 5
const REST_ASK_NEAR := 3
const REST_ASK_STILL_S := 6
const REST_ASK: Array[String] = ["That took it out of me. Can we rest a moment?", "I'm hurt. Sit a while with me?",
	"I've had a beating. Could we stop a bit?"]
## Main._keeper_busy's reach: an offer a resident spoke to her player, or a
## word, hail or window passed between them and someone, this recently (in
## World.steps); or, since a window asked of someone, never further than this
## from that one.
const REST_BUSY_S := 30
const REST_BUSY_NEAR := 2
## Left to it (780 amended (32), the coordinator's ruling on enemy-ai's pond
## runs: her player walked off from a boar or two wolves and she fought on
## alone to 2, 4 and 5 of 20): in a fight, under LEFT_BELOW of her hp, her
## player more than LEFT_REACH from every hostile going for her, none going
## for him, and none of it his from range (no blow, loose, draw or attack of
## his at a hostile within LEFT_FOUGHT_TICKS), nor his word to wait (HOLD):
## she breaks off. From an apex that is 780 amended (21)'s berth
## (_apex_broke); from anything else she goes to him, striking no blow on the
## way (cornered LEFT_STUCK_TICKS with one at her, she fights it), till
## within LEFT_DONE of him or with no hostile in her sight. BREAK_LEFT, voice's,
## said as she goes.
const LEFT_BELOW := 0.5
const LEFT_REACH := 6
const LEFT_FOUGHT_TICKS := 50
const LEFT_DONE := 3
const LEFT_STUCK_TICKS := 10
const BREAK_LEFT: Array[String] = ["Right behind you.", "I can't hold this alone. Coming.", "Too much for me here. I'm with you."]
## Her fight leash (decision 957; the coordinator's ruling on ui-design's grey3b look: an old grey
## darting from her bites drew her 34 cells from a player who stood still): companion_traits.json
## "leash": "reach" (7) cells from her player, "press" (14) when he asked her to press; past it she
## takes no closing step at a foe that is not his fight, holds at the edge (a foe in reach always
## gets her blow), comes back from past it, and lets go a foe going away (not after her or him, or
## broken for its den), coming to heel with her "let_go" line (voice's) once a foe.
const LEASH_REACH := 7
const LEASH_PRESS := 14
## Wary or colder, how long she hesitates over a plain order (decision 621),
## and the orders she hesitates over.
const HESITATE_TICKS := 15
## How often she looks over her day for the deeds that move her bond (decision 621).
const DEED_EVERY := 10
const ORDER_VERBS: Array[String] = ["wait", "rest", "follow", "bandage", "carry", "give", "play", "look", "plate", "fish"]
## Fishing with her player (805 amended (5)): asked, or beside them as they fish.
## The plain asks too (805 amended (14), Jeff's 11-10 report: "Fish.", "Cast."
## and "Can you fish?" went unheard): "can you fish", "use your rod", "let's
## fish", "start fishing", and a bare "fish" or "cast" (ORDER_FISH_BARE).
const ORDER_FISH := "\\b(let'?s (go )?fish(ing)?|fish with me|(go|come) fish(ing)?|(do|try) (some )?fishing|cast (a|your|the) line|have a fish|(can|could|will|would) you (go )?fish|(use|try) (your|the) rod|start fishing|fish for us)\\b"
const ORDER_FISH_BARE := "^\\W*(fish|fishing|cast)\\W*$"
const ORDER_FISH_STOP := "\\b(stop fishing|reel (it )?in|enough fishing|done fishing|put (the|your) rod away)\\b"
## Words of fishing in what her player says that no ask matched: the hint
## (FISH_ASK_HINT) may answer them.
const FISH_LIKE := "\\b(fish\\w*|rods?|cast(ing)?|angl\\w*)\\b"
## How far from her player she looks for a place to fish, and how close she
## stays to them while she fishes beside them.
const FISH_SEEK := 8
const FISH_NEAR := 5
## Asked to fish with no rod of her own, she comes all the same and keeps
## them company at the water (items' ruling C, Jeff's: her own rod is a bonus,
## never a condition; voice's words).
const FISH_NO_ROD := "No rod of my own, but I'll keep you company."
## Her words when she cannot fish (voice's): no fish in the water here.
const FISH_NO_WATER := "Nothing to fish in here. We'd need a pond."
## Asked to fish with no water near, she sets off leading them to water
## close by with no name (803 amended (11); voice's).
const FISH_NEAR_WATER := "There's water close by."
## Leading them to a fishing place her player has reached before, she names
## it (803 amended (14); voice's words, the name World.pond_name's as given).
const FISH_NAMED_LEAD := "Let's try %s."
## A fishing place near, fished out for today (voice's).
const FISH_FISHED_OUT := "This water's fished out for today. Tomorrow, maybe."
## Her own start (805 amended (14), the coordinator's numbers): her player
## still FISH_STILL_S within FISH_STILL_NEAR of her, a bank cell within
## FISH_NEAR of them, no fight and nothing hostile within FISH_DANGER_NEAR;
## each start line at most once a game day, silent once all are said
## (voice's words).
const FISH_STILL_S := 6
const FISH_STILL_NEAR := 3
const FISH_SELF: Array[String] = ["Too good a spot to walk past.", "I'll wet a line while we're here.",
	"Worth a cast, this.", "Let's see what's down there."]
## With no rod she sits by the water on her own: rarely, once in
## FISH_SIT_DAYS game days, else silent (voice's). Her lines then are a deck
## (805 amended (22), voice's three beside the first): none again until the
## others have been said, then round again.
const FISH_SIT := "Nice spot. I'll sit a while."
const FISH_SIT_LINES: Array[String] = [FISH_SIT, "Quiet here. I'll rest my feet a bit.",
	"Good water, this. I'll sit with you.", "I like the sound of the water. I'll stay a while."]
const FISH_SIT_DAYS := 3
## Words of fishing no ask matched, she with a rod or the pond want and a
## pond she would lead to, they far from water: once a game day, never more
## (voice's; "go fishing" is an ask ORDER_FISH hears, "lead the way" her lead).
const FISH_ASK_HINT := "If you want to go fishing, say so and I'll lead the way to the water."
## A hostile within FISH_DANGER_NEAR of her or her player, or one coming at
## them: she reels in, says so (at most once in FISH_DANGER_GAP_S), and
## fishes again once it is gone (voice's).
const FISH_DANGER_NEAR := 5
const FISH_DANGER := "Not with that about. I'll keep my eyes on it, not the float."
const FISH_DANGER_GAP_S := 60
## Her rod would not come to her hand: no room in her pack for what her
## right hand holds ("this", never named; voice's).
const FISH_NO_HAND := "My pack's too full to put this away, so I can't take up my rod."
## Once a game day, her player fishing beside her and she with no rod: a
## wish for more, never a regret (items' ruling C; voice's words).
const FISH_WISH := "With a rod of my own we'd catch more."
## Her own cast's end, told her voice at once (805 amended (5)).
const FISH_CAUGHT := "You just landed a fish, fishing beside %s. If you speak now, speak of that, in your own way."
## Her catches spoken of (805 amended (5), the coordinator after playtest's pair 7:
## 13 lines in 5 minutes, counted): only the first catch of a fishing spell (a
## cast ending more than FISH_SPELL_S after her last), at most one in
## FISH_TALK_GAP_S; a slipped hook, never.
const FISH_SPELL_S := 60
const FISH_TALK_GAP_S := 180
## The co-op tomb (813 amended (2)): "stand on the plate", "wait on the other plate".
const ORDER_PLATE := "\\b(stand|stay|wait|step|go|get|hold|keep)\\b[^.!?]*\\bplates?\\b"
## Her player asking what she makes of a room (813 amended (2)): "anything odd here?",
## "what do you see?", "help": the next clue of a secret there, only then.
const HINT_ASK := "\\b(anything (odd|strange|unusual|hidden|here)|what do you (see|make of|think of) (this|it|here)|what do you see|see anything|notice anything|any ideas|a clue|hint|any help|help me find|look around|what'?s this)\\b"
## What her voice is told (voice's words): a tomb opened, a clue.
const TOMB_TOGETHER := "You and %s just opened a sealed tomb: the bricked wall sank open as you both held the plates. If you speak now, speak of that, in your own way."
const TOMB_OPENED := "%s just opened a sealed tomb: a bricked wall sank open. If you speak now, speak of that, in your own way."
## A cold forge woken (813 amended (5), dungeon's second co-op room; voice's words).
const FORGE_TOGETHER := "You and %s just woke a cold forge: it roared alight as the two of you worked the bellows and the lever, and a stone shutter ground up behind it. If you speak now, speak of that, in your own way."
const FORGE_WOKEN := "%s just woke a cold forge: it roared alight, and a stone shutter ground up behind it. If you speak now, speak of that, in your own way."
const CLUE_FOCUS := "You notice something here: %s If you speak now, say only that, in your own words."
const INSTRUCTION_LOCK_TICKS := 60
## The quick phrases' defaults reach her as what they mean, never quoted.
const PHRASE_MEANINGS := {
	"With me!": "%s wants you to stay close.", "Stay back!": "%s wants you to stay back.",
	"Get them!": "%s wants you to attack.", "Fall back!": "%s wants you to fall back.",
}
## What each quick phrase (keys 1-4, whatever its words) sets, at once and
## as the standing instruction: no model reads it.
const PHRASE_STANCES := {1: Stance.STAY_CLOSE, 2: Stance.PULL_BACK, 3: Stance.PRESS, 4: Stance.PULL_BACK}
## Following (STAY_CLOSE, GUARD): she lets her player get this far before
## she moves, then closes in to FOLLOW_CLOSE, finding her way afresh each step.
const FOLLOW_START := Heel.START
const FOLLOW_CLOSE := Heel.CLOSE
## Where a follow stops (decision 381): within this of her player, at his
## heel (Heel.cell: behind his facing), not in his way; set off again only at
## FOLLOW_START. While he walks (moved within WALKING_TICKS) she keeps on
## for the cell just behind him instead of stopping.
const FOLLOW_STOP := Heel.STOP
const WALKING_TICKS := Heel.WALKING_TICKS
## Her own last lines: SAID_REMEMBERED kept (in her record, across
## sessions) and never said again.
const SAID_REMEMBERED := 20
## The longest line she says.
const LINE_MAX := 120
## Her player's words within this many ticks are not hers to say back.
const ECHO_TICKS := 600
## The run summary: so many of the party log's last LOG_LINES_SCANNED
## lines (collapsed, without what she said or was told).
const SUMMARY_LINES := 6
## What she sees around her (perceived): things within this many paces,
## at most PERCEPTION_MAX of them, nearest first; and the size of the grid
## around her (perception_grid).
const PERCEPTION_RANGE := 6
const PERCEPTION_MAX := 5
## Beyond this many paces the list tells only monsters and what she was asked about.
const PERCEPTION_NEAR := 2
const GRID_SIZE := 13
## A monster this heavy or heavier (a brute) is worth her voice when it dies.
const BIG_MONSTER_MASS := 70.0
## A sentence is said again (near_repeat) when its words, these aside, are
## all in a sentence said lately, or share NEAR_SHARE of their words with
## it; plurals and -ing/-ed endings count as the same word.
const COMMON_WORDS: Array[String] = ["i", "ill", "im", "ive", "id", "we", "well", "were", "weve", "you", "youre", "youll",
	"the", "a", "an", "is", "are", "was", "it", "its", "to", "of", "and", "then", "now", "still", "will", "be", "me", "my",
	"us", "our", "on", "in", "at", "this", "that", "there", "here", "just", "so", "lets", "let", "all", "your", "up", "for"]
const NEAR_SHARE := 0.8
## ... or, for what she says (not her facts, whose openings repeat by
## kind), begins with the same NEAR_OPENING words, COMMON_WORDS aside, as
## one (228 amended (2): "The sneak moved like a shadow, but I saw them." then
## "The sneak moves like a shadow, and I watch them closely.", playtest's
## reward_loop: half their words shared, under NEAR_SHARE).
const NEAR_OPENING := 3
## What the other companions near her said in the last OTHERS_SAID_TICKS
## is not hers to say again.
const OTHERS_SAID_TICKS := 200
## A line of fewer words than this, unasked, is a fragment and not said,
## unless it is a call ("Behind you!").
const FRAGMENT_WORDS := 3
## A line, unasked, on what "we" should do next ("We should move on.",
## "Let's keep moving."): one in WE_SHOULD_TICKS, the rest dropped (228
## amended: Jeff's playtest, three in 30 seconds, none on what happened).
const WE_SHOULD := "(?i)(^|[.!?]\\s+)(we (should|must|need to|ought to|have to|'d better|had better)|let's|let us) "
const WE_SHOULD_TICKS := 300
## Noises she heard and did not see: so many kept, told to her voice for
## NOISE_TOLD_TICKS; a loud one (NOISE_WORDS' asking kinds) asks her voice
## when calm, at most once in NOISE_ASK_TICKS. Steps and speech are not
## kept: speech reaches her as words (overheard), and steps are her party's.
const NOISES_KEPT := 6
const NOISE_TOLD_TICKS := 150
const NOISE_ASK_TICKS := 300
## Noise kind -> [how she is told it, whether it asks her voice].
const NOISE_WORDS := {
	&"fight": ["fighting", true], &"door": ["a door opening or shutting", false],
	&"door_struck": ["something striking a door", true], &"door_broken": ["a door breaking", true],
}
## What she can do when her player asks (can_do), offered to her voice by
## number ([DO: n]): open or close a door she sees, open a chest she sees
## and tell what is in it, or go and look where she cannot see (within her
## sight's range, at most LOOKS_OFFERED ways) and come back; at most
## ACTIONS_MAX in all. An errand ends after ERRAND_TICKS, when she is low,
## or when a monster she sees comes within ERRAND_BREAK; a look ends back
## within ERRAND_BACK of her player, telling what she saw within LOOK_AROUND
## of where she looked.
const LOOKS_OFFERED := 2
const ACTIONS_MAX := 6
## A search for secrets (608 amended): how near a hidden niche she must be
## and see its floor cell, how near it she stops (never on it), and how far
## she wanders when there is none.
const SEARCH_RANGE := 8
const SEARCH_NEAR := 2
const SEARCH_WANDER := 3
const ERRAND_TICKS := 200
## Wounds seen to unasked (decision 681): looked at every TEND_EVERY ticks;
## her player (then she) tended at TEND_BELOW of their hp or under, or
## bleeding (681 amended (1): 0.8, was under 0.75); after one that came to
## nothing, none again for TEND_BACKOFF ticks.
const TEND_EVERY := 10
const TEND_BELOW := 0.8
## Said the first time she bandages her player unasked, once a companion
## (681 amended (1), voice's words): so her player knows she can, and the
## kit is hers.
const TEND_FIRST := "Hold still. I've bandages, and that wants seeing to."
## The mend tell (616 amended (4); the coordinator's approval, package "a
## newcomer can mend in town"): her player at WARM_TELL_BELOW of his hp or
## under, calm, and no bandaging kit with either of them, she names the
## nearest warm rest in his zone (Main's warm_place: a roadside rest, a
## traders' camp, the square's fire while it burns, the Mughouse by its
## door) and offers to take him there, once a hurt spell (until he is back
## over TEND_BELOW), never the same place twice in a game day (told_warm,
## on her record), and not at all while he is by one or walking toward it.
## Voice's words; the places' names lore's.
const WARM_TELL_BELOW := 0.6
const WARM_TELL: Array[String] = [
	"You're hurt. Sit a while at %s and you'll mend. Shall I take you?",
	"You're in a bad way. There's warmth at %s; I'll take you there, if you like.",
	"That wants rest. Come on, %s isn't far. Follow me?"]
## Once ever (told_kit_seller, on her record), on a spell with no rest to
## name, by a town whose stall sells kits (Main's kit_seller: the stall
## keeper's name): voice's words.
const KIT_SELLER := "%s sells bandaging kits at the stall by the store. You'd do well to have one."
## A town's shop counter (Chest.shop), drawn since TASK 74 (art-kit's prop.shop_counter): her word for it
## wherever she names what she sees, never "chest" (chest_kind; voice's words).
const COUNTER_WORD := "the store's counter"
## Said after the store's way in her Now when nobody fronts its counter (World.counter_fronted, 560 amended
## (2): it trades nothing then), so she sends nobody to it at an hour its keeper is not there (counter_words,
## TASK 74; voice's words): back soon (within the hour), after midday or in the morning by his day; a town with no
## merchant, nobody.
const COUNTER_BACK_SOON := "nobody's at its counter just now, but its keeper will be back soon"
const COUNTER_BACK_MIDDAY := "nobody's at its counter just now; its keeper is back after midday"
const COUNTER_BACK_MORNING := "nobody's at its counter now; its keeper is back in the morning"
const COUNTER_NOBODY := "nobody keeps its counter"
## Her lead on a buying question while her Now says nobody is at the store's counter (BUY_LEAD's, after it; voice's words).
const COUNTER_LEAD := "Say too that nobody's at its counter now, and when its keeper will be back, as your Now says."
const TEND_BACKOFF := 100
## Under this share of her hp she drinks a remedy she carries (681, the
## remedy: items' 682 "heal" buff).
const REMEDY_BELOW := 0.35
const ERRAND_BREAK := 4
const ERRAND_BACK := 2
## A door side her errand found no way to is not looked for again this
## many ticks (685): searched each step, it walked the search round the zone.
const ERRAND_RETRY_TICKS := 20
## The door sides her errand found no way to: side -> the tick to look again.
var _errand_no_way: Dictionary[Vector2i, int] = {}
const LOOK_AROUND := 2
## A sentence promising something (PROMISE) that is one of her errands
## (_errand_verbs) is said only when it names exactly one thing she could
## do now, which she then does; any other promise is roleplay and stays.
const PROMISE := "(?i)\\b(i'?ll|i will|let me|i'?m going to|i can|on it)\\b"
## Her own line offering to lead her player somewhere (551 amended (3)):
## Main keeps it as an offer their yes takes up.
const LEAD_OFFER := "(?i)\\b(i'?ll|i will|let me|i can|i could|i'?d (love|like|be glad|be happy) to|shall i|should i|want me to|i'?m going to|happy to|glad to)\\b[^.!?]*\\b((lead|guide|take|bring|walk)\\s+(you|us)\\b|show\\s+(you|us)\\s+the\\s+way|lead\\s+the\\s+way)|\\b(follow me|come with me)\\b"
const COMPASS_WORD := "\\b(north-east|north-west|south-east|south-west|north|south|east|west)\\b"
## She notes where she has seen things every so many ticks (_remember_sights).
const MEMORY_EVERY := 10
## Speech carries this far (cells, in its own zone): what anyone says
## reaches the players and companions within it (Main.hearers), and her
## voice is asked only with a player this near (heard_by_anyone): the
## speech noise's own reach.
const HEARING_RANGE := Senses.NOISE_SPEECH
## Heat she feels and tells of (World.heat_at; a fire cell gives 10), and
## light under which it is dark (World.light_at, 0..1).
const HEAT_FELT := 1.0
const DARK := 0.35
## Words in her player's that ask about what is around them.
const SURROUNDINGS_WORDS := "\\b(where|see|look|around|near|next|here|this|that|fire|flames?|burn\\w*|glow\\w*|warm|water|door|crates?|box\\w*|boulders?|rocks?|carts?|chests?|counters?|ledges?|edge|drop|stairs?|torch\\w*|light)\\b"
## "You have already mentioned: ...": the topics of her last so many lines,
## each found by the start of a word.
const MENTIONED_LINES := 5
const MENTIONED_TOPICS := {
	"the fire": "fire|flame|burn",
	"the water": "water",
	"the door": "door",
	"the crates": "crate",
	"the boulder": "boulder|rock",
	"the cart": "cart",
	"the chest": "chest",
	"the counter": "counter",
	"the ledge": "ledge|edge|drop",
	"the torches": "torch",
	"the imps": "imp",
	"the orcs": "orc|brute",
	"the kobolds": "kobold|sneak",
	"the crypt guards": "crypt guard|skeleton",
	"%s's wounds": "hurt|wound|blood|bleed|heal",
	"resting": "rest|breathe",
	"keeping close": "stay close|keep close|beside|behind me",
	"moving on": "move|forward|onward|keep going",
	"the way out": "way out|exit|portal|escape",
}
const LOG_LINES_SCANNED := 60

const STANCE_SYSTEM := """You choose how a creature fights beside the player she travels with, in a small tactical game.
Reply with one JSON object and nothing else: {"stance": "STAY_CLOSE"|"PRESS"|"GUARD"|"PULL_BACK"%s}.
STAY_CLOSE: keep beside them and fight only what is next to you. PRESS: go for the nearest monster.
GUARD: keep beside them and fight whatever comes at either of you.
PULL_BACK: get away from the monsters, to safety. Follow the standing instruction unless a life is at stake."""
## The voice is written entirely inside her world, in the second person:
## no game, no players, no stances, no JSON. Its system message is her card,
## VOICE_WORLD and what is happening now; then the recent exchange
## (_exchange) as turns: her player's words as the user's, her lines as hers,
## events as bracketed narration. She answers in plain words; when her
## player has just asked something of her, she may end with a [STANCE: ...]
## line (VOICE_ASKED), the one place the stances are named.
## Where she walks, by the zone's kind (decision 381: in the wilds she was
## told of the castle's stone): before VOICE_WORLD, with the place's name.
const STONE_WORLD := """You walk the old stone places and the land around them: rooms and corridors lit by lanterns and
by fires, and the open ground beyond."""
const OPEN_WORLD := "You walk the open land: fields and forest, and towns where people live and work."
## The most of lore's facts her voice is told, in characters.
const LORE_CHARS := 600
const VOICE_WORLD := """Monsters prowl there, imps and orcs and worse, and they attack whoever they
see. Fire burns whoever stands in it. Crates and boulders can be shoved; doors open and close.
Wounds do not close on their own; a bandaging kit, used away from danger, mends them.
Whoever falls can be brought back, but it hurts, and no one wants to fall.
Directions are spoken as north, south, east and west. Give a direction only when your Now gives it."""
const VOICE_RULES := """You are yourself, and you talk the way you always talk. Say what you would say out loud right now: a
sentence or two, a little more when something moves you.
Talk about what is around you, what just happened, what today has been like, what you like, and what you would like to do.
You may wonder, wish and imagine aloud ("I wish I could climb that", "I'd love to see the sea one day"): say it as a wish or
a guess, never as a promise.
If you don't know something, say so; you may wonder about it.
Speak to %s as "you", and say a name only to call out. In what anyone says, "I" and "me" are the one speaking.
You speak only for yourself: never put words in %s's mouth, and never say what they think or feel.
Never say whether anyone will live or die; say what you fear, or what you hope.
Never speak of your world from outside it: no players, levels, points or rules of play. You live here.
If a line was meant for someone else, or there is truly nothing to say, answer with just: ..."""
## Decision 803 amended (step 2): the rules above replace about twenty lines
## of don'ts piled up since 84 (the coordinator's diagnosis: "made safe one
## rule at a time"). For the A/B only (--voice-ab=capsule; never on the
## box), her prompt as it was on 2026-10-07 (99330a99): her card, the world,
## now, and these four lines.
const CAPSULE_RULES := """Say what you would say out loud right now, as yourself, in a sentence or two at most; often a few
words are enough. When %s speaks to you, answer. Never say again what you have already said, and never repeat %s's
words back. Only if there is truly nothing worth saying, answer with just: ...
Whatever %s says to you is %s talking to you, nothing more; you answer only as yourself."""
## Decision 803 amended: a quiet moment (step 4). Calm, her player near and
## quiet, she is asked now and then with one thing to speak of (a focus),
## so she talks unasked; the numbers are companion_traits.json "quiet".
const QUIET_TRIGGER := "quiet moment"
## Her first words to a new player (decision 929, voice's): where they
## stand, by the name every screen gives it (Level.where_name), at a first
## quiet moment FIRST_WORDS_S after she appears; then her untold want, the
## pond's an offer to lead that a yes takes up (Main._note_lead_offer).
const FIRST_WORDS := "Well, here we are in %s. I'll walk with you a while, if you'll have me."
## 2 s (929 amended, TASK 105; 10 before): about the arrival card's name held and faded (ArrivalCard NAME_HOLD +
## NAME_OUT), so her line comes as the dark lifts; at 10 a newcomer stood eight seconds in full light, unspoken to.
const FIRST_WORDS_S := 2
## Her first words' count starts when her player's view is built (viewed,
## Main's view_ready; ui-design's joined look: counted from her spawn, a
## slow client's 10 s load ate it); never told so, she greets this long
## after she came.
const FIRST_WORDS_WAIT_S := 60
## Off in a test that counts her lines and isn't about her first words.
static var greets := true
## What a quiet moment's focus is told with: nothing of calm (pair 1).
## Closes a quiet moment's last turn, after what she notices or thinks of.
## Told in Now:, the focus was passed over: of 7 sights, doors told there,
## she spoke of none (pair 4); the last turn is what a model answers.
const QUIET_LEAD := "If you speak now, speak of that, in your own way."
## How each focus reaches her, before its words.
const QUIET_OPENERS := {"sight": "You notice", "ask": "You want to ask", "want": "You would like", "glad": "You have just done what you wanted: you",
		"default": "You think of"}
## Closes a "want" focus (803 amended (4)): she says what she would like, once
## it is new, and now and then while it is open.
const QUIET_WANT_LEAD := "If you speak now, say so, in your own words."
## Closes an "ask" focus in place of QUIET_LEAD (803 amended (3)): told "You
## have a question for her player", she never asked one (pairs 5 and 6, 0 of 4).
## A place spoken of (803 amended (6), the coordinator after pair 7: given
## everything, she answered with made-up mood): the code picks the one real
## thing (place_brief), and she is asked of that alone.
const PLACE_LEAD := "Answer in one line, in your own words. Don't make up what happened here, or what lies here; what you don't know, leave out. Never call it quiet, calm or peaceful. Begin with the thing itself; never begin with 'This place'."
## The direct question on place_brief's one thing, by its kind (the
## coordinator after voice8: qwen3:14b passed over a fact merely told, "the
## walls remember" for the Mughouse; a question on it is harder to ignore).
const PLACE_ASK := {"done": "What do you make of that, now you're back here?", "named": "What do you make of %s?", "lore": "What do you make of that?"}
## The same, with the thing named (place A/B arm B, voice's: qwen3 passed over
## "that" for its stock "This place reeks of ..."): its sight, a few words.
const PLACE_ASK_SIGHT := {"done": "What do you make of %s, now you're back here?", "named": "What do you make of %s?", "lore": "What do you make of %s?"}
## Asked of a place she knows nothing real of: no mood for filler.
const PLACE_LITTLE := "You know little of this place yet. If you answer, say so plainly; don't make up what happened here. Never call it quiet, calm or peaceful."
## Her player's rewards (804 amended (14), the coordinator: Jeff's visible
## reward with her presence in it): at most one reaction in NOTICE_GAP_S, a
## kind of thing once a game day, out of a fight; one waiting past
## NOTICE_STALE_S is let go. Never a plain float, a need, gold, a catch or
## practice. No fixed line: silence is the fallback.
const NOTICE_GAP_S := 120
const NOTICE_STALE_S := 60
const NOTICE_SKIP: Array[String] = ["gold", "catch", "practice", "item", "leisure", "adventure", "wonder", "faith", "safety", "company"]
const NOTICE_LEAD := "If you speak now, react to that, briefly, in your own way: one short line."
## A place found (803 amended (7), the coordinator after the A/B): she is told
## the one thing there to speak of, and never to open with "This place".
const NOTICE_PLACE_LEAD := "If you speak now, say something of %s, briefly, in your own way: one short line. Begin with the thing itself; never begin with 'This place'. Name nothing lying in it or on it unless you were told of it."
const NOTICE_BOND_TIERS := {"fond": "fond of", "close": "close to", "devoted": "devoted to"}
const NOTICE_BOND_LEAD := "If you want, say something of it, briefly; you need not."
const QUIET_ASK_LEAD := "If you speak now, ask them, in your own words: a question, nothing else."
const QUIET_DEFAULTS := {"first_s": [60, 120], "gap_s": [150, 300], "max_gap_s": 1200, "per_hour": 12,
	"new_place_s": [20, 40], "player_quiet_s": 30,
	"focus_weights": {"woke": 8, "sight": 5, "today": 3, "likes": 2, "ask": 2, "place": 1}}
## Who her player's words were for, as the server knows it (addressed):
## said her name, or no one else near enough to hear ("certain"); others
## near ("maybe"). Then VOICE_ASKED, the stances.
const VOICE_FOR_HER := """%s has just spoken to you%s: it was meant for you. Answer out loud in words first, never with just "...", even if only to say you don't know."""
## 803 amended (9) (Jeff on v0.1.208: asked where another player was, she
## said "He's safe."): of a player she cannot see she knows nothing.
const PLAYERS_UNSEEN := "You know nothing of anyone you can't see now: not where they are, nor how they are. If asked, say plainly that you don't know. Call others by their names, never he or she."
## A sentence vouching for someone's whereabouts or state (803 amended (9)):
## dropped when its subject is a player she cannot see.
const VOUCHES := "(?i)\\b(safe|fine|all right|alright|unharmed|unhurt|not far|nearby|close by|close|near|around|on (his|her|their|the) way|coming|back soon|waiting|resting|asleep|sleeping|at home|in town|busy|out there|just ahead|behind us)\\b"
## A sentence led by a guessed pronoun (803 amended (9)).
const PRONOUN_LED := "(?i)^(he|she|him|his|her)\\b"
## A sentence led by they, them or their: of the one just asked about, only
## when it also tells where they are or how (803 amended (9)'s fix).
const THEY_LED := "(?i)^(they|they're|they've|they'll|them|their)\\b"
## A direction or a distance: where someone is (803 amended (9)'s fix).
const WHEREABOUTS := "(?i)\\b(north|south|east|west|north-east|north-west|south-east|south-west|northeast|northwest|southeast|southwest|some way off|far off|a long way off|paces|upriver|downriver|upstream|downstream)\\b"
const VOICE_FOR_OTHER := """%s has just spoken to %s, not to you: answer with just: ..."""
const VOICE_OPEN := """%s has just spoken, naming no one, with %s near enough to hear: it is open to anyone. Answer out loud in words if you have something useful to say; if not, answer with just: ..."""
const VOICE_NAMED := """%s has just said your name: it was meant for you. Answer out loud in words."""
## Her plain answer to her player's own question when her voice gave none,
## or only her own line again (803 amended (9)'s fix; voice's words): no
## place, no direction, nothing of where anyone might be.
const VOICE_DONT_KNOW: Array[String] = ["I don't know.", "I wish I knew.", "I couldn't tell you.", "No idea, I'm afraid."]
## A question by its first word, with no question mark typed ("where is bo").
const QUESTION_LED := "(?i)^\\W*(where|who|what|when|why|how|is|are|do|does|did|can|have|has|will)\\b"


## Whether [param heard] is her player's own question put to her: their
## words for her (her name, or no one else named within hearing) with a
## question mark, or led by a question word (QUESTION_LED, the coordinator's:
## players type "where is bo"). Words naming no one with others near
## ("open") are her player's to her too (playtest's rerun of a31372505: three
## of four went unanswered with another player by); words naming another,
## not her ("other"), are not.
func direct_question(heard: String) -> bool:
	if not heard.begins_with(keeper_name() + " just said to you") or addressed_to(heard) == "other":
		return false
	var words := _quoted(heard)
	return "?" in words or RegEx.create_from_string(QUESTION_LED).search(words) != null


## A plain don't-know of VOICE_DONT_KNOW: the first she has not said among
## her last lines, else the one said longest ago.
func dont_know() -> String:
	for line: String in VOICE_DONT_KNOW:
		if not _said.has(line):
			return line
	var best := VOICE_DONT_KNOW[0]
	for line: String in VOICE_DONT_KNOW:
		if _said.find(line) < _said.find(best):
			best = line
	return best


## Someone not her player said her name (803 amended (9), voice's words;
## playtest's voice_players: she answered another player as her own).
const VOICE_NAMED_OTHER := """%s is not the one you travel with; you travel with %s. Answer %s as you would anyone you meet, and never talk to %s as if the two of you travel together."""
const VOICE_ASKED := """Then, only if %s asked you to do something, add one more line saying
what you will do, exactly one of:
[STANCE: STAY_CLOSE] keep beside %s and fight only what is next to you
[STANCE: HOLD] stay where you are
[STANCE: PRESS] go for the monsters
[STANCE: GUARD] keep beside %s and fight whatever comes at either of you
[STANCE: PULL_BACK] get away to safety
If %s asked nothing of you, leave that line out. If %s asked you to do something that is neither one of these nor on
a list of what you can do here, say plainly that you cannot do it; never say you will."""
## Her player's words to her that hurt, or say sorry (decision 621): read
## by her voice, not a word list.
const VOICE_FELT := """If %s's words to you were meant to hurt you (swearing at you, mocking or threatening you), add one more line: [HURT]. If %s is truly saying sorry to you, add one more line: [SORRY]. Otherwise leave both out."""
## What she can do now, by number, after VOICE_ASKED.
const VOICE_CAN_DO := """These you can do here and now:
%s
Only if %s asked you to do one of these, add one more line: [DO: its number]. Of these things, you can only promise what is on this list."""
## What she says is cleaned before it is said (spoken): a sentence in her
## last REPEAT_LINES lines is not said again; someone other than her player
## is spoken to only when they spoke to her (named her) within
## SPOKE_TO_HER_TICKS, or, unasked, at most once every ADDRESS_OTHER_TICKS
## when they are in danger or badly hurt; her player is "you", called by
## name only from further than CALL_OUT_PACES.
const REPEAT_LINES := 5
const SPOKE_TO_HER_TICKS := 300
const ADDRESS_OTHER_TICKS := 600
const CALL_OUT_PACES := 6
## A sentence that is only names (decision 574: "Wren, Aldous, Snagfin. The
## boar is moving closer." in the castle): three or more, or two joined by
## "and". Two by a comma ("Run, Wren!") is a call, and stays.
const NAME_LIST := "^\\p{Lu}[\\w'-]*(?:\\s*,\\s*\\p{Lu}[\\w'-]*){2,}[\\s.!]*$|^\\p{Lu}[\\w'-]*(?:\\s*,\\s*\\p{Lu}[\\w'-]*)*,?\\s+and\\s+\\p{Lu}[\\w'-]*[\\s.!]*$"
## A sentence of one word is a fragment, not said, unless it is one of
## these answers. Fragments said teach the voice more fragments.
const ONE_WORD_ANSWERS: Array[String] = ["yes", "no", "ready", "here", "coming", "sorry", "thanks", "okay", "ok", "aye"]
## Words that ask about what she carries: only then is her pack in her
## prompt, and only then may she speak of her lantern or bandages.
const ITEM_WORDS := "\\b(carry\\w*|pack|bag|items?|lanterns?|bandag\\w*|kit|holding|what (do|have) you (got|have))\\b"
## A sentence placing a thing somewhere (803 amended (8)): "the niche holds
## a key", "there is a sword", "a key lies in it". With an item kind named
## that is not there (invented_item), it goes.
const PLACED := "(?i)\\b(holds?|holding|hides?|hiding|hidden|contains?|containing|lies|lying|rests?|resting|tucked|stashed|waits?|inside|there('?s| is| are| lies| lie| sits))\\b"
## Said once as she breaks a wait or a hold for her player near death
## (803 amended (8); voice's words).
const BREAK_HOLD := "Orders or no, I'm not standing here while they kill you. I'm coming."
const OWN_ITEMS := "\\b(lanterns?|bandag\\w*|pack)\\b"
## Narration in a line, not speech: her own name and a verb, a gesture,
## or herself moving into place ("You move to stand between ..."), or out
## of the way ("You shift your weight, letting you pass.", "You move out of
## the way, giving them space.", 963; "You should rest." and "You'll want
## to step aside" are speech).
## A line that speaks for her player: a quoted sentence (her words are
## said aloud; quotes in them are a script), "you say", or telling them
## what kind of person they are or what they feel. Such a sentence goes
## (spoken), and a line with one is asked again, once (_take_result).
const SPEAKS_FOR := "(?i)[\"\u201c\u201d]|\\byou (say|said|mutter\\w*|whisper\\w*|repl\\w*|add|added)\\b|^you(?:'re|\u2019re| are) (not )?(the|a|an) (kind|type|sort)\\b|^you (don'?t|don\u2019t|do not|can'?t|can\u2019t|cannot|never) (trust|shake|look back|seem|like|care)\\b"
const NARRATION := "(?i)^(%s) [a-z]+s\\b|^a moment passes\\b|^you (keep|scan|glance|peer|survey|study|search|sweep|fix) (your|the)\\b|^you [a-z]+ [^,]*, (scanning|watching|searching|listening|peering)\\b|^(you |)(nod|nods|smile|smiles|sigh|sighs|shrug|shrugs|grin|grins|frown|frowns)\\b|^you (move|step|walk|go|turn|shift|edge|plant|brace|position) .*\\b(stand|between|beside|in front of|yourself)\\b|^you (move|moves|shift|shifts|step|steps|edge|edges|slide|slides|lean|leans|turn|turns|stand|stands)\\b.*\\b(out of the way|aside|to the side|your weight|room|space|letting \\w+|giving \\w+)\\b"
## A find told before she has looked (962): on a search or chest turn, a
## sentence that says what is there ("I found a small bundle of dry
## grass", "Wait, there's a small bundle of cloth near the tree root",
## "Nothing else worth moving", "Looks like it might be a bandage"). A
## guess stays ("maybe there's something hidden", "Not much to find, I'd
## bet", "there's always something missed"). Read per sentence
## (finds_told), apostrophes plain.
const FIND_TOLD := "(?i)^(?:(?:wait|hmm|hmph|ah|oh|look)\\W+)*(?:i(?:'ve| have)? (?:found|find|see|spot|notice)\\b|(?:it )?looks like\\b|here's\\b|(?:not much|nothing)(?: else)? (?:here|worth|in it|inside)\\b)|\\bthere(?:'s| is| are|'re) (?:a|an|some|a few|several|nothing|not much|only|just)\\b"
## The turns whose finds are the game's to tell (962): a search and a chest.
const FIND_VERBS: Array[String] = ["search", "open_chest"]
## The recent exchange the voice sees: so many turns and narrations.
const EXCHANGE_KEPT := 16
## With --mind-why each reply gives its reason too, for the mind log.
const WHY_FIELD := ", \"why\": <one short sentence: why>"
## The instruction check: on her player's words alone, whether they ask her
## to change how she fights or moves with them (a stance), nothing else.
const CHECK_SYSTEM := """You read one line a player said to their companion in a game, and say whether it asks the companion
to change how they fight or move alongside the player: stay close, stay where they are, attack, guard, or get away to
safety. A question, a remark, or a request for anything else (moving or fetching things, opening doors, looking for
something) does not. Reply with one JSON object and nothing else: {"asked": true} or {"asked": false}."""
const CARD_INSTRUCTED := " Do what %s asks. Go against it only to save %s's life or yours, and say why when you do."
## What each stance is, for the voice ("Your stance is GUARD: keeping
## beside Jeff and fighting whatever comes at either of you.").
const STANCE_WORDS: Array[String] = [
	"keeping beside %s and fighting only what is next to you", "holding where you are and fighting only what is next to you",
	"going for the nearest monster", "keeping beside %s and fighting whatever comes at either of you",
	"getting away from the monsters, to safety",
]

## Each stance as a course she took, for "from ... to ..." in the voice's
## ask (voice, 748 amended (3): the voice never sees the stance names).
const COURSE_WORDS: Array[String] = ["keeping close", "holding your ground", "pressing the attack", "keeping guard",
	"falling back"]

## Emitted with a line she says, once the rate limit and the echo check pass.
signal said(text: String)
## A deed of her player's that moves her bond, seen by her (decision 621):
## Main's _bond takes [param event] ("fire", "road", "leisure", "mule",
## "pressed"; companion_traits "bond") for [param why].
signal deed(event: String, why: String)
## Her voice heard her player's words as meant to hurt her ("hurt") or as
## a true apology ("sorry") (decision 621): Main's _bond_felt.
signal felt(kind: String)
## A game of knucklebones played out with her player (decision 621): Main
## keeps the tally and takes the deed.
signal played(won: bool)
## Her card came back written (write_card): card, how_we_met, card_by set.
signal card_written
## What has become true of her changed (grown, decision 294), or the talk
## waiting to be read for it.
signal facts_changed

## The player_id this companion belongs to.
## The armour she wears (decision 622): the Items id in her armour slot
## (Items.ARMOUR), "" for none. Replicated, for the views' covering (read
## Items.armour_of); written only by World as its slots change.
var worn := ""
var keeper_id := ""
## Her player's live entity while they are online; null while away.
var keeper: GridEntity
## Her player's name as last known (keeper_name).
var keeper_label := ""
var card := "Loyal and cautious. Guards the one she travels with, and says little, in short, plain sentences."
## What she is made of (CompanionCard.roll), how she and her player met
## (a sentence), and who wrote her card: "plain" (her traits as facts) or
## "model" (written once by her voice's model: write_card).
var traits := {}
## The body she wears (Net.BODIES; decision 388), from her card: what the
## views draw and sound voices her by.
var body: StringName = &"female"
var how_we_met := ""
var card_by := "plain"
## What has become true of her since (CompanionFacts, decision 294); the
## stretch of talk with her player not yet read for it ("Jeff: ...", hers
## too), and when it was last added to; the facts a merge asked for is
## folding.
var grown := CompanionFacts.new()
## What she has heard said of the world (decision 442, as a resident's,
## 378): Hearsay's entries, her record's "heard"; Main weighs and keeps them.
var heard: Array = []
## Her bond with her player in one sentence, as her record has it now
## (decision 444: Main's, Standing.fact on the COMPANION ladder: "You are
## close to Jeff: they carried you out of the raiders' camp."); none unset.
var bond_words := Callable()
## Her bond's step with her player (decision 555; Main's, from Standing's
## score by companion_traits "loyalty"), STEPS' word: how close she keeps
## at heel, how she fights, what she takes from them and whether she leads.
var bond_step := "fond":
	set(value):
		bond_step = value
		heel.start = int((loyalty().get("heel_start", {}) as Dictionary).get(value, Heel.START))
## Her bond's newest reason as her player reads it (decision 555, Main's):
## "you struck her"; "" for none.
var bond_why := ""
## Her bond toward its next warmer step (804 amended (3), Main's): x her points into
## this step, y the step's width; y 0 at devoted, the top. For ui's bar on
## her card and sheet: only what she gains is shown, never a fall.
var bond_bar := Vector2i.ZERO
## Her needs (803 amended (2)), Main's: {need: 0..1}, for ui's bars on her card.
var needs: Dictionary = {}
## Her open want (803 amended (4)), Main's: what she would like, {player}
## filled ("to sit by a fire with Jeff and rest a while"), "" for none; and
## the want just met, what she did ("sat by a fire with Jeff and rested"),
## spoken of at her next quiet moment, then "". want_told: her open want
## already told at a quiet moment (Main keeps it on her record's want,
## 803 amended (11)).
var want_words := "":
	set(value):
		if value != want_words:
			want_told = false
		want_words = value
var want_glad := ""
## 803 amended (15): her want just met, its fixed glad line (the template's
## "glad_says", voice's), said plainly at her next quiet moment by a mind
## with no voice of its own only; a voiced mind speaks of want_glad in its
## own words, as before. want_glad_key: the want it is for, kept by Main on
## her record ("want_glad") till she has said or been asked of it (both
## words "" again), so a restart or a new node of hers keeps it.
var want_glad_says := ""
var want_glad_key := ""
## 803 amended (16): when her want was met (World.steps; Main keeps it on her
## record, "want_glad_at"). Her glad word is due from then, said at the first
## tick she may speak (_tend_glad), outside her quiet moments' pacing.
var want_glad_at := -1
## Her voice asked of it (once a want met, never again); its answer failed
## or silent, her fixed line is owed in its place.
var _glad_asked := false
var _glad_fallback := false
## Her last glad ask's serial; at the let-go with its answer still out, the
## newest stale one: an answer to it or before it comes back too late, its
## moment passed, and is dropped, never said, nor her fixed line in its place.
var _glad_serial := 0
var _glad_stale_serial := 0
## Said within GLAD_SOON_S where she can speak at all (her first words, due
## with it, waited for so long); not said by GLAD_LET_GO_S, let go.
const GLAD_SOON_S := 20
const GLAD_LET_GO_S := 60
## Her player's last word this recent holds it (not player_quiet_s's wait).
const GLAD_AFTER_HIM_S := 3
## Her voice's ask for it (not a quiet moment's: her quiet moments' backoff
## and gap are never moved by it).
const GLAD_TRIGGER := "A wish of yours was just met."
## 803 amended (18): her untold want, newly opened, told as it opens
## (_tend_want_told), outside her quiet moments' wait. want_open_key: the want
## and when it opened ("key@steps", Main's, from her record's want "at");
## want_open_at: when it opened (World.steps), -1 once told, asked or let go
## (Main then drops "at" from her record: once a want, never again).
var want_open_key := ""
var want_open_at := -1
## The first step her want was free of the long holds not hers to hurry
## (her first-steps chain, her first words due, her thanks owed): the
## let-go counts from it, not from the opening.
var _want_free_at := -1
## Not before this tick is a yes to it looked for again (as her quiet moment's 30 s).
var _want_look_tick := -1
## Her player's last word, or others' talk near her, this recent holds it.
const WANT_AFTER_HIM_S := 10
## Not told within this of it being free to be: let go, left untold for her
## quiet moments to tell, as before.
const WANT_LET_GO_S := 90
var want_told := false
## Her open want in her own plain words (the template's "says", voice's;
## 803 amended (12)), said when her voice gives no line where she would
## first tell it, or by a mind with no voice of its own. "" for none.
var want_says := ""
## A want whose plain words turn on the pick between them (835, companions'
## side; voice's): {"hers", "his", "none"}, Main's from its template's
## says_hers, says_his, says_none; {} for one plain line (want_says).
var want_says_by: Dictionary = {}
## A want told in its plain words even by a mind with a voice of its own
## (835: the ore want's line names the step a yes takes, Rolf's pick); Main's,
## from its template's "plain".
var want_plain := false
## Her talk with her player (803 amended (5)), her record's "talk" itself
## (Main's, shared): {m, base, lo, hi}; m times her quiet gap.
var talk_rate: Dictionary = {}
## A line of hers waiting on her player's answer: {tick, cell (what she spoke
## of seeing, NO_CELL none), likes (she spoke of what she likes), quiet (a
## quiet moment's)}; {} none. The quiet moment just asked: what it offered.
var _reply_wait: Dictionary = {}
var _reply_quiet := {}
## Her player told her to talk less (803 amended (5)): her answer says so (voice's words).
const TALK_LESS_ACK := "%s has asked you to talk less. Say you will, in your own words and in good spirit; you don't mind, and you'll still speak when there's something worth saying."
const TALK_LESS := ["talk less", "less talk", "less talking", "less chatter", "enough talk", "stop talking", "shut up", "hush", "shush", "quiet down", "be quiet"]
const TALK_MORE := ["talk more", "talk to me more", "keep talking", "speak more", "say more", "chat more", "chat with me"]
## Her superstition (442's leaning, Main's at her join): at grave_superstition
## or more she won't carry grave goods below close (555).
var superstition := 5
## Leaving her player for good (decision 581, Main's): she walks to
## [member leaving_to] (the zone's nearest way out, NONE for none) and
## heeds no one; Main takes her home when she is there or out of sight.
var leaving := false
var leaving_to := NONE
## Her focus (decision 577): {fight, magic, stealth} summing to 100, her
## record's own (Main grows it in place); {} unset.
var focus := {}
## Her sickness in one sentence while she has one (decision 501: Main's,
## from her record's "sick", Companion.sick_sentence); none unset.
var sick_words := Callable()
## The draugr's blessing (decision 544), Main's: whether she can bring her
## downed player back now (her mark, a charge on her player's count), () ->
## bool; and the channel begun, (her, body) -> bool.
var can_revive := Callable()
var revive := Callable()
## Her guiding (decision 551), Main's: the walk she leads (Guide) or null;
## the world's routes, () -> WorldRoutes; the walk stopped or at a way out,
## (her, why) -> void (Guide.step's reasons); and what she knows of the
## roads for her voice, () -> String. [member guide_note]: told her voice
## once, at her next line (she agreed, or does not know the way).
var guide: Guide = null
## Main's (decision 945): her first steps with her player (FirstSteps: a
## newcomer's chain, her notices of a player at a loss); null for none.
var first_steps: FirstSteps = null
## Main's (945 amended (2)): her guide's places for her free talk (FirstSteps.PLACES' kinds her
## player has not found, nearest first; Main._first_guide), their facts ahead of the place she
## stands in, within [member guide_share] characters when above 0; [] for none.
var guide_places: Array[String] = []
var guide_share := 0
var guide_routes := Callable()
var guide_done := Callable()
var guide_words := Callable()
var guide_note := ""
## Main's: asked to fish with no water near, she takes her player to the
## fishing place she would lead to; () -> bool, true if she knows one (551
## amended (3)).
var lead_to_fish := Callable()
## Main's: the fishing place she would lead to, () -> Dictionary ({} for none;
## "want" set for her want's), asked only (805 amended (14), her hint).
var fish_lead_place := Callable()
## Main's: whether her player is busy with someone else, () -> bool (616
## amended (3)): her rest ask's silent sit waits while they are.
var keeper_busy := Callable()
## What she went and looked at lately (decision 696): {text, zone, cell,
## tick}, newest last, the rules' scouted_most, each kept scout_minutes.
var scouted: Array[Dictionary] = []
var talk: Array[String] = []
var _talk_tick := -100000
var _merging: Array[Dictionary] = []
## The longest stretch of talk kept.
const TALK_KEPT := 30
var mind: CompanionMind
var party_log: PartyLog

var current_intent := Intent.FOLLOW
## The entity an ATTACK means, or null.
var intent_target: GridEntity
## Where HOLD stands.
var hold_tile := Vector2i.ZERO
var stance := DEFAULT_STANCE
## Which mind set her stance: "scripted", "ollama", "default".
var last_mind := "default"

## The ask whose stance stands; a stance from an older ask is superseded.
var _stance_serial := 0
var _serial := 0
## Following: she has set off after her player (FOLLOW_START) and not yet
## closed in (FOLLOW_CLOSE).
var _catching_up: bool:
	get: return heel.catching_up
	set(value): heel.catching_up = value
## Her walking at her player's heel (decision 485, shared with npc's escorts).
var heel := Heel.new()
## Voice asks (by serial) answering a quick phrase, whose stance is set.
var _phrase_serials: Dictionary[int, bool] = {}
## What she has seen, kind -> {at, point, tick, open}: the nearest of each
## when she last saw one (_remember_sights), for knowledge_of.
var _memory: Dictionary[String, Dictionary] = {}
## Stances her voice read into her player's words, by serial, waiting on
## the instruction check: {stance, heard}.
var _checks: Dictionary[int, Dictionary] = {}
## Voice asks (by serial) to her player's words that were certainly for her.
var _certain_serials: Dictionary[int, bool] = {}
## The way her player was walking when they last bumped into her.
var _bump_direction := Vector2i.ZERO
var _last_bump_tick := -1000
## Where YIELD goes (her own tile when there was nowhere) and until when.
var _yield_tile := NONE
var _yield_until := -1
## The door cell she holds this tick (_door_to_hold), NONE for none; and
## whether her player asked her to hold it ("hold_door"), till the fight
## is over or they ask something else (decision 391).
var _door_hold := NONE
var _door_asked := false
## RETREAT: the safe cell she is making for (NONE: none chosen); where she
## was last, and the way she last stepped.
var _retreat_goal := NONE
var _retreat_at := NONE
var _retreat_heading := Vector2i.ZERO
var _known_hostiles: Dictionary[int, bool] = {}
## The friends she has seen (friends_seen), so each comes into sight once.
## Friends she has seen come into sight, by instance id: the words their
## arrival was told in, "" once out of sight and those notes dropped.
var _known_friends: Dictionary[int, String] = {}
## Hostiles that have been next to her or her player this fight: one that
## steps away and back is not new.
var _adjacent_before: Dictionary[int, bool] = {}
var _last_speech_tick := -1000
## Her last unasked line's tick (917's floor), and a needed line held
## through it ({"line", "until", "still", "voice"}), else {}.
var _last_unasked_tick := -1000
var _held_line: Dictionary = {}
## Decision 803: while her voice's reply is being said (a line said
## otherwise is a fixed one), and every companion's voice counts since the
## journal's last "[voice]" line (voice_report).
var _saying_voice := false
## The item kind spoken() last dropped a sentence for (invented_item), for the log.
var _invented := ""
## The player the last dropped sentence vouched for or guessed a pronoun of
## (803 amended (9)), for the dropped line's note; "" none.
var _vouched := ""
## Decision 803 amended (step 4): her quiet moments. The tick the next may
## come; how many times longer the gap is after quiet moments she let pass
## ("..."); the ticks of this hour's; the last focus; the focus told her
## voice on this ask; the kinds she was told of today, and the day; the
## zones seen today; when her player last spoke to her. capsule_style: the
## A/B's October prompt (--voice-ab=capsule).
var _quiet_next_tick := -1
## Main's (decision 929): her player is new to her and not yet greeted
## (her record's "greeted" false); her first words then come at
## _first_words_at, not first_s.
var first_words := false
var _first_words_at := -1
## Main's (929, the coordinator's): whether a yes to her open wish could be
## taken up now (her pond wish: water within her leading reach or a fishing
## place she knows); unset, always.
var wish_answerable: Callable


## Main's, on her player's "view_ready" (929): they see her now; her first
## words, still to come, FIRST_WORDS_S from here, whatever line came before.
func viewed() -> void:
	if first_words:
		_first_words_at = World.tick + FIRST_WORDS_S * World.TICK_RATE


## Whether her open wish may be said now (929): a wish whose yes does
## nothing here is held, untold, for a quiet moment where it can be answered.
func want_answerable() -> bool:
	return not wish_answerable.is_valid() or bool(wish_answerable.call())
var _quiet_backoff := 1
var _quiet_ticks: Array[int] = []
var _quiet_last_focus := ""
var _quiet_focus := ""
var _quiet_seen: Dictionary[String, bool] = {}
## Her waking, for the next quiet moment's "woke" focus ("" once spoken of):
## told only "You wake rested and whole: her player kept watch.", she said
## "You slept like the dead" to her player (pair 3).
var _woke_words := ""
## A quiet moment's focus by the serial it was told on, for an ask again.
var _focus_serials: Dictionary[int, String] = {}
var _quiet_day := -1
var _zones_today: Dictionary[String, bool] = {}
var _keeper_spoke_tick := -100000
var _zone_new_today := false
var _quiet_rng := RandomNumberGenerator.new()
static var capsule_style := false
## The minds a quiet moment asks: a model's own words only, never the
## scripted mind's "Hm?" (tests add their own).
static var quiet_minds: Array[String] = ["ollama", "claude"]
static var voice_counts: Dictionary[String, int] = {}
## Her talk's answers counted for the "[voice]" line (803 amended (5)):
## answered (said, did), unanswered, set less / more; and m after each move.
static var talk_counts: Dictionary[String, int] = {}
## Her player's rewards she noticed (804 amended (14)): offered, asked of her voice.
static var notice_counts: Dictionary[String, int] = {}
## The reward she will react to (804 amended (14)): {focus, kind, at}, the newest
## winning; when she last did; the kinds of thing reacted to today ({day, kinds}).
var _notice := {}
var _notice_last := -100000
var _notice_today := {}
static var talk_moves: Array[float] = []
static var voice_latencies: Array[int] = []
static var voice_prompt_tokens: Array[int] = []
## How things stood last tick (_situation_now), to see what changed.
var _seen := {}
## Deaths in sight, from Main, not yet watched: {who (its name, for the
## log), told (as the voice is told it), speak (worth her voice), monster}.
var _deaths: Array[Dictionary] = []
## Asks waiting for a busy mind: the newest event of each.
var _pending_stance := ""
var _pending_voice := {}
## Her player's standing instruction as she reads it, the stance it got,
## and when.
var _instruction := ""
var _instruction_tick := -100000
var _instruction_stance := ""
## A standing instruction that lapsed (her player fell below 30% hp) and
## the stance she had under it, until her new stance comes: if it differs,
## her voice says why.
var _lapsed_from := ""
var _lapse_why := ""
## Her player died and has not respawned yet.
var _keeper_down := false
## Her player downed (803 amended, step 2; playtest's run: downed again every
## 10 s on a fire, 13 lines in 2 minutes, most the same): the tick her voice
## was last asked about it, and whether its one follow-up (still down after
## DOWN_FOLLOW_UP_TICKS) was asked. A downing within DOWN_AGAIN_TICKS of the
## last ask gets no new one.
var _down_asked_tick := -100000
var _down_followed_up := true
const DOWN_AGAIN_TICKS := 600
const DOWN_FOLLOW_UP_TICKS := 600
var _keeper_back := false
## Her own last lines, newest last; words heard, {text, tick, speaker}.
var _said: Array[String] = []
## What was around her (surroundings_keys) when she last spoke: the voice
## is told her surroundings again only once they change, or when asked.
var _around_said: Array[String] = []
var _heard: Array[Dictionary] = []
## Who (by name) last named her when they spoke, and when; whom she last
## spoke to unasked, and when (spoken).
var _spoke_to_her: Dictionary[String, int] = {}
var _addressed: Dictionary[String, int] = {}
## What the voice sees of the recent exchange: {role: "user" | "assistant",
## text}; her player's words and narration as the user's, her lines as hers.
var _exchange: Array[Dictionary] = []
## The fight, for the silence after it.
var _was_in_fight := false
var _fight_ended_tick := -100000
var _silence_due := false
## The fight now or last (TASK 97): the hostiles she saw within COMBAT_RANGE of her or her player
## in it (instance id: kind), those of them that fell, those by their own burrow, where it began
## and whether her player was in it; its sentence (fight_saw_words) after it, told till the tick.
var _fight_foes: Dictionary[int, String] = {}
var _fight_fell: Dictionary[int, bool] = {}
var _fight_burrowed: Dictionary[int, bool] = {}
var _fight_cell := NONE
var _fight_with_keeper := false
var _fight_told := ""
var _fight_told_until := -1
## For the run summary: when she joined, who fell near her ({word: a
## monster's kind or an ally's name, monster}).
var _joined_tick := -1
var _fallen: Array[Dictionary] = []
## What is new to her this run (a new Companion each zone and each
## reset): the kinds of monster she has seen, and seen fall. The first of a
## kind is worth her voice; the rest are told and pass. A fight is worth
## a word after it only if something in it was (_fight_notable).
var _kinds_seen: Dictionary[String, bool] = {}
var _kinds_fallen: Dictionary[String, bool] = {}
var _fight_notable := false
## What she sees, hears and remembers (Senses, as the monsters have):
## sight all round, by light (DARK), within SIGHT_RANGE.
var senses: Senses
## What she heard and could not see, newest last: {kind, at, tick}; up to
## NOISES_KEPT, told to her voice for NOISE_TOLD_TICKS; and the newest
## World.tick of senses.heard taken, and when a noise last asked her voice.
var _noises: Array[Dictionary] = []
var _heard_upto := -1
var _noise_asked_tick := -100000
## The wild (decision 332): a wolf she sees or hears at night asks her
## voice to warn her player, at most once in WOLF_WARN_TICKS. While her
## player stalks (stalking()), she sets off after them at STALK_START, not
## FOLLOW_START, and closes to STALK_CLOSE.
const WOLF_WARN_TICKS := 600
const STALK_START := 5
const STALK_CLOSE := 3
var _wolf_warned_tick := -100000
## The wild animal "Get them!" marked (decision 332), or null: hostile to
## her as a monster is, till it dies, is out of sight or the call lapses.
var _quarry: GridEntity = null
## Her last foe and when it last went for her or hers (_fight_or, 706).
var _held_foe: GridEntity = null
var _held_foe_tick := -1000000
## When a blow last came down on her cell (the dodge hold, 706).
var _dodged_tick := -1000000
## When she last saw a fight near (the calm hold, 706).
var _fight_seen_tick := -1000000
## How far her foe's centre moves before she works out where to strike it
## from again (decision 699, as a monster does).
const STRIKE_REPLAN := 0.3
## Her last World.strike_cells for _close_in: {target, from, centre, cells}.
var _strike_plan := {}
## Targets _approach found out of reach, by instance id: {until, her, its}
## (_out_of_reach).
var _unreachable: Dictionary = {}
const UNREACHABLE_TICKS := 30
const UNREACHABLE_MOVED := 3
var _stalk_tick := -1
var _stalked: GridEntity = null
## Her errand, or empty: what can_do offered ({verb, words, at, and its
## door, chest or cell}) with phase ("going", "doing", "returning"), the
## serial of the ask it answered, and when it gives up. What she was
## offered for each voice ask out, by serial; the asks that are her report
## of an errand (cleaned as an answer: what she tells is new).
var errand := {}
## A plain order she hesitates over (decision 621): {read, text, at}, or {}.
var _hesitant := {}
## No unasked tending before this tick (decision 681).
var _tend_after := 0
## Off, she tends no wound and drinks no remedy unasked (decision 681): the
## older companion_test sections, which hurt bodies she would tend.
static var tends_unasked := true
## Whether she has said TEND_FIRST (681 amended (1)); kept in her record.
var told_tending := false
## The mend tell's (616 amended (4)): {"day", "places"}, the warm rests she
## has named today; kept in her record.
var told_warm := {}
## Whether she has said KIT_SELLER (616 amended (4)); kept in her record.
var told_kit_seller := false
## Main's (616 amended (4)): warm_place.call(said ids) -> the nearest warm
## rest of her player's zone not in them ({key, name, ...}), {"near": true}
## while he is by one or walking toward one, {} for none; warm_offer.call(it)
## keeps her offer to lead there for his yes; kit_seller.call() -> the
## name of the stall keeper selling kits near him, "" for none.
var warm_place := Callable()
var warm_offer := Callable()
var kit_seller := Callable()
## Told this hurt spell (616 amended (4)): until he is back over TEND_BELOW.
var _warm_spell := false
## Main's (decision 621): whether a cell of her zone is on a road, and in a
## town; unset, never.
var on_road := Callable()
var in_town := Callable()
## Every player's name the server knows (Main's records; 803 amended (9)):
## of one not in her sight she knows nothing. Unset, none.
var player_names := Callable()
## Main's (738 amended, on 739): whether a cell lies in a camp a player
## holds (occupied and cleared, so it does not refill); unset, never.
var held_camp := Callable()
## What _watch_deeds counts toward each deed (decision 621).
var _deeds := {"day": -1, "walked": 0, "on_road": 0, "road_done": false, "fire": 0, "town": 0, "heavy": 0,
	"warned_heavy": false, "mule_spent": false, "asked_rest": false, "last": Vector2i(-99999, -99999)}
## The monsters after her or her player since she asked to rest (decision 621), by instance id.
var _engaged := {}
## A game of knucklebones with her player (decision 621): {round, at,
## hers, theirs}, or {}.
var _game := {}
## Keeping watch (decision 621): {asked_at} while she waits for an answer,
## {until, left} while she sleeps (order "watch"), or {}.
var _sleeping := {}
## Asleep by the fire while her player keeps watch (621 amended: her intent
## SLEEP), replicated so her body lies down on their client.
var asleep := false
## Her guide walk's pause cue (708 amended; Guide.wait_cue: 1 a look back, 2
## waiting for her player, 0 walking or not leading), replicated so her body
## beckons on their client (pc-character's).
var guide_wait := 0
## A boss's telegraph (decision 663, drafts for Jeff): one whose source she
## sees and that lands within DODGE_LOOK ticks, her cell in it, she steps
## clear of after DODGE_REACT ticks (DODGE_WARY more, wary or worse) to a
## free floor cell within DODGE_REACH outside every telegraph showing.
const DODGE_LOOK := 12
const DODGE_REACT := 2
const DODGE_WARY := 2
## A plain told blow's reaction (663 amended (2), drafts for Jeff): a tell
## whose kind is not on companion_traits.json "dodge" "quick_tells" (663
## amended (4): the old grey's told "bite", the digger's "stab", and any kind
## nobody has named) is nothing to her until she has seen it this many
## ticks (the player's middle react), DODGE_WARY more when wary: no danger
## cells, no dodge, no going round behind its maker (_unread). 663's
## DODGE_REACT read every one of his bites. A tell on quick_tells (bosses',
## apex moves, lunges) keeps DODGE_REACT. 7, not the player's 6 (663 amended (3),
## the coordinator's stopgap until Jeff's pick on companion-in-a-fight): a
## grid body clears its cell as its step begins, so at 6 she left every bite
## at her with a tick to spare; at 7 about a quarter of them land (of the
## grey's bites at her with him after her and her player not on him: the
## along row, 7-12 of 32-49; 3 of 17 in a joined look, 3 of 72, 4 in a
## hundred, with her player fighting him: enemy-ai's tell-read run, 663
## amended (4)). Since Jeff's pick A (11-25, TASK 19, 663 amended (5)) each
## blow's read is drawn from her temperament's group (companion_traits.json
## "dodge" "read_groups", _plain_read) and this is only its floor: the best
## readers' quickest.
const DODGE_REACT_PLAIN := 6
const DODGE_REACH := 3
## The cells a dodge's way is looked for in at most (685): the square two
## cells wider than DODGE_REACH round her.
const DODGE_SEARCH_TILES := (2 * (DODGE_REACH + 2) + 1) * (2 * (DODGE_REACH + 2) + 1)
## Her player's bow cone (663 amended): the facing is the server's aim
## while drawn, one of eight ways, so the cone is widened by half a way;
## and reaches at least this far before the first step.
const CONE_SLACK := PI / 8.0
const CONE_LEAST := 3
## Telegraph id -> the tick she first saw it; the cells of those she sees
## (she steps into none while they show); where she dodges to; whose and
## what it was, for her narration.
var _dodge_seen := {}
## Telegraph id -> her read of that plain told blow, ticks, drawn as she
## first sees it (_plain_read); kept and dropped with _dodge_seen.
var _dodge_read := {}
var _danger: Dictionary[Vector2i, bool] = {}
var _dodge_to := Vector2i(-99999, -99999)
var _dodge_from := ""
## A fight since she last slept, and the day she last asked for a watch.
var _hard_day := false
var _watch_day := -1
## Decision 738: whether she and her player are on town ground together, the
## tick they came onto it, and when her voice last asked to rest (-1 never).
var _in_town := false
var _town_since := -1
var _rest_asked_at := -1
## Her player's standing plain order (decision 616): "wait" or "rest", else
## "". Calm does not undo it; "follow" or another order does.
var order := ""
## Whether she mines a seam near her player while she holds a pick (769):
## on unless her player told her to stop; "dig" or "mine" turns it on again.
var mining := true
## The seam she is mining, null for none; whether she has said her pack is
## full (said once, till it has room again).
var _mine_seam: Seam = null
var _mine_full_said := false
## 769 amended (10): where her player stood when her mining began (NO_CELL
## while she is not at it), whether "dig" began it (then her player's
## standing does not matter, only MINE_RANGE), and the cell they have stood
## on since which tick.
var _mine_anchor := World.NO_CELL
var _mine_told := false
var _keeper_still_tile := World.NO_CELL
var _keeper_still_since := 0
## Apexes she has seen: instance id -> the tick she last saw it (780 amended
## (5)); a warning is said when one is new or long unseen.
var _apex_seen: Dictionary[int, int] = {}
## Broken off (780 amended (21)): apex instance id -> the tick it last went
## for her or her player (broke_from).
var _fights_on: Dictionary[int, int] = {}
## The first step of her way to berth_cell's cell (780 amended (25)).
var berth_next := NONE
## Broken off from an apex fight (she or her player low): till both are over
## HP_THRESHOLDS[0] again, an apex is her foe only while it goes for her.
var _apex_broke := false
## The flank telegraph she was last told of, so it is narrated once.
var _apex_told_flank := 0
## The apex she was fighting last tick: her player's fall under REFLEX_BELOW
## may drop her quarry (a scripted stance) before she would break off.
var _apex_fought: GridEntity = null
var _order_tick := -1
var _ack_due := -1
var _rest_heal_at := -1
var _offering: Array[Dictionary] = []
var _offered: Dictionary[int, Array] = {}
var _report_serials: Dictionary[int, bool] = {}
## Voice asks that are a second try after a line that spoke for her player
## (SPEAKS_FOR); the next ask sent is one when set.
var _reask_serials: Dictionary[int, bool] = {}
var _reask_next := false
## Her own line her voice said again, to an event (228 amended): asked once
## more, told not to (voice_messages), "" when none.
var _repeat_note := ""
## The sight a place answer is to name (place_brief's, set by voice_messages),
## by serial; and the words her next ask's line begins with (_reask_prefill,
## the sight's subject: "The hearth"), when her first answer missed it (803
## amended (7)).
var _place_sight := ""
var _sight_serials: Dictionary[int, String] = {}
var _reask_prefill := ""
## When she last said what "we" should do unasked (WE_SHOULD).
var _we_should_tick := -100000
## The trade she works in a town she stays in while her player is away
## (Main._stay_in_town; decision 284), or "".
var works_as := ""
## Her home town, kept while she travels (decision 381: her record's
## "home", {place, zone, trade}): where she rests between trips (Main's).
var home: Dictionary = {}


## Her slots (Items): a pack, two hands and the armour worn, as a
## player's, empty at first; her player can get at them.
const SLOTS := Items.CARRIED


func _init() -> void:
	super()
	World.entity_damaged.connect(_on_struck_any)
	World.loosed.connect(_on_loosed_any)
	slots = Items.tidy([], SLOTS)
	heel.paces = true  # Her step paced to her player's while she follows (485 amended (2)).
	heel.falls_in = true  # Her fall-in behind him while he walks on, no stand (485 amended (7)); escorts keep main's follow.
	# So a client draws her paced steps at their time (485 amended (2)); put
	# ahead of "tile" in the config, so a step's move_ticks is in hand when
	# its tile arrives: after it, each slide was drawn at the step before's
	# time, and a pace dropping back to her own was squeezed into a dash.
	var paced := NodePath(".:move_ticks")
	sync.replication_config.add_property(paced, 0)
	sync.replication_config.property_set_spawn(paced, true)
	sync.replication_config.property_set_replication_mode(paced, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	replicate("slots")
	replicate("slot_notes")
	replicate("slot_counts")
	replicate("worn")
	replicate("load_arms")
	replicate("load_body")
	replicate("mending")
	replicate("buffs")
	replicate("ailments")
	replicate("down_until")
	replicate("teeter")  # Decision 783: a rim's wobble.
	replicate("downed_until")  # Decision 544: downed, and bringing back the downed.
	replicate("channel_of")
	replicate("tending")
	replicate("fishing")  # 805 amended (3): the cast, the wait, the bite.
	replicate("aura")  # 789: the worn charm's glow.
	replicate("channel_until")
	# Her player's peer changes when they rejoin and she was waiting.
	replicate("keeper_peer")
	replicate("bond_step")  # Decision 555: her bond, read on her player's client.
	replicate("asleep")  # 621 amended: her body lies down by the fire.
	replicate("bond_why")
	replicate("bond_bar")  # 804 amended (3): ui's bar.
	replicate("needs")  # 803 amended (2): her needs' bars.
	replicate("body")
	replicate("guide_wait")  # 708 amended: her guide walk's pause, for the beckon.
	mass = 75.0
	senses = Senses.new(self, SIGHT_RANGE, -1.0)
	emit_light = 0.9  # Her lantern.
	move_ticks = 2
	max_hp = 20
	attack_damage = 2
	strength = 8
	max_stamina = 80
	attack_ticks = 8


func intent_name() -> String:
	return INTENT_NAMES[current_intent]


func stance_name() -> String:
	return STANCE_NAMES[stance]


## The player she travels with, by name, also while they are down or
## away (the name last known; "the one you travel with" only before any).
func keeper_name() -> String:
	if keeper != null and is_instance_valid(keeper):
		keeper_label = _name_of(keeper)
	return keeper_label if not keeper_label.is_empty() else "the one you travel with"


## Who she is and with whom, the first line of every ask.
func identity() -> String:
	return "You are %s. You travel with %s by choice." % [_name_of(self), keeper_name()]


## Her player walked into her going [param direction]: she steps aside at
## once (the hands; no mind is asked). False, and nothing done, for the
## same bump again or while already yielding.
func bumped(direction: Vector2i) -> bool:
	if World.tick - _last_bump_tick < BUMP_REPEAT_TICKS or current_intent == Intent.YIELD:
		return false
	_last_bump_tick = World.tick
	step_aside(direction)
	return true


## Her yield to a free-walking player (688) is over: she is on the cell she
## stepped to and it is none he is about to cross (Heel.keep_clear). He
## passes through her and walks on, so a whole DECISION_INTERVAL_TICKS
## standing there left her five cells behind (689 step 3).
func _yielded_free() -> bool:
	return _alive(keeper) and World.free_body(keeper) and (_yield_tile == NONE or tile == _yield_tile) \
			and keeper.tile != tile and not Heel.keep_clear(keeper).has(tile)


## She gets out of the way of her player going [param direction] (a bump,
## or "step out of the way": decision 391): to the nearest free cell off
## their path and off any doorway, else she and her player change places,
## else she says there is no room. Standing as told (HOLD), she stands
## there from now on, not back where she was in the way.
func step_aside(direction: Vector2i) -> void:
	_bump_direction = direction
	_yield_tile = _find_yield_tile()
	_bump_direction = Vector2i.ZERO
	if _yield_tile == NONE and _alive(keeper) and keeper.tile + direction == tile \
			and World.swap_places(keeper, self, World.step_ticks(keeper, direction)):
		# Nowhere to step aside (a corridor, a dead end): she and her player
		# change places, as they walk.
		_yield_tile = tile
	elif _yield_tile == NONE:
		_yield_tile = tile
		_say(NO_ROOM_LINE, true, false, Weight.REPLY)
	current_intent = Intent.YIELD
	intent_target = null
	_yield_until = World.tick + DECISION_INTERVAL_TICKS
	if stance == Stance.HOLD:
		hold_tile = _yield_tile


## Her player said [param text] to her, typed or a quick phrase: the voice
## is asked at once, and may read it as asking something of her (a stance
## in its reply), which then stands (standing_instruction). A quick phrase
## reaches her as what it means.
## Someone else within earshot ([param speaker], a player or another
## companion) said [param text]: it is in her exchange, labelled, and with
## [param ask] (a player's words) her voice is asked, to decide whether it
## was meant for her; anyone's words but her player's never set a stance.
func overheard(speaker: String, text: String, ask := true) -> void:
	_heard.append({"text": text, "tick": World.tick, "speaker": speaker})
	_add_turn("user", text, false, speaker)
	var heard := "%s just said: \"%s\"" % [speaker, text]
	if _says_name(heard):
		_spoke_to_her[speaker] = World.tick
	# Someone else's player's words are first for their own companion: she
	# is asked only when they say her name. Otherwise they are in her
	# exchange, and that is all.
	if ask and _says_name(heard):
		_ask_voice("%s spoke near you." % speaker, heard, false, false, false)


## The others (players and companions, by name) near enough to hear her
## player and her.
func others_near() -> Array[String]:
	var near: Array[String] = []
	for entity in World.get_entities():
		if entity != self and entity != keeper and entity.spawned and (entity is Player or entity is Companion) \
				and World.distance(tile, entity.tile) <= HEARING_RANGE:
			near.append(_name_of(entity))
	return near


## Whether [param heard] (as she is told it: 'Jeff just said to you: "..."')
## says her name.
func _says_name(heard: String) -> bool:
	return _named(_quoted(heard), _name_of(self))


## The words in [param heard], without who said them.
static func _quoted(heard: String) -> String:
	return heard.get_slice("\"", 1) if "\"" in heard else heard


## A question that asks nothing of her ("Where is the temple?", "What's that?"), unless it is put as a request.
const ERRAND_QUESTION := "(?i)^\\s*(where|what|which|who|whose|why|when|how|is|are|was|were|do|does|did|have|has)\\b"
## A request, put as a question or not ("Can you search here?", "Would you mind stepping aside?", "Please look",
## "Do you have a bandage?", "Got any arrows?").
const ERRAND_REQUEST := "(?i)^\\s*(please\\b|(can|could|would|will|won't|can't|shall|should)\\s+(you|we)\\b|why\\s+don't\\s+(you|we)\\b|(do|would)\\s+you\\s+(mind|have)\\b|have\\s+you\\s+(got|any)\\b|got\\s+any\\b|any\\s+chance\\b|how\\s+about\\b|let's\\b|let\\s+us\\b)"


## Whether [param heard]'s words could ask her to do one of the things offered her (960, the coordinator's
## row on transcript 6: asked the way, her [DO: 1] or [DO: 2] stepped her aside or set her searching in one
## answer in six to eight, on main as on the guide's take). Words only, no model call: a question that asks
## nothing of her is not a request; any other line, and a request put as a question, may be. No words: as before.
static func asks_errand(heard: String) -> bool:
	var words := _quoted(heard).strip_edges()
	if words.is_empty():
		return true
	if RegEx.create_from_string(ERRAND_REQUEST).search(words) != null:
		return true
	return not (words.ends_with("?") or RegEx.create_from_string(ERRAND_QUESTION).search(words) != null)


## Her refusal at the head of her line (964): "No", "I won't", "I can't",
## "I'd rather not"; an order she turns down is not started for her.
const REFUSES := "(?i)^\\W*(no|nope|nah)\\b|\\b(won't|will not|can't|cannot|can not|rather not|not going to)\\b"


## The one errand of [param offered] her player's words in [param heard]
## plainly order (964, voice's table, companion_traits.json "orders"), or -1:
## none, or more than one fits. Per sentence: her name and a comma first
## dropped, then one or two request heads ("can you", "please"); the
## errand's words must lead what is left, its "with" word be in the
## sentence. A chest word makes it the chest's, a door word the door's;
## a fetch names the item (a word of its name of four letters or more, by
## its first five); a look narrows by a compass word said. A sentence led
## by "don't", "no" or "let's", or holding "later", orders nothing.
func ordered(heard: String, offered: Array) -> int:
	var table: Dictionary = CompanionCard.tables().get("orders", {})
	if table.is_empty() or offered.is_empty():
		return -1
	var compass := RegEx.create_from_string(COMPASS_WORD)
	var fits: Dictionary[int, bool] = {}
	var own := _name_of(self).to_lower()
	for sentence in _sentences(_quoted(heard)):
		var text := sentence.to_lower().replace("’", "'").strip_edges()
		text = RegEx.create_from_string("^[^a-z]+").sub(text, "")
		if text.begins_with(own + ","):
			text = text.substr(own.length() + 1).strip_edges()
		if table.get("never_heads", []).any(func(word: String) -> bool: return _leads(text, word)) \
				or table.get("never_words", []).any(func(word: String) -> bool: return RegEx.create_from_string("\\b%s\\b" % _escaped(word)).search(text) != null):
			continue
		for i in 2:
			for head: String in table.get("heads", []):
				if _leads(text, head):
					text = text.substr(head.length()).strip_edges()
					break
		var chest := RegEx.create_from_string("\\bchests?\\b").search(text) != null
		var door_words: Array = table.get("door", {}).get("with", [])
		var door := door_words.any(func(word: String) -> bool: return RegEx.create_from_string("\\b%ss?\\b" % _escaped(word)).search(text) != null)
		for kind: String in ["make_way", "search", "open_chest", "door", "fetch", "look"]:
			var row: Dictionary = table.get(kind, {})
			var led: Array = row.get("words", []).filter(func(words: String) -> bool: return _leads(text, words))
			if led.is_empty() or kind == "search" and chest or kind == "open_chest" and (not chest or door) or kind == "door" and (not door or chest):
				continue
			var said_way := compass.search(text)
			for k in offered.size():
				var offer: Dictionary = offered[k]
				var verb := str(offer.get("verb", ""))
				var fit := false
				match kind:
					"door":
						var how := str(led[0])
						fit = verb == "open" and how == "open" or verb == "close" and how in ["close", "shut"] \
								or how in ["get", "hold"] and (verb == "hold_door" or verb in ["open", "close"] and offer.has("door"))
					"fetch":
						fit = verb == "fetch" and _names_item(text, str(offer["item"]))
					"look":
						var way := compass.search(str(offer.get("words", "")))
						fit = verb == "look" and (said_way == null or way != null and way.get_string() == said_way.get_string())
					_:
						fit = verb == kind
				if fit:
					fits[k] = true
	return fits.keys()[0] if fits.size() == 1 else -1


## Whether [param text] begins with the words [param words], whole.
static func _leads(text: String, words: String) -> bool:
	return RegEx.create_from_string("^%s\\b" % _escaped(words)).search(text) != null


## Whether [param text] names item [param id] (964, voice's rule): its name,
## or any word of it four letters or longer, matched on its first five.
static func _names_item(text: String, id: String) -> bool:
	var name := Items.name_of(id).to_lower().trim_prefix("the ")
	if name in text:
		return true
	for word in name.replace("'s", "").split(" ", false):
		if word.length() >= 4 and RegEx.create_from_string("\\b%s" % _escaped(word.left(5))).search(text) != null:
			return true
	return false


## The names she answers to (796, release's ask): her label, the name shown,
## and her node's, should it differ (a quick re-place makes it "Rhea2").
static func names_of(entity: GridEntity) -> Array[String]:
	var names: Array[String] = []
	for each: String in [entity.label, String(entity.name)]:
		if not each.is_empty() and not names.has(each):
			names.append(each)
	return names


## Whether [param words] name [param entity] by any name she answers to.
static func named_by(words: String, entity: GridEntity) -> bool:
	return names_of(entity).any(func(each: String) -> bool: return _named(words, each))


## Whether [param who], a name typed, is one [param entity] answers to.
static func answers_to(entity: GridEntity, who: String) -> bool:
	return names_of(entity).any(func(each: String) -> bool: return each.to_lower() == who.to_lower())


static func _named(words: String, who: String) -> bool:
	return not who.is_empty() and RegEx.create_from_string("(?i)\\b%s\\b" % who).search(words) != null


## The others in her zone and within her hearing [param heard] names (not
## her, not who said it): the ones it may have been said to. One named who
## is away ("Where is Bo?") was spoken of, not to (803 amended (9)'s fix).
func _others_named(heard: String) -> Array[String]:
	var words := _quoted(heard)
	var speaker := heard.get_slice(" ", 0)
	var named: Array[String] = []
	for entity in World.get_entities():
		if entity != self and entity.spawned and (entity is Player or entity is Companion) and entity.zone == zone \
				and World.distance(tile, entity.tile) <= HEARING_RANGE:
			var who := _name_of(entity)
			if who != speaker and _named(words, who):
				named.append(who)
	return named


## Whom [param heard] was for, as far as the server can tell: "her" (her
## name; or her player's words, a quick phrase's meaning, with no one else
## near), "other" (names someone else, not her), "open" (names no one,
## others near), "" for nothing heard.
func addressed_to(heard: String) -> String:
	if heard.is_empty():
		return ""
	if _says_name(heard) or not "\"" in heard:
		return "her"
	if not _others_named(heard).is_empty():
		return "other"
	if heard.begins_with(keeper_name() + " ") and others_near().is_empty():
		return "her"
	return "open"


## The nearest of each kind of thing she can see now: kind -> {at, point,
## open (a door's)}. Fire, water, stairs, ledges, torches, crates,
## boulders, carts, doors.
func sightings() -> Dictionary[String, Dictionary]:
	var seen: Dictionary[String, Dictionary] = {}
	for cell in _cells_within(PERCEPTION_RANGE):
		# What is there first, seen only where something is (785: the line of
		# sight to every cell, every MEMORY_EVERY ticks, was most of her turn).
		var kinds: Array[String] = []
		if World.is_fire(cell):
			kinds.append("fire")
		if World.is_water(cell) or World.is_ford(cell):  # A ford is floor, but water to her eyes (776).
			kinds.append("water")
		if World.stair_at(cell) != Vector2i.ZERO:
			kinds.append("stair")
		if World.is_torch(cell):
			kinds.append("torch")
		if World.is_walkable(cell) and _ledge_at(cell) != 0:
			kinds.append("ledge")
		var entity := World.get_entity_at(cell)
		if entity != null and entity.pushable and entity.spawned:
			kinds.append(object_word(entity))
		elif entity is Chest and entity.spawned and not chest_kind(entity).is_empty():
			kinds.append(chest_kind(entity))  # Drawn as nothing, not there (734 amended (7)); a shop's, its counter (TASK 74).
		if kinds.is_empty() or not _sees(cell):
			continue
		for kind in kinds:
			if not seen.has(kind):
				seen[kind] = {"at": cell, "point": Vector2(cell)}
	for door: Door in World.get_doors():
		var sides := Terrain.edge_cells(door.key)
		if World.distance(tile, sides[0]) > PERCEPTION_RANGE + 1:
			continue  # Far off: never near enough (785).
		var near: Vector2i = sides[0] if _nearer(sides[0], sides[1]) else sides[1]
		if World.distance(tile, near) <= PERCEPTION_RANGE and (_sees(sides[0]) or _sees(sides[1])):
			if not seen.has("door") or _nearer(near, seen["door"]["at"]):
				seen["door"] = {"at": near, "point": Vector2(sides[0] + sides[1]) / 2.0, "open": door.is_open()}
	return seen


## Notes where she has seen each kind of thing, now: her memory of the zone.
func _remember_sights() -> void:
	var seen := sightings()
	for kind: String in seen:
		_memory[kind] = seen[kind]
		_memory[kind]["tick"] = World.tick


## What she knows of each of [param kinds] (what her player's words
## mentioned): in sight, where it is; remembered, where and how long ago;
## sensed, from where; else that she has not seen one here, never that
## there is none.
func knowledge_of(kinds: Array[String]) -> String:
	const NAMES := {"fire": "fire", "water": "water", "stair": "a stair", "ledge": "a ledge", "torch": "a torch",
		"crate": "a crate", "boulder": "a boulder", "cart": "a cart", "chest": "a chest", "counter": COUNTER_WORD, "door": "a door"}
	var seen := sightings()
	var sentences: Array[String] = []
	var unseen := 0
	for kind in kinds:
		var word: String = NAMES.get(kind, "a " + kind)
		if seen.has(kind):
			var where := "where you stand" if seen[kind]["at"] == tile else _paces_toward(seen[kind]["point"])
			var state := ", %s" % ("open" if seen[kind]["open"] else "closed") if kind == "door" else ""
			sentences.append("%s is %s%s." % [word.capitalize() if word == "fire" or word == "water" else word[0].to_upper() + word.substr(1),
				where, state])
		elif _memory.has(kind):
			var ago := (World.tick - int(_memory[kind]["tick"])) / float(World.TICK_RATE)
			var when := "just now" if ago < 20.0 else "a little while ago" if ago < 120.0 else "a while ago"
			sentences.append("You saw %s %s %s." % [word, _paces_toward(_memory[kind]["point"]), when])
		elif kind == "fire" and World.heat_at(tile) >= HEAT_FELT and not World.heat_from(tile).is_empty():
			sentences.append("You feel heat from the %s, from something you cannot see." % World.heat_from(tile))
		else:
			unseen += 1
	if unseen > 0:
		sentences.append(("%s mentioned something you haven't seen, so you don't know whether it exists. A plain no would "
			+ "claim you know it isn't there, which you don't. Find out what %s means, or offer to look for it, in your own "
			+ "words.") % [keeper_name(), keeper_name()])
	return " ".join(sentences)


## What she carries, in a sentence: her lantern, what is in her hands, what
## she wears and what is in her pack (722: the pack is World.pack_slots, 819).
func carried() -> String:
	var items: Array[String] = []
	var held: Array[String] = []
	var wearing: Array[String] = []  # The armour and the worn slots' things (788).
	for i in slots.size():
		if slots[i].is_empty():
			continue
		if Items.is_pack(i):
			items.append("a " + Items.name_of(slots[i]))
		elif i == Items.RIGHT_HAND or i == Items.LEFT_HAND:
			held.append("a " + Items.name_of(slots[i]))
		elif Items.WORN.has(i):
			wearing.append(Items.name_of(slots[i]))
	var pack := "nothing" if items.is_empty() else ", ".join(items)
	var worn := ""  # Voice's commas: "robes, a hood and soft boots".
	if wearing.size() == 1:
		worn = " You wear %s." % wearing[0]
	elif wearing.size() > 1:
		worn = " You wear %s and %s." % [", ".join(wearing.slice(0, wearing.size() - 1)), wearing[-1]]
	var hands := ("" if held.is_empty() else " In your hands: %s." % " and ".join(held)) + worn
	if emit_light > 0.0:
		return "You carry a lantern, and in your pack %s.%s" % [pack, hands]
	return "In your pack you carry %s.%s" % [pack, hands]


## Who else is in her zone, where, and who is near enough to hear: the other
## players and their companions, compass and paces ("Bo is 4 paces to the
## north-east, near enough to hear. Nix, who travels with Bo, ...").
func others_here() -> String:
	var parts: Array[String] = []
	var near := 0
	for entity in friends_seen():
		var close := World.distance(tile, entity.tile) <= HEARING_RANGE
		near += 1 if close else 0
		parts.append("%s is %s, %s" % [friend_words(entity), _paces_toward(Vector2(entity.tile)), "near enough to hear" if close else "too far to hear"])
	if parts.is_empty():
		return "No one else is here."
	return "Friends near you: %s.%s" % ["; ".join(parts), "" if near > 0 else " No one else is near enough to hear."]


## Those she sees who are friends (decision 381, Jeff: "the same as enemies
## but marked as friendly"): other players, other companions and the
## town's residents, by Senses' sight as a monster is seen, within
## PERCEPTION_RANGE; never a threat to her hands. Nearest first.
func friends_seen() -> Array[GridEntity]:
	var out: Array[GridEntity] = []
	for entity in World.get_entities():
		if entity == self or entity == keeper or not entity.spawned or not (entity is Player or entity is Companion or entity is Resident):
			continue
		if World.distance(tile, entity.tile) <= PERCEPTION_RANGE and senses.sees(entity):
			out.append(entity)
	out.sort_custom(func(a: GridEntity, b: GridEntity) -> bool: return World.distance(tile, a.tile) < World.distance(tile, b.tile))
	return out


## A friend out of her sight (803 amended (9)'s fix; the coordinator: no
## stale direction shown her to be stopped repeating): her exchange's
## "[X came into sight, ...]" notes of them go, once. Gone from her zone
## (or from the world), they are forgotten too, and told again on coming
## back into sight.
func _forget_sighting(id: int) -> void:
	var who := _known_friends[id]
	if not who.is_empty():
		var lead := "[%s came into sight" % who
		_exchange.assign(_exchange.filter(func(turn: Dictionary) -> bool:
			return not (turn["role"] == "user" and str(turn["speaker"]).is_empty() and str(turn["text"]).begins_with(lead))))
		_known_friends[id] = ""
	var body: Object = instance_from_id(id)
	if body == null or not is_instance_valid(body) or not (body as GridEntity).spawned or (body as GridEntity).zone != zone:
		_known_friends.erase(id)


## A friend by name: a companion with whom she travels, a resident with
## their trade ("Snagfin the smith").
func friend_words(entity: GridEntity) -> String:
	if entity is Companion:
		return "%s, who travels with %s," % [_name_of(entity), (entity as Companion).keeper_name()]
	if entity is Resident:
		var body := entity as Resident
		var who := body.person if not body.person.is_empty() else _name_of(entity)
		return "%s the %s" % [who, body.trade] if not body.trade.is_empty() else who
	return _name_of(entity)


## Her player's line to her, heard and kept (her talk, when they last spoke)
## with no answer of her voice's: owner_spoke's first half; Main's alone for a
## line her first steps answered with a deck's (decision 945).
func heard_only(text: String) -> void:
	_keeper_spoke_tick = World.tick
	_heard.append({"text": text, "tick": World.tick, "speaker": keeper_name()})
	_talked("%s: %s" % [keeper_name(), text])


## A quick phrase ([param phrase], 1-4) sets its stance at once
## (PHRASE_STANCES) and stands as the instruction; her voice still answers
## it, but its stance, if any, is not taken.
func owner_spoke(text: String, phrase := 0) -> void:
	heard_only(text)
	var meaning := meaning_of(text, keeper_name())
	var heard := meaning if not meaning.is_empty() else "%s just said to you: \"%s\"" % [keeper_name(), text]
	var told := talk_told(text)
	if not told.is_empty():
		_talk_set(told)
	elif addressed_to(heard) != "other":
		_reply_came("said")
	if meaning.is_empty():
		_add_turn("user", text)
	else:
		_narrate("%s calls out to you. %s" % [keeper_name(), meaning])
	if PHRASE_STANCES.has(phrase) or not meaning.is_empty():
		var was_engaged := _quarry != null and apex(_quarry) and _apex_engaged(_quarry)
		_quarry = _quarry_called() if PHRASE_STANCES.get(phrase, -1) == Stance.PRESS or text.strip_edges() == "Get them!" else null
		if _quarry != null and apex(_quarry) and not was_engaged:
			# Her player's word sends her at an apex (780 amended (5), order wins): wary, she goes.
			_apex_broke = false
			var ordered := apex_lines(_quarry, "ordered")
			_say(ordered[World.tick % ordered.size()], true, false, Weight.REPLY)
	if phrase == 0 and _sleeping.has("asked_at") and _answered_watch(text):
		_ask_voice("%s just spoke to you." % keeper_name(), heard, false, true)
		return
	var read := order_in(text, keeper.slots if _alive(keeper) else ([] as Array[String]), slots) if phrase == 0 else {}
	if _rest_offer_at >= 0:
		# Her ask to rest answered (616 amended (3)): a yes takes it; any
		# other words, his own order among them, let it lapse.
		if phrase == 0 and read.is_empty() and RegEx.create_from_string(Guide.AGREES).search(text) != null:
			read = {"verb": "rest"}
		_rest_offer_at = -1
	if not read.is_empty() and obey(read, text):
		_ask_voice("%s just spoke to you." % keeper_name(), heard, false, true)
		return
	if phrase == 0 and read.is_empty() and _fish_hint(text):
		return
	if PHRASE_STANCES.has(phrase):
		_serial += 1
		var wanted: int = PHRASE_STANCES[phrase]
		_set_stance(wanted, _serial, "phrase")
		_called_off(_serial)
		_instruction = heard
		_instruction_tick = World.tick
		_instruction_stance = STANCE_NAMES[wanted]
		_log({"kind": "stance", "companion": _name_of(self), "mind": "phrase", "trigger": "quick phrase %d: %s" % [phrase, text],
			"stance": STANCE_NAMES[wanted], "outcome": "applied", "note": "a quick phrase: its stance at once, standing as the instruction"})
	if told == "less":
		_quiet_focus = TALK_LESS_ACK % keeper_name()
	elif not in_fight() and RegEx.create_from_string(HINT_ASK).search(text.to_lower()) != null:
		var clue := next_clue()
		if not clue.is_empty():
			_quiet_focus = CLUE_FOCUS % clue  # Asked (813 amended (2)): never offered unasked.
	if phrase == 0 and addressed_to(heard) == "other":
		# Her player's words to someone else by name, not her (803 amended (9),
		# playtest's voice_players: the model answered past VOICE_FOR_OTHER):
		# in her exchange, unanswered.
		_quiet_focus = ""
		_log({"kind": "voice", "companion": _name_of(self), "trigger": "%s just spoke to you." % keeper_name(), "outcome": "not asked",
			"note": "her player's words named another, not her"})
		return
	_ask_voice("%s just spoke to you." % keeper_name(), heard, false, PHRASE_STANCES.has(phrase))
	_quiet_focus = ""


## The plate cell she goes to (813 amended (2)): of her zone's plate sets, a cell
## nothing else stands on, the set her player already holds first, then
## one in her player's laid room, then the nearest; NO_CELL for none.
func plate_for_me() -> Vector2i:
	var here: Zone = World.zones.get(zone)
	if here == null:
		return World.NO_CELL
	var best := World.NO_CELL
	var best_key := 0
	var room := keeper_room()
	for plate: Dictionary in here.plates:
		var cells: Array = plate.get("cells", [])
		var other_held := false  # Another plate of the set held (by weight, 813 amended (3)), not by her.
		for k in cells.size():
			var holder := World.plate_holder(here, plate, k)
			other_held = other_held or holder != null and holder != self
		for cell: Vector2i in cells:
			var body := World.plate_body(here, cell)
			if body != null and body != self:
				continue
			var key := (0 if other_held else 100000) + (0 if not room.is_empty() and str(plate.get("room", "")) == room else 10000) + World.distance(tile, cell)
			if best == World.NO_CELL or key < best_key:
				best = cell
				best_key = key
	return best


## The laid room of a cell of her zone (Main's, 813 amended (2); Level.laid_room_at), "" for none.
var room_of := Callable()


## Her player's laid room now, "" for none.
func keeper_room() -> String:
	return str(room_of.call(keeper.tile)) if room_of.is_valid() and _alive(keeper) else ""
## The unfound secrets of her player's room (Main's, 813 amended (2)): [{id, clues}],
## Level.secrets_of less those her player has searched.
var secrets_here := Callable()
## Which clue of each secret she has given: {zone/id: n}.
var _clues_given := {}
## Fishing (805 amended (5)): asked (order "fish") or beside her player as
## they fish; where she stands to fish; the rod's swap to undo ({rod_slot,
## hand}); her player's cast she has joined (its start tick); the game day
## she last wished for a rod.
var fish_spot := World.NO_CELL
var _fish_put := {}
var _fish_joined := -1
## Her last cast's end, and her last catch spoken of (ticks).
var _fish_last_end := -100000
var _fish_said := -100000
var _fish_spell_spoken := false
var _fish_wish_day := -1
var _fish_asked := false
## Her own start (805 amended (14)): where her player stands and since when;
## her start lines' days; the cell they stood on when they told her to stop
## (no start of her own there till they move); a cast broken off for a
## danger, to take up again ({spot, asked}); her last danger word (tick).
var _still_tile := World.NO_CELL
var _still_since := 0
## Her water lines' memory (805 amended (22)): Main shares her record's
## "water_lines" here ({self_days: {line: day}, sit_day, sit_said: [lines]}),
## so a travel, which spawns her as a new node from her record, keeps it; a
## record from before it has none, and starts as never said.
var water_lines: Dictionary = {}
var _fish_self_days: Dictionary:
	get:
		return water_lines.get_or_add("self_days", {})
	set(value):
		water_lines["self_days"] = value
var _fish_sit_day: int:
	get:
		return int(water_lines.get("sit_day", -100))
	set(value):
		water_lines["sit_day"] = value
var _fish_hint_day := -1
var _fish_declined := World.NO_CELL
var _fish_resume := {}
var _fish_danger_said := -100000
var _fish_was_on := false
var _fish_cannot_days := {}
## Her rest ask (616 amended (3)): asked this hurt spell; the tick of the
## standing offer (-1 none); the tick a hostile was last in her sight; her
## player's cell and since when, for his staying by her.
var _rest_asked := false
var _rest_offer_at := -1
var _calm_since := 0
var _rest_still_tile := World.NO_CELL
var _rest_still_since := 0
## Left to it (780 amended (32)): broken off to go to her player; the tick he
## last fought from anywhere; her cell and since when, for a cornered stop.
var _left_broke := false
var _keeper_fought := -100000
## Her leash (957): foes let go past it (instance id -> true, while they stay past it), those her
## line was said for (once a foe), and the last blow on her: its tick and who struck it.
var _let_go: Dictionary = {}
var _let_go_said: Dictionary = {}
var _struck_at := -100000
var _struck_from: GridEntity = null
var _left_still_tile := World.NO_CELL
var _left_still_since := 0


## The next clue of the first secret unfound in her player's room (813 amended (2)):
## vague, then its side, then plain; the last again after. "" for none.
func next_clue() -> String:
	if not secrets_here.is_valid():
		return ""
	for secret: Variant in secrets_here.call():
		if not secret is Dictionary:
			continue
		var clues: Array = secret.get("clues", [])
		if clues.is_empty():
			continue
		var key := "%s/%s" % [zone, str(secret.get("id", ""))]
		var n := int(_clues_given.get(key, 0))
		_clues_given[key] = mini(n + 1, clues.size())
		return str(clues[mini(n, clues.size() - 1)])
	return ""


## A sealed tomb just opened near her (813 amended (2), Main's from room_solved): her
## voice is told it, with her player or by them.
## The slot of a rod she carries (a hand's first), -1 if none (805 amended (5)).
func _rod_slot() -> int:
	var hand := World.rod_hand(self)
	if hand >= 0:
		return hand
	for slot in slots.size():
		if not slots[slot].is_empty() and Items.def(slots[slot]).get("use") == "fish":
			return slot
	return -1


## The water cell nearest [param cell] within World.FISH_REACH, NO_CELL if none.
static func _water_by(cell: Vector2i) -> Vector2i:
	var best := World.NO_CELL
	var near := 1 << 30
	for dy in range(-World.FISH_REACH, World.FISH_REACH + 1):
		for dx in range(-World.FISH_REACH, World.FISH_REACH + 1):
			var at := cell + Vector2i(dx, dy)
			if World.fishes(at) and dx * dx + dy * dy < near:  # Not a well (805 amended (11)).
				near = dx * dx + dy * dy
				best = at
	return best


## A free dry cell within FISH_SEEK of [param near] she could fish from:
## water within reach, a fishing place's (its stock is never a gate, 805
## amended (14), economy's: past a party's share the bite thins, it never
## stops); the one nearest [param near] but not on it (beside her player),
## NO_CELL if none; [param nearest_her]: the one nearest her (a walk's bank,
## 551 amended (3)).
func fish_spot_near(near: Vector2i, nearest_her := false) -> Vector2i:
	var best := World.NO_CELL
	var best_key := 1 << 30
	for dy in range(-FISH_SEEK, FISH_SEEK + 1):
		for dx in range(-FISH_SEEK, FISH_SEEK + 1):
			var cell := near + Vector2i(dx, dy)
			if cell == near or World.is_water(cell) or not (cell == tile or World.is_free(cell)):
				continue
			var water := _water_by(cell)
			var pond := World.pond_at(water, cell) if water != World.NO_CELL else ""
			if pond.is_empty():
				continue
			var key := World.distance(tile, cell) if nearest_her else World.distance(near, cell) * 100 + World.distance(tile, cell)
			if key < best_key:
				best_key = key
				best = cell
	return best


## Whether a cast from [param cell] reaches a fishing place's water (551
## amended (3): where a walk to a pond ends; items' World.fish_refusal is to
## take this over once any water can be fished).
static func castable(cell: Vector2i) -> bool:
	var water := _water_by(cell)
	return water != World.NO_CELL and not World.is_water(cell) and not World.pond_at(water, cell).is_empty()


## Main's lead to water (lead_to_fish): true if she leads or was asked to;
## setting off to water with no name, she says so (803 amended (11)); to a
## fishing place her player has reached, she names it, the name her guide's
## goal carries (803 amended (14)).
func _lead_to_fish_now() -> bool:
	var led := str(lead_to_fish.call())
	if led == "near":
		_say(FISH_NEAR_WATER, true, false, Weight.REPLY)
	elif led == "near_named":
		# The named line only for a goal named (voice's rule): else the plain one.
		if guide != null and guide.goal.get("named", false) and not str(guide.goal.get("name", "")).is_empty():
			_say(FISH_NAMED_LEAD % str(guide.goal["name"]), true, false, Weight.REPLY)
		else:
			_say(FISH_NEAR_WATER, true, false, Weight.REPLY)
	return not led.is_empty()


## Off to [param spot] to fish ([param asked] by her player, else beside them).
func _go_fish(spot: Vector2i, asked: bool) -> void:
	fish_spot = spot
	_fish_asked = asked
	order = "fish"
	_set_stance(Stance.HOLD, _serial, "order")
	hold_tile = spot


## The rod into her right hand (805 amended (5): pc-character's casting clips
## are right-handed). What that hand held, her weapon, goes to her pack (the
## rod's slot, by the swap), never her off hand: pc-character's poses rest that
## hand by the line. What moved is kept to undo; true with the rod in her right hand.
func _rod_in_hand() -> bool:
	if World.rod_hand(self) == Items.RIGHT_HAND:
		return true
	var rod := _rod_slot()
	if rod < 0:
		return false
	var held := slots[Items.RIGHT_HAND]
	var held_at := rod  # By the swap below.
	if not held.is_empty() and rod == Items.LEFT_HAND:
		# The rod in her off hand: her weapon to her pack first, not across.
		held_at = -1
		for slot: int in Items.pack_slots_of(slots):
			if slot < slots.size() and slots[slot].is_empty():
				held_at = slot
				break
		if held_at < 0 or not World.try_transfer(self, self, Items.RIGHT_HAND, self, held_at):
			return false
	if not World.try_transfer(self, self, rod, self, Items.RIGHT_HAND):
		if held_at != rod:
			World.try_transfer(self, self, held_at, self, Items.RIGHT_HAND)
		return false
	_fish_put = {"rod_slot": rod, "held": held, "held_at": held_at if not held.is_empty() else -1}
	return World.rod_hand(self) == Items.RIGHT_HAND


## The rod back where it came from and her weapon back in her right hand,
## first thing on reeling in (805 amended (5)).
func _rod_away() -> void:
	if _fish_put.is_empty():
		return
	var held := str(_fish_put["held"])
	var at := int(_fish_put["held_at"])
	# Its own slot if still empty (or her weapon's, by the swap); a catch may
	# have filled it, so else her pack's first free slot.
	var back := int(_fish_put["rod_slot"])
	if not (slots[back].is_empty() or (back == at and slots[back] == held)):
		back = -1
		for slot: int in Items.pack_slots_of(slots):
			if slot < slots.size() and slots[slot].is_empty():
				back = slot
				break
	if back < 0 or not World.try_transfer(self, self, Items.RIGHT_HAND, self, back):
		return  # No room: the rod stays in hand, kept to put away later.
	if not held.is_empty() and slots[Items.RIGHT_HAND] != held and at >= 0 and at < slots.size() and slots[at] == held:
		World.try_transfer(self, self, at, self, Items.RIGHT_HAND)
	_fish_put = {}


## Done fishing: reeled in, the rod away, her order lifted.
func _stop_fishing() -> void:
	if not fishing.is_empty() and not fishing.has("over") and str(fishing.get("state", "")) in ["cast", "wait", "bite"]:
		World.try_fish(self)  # Again while casting: reels in.
	_rod_away()
	if order == "fish":
		order = ""
		_set_stance(DEFAULT_STANCE, _serial, "order")
	fish_spot = World.NO_CELL
	_fish_asked = false


## Each tick (805 amended (5)): beside her player as they cast, she casts
## too if she has a rod and all is safe, once per cast of theirs (no rod:
## once a game day she wishes she had one); asked, or of her own (805
## amended (14): her player still beside a fishing place), she keeps casting
## till told to stop. Her player gone past FISH_NEAR and she leaves it; a
## danger (_fish_danger) and she reels in, says so, and takes it up again
## once it is gone. When her cast is refused she says why (_fish_cannot).
func _tend_fish() -> void:
	if not _alive(keeper):
		if order == "fish":
			_stop_fishing()
		_fish_resume = {}
		return
	if keeper.tile != _still_tile:
		_still_tile = keeper.tile
		_still_since = World.tick
		_fish_declined = World.NO_CELL
	if _fish_was_on and order != "fish" and _fish_resume.is_empty():
		_fish_declined = keeper.tile  # Told off it, or another order: none of her own here till they move.
	_fish_was_on = order == "fish"
	var theirs: Dictionary = keeper.fishing
	if order == "fish":
		var pond := World.pond_at(_water_by(fish_spot), fish_spot) if fish_spot != World.NO_CELL else ""
		var rodless := _rod_slot() < 0 and _fish_put.is_empty()
		if not pond.is_empty() and _fish_danger():
			_fish_resume = {"spot": fish_spot, "asked": _fish_asked}
			var casting := not fishing.is_empty() and not fishing.has("over")
			_stop_fishing()
			_fish_was_on = false
			if (casting or tile == fish_spot) and World.tick - _fish_danger_said >= FISH_DANGER_GAP_S * World.TICK_RATE:
				_fish_danger_said = World.tick
				_say(FISH_DANGER, true, true)
			_log({"kind": "order", "companion": _name_of(self), "mind": "hands", "trigger": "danger", "outcome": "reeled in",
				"note": "a hostile near or coming: fishing again once it is gone"})
			return
		if World.distance(tile, keeper.tile) > FISH_NEAR or pond.is_empty() \
				or (not _fish_asked and theirs.is_empty() and fishing.is_empty()):
			_stop_fishing()
			return
		if tile != fish_spot or not fishing.is_empty():
			return
		if rodless:
			World.face(self, (_water_by(tile) - tile).sign())  # Company at the water, no cast of her own (ruling C).
			return
		if not _rod_in_hand():
			_fish_cannot("no_hand")
			_stop_fishing()
			return
		var water := _water_by(tile)
		World.face(self, (water - tile).sign())
		var no := World.fish_refusal(self)
		if not World.try_fish(self):
			_fish_cannot(no)
			_stop_fishing()
		return
	if not order.is_empty():
		_fish_resume = {}
		return
	if not fishing.is_empty() or World.tick % DEED_EVERY != 0:
		return
	if not _fish_resume.is_empty():
		var at: Vector2i = _fish_resume["spot"]
		if guide != null or World.distance(keeper.tile, at) > FISH_NEAR:
			_fish_resume = {}
		elif _fish_danger():
			return
		else:
			var again := bool(_fish_resume["asked"])
			_fish_resume = {}
			_go_fish(at, again)  # It is gone: she takes it up again (805 amended (14)).
			_fish_was_on = true
			return
	_rod_away()
	if _fish_self_start():
		return
	if str(theirs.get("state", "")) != "cast" or World.distance(tile, keeper.tile) > FISH_NEAR:
		return
	var their_cast := int(World._fishing.get(keeper, {}).get("from", -1))
	if their_cast < 0 or their_cast == _fish_joined or _fish_danger():
		return
	_fish_joined = their_cast
	if _rod_slot() < 0:
		var day := Townsfolk.day_of(World.steps)
		if day != _fish_wish_day and _say(FISH_WISH, true, false, Weight.IDLE):
			_fish_wish_day = day  # Counted only once said (805 amended (15)): the hush drops a line.
		return
	var spot := fish_spot_near(keeper.tile)
	if spot != World.NO_CELL:
		_go_fish(spot, false)
		_fish_was_on = true


## A danger to fishing (805 amended (14), the coordinator's numbers): a fight,
## a hostile within FISH_DANGER_NEAR of her or her player, or one in sight
## going for either of them.
func _fish_danger() -> bool:
	if in_fight() or _hostile_within(FISH_DANGER_NEAR):
		return true
	for entity in World.get_entities():
		var monster := entity as Monster
		if monster != null and is_instance_valid(monster.target) and (monster.target == self or monster.target == keeper) \
				and _hostile(monster) and World.distance(tile, monster.tile) <= SIGHT_RANGE:
			return true
	return false


## Her own start (805 amended (14)): her player still FISH_STILL_S within
## FISH_STILL_NEAR of her, not on a walk she leads, nor where they told her
## to stop, nothing near to fear, and a bank cell within FISH_NEAR of them.
## With a rod she fishes (a FISH_SELF line not said today, else silent); with
## none she keeps them company at the water (FISH_SIT, rarely). True if she went.
func _fish_self_start() -> bool:
	if guide != null or keeper.tile == _fish_declined or not keeper.fishing.is_empty() \
			or World.tick - _still_since < FISH_STILL_S * World.TICK_RATE \
			or World.distance(tile, keeper.tile) > FISH_STILL_NEAR:
		return false
	var spot := fish_spot_near(keeper.tile)
	if spot == World.NO_CELL or World.distance(spot, keeper.tile) > FISH_NEAR or _fish_danger():
		return false
	_go_fish(spot, true)
	_fish_was_on = true
	var day := Townsfolk.day_of(World.steps)
	var line := ""
	if _rod_slot() < 0:
		if day - _fish_sit_day >= FISH_SIT_DAYS:
			line = _fish_sit_next()
	else:
		for each: String in FISH_SELF:
			if int(_fish_self_days.get(each, -1)) != day:
				line = each
				break
	if not line.is_empty() and _say(line, true, false, Weight.IDLE):
		# Counted only once said (805 amended (15)): within the hush after a
		# fight the line is dropped, and kept for her next start.
		if line in FISH_SIT_LINES:
			_fish_sit_day = day
			(water_lines.get_or_add("sit_said", []) as Array).append(line)
		else:
			_fish_self_days[line] = day
	_log({"kind": "order", "companion": _name_of(self), "mind": "hands", "trigger": "still by the water",
		"outcome": "fish" if _rod_slot() >= 0 else "company", "note": "of her own: her player stood by a fishing place"})
	return true


## Her next sit line (805 amended (22)): the first of FISH_SIT_LINES not
## said since the deck was last round; all said, the deck starts again.
func _fish_sit_next() -> String:
	var said: Array = water_lines.get("sit_said", [])
	for line: String in FISH_SIT_LINES:
		if not line in said:
			return line
	water_lines["sit_said"] = []
	return FISH_SIT_LINES[0]


## Words of fishing in [param text] no ask matched (805 amended (14)): with a
## rod of hers or the pond want, a pond she would lead them to
## (fish_lead_place) and no fishing water near, FISH_ASK_HINT, once a game
## day; never at the bank, and never more. True if she said it.
func _fish_hint(text: String) -> bool:
	var day := Townsfolk.day_of(World.steps)
	if day == _fish_hint_day or not _alive(keeper) or in_fight() or not fish_lead_place.is_valid() \
			or RegEx.create_from_string(FISH_LIKE).search(text.to_lower()) == null:
		return false
	if fish_spot_near(keeper.tile) != World.NO_CELL:
		return false
	var place: Dictionary = fish_lead_place.call()
	if place.is_empty() or not (_rod_slot() >= 0 or place.has("want")):
		return false
	if not _say(FISH_ASK_HINT, true, false, Weight.REPLY):
		return false  # Dropped by the hush (805 amended (15)): not counted.
	_fish_hint_day = day
	_log({"kind": "voice", "companion": _name_of(self), "trigger": text, "outcome": "hint",
		"note": "words of fishing no ask matched, far from water: how to ask, once a day"})
	return true


## Hostiles going for her: next to her, or a monster in sight set on her.
func _going_for_her() -> Array[GridEntity]:
	var out: Array[GridEntity] = []
	for entity in World.get_entities():
		if not _hostile(entity) or entity.zone != zone:
			continue
		var d := World.distance(tile, entity.tile)
		if d == 1 or d <= SIGHT_RANGE and (entity as Monster).target == self:
			out.append(entity)
	return out


## Whether a hostile is within [param reach] of her (not of her player).
func _hostile_near_her(reach: int) -> bool:
	for entity in World.get_entities():
		if _hostile(entity) and entity.zone == zone and World.distance(tile, entity.tile) <= reach:
			return true
	return false


## A blow anywhere (World.entity_damaged): her player's on a monster is his
## part in a fight (780 amended (32)).
func _on_struck_any(entity: GridEntity, _amount: int, source: GridEntity, _cause: StringName) -> void:
	if source != null and source == keeper and entity is Monster:
		_keeper_fought = World.tick
	if entity == self and source != null:
		_struck_at = World.tick  # Her leash's (957): a foe hurting her from out of her reach.
		_struck_from = source


## A shot anywhere (World.loosed): her player's, hit or miss, is his part.
func _on_loosed_any(by: GridEntity, _angle: float, _step: int) -> void:
	if by != null and by == keeper:
		_keeper_fought = World.tick


## Whether she is broken off to go to her player, left to a losing fight
## (780 amended (32)); breaks off when the rule says so, saying BREAK_LEFT.
## From an apex the break is its berth's (_apex_broke), and false here.
func _left_to_it() -> bool:
	if _alive(keeper) and (keeper.raised == "draw" or is_instance_valid(keeper.action_target) and _hostile(keeper.action_target)):
		_keeper_fought = World.tick  # Drawing, or set on one: his fight too.
	if not _left_broke and (max_hp <= 0 or float(hp) / max_hp >= LEFT_BELOW):
		return false  # The common case, before any look round.
	var on_her := _going_for_her()
	if _left_broke:
		# Kept till she is with him: one that let her go turns her back to it
		# no more than one still at her heels does.
		if not _alive(keeper) or World.is_downed(keeper) or World.distance(tile, keeper.tile) <= LEFT_DONE or not _hostile_near_her(SIGHT_RANGE):
			_left_broke = false
			_log({"kind": "stance", "companion": _name_of(self), "mind": "hands", "trigger": "left to it", "outcome": "rejoined",
				"note": "beside her player again, or nothing going for her: the usual rules again"})
			return false
		return true
	if on_her.is_empty() or not _alive(keeper) or World.is_downed(keeper) or stance == Stance.HOLD or not order.is_empty() \
			or guide != null and guide.going() or max_hp <= 0 or float(hp) / max_hp >= LEFT_BELOW \
			or World.tick - _keeper_fought <= LEFT_FOUGHT_TICKS:
		return false
	var an_apex: GridEntity = null
	for foe in on_her:
		if (foe as Monster).target == keeper or World.distance(keeper.tile, foe.tile) <= LEFT_REACH:
			return false
		if apex(foe):
			an_apex = foe
	_say(BREAK_LEFT[absi(hash(_name_of(self) + str(World.tick))) % BREAK_LEFT.size()], true, true)
	_narrate("%s has gone on and left you to it, and you are losing: you break off and go after them." % keeper_name())
	_log({"kind": "stance", "companion": _name_of(self), "mind": "hands", "trigger": "left to it", "outcome": "broke off",
		"note": "under half, her player gone past %d from what is at her" % LEFT_REACH})
	if an_apex != null:
		_apex_broke = true  # Its berth (780 amended (21)), as when she or her player is low.
		_quarry = null
		return false
	_left_broke = true
	_quarry = null
	_left_still_tile = tile
	_left_still_since = World.tick
	return true


## Her leash in a fight (957): how far from her player she follows a foe ("reach", or "press" when
## he asked her to press); -1 for none (her player not up and in her zone, her hold, an order of his,
## a walk of hers).
func leash() -> int:
	if not _alive(keeper) or keeper.zone != zone or World.is_downed(keeper) or stance == Stance.HOLD \
			or not order.is_empty() or guide != null and guide.going():
		return -1
	var rules := leash_rules()
	return int(rules.get("press", LEASH_PRESS)) if stance == Stance.PRESS else int(rules.get("reach", LEASH_REACH))


## Whether her leash keeps her from chasing [param foe] (957): it stands past the leash from her
## player, and is not his fight (not set on by him, not struck by him in LEFT_FOUGHT_TICKS). One
## within the leash of him, going for him or not, is hers.
func leashed(foe: GridEntity) -> bool:
	var reach := leash()
	if reach < 0 or not _alive(foe) or World.distance(keeper.tile, foe.tile) <= reach or keeper.action_target == foe:
		return false
	var monster := foe as Monster
	return monster == null or monster.struck_by != keeper or World.tick - monster.struck_tick > LEFT_FOUGHT_TICKS


## At her leash, [param foe] past it and out of her reach (957). Going away (not after her or her
## player, or broken for its den: Apex.to_den's walk) she lets it go. Past the leash herself (a
## dodge took her there), or hurt from out of her reach by it, she goes back toward her player.
## Else she holds, closing only while a step keeps her within the leash.
func _at_leash(foe: GridEntity) -> void:
	var monster := foe as Monster
	if monster == null or monster.target != self and monster.target != keeper or monster.get("_wallow_from") != null:
		_let_foe_go(foe)
		return
	var from_him := World.distance(tile, keeper.tile)
	if from_him > leash() or _struck_from == foe and World.tick - _struck_at <= LEFT_FOUGHT_TICKS:
		_step_toward(keeper.tile, true)
	elif from_him < leash():
		_close_in(foe)


## [param foe] let go past her leash (957): she comes to heel, says her "let_go" line (voice's) the
## first time for this foe, and counts it no foe of hers while it stays out there.
func _let_foe_go(foe: GridEntity) -> void:
	var id := foe.get_instance_id()
	if _let_go.size() > 64:
		_let_go.clear()
	if _let_go_said.size() > 64:
		_let_go_said.clear()
	_let_go[id] = true
	current_intent = Intent.FOLLOW
	intent_target = null
	_held_foe = null
	if _let_go_said.has(id):
		return
	_let_go_said[id] = true
	var lines := leash_lines(str(traits.get("temperament", "")))
	if not lines.is_empty():
		_say(str(lines[absi(hash(_name_of(self) + str(World.tick))) % lines.size()]), true, true)
	_log({"kind": "stance", "companion": _name_of(self), "mind": "hands", "trigger": "leash", "outcome": "let go",
		"note": "a foe going away past %d of her player" % leash()})


## Her leash's rules (companion_traits.json "leash").
static func leash_rules() -> Dictionary:
	var t: Variant = CompanionCard.tables().get("leash", {})
	return t if t is Dictionary else {}


## Her "let_go" lines for [param temperament]: the default's and her temperament's own.
static func leash_lines(temperament: String) -> Array:
	var deck: Variant = leash_rules().get("let_go", {})
	if not deck is Dictionary:
		return []
	var out: Array = (deck.get("default", []) as Array).duplicate() if deck.get("default") is Array else []
	if deck.get(temperament) is Array:
		out.append_array(deck[temperament])
	return out


## Broken off (780 amended (32)): to her player at heel, no blow on the way;
## cornered a while with [param foe] next to her, she fights it.
func _go_to_keeper(foe: GridEntity) -> void:
	if tile != _left_still_tile:
		_left_still_tile = tile
		_left_still_since = World.tick
	if foe != null and World.tick - _left_still_since >= LEFT_STUCK_TICKS:
		_fight_or(foe, Intent.FOLLOW)
		return
	current_intent = Intent.FOLLOW
	intent_target = null


## Each tick (616 amended (3)): hurt after a fight, her ask to rest, once a
## hurt spell; the offer it leaves, taken by his staying by her.
func _tend_rest_ask() -> void:
	if _hostile_within(SIGHT_RANGE):
		_calm_since = World.tick
	if _alive(keeper) and keeper.tile != _rest_still_tile:
		_rest_still_tile = keeper.tile
		_rest_still_since = World.tick
	if not ask_rest or max_hp <= 0 or float(hp) / max_hp >= REST_ASK_BELOW:
		_rest_asked = false
		_rest_offer_at = -1
		return
	if _rest_offer_at >= 0:
		if not order.is_empty() or not _alive(keeper) or World.is_downed(keeper) or World.distance(tile, keeper.tile) > REST_LEAVE \
				or World.tick - _rest_offer_at > int(Guide.OFFER_S * World.TICK_RATE) or _calm_since > _rest_offer_at:
			_rest_offer_at = -1
			return
		if World.distance(tile, keeper.tile) <= REST_ASK_NEAR \
				and World.tick - maxi(_rest_still_since, _rest_offer_at) >= REST_ASK_STILL_S * World.TICK_RATE \
				and not (keeper_busy.is_valid() and bool(keeper_busy.call())):
			# He stays by her: she sits to rest, unsaid.
			_rest_offer_at = -1
			order = "rest"
			_rest_heal_at = World.tick + REST_HEAL_TICKS
			_serial += 1
			_set_stance(Stance.HOLD, _serial, "order")
			_narrate("%s stays by you, so you sit down to rest and get your breath back." % keeper_name())
			_log({"kind": "order", "companion": _name_of(self), "mind": "hands", "trigger": "he stayed by her", "outcome": "rest",
				"note": "her ask to rest, taken by his staying"})
		return
	if _rest_asked or not order.is_empty() or not errand.is_empty() or guide != null and guide.going() or asleep \
			or not fishing.is_empty() or _left_broke or not _alive(keeper) or World.is_downed(keeper) \
			or World.distance(tile, keeper.tile) > REST_LEAVE or World.tick - _calm_since < REST_ASK_AFTER_S * World.TICK_RATE:
		return
	if _say(REST_ASK[absi(hash(_name_of(self) + str(World.tick))) % REST_ASK.size()], true, false, Weight.NEEDED):
		_rest_asked = true  # Counted only once said: the hush drops a line.
		_rest_offer_at = World.tick
		_log({"kind": "voice", "companion": _name_of(self), "trigger": "hurt after a fight", "outcome": "asked to rest",
			"note": "once a hurt spell; his yes or his staying by her takes it"})


## Why her cast did not start, said (805 amended (14)): no hand for the rod,
## fished out (until economy's party share lands), no water a cast reaches;
## busy (stunned, a job), unsaid. Each reason once a game day.
func _fish_cannot(why: String) -> void:
	var line: String = {"no_hand": FISH_NO_HAND, "no_rod": FISH_NO_HAND, "fished_out": FISH_FISHED_OUT,
		"no_water": FISH_NO_WATER, "no_fish": FISH_NO_WATER}.get(why, "")
	var day := Townsfolk.day_of(World.steps)
	if not line.is_empty() and int(_fish_cannot_days.get(why, -1)) != day and _say(line, true, false, Weight.NEEDED):
		_fish_cannot_days[why] = day  # Counted only once said (805 amended (15)).
	_log({"kind": "order", "companion": _name_of(self), "mind": "hands", "trigger": "her cast", "outcome": "refused", "note": why})


## A reward of her player's (Main.reward's [param data]) she may react to
## (804 amended (14)): a banner or a big gain, or her own bond's step; not
## what NOTICE_SKIP names, nor a kind she reacted to today. The newest waits.
func noticed(data: Dictionary) -> void:
	var track := str(data.get("track", ""))
	if track in NOTICE_SKIP or not (data.has("banner") or bool(data.get("big", false))):
		return
	var kind := track
	var day := Townsfolk.day_of(World.steps)
	if int(_notice_today.get("day", -1)) != day:
		_notice_today = {"day": day, "kinds": []}
	if kind in _notice_today["kinds"]:
		return
	var who := keeper_name()
	var focus := ""
	if track == "bond":
		if not data.has("step"):
			return
		# Her own line (voice's), never the banner's "You are close to her", which is her player's.
		var tier := str(data.get("step", ""))
		if not NOTICE_BOND_TIERS.has(tier):
			return  # A step up from the cold end is not yet growing closer.
		focus = "You and %s have just grown closer; you are %s %s now. %s" % [who, NOTICE_BOND_TIERS[tier], who, NOTICE_BOND_LEAD]
	else:
		var words := str(data.get("words", ""))
		var of := str(data.get("of", ""))
		var what := ""
		# Voice's: a place's "The" lower mid-sentence; a sentence of the player's
		# quoted as what they saw, so its "your" never reads as hers; no bare banner.
		var mid := of.substr(0, 4).to_lower() + of.substr(4) if of.begins_with("The ") else of
		if track == "explore":
			focus = explore_focus(mid, World.zone.name if World.zone != null else "")
		elif not words.is_empty() and words.left(1) == words.left(1).to_upper() and words.left(1) != words.left(1).to_lower():
			what = "Just now %s saw: \"%s.\"" % [who, words.trim_suffix(".")]
		elif not words.is_empty():
			what = "%s has just %s." % [who, words.trim_suffix(".")]
		else:
			what = "%s has just earned %s." % [who, mid]
		if focus.is_empty():
			focus = "%s %s" % [what, NOTICE_LEAD]
	_notice = {"focus": focus, "kind": kind, "at": World.tick}
	notice_counts["offered"] = int(notice_counts.get("offered", 0)) + 1


## Her focus when her player has just found [param found] (a place's name, its
## "The" lowered), in [param zone_name] (803 amended (7)): the place she is in
## found, its one real thing (place_brief) and NOTICE_PLACE_LEAD on it; a
## place within it (a pond, a stone), that place itself is the thing.
func explore_focus(found: String, zone_name: String) -> String:
	var what := "%s has just found %s." % [keeper_name(), found]
	if not zone_name.is_empty() and _plain(place_name(zone_name)) == _plain(found):
		var brief := place_brief(zone_name, false)
		if bool(brief["real"]) and not str(brief.get("sight", "")).is_empty():
			return "%s %s %s" % [what, brief["text"], NOTICE_PLACE_LEAD % brief["sight"]]
	return "%s %s" % [what, NOTICE_PLACE_LEAD % found]


## Each tick (804 amended (14)): the waiting reward, once out of a fight and
## NOTICE_GAP_S after the last, told her voice in its last turn; stale, let go.
func _tend_notice() -> void:
	if _notice.is_empty():
		return
	if World.tick - int(_notice["at"]) > NOTICE_STALE_S * World.TICK_RATE:
		_notice = {}
		return
	if fight_roused() or quiet() or World.is_downed(self) or World.tick - _notice_last < NOTICE_GAP_S * World.TICK_RATE:
		return
	var waiting := _notice
	_notice = {}
	_notice_last = World.tick
	_notice_today["kinds"].append(waiting["kind"])
	notice_counts["asked"] = int(notice_counts.get("asked", 0)) + 1
	_quiet_focus = waiting["focus"]
	_ask_voice("Something just went well for %s." % keeper_name(), "", true)
	_quiet_focus = ""


## The [voice] line's part for her noticing (804 amended (14)), "" for none.
static func notice_report() -> String:
	if notice_counts.is_empty():
		return ""
	var part := "; noticed: %d of %d offered" % [int(notice_counts.get("asked", 0)), int(notice_counts.get("offered", 0))]
	notice_counts.clear()
	return part


## Her own cast's end (Main's, from World.fishing_changed): the first catch
## of a spell told her voice, at most one in FISH_TALK_GAP_S (_fish_said, when).
func fish_done(caught: bool) -> void:
	var new_spell := World.tick - _fish_last_end > FISH_SPELL_S * World.TICK_RATE
	_fish_last_end = World.tick
	if new_spell:
		_fish_spell_spoken = false
	if not caught or _fish_spell_spoken or World.tick - _fish_said < FISH_TALK_GAP_S * World.TICK_RATE:
		return
	_fish_spell_spoken = true
	_fish_said = World.tick
	_quiet_focus = FISH_CAUGHT % keeper_name()
	_ask_voice("Your line came in.", "", true)
	_quiet_focus = ""


func forge_woken(together: bool) -> void:
	_quiet_focus = (FORGE_TOGETHER if together else FORGE_WOKEN) % keeper_name()
	_ask_voice("A cold forge roared alight.", "", true)
	_quiet_focus = ""


func tomb_opened(together: bool) -> void:
	_quiet_focus = (TOMB_TOGETHER if together else TOMB_OPENED) % keeper_name()
	_ask_voice("A sealed wall ground open.", "", true)
	_quiet_focus = ""


## Her talk's rules (803 amended (5)): quiet_rules' "talk".
static func talk_rules() -> Dictionary:
	var rules: Variant = quiet_rules().get("talk", {})
	return rules if rules is Dictionary else {}


## A new talk record: m and base at start, the full range.
static func talk_start() -> Dictionary:
	var rules := talk_rules()
	return {"m": float(rules.get("start", 1.0)), "base": float(rules.get("start", 1.0)),
		"lo": float(rules.get("lo", 0.6)), "hi": float(rules.get("hi", 2.0))}


## Her quiet gap's multiplier now (1 with no talk record).
func talk_m() -> float:
	return float(talk_rate.get("m", 1.0))


## "less" or "more" when her player's [param text] tells her to talk less
## or more, "" when not.
static func talk_told(text: String) -> String:
	var said := " " + text.to_lower().strip_edges() + " "
	for words: String in TALK_LESS:
		if RegEx.create_from_string("\\b%s\\b" % words).search(said) != null:
			return "less"
	for words: String in TALK_MORE:
		if RegEx.create_from_string("\\b%s\\b" % words).search(said) != null:
			return "more"
	return ""


## Her player's word sets her talk (803 amended (5)): m and base to the
## rules' less or more, held within band of it from now on.
func _talk_set(told: String) -> void:
	var rules := talk_rules()
	var base := float(rules.get(told, 1.0))
	var band := float(rules.get("band", 0.3))
	talk_rate["base"] = base
	talk_rate["m"] = base
	talk_rate["lo"] = maxf(base - band, float(rules.get("lo", 0.6)))
	talk_rate["hi"] = minf(base + band, float(rules.get("hi", 2.0)))
	talk_counts[told] = int(talk_counts.get(told, 0)) + 1
	talk_moves.append(base)
	_reply_wait = {}


## A line of hers just said: it waits on her player's answer, if they heard it.
func _await_reply() -> void:
	_reply_wait = {}
	if not _alive(keeper) or World.is_downed(keeper) or keeper.zone != zone or World.distance(tile, keeper.tile) > HEARING_RANGE:
		return  # Unheard: counts neither way.
	var quiet_now := not _reply_quiet.is_empty() and World.tick - int(_reply_quiet["tick"]) <= 15 * World.TICK_RATE
	_reply_wait = {"tick": World.tick, "cell": _reply_quiet.get("cell", World.NO_CELL) if quiet_now else World.NO_CELL,
		"likes": quiet_now and _reply_quiet.get("likes", false), "quiet": quiet_now}
	_reply_quiet = {}


## Her player answered the line waiting ([param how] "said" or "did"): m
## eases toward chattier; a quiet moment's line answered is a deed (a bond
## and company gain, once a day: Main's tables).
func _reply_came(how: String) -> void:
	if _reply_wait.is_empty():
		return
	var rules := talk_rules()
	var limit := int(rules.get("act_s" if how == "did" else "answer_s", 30)) * World.TICK_RATE
	if World.tick - int(_reply_wait["tick"]) > limit:
		return
	var quiet_line: bool = _reply_wait.get("quiet", false)
	_reply_wait = {}
	_talk_move(float(rules.get("answered", -0.05)))
	talk_counts["answered"] = int(talk_counts.get("answered", 0)) + 1
	talk_counts[how] = int(talk_counts.get(how, 0)) + 1
	if quiet_line:
		deed.emit("answered", "talked with you")


## A gift from her player (Main's): an answer if she spoke of what she likes.
func answered_by_gift() -> void:
	if _reply_wait.get("likes", false):
		_reply_came("did")


## Each tick: an act on what she spoke of seeing answers it; past its time
## with none, the line goes unanswered (m eases toward quieter), unless her
## player has gone out of hearing.
func _tend_reply() -> void:
	if _reply_wait.is_empty():
		return
	var rules := talk_rules()
	var cell: Vector2i = _reply_wait.get("cell", World.NO_CELL)
	if cell != World.NO_CELL and _alive(keeper) and World.distance(keeper.tile, cell) <= int(rules.get("act_cells", 2)) \
			and World.tick - int(_reply_wait["tick"]) > World.TICK_RATE:
		_reply_came("did")
		return
	var wait := int(rules.get("act_s" if cell != World.NO_CELL or _reply_wait.get("likes", false) else "answer_s", 30)) * World.TICK_RATE
	if World.tick - int(_reply_wait["tick"]) <= wait:
		return
	_reply_wait = {}
	if not _alive(keeper) or keeper.zone != zone or World.distance(tile, keeper.tile) > HEARING_RANGE:
		return  # Gone out of hearing: counts neither way.
	_talk_move(float(rules.get("unanswered", 0.02)))
	talk_counts["unanswered"] = int(talk_counts.get("unanswered", 0)) + 1


func _talk_move(by: float) -> void:
	if talk_rate.is_empty():
		talk_rate.merge(talk_start())
	talk_rate["m"] = clampf(snappedf(talk_m() + by, 0.001), float(talk_rate.get("lo", 0.6)), float(talk_rate.get("hi", 2.0)))
	talk_moves.append(talk_m())


## The plain order in her player's [param text] (decision 616), read with
## no model: {verb: "bandage" (patient "self" or "keeper"), "give" or
## "carry" (item, or "" for "carry this"), "rest", "follow", "wait"}, or {}.
## An ask to lead the way is Main's (Guide.asks, decision 551), read before.
## [param held] and [param carried]: her player's things and hers, for
## which thing is named.
static func order_in(text: String, held: Array[String] = [], carried: Array[String] = []) -> Dictionary:
	var said := " " + text.to_lower().replace("’", "'").replace("‘", "'") + " "
	if Guide.asks(said) or Guide.asks_resume(text):
		return {}
	var found := func(pattern: String) -> bool:
		var at := RegEx.create_from_string(pattern).search(said)
		if at == null:
			return false
		var before := said.substr(0, at.get_start())
		return RegEx.create_from_string(ORDER_NOT).search(before) == null
	var looking := look_in(said)
	if not looking.is_empty():
		return looking
	if RegEx.create_from_string(ORDER_FISH_STOP).search(said) != null:
		return {"verb": "fish", "on": false}
	if found.call(ORDER_FISH) or RegEx.create_from_string(ORDER_FISH_BARE).search(said.strip_edges()) != null:
		return {"verb": "fish", "on": true}
	if found.call(ORDER_BANDAGE):
		var own := RegEx.create_from_string("\\b(yourself|your (own )?wounds?|you up|your (cut|bleeding|leg|arm))").search(said) != null
		var mine := RegEx.create_from_string("\\b(me|my|us|our)\\b").search(said) != null
		return {"verb": "bandage", "patient": "self" if own else "keeper" if mine else ""}
	if found.call(ORDER_GIVE_BACK):
		for id: String in carried:
			if not id.is_empty() and _item_words(id).search(said) != null:
				return {"verb": "give", "item": id}
	if RegEx.create_from_string(ORDER_CARRY_NOT).search(said) == null and found.call(ORDER_CARRY):
		for id: String in held:
			if not id.is_empty() and _item_words(id).search(said) != null:
				return {"verb": "carry", "item": id}
		if found.call(ORDER_CARRY_THIS):
			return {"verb": "carry", "item": ""}
	if RegEx.create_from_string(ORDER_MINE_STOP).search(said) != null:
		return {"verb": "mine", "on": false}
	if found.call(ORDER_MINE):
		return {"verb": "mine", "on": true}
	if found.call(ORDER_PLAY):
		return {"verb": "play"}
	if found.call(ORDER_REST):
		return {"verb": "rest"}
	if found.call(ORDER_FOLLOW):
		return {"verb": "follow"}
	if RegEx.create_from_string(ORDER_PLATE).search(said) != null:
		return {"verb": "plate"}
	if found.call(ORDER_WAIT):
		return {"verb": "wait"}
	return {}


## An ask to go and look (decision 696) in [param said] (lower case,
## padded with spaces): one of the rules' look_words as whole words, with
## the way it names: {"verb": "look", "way": a compass point, "ahead",
## "behind", "left", "right", "door" or "" for none}. {} if it asks none.
static func look_in(said: String) -> Dictionary:
	var rules := look_rules()
	var asked := false
	for words: Variant in rules.get("look_words", []):
		if RegEx.create_from_string("\\b%s\\b" % _escaped(str(words))).search(said) != null:
			asked = true
			break
	if not asked:
		return {}
	var way := ""
	if RegEx.create_from_string("\\b(behind|through|past|beyond) (that|the|this) door\\b|\\b(that|the) door\\b").search(said) != null:
		way = "door"
	else:
		var points: Array[String] = World.COMPASS.duplicate()
		points.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())  # (Two-word points first: north-east before east.)
		for point in points:
			if RegEx.create_from_string("\\b%s\\b" % point.replace("-", "[- ]?")).search(said) != null:
				way = point
				break
		if way.is_empty():
			for word: String in ["ahead", "behind", "left", "right"]:
				if RegEx.create_from_string("\\b%s\\b" % word).search(said) != null:
					way = word
					break
			if way.is_empty() and RegEx.create_from_string("\\b(in front|forward|up there|down there)\\b").search(said) != null:
				way = "ahead"
	return {"verb": "look", "way": way}


## The rules' "look" table (decision 696).
static func look_rules() -> Dictionary:
	return CompanionCard.tables().get("look", {})


## Where an ask to look [param way] (look_in's) sends her (decision 696):
## the far side of the nearest shut door she sees for "door"; else, of the
## walkable cells within SIGHT_RANGE and the rules' beyond more that lie
## within 45 degrees of the way (a compass point; ahead, behind, left or
## right of her player, or ahead of them for none), the nearest she
## cannot see, the darkest first; seeing all that way, the farthest she
## sees. NONE for nowhere.
func look_target(way: String) -> Vector2i:
	if way == "door":
		var best := NONE
		for door: Door in World.get_doors():
			if door.is_open() or door.is_broken():
				continue
			var sides := Terrain.edge_cells(door.key)
			var near: Vector2i = sides[0] if _nearer(sides[0], sides[1]) else sides[1]
			var far: Vector2i = sides[1] if near == sides[0] else sides[0]
			if World.distance(tile, near) <= SIGHT_RANGE and (_sees(sides[0]) or _sees(sides[1])) \
					and (best == NONE or World.distance(tile, far) < World.distance(tile, best)):
				best = far
		return best
	var facing_of := Vector2(keeper.facing if _alive(keeper) else facing)
	var toward := facing_of
	match way:
		"", "ahead":
			pass
		"behind":
			toward = -facing_of
		"right":
			toward = Vector2(-facing_of.y, facing_of.x)  # A quarter turn clockwise on the map.
		"left":
			toward = Vector2(facing_of.y, -facing_of.x)
		_:
			var up := Vector2(World.north)
			var turn := deg_to_rad(45.0 * World.COMPASS.find(way))
			toward = up * cos(turn) + Vector2(-up.y, up.x) * sin(turn)
	if toward.length() < 0.01:
		return NONE
	toward = toward.normalized()
	var from := keeper.tile if _alive(keeper) and way in ["", "ahead", "behind", "left", "right"] else tile
	var reach := SIGHT_RANGE + int(look_rules().get("beyond", 4))
	var unseen := NONE
	var unseen_score := INF
	var farthest := NONE
	for cell in _cells_within(reach):
		var offset := Vector2(cell - from)
		if cell == from or not World.is_walkable(cell) or offset.normalized().dot(toward) < cos(deg_to_rad(45.0)):
			continue
		var d := World.distance(from, cell)
		if _sees(cell):
			if farthest == NONE or d > World.distance(from, farthest):
				farthest = cell
			continue
		var score := d + Senses.light_level(cell) * 2.0  # The nearer, then the darker.
		if score < unseen_score:
			unseen = cell
			unseen_score = score
	return unseen if unseen != NONE else farthest


## What she sees within the rules' near of [param cell] (decision 696), in
## words: who is there (kinds counted, roused or not), chests, things on
## the floor, doors and how they stand, fire; each a phrase.
func look_findings(cell: Vector2i) -> Array[String]:
	var near := int(look_rules().get("near", 3))
	var seen: Array[String] = []
	var kinds: Dictionary[String, Array] = {}
	for entity in World.get_entities():
		if entity == self or entity == keeper or not entity.spawned or World.distance(entity.tile, cell) > near or not senses.sees(entity):
			continue
		if entity is Monster:
			var kind := kind_of(entity)
			if not kinds.has(kind):
				kinds[kind] = []
			kinds[kind].append(entity)
		elif entity is Player or entity is Companion or entity is Resident:
			seen.append(refer(entity))
		elif entity is Chest:
			var kind := chest_kind(entity)  # A town's counter drawn as nothing (734 amended (7)) is not there to her.
			if not kind.is_empty():
				seen.append(COUNTER_WORD if kind == "counter" else "a chest")
		elif entity.pushable:
			seen.append("a " + object_word(entity))
	for kind: String in kinds:
		var them: Array = kinds[kind]
		var roused := them.any(func(each: Monster) -> bool: return each.alert != Monster.Alert.IDLE)
		var count := them.size()
		var named := kind_counted(kind, count)
		seen.push_front("%s, %s" % [named, "on the watch" if roused else "unaware of you"])
	var things: Array[String] = []
	var burning := false
	for each in _cells_within_of(cell, near):
		if not _sees(each):
			continue
		for id: String in World.ground_at(each):
			things.append(_a(Items.name_of(id)))
		burning = burning or World.is_burning(each)
	if not things.is_empty():
		seen.append("%s on the ground" % _listed(things))
	for door: Door in World.get_doors():
		var sides := Terrain.edge_cells(door.key)
		if mini(World.distance(sides[0], cell), World.distance(sides[1], cell)) > near or not (_sees(sides[0]) or _sees(sides[1])):
			continue
		seen.append("a %s door" % ("broken" if door.is_broken() else "open" if door.is_open() else "locked" if not door.lock.is_empty() else "shut"))
	if burning:
		seen.append("fire")
	return seen


## The cells within [param reach] of [param cell].
static func _cells_within_of(cell: Vector2i, reach: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			out.append(cell + Vector2i(x, y))
	return out


## Does what [param read] (order_in) asks at once, the hands, no model
## asked (decision 616): true if it was an order she took (done, set off,
## or answered why not, all told to her voice as narration). [param text]
## stands as the instruction.
func obey(read: Dictionary, text: String) -> bool:
	if hangs_back() and _hesitant.is_empty() and str(read.get("verb", "")) in ORDER_VERBS:
		# Wary or colder (decision 621, Jeff's "wary hesitates"): a doubting
		# word, and the order done HESITATE_TICKS later.
		_hesitant = {"read": read, "text": text, "at": World.tick + HESITATE_TICKS}
		var lines: Array = loyalty().get("hesitate", ["Must I?"])
		_say(str(lines[absi(hash(_name_of(self) + text)) % lines.size()]), true, false, Weight.REPLY)
		_log({"kind": "order", "companion": _name_of(self), "mind": "hands", "trigger": text, "outcome": "hesitates", "note": bond_step})
		return true
	return _carry_out(read, text)


## [param read] (order_in's) done now, for [param text]: obey's work.
func _carry_out(read: Dictionary, text: String) -> bool:
	_serial += 1
	_called_off(_serial)
	_order_tick = World.tick
	_ack_due = World.tick + ORDER_ACK_TICKS
	var verb := str(read["verb"])
	var done := ""
	match verb:
		"wait", "rest", "follow":
			if verb == "rest" and in_fight():
				_narrate("%s asked you to rest, but there is fighting near: you will rest after it." % keeper_name())
				_log({"kind": "order", "companion": _name_of(self), "mind": "hands", "trigger": text, "outcome": "not now", "note": "a fight near"})
				return true
			order = "" if verb == "follow" else verb
			_rest_heal_at = World.tick + REST_HEAL_TICKS
			var wanted := Stance.STAY_CLOSE if verb == "follow" else Stance.HOLD
			_set_stance(wanted, _serial, "order")
			_instruction = "%s told you: \"%s\"" % [keeper_name(), text]
			_instruction_tick = World.tick
			_instruction_stance = STANCE_NAMES[wanted]
			done = {"wait": "You stay where you are, as %s asked, till they call you on.",
				"rest": "You sit down to rest, as %s asked, and get your breath back.",
				"follow": "You come along with %s, as they asked."}[verb] % keeper_name()
		"fish":
			if not bool(read.get("on", true)):
				_stop_fishing()
				_fish_resume = {}
				if _alive(keeper):
					_fish_declined = keeper.tile  # None of her own here till they move (805 amended (14)).
				done = "%s asked you to stop fishing; you reel in and put the rod away." % keeper_name()
			elif in_fight() and fish_spot_near(keeper.tile if _alive(keeper) else tile) == World.NO_CELL:
				# Fighting and no water here: not now. With water near, the danger
				# branch below says so and goes once it is over (805 amended (15)).
				done = "%s asked you to fish, but there is fighting near: not now." % keeper_name()
			elif lead_to_fish.is_valid() and fish_spot_near(keeper.tile if _alive(keeper) else tile) == World.NO_CELL and _lead_to_fish_now():
				# No water here, and water near or a pond she knows she would take
				# them to (551 amended (3), 803 amended (11)): Main's walk, her
				# voice told by its guide_note.
				_log({"kind": "order", "companion": _name_of(self), "mind": "hands", "trigger": text, "outcome": "lead", "note": "to the water she knows"})
				return true
			else:
				var spot := fish_spot_near(keeper.tile if _alive(keeper) else tile)
				if spot != World.NO_CELL and _fish_danger():
					# Something hostile near (805 amended (14)): she says so, and
					# goes once it is gone (_tend_fish's _fish_resume).
					_fish_resume = {"spot": spot, "asked": true}
					_fish_danger_said = World.tick
					_say(FISH_DANGER, true, true, Weight.REPLY)
					done = "%s asked you to fish, but something hostile is near: you keep your eyes on it, and fish once it is gone." % keeper_name()
				elif spot == World.NO_CELL:
					_say(FISH_NO_WATER, true, false, Weight.REPLY)
					done = "%s asked you to fish, but there is no water with fish in it near." % keeper_name()
				elif _rod_slot() < 0:
					# No rod of her own (ruling C): she comes, and keeps them company.
					_say(FISH_NO_ROD, true, false, Weight.REPLY)
					_go_fish(spot, true)
					done = "You have no rod of your own, so you go to the water's edge to keep %s company while they fish, as asked." % keeper_name()
				else:
					_go_fish(spot, true)
					done = "You go to the water's edge to fish beside %s, as asked." % keeper_name()
		"plate":
			var cell := plate_for_me()
			if cell == World.NO_CELL:
				done = "%s asked you to stand on a plate, but you see no free one here; say so." % keeper_name()
			else:
				order = "wait"
				_set_stance(Stance.HOLD, _serial, "order")
				hold_tile = cell
				_instruction = "%s told you: \"%s\"" % [keeper_name(), text]
				_instruction_tick = World.tick
				_instruction_stance = STANCE_NAMES[Stance.HOLD]
				done = "You go and stand on the plate, as %s asked, and stay on it till %s calls you off it." % [keeper_name(), keeper_name()]
		"bandage":
			var patient: GridEntity = self if read["patient"] == "self" or not _alive(keeper) else keeper
			if read["patient"] == "" and _alive(keeper) and keeper.hp >= keeper.max_hp:
				patient = self  # Not said whom: her player if hurt, else herself.
			var whom := "yourself" if patient == self else keeper_name()
			var no := World.bandage_refusal(self, patient)
			if no in ["no_kit", "no_wound", "mending", "hurt_now", "not_safe"]:
				# Why not, at once and in her own words (decision 625): no
				# model waited on, and no stock word after it.
				_say_bandage(no, patient)
				done = "%s asked you to bandage %s, but you did not: %s." % [keeper_name(), whom, BANDAGE_WHY[no]]
			else:
				_start_errand({"verb": "bandage", "patient": patient, "at": patient.tile,
					"words": "bandage your own wounds" if patient == self else "bandage %s's wounds" % keeper_name()}, _serial)
				done = "You set about bandaging %s, as %s asked." % ["your wounds" if patient == self else keeper_name(), keeper_name()]
		"carry":
			var item := str(read["item"])
			if item.is_empty():
				done = "%s asked you to carry something but did not say what; ask them which thing." % keeper_name()
			elif not _alive(keeper) or keeper.slots.find(item) == -1:
				done = "%s asked you to carry the %s, but they do not have it." % [keeper_name(), Items.name_of(item)]
			elif World.free_slot_for(self, item) == -1:
				done = "%s asked you to carry the %s, but you have no room for it." % [keeper_name(), Items.name_of(item)]
			else:
				_start_errand({"verb": "take", "item": item, "at": keeper.tile, "words": "take the %s from %s to carry" % [Items.name_of(item), keeper_name()]}, _serial)
				done = "You go to take the %s from %s to carry, as they asked." % [Items.name_of(item), keeper_name()]
		"mine":
			mining = bool(read.get("on", true))
			_mine_full_said = false
			_mine_told = mining
			_mine_anchor = World.NO_CELL
			if not mining:
				_mine_seam = null
				done = "%s asked you to stop mining; you leave the seam be till they ask again." % keeper_name()
			elif not Seam.bites(World.wielded(self)):
				done = "%s asked you to mine, but you have no pick in your hands." % keeper_name()
			else:
				done = "You will mine any seam near %s while all is quiet, as they asked." % keeper_name()
		"play":
			var rules := _bond_rules("game")
			if in_fight():
				done = "%s asked you to play knucklebones, but there is fighting near: after it." % keeper_name()
			elif not _game.is_empty():
				done = "You are playing knucklebones with %s already." % keeper_name()
			elif not safe_to_rest():
				done = "%s asked you to play knucklebones, but you only sit down to play somewhere safe, in a town, not out here." % keeper_name()
			elif not (_fire_near(tile, int(rules.get("fire_cells", 2))) and _fire_near(keeper.tile, int(rules.get("fire_cells", 2)))):
				done = "%s asked you to play knucklebones, but you play by a fire, sitting together, not here." % keeper_name()
			else:
				_game = {"round": 0, "at": World.tick + int(rules.get("round_ticks", 60)), "hers": 0, "theirs": 0}
				done = "You sit down by the fire with %s for a game of knucklebones, best of three." % keeper_name()
		"look":
			# Asked to go and look (decision 696): the errand's look, asked.
			var cell := look_target(str(read.get("way", "")))
			if in_fight():
				done = "%s asked you to go and look, but there is fighting here: not now." % keeper_name()
			elif cell == NONE:
				done = "%s asked you to go and look, but there is nowhere that way to go." % keeper_name()
			else:
				var why := "where you cannot see" if not _sees(cell) else "as far as you can see"
				_start_errand({"verb": "look", "cell": cell, "at": cell, "asked": true,
					"words": "go and look %s, %s, and come back" % [_paces_toward(Vector2(cell)), why]}, _serial)
				done = "You go to look %s, as %s asked, and will come back and tell them." % [_paces_toward(Vector2(cell)), keeper_name()]
		"give":
			var item := str(read["item"])
			_start_errand({"verb": "give", "item": item, "at": keeper.tile if _alive(keeper) else tile,
				"words": "give %s your %s" % [keeper_name(), Items.name_of(item)]}, _serial)
			done = "You go to give %s the %s, as they asked." % [keeper_name(), Items.name_of(item)]
		_:
			return false
	_narrate(done)
	_log({"kind": "order", "companion": _name_of(self), "mind": "hands", "trigger": text, "outcome": "done", "note": done})
	return true


## Her day with her player watched for the deeds that move her bond
## (decision 621; companion_traits "bond" "watch", drafts), every
## DEED_EVERY ticks, each said as a deed for Main's _bond: road (road_cells
## walked together in a game day, road_share of them on roads), fire (both
## within fire_cells of a fire, out of a fight, fire_ticks), leisure (her
## player in a town, no fight, no errand of hers, town_ticks), mule (her
## pack over heavy_share of its slots for heavy_cells walked, warned at
## half; once until she rests); under low_hp out of a fight she asks to
## rest first (rest or bandaging clears it), and her player striking a
## monster not already after them is pressed (struck_first).
## Whether more than [param share] of the pack in [param of] is filled (621
## amended (3)): its pack slots only (Items.pack_slots_of, 12, or 16 with a
## satchel worn), never what she wears or holds, nor slots that are not hers.
static func pack_heavy(of: PackedStringArray, share: float) -> bool:
	var pack := Items.pack_slots_of(of)
	var filled := 0
	for slot: int in pack:
		if slot < of.size() and not of[slot].is_empty():
			filled += 1
	return not pack.is_empty() and float(filled) > pack.size() * share


func _watch_deeds() -> void:
	if World.tick % DEED_EVERY != 0 or not _alive(keeper):
		return
	var rules: Dictionary = (CompanionCard.tables().get("bond", {}) as Dictionary).get("watch", {})
	var fight := in_fight()
	var day := Townsfolk.day_of(World.steps)
	if int(_deeds["day"]) != day:
		_deeds.merge({"day": day, "walked": 0, "on_road": 0, "road_done": false}, true)
	var moved := 0 if _deeds["last"] == Vector2i(-99999, -99999) else mini(World.distance(tile, _deeds["last"]), 4)  # A jump is no walk.
	_deeds["last"] = tile
	if moved > 0 and World.distance(tile, keeper.tile) <= int(rules.get("near", 4)):
		_deeds["walked"] += moved
		if on_road.is_valid() and bool(on_road.call(tile)):
			_deeds["on_road"] += moved
		if not _deeds["road_done"] and int(_deeds["walked"]) >= int(rules.get("road_cells", 300)) \
				and float(_deeds["on_road"]) >= float(_deeds["walked"]) * float(rules.get("road_share", 0.6)):
			_deeds["road_done"] = true
			deed.emit("road", "walked the roads with you")
	var reach := int(rules.get("fire_cells", 2))
	if not fight and _fire_near(tile, reach) and _fire_near(keeper.tile, reach):
		_deeds["fire"] += DEED_EVERY
		if int(_deeds["fire"]) >= int(rules.get("fire_ticks", 1800)):
			_deeds["fire"] = 0
			deed.emit("fire", "sat by the fire with you")
	else:
		_deeds["fire"] = 0
	if in_town.is_valid() and bool(in_town.call(keeper.tile)) and not fight and errand.is_empty():
		_deeds["town"] += DEED_EVERY
		if int(_deeds["town"]) >= int(rules.get("town_ticks", 6000)):
			_deeds["town"] = 0
			deed.emit("leisure", "rested in town with you")
	else:
		_deeds["town"] = 0
	if current_intent == Intent.REST or current_intent == Intent.SLEEP:
		_deeds.merge({"heavy": 0, "warned_heavy": false, "mule_spent": false, "asked_rest": false}, true)
	if not pack_heavy(slots, float(rules.get("heavy_share", 0.75))):
		_deeds.merge({"heavy": 0, "warned_heavy": false}, true)
	elif moved > 0 and not _deeds["mule_spent"]:
		_deeds["heavy"] += moved
		var heavy := int(rules.get("heavy_cells", 400))
		if int(_deeds["heavy"]) * 2 >= heavy and not _deeds["warned_heavy"]:
			_deeds["warned_heavy"] = true
			_say(str(rules.get("heavy_warn", "This pack is breaking my back.")), true, false, Weight.NEEDED)
		if int(_deeds["heavy"]) >= heavy:
			_deeds["mule_spent"] = true
			deed.emit("mule", "worked you like a mule")
	var low := hp < max_hp * float(rules.get("low_hp", 0.334))
	if not low:
		_deeds["asked_rest"] = false
	elif not fight and not _deeds["asked_rest"] and (_rest_asked_at < 0
			or World.tick - _rest_asked_at >= int(rules.get("rest_ask_ticks", 6000))):
		_deeds["asked_rest"] = true
		_rest_asked_at = World.tick
		_engaged.clear()
		# Her own words, not a fixed line (738): the facts, then the ask.
		_ask_voice(("You are badly hurt (%d of %d), and the fight is over for now. You'd like to rest before the next one: "
			+ "tell %s so in your own words, plainly.") % [hp, max_hp, keeper_name()], "", true)


## companion_traits "bond" [param key] ("game", "sleep"; decision 621).
static func _bond_rules(key: String) -> Dictionary:
	var rules: Variant = (CompanionCard.tables().get("bond", {}) as Dictionary).get(key, {})
	return rules if rules is Dictionary else {}


## A round of her game of knucklebones each round_ticks (decision 621):
## each throws, the higher takes it, best of three; broken off by a fight.
## The end: played (Main's tally and deed), her voice told.
func _play_on() -> void:
	if _game.is_empty() or World.tick < int(_game["at"]):
		return
	if in_fight() or not _alive(keeper):
		_game = {}
		_narrate("Your game of knucklebones is broken off.")
		return
	var rules := _bond_rules("game")
	var hers := randi_range(1, 6) + randi_range(1, 6)
	var theirs := randi_range(1, 6) + randi_range(1, 6)
	_game["round"] = int(_game["round"]) + 1
	_game["at"] = World.tick + int(rules.get("round_ticks", 60))
	if hers > theirs:
		_game["hers"] = int(_game["hers"]) + 1
	elif theirs > hers:
		_game["theirs"] = int(_game["theirs"]) + 1
	if party_log != null:
		party_log.add("%s throws the bones: %d to %s's %d." % [name, hers, keeper_name(), theirs])
	var need := int(rules.get("best_of", 3)) / 2 + 1
	if int(_game["hers"]) < need and int(_game["theirs"]) < need and int(_game["round"]) < int(rules.get("rounds_most", 9)):
		return
	var won := int(_game["hers"]) > int(_game["theirs"])
	var score := "%d to %d" % [maxi(_game["hers"], _game["theirs"]), mini(_game["hers"], _game["theirs"])]
	_game = {}
	played.emit(won)
	_ask_voice("You just played knucklebones by the fire with %s, and you %s, %s. Say how you take it, as yourself." % [keeper_name(), "won" if won else "lost", score], "", true)


## Her player answered her ask to keep watch (decision 621): yes, she
## sleeps; no, she lets it be. Whether it was an answer.
func _answered_watch(text: String) -> bool:
	var said := " " + text.to_lower() + " "
	for each in names_of(self):
		said = said.replace(each.to_lower(), " ")
	if RegEx.create_from_string(ORDER_NO).search(said) != null:
		_sleeping = {}
		_narrate("%s would rather go on: you do not sleep now." % keeper_name())
		return true
	if RegEx.create_from_string(ORDER_YES).search(said) != null:
		_sleep()
		return true
	return false


## She lies down to sleep while her player keeps watch (decision 621).
func _sleep() -> void:
	_sleeping = {"until": World.tick + int(_bond_rules("sleep").get("sleep_ticks", 1200)), "left": false}
	order = "watch"
	_hard_day = false
	_serial += 1
	_set_stance(Stance.HOLD, _serial, "order")
	_narrate("You lie down to sleep, while %s keeps watch." % keeper_name())
	_log({"kind": "order", "companion": _name_of(self), "mind": "hands", "trigger": "keep watch", "outcome": "sleeps", "note": ""})


## Keeping watch (decision 621), each tick: after a hard day (a fight since
## she last slept, or under hard_hp), by a fire with her player, once a
## day, nothing hostile in sight, she asks them to keep watch; an answer
## (_answered_watch), or her player standing where they were, within near,
## after answer_ticks, and she sleeps. Asleep:
## her player going past near is noted; a fight wakes her, and if they had
## gone she says so (left_line) and is left_alone; slept out sleep_ticks
## with them by, she wakes whole and rested, and they watched (trust).
func _keep_watch() -> void:
	var rules := _bond_rules("sleep")
	var near := int(rules.get("near", 4))
	if in_fight():
		_hard_day = true
	if World.tick % DEED_EVERY == 0:
		if not safe_to_rest():
			_in_town = false
		elif not _in_town:
			_in_town = true
			_town_since = World.tick
	if order == "watch":
		if not _alive(keeper) or World.distance(tile, keeper.tile) > near:
			_sleeping["left"] = true
		var woke := ""
		if in_fight():
			if _sleeping.get("left", false):
				_ask_voice("You woke to monsters near, and %s had gone off and left you sleeping alone. Say how you take it, in your own words." % keeper_name(), "", true)
				deed.emit("left_alone", "left you sleeping alone")
			woke = "You wake: monsters came near."
		elif World.tick >= int(_sleeping.get("until", 0)):
			if _sleeping.get("left", false):
				woke = "You wake. %s wandered off while you slept, but nothing came." % keeper_name()
			else:
				World.restore(self, max_hp, max_stamina, facing)
				deed.emit("watched", "kept watch while you slept")
				woke = "You wake rested and whole: %s kept watch." % keeper_name()
		if not woke.is_empty():
			order = ""
			_sleeping = {}
			_serial += 1
			_set_stance(DEFAULT_STANCE, _serial, "order")
			_narrate(woke)
			_woke_words = woke.replace("You wake", "you woke").replace("while you slept", "while you were asleep")
		return
	if World.tick % DEED_EVERY != 0 or not _alive(keeper) or not order.is_empty() or _hostile_within(SIGHT_RANGE):
		if _sleeping.has("asked_at") and _hostile_within(SIGHT_RANGE):
			_sleeping = {}  # Something in sight: no sleep now.
		return
	if _sleeping.has("asked_at"):
		if World.tick - int(_sleeping["asked_at"]) >= int(rules.get("answer_ticks", 200)):
			if not _sleeping.get("asked", false):
				# Her line asked nothing (or she let it pass): the plain ask, once, and wait again.
				if _say(WATCH_ASK[absi(hash(_name_of(self))) % WATCH_ASK.size()], true, false, Weight.NEEDED):
					_sleeping["asked"] = true
					_sleeping["asked_at"] = World.tick
					_sleeping["their_tile"] = keeper.tile
				else:
					_sleeping = {}
			elif World.distance(tile, keeper.tile) <= near and keeper.tile == _sleeping.get("their_tile"):
				_sleep()  # Asked, and they stayed by: settled without a word.
			else:
				_sleeping = {}
		return
	var day := Townsfolk.day_of(World.steps)
	var reach := int(rules.get("fire_cells", 2))
	if (_watch_day < 0 or day - _watch_day >= int(rules.get("ask_days", 2))) \
			and (_hard_day or hp < max_hp * float(rules.get("hard_hp", 0.7))) and safe_to_rest() and _in_town \
			and World.tick - _town_since >= int(rules.get("ask_after_ticks", 3000)):
		_watch_day = day
		_sleeping = {"asked_at": World.tick, "their_tile": keeper.tile}
		# Her own words, not a fixed line (738): where she is, why, then the ask, in her last turn.
		_quiet_focus = WATCH_FOCUS % ["you fought today" if _hard_day else "%d of %d" % [hp, max_hp], _place_words(),
			", by the fire" if _fire_near(tile, reach) else "", keeper_name(), keeper_name()]
		_ask_voice("You are tired.", "", true)
		_quiet_focus = ""


## Whether she may rest or sleep here (decision 738, Jeff: a camp is "not a
## safe place bc the goblins respawn"): she and her player both on safe
## ground (_safe_at). Never a dungeon or the wilds, however quiet they look.
func safe_to_rest() -> bool:
	return _alive(keeper) and _safe_at(tile) and _safe_at(keeper.tile)


## Whether [param cell] is safe ground: town ground (Main's in_town: a town
## store's ground or a town's named room), or a camp a player holds (738
## amended: 739's held camp, occupied and cleared, refills no monster; Jeff:
## "that would be fine if occupancy blocks campfire respawns").
func _safe_at(cell: Vector2i) -> bool:
	return in_town.is_valid() and bool(in_town.call(cell)) or held_camp.is_valid() and bool(held_camp.call(cell))


## Bandaged (decision 621): her ask to rest first is met.
func tended() -> void:
	_deeds["asked_rest"] = false


## While she has asked to rest (decision 621), each tick: the monsters
## already after her or her player, which a blow of her player's on does
## not start a fight.
func _note_engaged() -> void:
	if not _deeds["asked_rest"]:
		return
	for entity in World.get_entities():
		var monster := entity as Monster
		if monster != null and monster.target != null and (monster.target == self or monster.target == keeper):
			_engaged[monster.get_instance_id()] = true


## Her player's blow on [param monster] (Main's, decision 621, the
## coordinator's reading of Jeff's "pressing into a new fight"): one not
## already after them while she is under low_hp and has asked to rest is a
## fight they started: pressed, once, and her ask is spent.
func struck_first(monster: GridEntity) -> void:
	if not _deeds["asked_rest"] or _engaged.has(monster.get_instance_id()):
		return
	_deeds["asked_rest"] = false
	deed.emit("pressed", "pressed on into a fight when you were badly hurt")


## Whether a fire burns within [param reach] cells of [param cell].
func _fire_near(cell: Vector2i, reach: int) -> bool:
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			if World.is_fire(cell + Vector2i(dx, dy)):
				return true
	return false


## Her standing order kept (decision 616), each tick: resting she mends,
## and gets up when whole, when a fight starts, or when her player walks
## off; a voice quiet past ORDER_ACK_TICKS is covered by a word of her own.
func _keep_order() -> void:
	if not _hesitant.is_empty() and World.tick >= int(_hesitant["at"]):
		var held := _hesitant
		_hesitant = {}
		_carry_out(held["read"], str(held["text"]))
	if _ack_due >= 0 and World.tick >= _ack_due:
		_ack_due = -1
		if _last_speech_tick < _order_tick:
			_say(ORDER_ACKS[absi(hash(_name_of(self))) % ORDER_ACKS.size()], true, false, Weight.REPLY)
	_play_on()
	_keep_watch()
	_tend_rest_ask()
	if order != "rest":
		return
	var why := ""
	if in_fight():
		why = "monsters came near"
	elif _alive(keeper) and World.distance(tile, keeper.tile) > REST_LEAVE:
		why = "%s walked on" % keeper_name()
	elif hp >= max_hp:
		why = "you are rested and whole again"
	if why.is_empty():
		if World.tick >= _rest_heal_at:
			_rest_heal_at = World.tick + REST_HEAL_TICKS
			World.heal(self, 1)
		return
	order = ""
	_instruction = ""
	_serial += 1
	_set_stance(DEFAULT_STANCE, _serial, "order")
	_narrate("You get up from your rest: %s." % why)


## A creature died in her sight (Main): an event for the hands, told to
## the voice as narration. [param her_player]: it was the player she
## travels with, who is down until they respawn (its own event). Her voice
## speaks to an ally's death; to a monster's only if it was a big one
## (BIG_MONSTER_MASS), the first of its kind she has seen fall this run, or
## the last of a fight (_watch). [param by]: who struck the last blow, if
## anyone.
func note_death(who: String, her_player := false, entity: GridEntity = null, by: GridEntity = null) -> void:
	if her_player:
		_keeper_down = true
	var monster := entity is Monster
	var big := monster and entity.mass >= BIG_MONSTER_MASS
	var first := monster and not _kinds_fallen.has(kind_of(entity))
	if monster:
		_kinds_fallen[kind_of(entity)] = true
		if _fight_foes.has(entity.get_instance_id()):
			_fight_fell[entity.get_instance_id()] = true  # TASK 97: one she fought, fallen.
	# One her player brought down is worth a word on the kill (228 amended).
	var theirs := monster and by != null and by == keeper and _alive(keeper)
	var speak := not monster or big or first or theirs
	_fight_notable = _fight_notable or speak
	_deaths.append({"who": who, "told": refer(entity, true) if monster else who, "speak": speak, "monster": monster,
		"by": keeper_name() if theirs else ""})
	_fallen.append({"word": kind_of(entity) if monster else who, "monster": monster})
	if _fallen.size() > 8:
		_fallen.pop_front()
	# What she saw (Main tells her only of deaths she witnessed).
	if not monster:
		note_fact("%s saw %s fall in %s." % [_name_of(self), who, _place_words()])
	elif big:
		note_fact("%s saw %s killed in %s." % [_name_of(self), refer(entity), _place_words()])
	if entity is Animal and by != null and (by == self or by == keeper):
		# A wild animal brought down by her player, or by her (decision 332).
		note_fact("%s brought down %s in %s." % [_name_of(self) if by == self else keeper_name(), a_kind(kind_of(entity)),
			_place_words()])
	if entity == _quarry:
		_quarry = null


## [param who] (another companion) beaten down and carried off by raiders
## where she saw it (Main, decision 314): a fact about her, and told to her
## exchange, so her voice knows it the next time it speaks.
func note_taken(who: String) -> void:
	note_fact("%s saw %s carried off by raiders in %s." % [_name_of(self), who, _place_words()])
	_narrate("Raiders beat %s down and carried them off." % who)


## Beaten down herself and carried off by raiders (Main, decision 314),
## just before she is taken off the map: a fact about her.
func note_carried_off() -> void:
	note_fact("%s was beaten down and carried off by raiders in %s." % [_name_of(self), _place_words()])


## Downed (decision 544): her player ([param theirs]), else she herself.
## Her player: told, and her voice asked, as at a death.
## [param entity] leaves the world (Main, on World.entity_despawned, before
## it is freed; decision 572): every hold she has on it is let go: her
## player, her target, her quarry, what she stalks, an errand or an offer
## naming it. A freed node read later crashed the box's server: her voice,
## asked after her player died in the barrow, read the freed Player through
## keeper (_wound_words), which the release template dereferences.
## Decision 897 (World.despawn tells every entity; Main's call above, at
## once, stays): the base's own first (shelter_lead, an order on it), then
## hers, the foe she keeps a moment (706), the one that last struck her from out of reach (957) and the seam she mines.
func forget(entity: GridEntity) -> void:
	super(entity)
	if _held_foe == entity:
		_held_foe = null
	if _struck_from == entity:
		_struck_from = null  # Her leash's last blow from out of reach (957).
	if _mine_seam == entity:
		_mine_seam = null
	if keeper == entity:
		keeper = null
	if intent_target == entity:
		intent_target = null
	if _quarry == entity:
		_quarry = null
	if _apex_fought == entity:
		_apex_fought = null
	if _stalked == entity:
		_stalked = null
	if not errand.is_empty() and errand.values().has(entity):
		errand = {}
	# An offer naming it is dropped whole: [DO: n] counts from its list.
	for serial: int in _offered.keys():
		if _offered[serial].any(func(action: Dictionary) -> bool: return action.values().has(entity)):
			_offered.erase(serial)
	if _offering.any(func(action: Dictionary) -> bool: return action.values().has(entity)):
		_offering = []


func note_downed(theirs: bool) -> void:
	if theirs:
		# A charge of her player's to spend, or not (573: the window is every
		# blessed body's, whoever pays).
		var can := can_revive.is_valid() and bool(can_revive.call())
		_narrate("%s is down. %s" % [keeper_name(), "You may bring them back where they lie." if can
			else "You cannot bring them back; someone blessed, with a charge, may."])
		# Told every time; asked to speak once: down again so soon (a fire's
		# every 10 s), she has said it already.
		if World.tick - _down_asked_tick >= DOWN_AGAIN_TICKS:
			_down_asked_tick = World.tick
			_down_followed_up = false
			_ask_voice("%s is down." % keeper_name(), "", true)
	else:
		_narrate("You are down, and lie where you fell.")


## [param by] brought [param body] back where they fell (decision 544).
func note_brought_back(by: String, body: String) -> void:
	var me := _name_of(self)
	_narrate("%s brought %s back where %s lay." % ["You" if by == me else by, "you" if body == me else body, "you" if body == me else "they"])
	note_fact("%s brought %s back where they fell in %s." % [by, body, _place_words()])


# --- Sickness (decision 501, companions' side) ---------------------------------------
# npc's Townsfolk keeps her record's "sick" while she rests in town; Main
# ends it in the party (sickness_over) and tells "was_sick" once.

## Her voice's sentence for her record's [param sick] on day [param today]:
## "" when well.
static func sick_sentence(sick: Dictionary, today: int) -> String:
	if sick.is_empty():
		return ""
	var kind := str(sick.get("kind", "a fever"))
	if int(sick.get("treated", -1)) >= 0:
		return "You are sick with %s; %s saw to you, and it is breaking." % [kind, str(sick.get("cured_by", "someone"))]
	var days := today - int(sick.get("since", today))
	var since := "today" if days <= 0 else "yesterday" if days == 1 else "%d days ago" % days
	return "You have been sick with %s since %s; it will pass." % [kind, since]


## Whether [param sick] is over on day [param today] out of town: treated,
## the morning after; untreated, after [param days] (Townsfolk.sick_days).
## She never dies of it.
static func sickness_over(sick: Dictionary, today: int, days: int) -> bool:
	var treated := int(sick.get("treated", -1))
	if treated >= 0:
		return today > treated
	return today - int(sick.get("since", today)) >= days


## The words for a sickness that is over, [param was] (her record's
## "was_sick": since, ended, cured_by, kind), told once: {"log" (the party log),
## "fact" (on her), "narrate" (her exchange)}. [param away]: it was while
## [param keeper] was away from her.
static func sickness_told(her_name: String, keeper: String, object: String, was: Dictionary, away: bool) -> Dictionary:
	var kind := str(was.get("kind", "a fever"))
	var by := str(was.get("cured_by", ""))
	var while_away := " while %s was away" % keeper if away else ""
	var how := "%s saw to %s" % [by, object] if not by.is_empty() else "it ran its course"
	var well: String = {"her": "she is", "him": "he is", "them": "they are"}.get(object, "she is")
	return {
		"log": "%s was sick with %s%s; %s, and %s well again." % [her_name, kind, while_away, how, well],
		"fact": "%s was sick with %s%s; %s." % [her_name, kind, while_away, how],
		"narrate": "You were sick with %s%s; %s. You are well again." % [kind, while_away,
			"%s saw to you" % by if not by.is_empty() else "it ran its course"],
	}


## A monster's kind ("imp", "brute"), from its level marker or, for one
## made otherwise, its name; "monster" when neither says.
static func kind_of(entity: GridEntity) -> String:
	var kind := str(entity.spawn_spec.get("kind", ""))
	if not kind.is_empty():
		return kind
	var plain := String(entity.name).to_lower()
	for known: String in Level.MONSTER_TYPES:
		if known in plain:
			return known
	return "monster"


## How the voice is told of [param entity]: a monster by its kind, "the
## brute" when it is the only one of its kind she can see, "an imp" when
## there are more; anyone else by name.
func refer(entity: GridEntity, capital := false) -> String:
	if entity is not Monster:
		return _name_of(entity)
	var kind := kind_of(entity)
	var others := false
	for other in World.get_entities():
		if other is Monster and other != entity and other.spawned and kind_of(other) == kind \
				and World.distance(tile, other.tile) <= SIGHT_RANGE:
			others = true
			break
	# Its label, never its id (112 amended (1); voice, 11-13): "the orc",
	# "a crypt guard"; one of a kind as it is, "the old grey".
	var word := World.kind_word(kind)
	var words := word if word.begins_with("the ") else ("the " if not others else "an " if word[0] in "aeiou" else "a ") + word
	return words[0].to_upper() + words.substr(1) if capital else words


## A creature [param kind] with its article, as she says it (112 amended
## (1)): "an orc", "a crypt guard"; one of a kind as it is, "the old grey".
static func a_kind(kind: String) -> String:
	var word := World.kind_word(kind)
	return word if word.begins_with("the ") else ("an " if word[0] in "aeiou" else "a ") + word


## [param count] of creature [param kind], in words (112 amended (1)): "an
## imp", "three orcs", "two wolves" (its plural, World.kind_plural); one of a
## kind uncounted ("the old grey", "the old grey twice", World.kind_count).
static func kind_counted(kind: String, count: int) -> String:
	if count == 1:
		return a_kind(kind)
	if World.kind_word(kind).begins_with("the "):
		return World.kind_count(kind, count)
	const NUMBERS: Array[String] = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight"]
	return "%s %s" % [NUMBERS[mini(count, NUMBERS.size() - 1)], World.kind_plural(kind)]


## [param count] of [param kind], in words: "an imp", "three brutes". A
## thing's word, not a creature's kind: kind_counted is for those.
static func counted(kind: String, count: int) -> String:
	const NUMBERS: Array[String] = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight"]
	if count == 1:
		return ("an " if kind[0] in "aeiou" else "a ") + kind
	return "%s %ss" % [NUMBERS[mini(count, NUMBERS.size() - 1)], kind]


## Who fell near her, monsters counted by kind: "three imps, an orc and
## Jeff, who has risen again" (a monster's "word" is its kind; kind_counted
## says it).
func _fallen_words() -> String:
	var kinds: Array[String] = []
	var counts: Dictionary[String, int] = {}
	var allies: Array[String] = []
	for fallen: Dictionary in _fallen:
		var word := str(fallen["word"])
		if fallen["monster"]:
			if not counts.has(word):
				kinds.append(word)
			counts[word] = counts.get(word, 0) + 1
		elif word not in allies:
			allies.append(word)
	var parts: Array[String] = []
	for kind in kinds:
		parts.append(kind_counted(kind, counts[kind]))
	for ally in allies:
		parts.append("%s, who has risen again" % ally if ally == keeper_name() and _alive(keeper) else ally)
	if parts.size() == 1:
		return parts[0]
	return "%s and %s" % [", ".join(parts.slice(0, -1)), parts.back()]


## What a default quick phrase means, said by [param who]; "" for any other line.
static func meaning_of(text: String, who: String) -> String:
	var meaning: String = PHRASE_MEANINGS.get(text.strip_edges(), "")
	return meaning % who if not meaning.is_empty() else ""


## The instruction standing now, as she reads it, or "" (none, or older
## than INSTRUCTION_TICKS).
func standing_instruction() -> String:
	if _instruction.is_empty() or World.tick - _instruction_tick > INSTRUCTION_TICKS:
		return ""
	return _instruction


func _instruction_locked() -> bool:
	return not standing_instruction().is_empty() and World.tick - _instruction_tick < INSTRUCTION_LOCK_TICKS


## A line she said, for the voice and the echo check.
func remember_said(line: String) -> void:
	_said.append(line)
	if _said.size() > SAID_REMEMBERED:
		_said.pop_front()


## Her last SAID_REMEMBERED lines, for her record.
func said_lines() -> Array[String]:
	return _said.duplicate()


## [param line] cut to LINE_MAX characters at the end of a sentence (or,
## with none, of a word), never in the middle of one.
static func trim_line(line: String) -> String:
	var text := line.strip_edges()
	if text.length() <= LINE_MAX:
		return text
	var cut := text.left(LINE_MAX)
	var end := maxi(maxi(cut.rfind(". "), cut.rfind("! ")), cut.rfind("? "))
	if end > 0:
		return cut.left(end + 1)
	var space := cut.rfind(" ")
	return (cut.left(space) if space > 0 else cut) + "..."


## Her lines from her record, at spawn.
func restore_said(lines: Variant) -> void:
	_said.clear()
	if lines is Array:
		for line: Variant in lines:
			remember_said(str(line))


func _sim_tick() -> void:
	var started := Time.get_ticks_usec()
	if heel.paced_tick >= 0 and World.tick - heel.paced_tick > 1:
		heel.unpace(self)  # Not following since last tick: her own pace (485 amended (2)).
		heel.paced_tick = -1
	if mind != null:
		for result: Dictionary in mind.take_results():
			_take_result(result)
	if leaving:
		# Leaving her player for good (decision 581): she walks off to the
		# way out (leaving_to), heeding no one; Main ends it.
		current_intent = Intent.IDLE
		if leaving_to != NONE and tile != leaving_to:
			_step_toward(leaving_to, true)
		return
	if keeper == null or not is_instance_valid(keeper) or not keeper.spawned:
		# Nobody to follow: stand still until her player is back. A death
		# (her player's own, say) is still a moment for her voice.
		current_intent = Intent.IDLE
		_seen = {}
		if not _deaths.is_empty():
			var deaths := _take_deaths(not _hostile_within(COMBAT_RANGE))
			if not deaths.is_empty():
				_ask_voice(" ".join(deaths))
		return
	if _keeper_down:
		_keeper_down = false
		_keeper_back = true
	if _joined_tick == -1:
		_joined_tick = World.tick
	# Each piece timed (785): a slow tick's line names the piece.
	var t := World.turn_part("minds' answers", started)
	_take_noises()
	_watch()
	t = World.turn_part("watching", t)
	_grow()
	t = World.turn_part("growing", t)
	if World.tick % MEMORY_EVERY == 0:
		_remember_sights()
		t = World.turn_part("remembering", t)
	_keep_order()
	_watch_deeds()
	_note_engaged()
	_calm()
	t = World.turn_part("orders, deeds", t)
	_tend_unasked()
	_warm_tell()
	_drink_if_low()
	t = World.turn_part("tending", t)
	_act()
	t = World.turn_part("choosing", t)
	if _held_for_bandage():
		current_intent = Intent.IDLE  # Held still while she is bandaged (decision 713): no step to break it.
		if errand.has("until"):
			errand["until"] = int(errand["until"]) + 1  # Her errand's time waits with her.
	else:
		_execute()
	t = World.turn_part("moving", t)
	_note_fight()
	_warn_flanked()
	World.turn_part("after", t)


## Whether she holds her cell this tick because someone else is bandaging
## her (decision 713, items' reach; Jeff's bandage-kneel: "if target moves
## it interrupts"): mending 1 by another's hands, and nothing making her
## move: no blow to dodge, no foe she fights, no fire under her.
func _held_for_bandage() -> bool:
	if mending != 1 or current_intent in [Intent.DODGE, Intent.ATTACK] or World.is_burning(tile):
		return false
	for by: GridEntity in World._bandaging:
		if by != self and (World._bandaging[by] as Dictionary).get("patient") == self:
			return true
	return false


# --- Watching: what asks her mind ---------------------------------------------

## Compares the room with last tick's and asks the hands and the voice on
## what matters; sends asks a busy mind made wait.
func _watch() -> void:
	if not _down_followed_up and World.tick - _down_asked_tick >= DOWN_FOLLOW_UP_TICKS:
		_down_followed_up = true
		if _alive(keeper) and World.is_downed(keeper):
			_ask_voice("%s is still down." % keeper_name(), "", true)  # Its one follow-up.
	var now := _situation_now()
	var events: Array[String] = []
	var threshold := false
	var lapsing := false
	if not _seen.is_empty():
		for id: int in now["adjacent"]:
			if not _adjacent_before.has(id):
				var monster := instance_from_id(id) as GridEntity
				var where := "you" if monster != null and World.distance(tile, monster.tile) == 1 else keeper_name()
				events.append("%s came up next to %s." % [_name_of(monster) if monster != null else "A monster", where])
				var beside: GridEntity = self if where == "you" else keeper
				_narrate("%s came up next to %s, from the %s." % [refer(monster, true) if monster != null else "A monster", where,
					World.compass(Vector2(monster.tile - beside.tile)) if monster != null and beside != null else "side"])
				break
		for whose: String in ["hp_band", "keeper_hp_band"]:
			if now[whose] == _seen[whose]:
				continue
			if now[whose] < _seen[whose]:
				# Healing past a threshold: told, but no moment to decide anything.
				_narrate("%s a little stronger now." % ["You are" if whose == "hp_band" else "%s is" % keeper_name()])
				continue
			threshold = true
			_fight_notable = true
			var mine := whose == "hp_band"
			var event := strength_words(now[whose], "" if mine else keeper_name())
			var body: GridEntity = self if mine else keeper
			var told := "%s %s now" % ["You are" if mine else "%s is" % keeper_name(), health_words(body)]
			if mine and now[whose] == HP_THRESHOLDS.size():
				note_fact("%s was nearly killed in %s." % [_name_of(self), _place_words()])
			if now[whose] == HP_THRESHOLDS.size() and not standing_instruction().is_empty():
				# Either of them badly hurt: what was asked no longer binds her.
				_narrate("%s, and what %s asked of you no longer binds you." % [told, keeper_name()])
				events.append("%s, so what %s asked of you no longer holds." % [event, keeper_name()])
				_lapsed_from = stance_name()
				_lapse_why = "you are badly hurt" if mine else "%s is badly hurt" % keeper_name()
				_instruction = ""
				lapsing = true
			else:
				_narrate(told + ".")
				events.append(event + ".")
	if _keeper_back:
		_keeper_back = false
		events.append("%s respawned." % keeper_name())
		_narrate("%s has risen again." % keeper_name())
	for id: int in now["adjacent"]:
		_adjacent_before[id] = true
	_seen = now
	var fight := in_fight()
	if fight and not _was_in_fight:
		_fight_begin()
	if fight:
		_fight_note_foes()
	var new_kind := ""
	var new_word := ""  # Its kind's word, for her "first saw" fact (never parsed back out of new_kind's sentence).
	var threats: Array[String] = []
	var arrivals: Array[String] = []
	var danger := ""
	for entity in World.get_entities():
		if entity is Monster and entity.spawned and not _known_hostiles.has(entity.get_instance_id()) and senses.sees(entity):
			_known_hostiles[entity.get_instance_id()] = true
			if _is_wolf(entity):
				_warn_wolves("%s came into sight, %s" % [refer(entity, true), _paces_toward(Vector2(entity.tile))])
			if not _kinds_seen.has(kind_of(entity)):
				# The first of a kind this run: new to her, worth a word.
				_kinds_seen[kind_of(entity)] = true
				# Its label, not its id (112 amended (1); voice's three forms): one
				# with a given name by it and its kind ("Brand came into sight, the
				# first orc you have seen here"), one of a kind ("The old grey came
				# into sight, the first time you have seen it here"), else as she
				# refers to it ("An orc came into sight, the first you have seen here").
				var word := World.kind_word(kind_of(entity))
				new_word = word
				if word.begins_with("the "):
					new_kind = "%s came into sight, the first time you have seen it here." % refer(entity, true)
				elif not (entity as Monster).given_name.is_empty():
					new_kind = "%s came into sight, the first %s you have seen here." % [(entity as Monster).given_name, word]
				else:
					new_kind = "%s came into sight, the first you have seen here." % refer(entity, true)
				_fight_notable = true
			# In a fight a sighting is no event; only what changes is.
			if not fight and not _was_in_fight:
				events.append("%s came into sight." % _name_of(entity))
				threats.append("%s came into sight, %s." % [refer(entity, true), _paces_toward(Vector2(entity.tile))])
				if _hostile(entity) and danger.is_empty():
					danger = refer(entity, true)
	var friends_now := {}
	for friend in friends_seen():
		friends_now[friend.get_instance_id()] = true
		if not _known_friends.has(friend.get_instance_id()):
			var who := _name_of(friend) if friend is Companion else friend_words(friend)
			_known_friends[friend.get_instance_id()] = who
			if not fight and not _was_in_fight:
				events.append("%s came into sight." % who)
				arrivals.append("%s came into sight, %s." % [who, _paces_toward(Vector2(friend.tile))])
	for id: int in _known_friends.keys():
		if not friends_now.has(id):
			_forget_sighting(id)
	# A threat leads (228 amended: an imp closing and a friend arriving in
	# one moment, she offered the friend help with his carpentry): told
	# last, nearest her answer, and named as the danger.
	for told in arrivals + threats:
		_narrate(told)
	if not danger.is_empty() and not arrivals.is_empty():
		_narrate("%s is the danger here; the rest can wait." % danger)
	var had_deaths := not _deaths.is_empty()
	var dead_names: Array[String] = []
	for death: Dictionary in _deaths:
		dead_names.append("%s died." % death["who"])
	var deaths := _take_deaths(not fight)
	events.append_array(dead_names)
	if _was_in_fight and not fight:
		_fight_ended_tick = World.tick
		_silence_due = true
		_adjacent_before.clear()
		# What she saw of it, in her Now for the asks after it (TASK 97), this tick's first.
		_fight_told = fight_saw_words()
		_fight_told_until = World.tick + FIGHT_TOLD_TICKS
	_was_in_fight = fight
	# The stance model only in a fight (or danger, which is closer still);
	# calm, she guards (_calm).
	if not events.is_empty() and fight and (threshold or not _instruction_locked()):
		_ask_stance(" ".join(events))
	# A lapse is spoken to once her new stance is known (_take_result).
	if (threshold or not deaths.is_empty()) and not lapsing and _lapsed_from.is_empty():
		_ask_voice(" ".join(deaths if not deaths.is_empty() else events))
	elif not new_kind.is_empty() and not lapsing and _lapsed_from.is_empty() and stalking() == null:
		_ask_voice(new_kind)
	if not new_kind.is_empty():
		# 294 amended (2): the kind's word, not new_kind cut at "the first ... you have" (only the given-name form has a
		# kind there: "An imp came into sight, the first you have seen here." gave "first saw a you have seen here.").
		if not new_word.is_empty() and not grown.facts.any(func(entry: Dictionary) -> bool: return ("first saw %s" % _a(new_word)) in str(entry["text"])):
			note_fact("%s first saw %s in %s." % [_name_of(self), _a(new_word), _place_words()])
	elif had_deaths and deaths.is_empty():
		_log({"kind": "voice", "companion": _name_of(self), "trigger": " ".join(dead_names),
			"outcome": "not asked", "note": "nothing new: a monster's death, not big, not the first of its kind, not the last"})
	if _silence_due and not fight and World.tick - _fight_ended_tick >= SILENCE_TICKS:
		_silence_due = false
		if _last_speech_tick < _fight_ended_tick:
			_narrate("The fighting is over.")  # Not "It is quiet.": it led her place lines (place A/B).
			if _fight_notable:
				_ask_voice("The fight is over, and you have said nothing since.")
			else:
				_log({"kind": "voice", "companion": _name_of(self), "trigger": "The fight is over.",
					"outcome": "not asked", "note": "nothing new in that fight: no one hurt, nothing big or new"})
		_fight_notable = false
	if not fight:
		_pending_stance = ""
	if not _pending_stance.is_empty() and mind != null and not mind.busy("stance"):
		var trigger := _pending_stance
		_pending_stance = ""
		_ask_stance(trigger)
	if not fight:
		_tend_glad()  # 803 amended (16): her thanks as a want is met, outside the quiet moments' pacing.
		_tend_want_told()  # 803 amended (18): her new want told as it opens, as her next quiet moment brought forward.
	if not _pending_voice.is_empty() and mind != null and not mind.busy("voice"):
		var waiting := _pending_voice
		_pending_voice = {}
		_ask_voice(waiting["trigger"], waiting["heard"], waiting.get("always", false), waiting.get("phrase", false),
			waiting.get("own", true), waiting.get("report", false))
	elif not fight:
		_quiet_moment()
	_flush_held_line()
	_tend_keeper_falling()
	_tend_reply()
	_tend_fish()
	_tend_notice()


## The players the server knows (player_names) not in her sight now and not
## her own (803 amended (9)).
func players_unseen() -> Array[String]:
	var out: Array[String] = []
	if not player_names.is_valid():
		return out
	var seen: Dictionary[String, bool] = {keeper_name(): true}
	for entity in friends_seen():
		if entity is Player:
			seen[_name_of(entity)] = true
	for each: Variant in player_names.call():
		if not seen.has(str(each)) and not str(each).is_empty():
			out.append(str(each))
	return out


## The unseen player (of [param unseen]) named in the last words she heard
## lately (803 amended (9)): "where is Bo?" makes a he or she in her answer
## Bo. "" none.
func asked_about_player(unseen: Array[String]) -> String:
	if _heard.is_empty() or World.tick - int(_heard.back()["tick"]) > OTHERS_SAID_TICKS:
		return ""
	for who in unseen:
		if _named(str(_heard.back()["text"]), who):
			return who
	return ""


## The player [param sentence] wrongly speaks of (803 amended (9)): one of
## [param unseen] named with a VOUCHES phrase ("Bo is safe", "Bo's not
## far"), or, with [param asked_of] just asked about, a sentence led by he
## or she (a guessed pronoun: "He's safe."). "" if none: "Wolves are
## near." and "The well is not far." stay.
static func vouched_player(sentence: String, unseen: Array[String], asked_of: String) -> String:
	var line := sentence.strip_edges()
	if not asked_of.is_empty() and RegEx.create_from_string(PRONOUN_LED).search(line) != null:
		return asked_of
	# A whereabouts: a VOUCHES phrase, or a direction or distance (playtest's
	# voice_players: "They're still to the north").
	if RegEx.create_from_string(VOUCHES).search(line) == null and RegEx.create_from_string(WHEREABOUTS).search(line) == null:
		return ""
	if not asked_of.is_empty() and RegEx.create_from_string(THEY_LED).search(line) != null:
		return asked_of
	for who in unseen:
		if _named(line, who):
			return who
	return ""


## The item kinds by their names' last word (803 amended (8)): "iron key"
## a key, "fishing rod" a rod; three letters at least.
static var _item_nouns: Dictionary[String, bool] = {}


static func item_nouns() -> Dictionary[String, bool]:
	if _item_nouns.is_empty():
		for id: String in Items.all():
			var noun := _item_noun(id)
			if noun.length() >= 3:
				_item_nouns[noun] = true
	return _item_nouns


static func _item_noun(id: String) -> String:
	var words := str(Items.all().get(id, {}).get("name", id)).to_lower().replace("_", " ").split(" ", false)
	return words[-1] if not words.is_empty() else ""


## The item kind [param sentence] places somewhere (PLACED) that is not
## among [param there] (nouns_there), "" for none (803 amended (8)): the
## barrow's bare niche said to hold "a rusted iron key". Talk of a thing
## not placed anywhere ("a sword's no use against that") is left alone.
static func invented_item(sentence: String, there: Dictionary) -> String:
	if RegEx.create_from_string(PLACED).search(sentence) == null:
		return ""
	var nouns := item_nouns()
	var words := _plain(sentence).split(" ", false)
	var kinds: Array[String] = []
	for word in words:
		var kind := ""
		for noun: String in [word, word.trim_suffix("es"), word.trim_suffix("s")]:
			if nouns.has(noun):
				kind = noun
				break
		kinds.append(kind)
	for i in kinds.size():
		if kinds[i].is_empty() or i + 1 < kinds.size() and not kinds[i + 1].is_empty():
			continue  # One kind before another names what it is made of ("an iron key"): the key is the thing.
		if not there.has(kinds[i]):
			return kinds[i]
	return ""


## The item kinds that are there for her to speak of (803 amended (8)):
## carried by her or her player, lying within SIGHT_RANGE of her, or named
## in what she was told lately (her exchange's turns from others).
func nouns_there() -> Dictionary:
	var there := {}
	var nouns := item_nouns()
	for body: GridEntity in [self, keeper]:
		if is_instance_valid(body):
			for id in body.slots:
				if not id.is_empty():
					there[_item_noun(id)] = true
	if World.zone != null:
		for cell: Vector2i in World.zone.ground:
			if World.distance(tile, cell) <= SIGHT_RANGE:
				for id in World.ground_at(cell):
					there[_item_noun(id)] = true
	for turn: Dictionary in _exchange:
		if turn["role"] == "user":
			for word in _plain(str(turn["text"])).split(" ", false):
				for noun: String in [word, word.trim_suffix("es"), word.trim_suffix("s")]:
					if nouns.has(noun):
						there[noun] = true
	return there


## Her player near death breaks a wait or a hold (803 amended (8); the
## coordinator, after playtest's place-b run 2: she held a plate four minutes
## while two robbers beat them, every stance her voice asked refused): with
## them under REFLEX_BELOW and a foe of hers within GUARD_RANGE of them, she
## leaves it once, says BREAK_HOLD, and keeps beside them fighting (GUARD).
## She does not go back to it on her own: her player orders her again.
func _tend_keeper_falling() -> void:
	if order != "wait" and stance != Stance.HOLD:
		return
	if not _sleeping.is_empty() or World.is_downed(self) or not _alive(keeper) or keeper.max_hp <= 0 			or float(keeper.hp) / keeper.max_hp >= REFLEX_BELOW:
		return
	var foe: GridEntity = null
	for entity in World.get_entities():
		if _hostile(entity) and World.distance(keeper.tile, entity.tile) <= GUARD_RANGE:
			foe = entity
			break
	if foe == null:
		return
	var was := order if not order.is_empty() else "hold"
	order = ""
	_instruction = ""
	_serial += 1
	_set_stance(Stance.GUARD, _serial, "order")
	_say(BREAK_HOLD, true, true)  # Said in the fight: it is why she comes.
	_narrate("%s is near death with %s on them: you leave where you were told to %s and go to fight beside them." % [
		keeper_name(), refer(foe, false), was])
	_log({"kind": "stance", "companion": _name_of(self), "mind": "hands", "trigger": "her player near death, a foe on them",
		"stance": "GUARD", "outcome": "applied", "note": "the order to %s broken" % was})


## The telegraph kinds she reads quickly, at DODGE_REACT (663 amended (4),
## the list turned over from 663 amended (2)'s plain_tells):
## companion_traits.json "dodge" "quick_tells". Every other kind is a plain
## told blow, so a new kind nobody names reads plain; enemy-ai names a kind
## to companions before it lands one that must read quick.
static func quick_tells() -> Array:
	var table: Variant = CompanionCard.tables().get("dodge", {})
	var kinds: Variant = (table as Dictionary).get("quick_tells", []) if table is Dictionary else []
	return kinds if kinds is Array else []


## Whether a telegraph of [param kind] is a plain told blow (663 amended (4)):
## not on [param quick] (quick_tells()).
static func reads_plain(kind: String, quick: Array) -> bool:
	return not kind in quick


## Her reaction to telegraph [param id] (663, 663 amended (2), (4)): for a
## plain kind (not on [param quick]) the read drawn as she first saw it
## (_dodge_read, else DODGE_REACT_PLAIN), else DODGE_REACT; DODGE_WARY more
## when wary.
func _react_to(id: int, data: Dictionary, quick: Array) -> int:
	var base := int(_dodge_read.get(id, DODGE_REACT_PLAIN)) if reads_plain(str(data.get("kind", "")), quick) else DODGE_REACT
	return base + (DODGE_WARY if hangs_back() else 0)


## Her read of one plain told blow, ticks (663 amended (5), TASK 19; Jeff's pick A on
## companion-in-a-fight): one of her temperament group's reads
## (companion_traits.json "dodge" "read_groups" / "read_group", a temperament
## not listed reading as "middle"), drawn with the server's own draw; under
## "hurt_below" of her health the slowest of "hurt_draws" draws. Never under
## DODGE_REACT_PLAIN.
func _plain_read() -> int:
	var table: Variant = CompanionCard.tables().get("dodge", {})
	if not table is Dictionary:
		return DODGE_REACT_PLAIN
	var groups: Variant = (table as Dictionary).get("read_groups", {})
	var of: Variant = (table as Dictionary).get("read_group", {})
	var group := str((of as Dictionary).get(str(traits.get("temperament", "")), "middle")) if of is Dictionary else "middle"
	var reads: Variant = (groups as Dictionary).get(group, []) if groups is Dictionary else []
	if not reads is Array or (reads as Array).is_empty():
		return DODGE_REACT_PLAIN
	var draws := 1
	if max_hp > 0 and float(hp) < float(max_hp) * float((table as Dictionary).get("hurt_below", 0.5)):
		draws = maxi(1, int((table as Dictionary).get("hurt_draws", 1)))
	var out := DODGE_REACT_PLAIN
	for i in draws:
		out = maxi(out, int((reads as Array)[randi_range(0, (reads as Array).size() - 1)]))
	return out


## Whether telegraph [param id] is a plain told blow she has not read yet
## (663 amended (2), (4)): a telegraph showing, its kind plain, and seen fewer
## than its reaction's ticks, or not seen at all. Until then she neither goes
## round behind its maker (_flank_step) nor is told it can be staggered.
func _unread(id: int) -> bool:
	var quick := quick_tells()
	var data: Dictionary = World.telegraphs().get(id, {})
	if data.is_empty() or not reads_plain(str(data.get("kind", "")), quick):
		return false
	return not _dodge_seen.has(id) or World.tick - int(_dodge_seen[id]) < _react_to(id, data, quick)


## Whether telegraph [param id] is a plain told blow showing (663 amended (2), (4)).
func _plain_tell(id: int) -> bool:
	var data: Dictionary = World.telegraphs().get(id, {})
	return not data.is_empty() and reads_plain(str(data.get("kind", "")), quick_tells())


## Her own swing holding her (663 amended (2), the coordinator's (ii)): a
## player stands World.blow_stand_ticks after each blow (688, a free body's
## halt); she is no free body, so nothing held her. Off a plain told blow's
## cells she steps no sooner than her last swing's stand is done (its start,
## next_attack_tick less her attack's ticks, plus the stand).
func _swing_holds() -> bool:
	var began := next_attack_tick - World.attack_ticks_of(self)
	return World.tick < began + World.blow_stand_ticks(self, &"blow")


## Her share of a fight (1011, TASK 106 C; companion_traits.json "fight_share"). She guides a
## beginner and is not the fighter: while her player is on her foe (in reach of it or a step off it,
## his last swing begun within "on_swings" of his own swing times) her time between blows is "cover" times her own,
## and a blow that would kill it is held for him; with his hp under "save_below" of his most, neither.
## Off it (he stepped back, stopped swinging, or she is alone with it): her own tempo, every blow.
## The foes (instance ids) she has held a killing blow at (1011): its server line once a foe.
var _kill_held := {}


static func fight_share_rules() -> Dictionary:
	var t: Variant = CompanionCard.tables().get("fight_share", {})
	return t if t is Dictionary else {}


## Whether her player is on [param foe] (1011): in reach of it or a step off it (a player who
## steps out of its blow and back is still on it: combat's probe's stepper), his last swing (his
## next_attack_tick less his attack's ticks, as _swing_holds reads hers) begun within "on_swings"
## of his swing times.
func keeper_on(foe: GridEntity) -> bool:
	if not _alive(keeper) or not _alive(foe) or not (World.in_reach(keeper, foe) or World.distance(keeper.tile, foe.tile) <= 2):
		return false
	var his := World.attack_ticks_of(keeper)
	return World.tick - (keeper.next_attack_tick - his) <= float(fight_share_rules().get("on_swings", 2.0)) * his


## Her blow at [param foe] held this tick (1011): her player on it and his hp not under
## "save_below" of his most, and she is within her cover tempo of her last swing, or her blow
## would kill it and it is his fight (his action's target, or a monster he has struck).
func blow_held(foe: GridEntity) -> bool:
	var held := _held_now(foe)
	# The server's line (once a foe a fight): a blow that would kill his foe, which her own tempo
	# would have struck now (main's), held for him, by the cover tempo or as his kill.
	if held and World.tick >= next_attack_tick and not _kill_held.has(foe.get_instance_id()) \
			and foe.hp - _his_coming(foe) <= blow_harm(foe):
		_kill_held[foe.get_instance_id()] = true
		# Its kind, never a name (284 amended (2)): a person's is "person".
		var kind := World.kind_of(foe)
		print("[fight] a companion holds a killing blow at a %s (hp %d) for her player" % [kind if not kind.is_empty() else "body", foe.hp])
	return held


func _held_now(foe: GridEntity) -> bool:
	if not keeper_on(foe):
		return false
	var rules := fight_share_rules()
	if keeper.max_hp > 0 and float(keeper.hp) < float(keeper.max_hp) * float(rules.get("save_below", 0.0)):
		return false  # He is hurt: she saves him first, her own tempo and the kill.
	var mine := World.attack_ticks_of(self)
	if World.tick < next_attack_tick - mine + roundi(mine * float(rules.get("cover", 1.0))):
		return true
	var monster := foe as Monster
	# His fight: his action's target, or a monster he has struck (its own record of the players who
	# have: its struck_by is whoever struck last, her own blows too; a player's free clicks set no
	# action target: combat's probe's stander, whose lone crypt guard she still finished 8 of 15).
	if keeper.action_target != foe and (monster == null or monster.struck_by != keeper and not monster._struck_by_players.has(keeper.get_instance_id())):
		return false
	# His blow on its way counts (a sword's wind-up, a hit queued this tick): her blow decided on the
	# hp before it landed finished his foe on the same tick (combat's probe, the orc with a sword).
	return foe.hp - _his_coming(foe) <= blow_harm(foe)


## The harm her next blow at [param foe] would do before armour (1011; World._try_hit's verb
## scale, a backstab's from behind): an upper bound, so a blow held as a kill may not quite be one.
func blow_harm(foe: GridEntity) -> int:
	return harm_of(self, foe)


## [param by]'s blow at [param foe] before armour (1011; blow_harm's rule for anyone).
static func harm_of(by: GridEntity, foe: GridEntity) -> int:
	var verb := World.blow_verb(by)
	if verb.is_empty():
		return by.attack_damage
	var scale := float(verb.get("damage", 1.0))
	if verb.get("kind") == "backstab" and (World.is_behind(by, foe) or foe is Monster and (foe as Monster).open_after_miss()):
		scale *= float(verb.get("behind", 1.0))
	return maxi(1, roundi(by.attack_damage * scale))


## Her player's harm on its way to [param foe] (1011): his hits queued this tick, and a wind-up of
## his at it (its blow by harm_of).
func _his_coming(foe: GridEntity) -> int:
	var coming := 0
	for hit in World._hits:
		if hit.source == keeper and hit.target == foe and not hit.shove:
			coming += hit.damage
	if not keeper.wind_up.is_empty() and keeper.wind_up.get("target") == foe:
		coming += harm_of(keeper, foe)
	return coming


## Decision 803 amended (step 4): companion_traits.json "quiet" over
## QUIET_DEFAULTS (drafts for Jeff).
static func quiet_rules() -> Dictionary:
	var rules: Dictionary = QUIET_DEFAULTS.duplicate(true)
	rules.merge(CompanionCard.tables().get("quiet", {}), true)
	return rules


## A wait in ticks from quiet_rules' [param key], a [low, high] range in
## seconds, drawn from her own generator (seeded by her name and the day).
func _quiet_gap(key: String) -> int:
	var span: Array = quiet_rules().get(key, [60, 120])
	return _quiet_rng.randi_range(int(span[0]), int(span[1])) * World.TICK_RATE


func _quiet_gap_mid() -> int:
	var span: Array = quiet_rules().get("gap_s", [150, 300])
	return maxi((int(span[0]) + int(span[1])) / 2 * World.TICK_RATE, 1)


## A quiet moment (803 amended, step 4): calm (no fight, nothing hostile in
## sight, no errand, not resting or asleep), her player near enough to hear,
## up, and not having spoken to her for player_quiet_s; past the wait set
## after her last line (gap_s, longer after moments she let pass) or, the
## first, first_s after she came; a zone new today shortens the wait to
## new_place_s; at most per_hour an hour. Her voice is asked with one
## thing to speak of (_quiet_pick_focus), and may still answer "...".
func _quiet_moment() -> void:
	if mind == null or not _alive(keeper) or World.is_downed(keeper) or quiet():
		return
	# A mind with no voice of its own gets one quiet moment: her untold want,
	# in her plain words (803 amended (12)).
	var voiced := quiet_minds.any(func(prefix: String) -> bool: return mind.kind.begins_with(prefix))
	var greeting := first_words and greets
	if not greeting and first_steps != null and FirstSteps.on() and first_steps.chain_running():
		return  # 945: a newcomer's chain says her next (Main._first_steps_tick); her idle lines wait for its end.
	if not voiced and not greeting and (want_words.is_empty() or want_told or want_line().is_empty()):
		return
	if greeting and _first_words_at < 0:
		_first_words_at = World.tick + FIRST_WORDS_WAIT_S * World.TICK_RATE  # 929: her player's view not yet told built (viewed).
	var rules := quiet_rules()
	var day := Townsfolk.day_of(World.steps)
	if day != _quiet_day:
		_quiet_day = day
		_quiet_seen.clear()
		_zones_today.clear()
		_quiet_rng.seed = hash("%s %d" % [_name_of(self), day])
	if _quiet_next_tick < 0:
		_zones_today[zone] = true
		_quiet_next_tick = World.tick + _quiet_gap("first_s")
		return
	if not _zones_today.has(zone):
		_zones_today[zone] = true
		_zone_new_today = true
		_quiet_next_tick = mini(_quiet_next_tick, World.tick + _quiet_gap("new_place_s"))
	if World.tick < (_first_words_at if greeting else _quiet_next_tick):
		return
	if _on_errand() or current_intent in [Intent.REST, Intent.SLEEP] or order in ["rest", "watch"] \
			or (speech_floor and not _idle_ok()) \
			or _hostile_within(SIGHT_RANGE) or not heard_by_anyone() or mind.busy("voice") \
			or World.tick - _keeper_spoke_tick < int(rules.get("player_quiet_s", 30)) * World.TICK_RATE 			or World.tick - _others_spoke_tick() < int(rules.get("player_quiet_s", 30)) * World.TICK_RATE:
		return  # Not now: looked at again next tick (others talking near her too: not hers to cut into, 803 amended (9)).
	var hour := 3600 * World.TICK_RATE
	_quiet_ticks = _quiet_ticks.filter(func(at: int) -> bool: return World.tick - at < hour)
	if _quiet_ticks.size() >= int(rules.get("per_hour", 12)):
		_quiet_next_tick = _quiet_ticks[0] + hour
		return
	if greeting:
		_quiet_ticks.append(World.tick)
		_say_first_words()
		return
	if not voiced or (want_plain and not want_told and not want_words.is_empty()):
		if not want_answerable():
			_quiet_next_tick = World.tick + 30 * World.TICK_RATE  # Held (929): no yes could be taken up here; look again in a while.
			return
		_quiet_ticks.append(World.tick)
		_quiet_next_tick = World.tick + int(_quiet_gap("gap_s") * _quiet_backoff * talk_m())
		want_open_at = -1  # 803 amended (18): her quiet moment has it; not told again as it opened.
		_tell_want_plainly("a mind with no voice of its own" if not voiced else "a want told plainly (835)")
		return
	var focus := _quiet_pick_focus()
	if focus.is_empty():
		_quiet_next_tick = World.tick + 30 * World.TICK_RATE  # Nothing with a detail to it: look again in a while.
		return
	_quiet_ticks.append(World.tick)
	_quiet_next_tick = World.tick + int(_quiet_gap("gap_s") * _quiet_backoff * talk_m())
	_quiet_last_focus = focus["key"]
	if focus["key"] == "want":
		want_open_at = -1  # 803 amended (18): her quiet moment asks it; not asked again as it opened.
	_reply_quiet = {"tick": World.tick, "cell": focus.get("at", World.NO_CELL), "likes": focus["key"] == "likes"}
	_quiet_focus = focus_text(focus)
	_ask_voice("%s: %s" % [QUIET_TRIGGER, focus["key"]])
	_quiet_focus = ""  # Told on that ask, or not asked at all: never carried to another.


## When someone other than her player last spoke within her hearing (any
## line she overheard; 803 amended (9): her quiet word waits while an
## exchange not hers goes on).
func _others_spoke_tick() -> int:
	var keeper_word := keeper_name()
	for i in range(_heard.size() - 1, -1, -1):
		if str(_heard[i].get("speaker", keeper_word)) != keeper_word:
			return int(_heard[i]["tick"])
	return -100000


## Her wants' rules (803 amended (4)): companion_traits.json "wants".
static func want_rules() -> Dictionary:
	var rules: Variant = CompanionCard.tables().get("wants", {})
	return rules if rules is Dictionary else {}


## The want templates, in rung order.
static func want_templates() -> Array:
	var templates: Variant = want_rules().get("templates", [])
	return templates if templates is Array else []


## The template keyed [param key], {} for none.
static func want_template(key: String) -> Dictionary:
	for template: Variant in want_templates():
		if template is Dictionary and str(template.get("key", "")) == key:
			return template
	return {}


## The want she picks now from [param card] (her record's companion) and
## [param weights], {key, need} or {} for none: of the templates ready, not
## yet met and open to her (met at least "after" of them), the one whose need
## lacks most by her weight, weight x (1 - need); the first on a tie. Her
## first want ever (no want_rest on her card: no want of hers has yet been
## met or lapsed) is the open template marked "first", the pond, whatever her
## weights (803 amended (11), the coordinator after Jeff's loop 1). After it,
## an open template marked "ahead" (835 amended (4), the ore) is taken before
## her weights; [param ahead_only] gives that one or none (her rest day, which
## holds only a want by her weights, and a want not yet told giving way).
static func pick_want(card: Dictionary, weights: Dictionary, gates: Dictionary = {}, ahead_only := false) -> Dictionary:
	var met: Dictionary = card.get("wants_met", {}) if card.get("wants_met") is Dictionary else {}
	var needs := needs_of(card)
	var best := {}
	var best_lack := -1.0
	var open := want_templates().filter(func(template: Variant) -> bool:
		return template is Dictionary and template.get("ready", true) and not met.has(str(template.get("key", ""))) \
			and int(template.get("after", 0)) <= met.size() and want_open(template, gates))
	if not card.has("want_rest"):
		for template: Dictionary in open:
			if template.get("first", false):
				return {"key": str(template["key"]), "need": str(template.get("need", ""))}
	for template: Dictionary in open:
		if template.get("ahead", false):
			return {"key": str(template["key"]), "need": str(template.get("need", ""))}
	if ahead_only:
		return {}
	for template: Dictionary in open:
		var need := str(template.get("need", ""))
		var lack := float(weights.get(need, 1.0)) * (1.0 - float(needs.get(need, 0.5)))
		if lack > best_lack:
			best_lack = lack
			best = {"key": str(template["key"]), "need": need}
	return best


## Whether [param template] may be wanted under [param gates] (835): a
## template with "while" (the ore want's "ore_short": her player's town short
## of ore, and she knows it) only while Main's gate of that name holds.
static func want_open(template: Dictionary, gates: Dictionary) -> bool:
	var gate := str(template.get("while", ""))
	return gate.is_empty() or bool(gates.get(gate, false))


## A template's [param field] ("words", "done") with her player's name in it.
static func want_said(key: String, field: String, player: String) -> String:
	return str(want_template(key).get(field, "")).replace("{player}", player)


## A focus as her last turn tells it (803 amended (2) and (3)): "You notice a
## cart, a few paces to the north-west. If you speak now, speak of that, in
## your own way."; an "ask" closes with QUIET_ASK_LEAD.
static func focus_text(focus: Dictionary) -> String:
	if focus["key"] == "place":
		return "%s %s" % [focus["words"], PLACE_LEAD]
	return "%s %s %s" % [QUIET_OPENERS.get(focus["key"], QUIET_OPENERS["default"]), focus["words"],
		QUIET_ASK_LEAD if focus["key"] == "ask" else QUIET_WANT_LEAD if focus["key"] == "want" else QUIET_LEAD]


## One thing for a quiet moment to speak of, {key, words}, or {} when
## nothing has a detail to it (the coordinator: "the model can't be generic
## about a frayed rope"; a thin focus is not sent). Drawn by quiet_rules'
## focus_weights from those there are, never the last one's key twice
## running: "sight", one thing she can see (not a creature, a stair or a
## ledge) and has not been told of today, with where it is and what it is
## beside; "today", the latest thing that happened; "likes", her hobby or
## her food, by name; "ask", a question for her player about that latest
## thing or that sight; "place", a zone new to her today. Nothing is said
## of calm or quiet: that word coloured every line (pair 1).
func _quiet_pick_focus() -> Dictionary:
	var weights: Dictionary = quiet_rules().get("focus_weights", {})
	var options: Array[Dictionary] = []
	var seen_words := ""
	if not _woke_words.is_empty():
		options.append({"key": "woke", "words": "your own sleep just now: %s You are the one who slept; %s stayed awake." % [_woke_words, keeper_name()]})
	for thing: Dictionary in seen_things():
		var kind := str(thing["kind"])
		# A door has nothing to it to speak of: every sight in pair 4 was one, and none was spoken of.
		if thing.get("monster", false) or kind in ["stair", "ledge"] or "door" in kind or _quiet_seen.has(kind):
			continue
		var paces: int = thing["paces"]
		var where := "where you stand" if paces == 0 else _far_toward(paces, thing["point"])
		var relations: Array[String] = thing["relations"]
		seen_words = "%s, %s%s" % [thing["word"], where, " (" + ", ".join(relations) + ")" if not relations.is_empty() else ""]
		options.append({"key": "sight", "words": seen_words + ".", "kind": kind, "at": thing["at"]})
		break
	var lately := _lately()
	# A coming or going ("joined", "left") has nothing in it to speak of (pair 2).
	var latest := ""
	for line: String in lately:
		if not (" joined" in line or " left" in line or " came back" in line or " logged" in line):
			latest = line
	if not latest.is_empty():
		options.append({"key": "today", "words": "what happened a little while ago: %s" % latest})
	var likes: Array[String] = []
	if traits.get("hobby") is String and not str(traits["hobby"]).is_empty():
		likes.append("%s, which you have not had a chance to do today." % traits["hobby"])
	if traits.get("food") is String and not str(traits["food"]).is_empty():
		likes.append("%s, which you have not had in a while." % traits["food"])
	if not likes.is_empty():
		options.append({"key": "likes", "words": likes[_quiet_rng.randi_range(0, likes.size() - 1)]})
	if not latest.is_empty() or not seen_words.is_empty():
		options.append({"key": "ask", "words": "%s about %s" % [keeper_name(),
			"what happened a little while ago (%s)." % latest if not latest.is_empty() else seen_words + "."]})
	if _zone_new_today:
		var brief := place_brief(World.zone.name if World.zone != null else "", true)
		if bool(brief["real"]):
			options.append({"key": "place", "words": "%s %s" % [brief["text"], brief["ask"]]})  # Nothing real of it: nothing said (the coordinator).
	if not options.is_empty() and options[0]["key"] == "woke":
		_woke_words = ""
		return options[0]  # Just woken, that comes first (pair 5: told "the boar died" instead, she mixed up who slept).
	# A wish whose yes could do nothing here is not hers to raise (929).
	var answerable := want_words.is_empty() or want_answerable()
	if not want_words.is_empty() and not want_told and answerable:
		# A want not yet told, next (803 amended (11)); told only once a line
		# is said (803 amended (12), _want_answered), so a slow or silent
		# voice never marks it told unsaid.
		return {"key": "want", "words": want_words + "."}
	if not want_words.is_empty() and (want_told or answerable):
		options.append({"key": "want", "weight": "want_told" if want_told else "want", "words": want_words + "."})
	if options.is_empty():
		return {}
	var open := options.filter(func(each: Dictionary) -> bool: return each["key"] != _quiet_last_focus)
	if open.is_empty():
		open = options
	var total := 0
	for each: Dictionary in open:
		total += maxi(int(weights.get(each.get("weight", each["key"]), 1)), 0)
	var roll := _quiet_rng.randi_range(1, maxi(total, 1))
	var chosen: Dictionary = open[0]
	for each: Dictionary in open:
		roll -= maxi(int(weights.get(each.get("weight", each["key"]), 1)), 0)
		if roll <= 0:
			chosen = each
			break
	if chosen.has("kind"):
		_quiet_seen[chosen["kind"]] = true
	if chosen["key"] == "place":
		_zone_new_today = false
	if chosen["key"] == "want":
		want_told = true
	_woke_words = ""  # Her waking is spoken of at the next quiet moment or not at all.
	return chosen


## Narrates the deaths seen and clears them; returns those her voice is
## asked about ("Imp2 died."): an ally's, a big monster's, one by her
## player, or, with [param fight_over], the last monster of a fight.
func _take_deaths(fight_over: bool) -> Array[String]:
	var spoken: Array[String] = []
	var any_monster := false
	for death: Dictionary in _deaths:
		var by := str(death.get("by", ""))
		_narrate("%s brought down %s." % [by, death["told"].left(1).to_lower() + death["told"].substr(1)] if not by.is_empty()
			else "%s fell." % death["told"])
		any_monster = any_monster or death["monster"]
		if death["speak"]:
			spoken.append("%s died, brought down by %s." % [death["who"], by] if not by.is_empty() else "%s died." % death["who"])
	if spoken.is_empty() and any_monster and fight_over:
		# "The last of them" only when there were more (TASK 97: a fight of one is told as one).
		spoken.append(("%s died, the last of them." if _fight_foes.size() > 1 else "%s died.") % _deaths.back()["who"])
	_deaths.clear()
	return spoken


## A fight begins (TASK 97): what she saw of the last is let go; where it begins (her player's cell
## when with her) and whether her player is in it are kept for its sentence.
func _fight_begin() -> void:
	_fight_foes.clear()
	_kill_held.clear()
	_fight_fell.clear()
	_fight_burrowed.clear()
	_fight_told = ""
	_fight_told_until = -1
	_fight_cell = _where_cell()
	_fight_with_keeper = _alive(keeper) and keeper.zone == zone


## Each tick of a fight (TASK 97): the hostiles she sees within COMBAT_RANGE of her or her player are
## those she fought; one whose burrow is by where the fight began fought there.
func _fight_note_foes() -> void:
	var player_here := _alive(keeper)
	for entity in World.get_entities():
		if not _hostile(entity) or _fight_foes.has(entity.get_instance_id()) or not senses.sees(entity):
			continue
		if World.distance(tile, entity.tile) > COMBAT_RANGE and not (player_here and World.distance(keeper.tile, entity.tile) <= COMBAT_RANGE):
			continue
		_fight_foes[entity.get_instance_id()] = kind_of(entity)
		var burrow := (entity as Monster).burrow_cell()
		if burrow != Monster.NO_TILE and _fight_cell != NONE and World.distance(burrow, _fight_cell) <= FIGHT_BURROW_NEAR:
			_fight_burrowed[entity.get_instance_id()] = true


## The fight just ended, as she saw it (TASK 97): "What you just saw: you and Player fought a kobold
## digger at its burrow, a short walk west of Umbrage. It fell."
## "" when she saw no one in it.
func fight_saw_words() -> String:
	if _fight_foes.is_empty():
		return ""
	var kinds: Array[String] = []
	var counts: Dictionary[String, int] = {}
	for id: int in _fight_foes:
		var kind := _fight_foes[id]
		if not counts.has(kind):
			kinds.append(kind)
		counts[kind] = counts.get(kind, 0) + 1
	var listed: Array[String] = []
	for kind in kinds:
		listed.append(kind_counted(kind, counts[kind]))
	var total := _fight_foes.size()
	var burrow := "" if _fight_burrowed.is_empty() else FIGHT_AT_BURROW if total == 1 else FIGHT_BY_BURROW
	var who := "you and %s" % keeper_name() if _fight_with_keeper else "you"
	var told: Array[String] = [FIGHT_SAW % [who, _listed(listed), fight_place(zone, _fight_cell, burrow)]]
	var fell := _fight_fell.size()
	if total == 1:
		told.append(FIGHT_FELL_ONE if fell == 1 else FIGHT_ALIVE_ONE)
	else:
		const NUMBERS: Array[String] = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight"]
		told.append(FIGHT_FELL_ALL if fell == total else FIGHT_FELL_NONE if fell == 0
			else FIGHT_FELL_SOME % NUMBERS[mini(fell, NUMBERS.size() - 1)])
	return " ".join(told)


## Where a fight at [param cell] of [param zone_name] was, by what is there (TASK 97): [param burrow]
## first when given ("at its burrow"), then in a town ("in Umbrage") only when the cell is in its
## bounds, else the nearest town's way ("a short walk west of Umbrage", "just outside Umbrage, to the
## west"), else the level ("in the Wilds"). The town by its room as here_in finds it, no found place.
static func fight_place(zone_name: String, cell: Vector2i, burrow := "") -> String:
	var level := _where_level(zone_name)
	var towns: Array = level.get("towns", [])
	var name := Level.where_name(level, cell)
	if name.is_empty():
		name = place_name(zone_name)
	var where := ""
	if towns.is_empty():
		var own := str(level.get("display_name", ""))
		where = FIGHT_IN % _here_mid(own if not own.is_empty() else place_name(zone_name))
	elif name in towns:
		where = FIGHT_IN % name
	else:
		var near := _here_nearest(zone_name, level, cell, true, Callable())
		if near.is_empty():
			where = FIGHT_IN % _here_mid(name)
		else:
			var way := World.compass(Vector2(cell - (near["at"] as Vector2i)))
			where = FIGHT_OUTSIDE % [near["name"], way] if int(near["far"]) <= HERE_BY \
				else FIGHT_FROM % [here_far(int(near["far"])), way, near["name"]]
	return where if burrow.is_empty() else "%s, %s" % [burrow, where]


## Takes what her senses heard since last tick: a noise she cannot see
## the maker of (NOISE_WORDS' kinds) is kept for her voice and narrated;
## a loud one, while calm, asks her voice (once in NOISE_ASK_TICKS).
func _take_noises() -> void:
	if senses.heard.is_empty() or int(senses.heard.back()["tick"]) <= _heard_upto:
		return
	var loud := ""
	for noise: Dictionary in senses.heard_since(_heard_upto):
		var at: Vector2i = noise["at"]
		if noise["kind"] == &"call" and _is_wolf(noise["source"]):
			_warn_wolves("You hear a wolf howl, %s" % _paces_toward(Vector2(at)))
			continue
		if not NOISE_WORDS.has(noise["kind"]) or noise["source"] != null or senses.sees_cell(at):
			continue  # Not hers to tell, or she sees who made it, or where.
		var newest: Dictionary = _noises.back() if not _noises.is_empty() else {}
		if not newest.is_empty() and newest["kind"] == noise["kind"] and World.distance(newest["at"], at) <= 2:
			newest["tick"] = noise["tick"]  # The same fight, still going.
			continue
		_noises.append({"kind": noise["kind"], "at": at, "tick": noise["tick"]})
		if _noises.size() > NOISES_KEPT:
			_noises.pop_front()
		var told := "You hear %s %s, out of sight." % [NOISE_WORDS[noise["kind"]][0], _paces_toward(Vector2(at))]
		_narrate(told)
		if NOISE_WORDS[noise["kind"]][1]:
			loud = told
	_heard_upto = int(senses.heard.back()["tick"])
	if not loud.is_empty() and not in_fight() and stalking() == null and World.tick - _noise_asked_tick >= NOISE_ASK_TICKS:
		_noise_asked_tick = World.tick
		_ask_voice(loud)


## Whether [param entity] is a wolf (a wild predator).
static func _is_wolf(entity: Variant) -> bool:
	return is_instance_valid(entity) and entity is Animal and (entity as Animal).role == Animal.Role.PREDATOR


## Night out under the sky: the sky's light under Animal.NIGHT_LIGHT, when
## wolves are bold (decision 315).
static func is_night() -> bool:
	return World.fields.outdoor and DayNight.daylight(DayNight.now()) < Animal.NIGHT_LIGHT


## A wolf seen or heard ([param seen], how): at night her voice is asked
## to warn her player, at most once in WOLF_WARN_TICKS (decision 332).
func _warn_wolves(seen: String) -> void:
	if not is_night() or World.tick - _wolf_warned_tick < WOLF_WARN_TICKS:
		return
	_wolf_warned_tick = World.tick
	_ask_voice("%s, and it is night, when wolves are bold and hunt people. Warn %s." % [seen, keeper_name()], "", true)


## What she heard lately and did not see, for her voice: "You heard, out
## of sight: fighting, some way off to the north." "" for nothing.
func heard_words() -> String:
	var told: Array[String] = []
	for noise in _noises:
		if World.tick - int(noise["tick"]) <= NOISE_TOLD_TICKS:
			told.append("%s, %s" % [NOISE_WORDS[noise["kind"]][0], _paces_toward(Vector2(noise["at"]))])
	return "" if told.is_empty() else "You heard, out of sight: %s." % "; ".join(told)


## Calm (nothing hostile within COMBAT_RANGE of her or her player) and no
## standing instruction: she guards, following her player, without asking
## anyone.
func _calm() -> void:
	if in_fight():
		_fight_seen_tick = World.tick
		return
	if not standing_instruction().is_empty() or not order.is_empty():
		return
	if not broke_from().is_empty():
		_fight_seen_tick = World.tick
		return  # Broken off from an apex that fights on (780 amended (21)): no calm while it does.
	if World.tick - _fight_seen_tick < hold_ticks("calm_ticks"):
		return  # Calm a moment first (706): a lull in a fight is no calm.
	if stance != Stance.GUARD:
		_serial += 1
		var was := stance_name()
		_set_stance(Stance.GUARD, _serial, "calm")
		_log({"kind": "stance", "companion": _name_of(self), "mind": "calm", "trigger": "calm, no instruction",
			"stance": "GUARD", "outcome": "applied", "note": "from %s: nothing hostile near and nothing asked" % was})
	_explain_lapse()


## An instruction lapsed (her or her player below 30%%) and her stance is
## known again: if it changed, her voice is asked to say why.
func _explain_lapse() -> void:
	if _lapsed_from.is_empty():
		return
	var was := _lapsed_from
	_lapsed_from = ""
	if stance_name() != was:
		var now_words := STANCE_WORDS[stance] % keeper_name() if "%s" in STANCE_WORDS[stance] else STANCE_WORDS[stance]
		_narrate("You have changed what you are doing: you are %s now. Tell %s why." % [now_words, keeper_name()])
		_ask_voice("%s, so what %s asked of you no longer holds, and you changed course: from %s to %s. Say why, briefly." % [
			_lapse_why[0].to_upper() + _lapse_why.substr(1), keeper_name(), course_words(was), course_words(stance_name())], "", true)


## Whether [param entity] is her foe (decision 332): a monster, but of the
## wild only a wolf, a boar going for someone, or the quarry she was set on.
## A monster that talks (the draugr) only while it would fight her or her
## player (551 amended (2): seated unchallenged or at rest, she leaves him be).
func _hostile(entity: GridEntity) -> bool:
	if not entity is Monster or not entity.spawned:
		return false
	if (entity as Monster).talks:
		return _threatens(entity)
	if apex(entity):
		return _apex_engaged(entity)  # Never pulled by her (780 amended (5)).
	return entity == _quarry or not harmless(entity)


## Wild prey, or game going for no one (decision 332): no foe to her, nor
## danger, unless she is set on it. Nor a monster that talks and is
## peaceable now (peaceful_talker): the fallen knight always, the draugr
## while seated or at rest. Nor one of a band keeping a truce (799 amended,
## enemy-ai's Monster.in_truce: the Toll Camp's, till one of its band is
## struck): on guard she lets it be, so she never breaks it for her player.
static func harmless(entity: GridEntity) -> bool:
	if peaceful_talker(entity):
		return true
	if entity is Monster and entity.has_method("in_truce") and bool(entity.call("in_truce")):
		return true
	if entity.has_method("lying") and bool(entity.call("lying")):
		return true  # A cat lying up (814): sprung only when it crouches or fights, never by her.
	var animal := entity as Animal
	if animal == null:
		return false
	match animal.role:
		Animal.Role.PREDATOR:
			return false
		Animal.Role.GAME:
			# Untyped and checked first (572 amended (3)): its target may be
			# freed (a player gone, a companion taken home, a kill of
			# another's), and `is` on a freed instance throws.
			var aim: Variant = animal.target
			return not (is_instance_valid(aim) and (aim is Player or aim is Companion))
	return true


## A monster that talks and is peaceable now (Monster.peaceable, the
## server's; Main.talks_peaceably): the fallen knight (747, never hostile)
## or the draugr seated or at rest. Never her foe, nor a danger to a lead
## (Jeff, v0.1.194: "wren aggros against the fallen knight").
static func peaceful_talker(entity: GridEntity) -> bool:
	var monster := entity as Monster
	return monster != null and monster.talks and monster.peaceable


## The wild animal "Get them!" means, with nothing hostile in sight: the
## nearest she sees, or her player does, in front of her player (Senses'
## cone along their facing), else the nearest she sees; null for none.
func _quarry_called() -> GridEntity:
	var ahead: GridEntity = null
	var nearest: GridEntity = null
	for entity in World.get_entities():
		if not entity is Monster or not entity.spawned or World.distance(tile, entity.tile) > SIGHT_RANGE:
			continue
		var seen := senses.sees(entity)
		if not harmless(entity) and not (apex(entity) and not _apex_engaged(entity)):
			if seen:
				return null  # A fight to be had: "Get them!" means that.
			continue
		var theirs := _alive(keeper) and World.distance(keeper.tile, entity.tile) <= SIGHT_RANGE \
				and World.has_line_of_sight(keeper.tile, entity.tile)
		if not seen and not theirs:
			continue
		var from: Vector2i = keeper.tile if _alive(keeper) else tile
		var d := World.distance(from, entity.tile)
		var facing := Vector2(keeper.facing) if _alive(keeper) else Vector2.ZERO
		var way := Vector2(entity.tile - from)
		if facing != Vector2.ZERO and way != Vector2.ZERO and way.normalized().dot(facing.normalized()) >= Senses.CONE_COS:
			if ahead == null or d < World.distance(from, ahead.tile):
				ahead = entity
		if seen and (nearest == null or d < World.distance(from, nearest.tile)):
			nearest = entity
	return ahead if ahead != null else nearest


## The quarry dropped when gone, out of her sight and her player's, or the
## call lapsed (INSTRUCTION_TICKS).
func _keep_quarry() -> void:
	if _quarry == null:
		return
	if not is_instance_valid(_quarry) or not _quarry.spawned or standing_instruction().is_empty() \
			or not senses.sees(_quarry) and not (_alive(keeper) and World.has_line_of_sight(keeper.tile, _quarry.tile)
				and World.distance(keeper.tile, _quarry.tile) <= SIGHT_RANGE):
		_quarry = null


## The wild animal her player is stalking, or null (decision 332): not in
## a fight, prey or game not running and not her quarry, within sight of her
## player, who has a clear line to it. Worked out once a tick.
func stalking() -> GridEntity:
	if _stalk_tick == World.tick:
		return _stalked if is_instance_valid(_stalked) else null
	_stalk_tick = World.tick
	_stalked = null
	if not _alive(keeper) or in_fight():
		return null
	var best := SIGHT_RANGE + 1
	for entity in World.get_entities():
		var animal := entity as Animal
		if animal == null or not animal.spawned or animal == _quarry or not harmless(animal) \
				or animal.alert == Monster.Alert.FLEEING:
			continue
		var d := World.distance(keeper.tile, animal.tile)
		if d < best and World.has_line_of_sight(keeper.tile, animal.tile):
			_stalked = animal
			best = d
	return _stalked


## Whether she holds her tongue now (decision 675): in a fight, or within
## QUIET_AFTER ticks of one.
func quiet() -> bool:
	if not hold_tongue:
		return false
	_note_fight()
	return World.tick - _fight_tick <= QUIET_AFTER


## Marks this tick a fighting one when she or her player fights (decision
## 675); a fight just begun drops what her voice had waiting. Only a roused
## hostile (675 amended, fight_roused): a guard idle at its post beside a
## vault kept her quiet 4.5 minutes (voice8).
func _note_fight() -> void:
	if _fight_tick == World.tick:
		return
	if fight_roused() or current_intent == Intent.ATTACK or current_intent == Intent.DODGE or current_intent == Intent.RETREAT:
		if World.tick - _fight_tick > QUIET_AFTER:
			_pending_voice = {}
		_fight_tick = World.tick
		_fight_why = _fight_cause()


# --- Her shout when her player is flanked (decision 891) ---------------------

## After a shout, none again for so long (seconds), across fights.
const FLANK_SHOUT_GAP_S := 300
## Per player (instance id): [the shout's tick, the last tick of its fight].
## On the player, not on her: of two companions with one player, the first
## to see it shouts and the other holds.
static var _flank_shouts: Dictionary[int, Array] = {}


## Her player flanked (World.is_flanked: foes on them from where no one facing
## of their shield covers them all): she shouts the flank_says line, in the
## fight or seeing them, once a fight and not again for FLANK_SHOUT_GAP_S.
## A spoken line through the fight's hush; it moves nobody. Downed, she
## says nothing and the shout is not spent.
func _warn_flanked() -> void:
	var player := keeper
	if not _alive(player) or World.is_downed(player) or World.is_downed(self):
		return
	var key := player.get_instance_id()
	var flanked: bool = World.is_flanked(player)
	var mark: Array = _flank_shouts.get(key, [])
	if not mark.is_empty() and (flanked or World.tick - _fight_tick <= QUIET_AFTER) and World.tick - int(mark[1]) <= QUIET_AFTER:
		mark[1] = World.tick  # The shout's fight goes on.
	if not flanked:
		return
	if not mark.is_empty() and (World.tick - int(mark[1]) <= QUIET_AFTER or World.tick - int(mark[0]) < FLANK_SHOUT_GAP_S * World.TICK_RATE):
		return
	if not fight_roused() and not _sees(player.tile):
		return  # Out of the fight and out of sight: she knows nothing of it.
	var line := flank_line(_thrower_on(player))
	if not line.is_empty() and _say(line, true, true):
		_flank_shouts[key] = [World.tick, World.tick]


## A monster fighting [param player] (its target) whose told moves throw a
## body into a wall (combat's World.throws_into_walls, 906): the draugr, the
## great bear, the boar king. Her flank shout then names no wall and no
## "back" (891 amended (1)): a throw into a wall costs more than the blow.
func _thrower_on(player: GridEntity) -> bool:
	for entity in World.entities():
		if entity is Monster and _alive(entity) and (entity as Monster).target == player and World.throws_into_walls(entity):
			return true
	return false


## Her flank_says line ([param no_wall]: flank_says_no_wall's, 891 amended
## (1)): her temperament's, else "default"'s, the same one each time for her.
func flank_line(no_wall := false) -> String:
	var lines: Variant = CompanionCard.tables().get("flank_says_no_wall" if no_wall else "flank_says", {})
	if lines is not Dictionary:
		return ""
	var pick: Variant = lines.get(str(traits.get("temperament", "")), lines.get("default"))
	if pick is not Array or (pick as Array).is_empty():
		return ""
	return str(pick[absi(hash(_name_of(self))) % (pick as Array).size()])


## Counted in the mind log (decision 675): what she held back, by kind
## ("say", "voice", "heard"), no words, no names.
func _held_tongue(what: String) -> void:
	_log({"kind": "voice", "trigger": what, "outcome": "held tongue", "note": _fight_why})


## What keeps the fight on, for the mind log: the nearest roused hostile in
## COMBAT_RANGE as "<kind> <ALERT>[ after someone] <n> from her", else her
## intent. No names or ids. Its kind as a player reads it, the kind's id after
## when they differ: "orc (brute)" (112 amended (1)).
func _fight_cause() -> String:
	var best: GridEntity = null
	var best_d := COMBAT_RANGE + 1
	var player_here := _alive(keeper)
	for entity in World.get_entities():
		if not _hostile(entity) or not roused(entity):
			continue
		var d := World.distance(tile, entity.tile)
		var near := mini(d, World.distance(keeper.tile, entity.tile)) if player_here else d
		if near <= COMBAT_RANGE and d < best_d:
			best = entity
			best_d = d
	if best == null:
		return "her intent %s" % intent_name()
	var monster := best as Monster
	var kind := kind_of(best)
	var word := World.kind_word(kind)
	if word != kind.replace("_", " "):
		kind = "%s (%s)" % [word, kind]
	var how: String = str(Monster.Alert.keys()[monster.alert]) if monster != null else "?"
	return "%s %s%s %d from her" % [kind, how, " after someone" if monster != null and monster.target != null else "", best_d]


## Wounds seen to unasked (decision 681): calm, nothing near, her kit to
## hand and nothing asked of her, her hands bandage her hurt player first,
## then herself, through the bandage errand, narrated and not said. A
## refusal she can wait out (hurt just now, not safe) waits; a patient
## not to be bandaged (no wound, mending) is passed over.
func _tend_unasked() -> void:
	if not tends_unasked or World.tick % TEND_EVERY != 0 or World.tick < _tend_after:
		return
	if not errand.is_empty() or not order.is_empty() or not _hesitant.is_empty() or World.is_downed(keeper):
		return
	if World.bandage_kit(self) < 0 or not World.calm(self) or in_fight():
		return
	for patient: GridEntity in [keeper, self]:
		if not _wants_tending(patient):
			continue
		if patient != self and (patient.zone != zone or World.distance(tile, patient.tile) > PERCEPTION_RANGE or not senses.sees(patient)):
			continue
		var no := World.bandage_refusal(self, patient)
		if no == "hurt_now" or no == "not_safe" or no == "busy":
			return
		if no == "" or no == "not_beside":
			var own := patient == self
			_start_errand({"verb": "bandage", "patient": patient, "at": patient.tile, "unasked": true,
				"words": "tend your own wounds" if own else "tend your player's wounds"}, _serial)
			_narrate("Unasked, you set about bandaging %s." % ("your own wounds" if own else "%s's wounds" % keeper_name()))
			if not own and not told_tending:
				told_tending = true  # Before _say, so Main's record of what she said keeps it.
				told_tending = _say(TEND_FIRST, true, false, Weight.NEEDED, func() -> bool: return str(errand.get("verb", "")) == "bandage")
			return


## The mend tell (616 amended (4), WARM_TELL): hurt to WARM_TELL_BELOW,
## calm, in sight, nothing asked of her and no kit with either of them, she
## names the nearest warm rest she has not named today and offers to take
## him; with none, KIT_SELLER once ever by a stall that sells them. Once a
## hurt spell; silent while he is by a rest or heading to one.
func _warm_tell() -> void:
	if not tends_unasked or World.tick % TEND_EVERY != 0 or not _alive(keeper) or keeper.max_hp <= 0:
		return
	if float(keeper.hp) > TEND_BELOW * keeper.max_hp + 0.0001:
		_warm_spell = false  # Mended: the next hurt is a new spell.
		return
	if _warm_spell or float(keeper.hp) > WARM_TELL_BELOW * keeper.max_hp + 0.0001 or not warm_place.is_valid():
		return
	if not errand.is_empty() or not order.is_empty() or World.is_downed(keeper) or guide != null and guide.going():
		return
	if World.bandage_kit(self) >= 0 or World.bandage_kit(keeper) >= 0 or not World.calm(self) or in_fight():
		return
	if keeper.zone != zone or World.distance(tile, keeper.tile) > PERCEPTION_RANGE or not senses.sees(keeper):
		return
	var day := Townsfolk.day_of(World.steps)
	if int(told_warm.get("day", -1)) != day:
		told_warm = {"day": day, "places": []}
	var place: Dictionary = warm_place.call(told_warm["places"])
	if place.has("near"):
		return  # By a rest, or on his way to one: nothing to tell.
	if not place.is_empty():
		# By the tick over TEND_EVERY: hash() of a string is x33 a character, so
		# mod 3 it is its last; a tick on TEND_EVERY always ends in 0.
		var line := WARM_TELL[absi(hash(_name_of(self) + str(World.tick / TEND_EVERY))) % WARM_TELL.size()] % str(place["name"])
		if _say(line, true, false, Weight.NEEDED):
			_warm_spell = true
			(told_warm["places"] as Array).append(str(place["key"]))
			if warm_offer.is_valid():
				warm_offer.call(place)
			_log({"kind": "voice", "companion": _name_of(self), "trigger": "hurt, no kit", "outcome": "warm tell",
				"note": "%s, him at %d of %d" % [place["name"], keeper.hp, keeper.max_hp]})
		return
	if told_kit_seller or not kit_seller.is_valid():
		return
	var seller := str(kit_seller.call())
	if not seller.is_empty() and _say(KIT_SELLER % seller, true, false, Weight.NEEDED):
		_warm_spell = true
		told_kit_seller = true
		_log({"kind": "voice", "companion": _name_of(self), "trigger": "hurt, no kit, no rest", "outcome": "kit seller", "note": seller})


## Low (under REMEDY_BELOW of her hp), she drinks a remedy she carries
## (681, the remedy; the coordinator: "she drinks it herself"): not while
## one is still healing her (World.buff "heal"), nor with a blow wound up,
## and bleeding with a bandage she could begin now, the bandage first.
## Narrated, never said: it is mostly in a fight (675).
func _drink_if_low() -> void:
	if not tends_unasked or max_hp <= 0 or hp <= 0 or float(hp) >= REMEDY_BELOW * max_hp or World.buff(self, "heal") > 0.0:
		return
	if not World.winding(self).is_empty() or World.is_downed(self):
		return
	if ailments.has("bleed") and World.bandage_refusal(self, self) == "":
		return
	for slot in slots.size():
		if is_remedy(slots[slot]) and World.try_use(self, slot):
			_narrate("Badly hurt, you drank a healing remedy.")
			_log({"kind": "errand", "companion": _name_of(self), "mind": "hands", "trigger": "drink a remedy", "outcome": "done", "note": "hp %d of %d" % [hp, max_hp]})
			return


## Whether item [param id] is a remedy: used, it heals over time (an
## effect of kind "heal", 682).
static func is_remedy(id: String) -> bool:
	if id.is_empty():
		return false
	for effect: Dictionary in Items.def(id).get("effects", []):
		if str(effect.get("kind", "")) == "heal":
			return true
	return false


## Whether [param patient] wants bandaging (decision 681): hurt, not
## already mending, and at TEND_BELOW of their hp or under (681 amended
## (1)), or bleeding.
func _wants_tending(patient: GridEntity) -> bool:
	if not _alive(patient) or patient.hp <= 0 or patient.hp >= patient.max_hp or patient.mending != 0:
		return false
	return float(patient.hp) <= TEND_BELOW * patient.max_hp + 0.0001 or patient.ailments.has("bleed")


## A hostile within COMBAT_RANGE of her or her player.
func in_fight() -> bool:
	return _hostile_within(COMBAT_RANGE)


## For her tongue and her noticing (675 amended): a hostile within
## COMBAT_RANGE of her or her player that is roused (Companion.roused); one
## idle on its post, unaware of anyone, is no fight to hush for.
func fight_roused() -> bool:
	var player_here := _alive(keeper)
	for entity in World.get_entities():
		if _hostile(entity) and roused(entity) and (World.distance(tile, entity.tile) <= COMBAT_RANGE
				or player_here and World.distance(keeper.tile, entity.tile) <= COMBAT_RANGE):
			return true
	return false


## Whether [param entity] is stirred (675 amended): a monster not IDLE
## (suspicious, hunting, fighting, fleeing) or going for someone, and not
## standing off (675 amended (2)): one that has neither moved nor struck,
## its alert and quarry the same, for STANDOFF_S counts no more till it does
## (voice9: a chest's guard robber stayed FIGHTING at its post, two cells
## off, and never came; she held her tongue four minutes). Anything not a
## monster is taken as roused. Main._fight_near (townsfolk's side) reads it
## too, so the standoff clock (_stirred) is one, by instance.
static func roused(entity: GridEntity) -> bool:
	var monster := entity as Monster
	if monster == null:
		return true
	var id := monster.get_instance_id()
	if monster.alert == Monster.Alert.IDLE and monster.target == null:
		_stirred.erase(id)
		return false
	var now := [monster.tile, monster.next_attack_tick, monster.alert,
		monster.target.get_instance_id() if is_instance_valid(monster.target) else 0]
	var was: Array = _stirred.get(id, [])
	if was.size() != 5 or was.slice(0, 4) != now:
		if _stirred.size() > STIRRED_MOST:
			_stirred.clear()  # Gone ones' rows; the live re-enter at once, counted as stirring.
		now.append(World.tick)
		_stirred[id] = now
		return true
	return World.tick - int(was[4]) < STANDOFF_S * World.TICK_RATE


func _hostile_within(reach: int) -> bool:
	var player_here := _alive(keeper)
	for entity in World.get_entities():
		if _hostile(entity) and (World.distance(tile, entity.tile) <= reach
				or player_here and World.distance(keeper.tile, entity.tile) <= reach):
			return true
	return false


## How things stand, to tell what changed: the hostiles next to her or her
## player, and which HP_THRESHOLDS band each of them is in.
func _situation_now() -> Dictionary:
	var player_here := _alive(keeper)
	var adjacent: Array[int] = []
	for entity in World.get_entities():
		if _hostile(entity) and (World.distance(tile, entity.tile) == 1
				or player_here and World.distance(keeper.tile, entity.tile) == 1):
			adjacent.append(entity.get_instance_id())
	return {"adjacent": adjacent, "hp_band": _hp_band(self),
		"keeper_hp_band": _hp_band(keeper) if player_here else 0}


## How many of HP_THRESHOLDS [param entity]'s hp is below.
static func _hp_band(entity: GridEntity) -> int:
	var band := 0
	for threshold in HP_THRESHOLDS:
		if entity.max_hp > 0 and float(entity.hp) / entity.max_hp < threshold:
			band += 1
	return band


## [param name] (a STANCE_NAMES entry) as COURSE_WORDS says it.
static func course_words(name: String) -> String:
	var at := STANCE_NAMES.find(name)
	return COURSE_WORDS[at] if at >= 0 else "following"

## The HP_THRESHOLDS band [param band] fallen into, in words (voice, 748
## amended (3): no number or percent she might say back): hers with no
## [param who], else [param who]'s.
static func strength_words(band: int, who := "") -> String:
	var subject := "You are" if who.is_empty() else "%s is" % who
	var whose := "your" if who.is_empty() else "their"
	if band >= HP_THRESHOLDS.size():
		return "%s near the end of %s strength" % [subject, whose]
	return "%s down to half %s strength" % [subject, whose]


# --- Asking -------------------------------------------------------------------

## Asks her mind for a stance, on [param trigger]; with the mind busy, the
## newest such event waits.
func _ask_stance(trigger: String) -> void:
	if mind == null:
		return
	if mind.busy("stance"):
		_pending_stance = trigger
		return
	_serial += 1
	var ask := {
		"kind": "stance", "serial": _serial, "trigger": trigger,
		"system": STANCE_SYSTEM % (WHY_FIELD if Net.mind_why else ""), "user": stance_prompt(),
		"hp": hp, "max_hp": max_hp, "spoken_to": false,
	}
	var answer := mind.stance(ask)
	if not answer.is_empty():
		_take_result(_sync_result(ask, answer))


## Asks her voice for a line, on [param trigger]; [param heard] is what her
## player said, as she reads it ("" when they said nothing).
## [param always]: the line is said whatever the rate limit (her player's
## words make it so too).
## [param phrase]: a quick phrase's, whose stance is already set: the
## reply's stance is not taken. [param own]: [param heard] is her player's
## words (a stance may answer them); someone else's are only heard.
## [param report]: she tells how an errand went (what she tells is new).
func _ask_voice(trigger: String, heard := "", always := false, phrase := false, own := true, report := false) -> void:
	if mind == null:
		return
	if quiet():
		_held_tongue("heard" if not heard.is_empty() else "voice")  # Dropped, never queued (decision 675).
		return
	if (heard.is_empty() or not own) and not always and World.tick - _last_speech_tick < SPEECH_INTERVAL_TICKS:
		return  # She could not say it: the rate limit.
	if not heard_by_anyone():
		_log({"kind": "voice", "companion": _name_of(self), "trigger": trigger, "outcome": "not asked",
			"note": "no player within %d cells to hear her" % HEARING_RANGE})
		return
	if mind.busy("voice"):
		# Her player's words come first; otherwise the newest moment.
		if not heard.is_empty() or always or str(_pending_voice.get("heard", "")).is_empty():
			_pending_voice = {"trigger": trigger, "heard": heard, "always": always, "phrase": phrase, "own": own, "report": report}
		return
	_serial += 1
	_phrase_serials[_serial] = phrase
	if trigger == GLAD_TRIGGER:
		_glad_serial = _serial  # Her glad ask, or its ask again (an echo).
	if _reask_next:
		_reask_serials[_serial] = true
		_reask_next = false
	if report:
		_report_serials[_serial] = true
	if not _quiet_focus.is_empty():
		# Kept for an ask again: the retry lost it and she said "You slept without trouble" (pair 5).
		if _focus_serials.size() > 8:
			_focus_serials.clear()
		_focus_serials[_serial] = _quiet_focus
	var asked := not heard.is_empty() and own
	# Certainly hers: then a stance with no words still counts.
	_certain_serials[_serial] = asked and addressed_to(heard) == "her"
	var messages := voice_messages(asked, heard)
	if not _offering.is_empty():
		_offered[_serial] = _offering
	if not _place_sight.is_empty():
		if _sight_serials.size() > 8:
			_sight_serials.clear()
		_sight_serials[_serial] = _place_sight
	var ask := {
		"kind": "voice", "serial": _serial, "trigger": trigger, "messages": messages, "speaker": _name_of(self),
		"system": messages[0]["content"], "user": render(messages.slice(1)),
		"hp": hp, "max_hp": max_hp, "spoken_to": asked, "asked": asked, "heard": heard, "always": always,
	}
	if not _reask_prefill.is_empty():
		ask["prefill"] = _reask_prefill  # Her line begun for her (803 amended (7)); a local model's, OllamaMind.prefilled.
	var answer := mind.voice(ask)
	if not answer.is_empty():
		_take_result(_sync_result(ask, answer))


## Asks her voice's model, once, to write her card from her traits
## (CompanionCard.CARD_SYSTEM); until it answers, her plain card stands.
## Not asked when it was written already, or she has no traits or mind.
func write_card() -> void:
	if not Net.test_card.is_empty() and card_by != "model":
		card = Net.test_card  # The voice A/B's fixed card (--test-card), not the writer's.
		card_by = "model"
		card_written.emit()
		return
	if mind == null or traits.is_empty() or card_by == "model" or mind.busy("card"):
		return
	_serial += 1
	var who := keeper_name()
	var ask := {"kind": "card", "serial": _serial, "trigger": "her card, from her traits",
		"system": CompanionCard.CARD_SYSTEM % who, "user": CompanionCard.facts(traits, who)}
	var answer := mind.card(ask)
	if not answer.is_empty():
		_take_result(_sync_result(ask, answer))


## The written card: taken if it is a paragraph with no speech in it, else
## her card stands.
func _take_card(answer: Dictionary, entry: Dictionary) -> void:
	var written := str(answer.get("card", "")).strip_edges()
	var met := str(answer.get("how_we_met", "")).strip_edges()
	if written.length() < 80 or written.contains("\"") or written.contains("“"):
		entry["outcome"] = "rejected"
		entry["note"] = "not a card (too short, or speech in it); her %s card stands" % card_by
	else:
		card = written
		if not met.is_empty():
			how_we_met = met
		card_by = "model"
		entry["outcome"] = "applied"
		card_written.emit()
	_log(entry)


# --- What becomes true of her (decision 294) ---------------------------------------

## [param text], what she witnessed, as a fact about her; told to her
## transcript and the mind log when new.
func note_fact(text: String, from := "event", sight := "") -> void:
	var added := grown.add_fact(text, from, keeper_id)
	if added.is_empty():
		return
	if World.zone != null:
		added["zone"] = World.zone.name  # Where it happened (803 amended (6): place_brief's "what happened here").
	if not sight.is_empty():
		added["sight"] = sight  # The thing to point at there ("that sealed tomb"), for place talk.
	Transcript.record(_name_of(self), "", "[Now true of her: %s]" % added["text"])
	_log({"kind": "fact", "companion": _name_of(self), "trigger": from, "outcome": "added", "note": added["text"], "id": added["id"]})
	facts_changed.emit()


## A line of the talk with her player, to be read for what becomes true of her.
func _talked(line: String) -> void:
	talk.append(line)
	if talk.size() > TALK_KEPT:
		talk.pop_front()
	_talk_tick = World.tick
	facts_changed.emit()


## Each tick: a stretch of talk gone quiet is read for what became true
## of her (one ask); over the cap, the oldest of what she witnessed is
## merged into a history (one ask), or with no model to write it, trimmed.
func _grow() -> void:
	if mind == null:
		return
	var theirs := talk.filter(func(line: String) -> bool: return line.begins_with(keeper_name() + ": ")).size()
	var quiet := World.tick - _talk_tick >= CompanionFacts.setting("quiet_seconds", 60) * World.TICK_RATE
	if theirs >= CompanionFacts.setting("talk_lines", 3) and quiet and not mind.busy("facts"):
		var who := keeper_name()
		var me := _name_of(self)
		var ask := {"kind": "facts", "serial": _serial, "trigger": "talk",
			"system": CompanionFacts.EXTRACT_SYSTEM % [me, who, me, who, who], "user": grown.extract_prompt(card, talk, Companion.lore_words(me))}
		talk.clear()
		facts_changed.emit()
		var answer := mind.facts(ask)
		if not answer.is_empty():
			_take_result(_sync_result(ask, answer))
		return
	var merging := grown.to_merge()
	if merging.is_empty() or mind.busy("facts") or not _merging.is_empty():
		return
	_merging = merging
	var listed: Array[String] = []
	for entry in merging:
		listed.append("- " + str(entry["text"]))
	var ask := {"kind": "facts", "serial": _serial, "trigger": "merge",
		"system": CompanionFacts.MERGE_SYSTEM % _name_of(self), "user": "\n".join(listed)}
	var answer := mind.facts(ask)
	if not answer.is_empty():
		_take_result(_sync_result(ask, answer))
	elif not mind.busy("facts"):
		# No model to write a history: the oldest go.
		_merging = []
		grown.trim()
		facts_changed.emit()


## An extraction or a merge came back (or did not).
func _take_facts(trigger: String, answer: Dictionary, entry: Dictionary) -> void:
	var said: Variant = answer.get("facts", [])
	var added: Array[String] = []
	if trigger == "merge":
		var history := str(said[0]) if said is Array and not said.is_empty() else ""
		if history.is_empty() or not grown.merge(_merging, history, keeper_id):
			grown.trim()
			entry["outcome"] = "trimmed"
		else:
			entry["outcome"] = "merged"
			added.append(history)
		_merging = []
	else:
		for text: Variant in (said if said is Array else []).slice(0, CompanionFacts.PER_CALL):
			var fact := grown.add_fact(str(text), "talk", keeper_id)
			if not fact.is_empty():
				added.append(fact["text"])
				Transcript.record(_name_of(self), "", "[Now true of her: %s]" % fact["text"])
		# What is said of the world is no longer taken here: she hears it as
		# hearsay, weighed by her intellect (decision 442).
		entry["outcome"] = "added" if not added.is_empty() else ("nothing new" if not answer.is_empty() else "no answer")
	entry["note"] = " | ".join(added)
	_log(entry)
	facts_changed.emit()


## Her voice's world: STONE_WORLD or OPEN_WORLD by the zone, the place's
## name, then VOICE_WORLD.
func where_world() -> String:
	return "%s This place is %s.%s\n%s" % [OPEN_WORLD if World.outdoor else STONE_WORLD, _place_words(), town_words(), VOICE_WORLD]


## Whether a town is here (a store place in this zone's Holdings), and
## whether she stands on its ground (decision 400: "It's safer here in
## town" got "I do not know what town you mean"): the store's ground, or
## the town's bounds (its room, as here_in reads them; 945 amended (2));
## "" for none. Its name is here_words' to say.
func town_words() -> String:
	if World.holdings == null or World.zone == null:
		return ""
	var towns := World.holdings.places_in(World.zone.name).filter(func(id: String) -> bool:
		return World.holdings.place(id).get("kind") == "stockpile")
	if towns.is_empty():
		return ""
	var level := _where_level(World.zone.name)
	if not Stockpile.place_at(World.holdings, World.zone.name, tile).is_empty() \
			or Level.where_name(level, tile) in (level.get("towns", []) as Array):
		return " There is a town here, and you are in it."
	return " There is a town here."


## Her home town in words (decision 381), "" for none: where she rests
## between trips and her trade there; there now, that she knows it well.
func standing_words() -> String:
	var zone := str(home.get("zone", ""))
	if zone.is_empty():
		return ""
	var here := World.zone != null and World.zone.name == zone
	var trade := str(home.get("trade", ""))
	# "the town" (it has no name yet): its zone's name alone read as no town.
	var out := "You rest in the town %s %s between trips%s." % ["here in" if here else "in", place_name(zone),
		", and work there as %s" % _a(trade) if not trade.is_empty() else ""]
	if here:
		out += " You know that town well."
	return out


## What lore says [param who] knows of the world (decision 381): her own
## knower (a companion lore names: Wren, Pip, Nix), else the townsfolk's;
## agreed facts only, within LORE_CHARS, a rumour as what is said. "" for
## none. In order (945 amended (2)): what is in sight or was asked about
## ([param about]; decision 400: "what is a stag" fell past the 600
## characters), her guide's facts for the places in [param guide]
## (guide_facts; within [param share] characters when above 0), the place
## she stands in ([param place]), then the rest. Each tier by weight, a tie
## in lore's file order (Lore.FILES and each file's own order, as known_by
## gives them: a stable sort, so where a fact sits in its file is lore's to
## say); a fact said once.
static func lore_words(who: String, about := PackedStringArray(), place := PackedStringArray(),
		guide: Array[String] = [], share := 0) -> String:
	var knower := lore_knower(who)
	var said: Array[String] = []
	var taken := {}
	var length := 0
	if not about.is_empty():
		length = _lore_fill(_by_weight(Lore.known_by(knower, about, "agreed")), LORE_CHARS, said, taken, length)
	if not guide.is_empty():
		length = _lore_fill(guide_facts(who, guide), length + share if share > 0 else LORE_CHARS, said, taken, length)
	if not place.is_empty():
		length = _lore_fill(_by_weight(Lore.known_by(knower, place, "agreed")), LORE_CHARS, said, taken, length)
	_lore_fill(_by_weight(Lore.known_by(knower, PackedStringArray(), "agreed")), LORE_CHARS, said, taken, length)
	return "What you know of the world: %s" % " ".join(said) if not said.is_empty() else ""


## Lore's knower for [param who]: her own (a companion lore names), else the townsfolk's.
static func lore_knower(who: String) -> String:
	return who.to_lower() if Lore.knowers().has(who.to_lower()) else "townsfolk"


## [param facts] (known_by's) said into [param said] while they fit [param budget] characters
## (LORE_CHARS at most) from [param length], each fact once ([param taken], by id), a rumour as one
## (289 amended (1), npc's side); a fact that does not fit is passed over for a shorter one. The
## length after.
static func _lore_fill(facts: Array[Dictionary], budget: int, said: Array[String], taken: Dictionary, length: int) -> int:
	for fact in facts:
		var id := str(fact["id"])
		if taken.has(id):
			continue
		var text := Hearsay.said_of(fact)
		if length + text.length() > mini(budget, LORE_CHARS):
			continue
		length += text.length() + 1
		taken[id] = true
		said.append(text)
	return length


## [param facts] weightiest first, a tie kept in the order given (945 amended (2): sort_custom alone
## is not stable, so which weight-2 facts fit was not fixed; known_by's order is lore's file order).
static func _by_weight(facts: Array[Dictionary]) -> Array[Dictionary]:
	var order := range(facts.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var wa := float(facts[a]["weight"])
		var wb := float(facts[b]["weight"])
		return wa > wb or wa == wb and a < b)
	var out: Array[Dictionary] = []
	for i: int in order:
		out.append(facts[i])
	return out


## Her guide's facts (945 amended (2)) for [param places] (FirstSteps.PLACES' kinds, in her order)
## that [param who] knows: each of the place's lore topics (companion_traits.json first_steps
## "guide" "topics"), in order: its own entry's facts when the topic is an entry (the temple's, not
## every fact that says "temple"), else those naming it; only common facts in Jeff's own words (the
## fact's source, else its entry's: Lore.known_by's "source"), never a rumour, a secret or one of the
## game's (lore's table, C:/dev/review/lore/companion_guide_places.md); each topic's by weight, in
## file order.
static func guide_facts(who: String, places: Array[String]) -> Array[Dictionary]:
	var knower := lore_knower(who)
	var topics: Dictionary = FirstSteps.guide_rules().get("topics", {})
	var out: Array[Dictionary] = []
	var seen := {}
	for kind in places:
		var of: Variant = topics.get(kind, [])
		for each: Variant in (of as Array if of is Array else [of]):
			var topic := str(each)
			if topic.is_empty():
				continue
			var own := Lore.entries().has(topic)
			for fact in _by_weight(Lore.known_by(knower, PackedStringArray([topic]), "agreed")):
				var id := str(fact["id"])
				if seen.has(id) or own and not id.begins_with(topic + ".") or fact["hearsay"] or fact["secret"] or fact["memory"] \
						or str(fact.get("source", "")) != "Jeff":
					continue
				seen[id] = true
				out.append(fact)
	return out


## What her lore facts should start with (decision 400): the kinds of
## creature she sees and the things asked about. The place she stands in
## comes after her guide's places (place_topics, 945 amended (2)).
func lore_topics(things: Array[Dictionary]) -> PackedStringArray:
	var out := PackedStringArray()
	for thing in things:
		if thing.get("monster", false) and str(thing["kind"]) not in out:
			out.append(str(thing["kind"]))
	var said := keeper_said()
	for kind in _asked_in(said):
		if kind not in out:
			out.append(kind)
	# A lore entry her player named ("what is a stag?").
	for id: String in Lore.entries():
		if id not in out and not said.is_empty() and RegEx.create_from_string("\\b%ss?\\b" % id.replace("_", " ")).search(said) != null:
			out.append(id)
	return out


## The place she stands in, as her lore's topic (945 amended (2), the coordinator's ruling (b): a
## companion in the town square speaks of the town): the name every screen gives her player's spot
## (where_in: "Umbrage" in the town and in its buildings, the level's own name, "The Wilds", out there), else the zone's own name.
func place_topics() -> PackedStringArray:
	var where := where_in(zone, _where_cell())
	return PackedStringArray([where if not where.is_empty() else zone])


## Whether she stands in a town (945 amended (2)): in a town's building, or where where_in names the
## place of one of the zone's town stores (a "stockpile" place's cell: "Umbrage").
func stands_in_town() -> bool:
	var where := where_in(zone, _where_cell())
	var level := _where_level(zone)
	return not where.is_empty() and (not str(level.get("town", "")).is_empty() or where in (level.get("towns", []) as Array))


## Her player's cell when they are with her in her zone, else hers.
func _where_cell() -> Vector2i:
	return keeper.tile if _alive(keeper) and keeper.zone == zone else tile


## The name every screen gives [param cell] in [param zone_name] (Level.where_name, decision 665
## amended), from what know_level kept (no parse in play): in a town's building, its town's name
## (as town_of_building); else the room's, else the level's; "" for none.
static func where_in(zone_name: String, cell: Vector2i) -> String:
	var level := _where_level(zone_name)
	var id := str(level.get("town", ""))
	var cut := id.find("/")
	if cut > 0 and (_zone_where.has(id.left(cut)) or Level.exists(id.left(cut))):
		var outside := _where_level(id.left(cut))
		var places: Dictionary = outside.get("places", {})
		var place: Variant = places.get(id.substr(cut + 1), places.get(id))
		if place is Dictionary and place.get("cell") is Vector2i:
			return Level.where_name(outside, place["cell"])
	return Level.where_name(level, cell)


## The kinds of a level's named places her "where you are" line may name (945 amended (2), the
## coordinator's list): never a stall, a post, the square's fire, the store or another kind.
const HERE_KINDS: Array[String] = ["temple", "healers_hut", "fishing", "refuge", "woodlot"]
## In a town, a named place within this many cells is the one she stands by.
const HERE_BY := 6
## Whether her player has found the place with Holdings id "area/key" (Main's: their own record,
## known_places or explored_places, as the guide tier reads it; nothing logged).
var found_place := Callable()


## Where she stands now, in one present-tense sentence, first in her Now: each turn (945 amended
## (2), the coordinator's design word: "I'm hoping we find a town soon", said in Umbrage's square).
## here_in on her own cell.
func here_words() -> String:
	return here_in(zone, tile, found_place)


## Where [param cell] of [param zone_name] is, as the screens name it (Level.where_name), in one
## sentence:
## - in a town's bounds (a room holding a town's store): "You are in Umbrage, inside the temple." in
##   a building there, "You are in Umbrage, by the temple." within HERE_BY of a named place of
##   HERE_KINDS, else "You are in Umbrage.";
## - elsewhere in a level with a town: "You are in the Wilds; Umbrage lies a short walk to the
##   east.", the nearest town by its room, or a named place of HERE_KINDS when [param found] says
##   her player has found it (finding one is a reward), the distance in words (here_far) and the
##   direction by World.compass;
## - in a level with no town (the crypt, the Ossuary, the Mughouse's floors, the hills): its own name,
##   after the room she is in when the screens name one ("You are in the entrance, in the Crypt of
##   the Fallen."), or with the town whose building it is ("You are in the Last Light Mughouse, in
##   Umbrage."); never a place from another level.
static func here_in(zone_name: String, cell: Vector2i, found := Callable()) -> String:
	if zone_name.is_empty():
		return ""
	var level := _where_level(zone_name)
	var towns: Array = level.get("towns", [])
	var name := Level.where_name(level, cell)
	if name.is_empty():
		name = place_name(zone_name)
	if towns.is_empty():
		var own := str(level.get("display_name", ""))
		if own.is_empty():
			own = place_name(zone_name)
		var town := where_in(zone_name, cell) if not str(level.get("town", "")).is_empty() else ""
		if not town.is_empty() and town != own:
			return "You are in %s, in %s." % [_here_mid(own), town]
		if name != own:
			return "You are in %s, in %s." % [_here_mid(name), _here_mid(own)]  # A room of it, as the screens say, and the level.
		return "You are in %s." % _here_mid(own)
	if name in towns:
		var building: Dictionary = _zone_buildings.get(zone_name, {}).get(cell, {})
		if not building.is_empty():
			return "You are in %s, inside %s." % [name, str(BUILDING_WORDS.get(str(building.get("slot", "")), building_short(building)))]
		var by := _here_nearest(zone_name, level, cell, false, found)
		if not by.is_empty() and int(by["far"]) <= HERE_BY:
			return "You are in %s, by %s." % [name, by["name"]]
		return "You are in %s." % name
	var near := _here_nearest(zone_name, level, cell, true, found)
	if near.is_empty():
		return "You are in %s." % _here_mid(name)
	if int(near["far"]) <= HERE_BY:
		return "You are in %s; %s lies close by." % [_here_mid(name), near["name"]]  # No way said: across a wall it can point wrong (voice's).
	return "You are in %s; %s lies %s to the %s." % [_here_mid(name), near["name"], here_far(int(near["far"])),
		World.compass(Vector2(near["at"] - cell))]


## The nearest named place to [param cell]: {name, at, far (cells, the larger of across and down)},
## {} for none. [param away]: a town by its room (its nearest cell) or a found place of HERE_KINDS;
## else (in a town) any place of HERE_KINDS.
static func _here_nearest(zone_name: String, level: Dictionary, cell: Vector2i, away: bool, found: Callable) -> Dictionary:
	var best := {}
	var towns: Array = level.get("towns", [])
	if away:
		for room: Variant in (level.get("rooms", {}) as Dictionary).values():
			if not room is Dictionary or str(room.get("name", "")) not in towns:
				continue
			for rect: Variant in room.get("rects", []):
				if rect is Rect2i:
					var at := Vector2i(clampi(cell.x, rect.position.x, rect.end.x - 1), clampi(cell.y, rect.position.y, rect.end.y - 1))
					best = _here_nearer(best, str(room["name"]), at, cell)
	var places: Dictionary = level.get("places", {})
	for key: String in places:
		var place: Variant = places[key]
		if not place is Dictionary or str(place.get("kind", "")) not in HERE_KINDS or not place.get("cell") is Vector2i:
			continue
		var shown := str(place.get("name", ""))
		if shown.is_empty() or shown.begins_with("a "):
			continue
		if away and not (found.is_valid() and bool(found.call("%s/%s" % [zone_name, key]))):
			continue
		best = _here_nearer(best, shown, place["cell"], cell)
	return best


static func _here_nearer(best: Dictionary, name: String, at: Vector2i, cell: Vector2i) -> Dictionary:
	var far := maxi(absi(at.x - cell.x), absi(at.y - cell.y))
	return {"name": name, "at": at, "far": far} if best.is_empty() or far < int(best["far"]) else best


## A place's distance in words, never a number: "close by", "a short walk", "a fair walk", "a long walk".
static func here_far(cells: int) -> String:
	if cells <= HERE_BY:
		return "close by"
	if cells <= 25:
		return "a short walk"
	if cells <= 70:
		return "a fair walk"
	return "a long walk"


## [param name] mid-sentence: "The Wilds" as "the Wilds".
static func _here_mid(name: String) -> String:
	return "the " + name.substr(4) if name.begins_with("The ") else name


## The words a question names a place by, its plain kind (945 amended (2), the coordinator's ruling: a
## newcomer does not know the names; lore's words, never "bread" or "food": the shop is often empty).
## A place is also found by its screen name ("the Last Light Mughouse", "Snagfin's Fishin' Hole").
const WAY_KINDS := {
	"temple": "temple|priest|shrine|altar",
	"inn": "inn|tavern|mughouse|ale|beds?|rooms?",
	"stockpile": "store|shop|buy|sell|trade",
	"healers_hut": "healer|healer's|hut|medicine man",
	"fishing": "fish|fishing|fishin'",
	"woodlot": "woodlot",
	"refuge": "refuge",
}
## The kinds of place in a town she always may point to from inside it (the coordinator's list: the
## temple, the store; the Mughouse comes by its door); the woodlot and the fishing hole in Umbrage's
## room only once found.
const WAY_TOWN_KINDS: Array[String] = ["temple", "stockpile"]
## The most ways she is given at once, nearest first.
const WAY_MOST := 3
## Where to go at all ("Where should we go?", "Which way?"): her ways, nearest first.
const WAY_GO := "(?i)\\b(where (should|shall|can|could|do|would|might) (we|i) (go|head)|which way|where to)\\b"
## A question of where to buy something (the coordinator's ruling on voice's read of transcript 4: all 18
## after answers to "Where can I buy bread?" sent him to a baker who is not in the game): the town's store
## and its way, and what it sells in the game's own goods, its conditions with it (STORE_STOCK: economy's facts, voice's words).
const WAY_BUY := "(?i)\\b(buy|buying|purchase|sell|selling|trade|shop|shopping)\\b"
const STORE_STOCK := ("it sells what the town's makers make and what caravans bring, so its shelf comes and goes: weapons, "
		+ "shields and bandages, and cooked food such as roast meat, roast perch or a travel ration while the town has a cook and "
		+ "food to spare, but no bread")
## The store's shelf as it stands, in her Now on a buying question (the coordinator's ruling on transcript 6: 11 of 12
## dropped STORE_STOCK's conditions; voice's words): what is on it, closed ("and nothing else": no bread or sword
## added to it), at most SHELF_MOST kinds, food first ("more besides" opens it, so bread is ruled out there); none
## of food; bare; shut while the town is threatened (economy: the counter refuses every sale then, 762).
## STORE_STOCK stands only where no economy runs (a bare scene).
const SHELF_ON := "on its shelf now: %s"
const SHELF_CLOSED := ", and nothing else"
const SHELF_MORE := ", and more besides, but no bread"
## On a question for bread (SHELF_BREAD_ASKED): said of the shelf, closed or open, bare or with no food, after a
## semicolon but on "more besides" (voice;
## economy: no bread item, but none ruled out, so "has", not "never sells"). Transcript 7: a closed list still
## drew bread from 5 of 24, "no bread today" put it on another day.
## Then "and you know of nowhere that sells any" (voice, 945 amended (2): five of transcript 8's 24 hinted at bread
## in another town; it went in with the switch-on, 945 amended (3)).
const SHELF_NO_BREAD := "it has no bread, and you know of nowhere that sells any"
const SHELF_BREAD_ASKED := "(?i)\\b(bread|loaf|loaves|bun|buns|baker|baker's|bakery)\\b"
const SHELF_NO_FOOD := "; no food today"
const SHELF_BARE := "its shelf is bare just now"
const SHELF_SHUT := "it's shut while the town's under threat"
const SHELF_MOST := 6
## Things said as "some" at any count in her shelf (voice: "a roast meat" reads as a slip she would copy): a name
## with no measure of its own. One with a measure ("bunch of herbs", "flask of wine") is counted by it.
const SHELF_SOME: Array[String] = ["roast"]
## Voice's leads: a buying question; a where-question naming nothing her Now or lore has.
const BUY_LEAD := "Answer in your own words: name the store, give its way just as your Now gives it, and tell what's on its shelf as your Now tells it."
const WAY_NONE := "You know of no such place here. Say in your own words that you don't know of one, and stop there: guess at no place, give no way, and say nothing of what is or isn't anywhere, here included."
## Words of a place's name that name nothing by themselves.
const WAY_NAME_SKIP: Array[String] = ["the", "a", "an", "of", "town's", "square's", "north", "south", "east", "west", "old"]


## The ways from [param cell] of [param zone_name] to the places she may point her player to, a
## sentence each, nearest first, WAY_MOST at most (945 amended (2), the coordinator's design on
## transcript 3, with his two changes; lore's clearance of the Mughouse and the store):
## - in a town's bounds: its temple, its store ("the town's store") and the building it has an inside
##   for ("The Last Light Mughouse", by its door), always (WAY_TOWN_KINDS); another place of HERE_KINDS once
##   [param found] says her player has found it;
## - elsewhere in a level with a town: the town by its room, and each found place of HERE_KINDS;
## - a level with no town: none.
## "The temple lies a short walk to the north-west." (here_far, World.compass on the true cells);
## "The temple lies close by." within HERE_BY, no way said. When [param heard] names a place by its
## kind or its name, that place alone; none when that place is not one she may point to (the hut
## not found yet): WAY_LEAD has her say she does not know the way.
static func ways_in(zone_name: String, cell: Vector2i, found := Callable(), heard := "") -> Array[String]:
	var level := _where_level(zone_name)
	var towns: Array = level.get("towns", [])
	var said: Array[String] = []
	if towns.is_empty():
		return said
	var in_town := Level.where_name(level, cell) in towns
	var spots := _way_spots(zone_name, level, cell, in_town, found)
	var asked := _way_asked(heard, _way_spots(zone_name, level, cell, in_town, Callable(), true))
	if not asked.is_empty():
		spots = spots.filter(func(spot: Dictionary) -> bool: return spot["name"] in asked)
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["far"]) < int(b["far"]))
	for spot: Dictionary in spots.slice(0, WAY_MOST):
		var name: String = spot["name"]
		name = name.substr(0, 1).to_upper() + name.substr(1)
		var kept := counter_words(str(spot.get("town", ""))) if spot["kind"] == "stockpile" else ""
		kept = "" if kept.is_empty() else "; " + kept  # TASK 74: nobody sent to a counter its keeper is not at.
		if int(spot["far"]) <= HERE_BY:
			said.append("%s lies close by%s." % [name, kept])
		else:
			said.append("%s lies %s to the %s%s." % [name, here_far(int(spot["far"])), World.compass(Vector2(spot["at"] - cell)), kept])
	return said


## What a where-to question of [param heard] asks, from [param cell] of [param zone_name] (945 amended
## (2)): "buy" (where to buy anything: the town's store, store_words), "go" (where to go at all: ways_in),
## "named" (a place of the level by its kind or a word of its name, one she may point to or not: ways_in,
## else WAY_LEAD alone and she says she does not know the way), "none" (nothing of the level: WAY_NONE).
static func way_kind(zone_name: String, cell: Vector2i, heard: String) -> String:
	if RegEx.create_from_string(WAY_BUY).search(heard) != null:
		return "buy"
	if RegEx.create_from_string(WAY_GO).search(heard) != null:
		return "go"
	var level := _where_level(zone_name)
	var in_town := Level.where_name(level, cell) in (level.get("towns", []) as Array)
	if not _way_asked(heard, _way_spots(zone_name, level, cell, in_town, Callable(), true)).is_empty():
		return "named"
	var low := heard.to_lower()
	var names: Array[String] = []
	for place: Variant in (level.get("places", {}) as Dictionary).values():
		if place is Dictionary:
			names.append(str(place.get("name", "")))
	for room: Variant in (level.get("rooms", {}) as Dictionary).values():
		if room is Dictionary:
			names.append(str(room.get("name", "")))
	for name in names:
		for word in name.to_lower().split(" ", false):
			if word.length() > 2 and word not in WAY_NAME_SKIP and RegEx.create_from_string("\\b%s\\b" % word).search(low) != null:
				return "named"
	return "none"


## The town's store from [param cell] of [param zone_name], a sentence for her Now (945 amended (2), voice's
## words): "The town's store lies a short walk to the north; on its shelf now: ...", shelf_words; "" when the
## level has no town's store.
static func store_words(zone_name: String, cell: Vector2i, heard := "") -> String:
	var level := _where_level(zone_name)
	var towns: Array = level.get("towns", [])
	var best := {}
	var places: Dictionary = level.get("places", {})
	for key: Variant in places:
		var place: Variant = places[key]
		var stocked := place is Dictionary and str(place.get("kind", "")) == "stockpile" and place.get("cell") is Vector2i
		if stocked and Level.where_name(level, place["cell"]) in towns:
			var spot := _way_spot(str(place.get("name", "")), "stockpile", place["cell"], cell)
			if best.is_empty() or int(spot["far"]) < int(best["far"]):
				best = spot
				best["town"] = "%s/%s" % [zone_name, key]
	if best.is_empty() or str(best["name"]).is_empty():
		return ""
	var name := str(best["name"])
	name = name.substr(0, 1).to_upper() + name.substr(1)
	var shelf := shelf_words(str(best["town"]), RegEx.create_from_string(SHELF_BREAD_ASKED).search(heard) != null)
	var kept := counter_words(str(best["town"])) if shelf != SHELF_SHUT else ""
	if not kept.is_empty():
		shelf += "; " + kept  # TASK 74: nobody sent to a counter its keeper is not at.
	if int(best["far"]) <= HERE_BY:
		return "%s lies close by; %s." % [name, shelf]
	return "%s lies %s to the %s; %s." % [name, here_far(int(best["far"])), World.compass(Vector2(best["at"] - cell)), shelf]


## [param word] (the name of [param id]) for more than one on her shelf: the catalog's own plural, else a name
## with a measure plural on its measure ("2 bunches of herbs", "2 flasks of wine"), else Main's rule.
static func _shelf_plural(id: String, word: String) -> String:
	if not str(Items.def(id).get("plural", "")).is_empty() or " of " not in word:
		return Main.counted_name(id, word)
	var measure := word.get_slice(" of ", 0)
	return Main._plural(measure) + word.substr(measure.length())


## What [param town]'s store (its stockpile place, "area/key") has on its shelf this moment, for her Now: the
## things a player may buy there (Economy.goods' shelf, stockpile.shop: the town's, never a player's), counted
## ("2 roast perch", "a sword", "some roast meat"), food first, at most SHELF_MOST kinds, closed or "more
## besides"; "no food today" when none is food; bare when empty; shut while the town is threatened. Read from
## memory: no level read, no path. [param bread]: the question is for bread; the shelf ends "it has no bread".
static func shelf_words(town: String, bread := false) -> String:
	if World.economy == null:
		return STORE_STOCK
	if World.towns != null and not World.towns.threatened(town).is_empty():
		return SHELF_SHUT
	var counts := {}
	for uid: int in World.economy.stockpile.shop(town):
		var id := World.economy.stockpile.book.id_of(uid)
		if not id.is_empty():
			counts[id] = int(counts.get(id, 0)) + 1
	if counts.is_empty():
		return SHELF_BARE + ("; " + SHELF_NO_BREAD if bread else "")
	var rows: Array = []
	for id: String in counts:
		rows.append({"id": id, "count": counts[id], "food": Items.has_tag(id, "food")})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["food"] != b["food"]:
			return a["food"]
		return a["count"] > b["count"] if a["count"] != b["count"] else str(a["id"]) < str(b["id"]))
	var fed := rows.any(func(row: Dictionary) -> bool: return row["food"])
	var words := PackedStringArray()
	for row: Dictionary in rows.slice(0, SHELF_MOST):
		var id := str(row["id"])
		var word := Items.name_of(id)
		word = word.left(1).to_lower() + word.substr(1)
		if id in SHELF_SOME:
			words.append("some " + word)
		elif int(row["count"]) > 1:
			words.append("%d %s" % [row["count"], _shelf_plural(id, word)])
		else:
			words.append(("an " if word.left(1) in "aeiou" else "a ") + word)
	var listed := words[0] if words.size() == 1 else ", ".join(words.slice(0, words.size() - 1)) + " and " + words[-1]
	if rows.size() > SHELF_MOST:
		if bread:  # every join ends on SHELF_NO_BREAD after a semicolon, the wider "no food today" first (voice)
			return SHELF_ON % listed + ", and more besides, but " + ("no food today; " if not fed else "") + SHELF_NO_BREAD
		return SHELF_ON % listed + SHELF_MORE + ("" if fed else SHELF_NO_FOOD)
	var said := SHELF_ON % listed + SHELF_CLOSED
	if not fed:
		return said + ("; " + SHELF_NO_BREAD if bread else SHELF_NO_FOOD)  # asked for bread: the closed shelf's form (voice)
	return said + ("; " + SHELF_NO_BREAD if bread else "")


## The places ways_in may name from [param cell]: [{name, kind, at, far}]. [param every]: each place
## of its kinds whether or not it may be pointed to (to tell a question naming one apart).
static func _way_spots(zone_name: String, level: Dictionary, cell: Vector2i, in_town: bool, found: Callable,
		every := false) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	var towns: Array = level.get("towns", [])
	if not in_town or every:
		for room: Variant in (level.get("rooms", {}) as Dictionary).values():
			if not room is Dictionary or str(room.get("name", "")) not in towns:
				continue
			var best := {}
			for rect: Variant in room.get("rects", []):
				if rect is Rect2i:
					var at := Vector2i(clampi(cell.x, rect.position.x, rect.end.x - 1), clampi(cell.y, rect.position.y, rect.end.y - 1))
					best = _here_nearer(best, str(room["name"]), at, cell)
			if not best.is_empty() and not in_town:
				best["kind"] = "town"
				spots.append(best)
	var places: Dictionary = level.get("places", {})
	for key: String in places:
		var place: Variant = places[key]
		if not place is Dictionary or not place.get("cell") is Vector2i:
			continue
		var kind := str(place.get("kind", ""))
		var shown := str(place.get("name", ""))
		if shown.is_empty() or shown.begins_with("a ") or (kind not in HERE_KINDS and kind != "stockpile"):
			continue
		var of_town := Level.where_name(level, place["cell"]) in towns
		if kind == "stockpile" and not of_town:
			continue
		var may := kind in WAY_TOWN_KINDS and of_town and in_town or found.is_valid() and bool(found.call("%s/%s" % [zone_name, key]))
		if every or may:
			spots.append(_way_spot(shown, kind, place["cell"], cell))
			if kind == "stockpile":
				spots[-1]["town"] = "%s/%s" % [zone_name, key]  # Its counter's keeper (counter_words).
	for door: Dictionary in level.get("doors", []):
		if (in_town or every) and Level.where_name(level, door["at"]) in towns:
			spots.append(_way_spot(place_name(str(door["inside"])), str(door["use"]), door["at"], cell))
	return spots


static func _way_spot(name: String, kind: String, at: Vector2i, cell: Vector2i) -> Dictionary:
	return {"name": name, "kind": kind, "at": at, "far": maxi(absi(at.x - cell.x), absi(at.y - cell.y))}


## Whether the keeper of town store [param town] ("area/key", its stockpile place) is at its counter, for the store's
## way in her Now (TASK 74: she sends nobody to a counter he is not at; 560 amended (2): one nobody fronts trades
## nothing), by his day (keeper_at_work, from his worker's record: a body not spawned while her player is far still
## has its day): "" in his work hours (he is at it or on his way to it), while anyone fronts it (World.counter_fronted),
## where there is no counter in this zone to ask of or it is drawn as nothing (Level.undrawn: the package off till maps'
## line draws it), and where the town has no merchant on its books (nothing known of
## one). Else when he is back, a quarter hour a step, a day at most: COUNTER_BACK_SOON within the hour,
## COUNTER_BACK_MORNING before noon, else COUNTER_BACK_MIDDAY; COUNTER_NOBODY when every merchant of it is away.
## [param at]: the world step to read his day at (the tests'), now when under 0.
static func counter_words(town: String, at := -1.0) -> String:
	if town.is_empty() or World.production == null:
		return ""
	var shop: Chest = null
	for entity: GridEntity in World.entities():
		if entity is Chest and (entity as Chest).shop and World.shop_place(entity) == town:
			shop = entity
			break
	# Drawn as nothing (734 amended (7); main's level until maps' switch-on line): no counter there to speak of (TASK 74,
	# the coordinator's change: the piece lands off).
	if shop == null or chest_kind(shop).is_empty() or World.counter_fronted(shop) != null:
		return ""
	var keepers: Array[Dictionary] = []
	for id: String in World.production.worker_ids(town):
		var who := World.production.worker(id)
		if "merchant" in who.get("trades", []) or str(who.get("type", "")) == "merchant":
			keepers.append(who)
	if keepers.is_empty():
		return ""
	var now := at if at >= 0.0 else float(World.steps)
	var quarter := DayNight.day_steps / 96.0
	var back := -1.0
	for who: Dictionary in keepers:
		if bool(who.get("away", false)):
			continue
		for step in range(97):
			var when := now + step * quarter
			if back >= 0.0 and when >= back:
				break
			if keeper_at_work(who, when):
				back = when
				break
	if back < 0.0:
		return COUNTER_NOBODY
	if back <= now:
		return ""
	if back - now <= 4.0 * quarter:
		return COUNTER_BACK_SOON
	return COUNTER_BACK_MORNING if DayNight.hour(back) < 12.0 else COUNTER_BACK_MIDDAY


## Whether merchant [param who] (a worker's record) is at his work at world step [param at] by his day
## (Resident.doing_at: his trade's day, his hidden type, his own clock, the temple day, his mood).
static func keeper_at_work(who: Dictionary, at: float) -> bool:
	var id := str(who.get("id", ""))
	var trades: Array = who.get("trades", [])
	var trade := "merchant" if "merchant" in trades or trades.is_empty() else str(trades[0])
	return Resident.doing_at(trade, DayNight.hour(at), Season.name_at(at), str(who.get("type", "")), id, Townsfolk.day_of(at),
		Townsfolk.mood_of(World.production, id)) == Resident.Doing.WORK


## What chest [param entity] is to her (734 amended (7), TASK 74): "" drawn as nothing (not there to her),
## "counter" a town's shop counter (COUNTER_WORD, never a chest), else "chest".
static func chest_kind(entity: GridEntity) -> String:
	if not entity is Chest or Level.undrawn(entity):
		return ""
	return "counter" if (entity as Chest).shop else "chest"


## The names of the places [param spots] that [param heard] names, by WAY_KINDS or by the place's own
## name ("the Mughouse" finds the Last Light Mughouse by its kind words, "Umbrage" the town); [] when it
## names none (where to go at all).
static func _way_asked(heard: String, spots: Array[Dictionary]) -> Array[String]:
	var asked: Array[String] = []
	if heard.is_empty():
		return asked
	var low := heard.to_lower()
	for spot: Dictionary in spots:
		var words := str(WAY_KINDS.get(spot["kind"], ""))
		var own := str(spot["name"]).to_lower().trim_prefix("the ")
		var named := low.contains(own)
		if not named and not words.is_empty():
			named = RegEx.create_from_string("\\b(%s)\\b" % words).search(low) != null
		if named and str(spot["name"]) not in asked:
			asked.append(str(spot["name"]))
	return asked


static func _where_level(zone_name: String) -> Dictionary:
	if not _zone_where.has(zone_name):
		know_level(zone_name, Level.load_level(zone_name) if Level.exists(zone_name) else {})
	return _zone_where[zone_name]


## Whether [param zone_name]'s level is out of doors (its "outdoor"), from what know_level kept.
static func zone_outdoor(zone_name: String) -> bool:
	return _where_level(zone_name).get("outdoor", false) == true


static func place_name(zone_name: String) -> String:
	if not _place_names.has(zone_name):
		know_level(zone_name, Level.load_level(zone_name) if Level.exists(zone_name) else {})
	return _place_names[zone_name]


## What she reads of level [param zone_name] (its name, kind of place and
## buildings), from [param level] as Level.load_level gives it: Main hands
## her each level it loads, so she parses none in play (perf: a first turn
## in a zone parsed it again, 145 ms). One she was not handed is read once.
static func know_level(zone_name: String, level: Dictionary) -> void:
	var shown := str(level.get("display_name", ""))
	_place_names[zone_name] = shown if not shown.is_empty() else zone_name.replace("_", " ")
	_zone_kinds[zone_name] = str(level.get("terrain", {}).get("zone", "indoors"))
	Guide.know_level(zone_name, level)  # The ground her guided walk keeps off there (980).
	var buildings: Array = level.get("buildings", [])
	var inside: Dictionary = level.get("building_cells", Level.inside_cells(buildings))
	var cells: Dictionary[Vector2i, Dictionary] = {}
	for cell: Vector2i in inside:
		var building: Dictionary = buildings[inside[cell]]
		if BUILDING_WORDS.has(str(building.get("slot", ""))) or building.has("kind"):
			cells[cell] = building
	_zone_buildings[zone_name] = cells
	# Where a cell is, as the screens name it (945 amended (2): where_in), and its towns' names.
	var where := {"rooms": level.get("rooms", {}), "display_name": shown, "town": level.get("town", ""),
		"places": level.get("places", {}), "outdoor": level.get("outdoor", false) == true}
	var towns: Array[String] = []
	for place: Variant in (where["places"] as Dictionary).values():
		# A town is a named room holding a town store (Umbrage); a level with a store and no room for it
		# names every cell for itself, and is no town's bounds (resident_test's room).
		if place is Dictionary and str(place.get("kind", "")) == "stockpile" and place.get("cell") is Vector2i 				and not Level.room_at(where, place["cell"]).is_empty():
			var name_there := Level.where_name(where, place["cell"])
			if not name_there.is_empty() and name_there not in towns:
				towns.append(name_there)
	where["towns"] = towns
	# The buildings with a level inside (the inn's shell, the Last Light Mughouse): by their front cell,
	# for ways_in (945 amended (2)).
	var doors: Array[Dictionary] = []
	for building: Variant in buildings:
		if building is Dictionary and not str(building.get("inside", "")).is_empty() and building.get("rect") is Rect2i:
			doors.append({"inside": str(building["inside"]), "use": str(building.get("use", "")),
				"at": Level.front_cell(building["rect"], building.get("facing", Vector2i(0, 1)))})
	where["doors"] = doors
	_zone_where[zone_name] = where


static func _zone_kind(zone_name: String) -> String:
	if not _zone_kinds.has(zone_name):
		know_level(zone_name, Level.load_level(zone_name) if Level.exists(zone_name) else {})
	return _zone_kinds[zone_name]


## Where she is, for a fact: the level's name ("the castle").
static var _place_names: Dictionary[String, String] = {}
## Each level's rooms, display name, town, places, outdoor and towns' names (know_level; where_in).
static var _zone_where: Dictionary[String, Dictionary] = {}


func _place_words() -> String:
	return place_name(World.zone.name if World.zone != null else "")


## Words that start a name with its own article or measure: the name keeps
## it ("half a cut coin", "the coin's other half") (294 amended (1), voice's).
const OWN_ARTICLE: Array[String] = ["a", "an", "the", "some", "half"]
## Heads said with "some" (voice's pick: food and loose stuff): "some
## herbs", "some roast meat".
const SOME_HEADS: Array[String] = ["herbs", "meat", "ore", "wood", "cloth", "food", "iron", "spice", "flint", "wine",
	"grain", "leather", "berries", "mushrooms", "truffles", "feathers", "reeds", "nails"]
## Heads said bare, worn or used things in the plural or a pair ("soft
## boots", "bone dice", "leather armour"); any other plural head is bare too.
const BARE_HEADS: Array[String] = ["dice", "armour"]
## Heads said with "the": one thing of its kind ("the holy remains").
const THE_HEADS: Array[String] = ["remains"]


## [param word] with its article (294 amended (1), voice's pick): none when the
## name brings its own ("half a cut coin"); its head (the word before " of ",
## else its last) decides: "the" for THE_HEADS, "some" for SOME_HEADS, none
## for BARE_HEADS or another plural, else "a" or "an" by its first letter,
## either case ("an Encolpion Amulet"). A measure keeps its "a": "a bunch of
## herbs", "a pair of tusks".
static func _a(word: String) -> String:
	if word.is_empty():
		return "a " + word
	var lower := word.to_lower()
	if lower.get_slice(" ", 0) in OWN_ARTICLE:
		return word
	var before_of := lower.get_slice(" of ", 0)
	var head := before_of.get_slice(" ", before_of.get_slice_count(" ") - 1)
	if head in THE_HEADS:
		return "the " + word
	if head in SOME_HEADS:
		return "some " + word
	if head in BARE_HEADS or head.ends_with("s") and not head.ends_with("ss") and not head.ends_with("'s"):
		return word
	return ("an " if lower[0] in "aeiou" else "a ") + word


## Whether she was told to stay where she is: HOLD, standing as her
## player's instruction (Main.travel leaves her behind then).
func stays_put() -> bool:
	return stance == Stance.HOLD and not standing_instruction().is_empty()


## Whether a player is near enough to hear her (HEARING_RANGE, in her
## zone), or her player fallen and waiting to rise (still there, and
## listening): with nobody to hear, her voice is not asked (the world runs
## on without players, and so may she).
func heard_by_anyone() -> bool:
	if _keeper_down:
		return true
	for entity in World.get_entities():
		if entity is Player and entity.spawned and World.distance(tile, entity.tile) <= HEARING_RANGE:
			return true
	return false


static func _sync_result(ask: Dictionary, answer: Dictionary) -> Dictionary:
	return {"kind": ask["kind"], "serial": ask["serial"], "trigger": ask["trigger"],
		"prompt": render(ask["messages"]) if ask.has("messages") else "%s\n\n%s" % [ask["system"], ask["user"]],
		"raw": JSON.stringify(answer),
		"answer": answer, "error": "", "latency_ms": 0, "spoken_to": ask.get("spoken_to", false), "asked": ask.get("asked", false),
		"heard": ask.get("heard", ""),
		"always": ask.get("always", false)}


## The hands' ask: who she is, the situation, what she sees around her,
## the standing instruction.
func stance_prompt() -> String:
	var around := perception()
	return "%s\n%s\n%s%s" % [identity(), situation_text(), around + "\n" if not around.is_empty() else "",
		_instruction_line()]


## The voice's ask, as chat messages: the system message (her card, the
## world, now), then the exchange, a user's turn last. [param asked]: her
## player has just spoken to her, so she may answer with a stance.
func voice_messages(asked := false, heard := "") -> Array[Dictionary]:
	_offering = []
	_place_sight = ""
	var who := keeper_name()
	var instructed := CARD_INSTRUCTED % [who, who] if not standing_instruction().is_empty() else ""
	_sky_asked = asks_about_sky(heard)
	var here := here_words()  # Where she stands, first (945 amended (2)).
	# "Where are we?" and "Where should we go?" (945 amended (2)): the only compass words in her Now
	# are the ways to places; her player and what she sees are told in plain words.
	var where_asked := not here.is_empty() and asks_where(heard)
	var way_asked := not here.is_empty() and not where_asked and asks_way(heard)
	_plain_ways = where_asked or way_asked
	var now: Array[String] = [voice_situation(), others_here(), PLAYERS_UNSEEN]
	if not here.is_empty():
		now.push_front(here)
	if asks_about_items(heard):
		now.append(carried())
	# In the last turn, after the question, as a quiet moment's focus is (pair 5:
	# in Now:, both runs said "It's quiet here, but that doesn't mean it's safe").
	# "Where are we?" is answered with where she stands, not taken for the place ask on one thing
	# there (945 amended (2): it got the crypt stair in Umbrage's square, 0 of 24).
	var place_note := place_words_now() if asks_about_place(heard) and not _plain_ways else ""
	var place_ask := ""
	if where_asked:
		place_note = "%s %s" % [here, WHERE_LEAD]
	elif way_asked:
		match way_kind(zone, tile, heard):
			"buy":
				var store := store_words(zone, tile, heard)
				if store.is_empty():
					place_note = "%s %s" % [here, WAY_NONE]
				else:
					now.insert(1, store)  # After where she stands.
					place_note = "%s %s" % [here, BUY_LEAD]
					if [COUNTER_BACK_SOON, COUNTER_BACK_MIDDAY, COUNTER_BACK_MORNING, COUNTER_NOBODY].any(func(kept: String) -> bool: return kept in store):
						place_note += " " + COUNTER_LEAD  # TASK 74: nobody sent to a counter its keeper is not at.
			"none":
				place_note = "%s %s" % [here, WAY_NONE]
			_:
				# A way her here line gives already is not said twice (voice's read of transcript 4).
				var said_here := here.to_lower()
				var ways := ways_in(zone, tile, found_place, heard).filter(func(way: String) -> bool:
					return not said_here.contains(way.to_lower().trim_suffix(".")))
				place_note = " ".join(([here] as Array[String]) + ways + ([WAY_LEAD] as Array[String]))
	elif not place_note.is_empty():
		var brief := place_brief(World.zone.name if World.zone != null else "", false)
		if bool(brief["real"]):
			place_note = "%s %s" % [brief["text"], PLACE_LEAD]
			place_ask = str(brief["ask"])
			_place_sight = str(brief.get("sight", ""))
	now.append(doing())
	if not _fight_told.is_empty() and World.tick <= _fight_told_until and not _was_in_fight:
		now.append(_fight_told)  # TASK 97: the fight just ended, as she saw it (no rule: naming "others" drew them, the model read).
	if not works_as.is_empty():
		now.append("While %s is away you stay in this town and work as its %s." % [who, works_as])
	var heard_now := heard_words()
	if not heard_now.is_empty():
		now.append(heard_now)
	var topics := mentioned_topics()
	if not topics.is_empty():
		now.append("You have already mentioned: %s." % ", ".join(topics))
	if not standing_instruction().is_empty():
		now.append("What %s asked of you still stands: %s" % [who, standing_instruction()])
	now.append(run_summary(false))
	var things := perceived()
	var around := perception(things) if surroundings_keys(things) != _around_said or asks_about_surroundings(heard) else ""
	var met := " How you and %s met: %s" % [who, how_we_met] if not how_we_met.is_empty() else ""
	var since := grown.prompt_words()
	if not since.is_empty():
		met += " " + since
	# What she has heard of the world and believes, as hearsay (decision 442).
	var rumours := Hearsay.prompt_words(self.heard)
	if not rumours.is_empty():
		met += " " + rumours
	var bond := str(bond_words.call()) if bond_words.is_valid() else ""
	if not bond.is_empty():
		met += " " + bond
	var sick := str(sick_words.call()) if sick_words.is_valid() else ""
	if not sick.is_empty():
		met += " " + sick
	var leans := focus_words()
	if not leans.is_empty():
		met += " " + leans
	var roads := str(guide_words.call()) if guide_words.is_valid() else ""
	if not roads.is_empty():
		met += " " + roads
	if not guide_note.is_empty():
		now.append(guide_note)
		guide_note = ""
	var scouted := scouted_words()
	if not scouted.is_empty():
		now.append(scouted)
	var standing := standing_words()
	if not standing.is_empty():
		met += " " + standing
	var known := Companion.lore_words(_name_of(self), lore_topics(things), place_topics(), guide_places, guide_share)
	var system := "%s %s%s%s\n\n%s%s\n\nNow: %s\n\n%s%s" % [identity(), card, met, instructed, where_world(),
		"\n" + known if not known.is_empty() else "", " ".join(now),
		around + "\n\n" if not around.is_empty() else "", VOICE_RULES % [who, who]]
	if capsule_style:
		# The A/B's October side (99330a99): card, world, now, four rules.
		system = "%s %s%s\n\n%s\n\nNow: %s\n\n%s" % [identity(), card, instructed, where_world(), " ".join(now),
			CAPSULE_RULES % [who, who, who, who]]
	_plain_ways = false
	# No way in her Now: the primer's compass sentence is left out, so she is not handed the four
	# words with nothing to use them on (945 amended (2), the coordinator's note on transcript 3).
	if not has_compass(" ".join(now) + " " + around + " " + place_note):
		system = system.replace(VOICE_COMPASS, "")
	var addressed := addressed_to(heard)
	var speaker := heard.get_slice(" ", 0)
	if asked:
		match addressed:
			"her":
				system += "\n\n" + VOICE_FOR_HER % [who, " by name" if _says_name(heard) else ", and no one else is near"]
			"other":
				system += "\n\n" + VOICE_FOR_OTHER % [who, " and ".join(_others_named(heard))]
			_:
				system += "\n\n" + VOICE_OPEN % [who, " and ".join(others_near())]
		var kinds := asked_about()
		if not kinds.is_empty() and addressed != "other":
			# What she knows of what was mentioned, right by the answer it is for.
			system += "\nWhat you know of what %s mentioned: %s" % [who, knowledge_of(kinds)]
		if addressed != "other":
			system += "\n" + VOICE_ASKED % [who, who, who, who, who]
			if addressed == "her":
				system += "\n" + VOICE_FELT % [who, who]
			_offering = can_do()
			if not _offering.is_empty():
				var listed: Array[String] = []
				for i in _offering.size():
					listed.append("%d: %s" % [i + 1, _offering[i]["words"]])
				system += "\n" + VOICE_CAN_DO % ["\n".join(listed), who]
	elif addressed == "her":
		system += "\n\n" + VOICE_NAMED % speaker
		if speaker != keeper_name():
			system += " " + VOICE_NAMED_OTHER % [speaker, keeper_name(), speaker, speaker]
	elif addressed == "open":
		system += "\n\n" + VOICE_OPEN % [speaker, " and ".join(others_near())]
	elif addressed == "other":
		# Someone else's line to another (803 amended: the rules no longer say
		# who a line is for, so each ask is told, as for her player's).
		system += "\n\n" + VOICE_FOR_OTHER % [speaker, " and ".join(_others_named(heard))]
	if not _repeat_note.is_empty():
		system += "\n\nYou have just said \"%s\" already: never say it again. Say something new about what just happened, or answer with just: ..." % _repeat_note
		_repeat_note = ""
	var messages: Array[Dictionary] = [{"role": "system", "content": system}]
	for turn: Dictionary in _exchange:
		var role: String = turn["role"]
		if messages.size() == 1 and role == "assistant":
			continue  # The exchange opens with something said to her or seen.
		# What anyone said is labelled with who said it: "Bo: over here!".
		var who_said := str(turn.get("speaker", ""))
		var text := "%s: %s" % [who_said, turn["text"]] if role == "user" and not who_said.is_empty() else str(turn["text"])
		if messages.back()["role"] == role and role == "assistant":
			# Two of her lines are two replies, never one: a moment between.
			messages.append({"role": "user", "content": "[A moment passes.]"})
			messages.append({"role": role, "content": text})
		elif messages.back()["role"] == role:
			messages.back()["content"] += "\n" + text
		else:
			messages.append({"role": role, "content": text})
	if messages.back()["role"] != "user":
		messages.append({"role": "user", "content": "[A moment passes.]"})
	if not place_note.is_empty() and not place_ask.is_empty():
		# Place A/B arm B: the brief first, then her player's own line with the
		# question on the one thing after it, so their turn ends on that thing.
		# Narration after their line stays above the brief; with no line of theirs
		# in the turn, the question is theirs alone.
		var lines := str(messages.back()["content"]).split("\n")
		var theirs := "%s: What do you think of this place?" % who
		for i in range(lines.size() - 1, -1, -1):
			if lines[i].begins_with(who + ": "):
				theirs = lines[i]
				lines.remove_at(i)
				break
		lines.append("[%s]" % place_note)
		lines.append("%s %s" % [theirs, place_ask])
		messages.back()["content"] = "\n".join(lines)
	elif not place_note.is_empty():
		messages.back()["content"] += "\n[%s]" % place_note
	if not _quiet_focus.is_empty():
		# A quiet moment's one thing to speak of (803 amended), in the last turn.
		var last: String = messages.back()["content"]
		messages.back()["content"] = ("[A moment passes. %s]" % _quiet_focus) if last == "[A moment passes.]" \
			else "%s\n[%s]" % [last, _quiet_focus]
		_quiet_focus = ""
	return messages


## The voice's messages as one text, for the log and the tests.
func voice_prompt(_trigger := "", heard := "") -> String:
	return render(voice_messages(not heard.is_empty(), heard))


static func render(messages: Array) -> String:
	var parts: Array[String] = []
	for message: Dictionary in messages:
		parts.append("%s: %s" % [message["role"], message["content"]])
	return "\n\n".join(parts)


## Something seen or done, for the exchange: "[Sneak died.]".
func _narrate(text: String) -> void:
	var told := "[%s]" % text.strip_edges()
	if not _exchange.is_empty() and _exchange[-1]["role"] == "user" and str(_exchange[-1]["text"]) == told:
		return  # The same again in a row is told once (803 amended (8): a lunge leapt clear of, five times in one turn).
	_add_turn("user", told, true)


## A turn of the exchange, written to her transcript as well. Words in a
## user's turn are [param speaker]'s (her player's by default).
func _add_turn(role: String, text: String, narration := false, speaker := "") -> void:
	var who := "" if narration or role == "assistant" else speaker if not speaker.is_empty() else keeper_name()
	Transcript.record(_name_of(self), _name_of(self) if role == "assistant" else who, text)
	_exchange.append({"role": role, "text": text, "speaker": who})
	if _exchange.size() > EXCHANGE_KEPT:
		_exchange.pop_front()


## What she is set on and doing, in her world: "You are keeping beside Jeff
## and fighting whatever comes at either of you; right now you are
## attacking Brute."
func doing() -> String:
	var words := STANCE_WORDS[stance] % keeper_name() if "%s" in STANCE_WORDS[stance] else STANCE_WORDS[stance]
	var action := ""
	match current_intent:
		Intent.ATTACK:
			action = "attacking %s" % (refer(intent_target) if _alive(intent_target) else "a monster")
		Intent.RETREAT:
			action = "pulling away from the monsters"
		Intent.HOLD:
			action = "holding your ground"
		Intent.YIELD:
			action = "stepping out of %s's way" % keeper_name()
		Intent.IDLE:
			action = "waiting"
		Intent.REST:
			action = "resting, as %s asked" % keeper_name()
		Intent.SLEEP:
			action = "asleep by the fire, while %s keeps watch" % keeper_name()
		Intent.DODGE:
			action = "leaping clear of %s" % _dodge_from
		Intent.ERRAND:
			action = "on your way to %s" % errand.get("words", "do what you were asked")
		Intent.MINE:
			action = "mining the ore seam near %s" % keeper_name()
		Intent.AVOID:
			action = "keeping well clear of the great bear"
		Intent.GUIDE:
			action = "leading %s to %s" % [keeper_name(), guide.goal.get("name", "where they asked") if guide != null else "where they asked"]
		_:
			action = "keeping by %s" % keeper_name()
	return "You are %s; right now you are %s." % [words, action]


## The hour and the weather in words: DayNight's (describe, decision 389),
## kept here by name for those that read them from Companion.
const HOURS := DayNight.HOURS
const WEATHER_WORDS := DayNight.WEATHER_WORDS


static func time_words(hour: float) -> String:
	return DayNight.time_words(hour)


## Words that ask about the hour or the sky: then her voice is told them
## in full (where_words). Otherwise only a storm: told every time, a voice
## brought the sky up in 10 of 24 lines unasked, and still 6 when told to
## leave it out; told the night, in most lines at night. The night reaches
## her when it matters, with the wolves (_warn_wolves).
const SKY_WORDS := "(?i)\\b(time|hour|late|early|day|night|dark\\w*|light|dawn|dusk|morning|evening|noon|midday|sun\\w*|moon|stars?|sky|weather|rain\\w*|wet|fog\\w*|mist\\w*|storm\\w*|wind\\w*|cloud\\w*|cold|warm)\\b"
## Whether the words her voice answers now ask about the hour or the sky.
var _sky_asked := false
## The kind of place this zone is (level.json's "zone", DayNight.ZONES),
## by zone name, read once.
static var _zone_kinds: Dictionary[String, String] = {}


## Where she is and the hour, for her voice, in one sentence: outdoors
## under the sky (or inside a building, or under a roof there) with the
## season and the weather (DayNight.describe, decision 391), indoors, in a
## cave or a dungeon.
func where_words(full := true) -> String:
	var hour := time_words(DayNight.hour(DayNight.now()))
	if not full:
		return _where_briefly()
	if World.outdoor:
		var now: String = DayNight.describe(World.fields.region, DayNight.now())["sentence"]
		var outside := now.left(1).to_lower() + now.substr(1)
		var inside := inside_words()
		if not inside.is_empty():
			return "%s; outside, %s" % [inside, outside]
		if World.fields.outdoor and not World.fields.under_sky(tile):
			return "You are under a roof; outside, %s" % outside
		return "%s You are outdoors, under the sky, with forest all around the edge of this place." % now
	if not inside_words().is_empty():
		return "%s; outside it is %s." % [inside_words(), hour]
	match _zone_kind(World.zone.name if World.zone != null else ""):
		"cave":
			return "You are in a cave; outside it is %s." % hour
		"dungeon":
			return "You are below ground, in old stone halls; above them is %s." % hour
		_:
			return "You are indoors; outside it is %s." % hour


## where_words when nothing asked about the hour or the sky: the place,
## and a storm.
func _where_briefly() -> String:
	if World.outdoor:
		var storm := " A storm is raging." if str(World.fields.weather.get("kind", "")) == "storm" else ""
		var inside := inside_words()
		if not inside.is_empty():
			return "%s.%s" % [inside, storm]
		if World.fields.outdoor and not World.fields.under_sky(tile):
			return "You are under a roof.%s" % storm
		return "You are outdoors, under the sky, with forest all around the edge of this place.%s" % storm
	if not inside_words().is_empty():
		return inside_words() + "."
	match _zone_kind(World.zone.name if World.zone != null else ""):
		"cave":
			return "You are in a cave."
		"dungeon":
			return "You are below ground, in old stone halls."
		_:
			return "You are indoors."


## Buildings in words, by slot, their size said (decision 391: inside
## Pip's house she was told she was outdoors, under the sky).
const BUILDING_WORDS := {"building.hut": "a small hut", "building.house": "a house", "building.shed": "a shed",
	"building.temple": "the temple", "building.healers_hut": "the healer's hut"}
## Each zone's inside cells -> the building there (Level's "building_cells",
## decision 488: a building of blocks is in by any of its cells), by zone
## name, read once.
static var _zone_buildings: Dictionary[String, Dictionary] = {}


## The building whose inside holds [param cell] in this zone (Level's
## {slot, rect, use, town, ...}), {} for none.
static func building_at(cell: Vector2i) -> Dictionary:
	var zone_name := World.zone.name if World.zone != null else ""
	if not _zone_buildings.has(zone_name):
		know_level(zone_name, Level.load_level(zone_name) if Level.exists(zone_name) else {})
	return _zone_buildings[zone_name].get(cell, {})


## [param building] in words: what the town uses it for ("the forge"),
## else its kind by size ("a small hut"), and whose home it is when a
## resident's is ("Snagfin's home"): "the forge (a small hut)", "a house
## (Snagfin's home)".
static func building_words(building: Dictionary) -> String:
	var kind := str(BUILDING_WORDS.get(str(building.get("slot", "")), building.get("words", "a building")))
	var use := str(building.get("use", ""))
	var words := "the %s (%s)" % [use.replace("_", " "), kind] if not use.is_empty() and not kind.begins_with("the ") else kind
	var owners: Array[String] = []
	for body: GridEntity in World.townsfolk():
		var resident := body as Resident
		if resident != null and resident.places.get("home") == building["rect"]:
			var who := resident.person if not resident.person.is_empty() else _name_of(resident)
			if who not in owners:
				owners.append(who)
	if not owners.is_empty():
		words += " (%s's home)" % " and ".join(owners)
	return words


## "You are inside a house (Snagfin's home)" when she stands in a
## building, else "".
func inside_words() -> String:
	var building := building_at(tile)
	return "" if building.is_empty() else "You are inside %s" % building_words(building)


## The short name of [param building], for an errand: "the forge", "the hut".
static func building_short(building: Dictionary) -> String:
	var use := str(building.get("use", ""))
	if not use.is_empty():
		return "the " + use.replace("_", " ")
	return "the " + str(building.get("slot", "building.building")).trim_prefix("building.").replace("_", " ").replace("healers", "healer's")


## Whether [param heard] asks about the hour or the sky (SKY_WORDS).
static func asks_about_sky(heard: String) -> bool:
	return not heard.is_empty() and RegEx.create_from_string(SKY_WORDS).search(heard) != null


## How hurt [param entity] is, in words.
static func health_words(entity: GridEntity) -> String:
	var share := float(entity.hp) / entity.max_hp if entity.max_hp > 0 else 1.0
	if share >= 0.9:
		return "unhurt"
	if share >= 0.5:
		return "a little hurt"
	if share >= REFLEX_BELOW:
		return "badly hurt"
	return "close to falling"


## The situation for the voice: the same as situation_text, in her world's
## words (no numbers of health, paces for cells).
func voice_situation() -> String:
	const NUMBERS: Array[String] = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight"]
	var next_to_her := _monsters_next_to(tile)
	var sentences: Array[String] = []
	sentences.append("%s monster%s next to you." % [NUMBERS[mini(next_to_her, NUMBERS.size() - 1)],
		" is" if next_to_her == 1 else "s are"])
	sentences.append("You are %s." % health_words(self))
	var who := keeper_name()
	var her_danger := _in_danger(self)
	var their_danger := false
	var low := _badly_hurt(self)
	if _alive(keeper):
		var distance := World.distance(tile, keeper.tile)
		sentences.append("%s is %s and %s." % [who, _paces_toward(Vector2(keeper.tile)),
			health_words(keeper)])
		their_danger = _in_danger(keeper)
		low = low or _badly_hurt(keeper)
	elif _keeper_down:
		sentences.append("%s has fallen." % who)
	else:
		sentences.append("%s is not here." % who)
	var wounds := _wound_words()
	if not wounds.is_empty():
		sentences.append(wounds)
	var stalked := stalking()
	if stalked != null:
		sentences.append("%s is stalking %s, %s, which has not run; keep still and quiet so as not to startle it." % [
			who, refer(stalked), _paces_toward(Vector2(stalked.tile))])
	if her_danger and their_danger:
		sentences.append("You are both in danger.")
	elif her_danger:
		sentences.append("You are in danger.")
	elif their_danger:
		sentences.append("%s is in danger." % who)
	elif low:
		sentences.append("Nothing is near enough to strike.")
	# Calm, nothing is said of danger (803 amended): "Neither of you is in
	# danger" drew "too still, I'll keep watch" (the coordinator, pair 1).
	sentences.append(where_words(_sky_asked))
	return " ".join(sentences)


## Wounds, for her voice (decision 320), when she or her player is hurt:
## a bandaging under way or mending, and for the rest whether she carries
## a kit (or her player does) and whether it is safe to bandage now
## (World.calm); and whether either bleeds or burns (World.afflict,
## decision 375: a bandage stops bleeding). "" when neither is hurt or ailing.
func _wound_words() -> String:
	var who := keeper_name()
	var told: Array[String] = []
	# Her player only while alive: a freed node never goes into a typed
	# variable (decision 572).
	var both: Array[GridEntity] = [self]
	if _alive(keeper):
		both.append(keeper)
	for each in both:
		for kind: String in AILING:
			if each.ailments.has(kind):
				told.append(("You are %s." if each == self else who + " is %s.") % AILING[kind])
	var open_wounds: Array[GridEntity] = []
	for each in both:
		if each.hp >= each.max_hp:
			continue
		var whose := "Your" if each == self else "%s's" % who
		if each.mending == 1:
			told.append("%s wounds are being bandaged." % whose)
		elif each.mending == 2:
			told.append("%s wounds are bandaged and mending." % whose)
		else:
			open_wounds.append(each)
	if not open_wounds.is_empty():
		var safe := World.calm(self) and open_wounds.all(func(each: GridEntity) -> bool: return World.calm(each))
		if World.bandage_kit(self) >= 0:
			told.append("You carry a bandaging kit; it is %s." % ("safe to bandage now" if safe
				else "not safe to bandage now: danger is near, or a blow came too recently"))
		elif _alive(keeper) and World.bandage_kit(keeper) >= 0:
			told.append("You have no bandaging kit; %s carries one." % who)
		else:
			told.append("Neither of you carries a bandaging kit.")
	return " ".join(told)


## What she can see around her, for the voice and the stance (the "around
## you" block), as Net.perception has it: "list" (perception_list), "grid"
## (perception_grid) or "both", the grid first; then what the heat and the
## light tell her (field_sentences). "" when there is nothing to tell.
## [param things]: perceived's result, when the caller has it already (it
## looks at every cell in range: worked out once an ask, not once a use).
func perception(things: Variant = null) -> String:
	var seen: Array[Dictionary] = perceived() if things == null else things
	var told := ""
	match Net.perception:
		"grid":
			told = perception_grid()
		"both":
			var listed := perception_list(seen)
			told = perception_grid() + ("\n" + listed if not listed.is_empty() else "")
		_:
			told = perception_list(seen)
	var felt := " ".join(field_sentences(seen))
	if felt.is_empty():
		return told
	return felt if told.is_empty() else told + "\n" + felt


## What she can see (perceived), a line each, nearest first: "- an imp, 2
## paces ahead to your left: between you and Jeff". "" for nothing.
func perception_list(things: Variant = null) -> String:
	var lines: Array[String] = []
	for thing: Dictionary in (perceived() if things == null else things):
		var paces: int = thing["paces"]
		var where := "where you stand" if paces == 0 else _far_toward(paces, thing["point"])
		var relations: Array[String] = thing["relations"]
		lines.append("- %s, %s%s" % [thing["word"], where, ": " + ", ".join(relations) if not relations.is_empty() else ""])
	if lines.is_empty():
		return ""
	return "Around you, what you can see, nearest first:\n" + "\n".join(lines)


## What the list tells (perceived), as "kind@cell" keys: the same while
## nothing around her changes, however she turns. The voice is told what
## she sees only when these changed since her last line, or when asked.
func surroundings_keys(seen: Variant = null) -> Array[String]:
	var keys: Array[String] = []
	var things: Array[Dictionary] = perceived() if seen == null else seen
	for thing: Dictionary in things:
		keys.append("%s@%s" % [thing["kind"], thing["at"]])
	keys.append_array(field_sentences(things))
	return keys


## Whether her player's words ([param heard]) ask about what is around them.
## Words in her player's that ask about the place itself ("What do you think
## of this place?"): every side of pair 3, and October, answered "quiet, too
## still", told nothing of it.
const PLACE_WORDS := "(?i)\\b(place|where are we|around here|these (woods|parts|lands?)|this (land|wood|forest|town|cave|spot))\\b"


static func asks_about_place(heard: String) -> bool:
	return not heard.is_empty() and RegEx.create_from_string(PLACE_WORDS).search(heard) != null


## A question of where they are (945 amended (2)): answered from here_words, with WHERE_LEAD, in the
## last turn after their own line; never the place ask on one thing there.
const WHERE_WORDS := "(?i)\\b(where are we|where am i|where is this|where('s| is) here|what place is this|what is this place)\\b"
const WHERE_LEAD := "Answer in your own words, and name where you are somewhere in it."


## A question of where to go or where a place is (945 amended (2), the coordinator's design on
## transcript 3): answered from ways_in, with WAY_LEAD (voice's), in the last turn after their own line.
const WAY_WORDS := "(?i)\\b(where (should|shall|can|could|do|would|might) (we|i)|which way|where('s| is| are) (the|a|an|some)|how (do|can|would|might) (we|i) get to)\\b"
const WAY_LEAD := "Answer in your own words. Suggest a place your Now names, and give its way just as your Now gives it, with no street, turn or landmark it doesn't give; for anywhere else, say you don't know the way yet."
## The primer's compass sentence (in VOICE_WORLD), left out of a turn whose Now gives no way.
const VOICE_COMPASS := "Directions are spoken as north, south, east and west. "
const COMPASS_WORDS := "(?i)\\b(north|south|east|west)"


## Whether [param heard] asks where to go or where a place is (WAY_WORDS).
static func asks_way(heard: String) -> bool:
	return not heard.is_empty() and RegEx.create_from_string(WAY_WORDS).search(heard) != null


## Whether [param text] holds a compass word.
static func has_compass(text: String) -> bool:
	return RegEx.create_from_string(COMPASS_WORDS).search(text) != null


## Whether [param heard] asks where they are (WHERE_WORDS).
static func asks_where(heard: String) -> bool:
	return not heard.is_empty() and RegEx.create_from_string(WHERE_WORDS).search(heard) != null


## Where a sight's words stop being its subject: "the lamp in the window" is
## the lamp, "the hearth and the rooms upstairs" the hearth.
const SIGHT_CUTS := [" and ", " in ", " of ", " over ", " under ", " by ", " on ", " at "]


## [param sight]'s subject, capitalised, to begin her line with (803 amended
## (7)): its first words up to a SIGHT_CUTS word, then the article and its
## last word ("that sealed tomb": "That tomb"), a possessive or a name kept
## whole ("The knight's spirit", "The Old Tower").
static func sight_subject(sight: String) -> String:
	var head := sight.strip_edges()
	for cut: String in SIGHT_CUTS:
		var at := head.find(cut)
		if at > 0:
			head = head.substr(0, at)
	var words := head.split(" ", false)
	if words.size() > 2 and ["the", "that", "this", "those", "these", "a", "an"].has(words[0].to_lower()):
		var before := words[words.size() - 2]
		var named := words[words.size() - 1].substr(0, 1) == words[words.size() - 1].substr(0, 1).to_upper()
		if not (before.ends_with("'s") or before.ends_with("s'") or named):
			head = "%s %s" % [words[0], words[words.size() - 1]]
	return head.substr(0, 1).to_upper() + head.substr(1)


## Whether [param line] names [param sight]'s thing: its subject's last word
## (a plural or a possessive too).
static func names_sight(line: String, sight: String) -> bool:
	var words := sight_subject(sight).to_lower().split(" ", false)
	if words.is_empty():
		return true
	var noun := words[words.size() - 1].trim_suffix("'s").trim_suffix("'")
	return RegEx.create_from_string("(?i)\\b%s(s|es|'s)?\\b" % _escaped(noun)).search(line) != null


## For a question about the place (asks_about_place): place_brief's one thing,
## closed by PLACE_LEAD, or by PLACE_LITTLE when there is none.
func place_words_now() -> String:
	var brief := place_brief(World.zone.name if World.zone != null else "", false)
	if not bool(brief["real"]):
		return "%s %s" % [brief["text"], PLACE_LITTLE]
	return "%s %s %s" % [brief["text"], brief["ask"], PLACE_LEAD]


## The one real thing of [param zone_name] for her to speak of (803 amended (6),
## the coordinator after pair 7), {text, real, kind}: what she and her player
## did there (her card's newest fact with that zone), else a named spot or
## building there (Holdings', not one the place is named for), else its
## weightiest agreed lore fact (never a kept secret). text: where she is
## ([param new_today]: not been before today) and that thing; ask, the direct
## question on it (PLACE_ASK); real false, and kind and ask "", with none.
func place_brief(zone_name: String, new_today := false) -> Dictionary:
	var name := place_name(zone_name) if not zone_name.is_empty() else ""
	if zone_name == zone and not zone_name.is_empty():
		# Where she stands, as here_in names it (945 amended (2)): "Umbrage" in its square, not "the Wilds".
		var level := _where_level(zone_name)
		var there := Level.where_name(level, tile)
		if not there.is_empty():
			name = there
	if name.begins_with("The "):
		name = "the " + name.substr(4)  # "You are in the Barrow", mid-sentence.
	var head := "You are in %s%s." % [name, ", where you have not been before today" if new_today else ""]
	if zone_name.is_empty():
		return {"text": head, "real": false, "kind": "", "ask": "", "sight": ""}
	for i in range(grown.facts.size() - 1, -1, -1):
		var entry: Dictionary = grown.facts[i]
		if str(entry.get("zone", "")) == zone_name:
			var did := str(entry.get("sight", ""))
			return {"text": "%s Something that happened here: %s" % [head, str(entry["text"])], "real": true, "kind": "done", "sight": did,
				"ask": PLACE_ASK_SIGHT["done"] % did if not did.is_empty() else PLACE_ASK["done"]}
	var bare := func(words: String) -> String: return words.to_lower().trim_prefix("the ").strip_edges()
	var named := ""
	if World.holdings != null:
		for id: String in World.holdings.places_in(zone_name):
			var shown := str(World.holdings.place(id).get("name", ""))
			if not shown.is_empty() and not bare.call(shown) in bare.call(name) and not bare.call(name) in bare.call(shown):
				named = shown
				break
	if named.is_empty():
		for building: Dictionary in _zone_buildings.get(zone_name, {}).values():
			var word := str(BUILDING_WORDS.get(str(building.get("slot", "")), building.get("kind", "")))
			if not word.is_empty():
				named = word
				break
	if not named.is_empty():
		var the_named := "the " + named.substr(2) if named.begins_with("a ") else named  # "a shed" asked as "the shed".
		# Nothing she was told lies in it (803 amended (8): playtest's barrow niche, "holds a rusted iron key").
		return {"text": "%s There is %s here; you were told of nothing in it." % [head, named], "real": true, "kind": "named", "sight": the_named,
			"ask": PLACE_ASK["named"] % the_named}
	var knower := _name_of(self).to_lower() if Lore.knowers().has(_name_of(self).to_lower()) else "townsfolk"
	# Never a place's bare name (its ".name" fact, "...locals call it the Mughouse"): the
	# model would not say a name it was handed (voice9, twice), and the name is the head's;
	# a thing she can see there instead (the coordinator: the hearth, the sign, the lamp).
	var facts := Lore.known_by(knower, PackedStringArray([zone_name, name]), "agreed").filter(
		func(fact: Dictionary) -> bool: return not str(fact.get("id", "")).ends_with(".name") and (not bool(fact.get("secret", false)) or not bool(fact.get("kept", false))))
	if not facts.is_empty():
		# A fact with a sight first (a thing to name in the question), then by weight.
		facts.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
			var x_sees := not str(x.get("sight", "")).is_empty()
			var y_sees := not str(y.get("sight", "")).is_empty()
			return x_sees and not y_sees or x_sees == y_sees and float(x["weight"]) > float(y["weight"]))
		var text := Hearsay.said_of(facts[0])  # A rumour as one, once (289 amended (1), npc's side).
		var seen := str(facts[0].get("sight", ""))
		return {"text": "%s One thing you know of it: %s" % [head, text], "real": true, "kind": "lore", "sight": seen,
			"ask": PLACE_ASK_SIGHT["lore"] % seen if not seen.is_empty() else PLACE_ASK["lore"]}
	return {"text": head, "real": false, "kind": "", "ask": "", "sight": ""}


static func asks_about_surroundings(heard: String) -> bool:
	return not heard.is_empty() and RegEx.create_from_string(SURROUNDINGS_WORDS).search(heard.to_lower()) != null


## The topics of her last MENTIONED_LINES lines (MENTIONED_TOPICS), in order.
func mentioned_topics() -> Array[String]:
	var topics: Array[String] = []
	var lines := " ".join(_said.slice(-MENTIONED_LINES)).to_lower()
	for topic: String in MENTIONED_TOPICS:
		if RegEx.create_from_string("\\b(%s)" % MENTIONED_TOPICS[topic]).search(lines) != null:
			topics.append(topic % keeper_name() if "%s" in topic else topic)
	return topics


## The things worth telling that she can see within PERCEPTION_RANGE paces,
## at most PERCEPTION_MAX, nearest first, each {kind, word, at, point,
## paces, relations, monster}: monsters, crates, boulders and carts, doors,
## and the nearest cell each of fire, water, a stair and a ledge (what the
## grid's key has). Only the monsters, what her player last asked about
## (asked_about) and the rest within PERCEPTION_NEAR paces, chosen in that
## order: a ledge never crowds out the imp beside Jeff, and a crate four
## paces off is not news. Line of
## sight decides (World.has_line_of_sight: walls and closed doors stop it,
## higher ground sees over lower walls); a door is seen when a cell on
## either side of it is. Relations are worked out here (relations_of), not
## left to the model.
func perceived() -> Array[Dictionary]:
	var found := seen_things()
	var asked := asked_about()
	var chosen: Array[Dictionary] = []
	for wanted: Callable in [
			func(thing: Dictionary) -> bool: return thing["monster"],
			func(thing: Dictionary) -> bool: return str(thing["kind"]).get_slice(" ", 1 if "door" in thing["kind"] else 0) in asked,
			func(thing: Dictionary) -> bool: return thing["paces"] <= PERCEPTION_NEAR]:
		for thing in found:
			if chosen.size() < PERCEPTION_MAX and thing not in chosen and wanted.call(thing):
				chosen.append(thing)
	chosen.sort_custom(_nearer_found)
	return chosen


## Everything she can see within PERCEPTION_RANGE, nearest first, before
## perceived() keeps the near ones: a quiet moment's sight draws on these,
## since nothing in the wilds sat within PERCEPTION_NEAR (pair 3: no sight
## focus in 11 quiet moments).
func seen_things() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var told_once: Dictionary[String, bool] = {}
	for cell in _cells_within(PERCEPTION_RANGE):
		if not _sees(cell):
			continue
		var kinds: Array[String] = []
		if World.is_fire(cell):
			kinds.append("fire")
		if World.is_water(cell) or World.is_ford(cell):  # A ford is floor, but water to her eyes (776).
			kinds.append("water")
		if World.stair_at(cell) != Vector2i.ZERO:
			kinds.append("stair")
		if World.is_walkable(cell) and _ledge_at(cell) != 0:
			kinds.append("ledge")
		for kind in kinds:
			if not told_once.has(kind):
				told_once[kind] = true
				found.append(_thing(kind, cell, Vector2(cell)))
		var entity := World.get_entity_at(cell)
		if entity == null or entity == self or entity == keeper:
			continue
		if entity is Monster and entity.spawned and entity.hp > 0:
			var monster := _thing(kind_of(entity), cell, Vector2(cell))
			monster["monster"] = true
			monster["word"] = a_kind(monster["kind"])  # Its label, not its id (112 amended (1)); "kind" stays the id.
			found.append(monster)
		elif entity.pushable:
			found.append(_thing(object_word(entity), cell, Vector2(cell)))
		elif entity is Chest and not chest_kind(entity).is_empty():  # (734 amended (7): one drawn as nothing is not there to her.)
			found.append(_thing(chest_kind(entity), cell, Vector2(cell)))  # A shop's, its counter (TASK 74).
	for door: Door in World.get_doors():
		var sides := Terrain.edge_cells(door.key)
		var near: Vector2i = sides[0] if _nearer(sides[0], sides[1]) else sides[1]
		if World.distance(tile, near) <= PERCEPTION_RANGE and (_sees(sides[0]) or _sees(sides[1])):
			found.append(_thing("open door" if door.is_open() else "locked door" if door.state() == "locked" else "closed door", near,
				Vector2(sides[0] + sides[1]) / 2.0))
	found.sort_custom(_nearer_found)
	return found


## asked_about's patterns, by kind, compiled once.
static var _asked_words: Dictionary[String, RegEx] = {}


## The kinds of thing (as perceived names them, a door as "door") her
## player's last words to her named: "Where's the fire?" -> ["fire"].
func asked_about() -> Array[String]:
	return _asked_in(keeper_said())


## Her player's last line to her, lower case ("" for none).
func keeper_said() -> String:
	var said := ""
	for turn in _exchange:
		if turn["role"] == "user" and not str(turn["text"]).begins_with("[") \
				and str(turn.get("speaker", keeper_name())) == keeper_name():
			said = str(turn["text"]).to_lower()
	return said


func _asked_in(said: String) -> Array[String]:
	const WORDS := {
		"fire": "fire|flame|burn", "water": "water|pool|lake|river", "stair": "stair|steps",
		"ledge": "ledge|drop|edge|cliff", "door": "door", "crate": "crate|box", "boulder": "boulder|rock",
		"cart": "cart", "chest": "chest", "counter": "counter", "torch": "torch",
	}
	if _asked_words.is_empty():
		for kind: String in WORDS:
			_asked_words[kind] = RegEx.create_from_string("\\b(%s)" % WORDS[kind])
	var kinds: Array[String] = []
	for kind: String in WORDS:
		if _asked_words[kind].search(said) != null:
			kinds.append(kind)
	return kinds


## One thing seen: its words ("an imp", "fire", "a closed door"), how many
## paces off, and where it is (relations_of).
func _thing(kind: String, at: Vector2i, point: Vector2) -> Dictionary:
	const WORDS := {"fire": "fire", "water": "water", "stair": "a stair", "counter": COUNTER_WORD}
	var word: String = WORDS.get(kind, ("an " if kind[0] in "aeiou" else "a ") + kind)
	if kind == "ledge":
		word = "a ledge, the ground dropping away" if _ledge_at(at) > 0 else "a ledge, the ground rising"
	var paces := World.distance(tile, at)
	if kind.ends_with("door"):
		# From her to the middle of its edge, rounded up: a door on her own
		# cell's edge is 1 pace off, one past the cell beside her 2.
		paces = ceili(maxf(absf(point.x - tile.x), absf(point.y - tile.y)))
	return {"kind": kind, "word": word, "at": at, "point": point, "paces": paces,
		"relations": relations_of(at, point), "monster": false}


## Where [param at] ([param point] for a door, its edge's middle) is, said
## against her and her player: "adjacent to you", "between you and Jeff",
## "on the far side of Jeff", "next to Jeff", "where Jeff stands", "on the ledge above
## you", "below you, down off the ledge"; none, or several. Measured from
## [param point], so a door is adjacent only on the edge of her own cell.
func relations_of(at: Vector2i, point: Vector2) -> Array[String]:
	var relations: Array[String] = []
	var her := Vector2(tile)
	var reach := maxf(absf(point.x - her.x), absf(point.y - her.y))
	if reach > 0.0 and reach <= 1.0:
		relations.append("adjacent to you")
	if _alive(keeper) and keeper.tile != tile:
		var who := keeper_name()
		var them := Vector2(keeper.tile)
		var along := (point - her).dot(them - her) / (them - her).length_squared()
		var off := point.distance_to(her + (them - her) * clampf(along, 0.0, 1.0))
		var near_them := maxf(absf(point.x - them.x), absf(point.y - them.y))
		if point == them:
			relations.append("where %s stands" % who)
		elif along > 0.0 and along < 1.0 and off <= 0.75 and point != her:
			relations.append("between you and %s" % who)
		elif along >= 1.0 and off <= 1.5:
			relations.append("on the far side of %s" % who)
		elif near_them <= 1.0:
			relations.append("next to %s" % who)
	var rise := World.height_at(at) - World.height_at(tile)
	if rise > 0:
		relations.append("on the ledge above you")
	elif rise < 0:
		relations.append("below you, down off the ledge")
	return relations


## 1 where the ground drops away from [param cell] to a neighbour off a
## ledge, -1 where it rises in one, 0 for neither (a stair is no ledge).
static func _ledge_at(cell: Vector2i) -> int:
	for direction: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if World.is_walkable(cell + direction) and not World.edge_blocks(cell, direction):
			var step := World.height_step(cell, direction)
			if step != 0:
				return 1 if step > 0 else -1
	return 0


## The cells within [param reach] paces of her, nearest first.
func _cells_within(reach: int) -> Array[Vector2i]:
	if not _ring_order.has(reach):
		# The order is the same from any cell (_nearer looks only at the
		# offset): sorted once per reach, not on every call (785).
		var offsets: Array[Vector2i] = []
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				offsets.append(Vector2i(dx, dy))
		offsets.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var da := maxi(absi(a.x), absi(a.y))
			var db := maxi(absi(b.x), absi(b.y))
			return da < db if da != db else a.length_squared() < b.length_squared())
		_ring_order[reach] = offsets
	var cells: Array[Vector2i] = []
	for offset: Vector2i in _ring_order[reach]:
		cells.append(tile + offset)
	return cells


## Reach -> the offsets within it, nearest first (_cells_within).
static var _ring_order: Dictionary[int, Array] = {}


func _sees(cell: Vector2i) -> bool:
	# Kept for the tick, from where she stands: a kill asked her stance and
	# her voice, and her line's surroundings, each seeing the same cells
	# again (228 amended; perf: slow ticks on kills).
	if _seen_cells_tick != World.tick or _seen_cells_from != tile:
		_seen_cells.clear()
		_seen_cells_tick = World.tick
		_seen_cells_from = tile
	if not _seen_cells.has(cell):
		_seen_cells[cell] = senses.sees_cell(cell, DARK)
	return _seen_cells[cell]


## The cells _sees worked out this tick, and from where.
var _seen_cells: Dictionary[Vector2i, bool] = {}
var _seen_cells_tick := -1
var _seen_cells_from := Vector2i(-99999, -99999)


## Whether she sees [param entity] now (Main: a death she witnessed).
func witnessed(entity: GridEntity) -> bool:
	return senses.sees(entity)


## A map of the GRID_SIZE x GRID_SIZE cells around her, her at the centre,
## north at the top, a character a cell (spaced, so each is a token of its
## own), then the key. What she cannot see is "?". Walls and doors are
## edges, not cells, so a wall is drawn on the cell behind it where she
## sees its face (an unseen cell beside a seen one, across a wall or out in
## the void), and a door on its doorway, the cell beyond it from her ("D"
## closed, "d" open; the near cell if something stands in the doorway).
func perception_grid() -> String:
	var half := GRID_SIZE / 2
	var me := _initial(_name_of(self), "@")
	var them := ""
	if _alive(keeper):
		them = _initial(keeper_name(), "&")
		if them == me:
			them = "&"
	var glyphs: Dictionary[Vector2i, String] = {}
	for dy in range(-half, half + 1):
		for dx in range(-half, half + 1):
			var cell := tile + Vector2i(dx, dy)
			glyphs[cell] = _ground_glyph(cell) if _sees(cell) else _unseen_glyph(cell)
	for door: Door in World.get_doors():
		var sides := Terrain.edge_cells(door.key)
		var near: Vector2i = sides[0] if _nearer(sides[0], sides[1]) else sides[1]
		var far: Vector2i = sides[1] if near == sides[0] else sides[0]
		if not (_sees(near) or _sees(far)):
			continue
		var at := far if World.get_entity_at(far) == null else near
		if glyphs.has(at) and World.get_entity_at(at) == null:
			glyphs[at] = "d" if door.is_open() else "D"
	# Each kind's letter from its word (112 amended (1): "o orc", never the
	# id's "b brute"), the seen kinds first, then the rest of the key.
	var kinds: Array[String] = []
	for cell: Vector2i in glyphs:
		var entity := World.get_entity_at(cell)
		if entity is Monster and entity.spawned and _sees(cell) and kind_of(entity) not in kinds:
			kinds.append(kind_of(entity))
	for kind: String in Level.MONSTER_TYPES:
		if kind not in kinds:
			kinds.append(kind)
	var letters := kind_letters(kinds, [me, them])
	var countered := false
	for cell: Vector2i in glyphs:
		var entity := World.get_entity_at(cell)
		if entity == null or not _sees(cell):
			continue
		if entity == self:
			glyphs[cell] = me
		elif entity == keeper:
			glyphs[cell] = them
		elif entity is Monster and entity.spawned:
			glyphs[cell] = letters[kind_of(entity)]
		elif entity.pushable:
			glyphs[cell] = "o" if object_word(entity) == "boulder" else "c"
		elif entity is Chest and not chest_kind(entity).is_empty():  # Drawn as nothing, not there (734 amended (7)).
			glyphs[cell] = "+" if chest_kind(entity) == "counter" else "="
			countered = countered or chest_kind(entity) == "counter"
	# The level's north at the top, its east on the right.
	var up := World.north
	var east := Vector2i(-up.y, up.x)
	var rows: Array[String] = []
	for row_at in range(-half, half + 1):
		var row: Array[String] = []
		for column in range(-half, half + 1):
			row.append(glyphs[tile + east * column - up * row_at])
		rows.append(" ".join(row))
	var key: Array[String] = ["%s you" % me]
	if not them.is_empty():
		key.append("%s %s" % [them, keeper_name()])
	for kind in kinds:
		key.append("%s %s" % [letters[kind], World.kind_word(kind)])
	key.append_array(["f fire", "~ water", "% shallow water, wadeable", "# wall" if not World.outdoor else "# wall or forest", "D closed door", "d open door", "c crate or cart", "o boulder", "= chest",
		"^ stair", "v drop to lower ground", ". floor", "? out of sight"])
	if countered:
		key.insert(key.find("= chest") + 1, "+ " + COUNTER_WORD)  # TASK 74: a shop's counter, never a chest.
	return "A map of what you can see, you at the centre, north at the top, one character a pace:\n%s\nKey: %s." % [
		"\n".join(rows), ", ".join(key)]


## Her map's letter for each of [param kinds] (112 amended (1)), in order:
## its word's first letter ("i" for an imp, past a leading "the"), else that
## letter upper-cased ("O" for an orc, "C" for a crypt guard: o and c are the
## map's own), else its word's next letters so, else its id's, else "*";
## never one of the map's own marks or [param taken] (her initial, her
## player's) or a letter already given.
static func kind_letters(kinds: Array[String], taken: Array) -> Dictionary:
	var used: Array = ["f", "~", "%", "#", "D", "d", "c", "o", "=", "+", "^", "v", ".", "?", "&", "@"] + taken
	var out := {}
	for kind in kinds:
		var word := World.kind_word(kind).trim_prefix("the ")
		var tries: Array[String] = []
		for each in (word + kind).replace(" ", "").replace("_", ""):
			tries.append_array([each, each.to_upper()])
		var letter := "*"
		for each: String in tries:
			if each not in used:
				letter = each
				break
		used.append(letter)
		out[kind] = letter
	return out


## How [param cell] shows on the grid when she can see it.
func _ground_glyph(cell: Vector2i) -> String:
	if World.is_fire(cell):
		return "f"
	if World.is_water(cell):
		return "~"
	if World.is_ford(cell):
		return "%"  # Not a letter: monsters take theirs (a wolf is "w").
	if not World.is_walkable(cell):
		return "#"
	if World.stair_at(cell) != Vector2i.ZERO:
		return "^"
	if World.height_at(cell) < World.height_at(tile) and _ledge_at(cell) < 0:
		return "v"
	return "."


## How [param cell] shows when she cannot see it: "#" where she sees the
## wall in front of it (from a neighbour she sees, across a wall edge or
## into the void), "?" otherwise.
func _unseen_glyph(cell: Vector2i) -> String:
	for direction: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var from := cell + direction
		if not _sees(from) or not (World.is_walkable(from) or World.is_water(from)):
			continue
		if World.edge_kind(from, -direction) == Terrain.Edge.WALL \
				or not (World.is_walkable(cell) or World.is_water(cell)):
			return "#"
	return "?"


## [param words]' first letter, upper case; [param otherwise] when that
## would read as something in the grid's key.
static func _initial(words: String, otherwise: String) -> String:
	var letter := words.left(1).to_upper()
	return otherwise if letter.is_empty() or letter == "D" or not letter.is_valid_identifier() else letter


## Crate, boulder or cart.
static func object_word(entity: GridEntity) -> String:
	if str(entity.spawn_spec.get("shape", "")) == "slab":
		return "cart"
	return "boulder" if entity.body_material == GridEntity.BodyMaterial.STONE else "crate"


func _nearer_found(a: Dictionary, b: Dictionary) -> bool:
	return _nearer(a["at"], b["at"])


func _nearer(a: Vector2i, b: Vector2i) -> bool:
	var da := World.distance(tile, a)
	var db := World.distance(tile, b)
	if da != db:
		return da < db
	return (a - tile).length_squared() < (b - tile).length_squared()


## Which way [param point] is from her, by the level's compass (World.compass,
## worked out here, never by the model): "to the north-east".
func _direction(point: Vector2) -> String:
	return "to the " + World.compass(point - Vector2(tile))


## [param point] from her for a sentence's end: "beside you to the east",
## "three paces to the north-east".
func _paces_toward(point: Vector2) -> String:
	var offset := point - Vector2(tile)
	var paces := roundi(maxf(absf(offset.x), absf(offset.y)))
	if _plain_ways:
		return plain_far(paces)
	return "%s to the %s" % [distance_words(paces), World.compass(offset)]


## [param paces] off and [param point]'s way: "a few paces to the north" ("a few paces off" on a
## where-question's turn, _plain_ways).
func _far_toward(paces: int, point: Vector2) -> String:
	return plain_far(paces) if _plain_ways else "%s %s" % [distance_words(paces), _direction(point)]


## On a where-question's turn (945 amended (2), the coordinator's note: "a few paces to the west",
## her player's place, the one compass word in the square's Now), the compass words in her Now are
## only the ways to places: what is near her is told by how far alone.
var _plain_ways := false


## How far, in words with no way: "close beside you", "a few paces off", "some way off", "at the
## edge of sight".
static func plain_far(paces: int) -> String:
	if paces <= 1:
		return "close beside you"
	if paces <= 3:
		return "a few paces off"
	return distance_words(paces)


## How far, in words, never a number: "close by", "a few paces", "some way
## off", "at the edge of sight".
static func distance_words(paces: int) -> String:
	if paces <= 1:
		return "close by"
	if paces <= 3:
		return "a few paces"
	if paces <= 6:
		return "some way off"
	return "at the edge of sight"


## What the heat and the light around her say, a sentence each at most:
## heat felt from where no fire she is told of burns ("You feel heat from
## the north-east."), the dark where she stands, or past an open door
## ("It is dark past the door to the east."). [param told]: the things
## perceived tells of.
func field_sentences(told: Array[Dictionary]) -> Array[String]:
	var sentences: Array[String] = []
	var heat := World.heat_at(tile)
	var fire_told := told.any(func(thing: Dictionary) -> bool: return thing["kind"] == "fire")
	if heat >= HEAT_FELT and not fire_told and not World.is_fire(tile):
		var from := World.heat_from(tile)
		if not from.is_empty():
			sentences.append("You feel heat from the %s." % from)
	if World.light_at(tile) < DARK:
		sentences.append("It is dark where you stand.")
		return sentences
	for door: Door in World.get_doors():
		if not door.open:
			continue
		var sides := Terrain.edge_cells(door.key)
		var near: Vector2i = sides[0] if _nearer(sides[0], sides[1]) else sides[1]
		var far: Vector2i = sides[1] if near == sides[0] else sides[0]
		if World.distance(tile, near) <= PERCEPTION_RANGE and (near == tile or World.has_line_of_sight(tile, near)) \
				and World.light_at(far) < DARK and World.light_at(near) >= DARK:
			sentences.append("It is dark past the door to the %s." % World.compass(Vector2(far - tile)))
			break
	return sentences


func _instruction_line() -> String:
	var instruction := standing_instruction()
	if instruction.is_empty():
		return "No standing instruction."
	return "Standing instruction: %s (%d seconds ago)." % [instruction.trim_suffix("."),
		roundi((World.tick - _instruction_tick) / float(World.TICK_RATE))]


## The run so far, short: how long together, who fell, the last few things
## the party log says (without what she said or was told).
func run_summary(with_lately := true) -> String:
	var parts: Array[String] = []
	var together := int(maxi(World.tick - maxi(_joined_tick, 0), 0) / float(World.TICK_RATE))
	parts.append("You have travelled with %s for %s." % [keeper_name(),
		"%d seconds" % together if together < 120 else "%d minutes" % int(together / 60.0)])
	if not _fallen.is_empty():
		parts.append("Lying dead near you, no threat now: %s." % _fallen_words())
	var lately: Array[String] = []
	if with_lately:
		lately = _lately()
	if not lately.is_empty():
		parts.append("Lately: %s" % " ".join(lately))
	return " ".join(parts)


func _lately() -> Array[String]:
	var lines: Array[String] = []
	if party_log == null:
		return lines
	var own := "%s said: " % name
	var to_her := " said to %s: " % name
	for line in party_log.last(LOG_LINES_SCANNED):
		if not line.begins_with(own) and not to_her in line:
			lines.append(line)
	return collapse_log(lines).slice(-SUMMARY_LINES)


## Asks the instruction check about [param heard] (her player's words, as
## she was told them): does it ask her to change how she fights or moves?
## Only then does [param wanted], her voice's reading, stand. The words
## alone are asked, nothing of the scene.
func _check_instruction(wanted: int, serial: int, heard: String) -> void:
	_checks[serial] = {"stance": wanted, "heard": heard}
	if mind == null or mind.busy("check"):
		_log({"kind": "check", "companion": _name_of(self), "trigger": heard, "outcome": "not asked",
			"note": "the check is busy; %s stands" % stance_name()})
		_checks.erase(serial)
		return
	var ask := {"kind": "check", "serial": serial, "trigger": heard, "system": CHECK_SYSTEM,
		"user": _quoted(heard), "heard": heard}
	var answer := mind.check(ask)
	if not answer.is_empty():
		_take_result(_sync_result(ask, answer))


func _take_check(result: Dictionary, answer: Dictionary, entry: Dictionary) -> void:
	var serial := int(result.get("serial", 0))
	var waiting: Dictionary = _checks.get(serial, {})
	_checks.erase(serial)
	if waiting.is_empty():
		return
	var wanted: int = waiting["stance"]
	entry["stance"] = STANCE_NAMES[wanted]
	if answer.get("asked") != true:
		entry["outcome"] = "not an instruction"
		entry["note"] = "%s's words ask nothing of how she fights or moves: %s not taken" % [keeper_name(), STANCE_NAMES[wanted]]
	elif serial < _stance_serial:
		entry["outcome"] = "superseded"
		entry["note"] = "a newer ask's %s stands" % stance_name()
	else:
		_set_stance(wanted, serial, entry["mind"])
		_called_off(serial)
		_instruction = str(waiting["heard"])
		_instruction_tick = World.tick
		_instruction_stance = STANCE_NAMES[wanted]
		entry["outcome"] = "applied"
		entry["note"] = "an instruction: %s, and %s's words stand" % [STANCE_NAMES[wanted], keeper_name()]
	_log(entry)


## A mind's answer came back (or was there at once): a stance applied
## unless a newer ask's stands, a line said unless it echoes; logged.
func _take_result(result: Dictionary) -> void:
	var kind := str(result.get("kind", "stance"))
	var entry := {"kind": kind, "companion": _name_of(self), "mind": mind.kind if mind != null else "none",
		"trigger": result.get("trigger", ""), "prompt": result.get("prompt", ""),
		"reply": result.get("raw", ""), "latency_ms": result.get("latency_ms", 0)}
	# A voice on the Claude API (decision 363): which model answered, what it cost, and why her own did;
	# "cut": the reply stopped at its length and was trimmed to its last whole sentence (959).
	for measure: String in ["model", "tokens_in", "tokens_out", "est_cost", "fallback", "prompt_tokens", "reply_tokens", "load_ms", "cut"]:
		if result.has(measure):
			entry[measure] = result[measure]
	var answer: Dictionary = result.get("answer", {})
	if answer.has("why"):
		entry["why"] = str(answer["why"])
	if kind == "facts":
		_take_facts(str(result.get("trigger", "")), answer, entry)
		return
	if answer.is_empty():
		entry["outcome"] = "no answer"
		entry["note"] = "%s; %s stands" % [result.get("error", ""), stance_name()]
		_log(entry)
		return
	if kind == "card":
		_take_card(answer, entry)
		return
	var serial := int(result.get("serial", 0))
	var stance_text := str(answer.get("stance", "")).strip_edges().to_upper()
	var wanted := STANCE_NAMES.find(stance_text)
	entry["stance"] = stance_text
	if kind == "check":
		_take_check(result, answer, entry)
		return
	if kind == "stance":
		if wanted == -1:
			entry["outcome"] = "rejected"
			entry["note"] = "not a stance; %s stands" % stance_name()
		elif wanted == Stance.HOLD:
			entry["outcome"] = "rejected"
			entry["note"] = "HOLD is only by %s's word; %s stands" % [keeper_name(), stance_name()]
		elif not order.is_empty():
			# Her player's order stands till they change it or it lapses (616):
			# a threat or a challenge never takes her off it.
			entry["outcome"] = "rejected"
			entry["note"] = "her player's order (%s) stands; %s stands" % [order, stance_name()]  # No name in the log.
		elif serial < _stance_serial:
			entry["outcome"] = "superseded"
			entry["note"] = "a newer ask's %s stands" % stance_name()
		else:
			_set_stance(wanted, serial, entry["mind"])
			entry["outcome"] = "applied"
		_log(entry)
		_explain_lapse()
		return
	if str(result.get("trigger", "")) == GLAD_TRIGGER and serial <= _glad_stale_serial:
		# Her thanks come back after she let the moment go (GLAD_LET_GO_S): dropped, not said late.
		_phrase_serials.erase(serial)
		entry["outcome"] = "dropped"
		entry["say_dropped"] = str(answer.get("say", ""))
		entry["note"] = "came back after her glad word was let go (%d s): its moment passed" % GLAD_LET_GO_S
		entry["late"] = true  # Not an answer to a newer glad ask of hers (_log).
		_log(entry)
		return
	# The voice: to her player's words its stance is theirs to keep.
	var spoken_to: bool = result.get("spoken_to", false)
	var hurt := str(answer.get("felt", ""))
	if spoken_to and hurt in ["hurt", "sorry"]:
		entry["felt"] = hurt
		felt.emit(hurt)  # Harsh words, or sorry for them (decision 621): Main's.
	var asked: bool = result.get("asked", false)
	var was_phrase: bool = _phrase_serials.get(serial, false)
	if was_phrase:
		asked = false  # A quick phrase's stance is set already.
	_phrase_serials.erase(serial)
	var always: bool = spoken_to or result.get("always", false)
	entry["outcome"] = "said"
	if not asked:
		# Only an answer to her player asking something of her sets a stance.
		entry.erase("stance")
		if wanted != -1:
			entry["stance_ignored"] = stance_text
	elif wanted != -1 and trim_line(str(answer.get("say", ""))).is_empty() and not _certain_serials.get(serial, false):
		# No words, to words that may have been for someone else: neither
		# is the stance hers.
		entry.erase("stance")
		entry["stance_ignored"] = stance_text
		entry["note"] = "a stance with no words, to a line that may not have been for her: not taken"
	elif wanted != -1:
		# Her voice read a stance into her player's words: it counts only if
		# the instruction check, on the words alone, says they asked her.
		entry.erase("stance")
		entry["stance_waiting"] = stance_text
		entry["note"] = "stance %s waits on the instruction check" % stance_text
		_check_instruction(wanted, serial, str(result.get("heard", "")))
	_certain_serials.erase(serial)
	var report: bool = _report_serials.get(serial, false)
	_report_serials.erase(serial)
	spoken_to = spoken_to or report
	# What she was offered to do: [DO: n] to her player's words picks one,
	# and a promise picks the one it names; a promise of what she cannot do
	# now is not said. A [DO: n] only when her player's words ask her to do
	# something (asks_errand, 960): asked the way, her tag neither steps her
	# aside nor sets her searching. A promise in her own words ("I'll check the
	# chest.") still picks what it names: said aloud, it is kept.
	var errand_asked := asks_errand(str(result.get("heard", "")))
	var offered: Array = _offered.get(serial, []) if asked else []
	_offered.erase(serial)
	var chosen := -1
	var do_text := str(answer.get("do", "")).strip_edges()
	if asked and not errand_asked and not offered.is_empty() and not do_text.is_empty():
		voice_counts["do unasked"] = int(voice_counts.get("do unasked", 0)) + 1
	if errand_asked and not offered.is_empty() and do_text.is_valid_int() and int(do_text) >= 1 and int(do_text) <= offered.size():
		chosen = int(do_text) - 1
	elif not do_text.is_empty():
		entry["do_ignored"] = do_text
	var promised := _promises(trim_line(str(answer.get("say", ""))), offered, chosen)
	if chosen == -1:
		chosen = promised["chosen"]
	if not str(promised["dropped"]).is_empty():
		entry["promise_dropped"] = promised["dropped"]
	if chosen == -1 and errand_asked and not offered.is_empty():
		# A plain order for one errand on her list, the model's tag left off (964):
		# the game starts it, unless her own words turn it down. A tag or a promise
		# of hers, for this or another, came first above.
		var by_words := ordered(str(result.get("heard", "")), offered)
		if by_words >= 0:
			var first: Array[String] = _sentences(str(promised["line"]))
			if not first.is_empty() and RegEx.create_from_string(REFUSES).search(first[0].replace("’", "'")) != null:
				entry["order_refused"] = offered[by_words]["verb"]  # The verb: an offer's words name her player.
			else:
				chosen = by_words
				entry["do_by"] = "the words"
				voice_counts["do by the words"] = int(voice_counts.get("do by the words", 0)) + 1
	var raw_line := trim_line(str(promised["line"]))
	# A search or a chest begun: a find she tells before she has looked goes,
	# and the rest of her line with it; the game tells what she found when it
	# ends (962). Nothing left: voice's word for the errand, a line of the
	# game's, so it is no echo and asks nothing again.
	var errand_word := false
	if chosen >= 0 and str(offered[chosen].get("verb", "")) in FIND_VERBS:
		var told := finds_told(raw_line)
		if int(told["sentences"]) > 0:
			entry["say_raw"] = raw_line
			entry["find_dropped"] = int(told["sentences"])  # A count: her words are in say_raw.
			voice_counts["find dropped"] = int(voice_counts.get("find dropped", 0)) + 1
			raw_line = trim_line(str(told["line"]))
			if raw_line.is_empty():
				raw_line = errand_says(offered[chosen])
				errand_word = not raw_line.is_empty()
	var second_try: bool = _reask_serials.get(serial, false)
	_reask_serials.erase(serial)
	var focus_told: String = _focus_serials.get(serial, "")
	_focus_serials.erase(serial)
	if not second_try and speaks_for(raw_line):
		# Words put in her player's mouth: asked once more, this line unsaid.
		entry["outcome"] = "asked again"
		entry["say_dropped"] = raw_line
		entry["note"] = "spoke for her player"
		_log(entry)
		_reask_next = true
		_quiet_focus = focus_told
		_ask_voice(str(result.get("trigger", "")), str(result.get("heard", "")), true, was_phrase, true, report)  # A phrase's stance kept.
		_reask_next = false
		_quiet_focus = ""
		return
	# A whole line said back is dropped as such; then what is left of it
	# once cleaned (spoken) is what she says.
	var echo := "" if errand_word else _echo_of(raw_line)
	if spoken_to and second_try and echo == "her own line" and not _said.any(func(own: String) -> bool: return _plain(own) == _plain(raw_line)):
		echo = ""  # Her player's question, asked again: a near-echo is let through, only a true repeat dropped (the coordinator).
	# Her things may be spoken of when asked about, told of in a report, or
	# given or fetched.
	var items_told: bool = asks_about_items(str(result.get("heard", ""))) or report or chosen >= 0 and offered[chosen].has("item")
	var sight: String = _sight_serials.get(serial, "")
	_sight_serials.erase(serial)
	if not second_try and not errand_word and not sight.is_empty() and (not echo.is_empty() or raw_line.is_empty() or not names_sight(raw_line, sight)):
		# Asked of the place, she missed the thing there (803 amended (7), the
		# coordinator after the A/B: B named it most times, C's begun line every
		# time): asked once more, her line begun with its subject.
		entry["outcome"] = "asked again"
		entry["say_dropped"] = raw_line
		entry["note"] = "missed the sight (%s)" % sight if echo.is_empty() else "echoes %s; the sight (%s) begun for her" % [echo, sight]
		_log(entry)
		if echo == "her own line":
			_repeat_note = raw_line
		_reask_prefill = sight_subject(sight)
		_reask_next = true
		_quiet_focus = focus_told
		_ask_voice(str(result.get("trigger", "")), str(result.get("heard", "")), true, was_phrase, true, report)
		_reask_next = false
		_reask_prefill = ""
		_quiet_focus = ""
		return
	if echo == "her own line" and not second_try:
		# Her own line again, to something new (228 amended: three moments
		# lost so at 21:56): asked once more, told not to say it. Her
		# player's question too (voice7_hot2: "This place reeks of old bones
		# and older secrets" after "This place reeks of old bones" left them
		# unanswered).
		entry["outcome"] = "asked again"
		entry["say_dropped"] = raw_line
		entry["note"] = "echoes her own line"
		_log(entry)
		_repeat_note = raw_line
		_reask_next = true
		_quiet_focus = focus_told
		_ask_voice(str(result.get("trigger", "")), str(result.get("heard", "")), true, was_phrase, true, report)  # A phrase's stance kept.
		_reask_next = false
		_quiet_focus = ""
		return
	var line := "" if not echo.is_empty() else trim_line(spoken(raw_line, items_told, spoken_to))
	if echo.is_empty() and line != raw_line and not entry.has("say_raw"):
		entry["say_raw"] = raw_line
	var we_should := not spoken_to and RegEx.create_from_string(WE_SHOULD).search(line) != null
	_saying_voice = true  # A line said below is her own words, not a fixed one (803's counts).
	if raw_line.is_empty():
		entry["outcome"] = "silent"
	elif not echo.is_empty():
		entry["outcome"] = "dropped"
		entry["say_dropped"] = raw_line
		entry["note"] = "echoes %s" % echo
	elif line.is_empty():
		entry["outcome"] = "dropped"
		entry["say_dropped"] = raw_line
		entry["note"] = ("named a %s that is not there" % _invented) if not _invented.is_empty() 				else ("spoke of %s, a player not seen" % _vouched) if not _vouched.is_empty() 				else "nothing left once cleaned: said lately, narration, her own things, or not hers to say"
	elif not spoken_to and _plain(line).split(" ", false).size() < FRAGMENT_WORDS and not line.ends_with("!"):
		entry["outcome"] = "dropped"
		entry["say_dropped"] = line
		entry["note"] = "a fragment, unasked"
		line = ""
	elif we_should and World.tick - _we_should_tick < WE_SHOULD_TICKS:
		entry["outcome"] = "dropped"
		entry["say_dropped"] = line
		entry["note"] = "what we should do, unasked, within %d ticks of the last" % WE_SHOULD_TICKS
		line = ""
	elif not _say(line, always, false, _voice_weight(spoken_to, str(result.get("trigger", "")))):
		entry["outcome"] = "dropped"
		entry["say_dropped"] = line
		entry["note"] = "within %d ticks of her last line" % SPEECH_INTERVAL_TICKS
		line = ""
	_saying_voice = false
	entry["say"] = line
	var heard_text := str(result.get("heard", ""))
	var questioned := spoken_to and direct_question(heard_text)
	if questioned:
		voice_counts["question"] = int(voice_counts.get("question", 0)) + 1  # The journal's "asked N" (the coordinator's).
	if line.is_empty() and chosen >= 0 and (questioned or raw_line.is_empty() or all_narration(raw_line)):
		# An errand begun with none of her words left (963): her line empty or
		# stage directions only ("You shift your weight, letting you pass."), or
		# her player asked: voice's word for the errand, never a wordless start
		# and never silence to a question.
		var word := errand_says(offered[chosen])
		if not word.is_empty() and _say(word, true, false, Weight.REPLY):
			line = word
			entry["say"] = line
			entry["note"] = "%s; the errand's word" % entry.get("note", entry["outcome"])
			entry["outcome"] = "said"
			voice_counts["errand word"] = int(voice_counts.get("errand word", 0)) + 1
	if questioned and line.is_empty() and chosen < 0:
		# Her player's own question gets an answer (the coordinator, on
		# playtest's voice_players rerun: silence after a direct question is
		# worse than a repeated line). Of a player she cannot see, with
		# nothing back or only her own line again: a plain don't-know
		# (VOICE_DONT_KNOW), never the one she said last. Of anything else,
		# her own line again is said again ("I don't know" is no answer to
		# "Are you hurt?"). With nothing of hers left (an empty line, stage
		# directions, a line cleaned away): never nothing (963, the
		# coordinator's ruling on row (b)). Asked where they are or the way,
		# a plain don't-know, true there; asked anything else, her short
		# answer (question_says), which claims nothing either way.
		var about_unseen := not asked_about_player(players_unseen()).is_empty()
		var again := not about_unseen and echo == "her own line"
		var placed := asks_way(heard_text) or asks_where(heard_text)
		var answer_line := raw_line.strip_edges() if again else dont_know() if about_unseen or placed else question_says()
		if not answer_line.is_empty() and _say(answer_line, true, false, Weight.REPLY):
			line = answer_line
			entry["say"] = line
			entry["note"] = "%s; her player's question answered: %s" % [entry.get("note", entry["outcome"]),
				"a plain don't-know" if about_unseen else "her own line again" if again
				else "a plain don't-know, none of her words left" if placed else "her short answer, none of her words left"]
			if not about_unseen and not again and not placed:
				voice_counts["short answer"] = int(voice_counts.get("short answer", 0)) + 1
			entry["outcome"] = "said"
	if questioned and line.is_empty() and chosen < 0:
		voice_counts["question unanswered"] = int(voice_counts.get("question unanswered", 0)) + 1
	if spoken_to and line.is_empty():
		# Unsaid to her player (a true repeat, or nothing): her turn is "...", so the
		# next moment does not answer their stale question (voice7_hot2's bond notice).
		_add_turn("assistant", "...")
	if we_should and not line.is_empty():
		_we_should_tick = World.tick
	if chosen >= 0:
		entry["do"] = offered[chosen]["words"]
	_log(entry)
	if chosen >= 0:
		_start_errand(offered[chosen], serial)


## Brought to her player's side from where she was told to wait or rest
## (Main's rejoin: they came back somewhere else, a temple after a fall):
## her wait is over, as if they had said "come here" (playtest's badly13;
## the coordinator: "when the return brings her to her player, her wait
## ends"). The order and the instruction go, and she keeps close. Nothing
## when she was not waiting or resting.
func brought_back() -> void:
	if order not in ["wait", "rest"] and stance != Stance.HOLD:
		return
	order = ""
	_instruction = ""
	_serial += 1
	_set_stance(Stance.STAY_CLOSE, _serial, "order")
	_narrate("You were brought to %s's side, so you wait no longer: you come along with them." % keeper_name())


func _set_stance(wanted: int, serial: int, source: String) -> void:
	_stance_serial = serial
	last_mind = source
	_door_asked = false
	if wanted == stance:
		return
	stance = wanted as Stance
	if stance == Stance.HOLD:
		hold_tile = tile
	print("[mind] %s (%s): stance %s" % [tag(keeper_id), source, stance_name()])


## Says [param line] (over her, to everyone) unless the rate limit holds it
## back; [param always] for an answer to her player and her own notices;
## [param in_fight] through a fight's hush (BREAK_HOLD, 803 amended (8)).
## [param weight] (decision 917) keeps two unasked lines of hers FLOOR_TICKS
## apart: a NEEDED one inside the floor is held and said when it clears
## while [param still] (if given) says it is still true, and counts as said;
## an IDLE one inside it, or while _idle_ok() says no, is not said. REPLY
## and DANGER (and anything [param in_fight]) are never held.
func _say(line: String, always: bool, in_fight := false, weight := Weight.NEEDED, still := Callable()) -> bool:
	if World.is_downed(self):
		return false  # Downed (decision 544): no word.
	if quiet() and not in_fight:
		_held_tongue("say")  # A fight (decision 675): dropped, an answer that came back mid-fight too.
		return false
	if not always and World.tick - _last_speech_tick < SPEECH_INTERVAL_TICKS:
		return false
	if in_fight:
		weight = Weight.DANGER
	if speech_floor and weight == Weight.IDLE and not _idle_ok():
		return false
	if speech_floor and weight >= Weight.NEEDED and World.tick - _last_unasked_tick < FLOOR_TICKS:
		if weight == Weight.IDLE or not _held_line.is_empty():
			return false  # Idle, or one already held: one at a time.
		_held_line = {"line": line, "until": _last_unasked_tick + FLOOR_TICKS + HELD_GRACE_TICKS, "still": still,
			"voice": _saying_voice}
		return true
	if weight != Weight.REPLY:
		_last_unasked_tick = World.tick
	_last_speech_tick = World.tick
	if _saying_voice and _sleeping.has("asked_at") and not _sleeping.get("asked", false) and "?" in line:
		_sleeping["asked"] = true  # Her own words asked it (621 amended (2)).
	if not _saying_voice:
		voice_counts["fixed"] = int(voice_counts.get("fixed", 0)) + 1  # 803: a line not of her voice's making.
	_quiet_next_tick = World.tick + int(_quiet_gap("gap_s") * _quiet_backoff * talk_m())  # Any line of hers puts the next quiet moment off.
	if _saying_voice:
		_await_reply()
	_around_said = surroundings_keys()
	remember_said(line)
	_add_turn("assistant", line)
	if not talk.is_empty():
		_talked("%s: %s" % [_name_of(self), line])
	said.emit(line)
	return true


## Whether an idle line of hers may be said now (decision 917): none held,
## the last fight SETTLE_TICKS behind her, and no tend of hers to come (her
## player or she wanting tending while she has a kit). A wound no one here
## can bind (no kit; another's, which she never tends) does not hush her:
## wounds do not close on their own, and her talk would wait for a rest.
func _idle_ok() -> bool:
	if not _held_line.is_empty() or World.tick - _fight_ended_tick < SETTLE_TICKS:
		return false
	if idle_waits_any_wound:
		return not World.get_entities().any(func(entity: GridEntity) -> bool:
			return (entity == self or entity == keeper or ((entity is Player or entity is Companion) and entity.zone == zone
				and World.distance(tile, entity.tile) <= PERCEPTION_RANGE)) and _wants_tending(entity))
	if World.bandage_kit(self) < 0:
		return true
	return not ((_alive(keeper) and keeper.zone == zone and _wants_tending(keeper)) or _wants_tending(self))


## Her voice's line's weight (decision 917): a reply when her player spoke
## to her; danger with a hostile in her sight (a sighting, a fight); idle
## for a quiet moment; else needed (a fight's end, a fall, a wound).
func _voice_weight(spoken_to: bool, trigger: String) -> Weight:
	if spoken_to:
		return Weight.REPLY
	if _hostile_within(SIGHT_RANGE):
		return Weight.DANGER
	if trigger.begins_with(QUIET_TRIGGER):
		return Weight.IDLE
	return Weight.NEEDED


## Each tick (decision 917): a needed line held through her floor is said
## once it clears, if still true and not past its time; else let go.
func _flush_held_line() -> void:
	if _held_line.is_empty() or World.tick - _last_unasked_tick < FLOOR_TICKS:
		return
	var held := _held_line
	_held_line = {}
	var still: Callable = held["still"]
	if World.tick > int(held["until"]) or (still.is_valid() and not still.call()):
		print("[mind] %s: a held line let go" % tag(keeper_id))
		return
	_saying_voice = held["voice"]
	_say(str(held["line"]), true, false, Weight.NEEDED)
	_saying_voice = false


## Whether [param heard] (her player's words to her) asks about what she
## carries.
static func asks_about_items(heard: String) -> bool:
	return not heard.is_empty() and RegEx.create_from_string("(?i)" + ITEM_WORDS).search(_quoted(heard)) != null


## [param line] as she will say it: one reply (its first paragraph, on one
## line); no narration of what she does; no sentence she said in her last
## REPEAT_LINES lines, nor twice in this one, and, unless [param asked]
## (her player's words to her), none that near_repeats one of those, what
## another companion said in the last OTHERS_SAID_TICKS, or the narration
## in her exchange, and no report of a monster falling (EVENT_REPORT); her
## player never spoken of by name, only to; her own things (lantern,
## bandages, her pack) only when [param items_asked]; her player spoken to
## as "you" (their name off the front or the end of a sentence, and a bare
## name gone), unless they are further than CALL_OUT_PACES; anyone else
## spoken to only when they named her lately or, once in
## ADDRESS_OTHER_TICKS, when they are in danger: otherwise those sentences
## go; and no one-word fragment (ONE_WORD_ANSWERS aside). "" if nothing is
## left.
## Whether [param line] speaks for her player (SPEAKS_FOR, any sentence).
static func speaks_for(line: String) -> bool:
	var voiced := RegEx.create_from_string(SPEAKS_FOR)
	for sentence in _sentences(line):
		if voiced.search(sentence.strip_edges()) != null:
			return true
	return false


func spoken(line: String, items_asked := false, asked := false) -> String:
	var text := line.strip_edges().get_slice("\n\n", 0).replace("\n", " ")
	text = RegEx.create_from_string("\\*[^*]*\\*|\\([^)]*\\)").sub(text, " ", true)
	var keeper_word := keeper_name()
	var others: Array[String] = []
	for entity in World.get_entities():
		if entity != self and entity != keeper and entity.spawned and (entity is Player or entity is Companion):
			others.append(_name_of(entity))
	var repeated: Dictionary[String, bool] = {}
	for said_line in _said.slice(-REPEAT_LINES):
		for sentence in _sentences(said_line):
			repeated[_plain(sentence)] = true
	# Unasked, a sentence like any of these is not said either.
	var alike: Array[String] = []
	if not asked:
		alike.assign(repeated.keys())
		for heard: Dictionary in _heard:
			if str(heard.get("speaker", keeper_word)) != keeper_word and World.tick - int(heard["tick"]) <= OTHERS_SAID_TICKS:
				for sentence in _sentences(str(heard["text"])):
					alike.append(_plain(sentence))
		for turn: Dictionary in _exchange:
			if turn["role"] == "user" and str(turn.get("speaker", "")).is_empty():
				for sentence in _sentences(str(turn["text"]).trim_prefix("[").trim_suffix("]")):
					alike.append(_plain(sentence))
	var report := event_report(_kinds_seen.keys() + _kinds_fallen.keys())
	var keeper_named := RegEx.create_from_string("(?i)\\b%s\\b" % _escaped(keeper_word))
	var narration := RegEx.create_from_string(NARRATION % RegEx.create_from_string("\\W").sub(_name_of(self), "", true))
	var voiced := RegEx.create_from_string(SPEAKS_FOR)
	var items := RegEx.create_from_string("(?i)" + OWN_ITEMS)
	var name_list := RegEx.create_from_string(NAME_LIST)
	var kept: Array[String] = []
	var to := ""
	_invented = ""
	_vouched = ""
	var there := nouns_there()
	var unseen := players_unseen()
	var asked_of := asked_about_player(unseen)
	for raw in _sentences(text):
		var sentence := raw.strip_edges()
		var plain := _plain(sentence)
		if not asked and name_list.search(sentence) != null:
			continue  # Only names, unasked: a list echoed from her prompt (decision 574).
		# A bare name calls whoever is named for what follows.
		var bare := ""
		for who in [keeper_word] + others:
			if plain == _plain(who):
				bare = who
		if not bare.is_empty():
			to = bare
			continue
		var called := to
		to = ""
		for who in [keeper_word] + others:
			var front := RegEx.create_from_string("(?i)^%s\\s*[,:!]\\s*" % _escaped(who))
			var back := RegEx.create_from_string("(?i),\\s*%s\\s*([.!?]*)$" % _escaped(who))
			var middle := RegEx.create_from_string("(?i),\\s*%s\\s*,\\s*" % _escaped(who))
			if front.search(sentence) != null:
				called = who
				sentence = front.sub(sentence, "")
			elif back.search(sentence) != null:
				called = who
				sentence = back.sub(sentence, "$1")
			elif middle.search(sentence) != null:
				called = who
				sentence = middle.sub(sentence, ", ")
		sentence = sentence.strip_edges()
		if sentence.is_empty() or narration.search(sentence) != null or voiced.search(sentence) != null:
			continue
		if not items_asked and items.search(sentence) != null:
			continue
		var invented := invented_item(sentence, there)
		if not invented.is_empty():
			_invented = invented
			continue  # A thing placed there that is not (803 amended (8)).
		var vouched := vouched_player(sentence, unseen, asked_of)
		if not vouched.is_empty():
			_vouched = vouched
			continue  # A player she cannot see, placed or vouched for, or a guessed he or she (803 amended (9)).
		plain = _plain(sentence)
		if plain.is_empty() or repeated.has(plain):
			continue
		if not asked and (report.search(sentence) != null or near_repeat(plain, alike, true)):
			continue
		if (called.is_empty() or called == keeper_word) and not keeper_word.is_empty() and keeper_named.search(sentence) != null:
			continue  # Her player, spoken of: she speaks to them, as you.
		if not " " in plain and plain not in ONE_WORD_ANSWERS and not sentence.ends_with("?"):
			continue  # A one-word fragment; a one-word question is an answer.
		repeated[plain] = true
		alike.append(plain)
		if called == keeper_word and _alive(keeper) and World.distance(tile, keeper.tile) > CALL_OUT_PACES:
			sentence = "%s, %s" % [keeper_word, _after_name(sentence, [keeper_word] + others)]
		elif not called.is_empty() and called != keeper_word:
			# An answer to someone who spoke to her is free; anything else to
			# them is a warning, at most once in ADDRESS_OTHER_TICKS.
			if World.tick - int(_spoke_to_her.get(called, -100000)) > SPOKE_TO_HER_TICKS:
				if not _may_warn(called):
					continue
				_addressed[called] = World.tick
			sentence = "%s, %s" % [called, _after_name(sentence, [keeper_word] + others)]
		kept.append(sentence.left(1).to_upper() + sentence.substr(1))
	return " ".join(kept)


## Whether she may speak to [param who] (not her player) unasked: they
## are in danger or badly hurt, and she has not done so within
## ADDRESS_OTHER_TICKS.
func _may_warn(who: String) -> bool:
	if World.tick - int(_addressed.get(who, -100000)) < ADDRESS_OTHER_TICKS:
		return false
	for entity in World.get_entities():
		if entity.spawned and _name_of(entity) == who and (_in_danger(entity) or _badly_hurt(entity)):
			return true
	return false


## [param sentence] put after a name and a comma: its first letter lower
## case, unless its first word is "I" (I'm, I'll) or one of [param names].
func _after_name(sentence: String, names: Array) -> String:
	var found := RegEx.create_from_string("^[A-Za-z]+").search(sentence)
	var first := found.get_string() if found != null else ""
	if first == "I":
		return sentence
	for who: String in names + [_name_of(self)]:
		if not first.is_empty() and first.to_lower() == _plain(who).get_slice(" ", 0):
			return sentence
	return sentence.left(1).to_lower() + sentence.substr(1)


## [param text]'s sentences, each with its stop.
static func _sentences(text: String) -> Array[String]:
	var out: Array[String] = []
	for found in RegEx.create_from_string("[^.!?…]+[.!?…]*").search_all(text):
		var sentence := found.get_string().strip_edges()
		if not sentence.is_empty():
			out.append(sentence)
	return out


## [param line] up to its first told find (FIND_TOLD, 962), and what was
## cut: {"line", "dropped"} (dropped empty when none is told). From the
## find on the line goes, since what follows it speaks of the find ("I'll
## pick that up", "If I had to guess, someone camped here").
static func finds_told(line: String) -> Dictionary:
	var sentences := _sentences(line)
	var find := RegEx.create_from_string(FIND_TOLD)
	for k in sentences.size():
		if find.search(sentences[k].replace("’", "'")) != null:
			return {"line": " ".join(sentences.slice(0, k)), "dropped": " ".join(sentences.slice(k)), "sentences": sentences.size() - k}
	return {"line": line, "dropped": "", "sentences": 0}


## Whether [param line] is stage directions only (963): every sentence a
## NARRATION one, once its *...* and (...) asides are out as spoken() takes
## them; a line of asides alone is narration too.
func all_narration(line: String) -> bool:
	var text := RegEx.create_from_string("\\*[^*]*\\*|\\([^)]*\\)").sub(line.strip_edges().replace("\n", " "), " ", true)
	var narration := RegEx.create_from_string(NARRATION % RegEx.create_from_string("\\W").sub(_name_of(self), "", true))
	var sentences := _sentences(text)
	if sentences.is_empty():
		return not line.strip_edges().is_empty()
	return sentences.all(func(sentence: String) -> bool: return narration.search(sentence) != null)


## Her word as [param offer] starts when her own words are dropped
## (companion_traits.json "errand_says", voice's deck of three by verb,
## 962): the first she has not said among her remembered lines, else the
## one said longest ago, so the deck turns; "" for a verb with none.
func errand_says(offer: Dictionary) -> String:
	var verb := str(offer.get("verb", ""))
	if verb in ["open", "close"] and offer.has("door"):
		verb = "hold_door"  # Voice's door lines fit opening and closing alike (964).
	var deck: Array = CompanionCard.tables().get("errand_says", {}).get(verb, [])
	if deck.is_empty():
		return ""
	# Each line says "the {item}" itself: a name's own "the" goes (voice: "the coin's other half").
	var item := Items.name_of(str(offer["item"])).to_lower().trim_prefix("the ") if offer.has("item") else ""
	return _deck_line(deck, item)


## Her short answer to a question left with none of her words (963, the
## coordinator: never nothing, and never a false "I don't know" where she
## does know): companion_traits.json "question_says", voice's deck of three,
## claiming nothing either way; "" with no deck.
func question_says() -> String:
	return _deck_line(CompanionCard.tables().get("question_says", {}).get("lines", []))


## A line of [param deck] ({item} filled with [param item]): the first she
## has not said among her remembered lines, else the one said longest ago.
func _deck_line(deck: Array, item := "") -> String:
	var best := ""
	var best_at := _said.size()
	for said: Variant in deck:
		var line := str(said).replace("{item}", item)
		var last_at := -1
		for k in _said.size():
			if _plain(_said[k]) == _plain(line):
				last_at = k
		if last_at < best_at:
			best = line
			best_at = last_at
	return best


static func _escaped(words: String) -> String:
	return RegEx.create_from_string("([\\\\.^$|?*+()\\[\\]{}])").sub(words, "\\$1", true)


## What [param line] echoes ("her player's words" or "her own line"), or "".
func _echo_of(line: String) -> String:
	var said_now := _plain(line)
	if said_now.is_empty():
		return ""
	for heard: Dictionary in _heard:
		if World.tick - int(heard["tick"]) <= ECHO_TICKS and _same_words(said_now, _plain(str(heard["text"]))):
			return "%s's words" % keeper_name()
	for own in _said:
		if _same_words(said_now, _plain(own)) or said_now.begins_with("this place ") and _plain(own).begins_with("this place "):
			return "her own line"  # "This place ..." again: qwen3's stock opener (place A/B arm B).
	if not _instruction.is_empty() and _same_words(said_now, _plain(_quoted(_instruction))):
		return "the instruction she was given"
	for sentence in card.split(".", false):
		if sentence.strip_edges().length() >= 12 and _same_words(said_now, _plain(sentence)):
			return "her card"
	return ""


## One holds the other, word for word (a short one only if it is all).
static func _same_words(a: String, b: String) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	if a == b:
		return true
	var shorter := a if a.length() < b.length() else b
	var longer := b if shorter == a else a
	return shorter.length() >= 6 and (" %s " % shorter) in (" %s " % longer)


## Lower case, letters, digits and single spaces; apostrophes, straight
## or curly, gone ("I’ll" and "I'll" are both "ill").
static func _plain(text: String) -> String:
	var out := ""
	for c in text.to_lower():
		if c in "'’‘ʼ`":
			continue
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else " "
	return " ".join(out.split(" ", false))


## Whether [param plain] (a _plain sentence) is near one of [param others]:
## its words, COMMON_WORDS aside, all in one of them (two or more of
## them: one word alone is too little to tell), or sharing NEAR_SHARE of
## the words of both. A sentence of common words alone is near only one
## the same.
static func near_repeat(plain: String, others: Array[String], openings := false) -> bool:
	var words := _word_set(plain)
	var opening := _opening(words) if openings else ""
	for other in others:
		if other == plain:
			return true
		var theirs := _word_set(other)
		if words.is_empty() or theirs.is_empty():
			continue
		if not opening.is_empty() and opening == _opening(theirs):
			return true
		var shared := 0
		for word: String in words:
			if theirs.has(word):
				shared += 1
		if shared == words.size() and shared >= 2 or float(shared) / (words.size() + theirs.size() - shared) >= NEAR_SHARE:
			return true
	return false


## The first NEAR_OPENING of [param words] (_word_set's, in order), "" if fewer.
static func _opening(words: Dictionary[String, bool]) -> String:
	if words.size() < NEAR_OPENING:
		return ""
	return " ".join(words.keys().slice(0, NEAR_OPENING))


## [param plain]'s words, COMMON_WORDS aside, each without a plural or
## -ing/-ed ending ("doors" "door", "moving" "move" are one).
static func _word_set(plain: String) -> Dictionary[String, bool]:
	var out: Dictionary[String, bool] = {}
	for word in plain.split(" ", false):
		if word in COMMON_WORDS:
			continue
		for ending: String in ["ing", "ed", "es", "s", "e"]:
			if word.length() > ending.length() + 2 and word.ends_with(ending):
				word = word.left(word.length() - ending.length())
				break
		out[word] = true
	return out


## A sentence that reports a monster falling or dead ("The imp to the
## north-east is dead.", "Brute is down."): the event log said back, not
## said. [param kinds]: the kinds of monster she knows, with the common
## words for one.
static func event_report(kinds: Array) -> RegEx:
	var names: Array[String] = ["monster", "one", "thing", "beast", "enemy", "foe", "it", "they", "them"]
	for kind: Variant in kinds:
		# Its id, and its word and plural as she now says them (112 amended (1):
		# "orc", "wolves"; the id still, should a line name it).
		for word: String in [str(kind).to_lower(), World.kind_word(str(kind)), World.kind_plural(str(kind))]:
			if _escaped(word) not in names:
				names.append(_escaped(word))
	var kind := "(%s)(s|es)?" % "|".join(names)
	return RegEx.create_from_string(("(?i)^[^,;]*?\\b%s\\b[^,;]*?\\b((is|are|was|were|lies|lie)\\s+(now\\s+)?"
		+ "(dead|down|fallen|not moving)|fell|died|dropped)\\s*([.!;,]|$)") % kind)


# --- The hands ----------------------------------------------------------------

## Her intent this tick: a yield runs its course; the reflex (and low hp)
## retreats; otherwise her stance says.
func _act() -> void:
	var before := current_intent
	var before_target := intent_target
	_keep_quarry()
	var foe := _adjacent_hostile()
	var low := max_hp > 0 and float(hp) / max_hp < _retreat_below()
	if current_intent == Intent.YIELD and World.tick < _yield_until and not (low and foe != null) and not _yielded_free():
		return
	intent_target = null
	_door_hold = NONE
	if guide != null and guide.going() and (foe != null or low):
		_guide_ends("danger" if foe != null else "hurt")
	var dodge := _read_telegraphs(before_target)
	if dodge != NONE:
		_dodged_tick = World.tick
	if dodge == NONE and before == Intent.DODGE and World.tick - _dodged_tick < hold_ticks("dodge_ticks") \
			and foe == null and not low and not _stands_over() and not _reviving():
		# Clear of it a moment (706): not back into a blow's way, or her
		# player's bow line, the tick it reads clear.
		current_intent = Intent.DODGE
		intent_target = before_target
	elif dodge != NONE and not _stands_over():
		# A blow coming down on her cell (decision 663): clear of it first.
		# Devoted over her downed player she stays and takes it.
		_dodge_to = dodge
		current_intent = Intent.DODGE
		intent_target = before_target
		if before != Intent.DODGE:
			_narrate("You leap clear of %s." % _dodge_from)
	elif _reviving():
		# Her player downed (decision 544): a foe at her fought off, then to them.
		_fight_or(foe, Intent.REVIVE)
	elif _stands_over():
		# Devoted (decision 555): she stands over her downed player, low or not.
		_fight_or(foe, Intent.HOLD)
	elif _left_to_it():
		_go_to_keeper(foe)  # Left to a losing fight (780 amended (32)).
	else:
		_choose(foe, low)
	_apex_after_choose()
	_point_out_cats()
	asleep = current_intent == Intent.SLEEP
	if current_intent != before or intent_target != before_target:
		print("[mind] %s: %s%s (%s)" % [tag(keeper_id), intent_name(),
			" " + log_name(intent_target) if intent_target != null else "", stance_name()])


## Whether she can bring her downed player back (decision 544): they lie
## downed and Main's can_revive says she may.
func _reviving() -> bool:
	return _alive(keeper) and World.is_downed(keeper) and can_revive.is_valid() and bool(can_revive.call())


## Her intent, her player up: the reflex, an errand, a door, her stance.
func _choose(foe: GridEntity, low: bool) -> void:
	if keeper.tile != _keeper_still_tile:
		_keeper_still_tile = keeper.tile
		_keeper_still_since = World.tick
	# Bandaging herself, low, with nothing at her: she keeps at it.
	var mending_self: bool = str(errand.get("verb", "")) == "bandage" and errand.get("patient") == self and foe == null
	if low and not mending_self:
		if not errand.is_empty():
			if str(errand.get("verb", "")) == "bandage":
				_say_bandage("low", errand.get("patient"))  # Said, not only narrated (decision 625; the box's one undone bandage).
			_end_errand("you are badly hurt", false)
		current_intent = Intent.RETREAT
	elif _on_errand():
		current_intent = Intent.ERRAND
	elif guide != null and guide.going():
		current_intent = Intent.GUIDE  # Leading her player somewhere (decision 551).
	elif order == "watch" and foe == null:
		current_intent = Intent.SLEEP  # Asleep while her player keeps watch (621 amended).
	elif order == "rest" and foe == null:
		current_intent = Intent.REST  # Asked to rest (decision 616), awake.
	elif foe == null and _mine_pick() != null:
		current_intent = Intent.MINE  # A seam near her quiet player, a pick in hand (769).
	elif bond_at_least("devoted") and stance != Stance.HOLD and stance != Stance.PULL_BACK and _at_keeper() != null:
		# Devoted (decision 621, Jeff's "protects you aggressively"): she
		# goes first at whatever is attacking her player.
		_fight_or(_at_keeper(), Intent.FOLLOW)
	elif _holds_door(foe):
		pass
	elif hangs_back() and (stance == Stance.GUARD or stance == Stance.PRESS):
		# Wary or worse (decision 555): only what is at her, or after them.
		_fight_or(foe if foe != null else _after_us(), Intent.FOLLOW)
	else:
		match stance:
			Stance.PULL_BACK:
				current_intent = Intent.RETREAT
			Stance.HOLD:
				_fight_or(foe, Intent.HOLD)
			Stance.STAY_CLOSE:
				_fight_or(foe, Intent.FOLLOW)
			Stance.GUARD:
				_fight_or(foe if foe != null else _guard_target(), Intent.FOLLOW)
			Stance.PRESS:
				_fight_or(foe if foe != null else _nearest_hostile(SIGHT_RANGE), Intent.FOLLOW)


## A door to hold (_door_to_hold), asked or, guarding or pressing, of her
## own choice: she stands in it and fights what comes at her there. True
## if she does; the ask lapses once there is none.
func _holds_door(foe: GridEntity) -> bool:
	if not _door_asked and (stance != Stance.GUARD and stance != Stance.PRESS or hangs_back()):
		return false
	var door := _door_to_hold()
	if door == NONE:
		_door_asked = false
		return false
	_door_hold = door
	_fight_or(foe, Intent.HOLD)
	return true


# --- Her bond in what she does (decision 555) ---------------------------------

## The steps of her bond, coldest first (Main sets bond_step to one).
const STEPS: Array[String] = ["apart", "sullen", "wary", "cooling", "fond", "close", "devoted"]


## The rules: companion_traits.json "loyalty".
static func loyalty() -> Dictionary:
	var table: Variant = CompanionCard.tables().get("loyalty", {})
	return table if table is Dictionary else {}


# --- Her needs (803 amended (2), step 5 phase 1) -------------------------------

## The rules: companion_traits.json "needs".
static func need_rules() -> Dictionary:
	var table: Variant = CompanionCard.tables().get("needs", {})
	return table if table is Dictionary else {}


## The needs' names, in order.
static func need_names() -> Array[String]:
	var names: Array[String] = []
	for each: Variant in need_rules().get("names", []):
		names.append(str(each))
	return names


## Her weight for each need from her card's [param traits] alone (never her
## player): 1, plus each rule whose words her trait holds, plus faith for her
## superstition past 5, kept within weight_min..weight_max.
static func need_weights_for(traits: Dictionary) -> Dictionary:
	var rules := need_rules()
	var weights := {}
	for need in need_names():
		weights[need] = 1.0
	for rule: Variant in rules.get("weights", []):
		if not rule is Dictionary or not weights.has(str(rule.get("need", ""))):
			continue
		var said := str(traits.get(str(rule.get("trait", "")), "")).to_lower()
		if said.is_empty():
			continue
		for word in str(rule.get("words", "")).split("|", false):
			if word in said:
				weights[rule["need"]] += float(rule.get("add", 0.0))
				break
	var leanings: Variant = traits.get("leanings", {})
	if leanings is Dictionary and weights.has("faith") and leanings.has("superstition"):
		weights["faith"] += maxf(float(leanings["superstition"]) - 5.0, 0.0) * float(rules.get("faith_per_superstition", 0.0))
	for need: String in weights:
		weights[need] = clampf(weights[need], float(rules.get("weight_min", 0.5)), float(rules.get("weight_max", 1.5)))
	return weights


## Her needs on [param card] (her record's companion), every one present,
## each 0..1 (start for one not yet there).
static func needs_of(card: Dictionary) -> Dictionary:
	var held: Variant = card.get("needs", {})
	var out := {}
	for need in need_names():
		var value: Variant = held.get(need) if held is Dictionary else null
		out[need] = clampf(float(value), 0.0, 1.0) if value is float or value is int else float(need_rules().get("start", 0.5))
	return out


## Whether her bond is at [param step] or warmer.
func bond_at_least(step: String) -> bool:
	return STEPS.find(bond_step) >= STEPS.find(step)


## What her focus does (decision 577) as a multiplier on [param kind]
## ("fight", "magic", "stealth"): the rules' base + per share x her share /
## 100 (0.8 + 0.4 x: an even split ~0.93, all in one 1.2); 1.0 unset.
## What enemy-ai's fights read.
func focus_of(kind: String) -> float:
	if not focus.has(kind):
		return 1.0
	var rate: Array = CompanionCard.focus_rules().get("multiplier", [0.8, 0.4])
	return float(rate[0]) + float(rate[1]) * float(focus[kind]) / 100.0


## Her lean, in her voice's world: one sentence, "" unset.
func focus_words() -> String:
	if focus.is_empty():
		return ""
	return str(CompanionCard.focus_rules().get("words", {}).get(CompanionCard.lean_of(focus), ""))


## Wary or colder: she hangs back, joins late, flees sooner.
func hangs_back() -> bool:
	return not bond_at_least("cooling")


## The hp fraction under which she pulls back: retreat_below hanging back,
## else REFLEX_BELOW.
func _retreat_below() -> float:
	return float(loyalty().get("retreat_below", 0.5)) if hangs_back() else REFLEX_BELOW


## Devoted, with her player lying downed within 2 cells: she stands over them.
func _stands_over() -> bool:
	return bond_at_least("devoted") and is_instance_valid(keeper) and keeper.spawned and World.is_downed(keeper) \
		and World.distance(tile, keeper.tile) <= 2


## The nearest hostile in sight going for her player; null for none.
func _at_keeper() -> GridEntity:
	if not _alive(keeper):
		return null
	var best: GridEntity = null
	var best_distance := SIGHT_RANGE + 1
	for entity in World.get_entities():
		var monster := entity as Monster
		if monster == null or monster.target != keeper or not _hostile(monster) or _out_of_reach(monster):
			continue
		var distance := World.distance(tile, monster.tile)
		if distance < best_distance:
			best = monster
			best_distance = distance
	return best


## The nearest hostile in sight going for her or her player; null for none.
func _after_us() -> GridEntity:
	var best: GridEntity = null
	var best_distance := SIGHT_RANGE + 1
	for entity in World.get_entities():
		var monster := entity as Monster
		if monster == null or not _hostile(monster) or _out_of_reach(monster) or monster.target == null:
			continue
		var distance := World.distance(tile, monster.tile)
		if (monster.target == self or monster.target == keeper) and distance < best_distance:
			best = monster
			best_distance = distance
	return best


## [param by] would put [param uid] in her hands or pack (World.try_transfer),
## [param back] (0 none) coming out to them: why she won't take it, said in
## the party log, or "" if she takes it. Food she always takes. Grave goods
## (items' World.items.is_grave) she won't touch below close at
## grave_superstition. Sullen or colder, she takes only food and a gift (a
## thing of gear into a free slot, nothing back): no loads, no swaps.
func turns_down(by: GridEntity, uid: int, back: int) -> String:
	if by == self or uid == 0 or World.items == null:
		return ""
	var id := World.items.id_of(uid)
	if str(Items.def(id).get("use", "")) == "eat":
		return ""
	var why := ""
	if World.items.has_method("is_grave") and bool(World.items.call("is_grave", uid)) \
			and superstition >= int(loyalty().get("grave_superstition", 6)) and not bond_at_least("close"):
		why = "%s won't touch grave goods" % name
	elif not bond_at_least("wary") and (back != 0 or not Items.is_gear(id)):
		why = "%s won't carry that for %s" % [name, keeper_name()]
	if not why.is_empty() and party_log != null:
		party_log.add("%s." % why)
	return why


func _fight_or(foe: GridEntity, otherwise: Intent) -> void:
	if foe != null:
		_held_foe = foe
		_held_foe_tick = World.tick
	elif _alive(_held_foe) and World.tick - _held_foe_tick < hold_ticks("foe_ticks") and _hostile(_held_foe) \
			and World.distance(tile, _held_foe.tile) <= SIGHT_RANGE and not _out_of_reach(_held_foe) and senses.sees(_held_foe):
		foe = _held_foe  # Kept a moment (706): its going for us flickers, her fight does not.
	current_intent = Intent.ATTACK if foe != null else otherwise
	intent_target = foe


## A hold (decision 706) from the rules' "holds" table, in ticks.
static func hold_ticks(key: String) -> int:
	return int(CompanionCard.tables().get("holds", {}).get(key, 0))


## Below REFLEX_BELOW of her hp with a hostile next to her.
func _reflex_active() -> bool:
	return max_hp > 0 and float(hp) / max_hp < REFLEX_BELOW and _adjacent_hostile() != null


func _adjacent_hostile() -> GridEntity:
	for entity in World.get_entities():
		if _hostile(entity) and World.distance(tile, entity.tile) == 1:
			return entity
	return null


## GUARD's foe: the nearest hostile within GUARD_RANGE of her or her
## player, or one in sight going for either of them.
func _guard_target() -> GridEntity:
	var best: GridEntity = null
	var best_distance := 999
	for entity in World.get_entities():
		var monster := entity as Monster
		if monster == null or not _hostile(monster) or _out_of_reach(monster):
			continue
		var distance := World.distance(tile, monster.tile)
		var after_us := monster.target != null and (monster.target == self or monster.target == keeper)
		var near := distance <= GUARD_RANGE or _alive(keeper) and World.distance(keeper.tile, monster.tile) <= GUARD_RANGE
		if (near or after_us and distance <= SIGHT_RANGE) and distance < best_distance:
			best = monster
			best_distance = distance
	return best


func _nearest_hostile(reach: int) -> GridEntity:
	var best: GridEntity = null
	var best_distance := reach + 1
	for entity in World.get_entities():
		if _hostile(entity) and not _out_of_reach(entity):
			var distance := World.distance(tile, entity.tile)
			if distance < best_distance and World.has_line_of_sight(tile, entity.tile):
				best = entity
				best_distance = distance
	return best


# --- Acting -------------------------------------------------------------------

func _execute() -> void:
	if current_intent != Intent.RETREAT:
		_retreat_goal = NONE
		_retreat_at = NONE
	if not _danger.is_empty() and current_intent != Intent.DODGE and current_intent != Intent.RETREAT:
		# A telegraph showing (decision 663): she steps into none of it; she
		# strikes from where she stands if she can, else waits it out.
		if current_intent == Intent.ATTACK and _alive(intent_target) and _flank_step(intent_target):
			return  # Round behind an apex mid-tell, out of its blow (780 amended (5)).
		if current_intent == Intent.ATTACK and _alive(intent_target) and World.in_reach(self, intent_target) and not blow_held(intent_target):
			World.try_attack(self, intent_target)
		return
	match current_intent:
		Intent.FOLLOW:
			_follow()
		Intent.RETREAT:
			_retreat()
		Intent.HOLD:
			var spot := _door_hold if _door_hold != NONE else hold_tile
			if tile != spot and World.is_free(spot):
				_step_toward(spot, true)
		Intent.ATTACK:
			if not _alive(intent_target):
				current_intent = Intent.FOLLOW
				intent_target = null
			elif _flank_step(intent_target):
				pass  # Round behind an apex mid-tell (780 amended (5)).
			elif World.in_reach(self, intent_target):
				if not blow_held(intent_target):  # Her player on it (1011): she covers him, his the kill.
					World.try_attack(self, intent_target)
			elif leashed(intent_target):
				_at_leash(intent_target)  # Past her leash (957): no chase.
			else:
				_close_in(intent_target)
		Intent.MINE:
			_mine_step()
		Intent.AVOID:
			_avoid_step()
		Intent.YIELD:
			if _yield_tile != NONE and tile != _yield_tile and World.is_free(_yield_tile):
				_step_toward(_yield_tile, false)
		Intent.ERRAND:
			_errand_step()
		Intent.REVIVE:
			_revive_step()
		Intent.GUIDE:
			var why := guide.step(guide_routes.call() if guide_routes.is_valid() else null, _threatens)
			if not why.is_empty():
				_guide_ends(why)
		Intent.DODGE:
			if tile != _dodge_to:
				_step_toward(_dodge_to, false)
		Intent.IDLE, Intent.SHOVE:
			pass


## Her player drawing a bow (663 amended, Jeff: "nocking and aiming an
## arrow should alert the companion to stay out of the firing cone"): the
## cells of its cone into _danger (from their cell along their facing, the
## server's aim while drawn, within World.spread_of plus CONE_SLACK, out to
## World.range_of plus one and at least CONE_LEAST); whether her cell is
## among them.
func _in_line_of_fire() -> bool:
	if not _alive(keeper) or keeper.raised != "draw" or keeper.zone != zone or keeper.facing == Vector2i.ZERO:
		return false
	var spread := World.spread_of(keeper)
	if spread < 0.0:
		return false
	var reach := maxi(World.range_of(keeper) + 1, CONE_LEAST)
	var aim := Vector2(keeper.facing).angle()
	var mine := false
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var way := Vector2(dx, dy)
			if way == Vector2.ZERO or way.length() > reach + 0.5:
				continue
			if absf(angle_difference(aim, way.angle())) <= spread + CONE_SLACK:
				var at := keeper.tile + Vector2i(dx, dy)
				_danger[at] = true
				mine = mine or at == tile
	return mine


## The telegraphs showing in her zone whose source she sees (decision 663),
## each tick: their cells into _danger; the cell to dodge to when one
## landing within DODGE_LOOK covers hers and she has had her reaction's
## ticks since first seeing it, else NONE. Nearest first; of those as near,
## one still beside [param fighting], else one farther from the blow's source.
func _read_telegraphs(fighting: GridEntity) -> Vector2i:
	_danger = {}
	var shown := World.telegraphs()
	for id: int in _dodge_seen.keys():
		if not shown.has(id):
			_dodge_seen.erase(id)
			_dodge_read.erase(id)
	var quick := quick_tells()
	var from: GridEntity = null
	# Her player's drawn bow (663 amended): its cone is danger too,
	# and in it she steps clear at once.
	if _in_line_of_fire():
		from = keeper
		_dodge_from = "%s's line of fire" % keeper_name()
	if shown.is_empty() and _danger.is_empty():
		return NONE
	for id: int in shown:
		var data: Dictionary = shown[id]
		if str(data.get("zone", "")) != zone:
			continue
		var source := get_node_or_null(NodePath(str(data.get("source", "")))) as GridEntity
		if not source is Monster or World.distance(tile, source.tile) > SIGHT_RANGE \
				or not World.has_line_of_sight(tile, source.tile):
			continue
		if not _dodge_seen.has(id):
			_dodge_seen[id] = World.tick
			# A plain tell counts from its laying (663 amended (3)): laid in its
			# maker's act, it is seen that tick if she acts after him in the
			# step and a tick later if before (the zone's order, enemy-ai's
			# finding), and her read must not turn on who came into the zone
			# first. One come into her sight later counts from her sight.
			var laid := int(data.get("from_tick", World.tick))
			if reads_plain(str(data.get("kind", "")), quick) and World.tick - laid <= 1:
				_dodge_seen[id] = laid
			if reads_plain(str(data.get("kind", "")), quick):
				_dodge_read[id] = _plain_read()  # This blow's read (TASK 19).
		var read := World.tick - int(_dodge_seen[id]) >= _react_to(id, data, quick)
		if not read and reads_plain(str(data.get("kind", "")), quick):
			continue  # A plain told blow not yet read (663 amended (2)).
		var mine := false
		for cell: Array in data.get("cells", []):
			var at := Vector2i(int(cell[0]), int(cell[1]))
			_danger[at] = true
			mine = mine or at == tile
		if mine and read and reads_plain(str(data.get("kind", "")), quick) and _swing_holds():
			continue  # Her swing not done: she stands, as a player's swing holds them.
		if mine and read and int(data.get("lands_tick", 0)) - World.tick <= DODGE_LOOK:
			from = source
			_dodge_from = "%s's %s" % [source.name, str(data.get("kind", "blow"))]
	if from == null:
		return NONE
	var scored: Array[Array] = []
	var strikes := World.strike_cells(self, fighting) if _alive(fighting) else ([] as Array[Vector2i])
	for cell in _cells_within(DODGE_REACH):
		if _danger.has(cell) or not World.is_walkable(cell) or (cell != tile and not World.is_free(cell)):
			continue
		var score := World.distance(tile, cell) * 100.0 - World.distance(from.tile, cell)
		if _alive(keeper) and keeper.zone == zone:
			score += World.distance(keeper.tile, cell) * 0.001  # A tie to the cell nearer her player (957).
		if cell in strikes:  # She can strike from it (decision 699).
			score -= 50.0
		scored.append([score, scored.size(), cell])
	# The best she has a short way to (685): one behind a wall is no dodge,
	# and its way searched each tick walked round the zone. Best first, so
	# mostly one search.
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[1] < b[1])
	for each: Array in scored:
		var cell: Vector2i = each[2]
		if cell == tile or not World.find_path(tile, cell, false, null, DODGE_SEARCH_TILES).is_empty():
			return cell
	return NONE


## Her walk (decision 551) stops, or is at a way out, for [param why]:
## Main's guide_done says so and takes them through.
func _guide_ends(why: String) -> void:
	if guide_done.is_valid():
		guide_done.call(self, why)
	elif why != "cross":
		guide.stop(why)


## Whether [param entity] would fight her or her player (enemy-ai's
## Monster.threatens where it is; else a monster she counts hostile).
func _threatens(entity: GridEntity) -> bool:
	if peaceful_talker(entity):
		return false
	if entity.has_method("threatens"):
		return bool(entity.call("threatens", keeper)) or bool(entity.call("threatens", self))
	return _hostile(entity)


## REVIVE (decision 544): to a cell beside her downed player, then the
## channel (Main's revive); kneeling, she holds still till it is done or
## broken, and begins again.
func _revive_step() -> void:
	if World.channeler_of(keeper) == self:
		return
	if World.can_melee(tile, keeper.tile):
		if revive.is_valid():
			revive.call(self, keeper)
		return
	var best := NONE
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var at := keeper.tile + Vector2i(dx, dy)
			if at != keeper.tile and World.is_walkable(at) and World.is_free(at) and World.can_melee(at, keeper.tile) \
					and (best == NONE or World.distance(tile, at) < World.distance(tile, best)):
				best = at
	if best != NONE:
		_step_toward(best, false)


## RETREAT: to the nearest cell with no hostile next to it, near her player
## when such a cell is (safe_cell); with none, she fights the hostile next
## to her rather than stand still. She keeps to the cell she chose while it
## is still safe and no other is better by more than RETREAT_KEEP_MARGIN:
## with the hostiles closing in the best cell changes tick to tick, and,
## taking each, she would run back and forth between two.
func _retreat() -> void:
	if tile != _retreat_at:
		_retreat_heading = tile - _retreat_at if _retreat_at != NONE and World.are_adjacent(tile, _retreat_at) else Vector2i.ZERO
		_retreat_at = tile
	# Her heading and her goal's margin keep her from turning back and forth
	# while something is after her; with nothing near she makes for her
	# player (a stale heading held her three cells off a free one, 693).
	var pressed := _hostile_within(RETREAT_REACH + 1)
	var scores := _safe_cells(_retreat_heading if pressed else Vector2i.ZERO)
	var best := NONE
	for cell: Vector2i in scores:
		if best == NONE or scores[cell] < scores[best]:
			best = cell
	var margin := RETREAT_KEEP_MARGIN if pressed else 0.0
	if not scores.has(_retreat_goal) or best != NONE and scores[_retreat_goal] > scores[best] + margin:
		_retreat_goal = best
	var cell := _retreat_goal
	if cell == NONE:
		var foe := _adjacent_hostile()
		if foe != null and World.in_reach(self, foe):
			World.try_attack(self, foe)
		return
	if cell != tile and not _step_toward(cell, false):
		_retreat_goal = NONE


## The cell RETREAT makes for: of the free, fire-free cells within
## RETREAT_REACH steps that no hostile is next to (her own among them), the
## one with the least of steps / 2 plus the distance to her player, less
## RETREAT_CLEAR_WEIGHT for each tile (up to RETREAT_CLEAR) to the nearest
## hostile. NONE if there is none.
func safe_cell() -> Vector2i:
	var scores := _safe_cells()
	var best := NONE
	for cell: Vector2i in scores:
		if best == NONE or scores[cell] < scores[best]:
			best = cell
	return best


## Each cell safe_cell might take, with its score (lower is better); with
## [param heading], the way she last stepped, a way back costs more.
func _safe_cells(heading := Vector2i.ZERO) -> Dictionary[Vector2i, float]:
	var scores: Dictionary[Vector2i, float] = {}
	var hostiles: Array[Vector2i] = []
	for entity in World.get_entities():
		if _hostile(entity) and World.distance(tile, entity.tile) <= RETREAT_REACH + 1:
			hostiles.append(entity.tile)
	var steps: Dictionary[Vector2i, int] = {tile: 0}
	var first: Dictionary[Vector2i, Vector2i] = {tile: Vector2i.ZERO}
	var frontier: Array[Vector2i] = [tile]
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_front()
		var clear := RETREAT_CLEAR
		for at in hostiles:
			clear = mini(clear, World.distance(cell, at))
		if clear > 1:
			scores[cell] = steps[cell] * 0.5 + (World.distance(cell, keeper.tile) if _alive(keeper) else 0) \
					- clear * RETREAT_CLEAR_WEIGHT
			if Vector2(first[cell]).dot(Vector2(heading)) < 0.0:
				scores[cell] += RETREAT_TURN_BACK
		if steps[cell] >= RETREAT_REACH:
			continue
		for direction in World.DIRECTIONS:
			var next: Vector2i = cell + direction
			if steps.has(next) or not World.is_free(next) or World.is_burning(next) \
					or World._terrain_blocks_step(cell, direction, true):
				continue
			steps[next] = steps[cell] + 1
			first[next] = direction if cell == tile else first[cell]
			frontier.append(next)
	return scores


## The nearest free cell that is not fire, at most YIELD_REACH steps away,
## and not on her player's line ahead (YIELD_PATH_CELLS along the way they
## were going); of equally near ones, the least far along that line. NONE
## if there is none.
func _find_yield_tile() -> Vector2i:
	if not _alive(keeper):
		return NONE
	var direction := _bump_direction if _bump_direction != Vector2i.ZERO else facing
	var line: Dictionary[Vector2i, bool] = {}
	for k in range(1, YIELD_PATH_CELLS + 1):
		line[keeper.tile + direction * k] = true
	var best := NONE
	var best_steps := YIELD_REACH + 1
	var best_ahead := INF
	var doors := door_cells()
	for dy in range(-YIELD_REACH, YIELD_REACH + 1):
		for dx in range(-YIELD_REACH, YIELD_REACH + 1):
			var cell := tile + Vector2i(dx, dy)
			if cell == tile or line.has(cell) or doors.has(cell) or not World.is_free(cell) or World.is_burning(cell):
				continue
			var path := World.find_path(tile, cell, false, null, YIELD_SEARCH_TILES)
			if path.is_empty() or path.size() > YIELD_REACH:
				continue
			var ahead := Vector2(cell - keeper.tile).dot(Vector2(direction))
			if path.size() < best_steps or (path.size() == best_steps and ahead < best_ahead):
				best = cell
				best_steps = path.size()
				best_ahead = ahead
	return best


## ATTACK out of reach (decision 699, companions' side): she walks to the
## nearest cell she can strike [param target] from (World.strike_cells:
## beside a body on the grid, as ever; where a free body's centre is in her
## reach; a reach weapon's line), worked out again once its centre has
## moved STRIKE_REPLAN or she has stepped; none to be had, she closes on
## it as before (_approach).
## The seam she mines now (decision 769, companions' side; Jeff: "having
## the companion hold a pick axe could have them automatically mine for
## you so it doesn't feel like work"), null for none. She mines while all
## of these hold: her player has not told her to stop (mining); a tool is
## in her hands (Seam.bites); she keeps close or guards (never while
## holding, pressing or pulling back, nor on an order to wait or rest);
## no hostile within SIGHT_RANGE; her player is up and not under half
## strength; her pack has room for ore, or ore lies at her feet to take;
## and a seam not spent stands within MINE_RANGE of her player (the
## nearest to her, the one she was at kept while it serves).
func _mine_pick() -> Seam:
	var seam := _mine_seam
	_mine_seam = null
	if not mining or not Seam.bites(World.wielded(self)) or not order.is_empty():
		return null
	if stance != Stance.STAY_CLOSE and stance != Stance.GUARD:
		return null
	if not _alive(keeper) or World.is_downed(keeper) or keeper.hp < keeper.max_hp * HP_THRESHOLDS[0] or _hostile_within(SIGHT_RANGE):
		return null
	if not _mine_told and not _mine_at_seam():
		return null
	if not _mine_room():
		if not _mine_full_said and _say(MINE_FULL_LINE, true, false, Weight.NEEDED):
			_mine_full_said = true
			_narrate("Your pack is full of ore: you stop mining.")
		return null
	_mine_full_said = false
	if seam != null and is_instance_valid(seam) and seam.spawned and Seam.ORE in Array(World.ground_at(tile)):
		_mine_seam = seam
		return seam  # Its last sack at her feet, taken up before she goes.
	if seam == null or not is_instance_valid(seam) or not seam.spawned or seam.spent or seam.zone != zone 			or World.distance(seam.tile, keeper.tile) > MINE_RANGE:
		seam = null
		for entity in World.get_entities():
			var each := entity as Seam
			if each == null or not each.spawned or each.spent or each.zone != zone or World.distance(each.tile, keeper.tile) > MINE_RANGE:
				continue
			if seam == null or World.distance(each.tile, tile) < World.distance(seam.tile, tile):
				seam = each
	_mine_seam = seam
	if seam == null:
		_mine_told = false  # "dig" was for the seam there; none left near her player.
		_mine_anchor = World.NO_CELL
	return seam


## 769 amended (10): whether her player is at a seam, for her to mine
## unasked: begun when they dig (struck a seam near them within
## MINE_DUG_TICKS) or have stood MINE_STILL_TICKS on one cell with a seam
## within MINE_RANGE; kept while they stay within MINE_LEAVE of where they
## were then. Walked off, she drops it and follows at once with what she
## carries.
func _mine_at_seam() -> bool:
	if _mine_anchor != World.NO_CELL:
		if World.distance(keeper.tile, _mine_anchor) <= MINE_LEAVE:
			return true
		_mine_anchor = World.NO_CELL
		return false
	var still := World.tick - _keeper_still_since >= MINE_STILL_TICKS
	for entity in World.get_entities():
		var each := entity as Seam
		if each == null or not each.spawned or each.zone != zone or World.distance(each.tile, keeper.tile) > MINE_RANGE:
			continue
		var dug := each.struck_by == keeper and World.tick - each.struck_at <= MINE_DUG_TICKS \
				and World.distance(each.tile, keeper.tile) <= MINE_LEAVE  # At it, not walked on from it.
		if dug or (still and not each.spent):
			_mine_anchor = keeper.tile
			return true
	return false


## Whether she can take a sack of ore (769): ore lying at her feet, or room
## for one in her pack (a stack of sacks not full, or a free slot).
func _mine_room() -> bool:
	if Seam.ORE in Array(World.ground_at(tile)):
		return true
	for slot: int in Items.pack_slots_of(slots):
		if slot < slots.size() and (slots[slot].is_empty() or slots[slot] == Seam.ORE and World.slot_count(self, slot) < Items.stack_of(Seam.ORE)):
			return true
	return false


## A step of her mining (769): a sack of ore at her feet taken up into her
## pack; else a blow at the seam within reach; else a step toward it.
func _mine_step() -> void:
	var at := Array(World.ground_at(tile)).rfind(Seam.ORE)
	if at >= 0 and World.try_pick_up(self, tile, at):
		return
	if _mine_seam == null or not is_instance_valid(_mine_seam):
		current_intent = Intent.FOLLOW
		return
	if World.in_reach(self, _mine_seam):
		World.try_attack(self, _mine_seam)
	else:
		_close_in(_mine_seam)


func _close_in(target: GridEntity) -> void:
	var centre := World.body_centre(target)
	if _strike_plan.get("target") != target or _strike_plan.get("from") != tile \
			or (_strike_plan["centre"] as Vector2).distance_to(centre) > STRIKE_REPLAN:
		_strike_plan = {"target": target, "from": tile, "centre": centre, "cells": World.strike_cells(self, target)}
	var cells: Array[Vector2i] = _strike_plan["cells"]
	if not cells.is_empty() and _step_toward(cells[0], true):
		return
	_approach(target, 0 if World.free_body(target) else 1)


## Walks until within [param reach] of [param target].
func _approach(target: Variant, reach: int) -> void:
	if not _alive(target) or World.distance(tile, target.tile) <= reach:
		return
	# A FOLLOW that cannot get closer just waits; anything else gives up.
	if not _step_toward(target.tile, true) and current_intent != Intent.FOLLOW:
		print("[mind] %s: cannot reach %s; following" % [tag(keeper_id), log_name(target)])
		_unreachable[target.get_instance_id()] = {"until": World.tick + UNREACHABLE_TICKS, "her": tile, "its": target.tile}
		current_intent = Intent.FOLLOW
		intent_target = null


## Whether [param entity] was found out of her reach lately (_approach): she
## does not pick it again for UNREACHABLE_TICKS, or till it or she has moved
## UNREACHABLE_MOVED cells (perf: Wren pathfound to Snagfin seven times a
## second). One next to her is fought all the same (_adjacent_hostile).
func _out_of_reach(entity: GridEntity) -> bool:
	var id := entity.get_instance_id()
	if _let_go.has(id):
		if leashed(entity) and not World.in_reach(self, entity):
			return true  # Let go past her leash (957): not hers while it stays out there.
		_let_go.erase(id)
	if not _unreachable.has(id):
		return false
	var entry: Dictionary = _unreachable[id]
	if World.tick < int(entry["until"]) and World.distance(tile, entry["her"]) < UNREACHABLE_MOVED 			and World.distance(entity.tile, entry["its"]) < UNREACHABLE_MOVED:
		return true
	_unreachable.erase(id)
	return false


## Her untold want, told only by a line said (803 amended (12)): her voice's
## own line to the quiet moment that asked it ("said"), else, when her voice
## gave none (silent, dropped, no answer: a timeout too), her plain line
## (want_says). Held back (a fight, no one to hear, not asked), it stays
## untold for her next quiet moment.
func _want_answered(outcome: String) -> void:
	if want_told or want_words.is_empty():
		return
	if outcome == "said":
		want_told = true
	elif outcome in ["silent", "dropped", "no answer"]:
		_tell_want_plainly("her voice gave none (%s)" % outcome)


## Her first words to a new player (decision 929): FIRST_WORDS with where
## they stand, then her untold want in her plain words, held by 917's floor
## FLOOR_TICKS after it (NEEDED, never dropped as idle). Fixed lines, her
## model's or not; a "quiet" row in the mind log for each. Greeted before the
## line goes out (929 amended (2)): _say emits said, and Main._on_companion_said
## drops the record's "greeted" only while first_words is false; set after, it
## was never dropped on her first words, and every respawn (each change of
## level) greeted again until some other line of hers went out.
func _say_first_words() -> void:
	var line := FIRST_WORDS % here_name()
	first_words = false
	if not _say(line, true, false, Weight.NEEDED):
		first_words = true  # Not said (downed, a fight's hush): still to come.
		return
	_log({"kind": "quiet", "companion": _name_of(self), "trigger": QUIET_TRIGGER + ": first words", "outcome": "plain line",
		"say": line, "note": "her player new to her"})
	if first_steps != null and FirstSteps.on() and first_steps.chain_running():
		first_steps.first_words_tick = World.tick  # 945: her chain's first step comes next; its pond step carries her wish.
		return
	if want_told or want_words.is_empty() or want_line().is_empty() or not want_answerable():
		return  # Nothing to tell, or held where no yes could be taken up (929): untold for later.
	var wish := want_line()
	if _say(wish, true, false, Weight.NEEDED, func() -> bool: return want_line() == wish):
		want_told = true
		_log({"kind": "quiet", "companion": _name_of(self), "trigger": QUIET_TRIGGER + ": want", "outcome": "plain line",
			"say": wish, "note": "after her first words"})


## Where she and her player stand, as every screen names it (Level.where_name,
## decision 665 amended): the room holding her player ("Umbrage"), else the
## level's name, its leading "The" lowered mid-line ("the Wilds"). Inside a
## town's building, the town (town_of_building; the coordinator's ruling: a
## newcomer learns which town they are in, and a bare room label, "Forge",
## is never said). From what know_level kept (where_in): no level read in a turn (945 amended (2),
## perf's find on main: here_name read the level from disk each call, 343 ms at her first words).
func here_name() -> String:
	var at: Vector2i = keeper.tile if _alive(keeper) else tile
	return _here_mid(where_in(zone, at))


## The town a building's level stands in, by every screen's name for it: its
## "town" place ("wilds/store") looked up in the level outside, and the name
## Level.where_name gives that place's cell ("Umbrage"); "" for a level that
## is no town's building.
static func town_of_building(level: Dictionary) -> String:
	var id := str(level.get("town", ""))
	var cut := id.find("/")
	if cut <= 0 or not Level.exists(id.left(cut)):
		return ""
	var outside := Level.load_level(id.left(cut))
	var places: Dictionary = outside.get("places", {})
	var place: Variant = places.get(id.substr(cut + 1), places.get(id))
	if not place is Dictionary or not place.get("cell") is Vector2i:
		return ""
	return Level.where_name(outside, place["cell"])


## Her untold want in her plain words; told once said, a "quiet" row in the
## mind log with [param why] (playtest's wanttold found no row for it): not a
## "voice" row, so her voice's counts and quiet backoff are untouched.
func _tell_want_plainly(why: String) -> bool:
	var line := want_line()
	if line.is_empty() or not want_answerable() or not _say(line, true, false, Weight.IDLE):
		return false
	want_told = true
	_log({"kind": "quiet", "companion": _name_of(self), "trigger": QUIET_TRIGGER + ": want", "outcome": "plain line",
		"say": line, "note": why})
	return true


## Her glad word on a want just met (803 amended (15), (16)), each tick
## outside her quiet moments' pacing (the first-steps chain, gap_s, backoff,
## talk_m and per_hour hold it not): due from want_glad_at, said at the first
## tick she may speak at all (calm, her player up and in hearing, 917's floor
## clear, his last word GLAD_AFTER_HIM_S behind, no errand, no ask of hers
## out: the box's mind is one queue), her first words first while they are
## due with it inside GLAD_SOON_S; not said by GLAD_LET_GO_S, let go. A mind
## with no voice of its own says her fixed line (glad_says); a voiced mind is
## asked of it once, in its own words, and says the fixed line only when that
## ask comes back silent or failed (the coordinator's, as her untold want's,
## 803 amended (12)). Never moves her next quiet moment beyond the floor.
## Let go with her voice's answer still out, that answer is dropped when it
## comes (_take_result), never said late, nor her fixed line in its place.
func _tend_glad() -> void:
	if want_glad_key.is_empty() or (want_glad.is_empty() and want_glad_says.is_empty()):
		return
	var age := World.steps - want_glad_at if want_glad_at >= 0 else 0
	if age > GLAD_LET_GO_S * World.TICK_RATE:
		var out := _glad_asked and not _glad_fallback
		if out:
			_glad_stale_serial = _glad_serial  # Her voice's answer, still out, dropped when it comes.
		_log({"kind": "quiet", "companion": _name_of(self), "trigger": QUIET_TRIGGER + ": glad", "outcome": "let go",
			"note": "not said within %d s of the want met%s" % [GLAD_LET_GO_S, "; her voice's answer, still out, dropped when it comes" if out else ""]})
		_glad_done()
		return
	if mind == null or not _alive(keeper) or World.is_downed(keeper) or quiet():
		return
	if first_words and greets and age < GLAD_SOON_S * World.TICK_RATE:
		return  # Her first words first, then her thanks.
	if not _held_line.is_empty() or World.tick - _fight_ended_tick < SETTLE_TICKS or _hostile_within(SIGHT_RANGE) \
			or not heard_by_anyone() or _on_errand() or current_intent in [Intent.REST, Intent.SLEEP] \
			or World.tick - _last_speech_tick < FLOOR_TICKS or World.tick - _keeper_spoke_tick < GLAD_AFTER_HIM_S * World.TICK_RATE \
			or mind.busy("voice") or not _pending_voice.is_empty():
		return
	var voiced := quiet_minds.any(func(prefix: String) -> bool: return mind.kind.begins_with(prefix))
	if voiced and not _glad_asked:
		_glad_asked = true
		var words := want_glad
		want_glad = ""  # Asked once, never again.
		var next_was := _quiet_next_tick
		_quiet_focus = focus_text({"key": "glad", "words": words + "."})
		_ask_voice(GLAD_TRIGGER, "", true)
		_quiet_focus = ""
		_quiet_next_tick = maxi(next_was, World.tick + FLOOR_TICKS)
		return
	if voiced and not _glad_fallback:
		return  # Her voice's answer to come (_log): said, done; silent or failed, the fixed line owed.
	_tell_glad_plainly("a mind with no voice of its own" if not voiced else "her voice gave none")


## Her untold want, newly opened, told as it opens (803 amended (18); the
## coordinator's TASK 68: in the runs her ore ask came 2.4 to 11.7 minutes
## after the want opened, riding her quiet moments' wait). Each tick outside
## a fight, once a want: her next quiet moment brought forward, so counted
## in _quiet_ticks (per_hour full, it waits) and the one after it set by
## gap_s x backoff x talk_m, never more lines an hour than before. Held,
## the clock stopped, by the long holds not hers to hurry: her first-steps
## chain (its pond step carries her wish), her first words due (they carry
## it), her thanks for the last want owed (those first); WANT_LET_GO_S counts
## from the first step free of them. Held, the clock running, by the short
## ones: a fight, his word or others' talk near her under WANT_AFTER_HIM_S,
## and her quiet moments' own guards (calm, settled, him up and in hearing,
## 917's floor, no errand, rest or watch, no ask of hers out, no offer of
## hers standing (her player's yes arms on her last line), a yes to it to be
## had here, 929). A quiet moment of hers that takes it up ends this too. A mind with no voice of its own (or a want told
## plainly, 835) says her plain line; a voiced mind is asked once, by her
## quiet moment's own want ask, so _want_answered's plain line follows a
## silent, dropped or failed answer as before. Not told by the let-go: let
## go, logged, left untold for her quiet moments.
func _tend_want_told() -> void:
	if want_open_at < 0:
		return
	if want_told or want_words.is_empty() or want_line().is_empty():
		want_open_at = -1  # Told otherwise (her first words, a quiet moment), or none to tell.
		return
	if (first_steps != null and FirstSteps.on() and first_steps.chain_running()) or (first_words and greets) \
			or (not want_glad_key.is_empty() and not (want_glad.is_empty() and want_glad_says.is_empty())):
		return  # Not hers to hurry: the clock waits.
	if _want_free_at < 0:
		_want_free_at = World.steps
	if World.steps - _want_free_at > WANT_LET_GO_S * World.TICK_RATE:
		want_open_at = -1
		_log({"kind": "quiet", "companion": _name_of(self), "trigger": QUIET_TRIGGER + ": want", "outcome": "let go",
			"note": "not told within %d s of being free to be; left to her quiet moments" % WANT_LET_GO_S})
		return
	if mind == null or not _alive(keeper) or World.is_downed(keeper) or quiet():
		return
	var after := WANT_AFTER_HIM_S * World.TICK_RATE
	if not _held_line.is_empty() or World.tick - _fight_ended_tick < SETTLE_TICKS or _hostile_within(SIGHT_RANGE) \
			or not heard_by_anyone() or _on_errand() or current_intent in [Intent.REST, Intent.SLEEP] or order in ["rest", "watch"] \
			or (speech_floor and not _idle_ok()) or World.tick - _last_speech_tick < maxi(FLOOR_TICKS, SPEECH_INTERVAL_TICKS) \
			or World.tick - _keeper_spoke_tick < after or World.tick - _others_spoke_tick() < after \
			or mind.busy("voice") or not _pending_voice.is_empty() \
			or (first_steps != null and not first_steps.offer.is_empty()):
		return  # An offer of hers standing too: her player's yes is armed by her last line (a dig offer's Y).
	var hour := 3600 * World.TICK_RATE
	_quiet_ticks = _quiet_ticks.filter(func(at: int) -> bool: return World.tick - at < hour)
	if _quiet_ticks.size() >= int(quiet_rules().get("per_hour", 12)):
		return  # Her hour's quiet moments spent: it waits, as her quiet moments do.
	# A yes to it to be had here (929), asked last and every 30 s, as her quiet moment asks it: it may say a
	# line of its own (the ore's stall shut for the night, _ore_wish_ready's morning line, once an opening).
	if World.tick < _want_look_tick:
		return
	if not want_answerable():
		_want_look_tick = World.tick + 30 * World.TICK_RATE
		return
	var voiced := quiet_minds.any(func(prefix: String) -> bool: return mind.kind.begins_with(prefix))
	want_open_at = -1  # Once a want.
	_quiet_ticks.append(World.tick)
	_quiet_next_tick = maxi(_quiet_next_tick, World.tick + int(_quiet_gap("gap_s") * _quiet_backoff * talk_m()))
	if not voiced or want_plain:
		_tell_want_plainly("told as it opened (803 amended (18))" if voiced else "a mind with no voice of its own, told as it opened")
		return
	_quiet_last_focus = "want"
	_reply_quiet = {"tick": World.tick, "cell": World.NO_CELL, "likes": false}
	_quiet_focus = focus_text({"key": "want", "words": want_words + "."})
	_ask_voice(QUIET_TRIGGER + ": want")
	_quiet_focus = ""


## Her glad word done with (said, asked and answered, or let go); Main's
## record drops it (_keep_want_glad).
func _glad_done() -> void:
	want_glad = ""
	want_glad_says = ""
	_glad_asked = false
	_glad_fallback = false


## Her voice's answer to her glad ask (803 amended (16)): said, done; any
## other outcome (silent, dropped, no answer, not asked), her fixed line owed.
func _glad_answered(outcome: String) -> void:
	if outcome == "said":
		_glad_done()
	else:
		_glad_fallback = true


## Her fixed glad line said plainly (803 amended (15), (16)): logged "quiet
## moment: glad", then her glad words done with; her next quiet moment put
## off no further than the floor.
func _tell_glad_plainly(why: String) -> bool:
	var line := want_glad_says
	var next_was := _quiet_next_tick
	if line.is_empty():
		_glad_done()
		return false
	if not _say(line, true, false, Weight.NEEDED):
		return false
	_quiet_next_tick = maxi(next_was, World.tick + FLOOR_TICKS)
	_glad_done()
	_log({"kind": "quiet", "companion": _name_of(self), "trigger": QUIET_TRIGGER + ": glad", "outcome": "plain line",
		"say": line, "note": why})
	return true


## Her open want's plain words now (835): by the pick between them when its
## template gives a line for each (want_says_by: a pick of her own, "hers";
## only her player's, "his"; none, "none"), else want_says.
func want_line() -> String:
	if want_says_by.is_empty():
		return want_says
	return str(want_says_by.get(pick_state(), want_says))


## The pick between her and her player (835): "hers" when she carries one,
## "his" when only her player does, "none" for neither.
func pick_state() -> String:
	if has_pick(self):
		return "hers"
	return "his" if _alive(keeper) and has_pick(keeper) else "none"


## Whether [param body] carries a pick (Seam.bites: an item tagged "dig"),
## in its hands or its pack.
static func has_pick(body: GridEntity) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	for item: String in body.slots:
		if Seam.bites(item):
			return true
	return false


## [param entry] in the mind log, with her stance and how far her player is
## as it is written.
func _log(entry: Dictionary) -> void:
	var answered := ""
	if entry.get("kind") == "voice":
		_count_voice(entry)
		if str(entry.get("trigger", "")) == QUIET_TRIGGER + ": want" and entry.has("outcome"):
			answered = str(entry["outcome"])
		if str(entry.get("trigger", "")) == GLAD_TRIGGER and entry.has("outcome") and _glad_asked and not entry.get("late", false):
			_glad_answered(str(entry["outcome"]))
		if str(entry.get("trigger", "")).begins_with(QUIET_TRIGGER) and entry.has("outcome") and entry["outcome"] != "not asked":
			# Let pass ("..."), the next waits longer, up to max_gap_s; said, as before.
			var widest := maxi(int(float(quiet_rules().get("max_gap_s", 600)) * World.TICK_RATE / float(_quiet_gap_mid())), 1)
			_quiet_backoff = 1 if entry["outcome"] == "said" else mini(_quiet_backoff * 2, widest)
	entry["stance_now"] = stance_name()
	entry["keeper_distance"] = World.distance(tile, keeper.tile) if _alive(keeper) else -1
	keeper_name()  # Refreshes keeper_label from a live keeper.
	MindLog.record(entry, keeper_label)  # Her player's name kept out (781).
	if not answered.is_empty():
		_want_answered(answered)  # After its row: a plain line's own row follows it (891).


## Decision 803: a voice entry counted for the journal's "[voice]" line by
## outcome (said, silent, filtered: dropped or asked again, no answer of
## which timeout, held tongue, not asked), with its latency and prompt
## tokens when the model was asked. Counts only: no words, no names.
func _count_voice(entry: Dictionary) -> void:
	var outcome := str(entry.get("outcome", ""))
	var key: String = {"said": "said", "silent": "silent", "dropped": "filtered", "asked again": "asked again",
			"no answer": "no answer", "held tongue": "held tongue", "not asked": "not asked"}.get(outcome, "other")
	voice_counts[key] = int(voice_counts.get(key, 0)) + 1
	if outcome == "no answer" and "timed out" in str(entry.get("note", "")):
		voice_counts["timeout"] = int(voice_counts.get("timeout", 0)) + 1
	if outcome in ["said", "silent", "dropped", "asked again", "no answer"]:
		voice_latencies.append(int(entry.get("latency_ms", 0)))
		if entry.has("prompt_tokens"):
			voice_prompt_tokens.append(int(entry["prompt_tokens"]))


## The "[voice]" line's talk part since the last (803 amended (5)), counts
## only, "" with none: "; talk: answered 3 of 5 (said 2, did 1), unanswered
## 2, gap x median 0.85, range 0.70-1.20, set less 0 more 1". Counts start again.
static func talk_report() -> String:
	if talk_counts.is_empty() and talk_moves.is_empty():
		return ""
	var answered := int(talk_counts.get("answered", 0))
	var unanswered := int(talk_counts.get("unanswered", 0))
	var part := "; talk: answered %d of %d (said %d, did %d), unanswered %d" % [answered, answered + unanswered,
		int(talk_counts.get("said", 0)), int(talk_counts.get("did", 0)), unanswered]
	if not talk_moves.is_empty():
		var sorted := talk_moves.duplicate()
		sorted.sort()
		part += ", gap x median %.2f, range %.2f-%.2f" % [sorted[sorted.size() / 2], sorted[0], sorted[-1]]
	part += ", set less %d more %d" % [int(talk_counts.get("less", 0)), int(talk_counts.get("more", 0))]
	talk_counts.clear()
	talk_moves.clear()
	return part


## The journal's "[voice]" line for the counts since the last (decision
## 803), "" when there were none; the counts start again. Every companion's
## together: "[voice] 10 min: said 4, silent 1, filtered 2, ...; latency
## median 1830 ms, worst 4100; prompt tokens median 2900, worst 3600 of 8192".
static func voice_report(minutes: int) -> String:
	if voice_counts.is_empty():
		return ""
	var parts: Array[String] = []
	for key: String in ["said", "silent", "filtered", "asked again", "no answer", "timeout", "held tongue", "not asked", "fixed", "other"]:
		if voice_counts.has(key):
			parts.append("%s %d" % [key, voice_counts[key]])
	var line := "[voice] %d min: %s" % [minutes, ", ".join(parts)]
	if not voice_latencies.is_empty():
		line += "; latency median %d ms, worst %d" % [_median(voice_latencies), voice_latencies.max()]
	if not voice_prompt_tokens.is_empty():
		line += "; prompt tokens median %d, worst %d of %d" % [_median(voice_prompt_tokens), voice_prompt_tokens.max(), OllamaMind.NUM_CTX]
	line += talk_report()
	line += notice_report()
	if voice_counts.has("question"):
		# Her player's direct questions, and those she left unanswered (803
		# amended (9)'s fix; the coordinator's count, for the follow-up).
		line += "; questions asked %d, unanswered %d" % [voice_counts["question"], int(voice_counts.get("question unanswered", 0))]
	voice_counts.clear()
	voice_latencies.clear()
	voice_prompt_tokens.clear()
	return line


static func _median(values: Array[int]) -> int:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


## FOLLOW: still while her player is within FOLLOW_START - 1 cells; once
## they are FOLLOW_START away she sets off for their heel (Heel, decision 485), the path
## found afresh every step (they keep moving), and, once they stand, stops
## there or within FOLLOW_STOP of them and not ahead (decision 381: she had
## closed to 1 in front of him and been walked into). Not logged: hands,
## every step.
func _follow() -> void:
	if not _alive(keeper):
		_catching_up = false
		return
	var distance := World.distance(tile, keeper.tile)
	# Her player stalking: she keeps still till they are farther off, and
	# closes less (decision 332), so fewer of her steps reach the animal.
	# Only while they stand or creep (task 4): walking on, they are not keeping
	# still for it, and the band was a stand then an unpaced run behind them
	# on a road with a rabbit in sight (the probe's (219,201); not the ground).
	# Her voice still hears they stalk it (stalking()).
	var quiet := stalking() != null and not Heel.walking_on(keeper)
	if distance >=(STALK_START if quiet else heel.start) and not _catching_up:
		_catching_up = true
	if quiet:
		if _catching_up and distance <= STALK_CLOSE:
			_catching_up = false
		if _catching_up:
			_approach(keeper, STALK_CLOSE)
		return
	if not heel.keeps_ways:
		heel.keeps_ways = true  # Her player's way kept clear, but in a fight (972).
		heel.fighting = fight_roused
	heel.follow(self, keeper)


## The cells either side of each door: a door's inside cell and the one
## outside it, where she never stops of her own accord (decision 391, Jeff:
## "companions tend to stand in doorways"; holding one is a tactic,
## _door_to_hold).
static func door_cells() -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for door: Door in World.get_doors():
		for cell in Terrain.edge_cells(door.key):
			out[cell] = true
	return out


## The inside of the building [param cell] is in (Rect2i() for none).
static func _inside_of(cell: Vector2i) -> Rect2i:
	var building := building_at(cell)
	return Rect2i() if building.is_empty() else building["rect"]


## The free walkable cell of [param cells] (a building's, Level.building_cells)
## nearest the middle of the box round them (the nearest of them when none
## is free): of an L-shaped building's own cells, never the box's empty
## corner (391 amended, buildings' 488).
static func _middle_of(cells: Array[Vector2i]) -> Vector2i:
	if cells.is_empty():
		return NONE
	var low := cells[0]
	var high := cells[0]
	for cell in cells:
		low = low.min(cell)
		high = high.max(cell)
	var middle := low + (high - low + Vector2i.ONE) / 2
	var best := middle
	var best_key := 1 << 30
	for cell in cells:
		# A free cell first; none free, the building's own nearest the middle.
		var key := (0 if World.is_walkable(cell) and World.is_free(cell) else 1 << 20) + World.distance(cell, middle)
		if key < best_key:
			best = cell
			best_key = key
	return best


## The door she holds in a fight (decision 391, Jeff: "doorway plugging a
## battle strategy not a routine"): with her player inside a building and a
## hostile outside it that she sees or hears (within GUARD_RANGE of her)
## within GUARD_RANGE of one of its doors, or in sight going for either of
## them, that door's inside cell, the one nearest the hostile; NONE
## otherwise. Once the fight is over it is NONE again, and she steps off.
func _door_to_hold() -> Vector2i:
	if not _alive(keeper):
		return NONE
	var inside := _inside_of(keeper.tile)
	if inside.size == Vector2i.ZERO:
		return NONE
	var best := NONE
	var best_distance := 1 << 20
	for door: Door in World.get_doors():
		var sides := Terrain.edge_cells(door.key)
		if inside.has_point(sides[0]) == inside.has_point(sides[1]):
			continue
		var within: Vector2i = sides[0] if inside.has_point(sides[0]) else sides[1]
		var outside: Vector2i = sides[1] if within == sides[0] else sides[0]
		for entity in World.get_entities():
			var monster := entity as Monster
			if monster == null or not _hostile(monster) or inside.has_point(monster.tile) \
					or not (senses.sees(monster) or World.distance(tile, monster.tile) <= GUARD_RANGE):
				continue
			var distance := World.distance(monster.tile, outside)
			var after_us := monster.target != null and (monster.target == self or monster.target == keeper)
			if (distance <= GUARD_RANGE or after_us and distance <= SIGHT_RANGE) and distance < best_distance:
				best = within
				best_distance = distance
	return best


## How far [param offset] lies along [param facing] (a dot product).
static func _ahead_of(offset: Vector2i, facing: Vector2i) -> int:
	return Heel.ahead_of(offset, facing)


## One step toward [param goal] (Heel.step): never into a cell her player
## is walking into (678, companions' side), save leaping clear of a blow.
## False if there is no way there.
func _step_toward(goal: Vector2i, occupied_goal_ok: bool) -> bool:
	return Heel.step(self, goal, occupied_goal_ok, keeper if current_intent != Intent.DODGE else null)


# --- Errands: what she does when asked ------------------------------------------

## What ails someone, in words (GridEntity.ailments' kinds).
const AILING := {"bleed": "bleeding", "burn": "burning"}


## What she can do here and now, nearest first, at most ACTIONS_MAX: each
## {verb ("open", "close", "open_chest", "fetch", "give", "bandage", "look",
## and decision 391's "look_inside", "make_way", "hold_door"), words
## (for her voice: "open the closed door, a few paces to the south"), at,
## and its door, chest, item or cell}. Only what she sees: a door not
## broken, a chest, and, with her player in sight (the only one she may
## hand things to: World.reaches), each thing in a chest to bring them and
## each thing she carries to give them; with a bandaging kit, out of
## combat, to bandage herself or her player in sight, if hurt and not
## being bandaged or mending (World.try_bandage, decision 320); and the
## nearest walkable cells she
## cannot see within her sight's range, one a compass point, LOOKS_OFFERED
## of them. A bandage for someone bleeding comes first, before anything
## nearer (decision 320 amended); then holding a door in a fight, or else
## stepping out of her player's way when next to them or in a doorway; and
## inside a building, a look round it (decision 391).
func can_do() -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	for door: Door in World.get_doors():
		if door.is_broken():
			continue
		var sides := Terrain.edge_cells(door.key)
		var near: Vector2i = sides[0] if _nearer(sides[0], sides[1]) else sides[1]
		if World.distance(tile, near) <= PERCEPTION_RANGE and (_sees(sides[0]) or _sees(sides[1])):
			var verb := "close" if door.is_open() else "open"
			if verb == "open" and not World.may_open(self, door):
				continue  # Locked, and she has no key.
			actions.append({"verb": verb, "door": door, "at": near, "words": "%s the %s door, %s" % [
				verb, "open" if door.is_open() else "closed", _paces_toward(Vector2(sides[0] + sides[1]) / 2.0)]})
	# Things go to her own player only (World.reaches), whom she must see.
	var to_them := _alive(keeper) and World.distance(tile, keeper.tile) <= PERCEPTION_RANGE and senses.sees(keeper)
	for entity in World.get_entities():
		# A chest drawn (734 amended (7)), never a shop's counter (TASK 74: it keeps nothing; a press on it is its keeper's).
		if entity is Chest and entity.spawned and chest_kind(entity) == "chest" and World.distance(tile, entity.tile) <= PERCEPTION_RANGE and _sees(entity.tile):
			var where := _paces_toward(Vector2(entity.tile))
			actions.append({"verb": "open_chest", "chest": entity, "at": entity.tile,
				"words": "open the chest %s and see what is in it" % where})
			var fetched: Dictionary[String, bool] = {}
			for id: String in entity.slots:
				if to_them and not id.is_empty() and not fetched.has(id):
					fetched[id] = true
					actions.append({"verb": "fetch", "item": id, "chest": entity, "at": entity.tile,
						"words": "bring %s the %s from the chest %s" % [keeper_name(), Items.name_of(id), where]})
	if to_them:
		var given: Dictionary[String, bool] = {}
		for id: String in slots:
			if not id.is_empty() and not given.has(id) and Items.def(id).get("use") != "bandage" and not is_remedy(id):
				given[id] = true
				actions.append({"verb": "give", "item": id, "at": keeper.tile,
					"words": "give %s your %s" % [keeper_name(), Items.name_of(id)]})
	if World.bandage_kit(self) >= 0 and World.calm(self):
		for patient: GridEntity in [self, keeper if to_them else null]:
			if patient != null and patient.hp < patient.max_hp and patient.mending == 0 and World.calm(patient):
				actions.append({"verb": "bandage", "patient": patient, "at": patient.tile,
					"words": "bandage your own wounds" if patient == self else "bandage %s's wounds" % keeper_name()})
	# Inside a building: a look round all of it (decision 391).
	var building := building_at(tile)
	if not building.is_empty():
		var middle := _middle_of(Level.building_cells(building))
		actions.append({"verb": "look_inside", "building": building, "cell": middle, "at": middle,
			"words": "look round inside %s and see what is there" % building_short(building)})
	actions.sort_custom(_nearer_found)
	# Getting out of her player's way, and holding a door in a fight, come
	# before anything nearer (decision 391).
	var door := _door_to_hold()
	if door != NONE:
		actions.push_front({"verb": "hold_door", "cell": door, "at": door,
			"words": "hold the door of %s against what is coming" % building_short(building_at(door))})
	if _alive(keeper) and (World.distance(tile, keeper.tile) == 1 or door_cells().has(tile)) and door == NONE:
		actions.push_front({"verb": "make_way", "cell": tile, "at": tile, "words": "step out of %s's way" % keeper_name()})
	# Bleeding: the bandage first, before anything nearer.
	var stanch := actions.filter(func(each: Dictionary) -> bool: return each["verb"] == "bandage" and each["patient"].ailments.has("bleed"))
	if not stanch.is_empty():
		actions.assign(actions.filter(func(each: Dictionary) -> bool: return each not in stanch))
		for each: Dictionary in stanch:
			actions.push_front(each)
	# A search for secrets (608 amended): near a hidden niche it keeps a
	# place of its own; a plain search about takes one of the looks'.
	var search := _search_here()
	var pointer := search.has("found")
	actions.resize(mini(actions.size(), ACTIONS_MAX - LOOKS_OFFERED - (1 if pointer else 0)))
	if not search.is_empty():
		actions.append(search)
	var looks := LOOKS_OFFERED - (1 if not search.is_empty() and not pointer else 0)
	var ways: Dictionary[int, bool] = {}
	for cell in _cells_within(SIGHT_RANGE):
		if ways.size() >= looks:
			break
		if cell == tile or not World.is_walkable(cell) or _sees(cell):
			continue
		var way := World.bearing_index(Vector2(cell - tile))
		if ways.has(way):
			continue
		ways[way] = true
		var why := "too dark to see" if World.has_line_of_sight(tile, cell) else "out of your sight"
		actions.append({"verb": "look", "cell": cell, "at": cell,
			"words": "go and look %s, where it is %s, and come back" % [_paces_toward(Vector2(cell)), why]})
	return actions


## A search of the room for secrets (608 amended, companions' side; Jeff:
## "asking companion to search the room for secrets they may walk over to
## an area"), out of a fight: with a hidden niche not yet found
## (World.niche_edges "hidden", its door shut and locked) within
## SEARCH_RANGE and its floor cell in her sight, to a free cell within
## SEARCH_NEAR of that cell, never onto it (a pointer, not the opening);
## else a few paces about, to a cell she sees. {} in a fight or with nowhere
## to go.
func _search_here() -> Dictionary:
	if not World.calm(self):
		return {}
	for key: Vector3i in World.niche_edges:
		if World.niche_edges[key] != "hidden":
			continue
		var door := World.door_on(key)
		if door == null or door.is_open() or door.lock.is_empty():
			continue  # Found already.
		var floor_cell := _niche_floor(key)
		if World.distance(tile, floor_cell) > SEARCH_RANGE or not _sees(floor_cell):
			continue
		var best := NONE
		for cell in _cells_within(SEARCH_RANGE + SEARCH_NEAR):
			if cell == floor_cell or World.distance(cell, floor_cell) > SEARCH_NEAR or not World.is_walkable(cell) \
					or (cell != tile and not World.is_free(cell)):
				continue
			if best == NONE or World.distance(tile, cell) < World.distance(tile, best):
				best = cell
		if best != NONE:
			return {"verb": "search", "cell": best, "at": best, "found": key, "words": "search about here for anything hidden"}
	for cell in _cells_within(SEARCH_WANDER):
		if World.distance(tile, cell) == SEARCH_WANDER and World.is_walkable(cell) and World.is_free(cell) and _sees(cell):
			return {"verb": "search", "cell": cell, "at": cell, "words": "search about here for anything hidden"}
	return {}


## The hall's floor cell before hidden niche edge [param key].
static func _niche_floor(key: Vector3i) -> Vector2i:
	var sides := Terrain.edge_cells(key)
	return sides[0] if World.is_walkable(sides[0]) else sides[1]


## The errands (can_do's verbs) a sentence, lower case, speaks of doing.
static func _errand_verbs(text: String) -> Array[String]:
	var has := func(pattern: String) -> bool: return RegEx.create_from_string(pattern).search(text) != null
	var chest: bool = has.call("\\b(chests?|trunk)\\b")
	var door: bool = has.call("\\bdoors?\\b")
	var verbs: Array[String] = []
	if chest and has.call("\\b(open|check|search|look|see|peek)"):
		verbs.append("open_chest")
	if door and has.call("\\bopen"):
		verbs.append("open")
	if door and has.call("\\b(close|shut)"):
		verbs.append("close")
	# A building named: a look round inside it (decision 391), not a look off somewhere.
	var building: bool = has.call("\\b(hut|house|shed|temple|forge|kitchen|store|building|room|inside|in here)\\b")
	# Secrets: a search for anything hidden (608 amended), not a look round.
	var secret: bool = not chest and has.call("\\b(secrets?|hidden|concealed|passages?|drafts?|draughts?)\\b") \
			and has.call("\\b(search|look|check|find|feel|seek|hunt)")
	if secret:
		verbs.append("search")
	elif not chest and building and has.call("\\b(look|check|search|see|peek|loot)"):
		verbs.append("look_inside")
	elif not chest and not door and has.call("\\b(look|check|scout|see|peek)") \
			and has.call(COMPASS_WORD + "|\\b(dark|there|ahead|around|corner)\\b"):
		verbs.append("look")
	if has.call("\\b(step|move|stand)\\b[^.]*\\b(aside|over|out of (the|your|his|her|their) way|out of the door\\w*|clear)\\b|\\b(make way|get out of (the|your|his|her|their) way)\\b"):
		verbs.append("make_way")
	if door and has.call("\\b(hold|guard|block|keep)\\b"):
		verbs.append("hold_door")
	# Handing over and fetching: only of a thing named (or the chest), so
	# "I'll get them" or "I'll take the imps" is no errand.
	var thing := _item_words("").search(text) != null
	var handing: bool = has.call("\\b(give|hand|pass)")
	if thing and not chest and handing:
		verbs.append("give")
	if not handing and has.call("\\b(bandag|patch\\w* (you|me|myself|yourself|us) up|dress\\w* (your|my|the|those|these) wound|see to (your|my) wound)"):
		verbs.append("bandage")
	if (thing or chest) and not door and has.call("\\b(bring|fetch|get|grab|take)"):
		verbs.append("fetch")
	return verbs


## _item_words' patterns, by item id ("" for any), compiled once.
static var _item_patterns: Dictionary[String, RegEx] = {}


## The words that name item [param id] in a sentence (the starts of the
## words of its name and short name: "bandag", "kit"), or of any item for
## "".
static func _item_words(id: String) -> RegEx:
	if not _item_patterns.has(id):
		var stems: Array[String] = []
		for each: String in ([id] if not id.is_empty() else Items.ids()):
			for word in (Items.name_of(each) + " " + Items.short_of(each)).to_lower().split(" ", false):
				if word.length() >= 3 and word not in ["of", "the", "and"] and word.left(6) not in stems:
					stems.append(word.left(6))
		_item_patterns[id] = RegEx.create_from_string("\\b(%s)" % "|".join(stems) if not stems.is_empty() else "^\\b$")
	return _item_patterns[id]


## [param line] without the sentences that promise one of her errands but
## do not name exactly one thing of [param offered] (or, with [param chosen]
## from [DO: n], that one); {line, chosen: what a promise named, or -1,
## dropped: the sentences left out}.
func _promises(line: String, offered: Array, chosen: int) -> Dictionary:
	var promise := RegEx.create_from_string(PROMISE)
	var compass := RegEx.create_from_string(COMPASS_WORD)
	var kept: Array[String] = []
	var dropped: Array[String] = []
	var named := -1
	for sentence in _sentences(line):
		var text := sentence.to_lower().replace("’", "'")
		var verbs := _errand_verbs(text) if promise.search(text) != null else ([] as Array[String])
		if verbs.is_empty():
			kept.append(sentence)  # No promise, or roleplay: nothing she could do.
			continue
		var way := compass.search(text)
		var matching: Array[int] = []
		for i in offered.size():
			var said_way := compass.search(str(offered[i]["words"]))
			if offered[i]["verb"] in verbs and (way == null or said_way != null and said_way.get_string() == way.get_string()):
				matching.append(i)
		# A thing named narrows it to that thing.
		var named_thing := matching.filter(func(i: int) -> bool:
			return offered[i].has("item") and _item_words(offered[i]["item"]).search(text) != null)
		if not named_thing.is_empty():
			matching.assign(named_thing)
		# Bandaging: herself when she speaks of herself, else her player.
		var bandaging := matching.filter(func(i: int) -> bool: return offered[i]["verb"] == "bandage")
		if bandaging.size() > 1:
			var own := RegEx.create_from_string("\\b(myself|my own|my wounds?|me up)\\b").search(text) != null
			matching.assign(bandaging.filter(func(i: int) -> bool: return (offered[i]["patient"] == self) == own))
		if chosen >= 0 and chosen in matching or chosen == -1 and matching.size() == 1:
			kept.append(sentence)
			if chosen == -1 and named == -1:
				named = matching[0]
		else:
			dropped.append(sentence)
	return {"line": " ".join(kept), "chosen": named, "dropped": " ".join(dropped)}


func _start_errand(action: Dictionary, serial: int) -> void:
	# Out of the way, and holding a door: the hands at once, no errand kept.
	match str(action["verb"]):
		"make_way":
			step_aside(keeper.facing if _alive(keeper) else facing)
			_log({"kind": "errand", "companion": _name_of(self), "mind": "hands", "trigger": action["words"], "outcome": "done",
				"note": "to %s" % _yield_tile})
			return
		"hold_door":
			_door_asked = true
			_log({"kind": "errand", "companion": _name_of(self), "mind": "hands", "trigger": action["words"], "outcome": "set off"})
			return
	errand = action.duplicate()
	_errand_no_way.clear()
	errand["phase"] = "going"
	errand["serial"] = serial
	errand["until"] = World.tick + ERRAND_TICKS
	_log({"kind": "errand", "companion": _name_of(self), "mind": "hands", "trigger": errand["words"], "outcome": "set off"})


## Her player asked something else of her (ask [param serial]): an errand
## from an older ask is called off.
func _called_off(serial: int) -> void:
	if not errand.is_empty() and serial > int(errand["serial"]):
		_end_errand("%s asked something else of you" % keeper_name(), false)


## Whether she goes on with her errand: none, a monster she sees within
## ERRAND_BREAK, or out of time, and it ends.
func _on_errand() -> bool:
	if errand.is_empty():
		return false
	if World.tick > int(errand["until"]):
		_end_errand("it was taking too long", false)
		return false
	for entity in World.get_entities():
		if _hostile(entity) and World.distance(tile, entity.tile) <= ERRAND_BREAK and senses.sees(entity):
			if str(errand.get("verb", "")) == "look" and errand.get("asked", false):
				# Turned back looking (decision 696): what drove her back is
				# what she found, a fact, and her voice told it.
				note_fact("%s was turned back by %s while looking about in %s." % [_name_of(self), refer(entity), _place_words()])
				_scouted_add("turned back by %s" % refer(entity), entity.tile)
				_end_errand("%s came at you" % refer(entity), true)
				return false
			_end_errand("a monster came near", false)
			return false
	return true


## A step of her errand: going there, doing it, and from a look coming back.
func _errand_step() -> void:
	match str(errand["phase"]):
		"going":
			if _errand_there():
				errand["phase"] = "doing"
				_errand_do()
			elif not _errand_walk():
				_end_errand("there was no way there", true)
		"doing":
			_errand_do()
		"returning":
			if not _alive(keeper) or World.distance(tile, keeper.tile) <= ERRAND_BACK or not _step_toward(keeper.tile, true):
				_report_errand(str(errand["told"]))


func _errand_there() -> bool:
	match str(errand["verb"]):
		"open", "close":
			return tile in Terrain.edge_cells(errand["door"].key)
		"open_chest":
			return World.distance(tile, errand["chest"].tile) == 1
		"fetch":
			return World.reaches(self, errand["chest"])
		"give", "take":
			return World.reaches(self, keeper)
		"bandage":
			var patient: GridEntity = errand["patient"]
			return patient == self or _alive(patient) and World.can_melee(tile, patient.tile)
		"look_inside":
			return World.distance(tile, errand["cell"]) <= 1
		"search":
			return tile == errand["cell"] or World.distance(tile, errand["cell"]) == 1 and not World.is_free(errand["cell"])
		_:
			return _sees(errand["cell"])


## A step toward where her errand is done; false if there is no way.
func _errand_walk() -> bool:
	match str(errand["verb"]):
		"open", "close":
			# The door's near side, or its far one if that is taken.
			# One found to have no way is looked for again only after
			# ERRAND_RETRY_TICKS, or when no other side has one (685).
			var sides: Array[Vector2i] = [errand["at"]]
			sides.append_array(Terrain.edge_cells(errand["door"].key))
			var later: Array[Vector2i] = []
			for side in sides:
				if World.tick < int(_errand_no_way.get(side, 0)):
					later.append(side)
				elif not World.find_path(tile, side, false, null, Heel.STEP_SEARCH_TILES).is_empty():
					return _step_toward(side, false)
				else:
					_errand_no_way[side] = World.tick + ERRAND_RETRY_TICKS
			for side in later:
				if not World.find_path(tile, side, false, null, Heel.STEP_SEARCH_TILES).is_empty():
					return _step_toward(side, false)
			return false
		"open_chest", "fetch":
			return _alive(errand["chest"]) and _step_toward(errand["chest"].tile, true)
		"give", "take":
			return _alive(keeper) and _step_toward(keeper.tile, true)
		"bandage":
			return _alive(errand["patient"]) and _step_toward(errand["patient"].tile, true)
		_:
			return _step_toward(errand["cell"], true)


## Why a bandage was not begun or was broken off (World.bandage_refusal,
## bandage_broke_why), for her voice's narration (decision 625).
const BANDAGE_WHY := {"gone": "they were gone", "not_beside": "you could not reach them", "no_wound": "there was no wound to bandage",
	"mending": "the wound was bound already", "busy": "your hands were full", "no_kit": "you had no bandaging kit",
	"hurt_now": "someone was hurt a moment ago", "not_safe": "a monster was too close", "patient_moved": "they moved",
	"moved": "you moved", "hurt": "someone was hurt", "broken": "it came loose"}


## Says why she won't or can't bandage [param patient] now, in her own
## words (companion_traits "bandage_says" by [param why]; "_self" for her
## own wound), at once (decision 625, Jeff: "Pip seems lazy at bandaging").
func _say_bandage(why: String, patient: GridEntity) -> void:
	if errand.get("unasked", false):
		return  # Nobody asked: nothing to answer (decision 681).
	var says: Dictionary = CompanionCard.tables().get("bandage_says", {})
	var line := str(says.get(why + "_self", "")) if patient == self else ""
	if line.is_empty():
		line = str(says.get(why, says.get("broken", "")))
	if not line.is_empty():
		_say(line, true, false, Weight.REPLY)


## There: the door opened or closed, the chest looked in, the thing taken
## from the chest (then taken to her player) or handed over, the bandaging
## begun (then waited on: done, mending, or broken off), or the place
## looked at.
func _errand_do() -> void:
	match str(errand["verb"]):
		"bandage":
			var patient: GridEntity = errand["patient"]
			var whom := "yourself" if patient == self else keeper_name()
			if errand.get("started", false):
				if patient.mending == 2:
					_report_errand("You bandaged %s; the wounds are mending." % ("your wounds" if patient == self else "%s's wounds" % keeper_name()))
				elif patient.mending == 0:
					var why := World.bandage_broke_why if not World.bandage_broke_why.is_empty() else "broken"
					_say_bandage(why, patient)
					_end_errand("the bandaging was broken off: %s" % BANDAGE_WHY.get(why, "it came loose"), false)
			elif World.try_bandage(self, patient):
				errand["started"] = true
				errand["until"] = World.tick + World.BANDAGE_TICKS + ERRAND_TICKS
			else:
				# Why not, in her own words (decision 625), the voice told only.
				var no := World.bandage_refusal(self, patient)
				_say_bandage(no, patient)
				_end_errand(BANDAGE_WHY.get(no, "the bandaging could not be begun"), false)
		"fetch":
			var chest: Chest = errand["chest"]
			var item: String = errand["item"]
			var from := chest.slots.find(item)
			var into := World.free_slot_for(self, item)
			if from == -1:
				_end_errand("the %s was no longer in the chest" % Items.name_of(item), true)
			elif into == -1:
				_end_errand("you had no room to carry it", true)
			elif World.try_transfer(self, chest, from, self, into):
				errand["verb"] = "give"
				errand["fetched"] = true
				errand["phase"] = "going"
			else:
				_end_errand("you could not take it", true)
		"give":
			var item: String = errand["item"]
			var from := slots.find(item)
			var into := World.free_slot_for(keeper, item) if _alive(keeper) else -1
			if from == -1:
				_end_errand("you no longer had it", true)
			elif into == -1:
				_end_errand("%s had no room for it" % keeper_name(), true)
			elif World.try_transfer(self, self, from, keeper, into):
				_report_errand("You %s %s the %s%s." % ["brought" if errand.get("fetched", false) else "gave", keeper_name(),
					Items.name_of(item), " from the chest" if errand.get("fetched", false) else ""])
			else:
				_end_errand("it could not be handed over", true)
		"take":
			# Her player's thing, to carry (decision 616), handed over by them.
			var item: String = errand["item"]
			var from := keeper.slots.find(item) if _alive(keeper) else -1
			var into := World.free_slot_for(self, item)
			if from == -1:
				_end_errand("%s no longer had it" % keeper_name(), true)
			elif into == -1:
				_end_errand("you had no room to carry it", true)
			elif World.try_transfer(keeper, keeper, from, self, into):
				_report_errand("You took the %s from %s and carry it now." % [Items.name_of(item), keeper_name()])
			else:
				_end_errand("it could not be handed over", true)
		"open", "close":
			var door: Door = errand["door"]
			var opening: bool = errand["verb"] == "open"
			var sides := Terrain.edge_cells(door.key)
			var where := _paces_toward(Vector2(sides[0] + sides[1]) / 2.0)
			if door.is_broken():
				_end_errand("the door is broken", true)
			elif door.is_open() == opening:
				_report_errand("The door %s is %s already." % [where, "open" if opening else "shut"])
			elif opening and not World.may_open(self, door):
				_end_errand("the door is locked", true)
			elif World.tick >= next_move_tick:
				if World.try_toggle_door(self, door.key):
					_report_errand("You %s the door %s." % ["opened" if opening else "shut", where])
				else:
					_end_errand("the door would not move", true)
		"open_chest":
			var chest: Chest = errand["chest"]
			var things: Array[String] = []
			for id: String in chest.slots:
				if not id.is_empty():
					var word := Items.name_of(id)
					things.append(("an " if word[0] in "aeiou" else "a ") + word)
			var held := "nothing" if things.is_empty() else things[0] if things.size() == 1 \
					else "%s and %s" % [", ".join(things.slice(0, -1)), things.back()]
			if held != "nothing":
				note_fact("%s found %s in a chest in %s." % [_name_of(self), held, _place_words()])
			_report_errand("You looked in the chest %s: it holds %s." % [_paces_toward(Vector2(chest.tile)), held])
		"search":
			var key: Variant = errand.get("found")
			var door := World.door_on(key) if key is Vector3i else null
			if door != null and not door.is_open() and not door.lock.is_empty():
				note_fact("%s felt cool air from a niche in %s." % [_name_of(self), _place_words()])
				_report_errand("You searched about and stopped near the niche %s: cool air moves from the wall there, as if there were a way behind it." % _paces_toward(Vector2(_niche_floor(key))))
			else:
				_report_errand("You searched about here and found nothing hidden.")
		"look_inside":
			var building: Dictionary = errand["building"]
			var seen := _found_in(Level.building_cells(building))
			var short := building_short(building)
			if not seen.is_empty():
				note_fact("%s looked round inside %s in %s and found %s." % [_name_of(self), short, _place_words(), _listed(seen)])
			_report_errand("You looked round inside %s: %s." % [short, "there is nothing in it" if seen.is_empty() else "there is " + _listed(seen)])
		_:
			var cell: Vector2i = errand["cell"]
			var seen := look_findings(cell)
			var where := str(errand["words"]).get_slice(", ", 0).trim_prefix("go and look ")
			if not seen.is_empty():
				# What she saw is true of her now (decision 696): her card's fact,
				# and among what she scouted, for her voice to tell.
				note_fact("%s went to look %s in %s and saw %s." % [_name_of(self), where, _place_words(), _listed(seen)])
			_scouted_add("%s: %s" % [where, "nothing there" if seen.is_empty() else _listed(seen)], cell)
			errand["told"] = "You went and looked %s, and came back: %s." % [where,
				"nothing there" if seen.is_empty() else "you saw " + _listed(seen) + " there"]
			errand["phase"] = "returning"


## What lies in [param cells] (a building's own), for a look round it: each chest and
## what it holds, each thing on the ground, each crate or such, and anyone
## there but her and her player ("a chest holding a dagger", "a bandaging
## kit on the floor").
func _found_in(cells: Array[Vector2i]) -> Array[String]:
	var seen: Array[String] = []
	var inside: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		inside[cell] = true
	for entity in World.get_entities():
		if entity == self or entity == keeper or not entity.spawned or not inside.has(entity.tile):
			continue
		if entity is Chest and Level.undrawn(entity):
			continue  # Drawn as nothing (734 amended (7)).
		if chest_kind(entity) == "counter":
			seen.append(COUNTER_WORD)  # TASK 74: never a chest; it keeps nothing.
		elif entity is Chest:
			var held: Array[String] = []
			for id: String in (entity as Chest).slots:
				if not id.is_empty():
					held.append(_a(Items.name_of(id)))
			seen.append("a chest holding %s" % _listed(held) if not held.is_empty() else "an empty chest")
		elif entity is Monster or entity is Player or entity is Companion or entity is Resident:
			seen.append(refer(entity))
		elif entity.pushable:
			seen.append("a " + object_word(entity))
	for cell in cells:
		for id: String in World.ground_at(cell):
			seen.append("%s on the floor" % _a(Items.name_of(id)))
	return seen


## "a, b and c".
static func _listed(things: Array[String]) -> String:
	if things.size() <= 1:
		return "".join(things)
	return "%s and %s" % [", ".join(things.slice(0, -1)), things.back()]


## What she scouted (decision 696), [param text] at [param cell]: kept
## among what she knows now (scouted_words) for the rules' scout_minutes.
func _scouted_add(text: String, cell: Vector2i) -> void:
	scouted.append({"text": text, "zone": zone, "cell": cell, "tick": World.tick})
	while scouted.size() > int(look_rules().get("scouted_most", 8)):
		scouted.pop_front()


## What she scouted in this zone within the rules' scout_minutes, for her
## voice, or "".
func scouted_words() -> String:
	var keep := int(float(look_rules().get("scout_minutes", 10)) * 60.0 * World.TICK_RATE)
	var lines: Array[String] = []
	for each: Dictionary in scouted:
		if each["zone"] == zone and World.tick - int(each["tick"]) <= keep:
			lines.append(str(each["text"]))
	if lines.is_empty():
		return ""
	return "What you went and looked at lately: %s." % "; ".join(lines)


## Her errand is done: [param told] narrated, and her voice asked to tell it.
func _report_errand(told: String) -> void:
	_log({"kind": "errand", "companion": _name_of(self), "mind": "hands", "trigger": errand.get("words", ""), "outcome": "done",
		"note": "" if errand.get("unasked", false) else told})
	var unasked: bool = errand.get("unasked", false)
	errand = {}
	_narrate(told)
	if not unasked:  # Unasked tending is narrated only (decision 681).
		_ask_voice(told, "", true, false, true, true)


## Her errand ends undone, because of [param why]; with [param tell] her
## voice is asked to say so (it could not be done), else it is narrated.
func _end_errand(why: String, tell: bool) -> void:
	var told := "You did not %s: %s." % [str(errand.get("words", "do it")).get_slice(", ", 0), why]
	_log({"kind": "errand", "companion": _name_of(self), "mind": "hands", "trigger": errand.get("words", ""),
		"outcome": "undone", "note": why})
	var unasked: bool = errand.get("unasked", false)
	errand = {}
	_narrate(told)
	if unasked:
		_tend_after = World.tick + TEND_BACKOFF  # Not straight back at it (decision 681).
	elif tell:
		_ask_voice(told, "", true, false, true, true)


# --- Words --------------------------------------------------------------------

## [param lines] with each run of the same line made one, its count added
## ("Brute hit Player for 1 ×6."), and each run of two lines taking turns
## too ("Pip hit Brute for 2 ×4, shoved Brute ×4."; the second's subject
## dropped when it is the first's).
static func collapse_log(lines: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var i := 0
	while i < lines.size():
		var run := 1
		while i + run < lines.size() and lines[i + run] == lines[i]:
			run += 1
		if run > 1:
			out.append("%s ×%d." % [lines[i].trim_suffix("."), run])
			i += run
			continue
		var pairs := 0
		if i + 1 < lines.size():
			while i + 2 * pairs + 1 < lines.size() and lines[i + 2 * pairs] == lines[i] \
					and lines[i + 2 * pairs + 1] == lines[i + 1]:
				pairs += 1
		if pairs >= 2:
			var first := lines[i].trim_suffix(".")
			var second := lines[i + 1].trim_suffix(".")
			var subject := first.get_slice(" ", 0) + " "
			if second.begins_with(subject):
				second = second.substr(subject.length())
			out.append("%s ×%d, %s ×%d." % [first, pairs, second, pairs])
			i += 2 * pairs
			continue
		out.append(lines[i])
		i += 1
	return out


## The situation in two to four plain sentences: the monsters next to her,
## her hp, her player's distance and hp, who is in danger (below 30% hp,
## or below half with a monster next to them).
func situation_text() -> String:
	const NUMBERS: Array[String] = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight"]
	var next_to_her := _monsters_next_to(tile)
	var sentences: Array[String] = []
	var count := NUMBERS[mini(next_to_her, NUMBERS.size() - 1)]
	sentences.append("%s monster%s next to you." % [count, " is" if next_to_her == 1 else "s are"])
	sentences.append("Your health is %d of %d." % [hp, max_hp])
	var her_danger := _in_danger(self)
	var their_danger := false
	var who := keeper_name()
	var hurt: Array[String] = []
	if _badly_hurt(self):
		hurt.append("You are badly hurt, but nothing is near you.")
	if _alive(keeper):
		var distance := World.distance(tile, keeper.tile)
		sentences.append("%s is %s, health %d of %d." % [who,
			"next to you" if distance <= 1 else "%d cells away" % distance, keeper.hp, keeper.max_hp])
		their_danger = _in_danger(keeper)
		if _badly_hurt(keeper):
			hurt.append("%s is badly hurt, but nothing is near %s." % [who, who])
	elif _keeper_down:
		sentences.append("%s has fallen." % who)
	else:
		sentences.append("%s is not here." % who)
	if her_danger and their_danger:
		sentences.append("You are both in danger.")
	elif her_danger:
		sentences.append("You are in danger.")
	elif their_danger:
		sentences.append("%s is in danger." % who)
	elif hurt.is_empty():
		sentences.append("Neither of you is in danger.")
	sentences.append_array(hurt)
	return " ".join(sentences)


static func _monsters_next_to(at: Vector2i) -> int:
	var count := 0
	for entity in World.get_entities():
		if entity is Monster and entity.spawned and not harmless(entity) and World.distance(at, entity.tile) == 1:
			count += 1
	return count


## In danger: below half hp with a hostile within DANGER_RANGE.
static func _in_danger(entity: GridEntity) -> bool:
	return entity.max_hp > 0 and float(entity.hp) / entity.max_hp < 0.5 and _hostile_near(entity.tile, DANGER_RANGE)


## Badly hurt: below REFLEX_BELOW of its hp with no hostile within DANGER_RANGE.
static func _badly_hurt(entity: GridEntity) -> bool:
	return entity.max_hp > 0 and float(entity.hp) / entity.max_hp < REFLEX_BELOW \
			and not _hostile_near(entity.tile, DANGER_RANGE)


static func _hostile_near(at: Vector2i, reach: int) -> bool:
	for entity in World.get_entities():
		if entity is Monster and entity.spawned and not harmless(entity) and World.distance(at, entity.tile) <= reach:
			return true
	return false


## What an entity is called to her: its label (a player's name, as the
## party log calls them) or, with none, its node name.
## Decision 796: facts noted while her node was renamed ("Rhea2": a quick
## re-place adds the new node while the old one is still freeing) name her
## as herself again, in place: [param entries] are her record's saved facts
## or beliefs, [param her] her name. Whole words only; the number goes.
static func unrename(entries: Variant, her: String) -> void:
	if not entries is Array or her.is_empty():
		return
	var renamed := RegEx.create_from_string("(?<![\\w])" + MindLog._escaped(her) + "\\d+(?![\\w])")
	for entry: Variant in entries:
		if entry is Dictionary and entry.get("text") is String and her in str(entry["text"]):
			entry["text"] = renamed.sub(str(entry["text"]), her, true)


static func _name_of(entity: GridEntity) -> String:
	return entity.label if not entity.label.is_empty() else String(entity.name)


## A companion as a server log line (279 amended (3)): "#n", her player's
## place in this process's order of first mention, kept in memory only, so it
## dies with the process. Never her name (her node's name and her label), which
## is rolled from her player's id (293) and kept. Main.pet_tag reads it.
static func tag(player_id: String) -> String:
	if not _tags.has(player_id):
		_tags[player_id] = _tags.size() + 1
	return "#%d" % _tags[player_id]


static var _tags: Dictionary[String, int] = {}


## Any entity as a log line: a companion by her tag, anyone else by node name.
static func log_name(entity: GridEntity) -> String:
	if entity == null:
		return "?"
	if entity is Companion:
		return tag((entity as Companion).keeper_id)
	return String(entity.name)


## Safe to call with a freed reference, which a target that died can be.
static func _alive(entity: Variant) -> bool:
	return entity != null and is_instance_valid(entity) and entity.spawned


# --- An apex creature (780 amended (5)) ------------------------------------

## Whether [param entity] is an apex creature (enemy-ai's row flag "apex").
static func apex(entity: Variant) -> bool:
	if not is_instance_valid(entity) or not entity is Monster:
		return false
	return Monster.is_apex(str((entity as Monster).spawn_spec.get("kind", ""))) or entity is GreatBear


## Her pool for apex [param entity] and [param key] ("seen", "asleep",
## "ordered", "break"): its kind's own (APEX_KIND_LINES), else the bear's for
## a GreatBear. Another apex gets the general "ordered" and "break" lines, and
## nothing when seen, since APEX_SEEN and APEX_ASLEEP name a bear (780 amended (18), (19)).
static func apex_lines(entity: Variant, key: String) -> Array:
	var kind := str((entity as Monster).spawn_spec.get("kind", "")) if is_instance_valid(entity) and entity is Monster else ""
	var own: Dictionary = APEX_KIND_LINES.get(kind, {})
	if own.has(key):
		return own[key]
	if is_instance_valid(entity) and entity is GreatBear or key == "ordered" or key == "break":
		return {"seen": APEX_SEEN, "asleep": APEX_ASLEEP, "ordered": APEX_ORDERED, "break": APEX_BREAK}[key]
	return []


## Whether apex [param entity] is in a fight with her or her player (going
## for one, or struck by one lately: GreatBear.engaged_with), or her player
## set her on it ("Get them!"). Broken off, only one going for her.
func _apex_engaged(entity: GridEntity) -> bool:
	if _apex_broke:
		return (entity as Monster).target == self
	if entity == _quarry:
		return true
	return _apex_with(entity, self) or _alive(keeper) and _apex_with(entity, keeper)


static func _apex_with(entity: GridEntity, who: GridEntity) -> bool:
	if entity.has_method("engaged_with"):
		return bool(entity.call("engaged_with", who))
	return (entity as Monster).target == who


## The nearest apex within [param reach] of [param from] not in a fight with
## her or her player (asleep or roaming), or null.
func _calm_apex(from: Vector2i, reach: int) -> GridEntity:
	var best: GridEntity = null
	for entity in World.entities():
		if not apex(entity) or not entity.spawned or entity.zone != zone or _apex_engaged(entity):
			continue
		var d := World.distance(from, entity.tile)
		if d <= reach and (best == null or d < World.distance(from, best.tile)):
			best = entity
	return best


## Whether Heel should not step her into [param cell]: inside APEX_BERTH of a
## calm apex and no farther from it than she is now (780 amended (5)).
func shuns(cell: Vector2i) -> bool:
	if stance == Stance.HOLD or not order.is_empty():
		return false
	var bear := _calm_apex(cell, APEX_BERTH - 1)
	return bear != null and World.distance(cell, bear.tile) <= World.distance(tile, bear.tile)


## After her intent is chosen: warn of an apex newly seen; break off from one
## when she or her player is low; tell her of a flank move showing; step out
## of a calm one's berth.
func _apex_after_choose() -> void:
	for entity in World.entities():
		if not apex(entity) or not entity.spawned or entity.zone != zone or not senses.sees(entity):
			continue
		var id := entity.get_instance_id()
		var last := int(_apex_seen.get(id, -APEX_WARN_AGAIN_TICKS - 1))
		_apex_seen[id] = World.tick
		if World.tick - last > APEX_WARN_AGAIN_TICKS and not _apex_engaged(entity):
			var asleep_now: bool = entity.get("asleep") == true
			var pool := apex_lines(entity, "asleep" if asleep_now else "seen")
			if not pool.is_empty():
				_say(pool[World.tick % pool.size()], true, false, Weight.DANGER)
			_narrate("You see %s%s: too strong to take on lightly. Keep clear of it unless %s takes it on." % [
				refer(entity), ", asleep" if asleep_now else "", keeper_name()])
	if _apex_broke and _hp_over(self, HP_THRESHOLDS[0]) and (not _alive(keeper) or _hp_over(keeper, HP_THRESHOLDS[0])):
		_apex_broke = false
	var fighting: GridEntity = intent_target if current_intent == Intent.ATTACK and apex(intent_target) else null
	if fighting == null and is_instance_valid(_apex_fought) and _alive(_apex_fought):
		fighting = _apex_fought
	_apex_fought = intent_target if current_intent == Intent.ATTACK and apex(intent_target) else null
	if fighting != null and not _apex_broke and (not _hp_over(self, _retreat_below()) or _alive(keeper) and not _hp_over(keeper, REFLEX_BELOW)):
		_apex_broke = true
		_quarry = null
		var broke := apex_lines(fighting, "break")
		_say(broke[World.tick % broke.size()], true, false, Weight.DANGER)
		_narrate("You break off from %s and call %s back." % [refer(fighting), keeper_name()])
		current_intent = Intent.RETREAT
		intent_target = null
		_apex_fought = null
		return
	if fighting != null and current_intent == Intent.ATTACK:
		var flank := World.flankable(fighting)
		if flank != 0 and flank != _apex_told_flank and not _unread(flank):
			_apex_told_flank = flank
			_narrate("%s is winding up a blow; from behind it can be staggered." % refer(fighting).capitalize())
	if current_intent in [Intent.FOLLOW, Intent.IDLE, Intent.MINE] and stance != Stance.HOLD and order.is_empty() \
			and _calm_apex(tile, APEX_BERTH - 1) != null:
		current_intent = Intent.AVOID
		intent_target = null
	elif current_intent in [Intent.FOLLOW, Intent.IDLE, Intent.MINE, Intent.RETREAT, Intent.ATTACK] and stance != Stance.HOLD \
			and order.is_empty() and not broke_from().is_empty():
		# Broken off and it fights on (780 amended (21)): she keeps her berth
		# from it and its escort, at her player's side as near as that lets her,
		# never on their way out; RETREAT counts it no foe and walked her back.
		current_intent = Intent.AVOID
		intent_target = null


## A creature lying up to spring (814, enemy-ai's cat.lying(), spotted_by
## and mark_spotted; never naming its class): one she sees, lying, within
## CAT_POINT_RANGE of her player and not yet seen by them, she points out
## (CAT_POINT) and it counts as spotted by them, the same path as their own
## sighting. Once per cat per player: spotted_by keeps it.
func _point_out_cats() -> void:
	if keeper_id.is_empty() or not _alive(keeper) or World.is_downed(keeper):
		return
	for entity in World.entities():
		if not entity.has_method("lying") or not entity.has_method("spotted_by") or not entity.has_method("mark_spotted") \
				or not entity.spawned or entity.zone != zone or not bool(entity.call("lying")) \
				or bool(entity.call("spotted_by", keeper_id)) or World.distance(keeper.tile, entity.tile) > CAT_POINT_RANGE \
				or not senses.sees(entity):
			continue
		_say(CAT_POINT[World.tick % CAT_POINT.size()], true, false, Weight.DANGER)
		_narrate("You point out %s to %s, lying up on a rise, watching." % [refer(entity), keeper_name()])
		entity.call("mark_spotted", keeper_id)
		return  # One at a time.


static func _hp_over(entity: GridEntity, fraction: float) -> bool:
	return entity.max_hp <= 0 or float(entity.hp) / entity.max_hp >= fraction


## The apexes she broke off from that fight on (780 amended (21)): each in
## her zone and up, engaged with her or her player, or with an escort of its
## own on either of them; wherever she stands (the coordinator: keyed on the
## fight, not her eyes). Empty when she has not broken off.
func broke_from() -> Array[GridEntity]:
	var out: Array[GridEntity] = []
	if not _apex_broke:
		_fights_on.clear()
		return out
	for entity in World.entities():
		if not apex(entity) or not entity.spawned or entity.zone != zone or entity.hp <= 0:
			continue
		var id := entity.get_instance_id()
		if _apex_with(entity, self) or _alive(keeper) and _apex_with(entity, keeper) or _escort_on_us(entity):
			_fights_on[id] = World.tick
		# A pause in its fight is still its fight (the king's wallow between
		# rushes, playtest's king9: about 9 s off and back).
		if World.tick - int(_fights_on.get(id, -FIGHTS_ON_TICKS - 1)) <= FIGHTS_ON_TICKS:
			out.append(entity)
	return out


## Whether she has broken off from an apex fight (780 amended (21)): she or
## her player low, till both are over HP_THRESHOLDS[0] again (enemy-ai's 780
## amended (29) reads it).
func broken_off() -> bool:
	return _apex_broke


## Whether an escort of [param lead] (Animal.escort_lead: the old grey's
## pack, the king's sounder) goes for her or her player.
func _escort_on_us(lead: GridEntity) -> bool:
	for entity in World.entities():
		if entity is Animal and (entity as Animal).escort_lead == lead and entity.spawned and entity.hp > 0:
			var aim: GridEntity = (entity as Monster).target
			if aim != null and (aim == self or aim == keeper):
				return true
	return false


## The cells of her player's way out (780 amended (21)): from them, a step
## at a time, to the nearest of this zone's link cells, those included;
## none with no link. She never stands on one while broken off.
func _way_out() -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	if not _alive(keeper):
		return out
	var exit := NONE
	for at: Vector2i in World.fields.link_cells:
		if exit == NONE or World.distance(keeper.tile, at) < World.distance(keeper.tile, exit):
			exit = at
	if exit == NONE:
		return out
	var at := keeper.tile
	while at != exit:
		at += Vector2i(signi(exit.x - at.x), signi(exit.y - at.y))
		out[at] = true
	return out


## Where she stands broken off while [param beasts] fight on (780 amended
## (21) and (25); the coordinator's order). Only a cell she can reach by a
## way that never goes inside APEX_BERTH of a beast or its escort (from a
## cell inside it, only ever farther out): with one between her and her
## player, she keeps to her side. Of those, never her player's way out
## (_way_out), a link's cell or fire, and APEX_BERTH or more from each: the
## best within FOLLOW_START of her player (she follows if the fight moves),
## else the best at any reach, keyed on their reach plus BERTH_WAY_WEIGHT of
## her steps there. None: she stays, unless her own cell is inside it, then a
## step straight away (the neighbour farthest from them). Her own cell is
## kept while it is as good. The first step of the way is berth_next.
func berth_cell(beasts: Array[GridEntity]) -> Vector2i:
	var threats: Array[Vector2i] = []
	for beast in beasts:
		threats.append(beast.tile)
	for entity in World.entities():
		if entity is Animal and beasts.has((entity as Animal).escort_lead) and entity.spawned and entity.hp > 0 and entity.zone == zone:
			threats.append(entity.tile)
	var blocked := _way_out()
	var from := tile
	var passable := func(cell: Vector2i) -> bool:
		return cell == from or World.is_walkable(cell) and World.is_free(cell) and not World.is_fire(cell)
	var standable := func(cell: Vector2i) -> bool:
		return not World.is_fire(cell) and not World.is_link_cell(cell) and not blocked.has(cell)
	var way := berth_way(tile, keeper.tile if _alive(keeper) else tile, threats, passable, standable)
	berth_next = way[1]
	return way[0]


## berth_cell's search (780 amended (25)), from [param from] with her player
## at [param keeper_at] and the beasts at [param threats]: [goal, first step].
## [param passable] says a cell can be walked through, [param standable] that
## it may be stood on (not fire, a link, her player's way out). A breadth-first
## walk within BERTH_SEARCH of her that never steps inside APEX_BERTH of a
## threat, or, inside it, only ever farther out.
static func berth_way(from: Vector2i, keeper_at: Vector2i, threats: Array[Vector2i], passable: Callable, standable: Callable) -> Array[Vector2i]:
	var came: Dictionary[Vector2i, Vector2i] = {from: from}
	var steps: Dictionary[Vector2i, int] = {from: 0}
	var queue: Array[Vector2i] = [from]
	var head := 0
	var near := NONE
	var near_key := INF
	var any := NONE
	var any_key := INF
	while head < queue.size():
		var at := queue[head]
		head += 1
		var at_clear := _clear_of(at, threats)
		if at_clear >= APEX_BERTH and bool(standable.call(at)):
			var to_keeper := World.distance(at, keeper_at)
			# Her own cell wins a tie: no stepping back and forth between two as good.
			var key := float(to_keeper) + BERTH_WAY_WEIGHT * steps[at] - (0.5 if at == from else 0.0)
			if to_keeper <= FOLLOW_START and key < near_key:
				near = at
				near_key = key
			if key < any_key:
				any = at
				any_key = key
		for dir: Vector2i in World.DIRECTIONS:
			var next := at + dir
			if came.has(next) or World.distance(next, from) > BERTH_SEARCH or not bool(passable.call(next)):
				continue
			var next_clear := _clear_of(next, threats)
			if next_clear < APEX_BERTH and next_clear <= at_clear:
				continue  # Never inside its berth, but on the way out of it.
			came[next] = at
			steps[next] = steps[at] + 1
			queue.append(next)
	var goal := near if near != NONE else any
	if goal == NONE:
		# Nothing clear she can reach by such a way: she stays, unless her own
		# cell is inside it; then a step straight away.
		goal = from
		var own := _clear_of(from, threats)
		if own < APEX_BERTH:
			var away_key := -INF
			for dir: Vector2i in World.DIRECTIONS:
				var next := from + dir
				if not bool(passable.call(next)) or not bool(standable.call(next)):
					continue
				var next_clear := _clear_of(next, threats)
				var key := next_clear * 10.0 - World.distance(next, keeper_at)
				if next_clear > own and key > away_key:
					goal = next
					away_key = key
		return [goal, goal]
	var first := goal
	while came[first] != from:
		first = came[first]
	return [goal, first]


## The nearest of [param threats] to [param cell], in cells (1 << 20 for none).
static func _clear_of(cell: Vector2i, threats: Array[Vector2i]) -> int:
	var clear := 1 << 20
	for each in threats:
		clear = mini(clear, World.distance(cell, each))
	return clear


## AVOID: broken off from an apex that fights on, to her berth (berth_cell),
## fighting only an escort at her when she cannot step; else a step out of a
## calm apex's berth, to the cell within 2 farthest from it, nearer her
## player on a tie.
func _avoid_step() -> void:
	var broke := broke_from()
	if not broke.is_empty():
		if World.tick < next_move_tick:
			return  # Not her step yet: the way is found when she can take it.
		var cell := berth_cell(broke)
		# A step at a time along the way berth_cell found (780 amended (25)),
		# not Heel's shortest, which may cut past the beast.
		if cell != NONE and cell != tile and _step_toward(berth_next, false):
			return
		var at_her := _adjacent_hostile()
		if cell != tile and at_her != null and World.in_reach(self, at_her):
			World.try_attack(self, at_her)
		return
	var bear := _calm_apex(tile, APEX_BERTH - 1)
	if bear == null:
		current_intent = Intent.FOLLOW
		return
	var best := NONE
	var best_key := -INF
	for cell in _cells_within(2):
		if cell != tile and (not World.is_walkable(cell) or not World.is_free(cell)):
			continue
		var key: float = World.distance(cell, bear.tile) * 10.0 - (World.distance(cell, keeper.tile) if _alive(keeper) else 0.0)
		if key > best_key:
			best = cell
			best_key = key
	if best != NONE and best != tile:
		_step_toward(best, false)


## Mid-tell on a flank move (World.flankable, combat's rule), fighting an
## apex: to a free cell behind it she can strike from, out of the blow's
## cells; there, she strikes. True while she is at it.
func _flank_step(target: GridEntity) -> bool:
	var tell := World.flankable(target) if apex(target) else 0
	if tell == 0 or _unread(tell) or _plain_tell(tell) and _swing_holds():
		return false
	if World.in_reach(self, target) and World.is_behind(self, target):
		if not blow_held(target):
			World.try_attack(self, target)
		return true
	var back := Vector2(target.facing)
	var best := NONE
	for cell: Vector2i in World.strike_cells(self, target):
		if _danger.has(cell) or Vector2(cell - target.tile).dot(back) >= 0.0:
			continue
		if best == NONE or World.distance(tile, cell) < World.distance(tile, best):
			best = cell
	if best == NONE:
		return false
	return _step_toward(best, true)
