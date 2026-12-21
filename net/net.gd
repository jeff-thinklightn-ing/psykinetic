extends Node
## Launch mode and ENet setup (autoload "Net").
##
##   --host                       listen server: runs the sim, has a local player (default)
##   --practice                   a host of its own in the practice hall (decision 673): levels/practice,
##                                on 127.0.0.1:PRACTICE_PORT, no snapshot; the menu's Practice starts one
##   --server                     dedicated: runs the sim, no local player, fine with --headless
##   --client --address=<ip>      connects to a server; runs no sim
##   --port=<n>                   default 7777
##   --bind=<ip>                  server/host: listen on this address only (game and status ports;
##                                default every address); tests' servers take 127.0.0.1, which
##                                Windows' firewall doesn't ask about
##   --token=<string>             server: required (or the service's systemd credential "token",
##                                else PSYKINETIC_TOKEN: out of the process list); a peer must send it
##                                (Net.authenticate)
##                                within 5 s or it is disconnected. host: optional; without
##                                it anyone may join (local play). client: sent on connect
##   --state=<path>               server/host: JSON snapshot of entity state, written every
##                                30 ticks and on clean shutdown, loaded on start if present
##   --admin-port=<n>             server/host: accept console commands on 127.0.0.1:<n> (TCP)
##   --status-port=<n>            server: answer status queries on UDP <n> (decision 431; the box's unit gives the game port + 2,
##                                which is where clients ask; none without it, so tests' servers never take a neighbour's port)
##   --max-players=<n>            server/host: players at once (default 16)
##   --no-interest                server/host: send every client everything in its zone, not only
##                                what is near its player (decision 217)
##   --console                    read console commands from stdin (--server does this anyway)
##   --no-companions              server/host: players get no companion
##   --no-player-reset            server/host: R from a client does not rebuild the room
##   --map=<name>                 server/host: new players start in zone levels/<name> (default test_room)
##   --day-minutes=<m>            server/host: a day on the world clock takes this many real minutes
##                                (default 90, or as last saved); see DayNight
##   --hour=<h>                   server/host: start at this hour of the day, 0..24 (clips, tests)
##   --season=<name>              server/host: start in the middle of this season (spring, summer,
##                                autumn, winter); see Season
##   --season-days=<n>            server/host: a season lasts this many days (default 7, or as saved)
##   --weather=<kind>             server/host: start in this weather everywhere, already in (clips;
##                                as the console's `weather <kind>`, for 10 hours); see Weather
##   --edit=<name>                the level editor on levels/<name>/layout.png (made if there is none;
##   --edit-size=<w>x<h>          a new one this many cells, default 32x24); no game, no network
##   --world-map                  the world map editor: every level and its links as a node map
##   --mind-log=<path>            server/host: write the companion minds' decisions here, a JSON line
##                                each (a dedicated server: /var/lib/psykinetic/mind.log when it can)
##   --transcripts=<dir>          server/host: keep what is said to and by each companion here, a
##                                text file each a day (a dedicated server:
##                                /var/lib/psykinetic/transcripts when it can); see Transcript
##   --voice-url=<url>            her voice on this endpoint instead (stances and the check stay on
##   --voice-model=<m>            --llm-url); and this model (or PSYKINETIC_VOICE_URL / _MODEL)
##   --builders=<id,id>           server/host: these player ids may use builder mode (B) besides a
##                                host's own player (or PSYKINETIC_BUILDERS); it asks Claude with
##                                ANTHROPIC_API_KEY from the environment, never from a client
##   --builder-stub               builder mode answers from a script, no key (tests, trying the UI)
##   --builder-model=<m>          and --builder-effort=<e>, --builder-max-cost=<dollars a request>
##   --mind-why                   ask the minds for a short "why" with each answer, for the log
##                                (or PSYKINETIC_MIND_WHY=1)
##   --voice-ab=capsule           server/host, for the voice A/B only (decision 803 amended): her
##                                voice's prompt as it was on 2026-10-07; never on the box
##   --perception=list|grid|both  what the minds are told she sees around her: a list of the
##                                nearest things with where each is (default), a map of the
##                                cells around her, or the map then the list (or
##                                PSYKINETIC_PERCEPTION); see Companion.perception
##   --llm-model=<m>              companion minds ask this model...
##   --llm-url=<url>              ...at this endpoint (default: local Ollama /api/chat;
##                                a URL ending /chat/completions is spoken to OpenAI-style)
##   --settings=<path>            client settings file to use instead of the one next to the exe
##   --renderer=2d|3d             client view: the 3D one (client3d/, default) or the 2D isometric one;
##                                overrides the settings file's renderer=
##   --controls=click|wasd        click to move (default), or WASD to walk and the mouse to aim;
##                                overrides the settings file's controls=
##   --player-id=<id> --name=<s>  client: identity to present instead of the settings file's
##
## With no mode argument: an exported build reads settings.cfg (address=,
## port=, token=, player_id=, name=) next to the exe and joins as a client,
## or asks for those once if the file is missing; a run from the project is
## a host. display_delay_ms= (default 150) sets how far in the past other
## entities are drawn; it is only ever written by hand. player_id is a UUID made on first run; the server remembers each
## player by it. A host run from the project uses a fixed dev id.
## window_width=, window_height= and window_mode= (windowed, fullscreen)
## are the window as it was last left; F11 toggles fullscreen. camera_yaw=
## is the 3D view's diamond as last left, camera_zoom= its wheel zoom. renderer=2d picks the 2D view;
## anything else, or no line, is the 3D one. It is read whatever the mode,
## and kept as written when the file is rewritten. controls=wasd is WASD
## with the mouse aiming; anything else, or no line, is click-to-move;
## read and kept the same way. hp_bars=0 turns the 3D view's HP bars off;
## master_volume=, sfx_volume=, voice_volume=, ambience_volume=, ui_volume=
## and music_volume= (0..1, default 1) set the sound (the options panel, O,
## writes them back). ui_scale= (0.5..2, default 1) sizes the whole interface,
## text_scale= the text alone, colours=normal|distinct picks the meaning
## colours' set (decision 453; the Options write them back). key_<action>=<key>
## rebinds an action (Keys.DEFAULTS; the Controls section writes them back).
## antialias=off|fxaa|smaa|msaa4 (default smaa) smooths
## the 3D view's edges (the options panel's Video section writes it back).
## camera=low is the low-horizon camera trial (decision 623: outdoors a
## perspective view 22 degrees up, seeing the sky); anything else, or no
## line, the ortho view (the Video section writes it back).
## phrase1= ... phrase4= are the quick phrases keys 1-4 say (written back,
## the defaults where there is none). Any line
## the game does not write itself (these, and keys it does not know) is
## kept as written when it rewrites the file.
##
## The game version comes from version.txt at the project root. A client
## sends it with its token and protocol; a server rejects another protocol
## (decision 239).
##
## Test hooks (used by tests/net_test):
##   --test-move=<dx>,<dy>        once the local player exists, order it to move by this offset
##   --test-contest=<x>,<y>,<tick> at that server tick, order the local player to tile (x, y)
##   --test-reset=<tick>          at that server tick, ask for a room reset as the R key does
##   --test-exit-after=<seconds>  quit after this long
##   --test-exit-on=<path>        quit once that file exists (a client in the game sees 20 more ticks first)
##   --test-exit-after-ask=<s>    with --test-builder: quit (and --screenshot) this long after its ask goes
##   --test-exit-after-answer=<s> with --test-builder: quit (and --screenshot) this long after its answer comes
##   --test-wait-players=<n>      server: the sim waits until n players are in (60 s at most)
##   --test-hold=<tick>,<n>       server: the sim waits at that tick until n peers have ordered (20 s at most)
##   --test-die-travel=<t>,<zone> server: at tick t the first player dies and is brought back in zone, in one frame (the at-once return, 587)
##   --test-face-trips=<t>        server: from tick t the first player travels within its zone, to sample and back, and dies and returns in place (911)
##   --test-face                  client: prints its own player's face each time it is built, and the face Options shows (911)
##   --test-herds=<n>             server: n herds of wild animals in each outdoor zone built (perf's benches; Main._test_herds)
##   --test-temple-day            server, tests only (with --run-marker): today is everyone's temple day (404 amended; playtest's tours)
##   --test-hp                    server, tests only (with --run-marker): the admin verb "hp <player> <n>" sets a player's hp (786; playtest's tours)
##   --test-companion             server, tests only (with --run-marker): the admin verbs "companion rod|bond|camp|explore <player>" (786 amended (2); playtest's voice runs)
##   --screenshot=<path>          save the window as PNG when --test-exit-after quits
##   --test-minimap               open the big map at the start (for screenshots)
##   --menu                       start at the main menu, as an exported client does (for screenshots)
##   --test-ui-cost               print the interface's per-frame cost at exit (UiCost; ui's measure)
##   --test-show=<a,b>            open these on the HUD once the player is in (for the ui tree's screenshots):
##                                hints, options, pack, talk, chat, debug, say (a speech bubble), shop (the nearest counter's),
##                                gains (804: a float burst and a banner 0.8 s before the screenshot),
##                                game_menu, menu, setup (the connect screen's fields), connect, failed (its states), over the game;
##                                tip (a sample named dagger's tip over the pack: nothing in play is named yet),
##                                hint (the cursor's hint on the nearest crate or chest, as if the cursor were on it),
##                                converse (the conversation panel on the nearest town's person, sample offers),
##                                credits (the Options with its Credits list open), counter (the counter screen, sample work),
##                                world (the world map), controls (the Options scrolled to its key rows, one waiting for a key)
##   --raids                      raid groups on from the start (decision 328; else the console's raids on)
##   --regenerate                 the shifting levels laid again on this server (decision 542; else the console's regenerate on)
##   --overlay-dir=<path>         this server's own level overlay (Level.overlay_dir), a folder no other run reads:
##                                Regen lays generations there even in a marked run (541 amended (3); a tour's)
##   --test-hover=<x>,<y>         keep the cursor over that cell (for screenshots)
##   --test-click=<seconds>       after this long, left-click where the cursor is
##   --test-fullscreen=<seconds>  after this long, toggle fullscreen as F11 does
##   --test-azimuth=<degrees>     start with the view turned by this (for screenshots)
##   --test-yaw=<degrees>         3D: start with the camera yawed by this (for screenshots)
##   --test-door=<tick>           at that server tick, open or close the door the local player stands beside
##   --test-chest=take|put        walk to the nearest chest and drag its first item into the player's slots (take),
##                                or the player's first item into it (put)
##   --print-protocol             print this build's version and protocol (PROTOCOL v<x.y.z> <id>) and quit
##   --test-version=<x.y.z>       client: claim this version instead of the real one
##   --test-protocol=<s>          client: claim this build fingerprint instead of the real one
##   --test-lag=<seconds>         client: hold every order this long before sending it
##   --test-steer=<seconds>       hold-to-move with a cursor that swings a quarter turn this often
##   --test-hold-near=<s>[,route] the left button held that long, the cursor kept a diagonal cell ahead (678)
##   --test-fight=<seconds>       strike at the nearest monster this often (closing in on it), between steering
##   --test-chase=<seconds>       hold-to-move on the nearest animal as drawn (a deer first) for this long, as a
##                                cursor kept on a fleeing deer does (tools/net_chase.sh)
##   --test-walk=<keys:secs,...>  WASD: hold these keys (e.g. w:1.5,wd:1) in turn, then let go
##   --test-walk-on-wind          --test-walk starts at the local player's own wind-up (392 amended), logged
##   --test-foe=<kind>,<weapon>[,<n>]  server: each player joins with that weapon in hand and that monster 3 cells
##                                east; n (1..9) lays n of them, Foe, Foe2, ..., 8 cells apart, each a fight of its own
##                                (a kind may carry :bold, :cautious or :cowardly, its temperament; 392 amended (9))
##   --test-traits=<k>:<v>;...    server, the voice A/B only (803 amended): over a companion's rolled traits,
##                                e.g. temperament:warm and talkative
##   --test-card=<file>           server, the voice A/B only: her card is that file's text, not the model's
##   --test-arts=<art>:<m>,...    server, tests only (with --run-marker): each player joins with that weapon memory, e.g. swordplay:1,bow:0.5 (766)
##   --test-smooth                count jumps and back steps in what is drawn, frame by frame (60 fps), and report
##                                them at exit (net/smooth_meter.gd; tools/net_smooth.sh)
##
## Options are read from both the engine argument list and the user arguments
## after "--". Use the --name=value form: a bare value before "--" would be
## taken by Godot as a scene path.

enum Mode { HOST, SERVER, CLIENT }

const DEFAULT_PORT := 7777
## Seconds one reconnect attempt may stay connecting before it is closed
## and the next begun (reconnect_settled, 240 amended).
const ATTEMPT_SECONDS := 10.0
## ENet connections, including ones still waiting to authenticate.
const MAX_CLIENTS := 8
## Authenticated peers at once by default; later ones are refused.
const MAX_PLAYERS := 16
## What a peer is told when the same player joins again from elsewhere
## (decision 721); its client does not reconnect on it.
const JOINED_ELSEWHERE := "you joined from elsewhere"
## Seconds a connected peer has to send the token.
const AUTH_TIMEOUT := 5.0
## Seconds between telling a peer why it is rejected and disconnecting it.
const REJECT_GRACE := 0.25
## A token guessed at (decision 701): this many wrong or empty tokens from
## one address within TOKEN_WINDOW_SECONDS lock it out for
## TOKEN_LOCKOUT_SECONDS, its connections refused at once.
const TOKEN_TRIES := 5
const TOKEN_WINDOW_SECONDS := 600.0
const TOKEN_LOCKOUT_SECONDS := 900.0

## Server: a peer is gone, once per peer, before anything else is sent.
signal peer_left(peer: int)
## The Options' low-horizon camera toggle (decision 623) changed: the 3D
## view applies it at once.
signal camera_low_changed(low: bool)
## The Options' Gains shown changed (decision 804): Main's Gains follows.
signal gains_shown_changed(value: String)
## A peer has sent a good hello and may be given a player. Main spawns
## players on this, never on peer_connected.
signal peer_authenticated(peer: int, player_id: String, player_name: String)
## Client: the server turned this peer away and said why, just before
## disconnecting it.
signal join_rejected(reason: String, server_version: String)

## A server's status asked with query_status (decision 431), once a query:
## {ok: true, version, protocol, players, accepting, compatible (the same
## protocol, or a newer server this client could update to)}, or {ok:
## false, why} ("no answer" within 2 s).
signal status_received(address: String, port: int, result: Dictionary)

## What decides whether a client may join is protocol(), not the build
## (decision 239): a client and a server of different builds play together
## as long as what goes over the wire is the same. protocol() sees by itself:
## the RPC methods of RPC_SCRIPTS and their arguments' names; the properties
## entities, doors and ground piles replicate (GridEntity.REPLICATED,
## Door.REPLICATED, GroundPile.REPLICATED, SUBCLASS_REPLICATED); the message
## kinds (MESSAGE_KINDS); the spawn spec format (EntityFactory.SPEC_VERSION).
## Bump PROTOCOL_REVISION for a wire change it cannot see: a message's or an
## RPC's fields or their meaning, a replicated value's meaning or units, a
## spawn spec key, the order of anything sent. Not for a new spawn spec key
## or message field that older peers ignore and whose absence means today's
## behaviour (an "art" key, drawn as today's shape without it); one whose
## presence or absence changes play needs it. tests/protocol_test checks
## that every message kind, RPC script and replicated property is listed
## here. 7: a carrier's slots are 6, the pack and two hands (decision 247).
## 8: crates and carts are Cargo, their slots replicated (decision 259).
## 9: the "sky" message, the world clock; the sim's light outdoors follows
## the hour on every peer (decisions 290, 291).
## 10: a monster's alert can be FLEEING (decision 282).
## 11: the "sky" message carries the weather's overrides and climates, and
## the sim's sight, hearing and light follow the weather (decisions 307, 308).
## 12: the "sky" message carries the year (season_days, year_phase,
## year_anchor), and the sun's path, the sim's daylight and the weather's
## snow follow the season (decision 362).
## 13: "winding" is any body's, not only a monster's (moved to GridEntity),
## and its 0 ticks means a wind-up given up (decision 392).
## 14: the "counter" command (look, order, collect) rides the command RPC,
## answered by the "counter" message (decision 438).
## 15: the "offers" and "offer" verbs on the command RPC (a resident's
## offers asked for and one accepted) and the "offers" message (decision 435).
## 16: monsters and animals replicate raised and raised_tick, as players do
## (decision 455): their synchronizer's layout, unseen by the names above.
## 17: the "town" message's field entry carries the crop's look ("crop":
## sown, growing, ripe, flattened or "", decision 457).
## 18: the "map" message carries "generation", the regenerating level's
## generation the client is sent (decision 465).
## 19: a level carries fords (the "ford" legend kind, walked as floor at
## half pace) and bridges (building slot "bridge", floor over water), in the
## "terrain" message's files and the levels served (decision 505).
## 20: a level carries tall grass (the "tall_grass" legend kind, grass that
## hides, slows and is trampled), and the "grass" message tells a zone's
## trampled cells (decision 508).
## 21: a level carries slopes and rocks (the "slope" and "rock" legend
## kinds: a ramp walked as a stair, a cell walled round) in the "terrain"
## message's files and the levels served (decision 513); the "world"
## message's trade caravans carry "days", the days still to go (504 amended).
## 22: a level may carry relief.png, its ground's elevation in metres (in
## the "terrain" message's files and the levels served), and steps are
## walked by slope, uphill slower, sight over relief in metres (decision 525).
## 23: the "offers" message carries "standing" {id, title}, the offer standing
## for that player, absent if none (decision 536).
## 24: a blessed body at 0 HP is downed until downed_until, not gone; a
## channeler carries channel_of and channel_until (decision 544).
## 25: a draugr spawns from sim/draugr.gd (Draugr), and the "offers"
## message's "standing" may name a monster that talks, not only a resident
## (decision 548, and npc's side of it).
## 26: a building kind may be SOLID (building.mound): its footprint is no
## floor but its door, carried as terrain "solid" in the "terrain"
## message's files and the levels served (decision 550).
## 27: the "speech" message carries "aside", one clause of how a resident
## said the words, "" when none (336 amended).
## 28: a player carries led_by, the name of the companion leading them,
## "" when none, and led_to, where she leads them (a place id or an area);
## while led the server walks their body (decision 551 and amended); a
## companion carries bond_step, her bond's step word, and bond_why, its
## newest reason as her player reads it (decision 555).
## 29: a level may carry "waters" and "roads", curves its water and road
## cells are rasterised from on load (Curves) and the views draw from, in
## the "terrain" message's files and the levels served (decision 559).
## 29 (566, economy's side): the "town" message's buildings carry
## "progress" (0..1) while a job builds, raises or repairs one and
## "walls" (Towns.walls_up), and the message carries "awake" {map building
## code: bool}.
## 29 (562, items' side): a body's buffs may carry "speed", a share its
## steps are quicker by, which World.step_ticks reads on both sides.
## 29 (566, maps' side): a town building's wall edges stand only once its
## "walls" are up; below that its outline is open, on the server and in a
## client's prediction alike (World._open_walls).
## 29 (567): a level may carry the landmark slots (building.great_tree,
## .cairn, .standing_stone, .waystone), solid with no door, and a building's
## "variant" and "yaw", in the "terrain" message's files and the levels
## served.
## 29 (562, economy's side): the "barter" message and the "barter"/"trade"
## commands carry "resident", a maker's path, in place of "shop" for a
## barter with that maker.
## 29 (505 amended): a level's terrain "relief" keeps the water under a
## bridge, its deck's height apart in terrain "decks"; Level.walk_relief
## lays the decks back for walking, on the server and in a client alike.
## 30: a player carries charges, the resurrection charges they hold, and
## charge_room, the most they may hold (decision 573).
## 30 (566 amended, npc's side): a level may carry the work props
## (building.chopping_block, building.woodpile), solid with no door, that a
## woodcutter stands beside, in the "terrain" message's files and the levels
## served.
## 30 (576): the "world" message carries "capabilities" {companion, held:
## [{id, words, teacher}]}, what the player's companion has learned; a level
## link sealed by a mark opens for the companion's mark too (Main.party_has).
## 31 (577): the "world" message carries "focus" {companion, fight, magic,
## stealth}, the player's companion's focus in whole numbers.
## 31 (579, maps' side): building.mound is 12 x 12 (was 5 x 5): what is solid
## round it, and its door, differ on both sides.
## 31 (593): the "swing" command may carry "at" (a ground point) in place of
## "dir", and strikes whoever stands that way; new commands "signature"
## {at} and "apply_item" {slot, target}; "stance" may carry "at".
## 31 (597): every entity replicates "winded"; a winded body's steps take
## World.winded_move_scale times the ticks (levels/combat.json).
## 31 (606): GridEntity's _net_hurled RPC (World.hurl, a thing thrown down a
## line): its Items id and the cell it came down on, for the views' flight.
## 31 (602): the "telegraph" message, to a zone: {id, source, kind, shape,
## cells, from_tick, lands_tick, zone} shown, {id, landed} over.
## 32 (611): new command "make_way" {target}: your own companion beside you steps aside.
## 32 (585): level.json "ledges", terrain["ledges"] (each {curve: {points,
## tangents, tops, feet, length}, up, closed}) the views draw faces along;
## the hills' and the wilds' faces wander, so their relief differs.
## 32 (586): the "barter" message gains "fence" ("" | "day" | "night"): the
## counter's fence state, Snagfin's by day or by night (World.fence_state).
## 32 (587, economy's side): the "return" message gains "near_death" (a
## player back at once) and {all_fallen: seconds} (0 calls the wait off).
## 32 (584 amended): the "barter" message from a medicine man carries
## "care" {gold, herbs, antlers, in_care, by}; new command "retain"
## {resident, pay: "gold" | "herbs" | "antlers"}.
## 32 (591, economy's side): the "town" message gains "stage" (hamlet,
## village, town, city).
## 32 (594): place kinds "fishing" and "fort" (Level.PLACE_KINDS); a counter
## in a fort place naming its town is that town's shop.
## 32 (587, companions' side): a player carries heart, its beats a minute while
## downed (0 up); the "slow_heart" {held} and "bleed_out" commands; every
## player at 0 hp lies downed (the unblessed their last moments); a revive
## starts only when it is calm.
## 32 (601 amended): GroundPile replicates "gold" (whole gold lying on the
## cell, a count, never a thing; a pile may hold gold alone); the coin_purse
## item is gone from the catalog.
## 32 (583, items' side): the "loose" command carries "angle" (radians on
## the grid; "at" still read as a fallback); GridEntity._net_shot carries
## the point an arrow stopped at (Vector2, cell units) and what stopped it
## (&"body", &"wood", &"stone", &"ground"); a bow's verb has steps and
## damage_at; walking drawn keeps the draw at half pace.
## 32 (599, items' side): a "search" command {target: a cache chest's
## path}; a Chest carries cache and cache_place (from its props).
## 32 (488 amended, two kinds): a level may carry the "forge" and "butchery"
## kinds, and a kind's "open" outline edges, no wall and no door, which both
## sides read from the kinds file as walkable.
## 32 (591, buildings' side): a level may carry the "market" kind, open all
## round, and the set piece's "tower_room"; each kind's "stage" and "plot",
## read alike on both sides.
## 32 (589): terrain["link_cues"] [{tile, cue, facing, variant}] the views
## place a piece by, and each level link's "cue" (the big map's mark).
## 32 (591): message "clearing" {zone, whole?, cells: [[x, y, stage]]} (a
## felled cell's stage, "trunk" grown back), sent before "map" whole, and
## terrain["clearing"] (cell -> stage) the views draw.
## 33 (614): new command "give_gold" {to: a player's or your companion's path,
## amount} or {from: your companion's path, amount}: gold from purse to purse.
## 33 (614, companions' side): the world message carries "companion_gold"
## {companion, gold}: what is in her purse, for her keeper's card.
## 33 (562 amended (4)): a Resident replicates trade and person (SUBCLASS_REPLICATED),
## so a joined client's talk bar and card know who they are.
## 33 (584 amended (2)): the "barter" message's "care" gains "given" {herbs, antlers},
## the player's tally toward that hut; "retain" with herbs or antlers takes what is held.
## 33 (619): slot stacks: replicated slot_counts on Player, Companion, Chest and
## Cargo (empty while no slot holds more than one); "transfer" and "drop" take
## an optional "count"; the barter message's pack entries carry "uids" and "count".
## 34 (620): a bow's verb has spread, spread_floor and spread_settle (the
## cone of flight, Items.spread_at), read alike by a client's cone and the
## server's roll; the arrow flies a line rolled in it, not the aim.
## 34 (622): a seventh carried slot, the armour worn (Items.ARMOUR = 6, CARRIED 7):
## Player's and Companion's slots replicate seven; Player.worn and Companion.worn
## (SUBCLASS_REPLICATED), the armour's id.
## 35 (580 step 3, dungeon's side): building.burial_table, building.crypt_pillar,
## building.round_table and building.broken_table are solid (Level.SOLID): a client
## without them would walk through their cells.
## 35 (613 amended, dungeon's side): building.dwarven_forge and building.weapon_rack
## are solid and doorless (Level.SOLID, DOORLESS): both sides take their footprints
## out of the floor.
## 35 (624, economy's side): new command "town_sheet" {town}, answered by the
## new "town_sheet" message (Main.town_sheet's keys, or {town, why}).
## 35 (640, economy's side): the "folds" message {counts: {place id: sheep}}, a
## herder's fold's sheep at home, to the zone on a change and to a peer arriving.
## 35 (622, step 2): a drawn bow's step and draw time read the armour worn
## (range_steps caps the step, draw scales the ticks), alike on client and server;
## since 622 amended, no armour caps the step.
## 35 (642): buffs may hold "steady", which narrows the cone (World.spread_of)
## on client and server alike.
## 35 (626): a player and a companion replicate tending (SUBCLASS_REPLICATED):
## the name of the body it is bandaging, "" when not, for the views' kneel and ruffle.
## 35 (591 amended): the "clearing" message gains "plots" [{town, kind, use,
## rect: [x, y, w, h], facing: [dx, dy], size}] (a town's laid plots), and
## terrain["plots"] the views raise each kind on.
## 35 (621 amended): Companion.asleep (SUBCLASS_REPLICATED), true while she
## sleeps on her player's watch (Intent.SLEEP); her body lies down by it.
## 35 (629): the "greet" command takes a talking monster's path, the "offer"
## command routes his deal id to him, and the "offers" request answers for him
## (his deals in the existing "offers" message); no new kind, key or RPC.
## 35 (648, npc's side): Monster.peaceable (SUBCLASS_REPLICATED), true while a
## talking monster sits unprovoked (the draugr sets it); a client's click or E
## talks to him then and strikes otherwise.
## 35 (649, maps' side): the "clearing" message gains "gone" [plots, as
## "plots" carries them, without size]: a town's plots dropped, their
## buildings and edges taken off.
## 35 (649, economy's side): a town's stage may be "settlement" and may fall; a
## building's state in the towns' buildings may be "disrepair", "ruin" or "gone";
## the "town_sheet" message carries strain {days, of, why}.
## 35 (649, terrain's side): a "clearing" cell's "trunk" may stand on the level's
## own floor (a ruin's ground grown back), so a client keeps it and makes the cell
## void on a reload; one that forgot it would show floor there.
## 35 (649, buildings' side): a level may carry the "camp" kind, open all round
## and roofless, read alike on both sides.
## 35 (643): new message "notes" {zone, notes: [{tile: [x, y], text}]}: the
## sought's door notes of a zone, whole, with the map and when they change;
## the client reads one with E on the cell outside the door.
## 35 (490 amended, npc's side): a resident's look spec may carry "hat=<word>"
## (the bard's "bard"), a piece on pc-character's head socket; a client that does
## not know the word wears nothing new.
## 36 (661): new command "view_ready" {zone}, a client's view of the zone built
## (Main.tell_view_ready); the server ends that player's arrival shelter. An old
## client never sends it, and the shelter runs its 6 s.
## 36 (672): new command "admin" {line}, a console line from an admin's panel
## (Main._admin_from: refused with "not allowed" unless the sender is the host
## or on Net.admins); new messages "admin_reply" {line, text}, its answer, and
## "admin" {admin: true}, sent to an admin right after they join (the join's
## is_admin: only then does F10 open the panel).
## 36 (548 amended): the "offers" message may carry a talking monster's free deal
## (kind "deal", cost 0, no what.steps: the draugr's "again" for one who paid);
## an old client's panel skips it, and only the typed yes reaches it.
## 36 (649 amended (3), economy's side): the "town_sheet" message's strain may
## carry settling {days, of}: since a fall, the calm days in a row toward rising
## again.
## 36 (573 amended (3), enemy-ai's side): Monster.peaceable is true too while the
## draugr rests (silent, no deal); a click or E then hears his rest words.
## 36 (573 amended (4), enemy-ai's side): Draugr.gone, pile_at and pile_facing
## (SUBCLASS_REPLICATED): at rest he is gone (no body, holding no cell, nothing
## strikes him) and his remains lie at pile_at turned pile_facing; a click or E
## there talks to him. GridEntity.holds_cell follows gone on both sides.
## 36 (669): a bow's verb reads steps, damage_at, full, draw_min and draw_steps
## (no draw_step, no spread_settle), and a client works its step, reach, cone and
## full-strength edge from them and raised_tick (World.draw_step, range_of,
## spread_of, full_range_of) as the server does; an old client draws the wrong aim.
## 36 (659 amended, dungeon's side): building.dark_pillar is solid and doorless
## (Level.SOLID, DOORLESS), building.hatch_sealed open-air (OPEN_AIR); a level's
## "lamp_cold" marker is terrain "lamps", light with no heat in Fields on both
## sides; an old client walks through a pillar and draws no lamp.
## 36 (583 amended): raised "draw" now stands the body firm: the server takes no
## step and no walk order from a drawn body (no half-pace walk, DRAWN_TICK_SCALE
## gone) and drops its queued steps as the draw begins; an old client would
## predict drawn steps the server refuses.
## 37 (677): the lob. The "stance" command may carry "lob" (a draw aimed at the
## sky), a "lob" command {at} looses it, GridEntity.lobbing replicates
## (SUBCLASS_REPLICATED) and GridEntity._net_lobbed {to, ticks} flies it; a lob's
## draw_step starts lob_draw_min in on both sides. An old client draws no lob.
## 37 (676): Player and Companion replicate load_arms and load_body (kg, 0.1;
## SUBCLASS_REPLICATED), the server's load; a client's walk (step_ticks) and
## draw read them as the server's do, and the armour's "draw" is gone: an old
## client predicts the wrong pace and pull.
## 37 (679): a player's step into their own companion's cell swaps them on the
## tick (World._swap_with_own), and MovePrediction treats her cell as open; an
## old client predicts it blocked and is corrected.
## 38 (682): buffs may hold "heal" (1 hp a second over its ticks, the server's
## buff pass; the HUD names it).
## 39 (689): free movement's wire. New RPC World.request_free (a free body's
## input commands, FreeNet.pack_commands, unreliable) and Player.free_state
## (SUBCLASS_REPLICATED; FreeNet.pack_state: the centre, the last command
## applied, the tick, the held cell; empty on the grid). While the server's free_walk is on
## a player's client sends commands, not steps or walk orders; an old client
## sends steps the server no longer takes.
## 40 (695): a companion leading a free body (Guide) sends its owner the
## route to her heel, the "world" message's "guide_route" {companion, zone,
## path}, which their client steers; the "guide" command takes "stop"
## ("moved": their own key or click took over). An old client never steers
## it, and its player stands while she leads.
## 41 (708 amended): Companion.guide_wait (SUBCLASS_REPLICATED), her guide
## walk's pause cue (Guide.WAIT_LOOK 1 a look back, WAIT_BECKON 2 waiting
## for her player; 0 walking or not leading), for her body's beckon. The
## forced cut with 703 step 4 (the grid walk's removal) and 677 amended (2).
## 41 (677 amended (2)): a lob is a volley. GridEntity._net_lobbed carries
## {to, ticks, radius, falls}: the circle about the aimed cell and the
## points its arrows come down on, one a tick from ticks on. An old client's
## RPC no longer matches.
## 703 step 4 on the same revision: World's request_move, request_step and
## move_refused RPCs are gone and request_attack / request_shove lose their
## via list; a player walks only free (an old client's grid input is
## refused), and the snapshot's free_walk key is no more.
## 718 on the same revision: building.turf_house's bank ring (Level.BANKED)
## and furnishings (FURNISHED) are terrain "solid", and its outline's walls
## are art-walled (ART_WALLED, none drawn); an old client walks the bank and
## draws square walls round the healer's huts.
## 722 on the same revision: a carrier has 11 slots (the pack 0-3 and 7-10,
## Items.PACK_SLOTS), so "slots" and its counts are 11 long, and Locker's
## "opened" (SUBCLASS_REPLICATED) cues a player's own chest; the "equip",
## "locker", "deposit", "withdraw" and "deposit_all" commands. An old client
## draws 7 and never sends them.
## 42 (733, buildings' side): the "huts" message {states: {place id: {state,
## level}}}, the healer's huts' states (Towns.hut) to every view, on arrival
## (Main._send_towns) and on Towns.hut_changed; an old client draws every hut
## standing.
## 42 (736, buildings' side): building.market_stall is solid and doorless
## (Level.SOLID, DOORLESS) and "stall" a place kind (Level.PLACE_KINDS); an
## old client walks through Umbrage's weapon stall.
## 43 (747): Player.quest (SUBCLASS_REPLICATED), the quest its player is on
## ({} or {title, giver, items: [{name, done}], ready}, ui's tracker), and
## the fallen knight (AstralKnight, kind astral_knight) offers quest:N:ask,
## :not_yet and :turn_in; an old client shows no tracker and draws him as a
## plain monster.
## 44 (752): Monster.given_name and Monster.boss (SUBCLASS_REPLICATED), a
## named one's name ("" for one known by its kind) and whether it is a boss
## (Brand by his named row, the draugr by his kind), for ui's name and boss
## marker over it; an old client draws neither.
## Ignorable additions, no bump: the "huts" message's "empty" (759), and the
## "town" message's "threat" (762: the kind over a town, absent for none; an
## old client shows Barter and the server refuses it with a line).
## 45 (747 amended (5)): the fallen knight's quest done, his "offers" carry
## quest:N:done, his closing words alone, accept "none" (a new meaning):
## ui's window shows the words and one closing button; an old client would
## draw an empty quest button.
## 45 (764 amended): Monster.Pose.DOWN (2), a downed deer lying on its
## belly (pose was STAND or SIT only), and the "blood" message {level, add:
## [x, y, seconds left, ...], gone: [x, y, ...], full}, a wounded beast's
## trail (World.blood), on arrival and on World.blood_changed; an old
## client draws a downed deer standing and no blood.
## 45 (762 amended): Resident.sheltering (SUBCLASS_REPLICATED), its town under
## a threat: the talk bar offers no Barter on a joined client (it had no holdings).
## 46 (766): Player.art_feel (SUBCLASS_REPLICATED), weapon memory's felt value
## per art ({"swordplay": m, "bow": m}, 0..1): the sword's cycle and parry arc,
## the bow's draw and cone scale by it; an old client predicts them unpractised.
## 46 (769): Seam (class_name Seam, a mine's ore seam) spawned with its
## replicated "spent" (SUBCLASS_REPLICATED): rubble, its label "Worked-out seam".
## 47 (766 amended): the "arts" message {art: [peak, fading]}, told to its own
## player alone on a change and at spawn (World.arts_marked), for ui's
## practice bar; an old client ignores it.
## 47 (783): a creature replicates "teeter" (SUBCLASS_REPLICATED: Player, Companion,
## Monster), the way the drop lies from a rim it teeters on, ZERO standing firm.
## 47 (780 amended (2)): the "tracks" message {level, add: [x, y, seconds left, facing
## 0..7 clockwise from north, ...], gone: [x, y, ...], full}, an apex
## creature's prints (World.tracks), on arrival and on World.tracks_changed;
## and "far_cry" {creature, cry, cell}, its cry heard past sight
## (sound's Client3D.far_cry): an old client draws no prints and hears no far cry.
## 47 (771 amended (2)): the "wave" message {kind, cell: [x, y]}, a night watch's
## wave on its way (Raids.wave_coming; sound's handler): an old client hears none.
## 47 (768): the "town_sheet" message gains the town window's at, gold, pays
## {id: {gold, up_to}}, pack [{slot, uid, id, uids, count}], owed, stock [{id,
## have, enough, short, item}], build {kind, wants, fund}, regard {score, word,
## last, why}, state [{kind, ...}], asks [{kind, open, until, ...}], recent
## [{kind, id, amount}], and after a Donate paid and given; new command
## "contribute" {town, give: [uids], gold}, answered by "town_sheet".
## 48 (784 amended (2)): a Player replicates "crouched" (SUBCLASS_REPLICATED), creeping:
## World.step_ticks divides by World.crouch_pace while it is set, so a client's prediction
## agrees; an old client walks it at a walk's pace and draws it standing.
## 49 (794): a Cargo replicates "move_ticks" (its rolling steps on mine track): World.step_ticks
## gives it for a cart on track, so the views slide it at the roll's speed; an old client slides
## it at a walk's pace.
## 49 (788): Player's and Companion's slots replicate 18, the worn seven appended
## (head 11, neck 12, back 13, feet 14, rings 15 and 16, the charm 17).
## 49 (791): a Resident replicates hands, worn, down_until, downed_until (guards who fight):
## a guard's spear and mail, and a downed guard; an old client draws it bare-handed and standing.
## 49 (802): the "say" command gains an optional "to", a body's path (the townsperson
## window): the line is that body's if it hears, else nobody's; an old client sends none.
## 49 (804): new message "reward" {track, amount, words, of, at, big, step, banner, bar, gold,
## bars}, sent by Main.reward to one player for a gain (never a loss): the client's floats,
## banner and Gains log (render/gains.gd). An old client lists no "reward" kind and cannot join.
## 49 (804, maps' side): the "world" message gains "explored" {area: [have, need]}, the
## places reached of each known area's (WorldNews; ui's map count); an old client ignores it.
## 50 (802 amended (2)): the "offers" message and a maker's "barter" message carry "takes"
## [{uid, slot, what, count, raw, for {kind, name}, have, need, gold, owed}] (what that person
## would take of the pack: the townsperson window's Give tab), and a new command "give" {entity,
## uids, barter?} hands them over (Main.give; barter: re-send a maker's barter too); the item
## reward gains "worker". An old client shows no Give.
## 50 (802 amended (5)): a new server message "takers" {town, takers: {raw: {trade, name, body,
## store}}, gear?: {trade, name, body}}: who in the player's area's town takes each raw (Main.takers_of),
## sent on entering an area and when it changes (ui's pack tooltip and name-tag mark).
## 50 (793, maps' side): place kinds "trader" and "captive" (Level.PLACE_KINDS); a place may
## carry "mix" (a camp: bandit, trader, mixed), "bed" and "facing" (cells), for npc's camp
## traders and sound's camp fires. No bump (release): an old client has no use for them.
## 51 (814): place kind "perch" (Level.PLACE_KINDS; the hill cat's) and a place's "watch" (cells, its
## pounce ground); opens 51, the first wire change after v0.1.205's cut (release's).
## 51 (804 amended (3)): a Companion replicates "bond_bar" (Vector2i: her points into her bond
## step, and the step's width; 0,0 at devoted), for ui's bar on her card; an old client draws none. Shares 51 with 814.
## 51 (803 amended (2)): a Companion replicates "needs" (a Dictionary, need -> 0..1: leisure,
## adventure, wonder, faith, safety, company), for ui's bars on her card; an old client draws none.
## 51 (805 amended (3)): Player and Companion replicate "fishing" (SUBCLASS_REPLICATED):
## {state, at}, the cast's state and the float's water cell, {} when not fishing.
## 51 (789): Player and Companion replicate "aura" (SUBCLASS_REPLICATED), 0..1 to the
## hundredth, the worn charm's glow; 0 with no charm.
## 51 (807 amended (2)): "locker" takes {"keeper": the stall keeper's path} beside {"prop"}, a
## new "kit" command {"keeper"} hands his practice kit once, and "offers" carries "kit": true
## while one is owed; an old client opens lockers only at chests and shows no Kit button. Shares 51 with 814.
## 52 (821): a takes row (the "offers" and "barter" messages' "takes") for a trophy carries for
## {kind "maker", name: what it is for} and the gold paid and owed (a row that was a gift is now a
## sale), and "takers" carries "trophies" {item id: its buyer}; an old client prints "For F: 0 of 0".
## 52 (297 amended): the "town" message carries "trades", its residents' trades (sorted, each once;
## Towns.resident_trades), sent again when they change; Main.town_has_trade reads it (an old client ignores it). Shares 52 with 821.
## 52 (599 amended): opening a cache chest ("search") sends its opener a new "find" message
## {chest, place, title, rows [{id, count}], gold} and gives nothing; a new "take_find" command
## {target} gives it (hand or pack, the rest at the feet, said). An old client never sends
## take_find, so its finds stay in their chests. Shares 52 with 821 and 297 amended.
## 53 (819): a carrier's slots are 22 (Items.CARRIED): the pack's third row, 18-21
## (Items.PACK_SLOTS, 12), so "slots" and slot_items are 22 long; an old client reads 18.
## Opens 53 (release's), the first wire change after v0.1.207.
## 53 (822 step 2): a new "near" command {zone} (a client near a link to another zone on the world
## plane) and a new "near" message {zone}, sent after that zone's ground, towns and roofs; the
## server never opens the zone for it. Off until perf switches seamless crossings on: an old
## client never sends it. Shares 53 with 819.
## 53 (807 amended (5)): "offers" no longer carries "kit"; the "kit" command hands nothing (the
## practice kit retired). No new number (release): an absent optional field hides the button.
## 53 (823): Monster.max_hp replicated (SUBCLASS_REPLICATED), so a named foe's bar reads its real
## strength (NamedEnemy scales it on the server); an old client keeps the kind's base. Shares 53 with 819 and 822.
## 54 (340/379 amended): GridEntity._net_stunned carries the stun's cause (&"guarded", &"bash",
## &"broken" or &""), and a new RPC _net_bashed(direction, by) tells the one bashed; an old client
## can't take the new argument, so this bumps the number. The first wire change after v0.1.208.
## 54 (825, "hill cave rest", maps' side; shares 54 with 340/379 amended): the new "hearths" message {level, lit: [[x, y,
## ticks left]]}, a level's burning hearths, to all on a change and to a peer arriving with its
## zone's buildings; the new "hearth" command {at: [x, y]} lights one from on or beside it. The
## terrain's new "fire_rings" (Level.fire_rings_of) is the level's own on both sides.
## 54 (826, "the town pays in full"; shares 54, release): a person's takes rows and the town
## window's sheet no longer carry "owed", a gold reward is never marked "owed", and a town's
## "pays" carries no up_to; a camp trader's buys' up_to is his day's demand, not a purse.
## 55 (831, "trusted prices"; opened by economy after v0.1.209 shipped 54): "shop" and "barter"
## carry "trusted": true when their prices are a trusted player's (ui's mark), and their goods,
## offers and buys are that player's own prices.
## No new number (856 amended (1), release): "barter" after a trade may carry "sold" and "bought"
## [{id, count, gold}], and "reward" for a trade's float may carry "trade" ("bought" or "sold");
## an old client ignores both.
## No new number (release): an offer row may carry "line", its asker's short aside under the row
## (voice's words, ui's row); an old client ignores it.
## 55 also (599 amended (2), "one loot window"; release's, the one number for the wire changes
## before v0.1.210, shared with 831): "take_find" may carry "id" (one row of the find, "gold" its
## gold), after which the server sends "find" again with what is left (rows [] and gold 0
## closes it); a chest stocked from a loot table now spawns as a cache (props "cache",
## "cache_cell"), so an old client's Take all is its only take there.
## 55 (853): Resident.activity may be "sit"/"lean" (later slices more words); an old client without the word in ACTIVITIES draws no pose. No new number (release).
## 56 (819 amended, "the satchel"; opened by items after v0.1.210 shipped 55): a carrier's slots
## are 27 (Items.CARRIED): BAG (22), a worn satchel's slot, and SATCHEL_SLOTS (23-26), the pack
## row it opens, so "slots" and slot_items are 27 long; an old client reads 22.
## One number for the 11-12 cut (release): 56 is shared with items' 805 amended (11) (fishing) and
## companions' 485 amended (2) (the follow mend); each adds its own reason here as it lands, no 57.
## 56 (805 amended (11), "fishing that works"): a new "fish" command {at: [x, y]} casts at a clicked water cell; an old client never sends it.
## 485 amended (2), the follow mend (companions): Companion replicates move_ticks
## (SUBCLASS_REPLICATED), her step paced to her player's while she follows, so a client draws a
## paced step at its time; an old client draws her steps at her own quicker pace.
## 56 also (734 amended (7)): "counter"'s waiting rows may carry "effect": "kept" and "words" (the caption); an old client shows its plain box and "ready".
## 56 also (852, "the store window"; no new number, release): "offers" to a keeper may carry "points"
## {item id: words} (where what the keeper won't take goes), and a "takes" row "starter": true; an old
## client shows neither (no points, a plain row).
## 747 amended (6): Player.quest may carry "zones" [level names], the places its card shows in; an old client ignores it (draws everywhere), a new client draws everywhere without it. No new number (release).
## 859 amended (2): No new number (release): an absent "spots" draws no ghost (builder's proposal message; an old client ignores it).
## 867 amended (1): builder: a repeated "working" may carry "checking": true (Checking... while a reply's tool calls run); an old client ignores it. No new number (release).
## 885: optional "parts" on builder proposals, no new number (release): without it a client draws the "summary" string, which the server still sends whole.
## 896 (full circle, the throne; no new number, release): Player.seated "" or "throne" (SUBCLASS_REPLICATED, seen by protocol()); a "throne" command {at: [x, y]} an old server ignores (the click walks).
## 896 also (the altar; no new number, release's rule): AstralKnight.remains_laid (SUBCLASS_REPLICATED, seen by protocol()); an "altar" command {at: [x, y]} an old server ignores (the click walks).
## 57 (882, "dusk follows the sky"; release's number, shared with ui's narration change, the first to
## land sets it): the sim's dark follows a sun of -5.9 degrees, not -1 (DayNight.TWILIGHT_LOW -12,
## TWILIGHT_HIGH 10), so wolves turn bold, the hill cat reaches and hiding in the dark begin then; an
## old client would draw night about 27 game minutes before the server's dark.
## 57 also (427 amended (1), "the game's narration reads as narration"; no bump, 57 is on the box with v0.1.214): a "party" line from
## the speaker "Server" is the game's own narration and a new client shows it as plain dim text (no name, no [party]); the true
## notices (the restart warnings, an admin's word to all) are sent from the speaker "Notice". Mixed pairs are not refused: an
## old client shows a "Notice" line as "[party] Notice:", a new client shows an old server's warning as narration.
## 911: a same-frame respawn keeps its name; the despawn precedes the spawn; an old client draws the fade as before. No new number (release).
## 911: a player's spawn "look" always carries seed= (kept in his record; an old client honours a seed= word already, so it draws the same face, and adopts nothing). No new number (release).
## 58 (928, "the draw is one snap"; release's number): the hunting bow's verb in levels/items.json is now a
## 3-tick nock, a 1-tick pull to full (step 0, full power, reach 9) and an aim that closes the cone 20 to 4 degrees
## by tick 10, with a 2-tick loose_recover after a snap loose (step 0; the server's alone) and the hold's drain from the aimed step (drain_from 1). Both
## sides derive the step, the cone, the reach and the pull from that catalog and the replicated raised/raised_tick, so
## an old client would draw the old slow pull, its weak early steps and the old cone and range rings against a new
## server's shots.
## 59 (811 amended (8), the Mughouse shell; release's number): Level.parse lays a building whose "inside" names a level
## (the wilds' I1) solid but its links' and door's inside cells, out of the floor and into terrain "solid". Both sides
## parse the level, so an old client would still walk its own prediction into the 76 cells the server holds solid,
## at the inn's door.
## 780 amended (38) (the old grey's told bite): a "telegraph" may carry kind "bite" (his target's one cell, for his lead); an old client draws its cell only. No new number (release).
## 951 (a first fight, enemy-ai): a "telegraph" may carry kind "stab" (a told lead's one cell, any row with "tells"); an old client draws its cell only. No new number (release).
## No new number (419 amended (11), release): a look may carry hair "tail" and beard "long" (PersonLook.PLAYER_CHOICES); an old client draws its seeded pick, an old server drops the word.
## 733 amended (2): a "huts" entry may carry "rack": [laid, need] and "rack_cell": [x, y] (healers.rack.on, a hut not standing or under a mend), and a new command "hut_give" {hut, count}; an old client ignores both keys and draws the hut as before, an old server drops the command. No new number (release).
## 946 amended (3) (an inside's noon, environment): a level may carry a noon of its own (the day-ambient key, Level.level_from), drawn only (Client3D; nothing under sim/, net/, server/, builder/ or main.gd reads it beyond Level.level_from's pass-through); a floor without it draws its pack's level.json noon, else 0.70; it rides an overlaid level's terrain message whole. 946 amended (4) (the ground floor's noon, environment): the day-floor key is the same, drawn only, passed through by Level.level_from alone. No new number (release).
## 60 (689 amended (14), a free body's command count kept across a re-join; release's number): a client's new own body
## counts its commands on from its last + FreeNet.Own.COUNT_GAP (1024), not from 1, and the server starts a placed body's
## count at its connection's last taken + World.FREE_FLOOR_GAP (512). The message shapes are the same, but an old client
## counts from 1 after every travel, near-death return or room rebuild, and a new server drops those commands as taken
## till they pass the floor: about 17 s or more standing still after each.
## 430 amended (1) (a client older than the server updates at join): a hello may carry "stay": true; an old server ignores it, and a new server turns an older client away on the same protocol as "client out of date" unless it says stay or is on loopback. No new number (release).
## 986 (TASK 77, Umbrage's shelf): a "barter" pack row may carry "refused": "<why>" (a unit that counter will not take whatever its kind's price: starter gear, grave goods but at the fence by night); an old client ignores it and shows the price, the server refuses the sale as before. No new number (release).
## 986 also (TASK 77 tail): a shop counter's "barter" may carry "points" {item id: words}, as "offers" has since 852 (where what that counter won't take goes); an old client ignores it, a new client with an old server says its own "won't take that" line. No new number (release).
## 1001 also (TASK 98, road walks): a "word:" plea's "what" may carry "place" and "trade"; an older side ignores them, and a newer client without them draws the old row.
## 1002 also (TASK 98, road walks): a "Give toward ..." offer's "what" may carry "fund" {"have", "need"} (gold); an older side ignores it, and a newer client without it draws the old row.
## 61: a level carries wet ground (the "wet" legend kind, grass to the sim and drawn as marsh) in the "terrain" message's files and the levels served (decision 1004).
const PROTOCOL_REVISION := 61
## The scripts whose RPCs are part of the wire.
const RPC_SCRIPTS: Array[String] = ["res://net/net.gd", "res://sim/world.gd", "res://sim/grid_entity.gd", "res://sim/monster.gd"]
## Every kind of message (message, message_to, broadcast, broadcast_to).
const MESSAGE_KINDS: Array[String] = [
	"admin",
	"admin_reply",
	"arts",
	"barter",
	"blood",
	"builder",
	"chat",
	"clearing",
	"counter",
	"death",
	"far_cry",
	"find",
	"folds",
	"grass",
	"hearths",
	"huts",
	"map",
	"near",
	"notes",
	"offers",
	"party",
	"return",
	"reward",
	"roofs",
	"shop",
	"sky",
	"speech",
	"takers",
	"telegraph",
	"terrain",
	"town",
	"town_sheet",
	"tracks",
	"wave",
	"world",
]
## Properties entity subclasses add with replicate().
const SUBCLASS_REPLICATED: Array[String] = [
	"activity",
	"addressing",
	"ailing",
	"ailments",
	"alert",
	"art_feel",
	"asleep",
	"aura",
	"body",
	"bond_bar",
	"bond_step",
	"bond_why",
	"boss",
	"buffs",
	"channel_of",
	"channel_until",
	"charge_room",
	"charges",
	"crouched",
	"down_until",
	"downed_until",
	"emit_light",
	"fishing",
	"free_state",
	"given_name",
	"gone",
	"guide_wait",
	"hands",
	"heart",
	"keeper_peer",
	"led_by",
	"led_to",
	"load_arms",
	"load_body",
	"lobbing",
	"max_hp",
	"mending",
	"move_ticks",
	"needs",
	"opened",
	"peaceable",
	"person",
	"pile_at",
	"pile_facing",
	"pose",
	"quest",
	"raised",
	"raised_tick",
	"remains_laid",
	"seated",
	"sheltering",
	"slot_counts",
	"slot_notes",
	"slots",
	"spent",
	"teeter",
	"tending",
	"trade",
	"worn",
]
const SETTINGS_FILE := "settings.cfg"
## First launch: half the 3840x2160 base, windowed.
const DEFAULT_WINDOW_SIZE := Vector2i(1920, 1080)
const WINDOW_SAVE_DELAY := 0.5
const UNKNOWN_VERSION := "0.0.0"
## The identity a host run from the project uses, so its state persists too.
const DEV_PLAYER_ID := "dev-host"
const DEFAULT_NAME := "Player"
const MAX_NAME_LENGTH := 24
## The bodies a player or companion may wear (decision 388), the first the default.
const BODIES: Array[StringName] = [&"male", &"female"]
## The longest look a player's settings may carry (tidy_look).
const MAX_LOOK_LENGTH := 160

## From version.txt at the project root. Sent on join; must match the server.
var version := UNKNOWN_VERSION

var mode := Mode.HOST
var address := "127.0.0.1"
var port := DEFAULT_PORT
## The address a server or host listens on (--bind), or "" for every one.
var bind_address := ""
## Snapshot file for the authority, or "" for none.
var state_path := ""
## Localhost TCP port for console commands, or 0 for none.
var admin_port := 0
## UDP status port (decision 431): a server answers there only when given
## (--status-port); a client asks there (--status-port, settings
## status_port=), else at the game port + 2 (ServerStatus.port_for).
var status_port := 0
var _status_responder: ServerStatus.Responder
## [ServerStatus.Query, game port] waiting for an answer.
var _status_queries: Array[Array] = []
## Read console commands from stdin. Always on for --server.
var console := false
## OpenAI-compatible chat endpoint and model for companion minds, from
## --llm-url / --llm-model or PSYKINETIC_LLM_URL / PSYKINETIC_LLM_MODEL.
## The URL defaults to a local Ollama's native endpoint; a model must be
## named for the language-model mind to be used at all.
const DEFAULT_LLM_URL := "http://127.0.0.1:11434/api/chat"
var llm_url := DEFAULT_LLM_URL
var llm_model := ""
## Her voice on an endpoint and model of its own (a bigger model on a
## bigger card, say), from --voice-url / --voice-model or
## PSYKINETIC_VOICE_URL / PSYKINETIC_VOICE_MODEL; "" for the same as
## --llm-url / --llm-model. Stances and the instruction check stay there.
var voice_url := ""
var voice_model := ""
## The mind log's file ("" for none); see MindLog. A dedicated server
## writes /var/lib/psykinetic/mind.log by default when that directory is
## there. --mind-why asks the minds for their reason as well.
const DEFAULT_MIND_LOG := "/var/lib/psykinetic/mind.log"
var mind_log_path := ""
## --map=<name>: the zone new players start in ("" for the default map).
var map_name := ""
## --day-minutes=<m>, --hour=<h>: the world clock's day length and hour,
## set at boot over the snapshot's (DayNight); 0 and -1 keep it.
var day_minutes := 0.0
var start_hour := -1.0
## --weather=<kind>: the weather every region starts in ("" for the clock's).
var start_weather := ""
## --season=<name>, --season-days=<n>: the season to start in ("" for the
## clock's) and a season's length (0 keeps it).
var start_season := ""
var season_days := 0
## --edit=<name>: run the level editor on that map instead of the game.
var edit_map := ""
## --world-map: the world map editor (editor/world_map_view) instead of the game.
var world_map := false
## --edit-size=<w>x<h>: a new map's size in cells.
var edit_size := LevelMap.NEW_SIZE
## Builder mode (BuilderHost), server/host: --builders=<id,id> (or
## PSYKINETIC_BUILDERS) the player ids allowed to build besides a host's
## own player; --builder-stub answers with StubClaude instead of the API
## (no key needed); --builder-model, --builder-effort, --builder-max-cost
## (dollars per request) for Claude. It needs ANTHROPIC_API_KEY or the stub.
var builders: PackedStringArray = []
## The admin panel (decision 672), server: --admins=<id,id> (or
## PSYKINETIC_ADMIN_IDS, kept in the box's own /etc/psykinetic/env, never the
## repo) the player ids whose panel commands run, besides a host's own
## player; empty, none. Logged as a count only, never an id.
var admins: PackedStringArray = []
var builder_stub := false
## --builder-inline (933): builder mode's heavy ask steps run on the main thread as before 933,
## not on a worker; release's switch on the box, read at each ask's start, if a server ever dies in an
## ask. Off (threads on) by default.
var builder_inline := false
## --test-temple-day (404 amended): today everyone's temple day, for
## playtest's tours; honoured only beside --run-marker (Main._test_temple_day),
## else one ERROR and ignored, so a stray flag on the box is loud.
var test_temple_day := false
## --test-hp (786): the admin verb "hp <player> <n>", for playtest's tours
## (a fall forced beside a wolf); honoured only beside --run-marker
## (Main.hp_verb_allowed), else one ERROR at start and the verb unknown.
var test_hp := false
## --test-companion (786 amended (2)): the admin verbs "companion
## rod|bond|camp|explore <player>", for playtest's voice runs; honoured only
## beside --run-marker (Main.hp_verb_allowed), else one ERROR at start and the
## verbs answer "not on this server".
var test_companion := false
## The lawspeaker (decision 448), server only: --lawspeaker=<haiku|sonnet|opus|off>
## (or PSYKINETIC_LAWSPEAKER) turns his daily rulings on through the Claude
## API (ANTHROPIC_API_KEY, as the builder); off by default, and the box stays
## off unless Jeff turns it on. --lawspeaker-players lets players' words into
## his requests (an outside API).
var lawspeaker := "off"
var lawspeaker_players := false
## Where the server writes the proposals list for Jeff (decision 458) after a
## round that proposes: --proposed=<path>; the box's default when its folder
## is there; "" writes nothing (clients, tests).
const DEFAULT_PROPOSED := "/var/lib/psykinetic/proposed.md"
var proposed_path := ""
var _proposed_given := false
var builder_model := ClaudeClient.DEFAULT_MODEL
var builder_effort := "medium"
var builder_max_cost := 1.0
var _mind_log_given := false
## Where the companions' transcripts go ("" for none); see Transcript.
const DEFAULT_TRANSCRIPTS := "/var/lib/psykinetic/transcripts"
var transcripts_dir := ""
var _transcripts_given := false
var mind_why := false
## --perception: "list", "grid" or "both" (Companion.perception).
const PERCEPTIONS: Array[String] = ["list", "grid", "both"]
var perception := "list"
## --no-companions: players get no companion (tests of other things, or ops).
var companions := true
## --still-monsters: no monster idles or notices anyone (they stand where
## they are and leave the players be), for tests that stage what they need in
## a real level (Monster.idling, Monster.noticing): without it, test_room's
## imps hunted net_test's players under load.
var still_monsters := false
## --no-player-reset turns this off: any player may rebuild the room with R.
## On while the game is only being tested; the console's reset always works.
var player_reset := true

## Server-to-everyone notices that are not sim state: ("speech", {entity, text}).
signal message_received(kind: String, data: Dictionary)
## Join token. Never written anywhere in the repo; see server/env.example.
var token := ""
## Where the token came from: "credential", "env", "flag", or "" (none),
## said once as a server starts ("[net] token from ..."), never the token.
var token_source := ""
## Who this client says it is. From settings.cfg, --player-id/--name, or
## for a project host the dev id.
var player_id := ""
var player_name := DEFAULT_NAME
## The body this client's player wears (BODIES; decision 388): settings.cfg
## "body", chosen in the options panel, sent with the join, so a change shows
## from the next join.
var player_body: StringName = &"male"
## Server only: the body each player id asked for when it joined.
var _bodies: Dictionary[String, StringName] = {}
## The look this client's player chose beside their body (PersonLook's
## words, tidy_look; decision 439): settings.cfg "look", chosen in the
## options panel's Character section, sent with the join like the body.
var player_look := ""
## Server only: the look each player id asked for when it joined.
var _looks: Dictionary[String, String] = {}
## Server only: peers told to go that have not yet gone.
var _leaving: Dictionary[int, bool] = {}
## Server only: peers dropped early (see _drop) whose ENet disconnect event
## is still to come.
var _dropped: Dictionary[int, bool] = {}
## Server only: authenticated peer -> its player_id.
var _authenticated: Dictionary[int, String] = {}
## Server (701): each address's wrong or empty tokens lately (msec ticks),
## and the addresses locked out, till when (msec ticks).
var _token_misses: Dictionary[String, Array] = {}
var _locked_out: Dictionary[String, int] = {}
## True when an exported build has no settings file and must ask for one.
var needs_setup := false
## Which client view Main shows: "2d" or "3d". Nothing on a server.
var renderer := "3d"
## --renderer was on the command line; it wins over the settings file.
var _renderer_given := false
## The settings file's renderer= as written ("" for no line), written back
## as it was so that a --renderer run does not change the file.
var _settings_renderer := ""
## How the local player is driven, and which keys and buttons do anything:
## "click" (click to move, Q/E turn) or "wasd" (WASD walks, the mouse aims,
## a middle drag turns). Like renderer: settings controls=, --controls.
var controls := "click"
var _controls_given := false
var _settings_controls := ""
## The window as the settings file has it: its windowed size and whether it
## is fullscreen. Applied at start, kept up to date, saved with the rest.
var window_size := DEFAULT_WINDOW_SIZE
var fullscreen := false
## The 3D camera's resting view in degrees (a multiple of Client3D.ORBIT_STEP,
## 0..360), kept with the window settings; --test-yaw for a run.
var camera_yaw := 0.0
## The 3D camera's wheel zoom, a factor on its default size, kept with the
## yaw.
var camera_zoom := 1.0
## The low-horizon camera (decision 623): settings.cfg camera=low|high. On
## in a player's build unless camera=high was chosen by hand (623 amended,
## Jeff 2026-10-28: "new players shouldnt have to find that in options");
## off in the editor and tests, which have no settings file.
var camera_low := false
## Outdoors the 3D camera turns by itself to keep the player in view
## (decision 801, Client3D's CameraTurn): settings.cfg camera_turn=on|off,
## on unless off was chosen (the Options' Display).
var camera_turn := true
## The 3D camera's overhead view (decision 671, W/S): settings.cfg
## camera_overhead=on|off, off by default.
var camera_overhead := false
## The HUD's list of controls shown (H toggles it); settings.cfg hints=on|off,
## off by default since the context hint (ui's step 3) says what the keys do.
var hints := false
## settings.cfg hp_bars= (0 turns them off), and the volumes, 0..1, each a
## bus's (Sfx.VOLUME_SETTINGS) but master's: master_volume=, sfx_volume=,
## voice_volume=, ambience_volume=, ui_volume=, music_volume=.
var hp_bars := true
var master_volume := 1.0
var sfx_volume := 1.0
var voice_volume := 1.0
var ambience_volume := 1.0
var ui_volume := 1.0
var music_volume := 1.0
## A volume changed (set_volume): Sfx sets the buses again.
signal volumes_changed
## The 3D view's anti-aliasing (decision 385): settings.cfg antialias=,
## one of ANTIALIAS, on the root viewport (set_antialias). SMAA by default:
## at 1080p it takes the steps off every edge, textures' too, where MSAA 2x
## leaves them, for nothing measured on the desktop; MSAA 4x is there for
## thin limbs, FXAA for a weak card.
const ANTIALIAS: Array[String] = ["off", "fxaa", "smaa", "msaa4"]
var antialias := "smaa"
## The interface's size (the root's content scale, ui_scale=), the text size
## (the theme's font sizes, text_scale=) and the colour set (colours=,
## "normal" or "distinct"; UiTheme.COLOUR_SETS), the Options' accessibility
## rows (decision 453).
var ui_scale := 1.0
var text_scale := 1.0
var colours := "normal"
## The first-time talk hint was shown (hinted_talk=on).
var hinted_talk := false
## How much of a gain is shown (decision 804, Gains): "all", "quiet" (no
## banners, softer cues) or "log" (the Gains log alone); settings.cfg
## gains=, "all" by default.
var gains_shown := "all"
## settings.cfg screenshot_dir=: where F12's screenshots go (decision 538; Jeff's
## NAS folder), "" for the game's own user://screenshots. Kept as any
## unknown key is.
var screenshot_dir := ""
## The first screenshot's hint (the folder) has been shown (hinted_shot=on).
var hinted_shot := false
## How far round the player a grown forest's crowns are seen through
## (GrownTrees, decision 467; Jeff: "larger circle, probably even most of
## visible screen"): a share of the view's half-height, to the middle of its
## soft edge. settings.cfg see_through= (0.2 to 1.5), read only, so it is
## tried without a build; the file keeps it.
var see_through := 0.8
const VOLUME_SETTINGS: Array[String] = ["master_volume", "sfx_volume", "voice_volume", "ambience_volume", "ui_volume", "music_volume"]
## The quick phrases, keys 1-4; settings.cfg phrase1= ... phrase4=.
const DEFAULT_PHRASES: Array[String] = ["With me!", "Stay back!", "Get them!", "Fall back!"]
var phrases: Array[String] = DEFAULT_PHRASES.duplicate()
## Lines of the settings file that save_settings does not write itself,
## key -> value as read, written back as they were.
var _settings_kept: Dictionary = {}
## The keys save_settings writes; everything else in the file is kept.
## camera_pitch was written by older builds and is no longer: listed so
## that a rewrite drops it.
const WRITTEN_SETTINGS: Array[String] = ["address", "port", "token", "player_id", "name", "display_delay",
	"window_width", "window_height", "window_mode", "camera_yaw", "camera_pitch", "camera_zoom",
	"renderer", "controls", "phrase1", "phrase2", "phrase3", "phrase4", "hints", "body", "look"]
## Saves the window settings a moment after the last resize, not on each.
var _window_save: SceneTreeTimer
var _mode_given := false
var _settings_override := ""
var _test_version := ""
## Client: set by Main after a cancelled or failed update, so the next hello
## says `stay` and an older build plays on as it is (430 amended (1)).
var stay := false
## Client: whether the last hello said `stay` (the first says it when
## SelfUpdate.cannot gives a reason): a turning away after one that did is
## final, one after one that did not may be answered with a stay.
var stay_sent := false
## --test-update: a client says no `stay` of its own accord (so a test can be
## turned away), and a server turns older clients away on this machine's
## own loopback too.
var test_update := false
## --print-protocol: print this build's version and protocol and quit (the
## release flow compares them with the box's: decision 239).
var print_protocol := false
## Client: the build the server runs, as its "map" message says ("" until
## then). It may differ from this one's with the same protocol (decision 239).
var server_version := ""
var _test_protocol := ""
var _protocol := ""
## True once an ENet peer is in place. False means offline single-player.
var online := false

## This peer's id: 1 on the server, host and offline; ENet's id on a client.
## Cached because a closed ENet peer can no longer be asked.
var local_id := 1

var test_move := Vector2i.ZERO
var test_contest_tile := Vector2i.ZERO
var test_contest_tick := 0
var test_reset_tick := 0
## --test-die-travel=<tick>,<zone> (server): Main._run_test_die_travel.
var test_die_travel: PackedStringArray = []
## Tests only (914): while true, broadcast_to keeps each send as [peers, kind, data] in
## test_sends, so a test sees what a joined peer (not this one) is sent.
var test_keep_sends := false
var test_sends: Array[Array] = []
## --test-builder=<x>,<y>,<w>,<h>:<request>: once the local player is in,
## builder mode asks that for that area (for screenshots of the ghost).
var test_builder := ""
## --test-exit-after-ask / --test-exit-after-answer (885 amended (1), ui-design's joined stills): seconds
## from --test-builder's ask going, or its answer coming, to the quit and its screenshot; 0, none.
var test_exit_after_ask := 0.0
var test_exit_after_answer := 0.0
var test_exit_after := 0.0
var test_exit_on := ""
var test_minimap := false
## --test-ui-cost: the interface's per-frame cost printed at exit (UiCost).
var test_ui_cost := false
## --menu: the main menu first, whatever the mode (MainMenu).
var show_menu := false
## --practice (decision 673): this process is the practice hall's own host.
var practice := false
const PRACTICE_MAP := "practice"
const PRACTICE_PORT := DEFAULT_PORT + 73
## --test-show: HUD panels opened once the local player is in (Main._run_test_show).
var test_show: PackedStringArray = []
## --raids: raid groups on from the start (World.raid_groups; the console can too).
var raids := false
## --regenerate: the shifting levels regenerate on this server (Regen, decision
## 542; the console can too). Off, a marked level stays as it is: tests, and
## any server not asked, never write a generation.
var regenerate := false
## --overlay-dir=<path>: this server's own level overlay (541 amended (3)):
## Level.overlay_dir is set to it, so Regen.overlay_safe holds in a run with
## --run-marker (a laptop tour's, 828 amended (8)) and generations are laid
## there, never in the shared user://levels/. "" when not given.
var overlay_dir_given := ""
var test_wait_players := 0
## --test-herds=<n>: n mixed herds (deer, rabbits, boar, wolves) put in each
## outdoor zone the server builds, for benches with wildlife before economy's
## herds place any (Main._test_herds). 0: none.
var test_herds := 0
var test_hold_tick := 0
var test_hold_orders := 0
## Players admitted since start, for --test-wait-players.
var _admitted_ever := 0
## The peers that ordered on --test-hold's tick.
var _hold_senders := {}
## When the sim began to wait for a test hold (msec), -1 when it is not.
var _hold_since := -1
var screenshot_path := ""
var test_hover_tile := Vector2i(-1, -1)
var test_click_after := 0.0
var test_fullscreen_after := 0.0
var test_azimuth := 0.0
var test_yaw := 0.0
var _test_yaw_given := false
var test_door_tick := 0
var test_chest := ""
var test_lag := 0.0
## Server: how often the tick clock goes to clients, 10 (each tick) or 20
## (each half tick too); --tick-send-hz. The sim stays at 10 Hz.
var tick_send_hz := 10
var test_steer := 0.0
## --test-fight: seconds between strikes at the nearest monster.
var test_fight := 0.0
## --test-chase: seconds of chasing the nearest animal as drawn.
var test_chase := 0.0
## --test-hold-near: seconds of the left button held with the cursor kept
## still on screen a diagonal cell ahead of the body (Jeff's repro, 678);
## ",route" walks it as routes, without the steer; "angle=D" (degrees on the
## grid, 45 a diagonal), "far=C" (cells from the body, 1.41 a diagonal cell)
## and "flip=S" (the cursor swung behind after S seconds; Jeff on v0.1.177:
## "i can move cursor behind me and character keeps going").
var test_hold_near := 0.0
## --test-latency=N (the coordinator's ask; Jeff on v0.1.179: "movement
## isn't right yet"): N rounds of a start from standing, a turn mid-walk and
## a stop, each timed from the input to the first frame that shows it, with
## its parts (Main._run_test_latency); the controls' scheme picks keys or
## clicks; ",hold" (--test-latency=N,hold) holds the left button with the
## cursor three cells off the body, as Jeff steers, and lets go to stop.
var test_latency := 0
var test_latency_hold := false
## --test-latency=N,kick (with a server's --test-kicks): N pushes taken while
## walking free, each drawn frame watched for the view going back against the
## slide (a rubber band) and its biggest move (Main._run_lat_kicks).
var test_latency_kick := false
## --test-kicks=S,v,v... (a server, 688 amended (2)): every S seconds each
## player walking free is pushed back across its way, at the speeds given in
## turn (2 if none), as blows do.
var test_kicks := 0.0
var test_kick_speeds: Array[float] = []
var test_hold_angle := 45.0
var test_hold_far := sqrt(2.0)
var test_hold_flip := 0.0
## --test-smooth: Main measures what it draws (net/smooth_meter.gd).
var test_smooth := false
## --test-click-log: every left click says what it picked and where the pointer was (Main's "[click] pointer" line, 935 amended (8)); off in play.
var test_click_log := false
## --test-walk: [{"keys": "wd", "seconds": 1.0}, ...]
var test_walk: Array[Dictionary] = []
## --test-walk-on-wind: the walk waits for the local player's own wind-up.
var test_walk_on_wind := false
## --test-foe: [monster kind, weapon, count, "around", "held"] each joining
## player is given (Main.test_foe_plan reads them; kinds and hands may join
## several with "+", 392 amended (7); "held" waits for the admin verb "foes
## <player>", 392 amended (8)), or empty.
var test_foe: PackedStringArray = []
## --test-visitor=pedlar (711 amended (2), test only): Main._test_visitor_comes brings a pedlar to each town
## with a pedlar's stand at boot, with --test-hp beside a --run-marker; "" for none.
var test_visitor := ""
## --test-tells (net_test's tell phase): the server prints each told move it
## sends (Main._tell_telegraph: its zone's peers and the joined ones), a client
## each it gets and each end (Main._on_telegraph).
var test_tells := false
## --test-face-trips=<tick> (server; net_test's face phase, decision 911):
## Main._run_test_face_trips. -1: off.
var test_face_trips := -1
## --test-face (client; the same phase): Main._test_face prints its own
## player's face at each build and the face Options shows.
var test_face := false
## The voice A/B only (decision 803 amended): traits laid over a companion's
## roll (--test-traits), and a card that stands in for the written one
## (--test-card). Never on the box.
var test_traits: Dictionary = {}
var test_card := ""
## --test-arts: {art: memory} each joining player starts with (766), or empty;
## honoured only beside --run-marker (Main._test_arts).
var test_arts: Dictionary = {}

## Tick times, bandwidth, corrections: see NetStats.
var stats := NetStats.new()
## --max-players=<n>: authenticated peers at once (MAX_PLAYERS unless said);
## twice as many connections may wait to authenticate.
var max_players := MAX_PLAYERS
## Server: what each client is sent, by nearness to its player (Interest).
var interest := Interest.new()
var _traffic_at_msec := 0


func _enter_tree() -> void:
	version = _read_version()
	if OS.get_environment("PSYKINETIC_LLM_URL") != "":
		llm_url = OS.get_environment("PSYKINETIC_LLM_URL")
	llm_model = OS.get_environment("PSYKINETIC_LLM_MODEL")
	voice_url = OS.get_environment("PSYKINETIC_VOICE_URL")
	voice_model = OS.get_environment("PSYKINETIC_VOICE_MODEL")
	if OS.get_environment("PSYKINETIC_LAWSPEAKER") != "":
		lawspeaker = OS.get_environment("PSYKINETIC_LAWSPEAKER").strip_edges().to_lower()
	if OS.get_environment("PSYKINETIC_BUILDERS") != "":
		_set_option("--builders", OS.get_environment("PSYKINETIC_BUILDERS"))
	if OS.get_environment("PSYKINETIC_ADMIN_IDS") != "":
		_set_option("--admins", OS.get_environment("PSYKINETIC_ADMIN_IDS"))
	if OS.get_environment("PSYKINETIC_MIND_WHY") in ["1", "true", "on", "yes"]:
		mind_why = true
	if OS.get_environment("PSYKINETIC_PERCEPTION") != "":
		_set_option("--perception", OS.get_environment("PSYKINETIC_PERCEPTION"))
	_token_from_env()
	_parse_args()
	if print_protocol:
		print("PROTOCOL v%s %s" % [version, protocol()])
		get_tree().quit.call_deferred()
		return
	if not _mode_given:
		_apply_settings()
	_apply_renderer_setting()
	set_antialias(antialias, false)  # The default, with no settings file.
	_apply_window_settings()
	if mode == Mode.SERVER and not _mind_log_given and DirAccess.dir_exists_absolute(DEFAULT_MIND_LOG.get_base_dir()):
		mind_log_path = DEFAULT_MIND_LOG
	if mode == Mode.SERVER and not _transcripts_given and DirAccess.dir_exists_absolute(DEFAULT_TRANSCRIPTS.get_base_dir()):
		transcripts_dir = DEFAULT_TRANSCRIPTS
	if mode == Mode.SERVER and not _proposed_given and DirAccess.dir_exists_absolute(DEFAULT_PROPOSED.get_base_dir()):
		proposed_path = DEFAULT_PROPOSED
	if player_id.is_empty():
		# A client run from the command line gets a throwaway id; a host or
		# server run from the project is always the same dev player.
		player_id = new_uuid() if mode == Mode.CLIENT else DEV_PLAYER_ID
	player_name = tidy_name(player_name)


## A random UUID v4, as a player identity. From a generator of its own,
## seeded by the process, the time and the global one: two clients came up
## with one id from the global generator alone (net_test, 2026-10-20 and -25).
static func new_uuid() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash([OS.get_process_id(), Time.get_unix_time_from_system(), randi()]) << 32) \
			^ hash([Time.get_ticks_usec(), randi(), OS.get_process_id()])
	var bytes := PackedByteArray()
	bytes.resize(16)
	for i in 16:
		bytes[i] = rng.randi() & 0xFF
	bytes[6] = (bytes[6] & 0x0F) | 0x40
	bytes[8] = (bytes[8] & 0x3F) | 0x80
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [
		hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20, 12)]


static func tidy_name(raw: String) -> String:
	var tidy := raw.strip_edges().substr(0, MAX_NAME_LENGTH)
	return tidy if not tidy.is_empty() else DEFAULT_NAME


## A body as BODIES has it: anything but "female" is male (an older client
## sends none).
static func tidy_body(raw: Variant) -> StringName:
	return &"female" if str(raw).strip_edges().to_lower() == "female" else &"male"


## Whether [param look] names its seed (decision 911): a look without one is
## seeded by the server once, and a client adopts what comes back.
static func look_seeded(look: String) -> bool:
	return look.begins_with("seed=") or " seed=" in look


## [param look]'s "seed=N" word, or "" if it has none.
static func look_seed_word(look: String) -> String:
	for word in look.split(" ", false):
		if word.begins_with("seed="):
			return word
	return ""


## This client's own player arrived wearing [param look] (its record's, which
## the server seeds once: decision 911). While the look kept here has no seed
## (they never picked one), it becomes that look, kept, so Options shows the
## face they wear; once it has a seed, never: a player who picked keeps theirs.
func adopt_look(look: String) -> void:
	var tidied := tidy_look(look)
	if look_seeded(player_look) or not look_seeded(tidied):
		return
	player_look = tidied
	save_view_settings()
	print("[net] look adopted from the server: %s" % player_look)


## A player's look as the game keeps it (decision 439; it comes from any
## client and goes to every other): only the words a player may choose
## (PersonLook.PLAYER_CHOICES), each once, with a value it knows (a seed
## a whole number in range), at most MAX_LOOK_LENGTH long; the rest dropped.
static func tidy_look(raw: Variant) -> String:
	var kept: Array[String] = []
	var said := {}
	for word in str(raw).substr(0, MAX_LOOK_LENGTH * 2).split(" ", false):
		var pair := word.split("=")
		if pair.size() != 2 or said.has(pair[0]) or not PersonLook.PLAYER_CHOICES.has(pair[0]):
			continue
		var choices: Array = PersonLook.PLAYER_CHOICES[pair[0]]
		var known := pair[1] in choices if not choices.is_empty() else (pair[1].is_valid_int() and pair[1].length() <= 10 and int(pair[1]) >= 0)
		if known:
			said[pair[0]] = true
			kept.append(pair[0] + "=" + pair[1])
	return " ".join(kept).substr(0, MAX_LOOK_LENGTH)


## Server side: the look [param id] asked for when it joined this run (this
## host's own player: its setting); "" if none.
func asked_look(id: String) -> String:
	if _looks.has(id):
		return _looks[id]
	return player_look if id == player_id else ""


## Server side: the body [param id] asked for when it joined this run (this
## host's own player: its setting); &"" if it has not joined since the server
## started, so its record keeps the one it had.
func asked_body(id: String) -> StringName:
	if _bodies.has(id):
		return _bodies[id]
	return player_body if id == player_id else &""


## Server side: the player_id an authenticated peer presented, or "".
func player_of(peer: int) -> String:
	return _authenticated.get(peer, "")


func _read_version() -> String:
	var text := FileAccess.get_file_as_string("res://version.txt").strip_edges()
	if text.is_empty():
		push_warning("[net] version.txt missing; reporting %s" % UNKNOWN_VERSION)
		return UNKNOWN_VERSION
	return text


## Where the client settings file lives: next to the exe in an exported
## build, wherever --settings points, or nowhere ("") in a project run.
func settings_path() -> String:
	if _settings_override != "":
		return _settings_override
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join(SETTINGS_FILE)
	return ""


## No mode on the command line: join from settings.cfg if there is one, ask
## for one in an exported build, otherwise host.
func _apply_settings() -> void:
	var path := settings_path()
	if path == "":
		return
	if not FileAccess.file_exists(path):
		needs_setup = true
		mode = Mode.CLIENT
		return
	var settings := _read_settings(path)
	configure_client(settings.get("address", address), int(settings.get("port", str(port))),
			settings.get("token", ""))
	player_name = tidy_name(settings.get("name", DEFAULT_NAME))
	player_body = tidy_body(settings.get("body", ""))
	player_look = tidy_look(settings.get("look", ""))
	# display_delay (ticks) was written by older builds, always, so a new
	# default could never reach anyone: it is dropped, and only a hand-written
	# display_delay_ms (kept as it is, never written) counts.
	var delay := str(settings.get("display_delay_ms", ""))
	if delay.is_valid_float():
		World.display_delay_ticks = clampf(delay.to_float() / 1000.0 * World.TICK_RATE, 0.0, 10.0)
	player_id = str(settings.get("player_id", "")).strip_edges()
	if player_id.is_empty():
		# First run with a hand-written file: give it an identity and keep it.
		player_id = new_uuid()
		save_settings(address, port, token, player_name)
		print("[net] gave %s a new player id" % path)
	print("[net] using %s" % path)


## renderer= and controls= from the settings file, unless given on the
## command line: only "2d" picks the 2D view, only "wasd" WASD. Also
## hp_bars=, master_volume= and sfx_volume=, and every line the game does
## not write itself, to keep.
func _apply_renderer_setting() -> void:
	var path := settings_path()
	if path != "" and FileAccess.file_exists(path):
		var settings := _read_settings(path)
		_settings_renderer = str(settings.get("renderer", ""))
		if not _renderer_given and _settings_renderer != "":
			renderer = renderer_from(_settings_renderer)
		_settings_controls = str(settings.get("controls", ""))
		if not _controls_given and _settings_controls != "":
			controls = controls_from(_settings_controls)
		if status_port == 0 and str(settings.get("status_port", "")).is_valid_int():
			status_port = str(settings["status_port"]).to_int()
		apply_view_options(settings)


## hp_bars=, the volumes (VOLUME_SETTINGS), art_placeholders= and
## art_labels= (ArtKit) from [param settings], and the lines to keep. A
## volume is held to 0..1; a bad one keeps the default.
func apply_view_options(settings: Dictionary) -> void:
	hp_bars = str(settings.get("hp_bars", "1")).strip_edges().to_lower() not in ["0", "false", "off", "no"]
	ArtKit.show_placeholders = _setting_on(settings, "art_placeholders")
	ArtKit.show_labels = _setting_on(settings, "art_labels")
	for key in VOLUME_SETTINGS:
		set(key, _volume(settings.get(key, ""), float(get(key))))
	set_antialias(str(settings.get("antialias", antialias)).strip_edges().to_lower(), false)
	phrases = phrases_from(settings)
	_settings_kept.clear()
	for key: String in settings:
		if key not in WRITTEN_SETTINGS:
			_settings_kept[key] = settings[key]


## A yes-or-no line of [param settings], off unless it says so.
static func _setting_on(settings: Dictionary, key: String) -> bool:
	return str(settings.get(key, "0")).strip_edges().to_lower() in ["1", "true", "on", "yes"]


## phrase1= ... phrase4= from [param settings], each cut to a chat line's
## length; a missing or empty one is its default.
static func phrases_from(settings: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for i in DEFAULT_PHRASES.size():
		var text := str(settings.get("phrase%d" % (i + 1), "")).strip_edges().left(200)
		out.append(text if not text.is_empty() else DEFAULT_PHRASES[i])
	return out


static func _volume(text: Variant, otherwise: float) -> float:
	var value := str(text).strip_edges()
	return clampf(value.to_float(), 0.0, 1.0) if value.is_valid_float() else otherwise


## "wasd" is WASD; anything else is click-to-move.
static func controls_from(value: String) -> String:
	return "wasd" if value.strip_edges().to_lower() == "wasd" else "click"


## "2d" is the 2D view; anything else is the 3D one.
static func renderer_from(value: String) -> String:
	return "2d" if value.strip_edges().to_lower() == "2d" else "3d"


## The window as the settings file last saw it, applied before the first
## frame; the defaults where there is no file. Nothing on a server or in
## tests (headless). Resizes and F11 from then on are saved back.
func _apply_window_settings() -> void:
	if DisplayServer.get_name() == "headless" or mode == Mode.SERVER:
		return
	var path := settings_path()
	if path != "" and FileAccess.file_exists(path):
		var settings := _read_settings(path)
		var width := str(settings.get("window_width", ""))
		var height := str(settings.get("window_height", ""))
		if width.is_valid_int() and height.is_valid_int() and width.to_int() > 0 and height.to_int() > 0:
			window_size = Vector2i(width.to_int(), height.to_int())
		fullscreen = str(settings.get("window_mode", "")) == "fullscreen"
		camera_yaw = saved_yaw(str(settings.get("camera_yaw", "")), camera_yaw)
		camera_zoom = saved_zoom(str(settings.get("camera_zoom", "")), camera_zoom)
		var see := str(settings.get("see_through", ""))
		if see.is_valid_float():
			see_through = clampf(see.to_float(), 0.2, 1.5)
		hints = str(settings.get("hints", "off")) == "on"
	if _test_yaw_given:
		camera_yaw = test_yaw
	var window := get_window()
	window.size = window_size
	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.move_to_center()
	window.size_changed.connect(_on_window_size_changed)
	_apply_access_settings()


## ui_scale=, text_scale= and colours= from the settings file, applied
## before the first frame (the colours before any panel loads).
func _apply_access_settings() -> void:
	var path := settings_path()
	if path != "":
		camera_low = true  # 623 amended: low unless the file says camera=high.
	if path != "" and FileAccess.file_exists(path):
		var settings := _read_settings(path)
		var scale := str(settings.get("ui_scale", ""))
		if scale.is_valid_float():
			ui_scale = clampf(scale.to_float(), 0.5, 2.0)
		var text := str(settings.get("text_scale", ""))
		if text.is_valid_float():
			text_scale = clampf(text.to_float(), 0.5, 2.0)
		var set := str(settings.get("colours", "normal"))
		if UiTheme.COLOUR_SETS.has(set):
			colours = set
		camera_low = camera_low_from(str(settings.get("camera", "")))
		camera_overhead = str(settings.get("camera_overhead", "")).strip_edges() == "on"
		camera_turn = str(settings.get("camera_turn", "on")).strip_edges() != "off"
		hinted_talk = str(settings.get("hinted_talk", "off")) == "on"
		var gains := str(settings.get("gains", "all")).strip_edges()
		if gains in Gains.SHOWN:
			gains_shown = gains
		screenshot_dir = str(settings.get("screenshot_dir", "")).strip_edges()
		hinted_shot = str(settings.get("hinted_shot", "off")) == "on"
		Keys.read(settings)  # key_<action>= (decision 453).
	set_ui_scale(ui_scale, false)
	set_text_scale(text_scale, false)
	set_colours(colours, false)


## The Options' Interface size: the root's content scale (every panel is laid
## out in canvas units, so one number sizes them all).
func set_ui_scale(value: float, save := true) -> void:
	ui_scale = clampf(value, 0.5, 2.0)
	if DisplayServer.get_name() != "headless" and get_tree() != null and get_tree().root != null:
		get_tree().root.content_scale_factor = ui_scale
	if save:
		_settings_kept["ui_scale"] = "%.2f" % ui_scale
		save_view_settings()


## The Options' Text size: the theme's font sizes (UiTheme.apply_text_scale).
func set_text_scale(value: float, save := true) -> void:
	text_scale = clampf(value, 0.5, 2.0)
	UiTheme.apply_text_scale(text_scale)
	if save:
		_settings_kept["text_scale"] = "%.2f" % text_scale
		save_view_settings()


## The one-time talk hint shown (Main), remembered.
func set_hinted_talk(value: bool) -> void:
	hinted_talk = value
	save_view_settings()


## The first screenshot's hint shown (decision 538), kept in settings.cfg.
func set_hinted_shot(value: bool) -> void:
	hinted_shot = value
	_settings_kept["hinted_shot"] = "on" if value else "off"
	save_view_settings()


## A key rebound in the Options (Keys.bind) and the bindings saved.
func set_key(action: String, keycode: int) -> void:
	Keys.bind(action, keycode)
	save_view_settings()


## The Options' Colours: the meaning colours' set (UiTheme.apply_colours;
## shown in full from the next start).
func set_colours(value: String, save := true) -> void:
	if not UiTheme.COLOUR_SETS.has(value):
		return
	colours = value
	UiTheme.apply_colours(value)
	if save:
		_settings_kept["colours"] = value
		save_view_settings()


## The Options' Gains shown (decision 804): "all", "quiet" or "log",
## written as gains=.
func set_gains_shown(value: String, save := true) -> void:
	if value not in Gains.SHOWN:
		return
	gains_shown = value
	gains_shown_changed.emit(value)
	if save:
		_settings_kept["gains"] = value
		save_view_settings()


## The overhead view (671) as W/S or a committed peek left it, written as
## camera_overhead=on or off.
func set_camera_overhead(value: bool) -> void:
	camera_overhead = value
	_settings_kept["camera_overhead"] = "on" if value else "off"
	save_view_settings()


## The Options' Camera: the low-horizon trial (decision 623) on or off,
## applied to the 3D view at once (camera_low_changed) and written as
## camera=low or camera=high.
func set_camera_low(value: bool, save := true) -> void:
	var changed := value != camera_low
	camera_low = value
	if changed:
		camera_low_changed.emit(value)
	if save:
		_settings_kept["camera"] = "low" if value else "high"
		save_view_settings()


## The Options' camera turning (801) on or off, written as camera_turn=.
func set_camera_turn(value: bool) -> void:
	camera_turn = value
	_settings_kept["camera_turn"] = "on" if value else "off"
	save_view_settings()


## camera= as read from the settings file (623 amended): low unless it says
## high. Only the Options' toggle writes the line, so a missing one (never
## touched, or a build before the toggle) gets the new default.
static func camera_low_from(text: String) -> bool:
	return text.strip_edges() != "high"


## camera_yaw= as read from the settings file: the yaw as it was left
## (671 amended: a free turn rests anywhere), 0..360. [param otherwise]
## for a missing or bad value.
static func saved_yaw(text: String, otherwise: float) -> float:
	if not text.strip_edges().is_valid_float():
		return otherwise
	# Through Client3D, not fposmod here: Net calling into Client3D keeps that
	# script (and its static materials) alive until Net goes; without a call
	# the scenes segfaulted at quit (671 amended).
	return Client3D.wrapped_yaw(text.to_float())


## camera_zoom= as read from the settings file: held to the wheel's range
## (an older build's wider zoom comes back at its nearer end).
## [param otherwise] for a missing or bad value.
static func saved_zoom(text: String, otherwise: float) -> float:
	if not text.strip_edges().is_valid_float():
		return otherwise
	return clampf(text.to_float(), minf(Client3D.ZOOM_MIN, Client3D.LOW_ZOOM_MIN), Client3D.ZOOM_MAX)


## F11: borderless fullscreen at the monitor's native size, or back to the
## window as it was.
func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	var window := get_window()
	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.size = window_size
		window.move_to_center()
	_save_window_settings()


## Remembers the windowed size (fullscreen is the monitor's, not a choice)
## and saves it once the resizing settles.
func _on_window_size_changed() -> void:
	var window := get_window()
	if window.mode != Window.MODE_WINDOWED or window.size == window_size:
		return
	window_size = window.size
	if _window_save != null and _window_save.time_left > 0.0:
		return
	_window_save = get_tree().create_timer(WINDOW_SAVE_DELAY)
	_window_save.timeout.connect(_save_window_settings)


## Rewrites the settings file with the window and the view as they are,
## where there is one (never before the setup screen has written it).
func save_view_settings() -> void:
	_save_window_settings()


func _save_window_settings() -> void:
	var path := settings_path()
	if path != "" and FileAccess.file_exists(path):
		save_settings(address, port, token, player_name)


## Plain key=value lines; blank lines, comments and [sections] are ignored.
func _read_settings(path: String) -> Dictionary:
	var settings := {}
	for line in FileAccess.get_file_as_string(path).split("\n"):
		line = line.strip_edges()
		if line.is_empty() or line.begins_with("#") or line.begins_with(";") or line.begins_with("["):
			continue
		var equals := line.find("=")
		if equals > 0:
			settings[line.substr(0, equals).strip_edges()] = line.substr(equals + 1).strip_edges()
	return settings


## The volume [param key] (one of VOLUME_SETTINGS) at [param value], held
## to 0..1 and applied to the buses; with [param save], written to the
## settings file (kept as any line the game does not write itself), else
## only when the next save comes (a slider writes when let go).
func set_volume(key: String, value: float, save := true) -> void:
	if key not in VOLUME_SETTINGS:
		return
	set(key, clampf(value, 0.0, 1.0))
	_settings_kept[key] = "%.2f" % float(get(key))
	volumes_changed.emit()
	if save:
		save_view_settings()


## The 3D view's anti-aliasing at [param value] (one of ANTIALIAS; another
## keeps what it is), on the root viewport: off, FXAA or SMAA (screen space,
## a pass over the frame) or MSAA 4x. With [param save], written to the
## settings file (kept as any line the game does not write itself).
func set_antialias(value: String, save := true) -> void:
	if value not in ANTIALIAS:
		return
	antialias = value
	var viewport := get_viewport()
	if viewport != null:
		viewport.msaa_3d = Viewport.MSAA_4X if value == "msaa4" else Viewport.MSAA_DISABLED
		viewport.screen_space_aa = {"fxaa": Viewport.SCREEN_SPACE_AA_FXAA,
			"smaa": Viewport.SCREEN_SPACE_AA_SMAA}.get(value, Viewport.SCREEN_SPACE_AA_DISABLED)
	if save:
		_settings_kept["antialias"] = value
		save_view_settings()


## The options' Controls section: click-to-move or WASD, written to
## settings.cfg as controls= (read again at the next start as before).
func set_controls(value: String, save := true) -> void:
	controls = controls_from(value)
	_settings_controls = controls
	if save:
		save_view_settings()


## The options' controls list on or off (as H does), written as hints=.
func set_hints(shown: bool, save := true) -> void:
	hints = shown
	if save:
		save_view_settings()


## The options' Window choice: fullscreen or windowed, as F11 toggles.
func set_fullscreen(value: bool) -> void:
	if value != fullscreen:
		toggle_fullscreen()


## The options' Resolution choice: the windowed size, applied now when the
## window is windowed, and remembered as the size fullscreen comes back to.
func set_window_size(size: Vector2i) -> void:
	if size.x <= 0 or size.y <= 0:
		return
	window_size = size
	var window := get_window()
	if window != null and not fullscreen and DisplayServer.get_name() != "headless":
		window.size = size
		window.move_to_center()
	_save_window_settings()


## Writes the settings file, keeping (or minting) this client's player id.
## False if it cannot.
func save_settings(new_address: String, new_port: int, new_token: String,
		new_name: String) -> bool:
	var path := settings_path()
	if path == "":
		return false
	if player_id.is_empty():
		player_id = new_uuid()
	player_name = tidy_name(new_name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("[net] cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(("address=%s\nport=%d\ntoken=%s\nplayer_id=%s\nname=%s\n"
			+ "window_width=%d\nwindow_height=%d\nwindow_mode=%s\ncamera_yaw=%d\ncamera_zoom=%.3f\n") % [
		new_address, new_port, new_token, player_id, player_name,
		window_size.x, window_size.y, "fullscreen" if fullscreen else "windowed", roundi(camera_yaw), camera_zoom])
	if _settings_renderer != "":
		file.store_string("renderer=%s\n" % _settings_renderer)
	if _settings_controls != "":
		file.store_string("controls=%s\n" % _settings_controls)
	for i in phrases.size():
		file.store_string("phrase%d=%s\n" % [i + 1, phrases[i]])
	file.store_string("hints=%s\n" % ("on" if hints else "off"))
	file.store_string("body=%s\n" % player_body)
	if hinted_talk:
		file.store_string("hinted_talk=on\n")
	for line: String in Keys.lines():
		file.store_string(line + "\n")
	if player_look != "":
		file.store_string("look=%s\n" % player_look)
	for key: String in _settings_kept:
		file.store_string("%s=%s\n" % [key, _settings_kept[key]])
	file.close()
	return true


func configure_client(new_address: String, new_port: int, new_token: String) -> void:
	mode = Mode.CLIENT
	address = new_address
	port = new_port
	token = new_token
	needs_setup = false


## Round trip time to the server in milliseconds, as measured by ENet.
## 0 on the server, the host, offline, and before a client has connected.
func rtt_ms() -> float:
	if mode != Mode.CLIENT or not online:
		return 0.0
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null or enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return 0.0
	var server := enet.get_peer(1)
	if server == null:
		return 0.0
	return server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)


## ENet's packet throttle, held at its top (847, the walking jump): ENet sends an unreliable
## packet with the throttle's chance in PACKET_THROTTLE_SCALE and drops the rest, and by its
## default it lowers the throttle on any ack slower than its last measure allows. One slow tick
## at a join (a zone waking) left some clients' throttle at 0 for seconds: every move they sent
## (World.request_free, unreliable) was dropped, and the next one through put them back cells.
## Our traffic is too small to congest anything, so the throttle never falls (deceleration 0)
## and is back at its top on the next ack (acceleration the whole scale); the interval stays
## ENet's own.
const THROTTLE_INTERVAL_MS := 5000
const THROTTLE_ACCELERATION := ENetPacketPeer.PACKET_THROTTLE_SCALE
const THROTTLE_DECELERATION := 0


## [param link]'s throttle held at its top (847): ENet's throttle_configure(interval,
## acceleration, deceleration), which also tells the far end, so either side's call covers both
## directions; both make the call (a client of an older build is covered by the server's).
static func steady_throttle(link: ENetPacketPeer) -> void:
	if link != null:
		link.throttle_configure(THROTTLE_INTERVAL_MS, THROTTLE_ACCELERATION, THROTTLE_DECELERATION)


## The ENet link to [param peer] (1: the server, from a client), or null when the
## multiplayer peer is not ENet's or has no such peer.
func _enet_link(peer: int) -> ENetPacketPeer:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	return enet.get_peer(peer) if enet != null else null


## The same in sim ticks, capped so a bad reading cannot stall reconciliation.
func rtt_ticks() -> float:
	# --test-lag stands in for a longer way to the server, so it counts.
	return minf((rtt_ms() / 1000.0 + test_lag) * World.TICK_RATE, 10.0)


## Server: polls the network itself, so that a peer whose ENet link is
## already closing is dropped from the multiplayer before the replication
## pass of the same frame. ENet frees a peer's channels the moment either
## side starts a disconnect (its reset_queues), up to a round trip before
## Godot's disconnect event; a send in that window logs "Unable to send
## packet on channel 0, max channels: 0". The tree's own poll is off on
## the authority (see start) and done here: the ENet poll first, then any
## listed peer with no channels is told to the multiplayer as gone, which
## sends nothing, then the multiplayer's poll (packets, replication).
## Net's _process runs before every other node's, so the RPCs sent this
## frame never see the peer either.
func _process(_delta: float) -> void:
	_poll_status()
	if online and mode == Mode.CLIENT and stats.log_due():
		print("[net] client: rtt %d ms, %s" % [roundi(rtt_ms()), stats.client_text()])
	if not online or not is_authority():
		return
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return
	stats.record_frame(roundi(Performance.get_monitor(Performance.TIME_PROCESS) * 1000000.0))
	var now := Time.get_ticks_msec()
	if now - _traffic_at_msec >= 1000 and enet.host != null:
		_traffic_at_msec = now
		stats.record_traffic(roundi(enet.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)),
				roundi(enet.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)))
	if not multiplayer.get_peers().is_empty() and stats.log_due():
		print("[net] server: %d peers; %s" % [multiplayer.get_peers().size(), stats.server_text()])
	enet.poll()
	for peer in multiplayer.get_peers():
		var link := enet.get_peer(peer)
		if link == null or link.get_channels() == 0:
			_drop(peer)
	multiplayer.poll()


## Server: forgets [param peer] at the multiplayer level before ENet
## reports it gone, by raising the peer's disconnect itself; the real
## event later is swallowed (see _on_peer_disconnected).
func _drop(peer: int) -> void:
	multiplayer.multiplayer_peer.emit_signal("peer_disconnected", peer)
	_dropped[peer] = true


func _notification(what: int) -> void:
	# Leave cleanly when the window is closed so the other side sees it at once.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()


## The authority gate used by every mutation: multiplayer.is_server(), except
## that a process started as a client is never the authority. That matters
## before it connects and after its connection closes, when is_server() would
## either say yes (offline peer) or fail (closed ENet peer), and a mirror must
## never start simulating.
func is_authority() -> bool:
	if mode == Mode.CLIENT:
		return false
	# A server or host whose peer is closed (shutting down, or never opened)
	# is simply offline: still the only authority there is. A closed ENet peer
	# cannot even be asked is_server(), so settle it here.
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return true
	return multiplayer.is_server()


## Server (701): a wrong or empty token from [param address] at
## [param now] (msec ticks): TOKEN_TRIES of them within TOKEN_WINDOW_SECONDS
## lock it out for TOKEN_LOCKOUT_SECONDS. The log names the count, never the
## address. Whether this one locked it out.
func token_missed(address: String, now: int) -> bool:
	var misses: Array = _token_misses.get(address, []).filter(func(at: int) -> bool:
		return now - at < TOKEN_WINDOW_SECONDS * 1000.0)
	misses.append(now)
	_token_misses[address] = misses
	if misses.size() < TOKEN_TRIES:
		return false
	_token_misses.erase(address)
	_locked_out[address] = now + roundi(TOKEN_LOCKOUT_SECONDS * 1000.0)
	print("[net] an address locked out for %d s after %d wrong tokens in %d s (%d locked out now)" % [
		roundi(TOKEN_LOCKOUT_SECONDS), misses.size(), roundi(TOKEN_WINDOW_SECONDS), _locked_out.size()])
	return true


## Server (701): whether [param address] is locked out at [param now]
## (msec ticks); a lockout run out is forgotten.
func token_locked(address: String, now: int) -> bool:
	if not _locked_out.has(address):
		return false
	if now < _locked_out[address]:
		return true
	_locked_out.erase(address)
	return false


## Whether an older client of [param peer] is turned away to update (430
## amended (1)): not one on this machine's own loopback, a run's own build
## and its own server (a laptop's tour or still), unless --test-update.
func _turns_away_older(peer: int) -> bool:
	return test_update or not ServerStatus.is_loopback(_peer_address(peer))


## Server side: has [param peer] sent the right token? The authority itself
## always has.
func is_peer_authenticated(peer: int) -> bool:
	return peer == local_id or _authenticated.has(peer)


## The hello a client sends right after it connects: {token, version,
## player_id, name, protocol}. On the server, the same protocol (whatever
## the build: decision 239), the right token (if one is required) and an id
## nobody else is using let the peer in; anything else gets it told why and
## disconnected. A different protocol is "client out of date" when the
## server's build is newer, "server out of date" when the client's is, and
## "build mismatch" when they claim the same build. Since 430 amended (1) a
## client of an older build is "client out of date" on the same protocol too,
## unless its hello says `stay` (a game that cannot or will not update) or it
## is on this machine.
@rpc("any_peer", "call_remote", "reliable")
func authenticate(hello: Dictionary) -> void:
	if not is_authority():
		return
	var peer := multiplayer.get_remote_sender_id()
	if peer == 0 or _authenticated.has(peer):
		return
	var offered := str(hello.get("token", ""))
	var client_version := str(hello.get("version", ""))
	var client_protocol := str(hello.get("protocol", ""))
	var id := str(hello.get("player_id", "")).strip_edges()
	var player_name_given := tidy_name(str(hello.get("name", "")))
	var why := "client v%s protocol %s, server v%s protocol %s" % [
		client_version, client_protocol if client_protocol != "" else "none", version, protocol()]
	if client_protocol != protocol() and newer_version(version, client_version):
		_reject(peer, "client out of date", why)
	elif client_protocol != protocol() and newer_version(client_version, version):
		_reject(peer, "server out of date", why)
	elif client_protocol != protocol():
		# Same version number, different build: what goes over the wire differs.
		_reject(peer, "build mismatch: this client and the server are different builds of v%s" % version, why)
	elif newer_version(version, client_version) and not bool(hello.get("stay", false)) and _turns_away_older(peer):
		# 430 amended (1): the same protocol, but an older build whose game
		# can update itself is sent to fetch this one (a client that will not
		# or cannot says `stay` and plays as it is).
		_reject(peer, "client out of date", why)
	elif token != "" and offered != token:
		_reject(peer, "authentication failed", "empty token" if offered == "" else "wrong token")
		token_missed(_peer_address(peer), Time.get_ticks_msec())
	elif id.is_empty() or id.length() > 64:
		_reject(peer, "authentication failed", "bad player id")
	elif reserved_id(id, mode):
		_reject(peer, "authentication failed", "reserved player id")
	elif _authenticated.size() >= max_players and not id in _authenticated.values():
		_reject(peer, "server full")
	else:
		if client_version != version:
			print("[net] peer %d is v%s, the server v%s: the same protocol %s, so it plays" % [
				peer, client_version, version, protocol()])
		if _replace_stale(id):
			# The old body is freed at the frame's end: its name (Player<n>)
			# is the new one's.
			await get_tree().process_frame
			if not peer in multiplayer.get_peers() or _authenticated.has(peer):
				return
		_bodies[id] = tidy_body(hello.get("body", ""))
		_looks[id] = tidy_look(hello.get("look", ""))
		_admit(peer, id, player_name_given)


## Server: the peer that holds [param id] already, if any, let go so a new
## join of that id comes in (decision 721: the newest wins; a dropped link
## the server has not timed out yet locked its player out). It is told
## JOINED_ELSEWHERE (its client does not reconnect on it) and forgotten
## at once, its leave run now (Main saves the record and takes the body), so
## the new peer's player comes from the fresh record. Whether one was.
func _replace_stale(id: String) -> bool:
	var replaced := false
	for old: int in _authenticated.keys():
		if _authenticated[old] != id:
			continue
		print("[net] replaced a stale peer")
		if not old in multiplayer.get_peers():
			_authenticated.erase(old)
			continue
		# Told first (queued), forgotten now, its link closed once the word
		# has had REJECT_GRACE to go out; ENet's own event then is swallowed.
		rejected.rpc_id(old, JOINED_ELSEWHERE, version)
		_drop(old)
		var link := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(old)
		get_tree().create_timer(REJECT_GRACE).timeout.connect(func() -> void:
			if link != null and link.is_active():
				link.peer_disconnect())
		replaced = true
	return replaced


## Whether a remote hello may not claim [param id] in [param run_mode]
## (691): on a dedicated server, the dev host's own fixed id
## (DEV_PLAYER_ID), which nobody plays from outside, so nobody can claim
## the record and rights it holds.
static func reserved_id(id: String, run_mode: int) -> bool:
	return run_mode == Mode.SERVER and id == DEV_PLAYER_ID


func _on_peer_connected(peer: int) -> void:
	steady_throttle(_enet_link(peer))  # 847.
	if token_locked(_peer_address(peer), Time.get_ticks_msec()):
		_reject(peer, "too many wrong tokens: try again later", "locked out", false)  # 701: no address in the log.
	elif _authenticated.size() >= max_players:
		_reject(peer, "server full")
	else:
		# Even without a token the peer must say hello, so its version is checked.
		get_tree().create_timer(AUTH_TIMEOUT).timeout.connect(_on_auth_timeout.bind(peer))


func _on_auth_timeout(peer: int) -> void:
	if online and peer in multiplayer.get_peers() and not _authenticated.has(peer):
		_reject(peer, "authentication failed", "nothing sent in %d s" % roundi(AUTH_TIMEOUT))


func _on_peer_disconnected(peer: int) -> void:
	if _dropped.has(peer):
		# ENet's own event for a peer already dropped early.
		_dropped.erase(peer)
		return
	_authenticated.erase(peer)
	_leaving.erase(peer)
	peer_left.emit(peer)


func _admit(peer: int, id: String, player_name_given: String) -> void:
	_authenticated[peer] = id
	_admitted_ever += 1
	if test_wait_players > 0 and _admitted_ever <= test_wait_players:
		# 724 amended (3): when each of a test's players got in, for perf (net_test prints it).
		print("[test] player %d of %d in at %d ms" % [_admitted_ever, test_wait_players, Time.get_ticks_msec()])
	print("[net] peer %d authenticated as %s (%s) (%d of %d)" % [
		peer, player_name_given, Companion.tag(id), _authenticated.size(), max_players])
	peer_authenticated.emit(peer, id, player_name_given)


## Server, tests only: whether the sim waits this frame. --test-wait-players
## starts the clock when the test's players are all in, and --test-hold keeps
## [param tick] until every contestant's order is in, so a test counts in
## ticks from the same start and a contest's orders land on one tick, however
## slowly each process starts on a loaded machine. Each gives up after a while:
## TEST_WAIT_PLAYERS_MS for the players (724 amended (3): at 60 s a client
## started late on a loaded machine joined after the sim had begun, and phase
## 3's contest went off without him), TEST_HOLD_MS for the orders.
const TEST_WAIT_PLAYERS_MS := 180000
const TEST_HOLD_MS := 20000


func test_holds(tick: int) -> bool:
	if test_wait_players > 0 and _admitted_ever < test_wait_players:
		if _held("for %d players" % test_wait_players, TEST_WAIT_PLAYERS_MS):
			return true
		test_wait_players = 0
	elif test_hold_tick > 0 and tick == test_hold_tick and _hold_senders.size() < test_hold_orders:
		if _held("at tick %d for %d orders" % [test_hold_tick, test_hold_orders], TEST_HOLD_MS):
			return true
		test_hold_tick = 0
	elif _hold_since >= 0:
		print("[test] the sim goes on at tick %d" % tick)
		_hold_since = -1
	return false


## Whether a test hold waits on: false once it has waited [param max_msec].
func _held(what: String, max_msec: int) -> bool:
	if _hold_since < 0:
		_hold_since = Time.get_ticks_msec()
		print("[test] the sim waits %s" % what)
	if Time.get_ticks_msec() - _hold_since < max_msec:
		return true
	print("[test] gave up waiting %s" % what)
	_hold_since = -1
	return false


## Server: [param peer] ordered its player on [param tick] (for --test-hold).
func test_note_order(peer: int, tick: int) -> void:
	if test_hold_tick > 0 and tick == test_hold_tick:
		_hold_senders[peer] = true


## [param reason] is what the player sees; [param detail] is for the log.
func _reject(peer: int, reason: String, detail := "", show_address := true) -> void:
	print("[net] rejected peer %d%s (%s)" % [
		peer, " from %s" % _peer_address(peer) if show_address else "", reason if detail == "" else detail])
	# Tell it why first. Disconnecting at once would drop that packet, so
	# give the message a moment to go out, then disconnect gracefully (an
	# outright cut leaves the peer in the multiplayer list for good). From
	# the disconnect on the peer is listed but cannot be sent to; it is
	# marked as leaving so sends this frame skip it (sendable_peers), and
	# the next frame's poll drops it (see _process).
	rejected.rpc_id(peer, reason, version)
	get_tree().create_timer(REJECT_GRACE).timeout.connect(func() -> void:
		if online and peer in multiplayer.get_peers():
			_leaving[peer] = true
			multiplayer.multiplayer_peer.disconnect_peer(peer))


## Server: is [param peer] being disconnected (still listed, not sendable)?
func is_leaving(peer: int) -> bool:
	return _leaving.has(peer)


## Server: the peers an RPC may go to now: every connected peer whose
## link is whole and that is not being disconnected. Broadcasts go peer
## by peer through this.
func sendable_peers() -> Array[int]:
	var peers: Array[int] = []
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	for peer in multiplayer.get_peers():
		if _leaving.has(peer):
			continue
		if enet != null:
			var link := enet.get_peer(peer)
			if link == null or link.get_channels() == 0:
				continue
		peers.append(peer)
	return peers


@rpc("authority", "call_remote", "reliable")
func rejected(reason: String, server_version: String) -> void:
	print("[net] %s (server %s, this client %s)" % [reason, server_version, claimed_version()])
	join_rejected.emit(reason, server_version)


## A fingerprint of everything that goes over the wire: the replicated
## properties, the RPC methods, the spawn spec format, and a hand-bumped
## revision. Two builds with the same version.txt but different fingerprints
## cannot talk to each other, and the server says so instead of letting the
## client fall over on the first packet it does not understand.
func protocol() -> String:
	if _protocol.is_empty():
		var parts: Array[String] = [
			"rev%d" % PROTOCOL_REVISION, "spec%d" % EntityFactory.SPEC_VERSION]
		parts.append_array(GridEntity.REPLICATED)
		parts.append_array(Door.REPLICATED)
		parts.append_array(GroundPile.REPLICATED)
		parts.append_array(SUBCLASS_REPLICATED)
		parts.append_array(MESSAGE_KINDS)
		for path in RPC_SCRIPTS:
			parts.append_array(rpc_signatures(load(path) as Script))
		_protocol = "|".join(parts).sha256_text().left(12)
	return _protocol


## [param script]'s RPC methods, each with its arguments' names
## ("_net_tick(tick)"), sorted: what protocol() takes of it.
static func rpc_signatures(script: Script) -> Array[String]:
	var out: Array[String] = []
	var config: Variant = script.get_rpc_config()
	if not config is Dictionary:
		return out
	var args := {}
	for method: Dictionary in script.get_script_method_list():
		var names: Array[String] = []
		for arg: Dictionary in method.get("args", []):
			names.append(str(arg.get("name", "")))
		args[str(method["name"])] = ",".join(names)
	for method: Variant in config.keys():
		out.append("%s(%s)" % [method, args.get(str(method), "")])
	out.sort()
	return out


## Whether version [param a] ("0.1.140") is newer than [param b]; one that
## does not read as numbers is older than any that does.
static func newer_version(a: String, b: String) -> bool:
	var left := a.split(".")
	var right := b.split(".")
	for i in maxi(left.size(), right.size()):
		var x := int(left[i]) if i < left.size() and left[i].is_valid_int() else -1
		var y := int(right[i]) if i < right.size() and right[i].is_valid_int() else -1
		if x != y:
			return x > y
	return false


## What this client tells the server it is: the real version, unless a test
## hook says otherwise.
func claimed_version() -> String:
	return _test_version if _test_version != "" else version


func _peer_address(peer: int) -> String:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return "?"
	var packet_peer := enet.get_peer(peer)
	return packet_peer.get_remote_address() if packet_peer != null else "?"


## Server: tells every peer (and itself) something that is not sim state.
func broadcast(kind: String, data: Dictionary) -> void:
	if kind not in MESSAGE_KINDS:
		push_error("[net] message kind %s is not in Net.MESSAGE_KINDS: add it there (and so to protocol())" % kind)
	message_received.emit(kind, data)
	if online:
		for peer in sendable_peers():
			message.rpc_id(peer, kind, data)


## Server: tells only [param peers] (a zone's, World.peers_in); itself
## too when its own player is among them.
func broadcast_to(peers: Array[int], kind: String, data: Dictionary) -> void:
	if kind not in MESSAGE_KINDS:
		push_error("[net] message kind %s is not in Net.MESSAGE_KINDS: add it there (and so to protocol())" % kind)
	if test_keep_sends:
		test_sends.append([peers.duplicate(), kind, data.duplicate(true)])
	if local_id in peers:
		message_received.emit(kind, data)
	if online:
		var sendable := sendable_peers()
		for peer in peers:
			if peer in sendable:
				message.rpc_id(peer, kind, data)


## Server: tells one [param peer] (itself, for its own player).
func message_to(peer: int, kind: String, data: Dictionary) -> void:
	broadcast_to([peer], kind, data)


@rpc("authority", "call_remote", "reliable")
func message(kind: String, data: Dictionary) -> void:
	message_received.emit(kind, data)


## Closes the connection, if any. Safe to call more than once.
func shutdown() -> void:
	if _status_responder != null:
		_status_responder.close()
		_status_responder = null
	if online:
		online = false
		get_tree().multiplayer_poll = true
		multiplayer.multiplayer_peer.close()


## Asks the server at [param at_address] (its game [param at_port]) how it
## is: answered through status_received (decision 431). Needs no
## connection, so the menu can ask before joining.
func query_status(at_address: String, at_port: int) -> void:
	var query := ServerStatus.Query.new()
	query.send(at_address, ServerStatus.port_for(at_port, status_port))
	_status_queries.append([query, at_port])


## The status responder on --status-port; a port that cannot be had is
## said and left (the game plays on without it).
func _listen_status() -> void:
	var at := status_port
	_status_responder = ServerStatus.Responder.new()
	_status_responder.info = func() -> Dictionary:
		return {"version": claimed_version(), "protocol": protocol(), "players": _authenticated.size(),
			"accepting": _authenticated.size() < max_players}
	var error := _status_responder.listen(at, bind_address if bind_address != "" else "*")
	if error != OK:
		print("[net] status port %d unavailable (%s): no status answers" % [at, error_string(error)])
		_status_responder = null
	else:
		print("[net] answering status on UDP %d" % at)


func _poll_status() -> void:
	if _status_responder != null:
		_status_responder.poll()
	for i in range(_status_queries.size() - 1, -1, -1):
		var query: ServerStatus.Query = _status_queries[i][0]
		var game_port: int = _status_queries[i][1]
		var result := query.poll()
		if result.is_empty():
			continue
		_status_queries.remove_at(i)
		if result.get("ok", false):
			result["compatible"] = result["protocol"] == protocol() or newer_version(str(result["version"]), claimed_version())
		status_received.emit(query.address, game_port, result)


## Creates the ENet peer for the chosen mode. Called once by Main, after its
## MultiplayerSpawner is ready to receive.
func start() -> void:
	if online:
		return
	var peer := ENetMultiplayerPeer.new()
	if mode == Mode.CLIENT:
		var error := peer.create_client(address, port)
		if error != OK:
			push_error("[net] cannot connect to %s:%d (%s)" % [address, port, error_string(error)])
			return
		multiplayer.connected_to_server.connect(_on_connected_to_server)
		multiplayer.connection_failed.connect(
				func() -> void: print("[net] connection to %s:%d failed" % [address, port]))
		multiplayer.server_disconnected.connect(_on_server_disconnected)
		print("[net] client connecting to %s:%d" % [address, port])
	else:
		if mode == Mode.SERVER and token == "":
			push_error("[net] --server needs a token (%s): refusing to run an open server" % (
				"token credential empty" if token_source == "credential" else "PSYKINETIC_TOKEN empty" if token_source == "env"
				else "the token credential, PSYKINETIC_TOKEN or --token=<string>"))
			get_tree().quit(1)
			return
		if mode == Mode.SERVER:
			print("[net] token from %s" % token_source)
		# No relay: clients talk to the server only, so the server never
		# forwards packets or announces one peer's coming and going to the
		# others. Those announcements were the main sender into a closing
		# link (two clients leaving in one poll: the second, already without
		# channels, was told about the first).
		(multiplayer as SceneMultiplayer).server_relay = false
		if bind_address != "":
			peer.set_bind_ip(bind_address)
		var error := peer.create_server(port, maxi(MAX_CLIENTS, max_players * 2))
		if error != OK:
			if mode == Mode.SERVER:
				push_error("[net] cannot listen on port %d (%s)" % [port, error_string(error)])
				get_tree().quit(1)
			else:
				# Single-player must keep working when the port is taken.
				print("[net] port %d unavailable (%s); running offline" % [port, error_string(error)])
			return
		print("[net] %s listening on port %d%s" % [
			"server" if mode == Mode.SERVER else "host", port,
			", token required" if token != "" else ", no token: open to anyone"])
		# Which overlay generations go to, so a still can be checked against it (541 amended (3)).
		print("[regen] overlay %s (%s); generations %s" % [Level.overlay_dir,
			"its own, --overlay-dir" if not overlay_dir_given.is_empty() else "the shared one",
			"laid when due" if Regen.may_write() else ("not laid: a test run on the shared overlay" if regenerate else "not laid: no --regenerate")])
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		if mode == Mode.SERVER and status_port > 0:
			_listen_status()
		# The authority polls the network itself; see _process.
		get_tree().multiplayer_poll = false
	multiplayer.multiplayer_peer = peer
	local_id = multiplayer.get_unique_id()
	online = true


## Client: connects to the same server again, after it went away (a
## restart, decision 240), with the same player id, so the server puts the
## player back where it saved them. False if no connection could be begun.
func reconnect() -> bool:
	shutdown()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		print("[net] cannot connect to %s:%d (%s)" % [address, port, error_string(error)])
		return false
	multiplayer.multiplayer_peer = peer
	local_id = multiplayer.get_unique_id()
	online = true
	return true


## Client: one try at getting back in after a restart (240 amended): a
## connection begun by reconnect() and waited on for [param limit] seconds
## at most. One still connecting then is closed here, so only one attempt is
## ever live: left open, it went on trying through the wait before the next,
## got in if the server came up then, and was replaced by the next try's,
## and the player joined twice (net_test phase 5, "back on (9, 2)" twice).
## True once connected, through the one path a first connection takes
## (connected_to_server, authenticate). A link already connected when it is
## called is that try's, never replaced by a second.
func reconnect_settled(limit := ATTEMPT_SECONDS) -> bool:
	var link := multiplayer.multiplayer_peer
	if online and link is ENetMultiplayerPeer and link.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		return true
	if not reconnect():
		return false
	link = multiplayer.multiplayer_peer
	var deadline := Time.get_ticks_msec() + int(limit * 1000.0)
	while link.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.1).timeout
	if link.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		return true
	shutdown()
	return false


## Whether this client's hello says `stay` (430 amended (1)): asked to by
## Main after a cancel or a failed fetch, or a game that may not update on
## this run (SelfUpdate.cannot); --test-update leaves the second to Main.
func says_stay() -> bool:
	return stay or not test_update and SelfUpdate.cannot(SelfUpdate.game_dir(),
		int(Time.get_unix_time_from_system()), address, OS.get_cmdline_args()) != ""


func _on_connected_to_server() -> void:
	print("[net] connected as peer %d" % multiplayer.get_unique_id())
	steady_throttle(_enet_link(1))  # 847: here on every connect, a reconnect's too.
	# 430 amended (1): a game that will not update says so, and a server of a
	# newer build then lets it in as it is.
	stay_sent = says_stay()
	authenticate.rpc_id(1, {
		"token": token, "version": claimed_version(), "player_id": player_id, "name": player_name,
		"body": String(player_body), "look": player_look, "protocol": _test_protocol if _test_protocol != "" else protocol(),
		"stay": stay_sent})


func _on_server_disconnected() -> void:
	online = false
	print("[net] server disconnected")


## The token before _parse_args, so an explicit --token still wins: the
## service's systemd credential "token" ($CREDENTIALS_DIRECTORY/token,
## LoadCredential; 717) if that file is there, else PSYKINETIC_TOKEN from
## the environment. Never on argv, readable by every local process (ps,
## /proc/<pid>/cmdline; decision 690), and never printed. A credential
## that is there but blank is taken as it is (no token), never passed over
## for the environment's: a --server then refuses to start.
func _token_from_env() -> void:
	var held: Variant = credential_token(OS.get_environment("CREDENTIALS_DIRECTORY"))
	if held != null:
		token = held
		token_source = "credential"
	elif OS.has_environment("PSYKINETIC_TOKEN"):
		token = OS.get_environment("PSYKINETIC_TOKEN").strip_edges()
		token_source = "env"


## The token in [param directory]'s "token" file, its whitespace trimmed
## ("" for a blank one), or null for no directory or no file.
static func credential_token(directory: String) -> Variant:
	if directory.is_empty() or not FileAccess.file_exists(directory.path_join("token")):
		return null
	return FileAccess.get_file_as_string(directory.path_join("token")).strip_edges()


## [param given]: the arguments to read, for a test; else the command line's.
func _parse_args(given: Array = []) -> void:
	var args: Array = given if not given.is_empty() else Array(OS.get_cmdline_args() + OS.get_cmdline_user_args())
	var i := 0
	while i < args.size():
		var key: String = args[i]
		var value := ""
		var has_value := false
		var equals := key.find("=")
		if equals != -1:
			value = key.substr(equals + 1)
			key = key.substr(0, equals)
			has_value = true
		match key:
			"--host":
				mode = Mode.HOST
				_mode_given = true
			"--practice":
				mode = Mode.HOST
				_mode_given = true
				practice = true
				map_name = PRACTICE_MAP
				bind_address = "127.0.0.1"
				port = PRACTICE_PORT
			"--server":
				mode = Mode.SERVER
				_mode_given = true
			"--client":
				mode = Mode.CLIENT
				_mode_given = true
			"--console":
				console = true
			"--no-companions":
				companions = false
			"--test-update":
				test_update = true
			"--test-tells":
				test_tells = true
			"--test-face":
				test_face = true
			"--still-monsters":
				still_monsters = true
				Monster.idling = false
				Monster.noticing = false
			"--no-player-reset":
				player_reset = false
			"--mind-why":
				mind_why = true
			"--no-interest":
				interest.enabled = false
			"--print-protocol":
				print_protocol = true
			"--test-minimap":
				test_minimap = true
			"--menu":
				show_menu = true
			"--test-ui-cost":
				test_ui_cost = true
			"--raids":
				raids = true
			"--regenerate":
				regenerate = true
			"--test-smooth":
				test_smooth = true
			"--test-click-log":
				test_click_log = true
			"--test-walk-on-wind":
				test_walk_on_wind = true
			"--world-map":
				world_map = true
			"--builder-stub":
				builder_stub = true
			"--builder-inline":
				builder_inline = true
			"--test-temple-day":
				test_temple_day = true
			"--test-hp":
				test_hp = true
			"--test-companion":
				test_companion = true
			"--lawspeaker-players":
				lawspeaker_players = true
			"--address", "--port", "--bind", "--state", "--overlay-dir", "--admin-port", "--status-port", "--max-players", "--token", "--settings", "--player-id", "--name", "--renderer", "--controls", \
					"--llm-url", "--llm-model", "--voice-url", "--voice-model", "--voice-ab", "--perception", "--mind-log", "--map", "--day-minutes", "--hour", "--weather", "--season", "--season-days", "--edit", "--edit-size", "--transcripts", \
					"--builders", "--builder-model", "--builder-effort", "--builder-max-cost", "--lawspeaker", "--proposed", \
					"--test-move", "--test-contest", "--test-reset", "--test-die-travel", "--test-face-trips", "--test-builder", "--test-exit-after", "--test-exit-after-ask", "--test-exit-after-answer", "--test-exit-on", "--test-wait-players", "--test-herds", "--test-hold", "--test-version", "--test-protocol", \
					"--screenshot", "--test-show", "--test-hover", "--test-door", "--test-chest", "--test-click", "--test-fullscreen", "--test-azimuth", "--test-yaw", \
					"--test-lag", "--test-steer", "--test-fight", "--test-chase", "--test-walk", "--test-foe", "--test-visitor", "--test-traits", "--test-card", "--tick-send-hz", "--test-hold-near", "--test-latency", "--test-kicks", "--test-arts":
				if not has_value and i + 1 < args.size():
					i += 1
					value = args[i]
				_set_option(key, value)
		i += 1


func _set_option(key: String, value: String) -> void:
	match key:
		"--address":
			address = value
		"--port":
			if value.is_valid_int():
				port = value.to_int()
		"--bind":
			bind_address = value
		"--state":
			state_path = value
		"--overlay-dir":
			if not value.is_empty():
				overlay_dir_given = value
				Level.overlay_dir = Regen.overlay_path(value)
		"--token":
			token = value
			token_source = "flag"
		"--settings":
			_settings_override = value
		"--renderer":
			renderer = renderer_from(value)
			_renderer_given = true
		"--controls":
			controls = controls_from(value)
			_controls_given = true
		"--tick-send-hz":
			tick_send_hz = clampi(value.to_int(), 10, 20)
		"--test-lag":
			test_lag = maxf(value.to_float(), 0.0)
		"--test-steer":
			test_steer = maxf(value.to_float(), 0.0)
		"--test-fight":
			test_fight = maxf(value.to_float(), 0.0)
		"--test-chase":
			test_chase = maxf(value.to_float(), 0.0)
		"--test-latency":
			test_latency = maxi(value.get_slice(",", 0).to_int(), 0)
			test_latency_hold = value.get_slice(",", 1) == "hold"
			test_latency_kick = value.get_slice(",", 1) == "kick"
		"--test-kicks":
			test_kicks = maxf(value.get_slice(",", 0).to_float(), 0.0)
			for part in value.split(",").slice(1):
				test_kick_speeds.append(maxf(part.to_float(), 0.0))
		"--test-hold-near":
			test_hold_near = maxf(value.get_slice(",", 0).to_float(), 0.0)
			for part in value.split(",").slice(1):
				if part.begins_with("angle="):
					test_hold_angle = part.trim_prefix("angle=").to_float()
				elif part.begins_with("far="):
					test_hold_far = part.trim_prefix("far=").to_float()
				elif part.begins_with("flip="):
					test_hold_flip = part.trim_prefix("flip=").to_float()
		"--test-walk":
			test_walk.clear()
			for part in value.split(","):
				var pieces := part.split(":")
				if pieces.size() == 2 and pieces[1].is_valid_float():
					test_walk.append({"keys": pieces[0].to_lower(), "seconds": pieces[1].to_float()})
		"--test-foe":
			test_foe = value.split(",")
		"--test-visitor":
			test_visitor = value
		"--test-traits":
			# Decision 803 amended, the voice A/B only: "key:value;key:value" over a companion's roll.
			test_traits.clear()
			for part in value.split(";"):
				var at := part.find(":")
				if at > 0:
					test_traits[part.substr(0, at).strip_edges()] = part.substr(at + 1).strip_edges()
		"--test-card":
			# The voice A/B only: her card read from this file, never written by the model.
			var card_file := FileAccess.open(value, FileAccess.READ)
			test_card = card_file.get_as_text().strip_edges() if card_file != null else ""
		"--test-arts":
			test_arts.clear()
			for part in value.split(","):
				var pieces := part.split(":")
				if pieces.size() == 2 and pieces[1].is_valid_float():
					test_arts[pieces[0].strip_edges()] = clampf(pieces[1].to_float(), 0.0, 1.0)
		"--player-id":
			player_id = value.strip_edges()
		"--name":
			player_name = value
		"--admin-port":
			if value.is_valid_int():
				admin_port = value.to_int()
		"--status-port":
			if value.is_valid_int():
				status_port = value.to_int()
		"--max-players":
			if value.is_valid_int():
				max_players = clampi(value.to_int(), 1, 64)
		"--llm-url":
			llm_url = value
		"--llm-model":
			llm_model = value
		"--voice-url":
			voice_url = value
		"--voice-model":
			voice_model = value
		"--voice-ab":
			# Decision 803 amended: the A/B's October voice prompt; never on the box.
			Companion.capsule_style = value.to_lower() == "capsule"
		"--perception":
			if value.to_lower() in PERCEPTIONS:
				perception = value.to_lower()
			else:
				print("[net] --perception=%s: not one of %s; keeping %s" % [value, "|".join(PERCEPTIONS), perception])
		"--map":
			map_name = value
		"--day-minutes":
			if value.is_valid_float() and value.to_float() > 0.0:
				day_minutes = value.to_float()
		"--hour":
			if value.is_valid_float():
				start_hour = fposmod(value.to_float(), 24.0)
		"--season":
			if value.to_lower() in Season.NAMES:
				start_season = value.to_lower()
			else:
				print("[net] --season=%s: not one of %s" % [value, "|".join(Season.NAMES)])
		"--season-days":
			if value.is_valid_int() and value.to_int() > 0:
				season_days = value.to_int()
		"--weather":
			if Weather.KINDS.has(value.to_lower()):
				start_weather = value.to_lower()
			else:
				print("[net] --weather=%s: not one of %s" % [value, "|".join(Weather.KINDS.keys())])
		"--builders":
			builders = PackedStringArray(Array(value.split(",", false)).map(func(id: String) -> String: return id.strip_edges()))
		"--admins":
			admins = PackedStringArray(Array(value.split(",", false)).map(func(id: String) -> String: return id.strip_edges()).filter(func(id: String) -> bool: return not id.is_empty()))
		"--builder-model":
			builder_model = value.strip_edges()
		"--builder-effort":
			if value in ["low", "medium", "high", "xhigh", "max"]:
				builder_effort = value
		"--builder-max-cost":
			if value.is_valid_float():
				builder_max_cost = maxf(0.01, value.to_float())
		"--lawspeaker":
			lawspeaker = value.strip_edges().to_lower()
		"--proposed":
			proposed_path = value.strip_edges()
			_proposed_given = true
		"--edit":
			edit_map = value.strip_edges()
		"--edit-size":
			var parts := value.to_lower().split("x")
			if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
				edit_size = Vector2i(clampi(parts[0].to_int(), 2, 256), clampi(parts[1].to_int(), 2, 256))
		"--mind-log":
			mind_log_path = value
			_mind_log_given = true
		"--transcripts":
			transcripts_dir = value
			_transcripts_given = true
		"--test-version":
			_test_version = value
		"--test-protocol":
			_test_protocol = value
		"--test-move":
			var parts := value.split(",")
			if parts.size() == 2:
				test_move = Vector2i(parts[0].to_int(), parts[1].to_int())
		"--test-contest":
			var parts := value.split(",")
			if parts.size() == 3:
				test_contest_tile = Vector2i(parts[0].to_int(), parts[1].to_int())
				test_contest_tick = parts[2].to_int()
		"--test-reset":
			test_reset_tick = value.to_int()
		"--test-die-travel":
			test_die_travel = value.split(",")
		"--test-face-trips":
			test_face_trips = value.to_int()
		"--test-builder":
			test_builder = value
		"--test-exit-after":
			test_exit_after = value.to_float()
		"--test-exit-after-ask":
			test_exit_after_ask = value.to_float()
		"--test-exit-after-answer":
			test_exit_after_answer = value.to_float()
		"--test-exit-on":
			test_exit_on = value
		"--test-wait-players":
			test_wait_players = value.to_int()
		"--test-herds":
			test_herds = maxi(0, value.to_int())
		"--test-hold":
			var hold := value.split(",")
			if hold.size() == 2:
				test_hold_tick = hold[0].to_int()
				test_hold_orders = hold[1].to_int()
		"--screenshot":
			screenshot_path = value
		"--test-show":
			test_show = value.split(",", false)
		"--test-door":
			test_door_tick = value.to_int()
		"--test-chest":
			test_chest = value
		"--test-click":
			test_click_after = value.to_float()
		"--test-fullscreen":
			test_fullscreen_after = value.to_float()
		"--test-azimuth":
			test_azimuth = value.to_float()
		"--test-yaw":
			test_yaw = value.to_float()
			_test_yaw_given = true
		"--test-hover":
			var parts := value.split(",")
			if parts.size() == 2:
				test_hover_tile = Vector2i(parts[0].to_int(), parts[1].to_int())
