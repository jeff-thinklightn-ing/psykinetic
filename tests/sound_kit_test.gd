extends Node
## The sound slots (SoundKit, art/audio/slots.json): the manifest is whole,
## every positional slot is heard as far as its sim noise carries (or says
## monsters do not hear it), every slot plays its takes, its fill, its
## fallback's or a placeholder, and Sfx plays slots with a different take
## each repeat. Run it with tests/run.ps1 or tests/run.sh. Prints PASS/FAIL
## per assertion and quits with exit code 1 if any assertion failed, 0
## otherwise.

const GROUPS := ["sfx", "amb", "voice", "ui", "music"]

var _failures := 0


func _ready() -> void:
	_test_manifest()
	_test_sources()
	_test_noises_are_the_sims()
	_test_fallbacks()
	_test_steadied()
	_test_placeholder()
	_test_takes()
	_test_ambience_weights()
	_test_town_day()
	_test_tavern()
	_test_dress_cut()
	_test_idle_people()
	_test_biters()
	_test_digger()
	_test_heard_over_list()
	_test_music()
	_test_folders()
	_test_sfx_plays_slots()
	await _test_ui_sounds()
	_test_credits()
	_test_take_levels()
	_test_dealt_point()
	_test_forest_calls()
	_test_status_current()
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _test_manifest() -> void:
	print("\n== the manifest: every slot has a group, category, type, bus and use; a positional one how far it is heard ==")
	var slots := SoundKit.slots()
	_check(slots.size() >= 80, "slots.json has slots (%d)" % slots.size())
	for slot: String in slots:
		var entry: Dictionary = slots[slot]
		var problems: Array[String] = []
		if slot.get_slice(".", 0) not in GROUPS or slot.get_slice(".", 1) == "":
			problems.append("a name is <%s>.<name>" % "|".join(GROUPS))
		if str(entry.get("category", "")) == "":
			problems.append("no category")
		if str(entry.get("type", "")) not in SoundKit.TYPES:
			problems.append("type %s, not one of %s" % [entry.get("type"), SoundKit.TYPES])
		if str(entry.get("bus", "")) not in SoundKit.BUSES:
			problems.append("bus %s, not one of %s" % [entry.get("bus"), SoundKit.BUSES])
		if str(entry.get("uses", "")) == "":
			problems.append("no uses")
		if SoundKit.positional(slot):
			if not entry.has("noise"):
				problems.append("positional, but no noise (a sim kind, or null with a range)")
			elif entry["noise"] == null and int(entry.get("range", 0)) <= 0:
				problems.append("not heard by monsters, but no range")
			elif entry["noise"] != null and not SoundKit.NOISES.has(str(entry["noise"])):
				problems.append("noise %s is no sim noise kind (%s)" % [entry["noise"], SoundKit.NOISES.keys()])
		elif entry.has("noise") or entry.has("range"):
			problems.append("flat (positional false), but has a noise or range")
		if entry.get("type") == "bed" and SoundKit.positional(slot):
			problems.append("a bed is flat (positional false)")
		if entry.get("bus") == "ui" and SoundKit.positional(slot):
			problems.append("a ui sound is flat (positional false)")
		_check(problems.is_empty(), "%s %s" % [slot, problems if not problems.is_empty() else ""])


func _test_sources() -> void:
	print("\n== every fill names a source, every source its licence, every fill file is there ==")
	var sources: Dictionary = SoundKit.manifest().get("sources", {})
	for name: String in sources:
		var source: Dictionary = sources[name]
		_check(str(source.get("license", "")) != "" and FileAccess.file_exists("res://" + str(source.get("license_file", ""))) and str(source.get("url", "")) != "",
				"%s: a licence, its text in the repo, a url" % name)
	for slot: String in SoundKit.slots():
		var fill: Dictionary = SoundKit.spec(slot).get("fill", {})
		if fill.is_empty():
			continue
		var missing: Array[String] = []
		for path in SoundKit.fill_files(slot):
			if not ResourceLoader.exists(path):
				missing.append(path)
		_check(sources.has(str(fill.get("from", ""))) and not (fill.get("files", []) as Array).is_empty() and missing.is_empty(),
				"%s: from %s, %d files %s" % [slot, fill.get("from"), (fill.get("files", []) as Array).size(), missing if not missing.is_empty() else "all there"])


func _test_noises_are_the_sims() -> void:
	print("\n== a slot's noise carries as far as the sim's: what players hear is what monsters hear ==")
	_check(SoundKit.NOISES["step"] == Senses.NOISE_STEP and SoundKit.NOISES["fight"] == Senses.NOISE_FIGHT
			and SoundKit.NOISES["door"] == Senses.NOISE_DOOR and SoundKit.NOISES["door_broken"] == Senses.NOISE_DOOR_BROKEN,
			"step, fight, door and door_broken are Senses' radii")
	_check(SoundKit.reach("sfx.footstep") == Senses.NOISE_STEP, "a footstep: %d cells" % SoundKit.reach("sfx.footstep"))
	_check(SoundKit.reach("sfx.door_wood_open") == Senses.NOISE_DOOR, "a door: %d cells" % SoundKit.reach("sfx.door_wood_open"))
	_check(SoundKit.reach("sfx.item_drop_light") == Senses.NOISE_THUD_LIGHT and SoundKit.reach("sfx.item_drop_heavy") == Senses.NOISE_THUD_HEAVY
			and SoundKit.noise_kind("sfx.item_drop_heavy") == "thud", "a dropped item: World.noise's thud, light 2 or heavy 4")
	_check(SoundKit.reach("sfx.door_wood_rattle") == Senses.NOISE_RATTLE and SoundKit.reach("sfx.chest_open") == Senses.NOISE_RUMMAGE
			and SoundKit.reach("sfx.break_wood") == Senses.NOISE_BREAK and SoundKit.reach("sfx.door_wood_lock") == Senses.NOISE_LATCH,
			"rattle, rummage, break and latch: Senses' radii")
	_check(SoundKit.noise("sfx.goblin_chatter") == "" and SoundKit.reach("sfx.goblin_chatter") > 0,
			"chatter: not heard by monsters, heard by players %d cells" % SoundKit.reach("sfx.goblin_chatter"))
	_check(SoundKit.reach("ui.click") == 0 and SoundKit.reach("amb.forest_day") == 0, "ui and beds: flat, no reach")
	_check(SoundKit.reach("sfx.bow_loose") == World.NOISE_BOW and SoundKit.noise_kind("sfx.bow_loose") == "bow",
			"a bow loosed: World.shoot's bow noise, %d cells" % SoundKit.reach("sfx.bow_loose"))
	var shot := int(Items.VERBS["ranged"]["cells"])
	for slot: String in ["sfx.arrow_hit_flesh", "sfx.arrow_hit_wood", "sfx.arrow_hit_stone", "sfx.arrow_land", "sfx.arrow_water"]:
		_check(SoundKit.reach(slot) > shot, "%s heard past a bow's reach (%d cells, the bow %d)" % [slot, SoundKit.reach(slot), shot])
	for slot: String in ["sfx.arrow_lob_rise", "sfx.arrow_lob_fall"]:
		_check(SoundKit.positional(slot) and SoundKit.noise(slot) == "" and SoundKit.takes(slot).size() == 3,
				"%s: placed, no noise for monsters (the loose is the bow's), three takes of its own" % slot)
	_check(SoundKit.positional("sfx.slab_grind") and SoundKit.reach("sfx.slab_grind") == SoundKit.reach("sfx.door_wood_open")
			and SoundKit.takes("sfx.slab_grind").size() == 3,
			"a stone slab drawn open: placed, heard as far as a door (%d cells), three takes" % SoundKit.reach("sfx.slab_grind"))
	_check(SoundKit.reach("sfx.arrow_lob_fall") >= 5, "a lob's falling whistle heard a few cells round where it lands (%d)" % SoundKit.reach("sfx.arrow_lob_fall"))
	_check(SoundKit.footstep("grass", 80.0) == "sfx.footstep_grass_medium" and SoundKit.footstep("water", 25.0) == "sfx.footstep_water_small"
			and SoundKit.footstep("mud", 120.0) == "sfx.footstep_stone_large", "a footstep by ground and body: grass medium, water small, unknown ground as stone")
	_check(SoundKit.footstep("grass", 60.0, "deer") == "sfx.footstep_hooves" and SoundKit.footstep("stone", 30.0, "wolf") == "sfx.footstep_claws"
			and SoundKit.footstep("dirt", 2.0, "rabbit") == "sfx.footstep_paws" and SoundKit.footstep("dirt", 80.0, "imp") == "sfx.footstep_dirt_medium",
			"an animal steps on its own feet: hooves, claws, paws; a goblin by the ground")
	_check(SoundKit.footstep("water", 60.0, "deer") == "sfx.footstep_water_medium" and SoundKit.footstep("water", 2.0, "rabbit") == "sfx.footstep_water_small"
			and SoundKit.footstep("water", 140.0, "boar") == "sfx.footstep_water_large",
			"an animal in water or a ford splashes by its size (505 amended (3)): a deer medium, a rabbit small, a heavy boar large")
	_check(SoundKit.positional("sfx.wade_drip") and SoundKit.noise("sfx.wade_drip") == "" and SoundKit.reach("sfx.wade_drip") <= Senses.NOISE_STEP
			and SoundKit.takes("sfx.wade_drip").size() >= 2,
			"a drip off a body out of the water: placed, no monster's noise, heard no further than a step (%d), takes of its own" % SoundKit.reach("sfx.wade_drip"))
	_check(SoundKit.cry("wolf", "call") == "sfx.wolf_howl" and SoundKit.cry("imp", "call") == "sfx.goblin_alert"
			and SoundKit.cry("stag", "rout") == "sfx.deer_rout" and SoundKit.cry("boar", "charge") == "sfx.boar_charge",
			"cries by kind: a wolf's call a howl, a goblin's its alert, a stag bolts as a deer, a boar charges")
	_check(SoundKit.cry("deer", "suspicious") == "sfx.deer_snort" and SoundKit.cry("stag", "suspicious") == "sfx.deer_snort"
			and SoundKit.cry("imp", "suspicious") == "", "a deer or stag snorts as its head comes up; a goblin says nothing")
	_check(SoundKit.struck("deer") == "sfx.deer_struck" and SoundKit.struck("stag") == "sfx.stag_struck"
			and SoundKit.struck("rabbit") == "sfx.rabbit_struck" and SoundKit.struck("boar") == ""
			and SoundKit.struck("wolf") == "" and SoundKit.struck("imp") == "",
			"game struck cries out (764): a doe, a stag its own, a rabbit; a boar, a wolf and a goblin not")
	_check(SoundKit.wave("wolves") == "sfx.wave_wolves" and SoundKit.wave("dead") == "sfx.wave_dead"
			and SoundKit.wave("raiders") == "sfx.wave_raiders" and SoundKit.wave("dragons") == "" and SoundKit.wave("") == "",
			"a night watch's wave announces itself by kind (771); an unknown kind comes unannounced")
	for slot: String in ["sfx.wave_wolves", "sfx.wave_dead", "sfx.wave_raiders"]:
		_check(SoundKit.positional(slot) and SoundKit.noise(slot) == "" and SoundKit.reach(slot) >= 80
				and SoundKit.takes(slot).size() >= 2,
				"%s: placed, heard %d cells (a wave 40 off behind a palisade, muffled, at half), not a monster's noise, takes of its own" % [slot, SoundKit.reach(slot)])
	for slot: String in ["sfx.deer_struck", "sfx.stag_struck", "sfx.rabbit_struck"]:
		_check(SoundKit.positional(slot) and SoundKit.noise(slot) == "" and SoundKit.reach(slot) > shot
				and SoundKit.takes(slot).size() >= 2,
				"%s: placed, heard past a bow's reach (%d cells), not a monster's noise, takes of its own" % [slot, SoundKit.reach(slot)])
	_check(SoundKit.cry("great_bear", "roar") == "sfx.great_bear_roar" and SoundKit.cry("great_bear", "swipe") == "sfx.great_bear_growl"
			and SoundKit.cry("great_bear", "slam") == "sfx.great_bear_growl" and SoundKit.cry("great_bear", "charge") == "sfx.great_bear_growl"
			and SoundKit.struck("great_bear") == "sfx.great_bear_struck" and SoundKit.death("great_bear") == "sfx.great_bear_death"
			and float(SoundKit.CREATURE_PITCH.get("great_bear", 1.0)) < 1.0,
			"the great bear (780): roars, growls with each tell (swipe, slam, charge), cries struck, dies its own; pitched deep")
	_check(SoundKit.reach("sfx.great_bear_roar") >= GreatBear.ROAR_REACH and SoundKit.reach("sfx.great_bear_growl") >= GreatBear.TELL_REACH
			and SoundKit.takes("sfx.great_bear_roar").size() >= 2 and SoundKit.takes("sfx.great_bear_growl").size() >= 2,
			"its roar heard as far as the sim's (%d >= %d cells), a growl as far as a tell (%d), takes of their own"
			% [SoundKit.reach("sfx.great_bear_roar"), GreatBear.ROAR_REACH, SoundKit.reach("sfx.great_bear_growl")])
	_check(SoundKit.positional("amb.campfire") and SoundKit.noise("amb.campfire") == "" and SoundKit.reach("amb.campfire") > SoundKit.reach("amb.torch_fire")
			and SoundKit.reach("amb.campfire") > Main.WARM_REACH and str(SoundKit.spec("amb.campfire").get("fallback", "")) == "amb.torch_fire"
			and SoundKit.takes("amb.campfire").size() >= 2,
			"a camp's fire (777): placed, heard further than a torch (%d > %d) and past its warmth, a torch's crackle without its own takes"
			% [SoundKit.reach("amb.campfire"), SoundKit.reach("amb.torch_fire")])
	_check(SoundKit.cry("boar_king", "call") == "sfx.boar_king_roar" and SoundKit.cry("boar_king", "roar") == "sfx.boar_king_roar"
			and SoundKit.cry("boar_king", "charge") == "sfx.boar_king_charge" and SoundKit.death("boar_king") == "sfx.boar_king_death"
			and SoundKit.footstep("dirt", 200.0, "boar_king") == "sfx.footstep_hooves_heavy" and SoundKit.CREATURE_PITCH["boar_king"] < 1.0,
			"the boar king (795): his own roar (his call and his coming out), charge, death and heavier hooves, pitched deep")
	_check(str(SoundKit.spec("sfx.boar_king_charge").get("fallback", "")) == "sfx.boar_charge"
			and str(SoundKit.spec("sfx.boar_king_death").get("fallback", "")) == "sfx.boar_death"
			and str(SoundKit.spec("sfx.footstep_hooves_heavy").get("fallback", "")) == "sfx.footstep_hooves"
			and SoundKit.reach("sfx.boar_king_charge") == Animal.NOISE_CHARGE and SoundKit.takes("sfx.boar_king_roar").size() >= 2
			and SoundKit.takes("sfx.boar_king_charge").size() >= 2, "his charge, death and steps a boar's where he has none of his own; takes for his roar and charge")
	# 814, sound's side: the hill cat snarls when seen, roars as it lands its
	# leap, hisses struck, dies its own way (else a wolf's), on paws.
	# 780 amended (15), sound's side: the old grey sounds as a wolf, a fifth
	# deeper; his told lunge and the pant after it his own slots.
	_check(SoundKit.cry("old_wolf", "howl") == "sfx.wolf_howl" and SoundKit.cry("old_wolf", "lunge") == "sfx.wolf_lunge"
			and SoundKit.cry("old_wolf", "pant") == "sfx.wolf_pant" and SoundKit.death("old_wolf") == "sfx.wolf_death"
			and SoundKit.idle("old_wolf") == SoundKit.idle("wolf") and float(SoundKit.CREATURE_PITCH.get("old_wolf", 1.0)) < 1.0
			and SoundKit.footstep("dirt", 200.0, "old_wolf") == SoundKit.footstep("dirt", 200.0, "wolf")
			and SoundKit.takes("sfx.wolf_lunge").size() >= 3 and SoundKit.takes("sfx.wolf_pant").size() >= 3
			and SoundKit.noise("sfx.wolf_lunge") == "" and SoundKit.noise("sfx.wolf_pant") == "",
			"the old grey: a wolf's howl, growl, death and feet, pitched deeper; his lunge and pant their own, three takes each, unheard by monsters")
	_check(SoundKit.cry("hill_cat", "call") == "sfx.hill_cat_snarl" and SoundKit.cry("hill_cat", "pounce") == "sfx.hill_cat_pounce"
			and SoundKit.struck("hill_cat") == "sfx.hill_cat_struck" and SoundKit.death("hill_cat") == "sfx.hill_cat_death"
			and SoundKit.footstep("dirt", 200.0, "hill_cat") == "sfx.footstep_paws"
			and str(SoundKit.spec("sfx.hill_cat_death").get("fallback", "")) == "sfx.wolf_death"
			and ["snarl", "pounce", "struck", "death"].all(func(cry: String) -> bool: return SoundKit.takes("sfx.hill_cat_" + cry).size() >= 3),
			"the hill cat: its snarl, pounce, hurt and death its own, three takes each, its death a wolf's without; on paws")
	# 825, sound's side: a hearth lit catches, a soft whoomph at the ring;
	# one stoked (still burning) or gone cold, nothing.
	_check(SoundKit.newly_lit([Vector2i(3, 4)], [Vector2i(3, 4), Vector2i(7, 2)]) == [Vector2i(7, 2)]
			and SoundKit.newly_lit([Vector2i(3, 4)], [Vector2i(3, 4)]).is_empty() and SoundKit.newly_lit([Vector2i(3, 4)], []).is_empty()
			and SoundKit.has("sfx.hearth_catch") and SoundKit.positional("sfx.hearth_catch") and SoundKit.noise("sfx.hearth_catch") == ""
			and SoundKit.volume_db("sfx.hearth_catch") < SoundKit.volume_db("sfx.forge_whoomph"),
			"a hearth just lit catches (sfx.hearth_catch, quieter than the forge's, unheard by monsters); stoked or gone cold, nothing")
	# 340 amended, sound's side: a blow thrown back off a raised shield booms
	# at the attacker, heavier than the block, which ducks under it.
	_check(SoundKit.recoil(&"guarded") == "sfx.shield_recoil" and SoundKit.recoil(&"bash") == "" and SoundKit.recoil(&"") == ""
			and SoundKit.positional("sfx.shield_recoil") and SoundKit.takes("sfx.shield_recoil").size() >= 3
			and SoundKit.volume_db("sfx.shield_recoil") > SoundKit.volume_db("sfx.block_shield") and SoundKit.RECOIL_DUCK_DB > 0.0,
			"a shield's recoil booms (sfx.shield_recoil, three takes, louder than the block, which ducks); a bash or other stun, none")
	# 780 amended (16), sound's side: the boar king's snort, skid, crash and
	# far bellow his own; a cry he has no slot for a boar's.
	_check(SoundKit.cry("boar_king", "snort") == "sfx.boar_king_snort" and SoundKit.cry("boar_king", "skid") == "sfx.boar_king_skid"
			and SoundKit.cry("boar_king", "bellow") == "sfx.boar_king_roar" and SoundKit.cry("boar_king", "charge") == "sfx.boar_king_charge"
			and SoundKit.cry("boar_king", "rout") == "sfx.boar_rout" and SoundKit.cry("boar", "snort") == ""
			and SoundKit.crash(&"crash", "boar_king") == "sfx.boar_king_crash" and SoundKit.crash(&"crash", "boar") == ""
			and SoundKit.crash(&"guarded", "boar_king") == "" and SoundKit.recoil(&"crash") == ""
			and SoundKit.takes("sfx.boar_king_snort").size() >= 3 and SoundKit.takes("sfx.boar_king_skid").size() >= 3
			and SoundKit.takes("sfx.boar_king_crash").size() >= 3 and SoundKit.noise("sfx.boar_king_snort") == ""
			and SoundKit.noise("sfx.boar_king_skid") == "" and SoundKit.noise("sfx.boar_king_crash") == "",
			"the boar king: his snort, skid and crash his own, three takes each, unheard by monsters; his bellow his roar; his rout a boar's; a boar none of his")
	# 790 amended (4), sound's side: Skeech (a sneak) hisses as his ambush's
	# windup starts, sharp and short, heard behind you, never by monsters.
	_check(SoundKit.cry("sneak", "ambush") == "sfx.goblin_ambush" and SoundKit.positional("sfx.goblin_ambush")
			and SoundKit.noise("sfx.goblin_ambush") == "" and SoundKit.bus("sfx.goblin_ambush") == "voice"
			and SoundKit.takes("sfx.goblin_ambush").size() >= 3 and SoundKit.cry("wolf", "ambush") == "",
			"a sneak's ambush hisses (sfx.goblin_ambush, three takes, positional, unheard by monsters); a kind with no ambush slot, nothing")
	# 824, sound's side: a sneak pack's first to wake whistles, heard from
	# farther than the ambush, never by monsters.
	_check(SoundKit.cry("sneak", "whistle") == "sfx.goblin_whistle" and SoundKit.positional("sfx.goblin_whistle")
			and SoundKit.noise("sfx.goblin_whistle") == "" and SoundKit.bus("sfx.goblin_whistle") == "voice"
			and SoundKit.takes("sfx.goblin_whistle").size() >= 3 and SoundKit.cry("wolf", "whistle") == "",
			"a waking sneak pack whistles (sfx.goblin_whistle, three takes, positional, unheard by monsters); a kind with no whistle slot, nothing")
	_check(SoundKit.idle("boar").has("sfx.boar_grunt") and SoundKit.idle("boar").has("sfx.boar_root") and SoundKit.idle("boar_king") == SoundKit.idle("boar")
			and SoundKit.idle("deer").is_empty() and SoundKit.takes("sfx.boar_grunt").size() >= 2 and SoundKit.takes("sfx.boar_root").size() >= 2
			and SoundKit.positional("sfx.boar_grunt") and SoundKit.noise("sfx.boar_grunt") == "",
			"a boar at peace grunts and roots (795), the king as a boar; a deer has none; no sim noise")
	_check(SoundKit.link_url("https://freesound.org/people/jnr hacksaw/sounds/11126/") == "https://freesound.org/people/jnr%20hacksaw/sounds/11126/"
			and SoundKit.third_party_block().find("jnr hacksaw/") == -1 and SoundKit.third_party_block().find("jnr%20hacksaw/") >= 0,
			"a maker's name with a space: the credit's link percent-encoded, the name as shown kept (795, release's ask)")
	_check(SoundKit.reach("sfx.boar_charge") == Animal.NOISE_CHARGE and SoundKit.reach("sfx.wolf_howl") == Senses.NOISE_CALL,
			"a charge carries Animal.NOISE_CHARGE, a howl the call's")
	_check(SoundKit.death("rabbit") == "sfx.rabbit_death" and SoundKit.death("stag") == "sfx.deer_death" and SoundKit.death("brute") == "sfx.goblin_death",
			"a death by kind: an animal's own, a goblin's")
	_check(SoundKit.hit("") == "sfx.hit_fist_flesh" and SoundKit.hit("hammer") == "sfx.hit_blunt_flesh" and SoundKit.hit("sword") == "sfx.hit_blade_flesh"
			and SoundKit.hit("dagger") == "sfx.hit_blade_flesh", "a blow by weapon: fists, a blunt hammer, a blade")
	_check(SoundKit.hit("sword", "plate") == "sfx.hit_blade_armor" and SoundKit.hit("hammer", "mail") == "sfx.hit_blunt_armor"
			and SoundKit.hit("", "plate") == "sfx.hit_blunt_armor" and SoundKit.hit("sword", "leather") == "sfx.hit_blade_flesh"
			and SoundKit.hit("sword", "robes") == "sfx.hit_blade_flesh", "on worn plate or mail: a blade's or a knock's on metal; leather and robes as flesh")
	_check(SoundKit.voice(null, "death", &"female") == "voice.foe_death_female" and SoundKit.voice(null, "death", &"male") == "voice.foe_death_male"
			and SoundKit.voice(null, "effort_hurt", &"male") == "voice.effort_hurt_male" and SoundKit.voice(null, "death") == "",
			"a person-drawn monster's voice by its look's body, its death a foe's grunt; none without one")
	# Jeff, the crypt: a robber's death scream "too exaggerated": a short grunt,
	# quieter than a player's cry, several to pick from.
	var grunts := true
	for body: String in ["male", "female"]:
		var slot := "voice.foe_death_" + body
		grunts = grunts and SoundKit.takes(slot).size() >= 5 and SoundKit.volume_db(slot) < SoundKit.volume_db("voice.death_" + body)
		for take: Dictionary in SoundKit.takes(slot):
			grunts = grunts and str(take.get("from", "")) == "freesound"
	_check(grunts, "a foe's death grunt: five takes or more for each body, all Freesound, quieter than a player's death cry")
	_check(SoundKit.takes("sfx.hit_blade_flesh").size() == 3 and SoundKit.takes("sfx.hit_blade_flesh").all(
			func(take: Dictionary) -> bool: return str(take.get("from", "")) == "freesound"),
			"the sword's hit: three freesound impacts with an onset (the slash swish gone)")
	_check(SoundKit.block("shield") == "sfx.block_shield" and SoundKit.block("sword") == "sfx.block_weapon" and SoundKit.block("") == "sfx.block_weapon",
			"a guard: a shield's knock, else a parry")
	_check(SoundKit.positional("sfx.parry_clash") and SoundKit.takes("sfx.parry_clash").size() == 3
			and str(SoundKit.spec("sfx.parry_clash").get("fallback", "")) == "sfx.block_weapon"
			and SoundKit.positional("sfx.parry_scrape") and SoundKit.takes("sfx.parry_scrape").size() == 3
			and not SoundKit.spec("sfx.parry_scrape").has("fallback"),
			"blade meeting blade (732): a placed clash, three takes, the parry's as fallback; a scrape under it, silent untaken")
	_check(SoundKit.takes("sfx.block_weapon").size() == 1
			and str(SoundKit.takes("sfx.block_weapon")[0].get("original", "")).begins_with("freesound 733887"),
			"the parry's take: one, the same recording, re-cut under full scale (732)")
	var draugr := Draugr.new()
	var other := Monster.new()
	_check(SoundKit.speech(draugr, Draugr.REFUSED) == "voice.draugr_laugh" and SoundKit.speech(draugr, Draugr.WON) == ""
			and SoundKit.speech(other, Draugr.REFUSED) == "" and SoundKit.speech(null, Draugr.REFUSED) == "",
			"the draugr laughs on his refusal line alone; anyone else's speech is silent (735)")
	draugr.free()
	other.free()
	_check(SoundKit.positional("voice.draugr_laugh") and SoundKit.takes("voice.draugr_laugh").size() == 3
			and not SoundKit.spec("voice.draugr_laugh").has("fallback"),
			"his laugh: placed at him, three takes, silent untaken (735)")
	_check(SoundKit.swing("giant_axe") == "sfx.swing_heavy" and SoundKit.swing("sword") == "sfx.swing" and SoundKit.swing("") == "sfx.swing"
			and SoundKit.swing("bow") == "sfx.swing", "a two-handed weapon swings heavy; a bow is no club")
	# 662: a blade drawn and sheathed, any other piece taken up and stowed; every slot real.
	_check(SoundKit.stow_slot("sword", true) == "sfx.blade_draw" and SoundKit.stow_slot("dagger", false) == "sfx.blade_sheathe"
			and SoundKit.stow_slot("knife", true) == "sfx.blade_draw", "a sword, dagger or knife: the blade's draw and sheathe")
	_check(SoundKit.stow_slot("shield", false) == "sfx.gear_stow" and SoundKit.stow_slot("spear", true) == "sfx.gear_draw"
			and SoundKit.stow_slot("battle_axe", false) == "sfx.gear_stow", "a shield, spear or axe: gear's stow and draw")
	var stowed := true
	for id: String in ["sword", "shield"]:
		for drawing: bool in [true, false]:
			stowed = stowed and SoundKit.has(SoundKit.stow_slot(id, drawing)) and bool(SoundKit.spec(SoundKit.stow_slot(id, drawing)).get("positional", true))
	_check(stowed, "the four rest slots are in the manifest, positional")
	# 676 1b: worn armour's clank, by World.armour_noise's kind and radius.
	_check(SoundKit.armour_slot("plate") == "sfx.armour_plate" and SoundKit.armour_slot("mail") == "sfx.armour_mail" and SoundKit.armour_slot("none") == ""
			and SoundKit.has("sfx.armour_plate") and SoundKit.has("sfx.armour_mail") and SoundKit.positional("sfx.armour_plate"),
			"plate clanks, mail jingles, the rest nothing; both slots positional")
	_check(SoundKit.armour_db("plate", 5) == 0.0 and is_equal_approx(SoundKit.armour_db("plate", 10), 6.0) and is_equal_approx(SoundKit.armour_db("mail", 1), -6.0)
			and SoundKit.armour_db("plate", 19) == SoundKit.ARMOUR_DB_RANGE.y and SoundKit.armour_db("mail", 0) == SoundKit.ARMOUR_DB_RANGE.x,
			"as loud as its slot at a walk's radius, 6 dB a doubling, within %s" % SoundKit.ARMOUR_DB_RANGE)
	_check(SoundKit.step_pace(0.0) == 1.0 and SoundKit.step_pace(SoundKit.ARMOUR_STANDING) == 1.0
			and is_equal_approx(SoundKit.step_pace(World.CLANK_WALK_TICKS / World.TICK_RATE), 1.0) and is_equal_approx(SoundKit.step_pace(World.CLANK_WALK_TICKS / World.TICK_RATE / 2.0), 2.0)
			and SoundKit.step_pace(0.01) == 2.0,
			"pace from the time between steps: a walk 1, twice as quick 2 (capped), a first step or one from standing a walk")
	var plate_walk: Dictionary = World.armour_noise("plate_armour", 1.0)
	var plate_run: Dictionary = World.armour_noise("plate_armour", SoundKit.step_pace(World.CLANK_WALK_TICKS / World.TICK_RATE / 2.0))
	_check(plate_walk["kind"] == "plate" and SoundKit.armour_db("plate", int(plate_walk["radius"])) == 0.0
			and SoundKit.armour_db("plate", int(plate_run["radius"])) > 5.0 and World.armour_noise("leather_armour", 2.0)["kind"] == "none",
			"physics' radii: plate at a walk as its slot (%s), louder at a run (%s); leather none" % [plate_walk, plate_run])
	var light := ""
	var heavy := ""
	for id: String in Items.ids():
		if Items.weight_of(id) >= World.THUD_HEAVY_KG and heavy == "":
			heavy = id
		elif Items.weight_of(id) < World.THUD_HEAVY_KG and light == "":
			light = id
	_check(SoundKit.handled(light, "drop") == "sfx.item_drop_light" and SoundKit.handled(heavy, "drop") == "sfx.item_drop_heavy"
			and SoundKit.handled(light, "pickup") == "sfx.item_pickup_light" and SoundKit.handled(heavy, "land") == "sfx.thrown_land_heavy",
			"a thing handled: light or heavy at the sim's thud split (%s, %s)" % [light, heavy])
	var chest := Chest.new()
	_check(SoundKit.closing(chest) == "sfx.chest_close" and SoundKit.closing(null) == "", "a chest's lid shuts; nothing else")
	_check(SoundKit.opening(chest) == "sfx.chest_open", "a plain chest still opens with its lid (TASK 80)")
	var counter := Chest.new()
	counter.shop = true
	_check(SoundKit.opening(counter) == "sfx.counter_open" and SoundKit.closing(counter) == "",
			"a shop counter opens with goods set on its top and shuts with no lid of its own (TASK 80: %s, %s)"
			% [SoundKit.opening(counter), SoundKit.closing(counter)])
	var table := Chest.new()
	table.temple = true
	table.spawn_spec = {"art": "prop.offering_table"}
	_check(SoundKit.opening(table) == "sfx.offering_open" and SoundKit.closing(table) == "",
			"a temple's offering table opens with a coin laid in its bowl and shuts with no lid (TASK 86: %s, %s)"
			% [SoundKit.opening(table), SoundKit.closing(table)])
	var pack_cache := Chest.new()
	pack_cache.cache = "wilds_pack"
	pack_cache.spawn_spec = {"art": SoundKit.CACHE_PACK_ART}
	var board_cache := Chest.new()
	board_cache.cache = "wilds_floor"
	board_cache.spawn_spec = {"art": "prop.cache_floorboard"}
	var stone_cache := Chest.new()
	stone_cache.cache = "hills_cairn"
	stone_cache.spawn_spec = {"art": "prop.cache_stones"}
	var plain_cache := Chest.new()
	plain_cache.cache = "hoard"
	var locker := Locker.new()
	_check(SoundKit.opening(pack_cache) == "sfx.cache_pack_open" and SoundKit.opening(board_cache) == "sfx.floorboard_open"
			and SoundKit.opening(stone_cache) == "sfx.stones_open",
			"a cache is searched by what it is drawn as: a pack's leather, a floorboard prised up, a stone shifted (988 amended (1): %s, %s, %s)"
			% [SoundKit.opening(pack_cache), SoundKit.opening(board_cache), SoundKit.opening(stone_cache)])
	_check(SoundKit.closing(pack_cache) == "" and SoundKit.closing(board_cache) == "" and SoundKit.closing(stone_cache) == "",
			"none of them shuts with a chest's lid (988 amended (1): %s, %s, %s)"
			% [SoundKit.closing(pack_cache), SoundKit.closing(board_cache), SoundKit.closing(stone_cache)])
	_check(SoundKit.opening(plain_cache) == "sfx.chest_open" and SoundKit.closing(plain_cache) == "sfx.chest_close"
			and SoundKit.opening(locker) == "sfx.chest_open" and SoundKit.closing(locker) == "sfx.chest_close",
			"a cache drawn as a chest and a player's locker keep the chest's pair (TASK 86: %s/%s, %s/%s)"
			% [SoundKit.opening(plain_cache), SoundKit.closing(plain_cache), SoundKit.opening(locker), SoundKit.closing(locker)])
	locker.free()
	plain_cache.free()
	stone_cache.free()
	board_cache.free()
	pack_cache.free()
	table.free()
	counter.free()
	chest.free()
	_test_counter_level()
	_test_offering_level()
	_test_cache_levels()
	var someone := Player.new()
	var her := Companion.new()
	var imp := Monster.new()
	_check(SoundKit.voice(someone, "effort_swing") == "voice.effort_swing_male" and SoundKit.voice(her, "death") == "voice.death_female"
			and SoundKit.voice(imp, "effort_hurt") == "", "voices by body: a player's (male by default), a companion's (female by default), a monster none")
	someone.body = &"female"
	her.body = &"male"
	_check(SoundKit.voice(someone, "effort_hurt") == "voice.effort_hurt_female" and SoundKit.voice(her, "effort_lift") == "voice.effort_lift_male",
			"a player with the female body, a companion like Pip with the male one")
	for one: Node in [someone, her, imp]:
		one.free()
	for slot: String in ["sfx.hit_blade_flesh", "sfx.hit_blunt_flesh", "sfx.hit_fist_flesh", "sfx.block_shield", "sfx.block_weapon", "sfx.swing_heavy",
			"voice.effort_swing_male", "voice.death_female"]:
		_check(SoundKit.has(slot), "%s is a slot" % slot)
	for ground: String in SoundKit.STEP_GROUNDS:
		for mass: float in [20.0, 80.0, 150.0]:
			_check(SoundKit.has(SoundKit.footstep(ground, mass)), "%s is a slot" % SoundKit.footstep(ground, mass))


func _test_fallbacks() -> void:
	print("\n== a slot with no takes plays its fallback's, else the placeholder; fallbacks end ==")
	for slot: String in SoundKit.slots():
		var seen: Array[String] = []
		var at := slot
		while at != "" and at not in seen:
			seen.append(at)
			at = str(SoundKit.spec(at).get("fallback", ""))
			if at != "" and not SoundKit.has(at):
				break
		_check(at == "", "%s: its fallbacks are slots and end (%s)" % [slot, " -> ".join(seen)])
	# As if these had no takes yet, whatever the library holds now.
	_without_takes(["sfx.footstep_sand_medium", "sfx.knockdown", "sfx.bodyfall", "sfx.block_shield", "sfx.door_wood_break"])
	_check(SoundKit.played_from("sfx.footstep_sand_medium", false) == "sfx.footstep", "sand underfoot sounds as the footstep meanwhile")
	_check(SoundKit.played_from("sfx.footstep_grass_small", false) == "sfx.footstep_grass_medium", "a small body on grass, as a medium one meanwhile")
	_check(SoundKit.played_from("sfx.door_wood_break") == "sfx.break_wood", "a door broken sounds as wood breaking meanwhile")
	_check(SoundKit.played_from("sfx.knockdown") == "sfx.knockback_body_soft", "a knockdown, through the bodyfall, as the soft thud")
	_check(SoundKit.filled_by("sfx.hit_flesh") == "fill" and SoundKit.files("sfx.hit_flesh").size() == 5, "hit_flesh: Kenney's five")
	_check(SoundKit.played_from("sfx.block_shield") == "" and SoundKit.files("sfx.block_shield").is_empty(), "a block: nothing yet, the placeholder")
	SoundKit.reload()


## 843, sound's side: a steadied body's set by its kind, the named chiefs' by
## their base kinds, and the dull thud of a blow that doesn't rock him; each
## plays its own takes, else the stand-in it falls back to, never nothing.
func _test_steadied() -> void:
	print("\n== steadied: each body's set, the chiefs' one stamp, the unrocked thud (843) ==")
	var want := {"great_bear": "sfx.great_bear_steady", "old_wolf": "sfx.wolf_steady", "boar_king": "sfx.boar_king_steady",
			"draugr": "sfx.draugr_steady", "robber_brute": "sfx.chief_steady", "brute": "sfx.chief_steady", "sneak": "sfx.chief_steady",
			"wolf": "", "deer": "", "": ""}
	for kind: String in want:
		_check(SoundKit.steady_slot(kind) == want[kind], "%s steadied: %s" % [kind if kind != "" else "(none)", want[kind] if want[kind] != "" else "none"])
	var stand_ins := {"sfx.great_bear_steady": "sfx.great_bear_growl", "sfx.wolf_steady": "sfx.wolf_growl",
			"sfx.boar_king_steady": "sfx.boar_king_snort", "sfx.draugr_steady": "sfx.thrown_land_heavy",
			"sfx.chief_steady": "sfx.thrown_land_heavy", SoundKit.HIT_STEADIED: "sfx.boar_king_crash"}
	for slot: String in stand_ins:
		_check(SoundKit.has(slot) and SoundKit.positional(slot) and SoundKit.bus(slot) == "sfx" and SoundKit.played_from(slot, false) != "",
				"%s: placed, sfx bus, plays something (%s)" % [slot, SoundKit.played_from(slot, false)])
	_without_takes(stand_ins.keys())
	for slot: String in stand_ins:
		_check(SoundKit.played_from(slot, false) == stand_ins[slot], "%s with no takes of its own: %s meanwhile" % [slot, stand_ins[slot]])
	SoundKit.reload()

func _test_takes() -> void:
	print("
== a third-party take: listed is filled (the status says so everywhere), played once it is there ==")
	var listed := SoundKit.takes("sfx.block_shield").duplicate(true)
	_without_takes(["sfx.block_shield"])
	var sonniss := SoundKit.source("sonniss-gdc-2024")
	_check(sonniss.get("store") == "external" and str(sonniss.get("path")) == "res://art/audio/external/",
			"a Sonniss source is stored external, synced into art/audio/external/")
	# A take listed but not synced (as on a machine without the sound library).
	SoundKit.all_takes()["sfx.block_shield"] = [{"file": "sfx.block_shield.9.ogg", "from": "sonniss-gdc-2024", "sha256": "0"}]
	SoundKit.forget_files()
	_check(SoundKit.take_files("sfx.block_shield") == ["res://art/audio/external/sfx.block_shield/sfx.block_shield.9.ogg"], "it is looked for in art/audio/external/<slot>/")
	_check(SoundKit.filled_by("sfx.block_shield") == "fill" and SoundKit.played_from("sfx.block_shield", false) == "sfx.block_shield",
			"listed: filled, by the lists alone")
	_check(SoundKit.played_from("sfx.block_shield") == "" and SoundKit.files("sfx.block_shield").is_empty(), "not synced: the placeholder meanwhile")
	_check("sonniss-gdc-2024" in SoundKit._sources_of("sfx.block_shield") and "sfx.block_shield" in SoundKit.third_party_block(),
			"THIRD_PARTY's block names it under its source")
	# A Freesound take: its own licence, maker and page, credited.
	var freesound := SoundKit.source("freesound")
	_check(freesound.get("store") == "external" and FileAccess.file_exists("res://" + str(freesound.get("license_file"))),
			"Freesound is a source stored external, its licences written down")
	SoundKit.all_takes()["sfx.block_shield"] = [{"file": "sfx.block_shield.ogg", "from": "freesound", "sha256": "0",
			"original": "freesound 1: Shield [hit]", "by": "someone", "url": "https://freesound.org/s/1/", "license": "CC BY 4.0"}]
	_check("- `sfx.block_shield` (sfx.block_shield.ogg): cut from [freesound 1: Shield (hit)](https://freesound.org/s/1/) by someone, CC BY 4.0" \
			in SoundKit.third_party_block(), "THIRD_PARTY credits a take with a maker: its page, maker and licence")
	# Synced: a take that is there (a Kenney file, through its path from the slot's folder).
	SoundKit.all_takes()["sfx.block_shield"] = [{"file": "../sfx/hit_1.ogg", "from": "kenney-impact", "sha256": "0"}]
	SoundKit.source("kenney-impact")["path"] = "res://art/audio/"
	SoundKit.forget_files()
	_check(SoundKit.files("sfx.block_shield").size() == 1, "there: played (%s)" % [SoundKit.files("sfx.block_shield")])
	_check(SoundKit._played_from.get("sfx.block_shield") == "sfx.block_shield", "what a slot plays from is resolved once, kept (perf: Music weighs by it)")
	SoundKit.reload()
	_check(SoundKit._played_from.is_empty(), "reload forgets it")
	_check(SoundKit.takes("sfx.block_shield") == listed and SoundKit.source("kenney-impact")["path"] == "res://art/audio/sfx/", "reload reads the files again")


func _test_ambience_weights() -> void:
	print("
== ambience: each bed's weight by zone, roof, the clock and the weather ==")
	var clear := {"kind": "clear", "rain": 0.0, "wind": 0.0}
	var noon := Ambience.weights("outdoors", true, 1.0, 12.0, clear, 0.0)
	_check(is_equal_approx(noon["amb.forest_day"], 1.0) and noon["amb.forest_night"] == 0.0 and noon["amb.dungeon"] == 0.0
			and noon["amb.forest_dawn"] == 0.0, "outdoors at noon, clear: the forest by day alone (%s)" % [noon])
	var night := Ambience.weights("outdoors", true, DayNight.NIGHT, 0.0, clear, 0.0)
	_check(is_equal_approx(night["amb.forest_night"], 1.0) and night["amb.forest_day"] == 0.0, "at midnight: the night bed (owls)")
	var dawn := Ambience.weights("outdoors", true, 0.6, Ambience.DAWN_HOUR, clear, 0.0)
	_check(is_equal_approx(dawn["amb.forest_dawn"], 1.0) and dawn["amb.forest_day"] == 0.0, "at dawn: the dawn chorus")
	var rain := Ambience.weights("outdoors", true, 1.0, 12.0, {"kind": "rain", "rain": 1.0, "wind": 0.3}, 0.0)
	_check(is_equal_approx(rain["amb.rain"], 1.0) and is_equal_approx(rain["amb.forest_day"], 1.0 - Ambience.RAIN_HUSH)
			and is_equal_approx(rain["amb.field_wind"], 0.3), "rain: the rain bed, the birds hushed, the wind as it blows")
	var storm := Ambience.weights("outdoors", true, 0.5, 15.0, {"kind": "storm", "rain": 1.0, "wind": 1.0}, 0.0)
	_check(storm["amb.storm"] > 0.5 and storm["amb.rain"] < 0.5, "a storm: the storm bed over the rain (%.2f, %.2f)" % [storm["amb.storm"], storm["amb.rain"]])
	var roofed := Ambience.weights("outdoors", false, 1.0, 12.0, clear, 0.0)
	_check(is_equal_approx(roofed["amb.forest_day"], Ambience.ROOFED), "under a roof: outdoor beds quieter")
	var town := Ambience.weights("outdoors", true, 1.0, 12.0, clear, 1.0)
	_check(is_equal_approx(town["amb.town_day"], 1.0) and town["amb.town_night"] == 0.0, "by a town's buildings by day: its day bed")
	var town_night := Ambience.weights("outdoors", true, DayNight.NIGHT, 23.0, clear, 1.0)
	_check(is_equal_approx(town_night["amb.town_night"], 1.0) and town_night["amb.town_day"] == 0.0, "by a town's buildings at 23:00: its night bed")
	# 939: the woods past the houses. At a town's heart the forest's beds at
	# 1 - FOREST_IN_TOWN (12 dB down), by night as by day; out of town as
	# before; across the edge no step (the weight's 100 steps each within
	# FOREST_IN_TOWN / 100 of the last).
	_check(is_equal_approx(town["amb.forest_day"], 1.0 - Ambience.FOREST_IN_TOWN)
			and is_equal_approx(town_night["amb.forest_night"], 1.0 - Ambience.FOREST_IN_TOWN)
			and is_equal_approx(noon["amb.forest_day"], 1.0),
			"in a town's heart the forest 12 dB down (%.2f by day, %.2f by night), out of town full" % [town["amb.forest_day"], town_night["amb.forest_night"]])
	var last := 1.0
	var worst := 0.0
	for i in range(1, 101):
		var at := Ambience.weights("outdoors", true, 1.0, 12.0, clear, i / 100.0)["amb.forest_day"] as float
		worst = maxf(worst, absf(at - last))
		last = at
	_check(worst <= Ambience.FOREST_IN_TOWN / 100.0 + 0.0001, "the forest across a town's edge: no step (the largest %.4f a hundredth)" % worst)
	var deep_town := Ambience.weights("outdoors", true, 1.0, 12.0, clear, 1.0, 1.0)
	_check(is_equal_approx(deep_town["amb.forest_deep_day"], 1.0 - Ambience.FOREST_IN_TOWN),
			"the deep forest's beds down in a town the same")
	# The town through a roof (939): its bed at ROOFED as the forest's; inside
	# a town's own building (an interior naming its town) heard through the
	# walls at ROOFED, by day and by night; none inside a building of no town
	# or under stone.
	var town_roofed := Ambience.weights("outdoors", false, 1.0, 12.0, clear, 1.0)
	_check(is_equal_approx(town_roofed["amb.town_day"], Ambience.ROOFED)
			and is_equal_approx(town_roofed["amb.forest_day"], Ambience.ROOFED * (1.0 - Ambience.FOREST_IN_TOWN)),
			"under a roof in a town: its bed at %.2f, the forest under it" % town_roofed["amb.town_day"])
	var inn := Ambience.weights("indoors", false, 1.0, 12.0, clear, 0.0, 0.0, 0.0, -1.0, "", true)
	var inn_night := Ambience.weights("indoors", false, DayNight.NIGHT, 23.0, clear, 0.0, 0.0, 0.0, -1.0, "", true)
	_check(is_equal_approx(inn["amb.town_day"], Ambience.ROOFED) and inn["amb.town_night"] == 0.0
			and is_equal_approx(inn_night["amb.town_night"], Ambience.ROOFED) and inn["amb.forest_day"] == 0.0,
			"inside a town's building: the town through its walls (%.2f by day, %.2f by night), no forest" % [inn["amb.town_day"], inn_night["amb.town_night"]])
	_check(Ambience.weights("indoors", false, 1.0, 12.0, clear, 0.0)["amb.town_day"] == 0.0
			and Ambience.weights("dungeon", false, 1.0, 12.0, clear, 0.0, 0.0, 0.0, -1.0, "", true)["amb.town_day"] == 0.0,
			"inside a building of no town, or under stone: no town")
	var through := Ambience.new()
	through._town_muffled = true
	var muffled_bus := through._town_bus()
	through._town_muffled = false
	_check(muffled_bus == "Ambience" + Sfx.MUFFLED_SUFFIX and through._town_bus() == "Ambience",
			"the chatter and arrival muffled with the town's bed (%s)" % muffled_bus)
	through.free()
	# The Mughouse's own terrain names its town, as Ambience reads it.
	var mughouse := Level.load_level("umbrage_tavern")
	_check(not mughouse.is_empty() and str(mughouse["terrain"].get("town", "")) == "wilds/store"
			and str(Level.load_level("wilds")["terrain"].get("town", "")) == "",
			"the Mughouse's terrain names its town (%s); the wilds' is empty" % [mughouse.get("terrain", {}).get("town", "missing")])
	# Its takes (the town's night heard: wind in the eaves and timber) run
	# minutes each, so no loop comes round that a player could count.
	var night_lengths: Array[float] = []
	for path: String in SoundKit.files("amb.town_night"):
		night_lengths.append(snappedf((load(path) as AudioStream).get_length(), 1.0))
	_check(night_lengths.is_empty() or night_lengths.size() >= 2 and night_lengths.min() >= 200.0,
			"the town's night bed: two takes or more, each over 200 s (%s)" % [night_lengths if not night_lengths.is_empty() else "no takes"])
	var dungeon := Ambience.weights("dungeon", true, 1.0, 12.0, {"kind": "storm", "rain": 1.0, "wind": 1.0}, 0.0)
	_check(dungeon["amb.dungeon"] == 1.0 and dungeon["amb.rain"] == 0.0 and dungeon["amb.forest_day"] == 0.0, "under stone: the dungeon bed, no weather")
	_check(dungeon["amb.mine_tunnel"] == 0.0 and dungeon["amb.mine_chamber"] == 0.0, "no mine: no mine bed")
	var tunnel := Ambience.weights("dungeon", false, 1.0, 12.0, clear, 0.0, 0.0, 0.0, 0.0)
	_check(tunnel["amb.mine_tunnel"] == 1.0 and tunnel["amb.mine_chamber"] == 0.0 and tunnel["amb.dungeon"] == 0.0,
			"in a mine's tunnel (769 amended (4)): its own near-silent bed, never the crypt's cave bed (%s)" % [tunnel])
	var chamber := Ambience.weights("cave", false, 1.0, 12.0, clear, 0.0, 0.0, 0.0, 1.0)
	_check(chamber["amb.mine_chamber"] == 1.0 and chamber["amb.mine_tunnel"] == 0.0 and chamber["amb.dungeon"] == 0.0,
			"in a mine's chamber: the chamber's bed")
	var corridor: Dictionary = {}
	var room: Dictionary = {}
	for x in range(-10, 11):
		for y in range(0, 2):
			corridor[Vector2i(x, y)] = true
		for y in range(-5, 6):
			room[Vector2i(x, y)] = true
	_check(Ambience.openness(corridor, Vector2i(0, 0)) == 0.0 and Ambience.openness(room, Vector2i(0, 0)) == 1.0,
			"a two-wide corridor reads as a tunnel (%.2f), an open room as a chamber (%.2f)"
			% [Ambience.openness(corridor, Vector2i(0, 0)), Ambience.openness(room, Vector2i(0, 0))])
	var floor_cells: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	var parts := Ambience.mine_parts({"floor": floor_cells, "decor": [
			{"cell": Vector2i(1, 1), "out": Vector2i(0, -1), "kind": "mine_lamp", "variant": 1},
			{"cell": Vector2i(1, 1), "out": Vector2i(1, 0), "kind": "mine_arch", "variant": 1, "width": 3},
			{"cell": Vector2i(2, 1), "out": Vector2i(1, 0), "kind": "mine_track", "variant": 1},
			{"cell": Vector2i(3, 1), "out": Vector2i(0, 0), "kind": "barrel", "variant": 1}]})
	_check(not parts.is_empty() and parts["lamps"] == [Vector2i(1, 1)] and parts["timbers"] == [Vector2i(2, 1)] and parts["floor"].size() == 3,
			"a mine's parts from its decor: the lamp, the arch's middle, its floor (%s)" % [parts])
	_check(Ambience.mine_parts({"floor": floor_cells, "decor": [{"cell": Vector2i(1, 1), "out": Vector2i(0, 0), "kind": "barrel", "variant": 1}]}).is_empty(),
			"no mine piece: no mine")
	for slot: String in ["amb.mine_drip", "amb.timber_creak", "amb.lamp_hiss", "sfx.pick_strike", "sfx.ore_sack", "sfx.minecart_roll", "sfx.minecart_stop"]:
		_check(SoundKit.positional(slot) and SoundKit.noise(slot) == "" and not SoundKit.takes(slot).is_empty(), "%s: placed, no sim noise, takes of its own" % slot)
	_check(not SoundKit.positional("amb.mine_tunnel") and not SoundKit.positional("amb.mine_chamber")
			and not SoundKit.takes("amb.mine_tunnel").is_empty() and not SoundKit.takes("amb.mine_chamber").is_empty(), "the mine's beds: everywhere, with takes")
	_check(SoundKit.reach("sfx.pick_strike") >= Ambience.DRIP_FAR and SoundKit.reach("amb.mine_drip") >= Ambience.DRIP_FAR
			and SoundKit.reach("amb.timber_creak") >= Ambience.TIMBER_NEAR, "a drop heard from as far as it falls, a creak from its nearest timber")
	# A beast's cave (795 amended): its own bed, never the crypt's or a mine's.
	var lair := Ambience.weights("cave", false, 1.0, 12.0, clear, 0.0, 0.0, 0.0, -1.0, "cave_lair")
	_check(lair["amb.lair_cave"] == 1.0 and lair["amb.dungeon"] == 0.0 and lair["amb.mine_tunnel"] == 0.0 and lair["amb.mine_chamber"] == 0.0,
			"in a cave_lair: the lair's bed alone (%s)" % [lair])
	_check(Ambience.weights("cave", false, 1.0, 12.0, clear, 0.0)["amb.lair_cave"] == 0.0
			and Ambience.weights("outdoors", true, 1.0, 12.0, clear, 0.0, 0.0, 0.0, -1.0, "thicket")["amb.forest_day"] > 0.0,
			"no ambience key: no lair bed; a thicket under the sky: the forest's beds as outside")
	var said: Array[String] = []
	_check(Level.ambience_from({"ambience": "cave_lair"}, said) == "cave_lair" and Level.ambience_from({}, said) == "" and said.is_empty()
			and Level.ambience_from({"ambience": "cavern"}, said) == "" and said.size() == 1,
			"level.json's ambience: cave_lair read, none \"\", an unknown one \"\" and said (%s)" % [said])
	_check(not SoundKit.positional("amb.lair_cave") and not SoundKit.takes("amb.lair_cave").is_empty()
			and SoundKit.positional("amb.skylight_air") and SoundKit.noise("amb.skylight_air") == "" and SoundKit.takes("amb.skylight_air").size() >= 2
			and SoundKit.reach("amb.skylight_air") <= 6, "the lair's bed everywhere; the skylight's air placed, near (%d), takes of its own" % SoundKit.reach("amb.skylight_air"))
	# 795 amended (2): the camps' murmur, by 793's "mix", while a holder lives
	# by the fire.
	var camps: Array = [{"at": Vector2i(10, 10), "mix": "bandit"}, {"at": Vector2i(30, 10), "mix": "trader"},
		{"at": Vector2i(50, 10), "mix": "mixed"}]
	var far := Vector2i(50 + Ambience.CAMP_HELD_CELLS + 1, 10)
	var held := Ambience.held_camps(camps, {"bandits": [Vector2i(13, 12), far] as Array[Vector2i], "traders": [] as Array[Vector2i]})
	_check(held["amb.camp_bandit"] == [Vector2i(10, 10)] and held["amb.camp_trader"].is_empty(),
			"a bandit within CAMP_HELD_CELLS: its camp's talk; one past it: the mixed camp silent; no trader, no traders' talk (%s)" % [held])
	held = Ambience.held_camps(camps, {"bandits": [Vector2i(50, 13), Vector2i(30, 10)] as Array[Vector2i], "traders": [Vector2i(30, 11)] as Array[Vector2i]})
	_check(held["amb.camp_bandit"] == [Vector2i(50, 10)] and held["amb.camp_trader"] == [Vector2i(30, 10)],
			"a mixed camp held by bandits, its trader away: their talk alone; a trader at his fire: his; a bandit at a trader camp: none of theirs (%s)" % [held])
	held = Ambience.held_camps(camps, {"bandits": [] as Array[Vector2i], "traders": [Vector2i(51, 10)] as Array[Vector2i]})
	_check(held["amb.camp_bandit"].is_empty() and held["amb.camp_trader"] == [Vector2i(50, 10)],
			"a mixed camp cleared of bandits, its trader back at the fire: only his talk (%s)" % [held])
	held = Ambience.held_camps(camps, {})
	_check(held["amb.camp_bandit"].is_empty() and held["amb.camp_trader"].is_empty(), "every camp emptied: no murmur")
	var forest_camps := Level.camps_of(Level.load_level("forest").get("places", {}))
	var mixes := {}
	for camp: Dictionary in forest_camps:
		mixes[camp["mix"]] = true
	_check(forest_camps.size() >= 3 and mixes.has("bandit") and mixes.has("trader") and mixes.has("mixed")
			and "captive" not in Ambience.CAMP_HOLDERS,
			"the forest's camps read with their mix (%d: %s); a captive holds nothing" % [forest_camps.size(), mixes.keys()])
	_check(SoundKit.positional("amb.camp_bandit") and SoundKit.noise("amb.camp_bandit") == "" and SoundKit.takes("amb.camp_bandit").size() >= 3
			and SoundKit.positional("amb.camp_trader") and SoundKit.noise("amb.camp_trader") == "" and SoundKit.takes("amb.camp_trader").size() >= 3,
			"the murmurs placed, unheard by monsters, three takes each")
	_test_camps_heard()
	# 795 amended (3): a beast's cave's way out breathes wind; the wolves growl.
	var bear_cave := Level.load_level("bear_cave")
	var cave_mouths: Array = bear_cave.get("terrain", {}).get("lair_mouths", [])
	var no_lair: Array = Level.lair_mouths_of("", [{"tile": Vector2i(3, 3)}] as Array[Dictionary])
	var wolf_mouths: Array = Level.load_level("wolf_cave").get("terrain", {}).get("lair_mouths", [])
	_check(cave_mouths == [Vector2i(4, 26)] and wolf_mouths == [Vector2i(6, 24)] and no_lair.is_empty()
			and Level.load_level("forest").get("terrain", {}).get("lair_mouths", []).is_empty(),
			"the bear's and the wolves' caves' mouths their links' cells (%s, %s); no mouths but a cave_lair's" % [cave_mouths, wolf_mouths])
	_check(SoundKit.positional("amb.cave_mouth_wind") and SoundKit.noise("amb.cave_mouth_wind") == ""
			and SoundKit.reach("amb.cave_mouth_wind") <= 10 and SoundKit.takes("amb.cave_mouth_wind").size() >= 3,
			"the mouth's wind placed, unheard by monsters, within 10, three takes")
	_check(SoundKit.idle("wolf").has("sfx.wolf_growl") and SoundKit.positional("sfx.wolf_growl") and SoundKit.noise("sfx.wolf_growl") == ""
			and SoundKit.bus("sfx.wolf_growl") == "voice" and SoundKit.reach("sfx.wolf_growl") <= 8
			and int(SoundKit.IDLE_APART_MS.get("sfx.wolf_growl", 0)) >= 4000 and SoundKit.takes("sfx.wolf_growl").size() >= 3,
			"a wolf at peace growls, near, unheard by monsters, never two within IDLE_APART_MS, three takes or more")
	_check(noon["amb.forest_deep_day"] == 0.0 and noon["amb.rain_canopy"] == 0.0 and noon["amb.drips"] == 0.0,
			"no canopy: no deep forest, no crowns, no drips")
	var deep := Ambience.weights("outdoors", true, 1.0, 12.0, clear, 0.0, 1.0)
	_check(is_equal_approx(deep["amb.forest_deep_day"], 1.0) and is_equal_approx(deep["amb.forest_day"], 1.0 - Ambience.DEEP)
			and deep["amb.forest_deep_night"] == 0.0, "under a full roof at noon: the deep forest by day over the open's (%s)" % [deep])
	var deep_night := Ambience.weights("outdoors", true, DayNight.NIGHT, 0.0, clear, 0.0, 0.5)
	_check(is_equal_approx(deep_night["amb.forest_deep_night"], 0.5) and is_equal_approx(deep_night["amb.forest_night"], 1.0 - Ambience.DEEP * 0.5),
			"half under the roof at midnight: the deep night bed half in")
	var crowns := Ambience.weights("outdoors", true, 1.0, 12.0, {"kind": "rain", "rain": 1.0, "wind": 0.0}, 0.0, 1.0, 1.0)
	_check(is_equal_approx(crowns["amb.rain_canopy"], 1.0) and is_equal_approx(crowns["amb.rain"], 1.0 - Ambience.CANOPY_RAIN)
			and is_equal_approx(crowns["amb.drips"], 1.0), "rain under the roof: on the crowns, little through, dripping")
	var after := Ambience.weights("outdoors", true, 1.0, 12.0, clear, 0.0, 0.8, 0.4)
	_check(after["amb.rain_canopy"] == 0.0 and is_equal_approx(after["amb.drips"], 0.4), "after the rain: the drips as Weather.drip_at has them")
	var roofed_deep := Ambience.weights("outdoors", false, 1.0, 12.0, clear, 0.0, 1.0, 1.0)
	_check(is_equal_approx(roofed_deep["amb.drips"], Ambience.ROOFED) and is_equal_approx(roofed_deep["amb.forest_deep_day"], Ambience.ROOFED),
			"under a roof in the forest: its beds quieter too")
	# Night's voices (Jeff: "no birds at night, maybe owls bats").
	var by_day := Ambience.calls("outdoors", 1.0, clear, 1.0, 1.0)
	_check(by_day["amb.owl"] == 0.0 and by_day["amb.bat"] == 0.0, "by day: no owls, no bats")
	var open_night := Ambience.calls("outdoors", DayNight.NIGHT, clear, 0.0, 0.0)
	var roofed_night := Ambience.calls("outdoors", DayNight.NIGHT, clear, 1.0, 0.0)
	_check(is_equal_approx(roofed_night["amb.owl"], 1.0 / Ambience.OWL_SECONDS) and is_equal_approx(open_night["amb.owl"] * 4.0, roofed_night["amb.owl"]),
			"at night an owl now and then, more under the roof (every %.0f s, %.0f s in the open)" % [1.0 / roofed_night["amb.owl"], 1.0 / open_night["amb.owl"]])
	var edge_night := Ambience.calls("outdoors", DayNight.NIGHT, clear, 0.5, 0.0)
	_check(is_equal_approx(edge_night["amb.bat"], 1.0 / Ambience.BAT_SECONDS) and roofed_night["amb.bat"] == 0.0 and open_night["amb.bat"] == 0.0,
			"bats by the canopy's edge, not deep under it nor out in the open")
	_check(is_equal_approx(Ambience.calls("outdoors", DayNight.NIGHT, clear, 0.0, 1.0)["amb.bat"], 1.0 / Ambience.BAT_SECONDS), "bats by a tower")
	var wet_night := Ambience.calls("outdoors", DayNight.NIGHT, {"kind": "rain", "rain": 1.0, "wind": 0.0}, 1.0, 0.0)
	_check(wet_night["amb.owl"] < roofed_night["amb.owl"] * 0.5, "rain hushes them")
	var under := Ambience.calls("dungeon", DayNight.NIGHT, clear, 1.0, 1.0)
	_check(under["amb.owl"] == 0.0 and under["amb.bat"] == 0.0, "none under stone")
	for slot: String in ["amb.owl", "amb.bat"]:
		_check(SoundKit.has(slot) and SoundKit.positional(slot) and SoundKit.reach(slot) > 0, "%s is a call from somewhere" % slot)
	# A stream heard from the nearest point of its course (decision 505).
	var course: Array[Vector2i] = [Vector2i(0, 0), Vector2i(4, 0), Vector2i(5, 1), Vector2i(5, 6)]
	var beside := Ambience.nearest_on(course, Vector2(2, 3))
	_check(beside.at == 0 and is_equal_approx(beside.t, 0.5) and is_equal_approx(beside.distance, 3.0), "a stream: beside its middle, the point across from you (%s)" % beside)
	var by_bend := Ambience.nearest_on(course, Vector2(8, 4))
	_check(by_bend.at == 2 and is_equal_approx(by_bend.t, 0.6) and is_equal_approx(by_bend.distance, 3.0), "a stream round a bend: along its last reach (%s)" % by_bend)
	var past := Ambience.nearest_on(course, Vector2(5, 10))
	_check(past.at == 2 and is_equal_approx(past.t, 1.0) and is_equal_approx(past.distance, 4.0), "past its end: its end (%s)" % past)
	_check(Ambience.nearest_on([Vector2i(3, 3)], Vector2(3, 7)).distance == 4.0 and Ambience.nearest_on([], Vector2.ZERO).is_empty(), "one cell; none")
	_check(SoundKit.positional("amb.stream") and SoundKit.reach("amb.stream") >= 12, "a stream heard from %d cells" % SoundKit.reach("amb.stream"))
	# A pond heard from the nearest point of its shore, round the ring (805 amended (9)).
	var pond := {"closed": true, "curve": {"points": PackedVector2Array([Vector2(0, 0), Vector2(6, 0), Vector2(6, 4), Vector2(0, 4)])}}
	var bank := Ambience.pond_shore(pond, Vector2(3, -2))
	var round_back := Ambience.pond_shore(pond, Vector2(-3, 2))
	_check(not bank.is_empty() and (bank.at as Vector2).is_equal_approx(Vector2(3, 0)) and is_equal_approx(bank.distance, 2.0)
			and (round_back.at as Vector2).is_equal_approx(Vector2(0, 2)) and is_equal_approx(round_back.distance, 3.0),
			"a pond: the shore across from you, and on its closing side (%s; %s)" % [bank, round_back])
	_check(Ambience.pond_shore({"closed": false, "curve": pond.curve}, Vector2(3, -2)).is_empty() and Ambience.pond_shore({}, Vector2.ZERO).is_empty(),
			"a stream's or a river's curve is no pond")
	_check(SoundKit.positional("amb.pond") and SoundKit.reach("amb.pond") >= 8, "a pond heard from %d cells" % SoundKit.reach("amb.pond"))
	for slot: String in ["sfx.fish_wait", "sfx.fish_missed"]:
		_check(SoundKit.positional(slot) and SoundKit.reach(slot) > 0, "%s heard at the float, from %d cells" % [slot, SoundKit.reach(slot)])
	# A stream's fall (decision 557): louder the further it drops.
	_check(is_equal_approx(Ambience.fall_db(Client3D.FALL_LEAST), Ambience.FALL_DB.x) and is_equal_approx(Ambience.fall_db(3.0), Ambience.FALL_DB.y)
			and Ambience.fall_db(0.46) > Ambience.FALL_DB.x and Ambience.fall_db(0.46) < Ambience.FALL_DB.y,
			"a fall: %.1f dB at the least, %.1f at the hills' 0.46 m, %.1f at 3 m" % [Ambience.fall_db(Client3D.FALL_LEAST), Ambience.fall_db(0.46), Ambience.fall_db(3.0)])
	_check(SoundKit.positional("amb.falls") and SoundKit.reach("amb.falls") > 0, "a fall heard from %d cells" % SoundKit.reach("amb.falls"))
	for bed: String in Ambience.BEDS:
		_check(SoundKit.has(bed) and not SoundKit.positional(bed), "%s is a flat slot" % bed)


## 578 amended (4): the town by day. The market once on arriving (after
## three minutes outside every town, or on joining; never twice in ten, never
## at night, a door no arrival), the chatter in bursts with rests, the far
## work only beyond a stroke's range, and the meadow under it all.
func _test_town_day() -> void:
	print("\n== the town by day: the market once on arriving, chatter in bursts, far work, the meadow under it (578 amended (4)) ==")
	var day := 1.0
	var minute := func(state: Dictionary, seconds: float, outdoors: bool, town: float, share: float) -> int:
		var cues := 0
		var steps := int(seconds / Ambience.WEIGH_EVERY)
		for i in steps:
			cues += 1 if Ambience.arrival_step(state, outdoors, town, share, Ambience.WEIGH_EVERY) else 0
		return cues
	var state := Ambience.arrival_state()
	_check(minute.call(state, 5.0, true, 1.0, day) == 1, "joining into a town by day: the market once")
	_check(minute.call(state, 60.0, true, 1.0, day) == 0, "standing in town a minute: not again")
	_check(minute.call(state, 600.0, true, 0.0, day) + minute.call(state, 5.0, true, 1.0, day) == 1,
			"out ten minutes and back by day: the market again")
	state = {"outside": 0.0, "since_cue": INF}
	_check(minute.call(state, 170.0, true, 0.0, day) + minute.call(state, 5.0, true, 1.0, day) == 0,
			"out of every town's reach under three minutes and back: no cue")
	state = Ambience.arrival_state()
	minute.call(state, 5.0, true, 1.0, day)
	_check(minute.call(state, 200.0, true, 0.0, day) + minute.call(state, 5.0, true, 1.0, day) == 0,
			"out over three minutes but back within ten of the last cue: none")
	state = Ambience.arrival_state()
	_check(minute.call(state, 5.0, true, 1.0, 0.0) == 0, "joining into a town at night: none")
	_check(minute.call(state, 200.0, true, 0.0, 0.0) + minute.call(state, 5.0, true, 1.0, 0.0) == 0, "arriving at night: none")
	state = {"outside": 0.0, "since_cue": INF}
	_check(minute.call(state, 900.0, false, 0.0, day) + minute.call(state, 5.0, true, 1.0, day) == 0,
			"fifteen minutes indoors, then out of the door into the town: no arrival")
	state = {"outside": 0.0, "since_cue": INF}
	_check(minute.call(state, 200.0, true, 0.3, day) + minute.call(state, 5.0, true, 1.0, day) == 0,
			"at a town's edge (its weight under the arrival's) three minutes, then in: no arrival")
	state = {"outside": 0.0, "since_cue": INF}
	_check(minute.call(state, 200.0, true, 0.0, day) + minute.call(state, 1.0, true, 1.0, day) == 1,
			"a respawn or a link into town after three minutes in the wilds: an arrival (the same rule)")
	var full := float(Ambience.TOWN_DAY["cue_full_s"])
	var fade := float(Ambience.TOWN_DAY["cue_fade_s"])
	_check(Ambience.cue_envelope(0.0) == 1.0 and Ambience.cue_envelope(full) == 1.0
			and is_equal_approx(Ambience.cue_envelope(full + fade / 2.0), 0.5) and Ambience.cue_envelope(full + fade) == 0.0,
			"the market: full %.0f s, gone over the next %.0f" % [full, fade])
	var rng := RandomNumberGenerator.new()
	rng.seed = 578
	var lengths: Array[float] = []
	var gaps: Array[float] = []
	var overlaps := 0
	for i in 2000:
		var length := Ambience.burst_length(rng)
		var gap := Ambience.next_burst_in(length, rng)
		lengths.append(length)
		gaps.append(gap - length)
		overlaps += 1 if gap < length else 0
	var burst: Vector2 = Ambience.TOWN_DAY["burst_s"]
	var rest: Vector2 = Ambience.TOWN_DAY["rest_s"]
	var rests := gaps.filter(func(gap: float) -> bool: return gap >= 0.0)
	_check(lengths.min() >= burst.x and lengths.max() <= burst.y and rests.min() >= rest.x and rests.max() <= rest.y
			and absf(overlaps / 2000.0 - float(Ambience.TOWN_DAY["overlap"])) < 0.03,
			"the chatter: bursts of %.1f-%.1f s, rests of %.1f-%.1f s, %.0f%% begun over the last" % [lengths.min(), lengths.max(),
			rests.min(), rests.max(), overlaps / 20.0])
	var fade_in := float(Ambience.TOWN_DAY["burst_fade_s"])
	_check(Ambience.burst_envelope(0.0, 6.0) == 0.0 and Ambience.burst_envelope(fade_in, 6.0) == 1.0
			and Ambience.burst_envelope(3.0, 6.0) == 1.0 and Ambience.burst_envelope(6.0, 6.0) == 0.0, "a burst fades in and out")
	var reach := SoundKit.reach("sfx.chop_wood")
	var far := int(Ambience.TOWN_DAY["far_reach"])
	_check(Ambience.is_far("chop", reach, reach + 1, true) and Ambience.is_far("saw", reach, far, true)
			and Ambience.is_far("hammer", reach, 20, true), "far work: an axe, a saw or a hammer beyond its range, out to %d cells" % far)
	_check(not Ambience.is_far("chop", reach, reach, true) and not Ambience.is_far("chop", reach, far + 1, true)
			and not Ambience.is_far("chop", reach, 20, false) and not Ambience.is_far("", reach, 20, true)
			and not Ambience.is_far("hoe", reach, 20, true) and not Ambience.is_far("sweep", reach, 20, true),
			"none within its range (Sfx's), past %d cells, from indoors, from no work or another work" % far)
	for slot: String in ["amb.town_arrival", "amb.town_chatter"]:
		_check(SoundKit.has(slot) and not SoundKit.positional(slot) and SoundKit.bus(slot) == "ambience", "%s: a flat ambience slot" % slot)
	var day_lengths: Array[float] = []
	for path: String in SoundKit.files("amb.town_day"):
		day_lengths.append(snappedf((load(path) as AudioStream).get_length(), 1.0))
	_check(day_lengths.is_empty() or day_lengths.size() >= 2 and day_lengths.min() >= 200.0,
			"the town's day bed (the meadow): two takes or more, each over 200 s (%s)" % [day_lengths if not day_lengths.is_empty() else "no takes"])
	var chatter_lengths: Array[float] = []
	for path: String in SoundKit.files("amb.town_chatter"):
		chatter_lengths.append(snappedf((load(path) as AudioStream).get_length(), 1.0))
	_check(chatter_lengths.is_empty() or chatter_lengths.size() >= 5 and chatter_lengths.min() > burst.y,
			"the chatter: five takes or more (six landed; one may be dropped on Jeff's ear), each longer than a burst (%s)" % [chatter_lengths if not chatter_lengths.is_empty() else "no takes"])
	_check(SoundKit.files("amb.town_arrival").is_empty() or SoundKit.files("amb.town_arrival").size() >= 5,
			"the arrival: five stretches of the market or more (%d)" % SoundKit.files("amb.town_arrival").size())
	_test_no_loop()


## 920, the tavern's sound: the hearth's slot (a loop heard across a room,
## takes of its own levelled to one body), the room's talk (a bed playing the
## town's chatter takes, its weight by goers), the taverner's cup (a
## positional one-shot, short range), and the talk dealt for an hour with no
## piece twice in a deck nor at a seam.
## 940: a town's people at rest: the words they may sound at, each kind's
## slot by body, never a cough (kept for the sick), and the five slots: one-shots on the voice bus, heard to
## Client3D.PEOPLE_REACH, under a footstep, each take under a second.
## 955: a biter's blow heard as jaws. The snap in place of the whoosh, the bite in place of
## the thud (metal on plate and mail), and the told bite's own cry, which no other tell
## of the old grey's makes.
func _test_biters() -> void:
	print("\n== the wolves' bite heard as jaws: snap, bite, and the told bite's snarl (955) ==")
	_check(SoundKit.has(SoundKit.SNAP) and SoundKit.has(SoundKit.BITE) and SoundKit.has("sfx.wolf_snarl"), "the three slots are in the manifest")
	_check(str(SoundKit.spec(SoundKit.BITE).get("fallback", "")) == "sfx.hit_flesh" and str(SoundKit.spec(SoundKit.SNAP).get("fallback", "")) == "sfx.swing"
			and not SoundKit.spec("sfx.wolf_snarl").has("fallback"),
			"without their takes the bite falls to the thud and the snap to the whoosh; the snarl has no fallback (a warning is never blipped)")
	_check(SoundKit.snap("wolf") == SoundKit.SNAP and SoundKit.snap("old_wolf") == SoundKit.SNAP
			and SoundKit.snap("boar") == "" and SoundKit.snap("great_bear") == "" and SoundKit.snap("") == "",
			"a wolf's and the old grey's jaws snap; a boar's, a bear's, anyone else's swing is no bite")
	_check(SoundKit.bite("old_wolf") == SoundKit.BITE and SoundKit.bite("wolf", "leather") == SoundKit.BITE
			and SoundKit.bite("wolf", "mail") == "" and SoundKit.bite("old_wolf", "plate") == "" and SoundKit.bite("hill_cat") == "",
			"a bite on flesh or leather is jaws; on mail or plate it stays metal; a cat's blow is no bite")
	_check(SoundKit.tell_cry("old_wolf", "lunge") == "" and SoundKit.tell_cry("old_wolf", "howl") == ""
			and SoundKit.tell_cry("old_wolf", "pant") == "" and SoundKit.tell_cry("great_bear", "bite") == ""
			and SoundKit.cry("old_wolf", "lunge") == "sfx.wolf_lunge" and SoundKit.cry("old_wolf", "lunge") != "sfx.wolf_snarl",
			"his lunge, howl and pant have no tell cry here (the server cries them: the lunge sfx.wolf_lunge), so the bite's warning sounds as none of them")
	var lunge_db := SoundKit.volume_db("sfx.wolf_lunge")
	var snarl_db := SoundKit.volume_db("sfx.wolf_snarl")
	_check(snarl_db <= lunge_db - 4.0, "the bite's snarl %.0f dB sits 4 dB or more under the lunge's %.0f dB" % [snarl_db, lunge_db])
	if SoundKit.files("sfx.wolf_snarl").is_empty():
		_check(SoundKit.tell_cry("old_wolf", "bite") == "", "its takes not synced here: the told bite silent, never a placeholder")
	else:
		_check(SoundKit.tell_cry("old_wolf", "bite") == "sfx.wolf_snarl" and SoundKit.tell_cry("wolf", "bite") == "sfx.wolf_snarl",
				"the told bite snarls")
		# Each take over inside the red (his lead's ticks), at his pitch slowed by the jitter's most.
		var red := int(Monster.fight_for("old_wolf").get("lead_ticks", Monster.LEAD_TICKS)) * World.TICK_DT
		var slowest := float(SoundKit.CREATURE_PITCH.get("old_wolf", 1.0)) * (1.0 - Sfx.PITCH_JITTER)
		var longest := 0.0
		for path: String in SoundKit.files("sfx.wolf_snarl"):
			longest = maxf(longest, (load(path) as AudioStream).get_length() / slowest)
		_check(longest > 0.0 and longest <= red - 0.05, "each snarl heard ends by %.2f s, inside his %.1f s red" % [longest, red])


## 952 amended (2): each pick take's strike, its loudest 125 ms window's RMS in
## dBFS (C:/dev/review/sound/task31/strike.py, 12-08); sfx.digger_pick.5 (-18.7)
## re-cut as .6. The fist's hit by the same measure (its one take). 952 amended
## (3): the settled read at each den's track start, the road cell its worn track
## leaves (the ears tour's dens leg on maps' re-placed dens, noon, clear weather
## held at its own amounts, rain 0 in every window, 12-10, at the slot's -6):
## its strikes' median heard there, less that -6 (so at a gain of 0), and the
## loudest standing bed there (heard in every snapshot, gain + the take's mean),
## by name. The weaker stand sits DENS_OVER_DB over its bed, the other at most
## DENS_OVER_MAX_DB (the coordinator's rule, 12-10).
const DIG_STRIKES_DB := {"sfx.digger_pick.ogg": -27.0, "sfx.digger_pick.2.ogg": -27.0, "sfx.digger_pick.3.ogg": -27.9,
	"sfx.digger_pick.4.ogg": -25.3, "sfx.digger_pick.6.ogg": -26.7}
const DIG_STRIKE_SPREAD_DB := 3.0
const DIG_GAIN_DB := -5.0
const FIST_STRIKE_DB := -5.8
const FIST_GAIN_DB := -2.0
const DENS_TRACKS_DB := {"den 1 (156, 204)": [-43.6, -54.8, "the town's day bed"],
	"den 2 (132, 201)": [-37.9, -50.1, "the forest's day bed"]}
const DENS_OVER_DB := 6.0
const DENS_OVER_MAX_DB := 9.0


## TASK 80: the shop counter's open, measured off its takes (ffmpeg volumedetect's mean,
## strike.py's loudest 125 ms) beside the chest's open it replaced at a counter.
const COUNTER_TAKES_DB := {"sfx.counter_open.ogg": [-30.3, -24.8], "sfx.counter_open.2.ogg": [-32.3, -25.1]}
const CHEST_OPEN_TAKES_DB := {"sfx.chest_open.ogg": [-41.9, -35.0], "sfx.chest_open.2.ogg": [-25.8, -22.2]}
const COUNTER_UNDER_CHEST_DB := 6.0


## TASK 80: a shop counter's open is a soft set-down: no sim noise (heard by its own range,
## the cup's 6 cells), its two takes level by strike, and its gain sets it about 6 dB under a
## chest's open both by take mean and by strike (each averaged over the slot's takes in dB).
func _test_counter_level() -> void:
	print("\n== the shop counter's open, under a chest's (TASK 80) ==")
	var slot := "sfx.counter_open"
	_check(SoundKit.has(slot) and SoundKit.positional(slot) and SoundKit.bus(slot) == "sfx" and SoundKit.noise(slot) == ""
			and SoundKit.reach(slot) == 6 and not SoundKit.spec(slot).has("fallback"),
			"its slot: positional on the sfx bus, no sim noise, heard 6 cells, no fallback to the chest (%d)" % SoundKit.reach(slot))
	var gain := float(SoundKit.spec(slot).get("volume_db", 0.0))
	var chest_gain := float(SoundKit.spec("sfx.chest_open").get("volume_db", 0.0))
	var unders: Array[float] = []
	for k in 2:  # 0: by take mean, 1: by strike
		var ours := 0.0
		for take: String in COUNTER_TAKES_DB:
			ours += float(COUNTER_TAKES_DB[take][k]) / COUNTER_TAKES_DB.size()
		var theirs := 0.0
		for take: String in CHEST_OPEN_TAKES_DB:
			theirs += float(CHEST_OPEN_TAKES_DB[take][k]) / CHEST_OPEN_TAKES_DB.size()
		unders.append((chest_gain + theirs) - (gain + ours))
	_check(absf(unders[0] - COUNTER_UNDER_CHEST_DB) <= 1.0 and absf(unders[1] - COUNTER_UNDER_CHEST_DB) <= 1.0,
			"heard %.1f dB under a chest's open by take mean, %.1f by strike (gain %.1f against the chest's %.1f), each within 1 of 6"
			% [unders[0], unders[1], gain, chest_gain])
	_check(absf(float(COUNTER_TAKES_DB["sfx.counter_open.ogg"][1]) - float(COUNTER_TAKES_DB["sfx.counter_open.2.ogg"][1])) <= 1.0,
			"its two takes level by strike, within 1 dB")
	var names: Array[String] = []
	for path: String in SoundKit.files(slot):
		names.append(path.get_file())
	if names.is_empty():
		_check(true, "its takes not synced here: the take names and lengths skipped")
	else:
		names.sort()
		var longest := 0.0
		for path: String in SoundKit.files(slot):
			longest = maxf(longest, (load(path) as AudioStream).get_length())
		_check(names == ["sfx.counter_open.2.ogg", "sfx.counter_open.ogg"] and longest < 1.0,
				"the takes measured are the slot's (%s), each under a second (%.2f s)" % [names, longest])


## TASK 86: the temple's offering table heard at the shop counter's level by strike (the loudest 125 ms, TASK 31's
## measure), each take a single damped coin. Its takes are short (a coin's tick, no ring), so a whole-file mean is
## near the strike itself and reads louder than the counter's longer set-downs: that mean is printed, not held.
const OFFERING_TAKES_DB := {"sfx.offering_open.ogg": [-26.5, -25.4], "sfx.offering_open.2.ogg": [-28.1, -24.8]}


func _test_offering_level() -> void:
	print("\n== the temple's offering table, at the counter's level (TASK 86) ==")
	var slot := "sfx.offering_open"
	_check(SoundKit.has(slot) and SoundKit.positional(slot) and SoundKit.bus(slot) == "sfx" and SoundKit.noise(slot) == ""
			and SoundKit.reach(slot) == SoundKit.reach("sfx.counter_open") and not SoundKit.spec(slot).has("fallback"),
			"its slot: positional on the sfx bus, no sim noise, heard as far as the counter (%d), no fallback" % SoundKit.reach(slot))
	var gain := float(SoundKit.spec(slot).get("volume_db", 0.0))
	var counter_gain := float(SoundKit.spec("sfx.counter_open").get("volume_db", 0.0))
	var heard: Array[float] = []  # 0: by take mean, 1: by strike; ours less the counter's
	for k in 2:
		var ours := 0.0
		for take: String in OFFERING_TAKES_DB:
			ours += float(OFFERING_TAKES_DB[take][k]) / OFFERING_TAKES_DB.size()
		var theirs := 0.0
		for take: String in COUNTER_TAKES_DB:
			theirs += float(COUNTER_TAKES_DB[take][k]) / COUNTER_TAKES_DB.size()
		heard.append((gain + ours) - (counter_gain + theirs))
	_check(absf(heard[1]) <= 1.0,
			"heard %+.1f dB beside the counter's open by strike (gain %.1f against its %.1f), within 1; by whole-take mean %+.1f (short takes)"
			% [heard[1], gain, counter_gain, heard[0]])
	_check(absf(float(OFFERING_TAKES_DB["sfx.offering_open.ogg"][1]) - float(OFFERING_TAKES_DB["sfx.offering_open.2.ogg"][1])) <= 1.0,
			"its two takes level by strike, within 1 dB")
	var names: Array[String] = []
	for path: String in SoundKit.files(slot):
		names.append(path.get_file())
	if names.is_empty():
		_check(true, "its takes not synced here: the take names and lengths skipped")
	else:
		names.sort()
		var longest := 0.0
		for path: String in SoundKit.files(slot):
			longest = maxf(longest, (load(path) as AudioStream).get_length())
		_check(names == ["sfx.offering_open.2.ogg", "sfx.offering_open.ogg"] and longest < 1.0,
				"the takes measured are the slot's (%s), each under a second (%.2f s)" % [names, longest])



## 988 amended (1): the caches not drawn as a chest, heard at a pack cache's level by strike.
## Each take's [whole-take mean, strike] (dB; ffmpeg volumedetect, task31/strike.py's loudest
## 125 ms), as cut; the pack's are Kenney's fill.
const PACK_TAKES_DB := {"pack_open_1.ogg": [-35.7, -30.8], "pack_open_2.ogg": [-39.9, -33.5]}
const CACHE_TAKES_DB := {
	"sfx.floorboard_open": {"sfx.floorboard_open.ogg": [-20.3, -16.6], "sfx.floorboard_open.2.ogg": [-21.2, -18.3]},
	"sfx.stones_open": {"sfx.stones_open.ogg": [-23.8, -21.4], "sfx.stones_open.2.ogg": [-25.9, -22.5]},
}


func _test_cache_levels() -> void:
	print("\n== the caches drawn as a pack, a floorboard or stones (988 amended (1)) ==")
	var pack := "sfx.cache_pack_open"
	_check(SoundKit.has(pack) and SoundKit.positional(pack) and SoundKit.bus(pack) == "sfx"
			and SoundKit.noise(pack) == SoundKit.noise("sfx.chest_open") and SoundKit.reach(pack) == SoundKit.reach("sfx.chest_open")
			and SoundKit.volume_db(pack) == SoundKit.volume_db("sfx.pack_open") and SoundKit.played_from(pack, false) == "sfx.pack_open",
			"a pack cache: the pack's takes at the pack's gain (%.1f), heard as far as a chest (%d cells, not a carried pack's %d)"
			% [SoundKit.volume_db(pack), SoundKit.reach(pack), SoundKit.reach("sfx.pack_open")])
	var pack_gain := SoundKit.volume_db("sfx.pack_open")
	for slot: String in CACHE_TAKES_DB:
		var db: Dictionary = CACHE_TAKES_DB[slot]
		_check(SoundKit.has(slot) and SoundKit.positional(slot) and SoundKit.bus(slot) == "sfx"
				and SoundKit.noise(slot) == SoundKit.noise("sfx.chest_open") and SoundKit.reach(slot) == SoundKit.reach("sfx.chest_open")
				and not SoundKit.spec(slot).has("fallback"),
				"%s: positional on the sfx bus, heard as far as a chest (%d), no fallback" % [slot, SoundKit.reach(slot)])
		var heard: Array[float] = []  # 0: by take mean, 1: by strike; ours less the pack's
		for k in 2:
			var ours := 0.0
			for take: String in db:
				ours += float(db[take][k]) / db.size()
			var theirs := 0.0
			for take: String in PACK_TAKES_DB:
				theirs += float(PACK_TAKES_DB[take][k]) / PACK_TAKES_DB.size()
			heard.append((SoundKit.volume_db(slot) + ours) - (pack_gain + theirs))
		_check(absf(heard[1]) <= 1.0,
				"%s heard %+.1f dB beside a pack's open by strike (gain %.1f against its %.1f), within 1; by whole-take mean %+.1f (short takes)"
				% [slot, heard[1], SoundKit.volume_db(slot), pack_gain, heard[0]])
		var strikes: Array = db.values().map(func(v: Array) -> float: return float(v[1]))
		_check(absf(float(strikes[0]) - float(strikes[1])) <= 2.0,
				"%s: its two takes within 2 dB of each other by strike (%.1f; a pack's own two are %.1f apart)"
				% [slot, absf(float(strikes[0]) - float(strikes[1])), absf(float(PACK_TAKES_DB["pack_open_1.ogg"][1]) - float(PACK_TAKES_DB["pack_open_2.ogg"][1]))])
		var names: Array[String] = []
		for path: String in SoundKit.files(slot):
			names.append(path.get_file())
		if names.is_empty():
			_check(true, "%s: its takes not synced here: the take names and lengths skipped" % slot)
			continue
		names.sort()
		var wanted: Array[String] = []
		for take: String in db:
			wanted.append(take)
		wanted.sort()
		var longest := 0.0
		for path: String in SoundKit.files(slot):
			longest = maxf(longest, (load(path) as AudioStream).get_length())
		_check(names == wanted and longest < 1.0,
				"%s: the takes measured are the slot's (%s), each under a second (%.2f s)" % [slot, names, longest])

## 952: the digger's pick, one slot heard as far as Monster.DIG_REACH (the one number a
## companion's ear reads too), each take a single strike done before the next can come;
## and the digger heard as the kobold it is drawn as (SoundKit.heard_kind,
## Monster.drawn_kind): a goblin's cries at the sneak's pitch, its death, its idle.
func _test_digger() -> void:
	print("\n== the digger's pick, and the digger heard as the kobold (952) ==")
	_check(SoundKit.has(SoundKit.DIG) and SoundKit.positional(SoundKit.DIG) and SoundKit.bus(SoundKit.DIG) == "sfx"
			and SoundKit.reach(SoundKit.DIG) == Monster.DIG_REACH,
			"the pick's slot: positional on the sfx bus, heard %d cells, Monster.DIG_REACH (%d)" % [SoundKit.reach(SoundKit.DIG), Monster.DIG_REACH])
	if SoundKit.files(SoundKit.DIG).is_empty():
		_check(true, "its takes not synced here: the take lengths skipped")
	else:
		var longest := 0.0
		for path: String in SoundKit.files(SoundKit.DIG):
			longest = maxf(longest, (load(path) as AudioStream).get_length() / (1.0 - Sfx.PITCH_JITTER))
		_check(longest > 0.0 and longest < 1.0 and longest < Client3D.DIG_EVERY_S.x,
				"each chink a single strike, done in %.2f s, under a second and before the next (%.0f s at the soonest)" % [longest, Client3D.DIG_EVERY_S.x])
	_check(SoundKit.heard_kind("digger") == "sneak" and SoundKit.heard_kind("wolf") == "wolf" and SoundKit.heard_kind("") == "",
			"heard as its drawn kind: the digger the sneak, others themselves")
	_check(SoundKit.goblin("digger") and SoundKit.creature_slot_name("digger") == "goblin" and is_equal_approx(SoundKit.pitch("digger"), SoundKit.pitch("sneak"))
			and is_equal_approx(SoundKit.pitch("sneak"), 1.05) and is_equal_approx(SoundKit.pitch("wolf"), 1.0) and is_equal_approx(SoundKit.pitch("old_wolf"), 0.8),
			"a goblin's slots at the sneak's pitch (%.2f); pitches by kind as before" % SoundKit.pitch("digger"))
	_check(SoundKit.death("digger") == SoundKit.death("sneak") and SoundKit.cry("digger", "rout") == SoundKit.cry("sneak", "rout")
			and SoundKit.idle("digger") == SoundKit.idle("sneak") and SoundKit.steady_slot("digger") == SoundKit.steady_slot("sneak")
			and SoundKit.steady_slot("sneak") == "sfx.chief_steady",
			"its death, cries, idle and steadying the sneak's")
	# Its told stab heard coming, as the old grey's bite (the coordinator, 11-16): a goblin's effort as the red is laid.
	_check(SoundKit.has("sfx.goblin_stab_tell") and not SoundKit.spec("sfx.goblin_stab_tell").has("fallback") and SoundKit.reach("sfx.goblin_stab_tell") == SoundKit.reach("sfx.wolf_snarl")
			and SoundKit.tell_cry("digger", "bite") == "" and SoundKit.tell_cry("old_wolf", "stab") == "",
			"the stab's tell slot: no fallback, heard as far as the snarl (%d); no stab cry for a wolf, no bite cry for the digger" % SoundKit.reach("sfx.goblin_stab_tell"))
	if SoundKit.files("sfx.goblin_stab_tell").is_empty():
		_check(SoundKit.tell_cry("digger", "stab") == "", "its takes not synced here: the told stab silent, never a placeholder")
	else:
		var red := int(Monster.fight_for("digger").get("lead_ticks", Monster.LEAD_TICKS)) * World.TICK_DT
		var slowest := SoundKit.pitch("digger") * (1.0 - Sfx.PITCH_JITTER)
		var longest := 0.0
		for path: String in SoundKit.files("sfx.goblin_stab_tell"):
			longest = maxf(longest, (load(path) as AudioStream).get_length() / slowest)
		_check(SoundKit.tell_cry("digger", "stab") == "sfx.goblin_stab_tell" and longest > 0.0 and longest <= red - 0.05,
				"the told stab cries, each take heard ending by %.2f s, inside its %.1f s red" % [longest, red])
	# 952 amended (2): the pick set by its strike (each take's loudest 125 ms, the
	# coordinator's measure for a one-shot), its hot take re-cut level with the rest.
	var listed: Array[String] = []
	for take: Dictionary in SoundKit.takes(SoundKit.DIG):
		listed.append(str(take.get("file", "")))
	listed.sort()
	var measured: Array[String] = []
	measured.assign(DIG_STRIKES_DB.keys())
	measured.sort()
	var strikes: Array[float] = []
	strikes.assign(DIG_STRIKES_DB.values())
	strikes.sort()
	_check(listed == measured and SoundKit.volume_db(SoundKit.DIG) == DIG_GAIN_DB and SoundKit.volume_db("sfx.hit_fist_flesh") == FIST_GAIN_DB
			and SoundKit.takes("sfx.hit_fist_flesh").size() == 1,
			"the pick's takes and gain, and the fist's, as measured (%s at %.1f): a change measures them again" % [", ".join(listed), DIG_GAIN_DB])
	_check(strikes[-1] - strikes[0] <= DIG_STRIKE_SPREAD_DB,
			"the pick's takes level by their strikes, %.1f to %.1f (within %.0f dB)" % [strikes[0], strikes[-1], DIG_STRIKE_SPREAD_DB])
	var close := DIG_GAIN_DB + strikes[-1]
	_check(close < FIST_GAIN_DB + FIST_STRIKE_DB,
			"at 1 cell its loudest strike %.1f, under a fist's hit %.1f" % [close, FIST_GAIN_DB + FIST_STRIKE_DB])
	var overs: Array[float] = []
	for stand: String in DENS_TRACKS_DB:
		var at_track: float = DIG_GAIN_DB + float(DENS_TRACKS_DB[stand][0])
		var bed: float = DENS_TRACKS_DB[stand][1]
		overs.append(at_track - bed)
		_check(at_track - bed <= DENS_OVER_MAX_DB,
				"at %s's track start by day in settled clear weather its strike %.1f, %+.1f over its loudest standing bed, %s %.1f (at most %+.0f)"
				% [stand, at_track, at_track - bed, DENS_TRACKS_DB[stand][2], bed, DENS_OVER_MAX_DB])
	_check(absf(overs.min() - DENS_OVER_DB) <= 1.0,
			"the weaker den's strike %+.1f over its loudest standing bed, about %+.0f" % [overs.min(), DENS_OVER_DB])


func _test_idle_people() -> void:
	print("
== a town's people at rest: a cleared throat, a sniff, a shifted foot; the cough kept for the sick (940) ==")
	var quiet: Array[String] = []
	for word: String in ["hammer", "saw", "chop", "hoe", "sleep", "sit", "sit_talk", "sit_listen", "talk", "dress", "scrape"]:
		if SoundKit.idle_person(word, &"male", 0.0) != "":
			quiet.append(word)
	_check(quiet.is_empty(), "never at a stroked work, asleep, sitting or at a talk (%s sound)" % [quiet])
	var kinds := []
	for pick: float in [0.0, 0.39, 0.41, 0.64, 0.66, 0.99]:
		kinds.append(SoundKit.idle_person("", &"female", pick))
	_check(kinds == ["voice.idle_throat_female", "voice.idle_throat_female", "voice.idle_sniff", "voice.idle_sniff", SoundKit.SCUFF, SoundKit.SCUFF],
			"the shares in order: throat, sniff, scuff (%s)" % [kinds])
	_check(SoundKit.idle_person("watch", &"male", 0.0) == "voice.idle_throat_male" and SoundKit.idle_person("tend", &"", 0.0) == "voice.idle_sniff"
			and SoundKit.idle_person("lean", &"", 0.99) == SoundKit.SCUFF, "a cleared throat in the body's own voice; no body known, a sniff")
	var coughs: Array[String] = []
	for pick in 100:
		for body: StringName in [&"male", &"female", &""]:
			if SoundKit.idle_person("", body, pick / 100.0).contains("cough"):
				coughs.append("%s %d" % [body, pick])
	_check(coughs.is_empty() and not SoundKit.IDLE_PEOPLE.has("cough"), "a well person never coughs: the cough is kept for the sick (%s)" % [coughs])
	_check(SoundKit.sick_cough(&"female") == "voice.idle_cough_female" and SoundKit.sick_cough(&"male") == "voice.idle_cough_male"
			and SoundKit.sick_cough(&"") == "voice.idle_cough_male", "the sick cough in the body's voice, the male take with no body known (940 amended)")
	var total := 0.0
	for each: String in SoundKit.IDLE_PEOPLE:
		total += float(SoundKit.IDLE_PEOPLE[each])
	_check(is_equal_approx(total, 1.0), "the shares make a whole (%.2f)" % total)
	var wrong: Array[String] = []
	var lengths := []
	for slot: String in ["voice.idle_cough_male", "voice.idle_cough_female", "voice.idle_throat_male", "voice.idle_throat_female", "voice.idle_sniff"]:
		var spec := SoundKit.spec(slot)
		if not SoundKit.has(slot) or str(spec.get("type", "")) != "oneshot" or str(spec.get("bus", "")) != "voice" 				or SoundKit.reach(slot) != Client3D.PEOPLE_REACH or float(spec.get("volume_db", 0.0)) > SoundKit.volume_db("sfx.footstep_stone_medium") - 6.0:
			wrong.append(slot)
		for path: String in SoundKit.files(slot):
			var length := snappedf((load(path) as AudioStream).get_length(), 0.01)
			lengths.append(length)
			if length >= 1.0:
				wrong.append(path)
	_check(wrong.is_empty(), "five one-shots on the voice bus, heard to %d cells, 6 dB or more under a footstep, takes under a second (%s; lengths %s)"
			% [Client3D.PEOPLE_REACH, wrong, lengths if not lengths.is_empty() else "no takes"])


## 804 amended (24): the hunter's knife, knelt at the "dress" work, at the taverner's cup's level by
## strike. Each take's [whole-take mean, strike] (dB; ffmpeg volumedetect, task31/strike.py's loudest
## 125 ms), as cut.
const CUP_TAKES_DB := {"sfx.cup_set_down.ogg": [-22.5, -19.6], "sfx.cup_set_down.2.ogg": [-21.3, -19.7],
	"sfx.cup_set_down.3.ogg": [-21.8, -19.9], "sfx.cup_set_down.4.ogg": [-21.1, -19.7]}
const DRESS_TAKES_DB := {"sfx.dress_cut.ogg": [-25.1, -23.3], "sfx.dress_cut.2.ogg": [-24.9, -21.2],
	"sfx.dress_cut.3.ogg": [-26.0, -22.3], "sfx.dress_cut.4.ogg": [-23.2, -22.2]}


func _test_dress_cut() -> void:
	print("\n== the hunter's knife at the dress (804 amended (24)) ==")
	var slot := "sfx.dress_cut"
	var cup := "sfx.cup_set_down"
	_check(SoundKit.has(slot) and SoundKit.positional(slot) and SoundKit.bus(slot) == "sfx" and SoundKit.noise(slot) == ""
			and SoundKit.reach(slot) == SoundKit.reach(cup) and str(SoundKit.spec(slot).get("category", "")) == "world"
			and not SoundKit.spec(slot).has("fallback") and not "dress" in Ambience.TOWN_DAY["far_words"],
			"its slot: a world one-shot on the sfx bus, no sim noise, the cup's reach (%d), no fallback, not far work" % SoundKit.reach(slot))
	_check(Client3D.stroke_slot(null, "dress") == slot and Client3D.stroke_slot(null, "shear") == "" and Client3D.stroke_slot(null, "bandage") == ""
			and Client3D.stroke_slot(null, "scrape") == "" and Client3D.WORK_STROKES.get("Kneel_Work", []) == [0.062, 0.6]
			and str(Client3D.ACTIVITIES["dress"]["clip"]) == "Kneel_Work",
			"the dress work strikes it at Kneel_Work's two draws %s; the shear, the bandage and the scrape kneel in that clip silent"
			% [Client3D.WORK_STROKES.get("Kneel_Work", [])])
	var heard: Array[float] = []  # 0: by take mean, 1: by strike; ours less the cup's
	var mean_strike := 0.0
	for k in 2:
		var ours := 0.0
		for take: String in DRESS_TAKES_DB:
			ours += float(DRESS_TAKES_DB[take][k]) / DRESS_TAKES_DB.size()
		var theirs := 0.0
		for take: String in CUP_TAKES_DB:
			theirs += float(CUP_TAKES_DB[take][k]) / CUP_TAKES_DB.size()
		heard.append((SoundKit.volume_db(slot) + ours) - (SoundKit.volume_db(cup) + theirs))
		mean_strike = ours
	_check(absf(heard[1]) <= 1.0,
			"heard %+.1f dB beside the cup set down by strike (gain %.1f against its %.1f), within 1; by whole-take mean %+.1f"
			% [heard[1], SoundKit.volume_db(slot), SoundKit.volume_db(cup), heard[0]])
	var spread := 0.0
	for take: String in DRESS_TAKES_DB:
		spread = maxf(spread, absf(float(DRESS_TAKES_DB[take][1]) - mean_strike))
	_check(spread <= 1.5, "each take within 1.5 dB of the four's mean strike (%.1f)" % spread)
	var names: Array[String] = []
	for path: String in SoundKit.files(slot):
		names.append(path.get_file())
	if names.is_empty():
		_check(SoundKit.takes(slot).size() == 4, "its takes not synced here: four listed; names and lengths skipped")
		return
	names.sort()
	var wanted: Array[String] = []
	for take: String in DRESS_TAKES_DB:
		wanted.append(take)
	wanted.sort()
	var longest := 0.0
	for path: String in SoundKit.files(slot):
		longest = maxf(longest, (load(path) as AudioStream).get_length())
	_check(names == wanted and longest < 1.0, "the takes measured are the slot's (%s), each under a second (%.2f s)" % [names, longest])


func _test_tavern() -> void:
	print("\n== the tavern: its hearth, its room's talk by the goers, the taverner's cup (920) ==")
	_check(SoundKit.has(Ambience.HEARTH) and SoundKit.positional(Ambience.HEARTH) and SoundKit.bus(Ambience.HEARTH) == "ambience"
			and SoundKit.reach(Ambience.HEARTH) >= 11 and SoundKit.reach(Ambience.HEARTH) > SoundKit.reach("amb.campfire")
			and str(SoundKit.spec(Ambience.HEARTH).get("fallback", "")) == "amb.campfire",
			"amb.hearth: a positional ambience loop heard across the Mughouse (%d cells, the camp fire's %d), the camp fire behind it"
			% [SoundKit.reach(Ambience.HEARTH), SoundKit.reach("amb.campfire")])
	var bodies: Array[float] = []
	for path: String in SoundKit.files(Ambience.HEARTH):
		bodies.append((load(path) as AudioStream).get_length())
	_check(SoundKit.takes(Ambience.HEARTH).size() >= 3, "the hearth: three takes of its own (%d listed; %d synced here)"
			% [SoundKit.takes(Ambience.HEARTH).size(), bodies.size()])
	_check(SoundKit.has(Ambience.MURMUR) and not SoundKit.positional(Ambience.MURMUR) and SoundKit.bus(Ambience.MURMUR) == "ambience"
			and SoundKit.takes(Ambience.MURMUR).is_empty() and str(SoundKit.spec(Ambience.MURMUR).get("fallback", "")) == "amb.town_chatter"
			and SoundKit.files(Ambience.MURMUR) == SoundKit.files("amb.town_chatter") and Ambience.MURMUR in Ambience.BEDS,
			"amb.tavern_murmur: a flat bed with no takes of its own, playing the town's chatter takes (a take dropped there goes from both)")
	_check(SoundKit.volume_db(Ambience.MURMUR) < SoundKit.volume_db(Ambience.HEARTH), "the talk set under the fire")
	_check(SoundKit.has("sfx.cup_set_down") and SoundKit.positional("sfx.cup_set_down") and SoundKit.reach("sfx.cup_set_down") <= 6
			and SoundKit.takes("sfx.cup_set_down").size() >= 3 and Client3D.stroke_slot(null, "tend_bar") == "sfx.cup_set_down",
			"sfx.cup_set_down: a short-range one-shot with three takes or more, the tend_bar work's stroke")
	_check(Ambience.murmur_weight(0, true) == 0.0 and is_equal_approx(Ambience.murmur_weight(1, true), 0.25)
			and Ambience.murmur_weight(4, true) == 1.0 and Ambience.murmur_weight(8, true) == 1.0 and Ambience.murmur_weight(8, false) == 0.0,
			"the talk's weight by goers: none silent, one a quarter, four or more full, none outside a tavern room")
	var made: Array[Node] = []
	var taverner := Resident.new()
	taverner.trade = "taverner"
	var sleeper := Resident.new()
	sleeper.trade = "farmer"
	sleeper.activity = "sleep"
	var goer := Resident.new()
	goer.trade = "farmer"
	var friend := Companion.new()
	made.assign([taverner, sleeper, goer, friend])
	_check(Ambience.goers([taverner, sleeper, goer, friend, null]) == 1 and Ambience.goers([]) == 0,
			"goers: a resident at their ease; not the taverner, one asleep, a companion")
	for each: Node in made:
		each.free()
	var walkable := func(cell: Vector2i) -> bool: return cell.x > 0
	var hearths: Array[Vector2i] = [Vector2i(0, 6), Vector2i(4, 4)]
	_check(Ambience.hearth_sources(hearths, walkable) == [Vector2i(1, 6), Vector2i(4, 4)],
			"a wall hearth heard from the room side, a floor hearth from its own cell")
	var rng := RandomNumberGenerator.new()
	rng.seed = 920
	var chatter := Ambience.take_lengths(Ambience.MURMUR)
	if chatter.is_empty():
		chatter = [57.0, 26.0, 19.0, 59.0, 25.0, 152.0]
	var fade := float(Ambience.TAVERN["murmur_fade_s"])
	_no_loop_hour("the tavern's talk", chatter, Ambience.TAVERN["murmur_s"], rng,
			func(piece: Dictionary) -> float: return float(piece["length"]) - fade, false)

## Jeff (11-14), on the town by day: "it needs multiple variations so its not
## a loop". An hour by day simulated with the game's own draws: no arrival
## cut twice running; the chatter's and the floor's decks never play a piece
## twice in one deck, never reach a take's seam, nor (the chatter) a take
## twice running; and
## the longest stretch with nothing heard again, and the least time before a
## stretch heard comes again.
func _test_no_loop() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1114
	var cuts := maxi(SoundKit.files("amb.town_arrival").size(), 5)
	var last := -1
	var twice := 0
	var drawn := {}
	for i in 600:
		var take := Ambience.next_take(cuts, last, rng)
		twice += 1 if take == last else 0
		drawn[take] = true
		last = take
	_check(twice == 0 and drawn.size() == cuts, "the arrival over 600 arrivals: all %d cuts drawn, none twice running" % cuts)
	# The takes' own lengths where synced, else the ones cut (s).
	var chatter := Ambience.take_lengths("amb.town_chatter")
	if chatter.is_empty():
		chatter = [57.0, 26.0, 19.0, 59.0, 25.0, 152.0]
	var floor_takes := Ambience.take_lengths("amb.town_day")
	if floor_takes.is_empty():
		floor_takes = [203.0, 218.0]
	var fade := float(Ambience.TOWN_DAY["floor_fade_s"])
	_no_loop_hour("the chatter", chatter, Ambience.TOWN_DAY["burst_s"], rng,
			func(piece: Dictionary) -> float: return Ambience.next_burst_in(float(piece["length"]), rng))
	_no_loop_hour("the floor", floor_takes, Ambience.TOWN_DAY["floor_s"], rng,
			func(piece: Dictionary) -> float: return float(piece["length"]) - fade, false)
	# Worst 1: the forest by day dealt as the floor is (its takes where synced, else the ones cut).
	var forest_takes := Ambience.take_lengths(Ambience.FOREST)
	if forest_takes.size() < 2:
		forest_takes = [58.0, 43.0, 86.0, 76.0, 118.0, 58.0]
	var forest_fade := float(Ambience.FOREST_DAY["fade_s"])
	_no_loop_hour("the forest by day", forest_takes, Ambience.FOREST_DAY["stretch_s"], rng,
			func(piece: Dictionary) -> float: return float(piece["length"]) - forest_fade, false)


## One layer dealt for an hour from takes [param lengths] in pieces of
## [param span] s, the next begun [param after] (piece) -> s after each;
## [param alternate] as Ambience.deal (the floor's stretches cross-fade, so
## a take twice running has no seam and is allowed it).
func _no_loop_hour(layer: String, lengths: Array, span: Vector2, rng: RandomNumberGenerator, after: Callable, alternate := true) -> void:
	var seam := float(Ambience.TOWN_DAY["seam_s"])
	var now := 0.0
	var last := -1
	var dealt: Array[Dictionary] = []
	var heard: Array = []
	var twice_in_deck := 0
	var twice_running := 0
	var at_seam := 0
	var first_again := INF
	var least_gap := INF
	var decks := 0
	var pieces := 0
	while now < 3600.0:
		dealt = Ambience.deal(lengths, span, last, rng, dealt, alternate)
		decks += 1
		for i in dealt.size():
			var piece: Dictionary = dealt[i]
			var take := int(piece["take"])
			var start := float(piece["start"])
			var end := start + float(piece["length"])
			for j in i:
				var other: Dictionary = dealt[j]
				if int(other["take"]) == take and float(other["start"]) < end and start < float(other["start"]) + float(other["length"]):
					twice_in_deck += 1
			twice_running += 1 if take == last and lengths.size() > 1 and alternate else 0
			at_seam += 1 if start < seam or end > float(lengths[take]) - seam else 0
			for row: Array in heard:
				if int(row[0]) == take and float(row[1]) < end and start < float(row[2]):
					first_again = minf(first_again, now)
					least_gap = minf(least_gap, now - float(row[3]))
			heard.append([take, start, end, now])
			last = take
			pieces += 1
			now += float(after.call(piece))
			if now >= 3600.0:
				break
	var total := 0.0
	for length: float in lengths:
		total += length
	print("  %s: %d takes (%.0f s); an hour: %d pieces in %d decks; the first stretch heard again at %.1f min; a stretch heard comes again %.1f min later at the least" % [
		layer, lengths.size(), total, pieces, decks, first_again / 60.0, least_gap / 60.0])
	_check(twice_in_deck == 0 and twice_running == 0 and at_seam == 0,
			"%s over an hour: no piece twice in a deck (%d), no take twice running (%d), never at a take's seam (%d)" % [layer, twice_in_deck, twice_running, at_seam])


func _test_placeholder() -> void:
	print("\n== the placeholder: a short blip by bus, silence for a bed ==")
	var blip := SoundKit.placeholder("sfx")
	_check(blip != null and blip.data.size() > 1000 and blip.get_length() < 0.2, "sfx: a blip (%s s)" % (blip.get_length() if blip != null else -1.0))
	_check(SoundKit.placeholder("sfx") == blip, "made once")
	_check(SoundKit.placeholder("voice") != null and SoundKit.placeholder("ui") != null, "voice and ui have one")
	_check(SoundKit.placeholder("ambience") == null and SoundKit.placeholder("music") == null, "ambience and music: silence")


func _test_music() -> void:
	print("
== music: layers by zone, time and tension, phrases, stingers (decision 377) ==")
	for slot: String in SoundKit.slots():
		if slot.begins_with("music."):
			_check(not SoundKit.positional(slot) and str(SoundKit.spec(slot).get("bus")) == "music", "%s: flat, on Music" % slot)
	for zone: String in Music.ZONES:
		_check(SoundKit.has("music.%s_base" % zone) and (zone in Music.NO_MELODY or SoundKit.has("music.melody_" + zone)),
				"%s has a base, and a melody unless it goes without" % zone)
	# Jeff's ringing at every indoor map: the town's melody was a bell wash; no take now, and a bed with none is silent.
	_check(SoundKit.takes("music.melody_town").is_empty() and SoundKit.placeholder(SoundKit.bus("music.melody_town")) == null,
			"the town's melody: no take, silent (its bells rang over every indoor map)")
	# 728: the discovery stinger's chime was the squeal at every map start; retired, rejected for good, and never for the zone a session starts in.
	_check(SoundKit.takes("music.sting_discovery").is_empty() and SoundKit.files("music.sting_discovery").is_empty()
			and SoundKit.placeholder(SoundKit.bus("music.sting_discovery")) == null, "the discovery stinger: no take, silent (no blip on Music)")
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SoundKit.MANIFEST))
	var rejected_listed := []
	for rejected: Dictionary in manifest.get("rejected", []):
		for slot: String in SoundKit.slots():
			for take: Dictionary in SoundKit.takes(slot):
				if str(take.get("original", "")).get_file().begins_with(str(rejected.file)):
					rejected_listed.append(slot)
	_check(manifest.get("rejected", []).size() >= 1 and rejected_listed.is_empty(), "no slot plays a rejected recording %s" % [rejected_listed])
	var visited_was := Music._visited.duplicate()
	Music._visited.clear()
	_check(not Music.discovers("practice") and not Music.discovers("practice") and Music.discovers("barrow") and not Music.discovers("barrow")
			and not Music.discovers(""), "a discovery: a zone first entered, never the one a session starts in")
	Music._visited = visited_was
	_check(Music.silent_level("practice") and Music.silent_level("test_room") and not Music.silent_level("barrow")
			and not Music.silent_level("wilds") and not Music.silent_level("") and Music.level_music("practice") == "",
			"the practice hall and the test room play no music; the barrow, the wilds and an unnamed level do")
	var temple := Music.weights("temple", 0.0, 0.0, true)
	_check(temple["music.temple_base"] == 1.0 and temple.keys().all(func(k: String) -> bool: return k == "music.temple_base" or temple[k] == 0.0),
			"in a temple, by night too: its ground alone")
	var buildings := [{"slot": "building.temple", "rect": Rect2i(10, 10, 4, 4)}, {"slot": "building.house", "rect": Rect2i(0, 0, 2, 2)}]
	_check(Music.temple_nearness(buildings, Vector2i(12, 12)) == 1.0 and is_equal_approx(Music.temple_nearness(buildings, Vector2i(10, 5)), 0.6)
			and Music.temple_nearness(buildings, Vector2i(1, 1)) == 0.0, "a temple near: full inside, fading out from its walls, none by a house")
	_check(Music.zone_of("outdoors", 1.0, 0.6) == "temple" and Music.zone_of("indoors", 0.0, 1.0) == "temple"
			and Music.zone_of("dungeon", 0.0, 1.0) == "dungeon", "a temple near is its zone, but not under stone")
	for kind: String in Music.STINGS:
		_check(SoundKit.has("music.sting_" + kind), "a %s stinger" % kind)
	_check(Music.zone_of("dungeon", 0.0) == "dungeon" and Music.zone_of("cave", 1.0) == "dungeon" and Music.zone_of("indoors", 0.0) == "town"
			and Music.zone_of("outdoors", 0.7) == "town" and Music.zone_of("outdoors", 0.2) == "wilds", "zones: under stone, a town or house, the wilds")
	var calm_day := Music.weights("wilds", 1.0, 0.0, true)
	_check(calm_day["music.wilds_base"] == 1.0 and calm_day["music.wilds_night"] == 0.0 and calm_day["music.melody_wilds"] > 0.0
			and calm_day["music.tension_low"] == 0.0 and calm_day["music.town_base"] == 0.0, "a calm day in the wilds: its base and melody")
	var night := Music.weights("town", 0.0, 0.0, true)
	_check(night["music.town_night"] == 1.0 and night["music.town_base"] == 0.0, "a town by night: its night layer")
	var rest := Music.weights("wilds", 1.0, 0.0, false)
	_check(rest.values().all(func(w: float) -> bool: return w == 0.0), "between phrases: silence")
	var wary := Music.weights("dungeon", 1.0, 0.4, false)
	_check(wary["music.tension_low"] == 1.0 and wary["music.tension_high"] == 0.0 and wary["music.dungeon_base"] > 0.0
			and wary["music.melody_dungeon"] == 0.0, "something wary near: the low tension layer and the ground, even between phrases")
	var fight := Music.weights("wilds", 1.0, 1.0, true)
	_check(fight["music.tension_high"] == 1.0 and fight["music.tension_low"] == 0.0 and fight["music.melody_wilds"] == 0.0
			and fight["music.wilds_base"] == 0.5, "a fight: the high layer, the ground down, the melody out")
	_check(Music.weights("wilds", 1.0, 0.5, true)["music.melody_wilds"] == 0.0 and Music.weights("wilds", 1.0, 0.3, true)["music.melody_wilds"] > 0.0,
			"the melody leaves by half tension")
	# 729: a 50 ms output buffer, so a loaded machine doesn't starve the mix (a starved WASAPI buffer replays its last chunk: a ring).
	_check(int(ProjectSettings.get_setting("audio/driver/output_latency", 15)) == 50, "the audio output buffer is 50 ms (729)")
	# 668: a level's own music, named in its level.json, in place of the zone's ground and melody.
	_check(Music.level_music("barrow") == "music.barrow" and Music.level_music("barrow_deep") == "" and Music.level_music("") == "",
			"the barrow's first level names its own music; the levels below none")
	_check(str(SoundKit.files("music.barrow")[0]).ends_with("music.barrow/music.barrow.ogg") and SoundKit.filled_by("music.barrow") == "own",
			"music.barrow plays Jeff's own take")
	# 668 amended: a named room's own music, the town of Umbrage's in the wilds.
	_check(Music.room_music("wilds", Vector2i(200, 200)) == "music.umbrage" and Music.room_music("wilds", Vector2i(70, 202)) == ""
			and Music.room_music("barrow", Vector2i(10, 10)) == "" and Music.room_music("", Vector2i.ZERO) == "",
			"the wilds' Umbrage room names the town's music; outside it, and a level without rooms, none")
	_check(str(SoundKit.files("music.umbrage")[0]).ends_with("music.umbrage/music.umbrage.ogg") and SoundKit.filled_by("music.umbrage") == "own",
			"music.umbrage plays Jeff's own take")
	_check(Music.own_fade("music.umbrage", true) == 2.0 * Music.LEVEL_FADE and Music.own_fade("music.umbrage", false) == Music.LEVEL_FADE
			and Music.own_fade("music.barrow", true) == Music.LEVEL_FADE and SoundKit.volume_db("music.umbrage") < SoundKit.volume_db("music.barrow"),
			"Umbrage's music comes in over twice the level fade, softer than the barrow's; out as fast; the barrow's as before (Jeff)")
	var own := Music.weights("dungeon", 1.0, 0.0, false, "music.barrow")
	_check(own["music.barrow"] == 1.0 and own["music.dungeon_base"] == 0.0 and own["music.melody_dungeon"] == 0.0,
			"a level's own music, even between phrases, the dungeon's ground and melody out")
	var own_fight := Music.weights("dungeon", 1.0, 1.0, true, "music.barrow")
	_check(own_fight["music.barrow"] == 0.5 and own_fight["music.tension_high"] == 1.0, "a fight over it: the high layer rises, the level's music down by half")
	_check(Music.tension_from([]) == 0.0 and Music.tension_from([[Monster.Alert.SUSPICIOUS, true]]) == Music.TENSION_SUSPICIOUS
			and Music.tension_from([[Monster.Alert.SUSPICIOUS, true], [Monster.Alert.FIGHTING, true]]) == 1.0
			and Music.tension_from([[Monster.Alert.HUNTING, false], [Monster.Alert.FLEEING, true]]) == 0.0,
			"tension: the most alarming hostile near; a harmless one or a fleeing one none")
	var deer := Animal.new()
	deer.spawn_spec = {"kind": "deer"}
	deer.alert = Monster.Alert.FIGHTING
	var wolf := Animal.new()
	wolf.spawn_spec = {"kind": "wolf"}
	wolf.alert = Monster.Alert.SUSPICIOUS
	var goblin := Monster.new()
	_check(not Music.hostile(deer) and not Music.hostile(wolf) and Music.hostile(goblin), "a deer is never a threat, a wolf only hunting, a goblin always")
	wolf.alert = Monster.Alert.HUNTING
	_check(Music.hostile(wolf), "a hunting wolf is")
	for one: Node in [deer, wolf, goblin]:
		one.free()
	var at := [0.0, 0.0]
	for i in 4:
		at = Music.step_tension(at[0], at[1], 1.0, 0.25)
	_check(is_equal_approx(at[0], 1.0 / Music.TENSION_RISE) or at[0] > 0.6, "tension rises quickly (%.2f after 1 s)" % at[0])
	for i in 8:
		at = Music.step_tension(at[0], at[1], 1.0, 0.25)
	_check(at[0] == 1.0, "and reaches full")
	at = Music.step_tension(at[0], at[1], 0.0, Music.TENSION_HOLD - 0.5)
	_check(at[0] == 1.0, "held a while once the threat is gone")
	at = Music.step_tension(at[0], at[1], 0.0, 1.0)
	at = Music.step_tension(at[0], at[1], 0.0, 1.0)
	_check(at[0] < 1.0 and at[0] > 0.8, "then falls slowly (%.2f)" % at[0])
	at = Music.step_tension(at[0], at[1], 0.0, Music.TENSION_FALL)
	_check(at[0] == 0.0, "to nothing")
	_check(Music.may_sting("danger", 100.0, -INF, {}) and not Music.may_sting("death", 110.0, 100.0, {"danger": 100.0})
			and Music.may_sting("death", 121.0, 100.0, {"danger": 100.0}) and not Music.may_sting("danger", 150.0, 100.0, {"danger": 100.0}),
			"stingers: none within 20 s of another, the same not within 2 min")
	_without_takes(["music.wilds_night"])
	var folded := Music.by_take({"music.wilds_night": 0.6, "music.wilds_base": 0.3})
	_check(SoundKit.files("music.wilds_base").is_empty() or (folded.size() == 1 and is_equal_approx(float(folded["music.wilds_base"]), 0.9)),
			"a night layer with no take of its own folds into its base's recording (%s)" % folded)
	SoundKit.reload()
	var was := Net.music_volume
	Net.music_volume = 0.0
	var music := Music.new()
	add_child(music)
	_check(Music.muted() and not music.sting("death"), "the Music slider at 0: nothing plays")
	Net.music_volume = was
	music.free()


func _test_folders() -> void:
	print("\n== the slot folders hold only slots' takes ==")
	var problems := SoundKit.check_folders()
	_check(problems.is_empty(), "art/audio/<category>/<slot>/ %s" % [problems if not problems.is_empty() else "clean"])


func _test_sfx_plays_slots() -> void:
	print("\n== Sfx plays a slot: a different take each repeat, the blip for one with none, nothing for no slot ==")
	var sfx := Sfx.new()
	add_child(sfx)
	for i in 12:
		sfx.play("sfx.hit_flesh", Vector3.ZERO)
	var repeats := 0
	for i in range(1, sfx.played.size()):
		if sfx.played[i][1] == sfx.played[i - 1][1]:
			repeats += 1
	_check(sfx.played.size() == 12 and repeats == 0, "twelve hits, no take twice running (%d repeats)" % repeats)
	_without_takes(["sfx.block_shield", "amb.town_night"])
	sfx.play("sfx.block_shield", Vector3.ZERO)
	_check(sfx.played.back().slice(0, 2) == ["sfx.block_shield", ""], "a slot with no takes plays the blip (%s)" % [sfx.played.back()])
	var before := sfx.played.size()
	sfx.play("amb.town_night", Vector3.ZERO)
	_check(sfx.played.size() == before, "a bed with no takes: silence")
	var player := sfx.get_child(sfx.get_child_count() - 1) as AudioStreamPlayer3D
	_check(player != null and player.bus == Sfx.BUS, "on the SFX bus")
	sfx.free()
	SoundKit.reload()


## Forgets [param slots]' takes until SoundKit.reload(), as on a slot not filled yet.
func _without_takes(slots: Array) -> void:
	for slot: String in slots:
		SoundKit.all_takes().erase(slot)
	SoundKit.forget_files()


func _test_credits() -> void:
	print("
== the Credits section's sounds (decision 406): each source in play by name, each maker once ==")
	var given := SoundKit.credits()
	_check(str(given.get("summary", "")) == "Sounds: Freesound, Kenney, Sonniss", "summary: %s" % given.get("summary"))
	var entries: Array = given.get("entries", [])
	var urls := {}
	var problems: Array[String] = []
	for entry: Dictionary in entries:
		for key: String in ["title", "by", "license", "url"]:
			if str(entry.get(key, "")) == "":
				problems.append("%s has no %s" % [entry, key])
		if str(entry.get("title", "")).get_extension().to_lower() in ["wav", "mp3", "ogg", "flac"]:
			problems.append("%s keeps its file's extension" % entry.get("title"))
		if urls.has(entry.get("url")):
			problems.append("%s twice" % entry.get("url"))
		urls[entry.get("url")] = true
	_check(not entries.is_empty() and problems.is_empty(), "%d entries, each with a title, maker, licence and page, once%s" % [
		entries.size(), "" if problems.is_empty() else ": " + "; ".join(problems.slice(0, 3))])
	var missing: Array[String] = []
	for slot: String in SoundKit.all_takes():
		for take: Dictionary in SoundKit.takes(slot):
			if str(take.get("license", "")).begins_with("CC BY") and not urls.has(str(take.get("url", ""))):
				missing.append(slot)
	_check(missing.is_empty(), "every CC BY take's maker is credited (missing: %s)" % [missing])


func _test_ui_sounds() -> void:
	print("
== UI sounds: buttons click and tick as they come, sliders click when let go, watched panels open and shut ==")
	var sfx := Sfx.new()
	add_child(sfx)
	var ui := UiSounds.new()
	ui.sfx_of = func() -> Sfx: return sfx
	add_child(ui)
	ui._quiet_until = 0
	var button := Button.new()
	add_child(button)
	button.pressed.emit()
	button.mouse_entered.emit()
	button.mouse_entered.emit()
	_check(ui.played == ["ui.click", "ui.hover"], "a button made after it: pressed clicks, hovered ticks, not twice at once (%s)" % [ui.played])
	var slider := HSlider.new()
	add_child(slider)
	slider.drag_ended.emit(true)
	_check(ui.played.back() == "ui.click", "a slider let go clicks")
	var panel := PanelContainer.new()
	add_child(panel)
	ui.watch(panel)
	panel.visible = false
	panel.visible = true
	_check(ui.played.slice(-2) == ["ui.panel_close", "ui.panel_open"], "a watched panel shuts and opens (%s)" % [ui.played.slice(-2)])
	_check(sfx.played.size() == ui.played.size() and sfx.played.all(func(entry: Array) -> bool: return entry[2] == "UI"),
			"each played on the UI bus")
	ui._quiet_until = Time.get_ticks_msec() + 10000
	var before := ui.played.size()
	button.pressed.emit()
	_check(ui.played.size() == before, "nothing while the menus are being built")
	# 804, sound's side: ui's reward cues, each on the UI bus, everywhere,
	# under ui.notify (heard a dozen times running), three takes of its own.
	var rewards: Array[String] = []
	for kind: String in ["gain", "step", "want", "coin", "catch", "found", "need", "deed", "regard", "bond", "practice", "item", "spotted"]:
		var slot := "ui.reward_" + kind
		if SoundKit.bus(slot) != "ui" or SoundKit.positional(slot) or SoundKit.volume_db(slot) >= SoundKit.volume_db("ui.notify") \
				or SoundKit.takes(slot).size() < 3:
			rewards.append(slot)
	_check(rewards.is_empty(), "each reward cue on the UI bus, not placed, under ui.notify, three takes (%s)" % [rewards])
	# 804 amended (17): a track's own cue, never silent: each falls back to the
	# cue the track had (gain; spotted, found's), and a sighting is smaller than a find.
	var falls := {"deed": "gain", "regard": "gain", "bond": "gain", "practice": "gain", "item": "gain", "spotted": "found"}
	var off: Array[String] = []
	for kind: String in falls:
		var slot := "ui.reward_" + kind
		var back := "ui.reward_" + str(falls[kind])
		if str(SoundKit.spec(slot).get("fallback", "")) != back or SoundKit.played_from(slot, false) != slot or SoundKit.played_from(back, false) != back:
			off.append(slot)
	_check(off.is_empty() and SoundKit.volume_db("ui.reward_spotted") < SoundKit.volume_db("ui.reward_found"),
			"each track's own cue plays its takes, else its old cue's; spotted under found (%s)" % [off])
	# 805 amended (4): items' fishing cues, placed at the float, heard near,
	# never by monsters, two takes or more.
	var fishing: Array[String] = []
	for kind: String in ["cast", "plop", "bite", "landed"]:
		var slot := "sfx.fish_" + kind
		if SoundKit.bus(slot) != "sfx" or not SoundKit.positional(slot) or SoundKit.noise(slot) != "" \
				or SoundKit.reach(slot) > 12 or SoundKit.takes(slot).size() < 2:
			fishing.append(slot)
	_check(fishing.is_empty(), "each fishing cue placed on the sfx bus, no noise, heard within 12, two takes (%s)" % [fishing])
	# 813 amended: the family tomb's wall heard like a door, falling
	# back to the slab's grind; its plates a close click no monster hears.
	_check(SoundKit.positional("sfx.wall_sink") and SoundKit.noise("sfx.wall_sink") == "door"
			and str(SoundKit.spec("sfx.wall_sink").get("fallback", "")) == "sfx.slab_grind" and SoundKit.takes("sfx.wall_sink").size() >= 3
			and SoundKit.positional("sfx.plate_click") and SoundKit.noise("sfx.plate_click") == ""
			and SoundKit.reach("sfx.plate_click") <= 6 and SoundKit.takes("sfx.plate_click").size() >= 3,
			"the tomb's wall sinks like a door, else the slab; its plates click close, unheard by monsters")
	# 813 amended (6): the cold forge heard; its roar held while its door is open.
	var forge_set := {"kind": "forge", "forge": Vector2i(5, 5), "edge": Vector3i(5, 6, 0)}
	var tomb_set := {"kind": "tomb", "edge": Vector3i(9, 9, 0)}
	var all_open := func(_edge: Variant) -> bool: return true
	var all_shut := func(_edge: Variant) -> bool: return false
	_check(Ambience.lit_forges([forge_set, tomb_set], all_open) == [Vector2i(5, 5)] and Ambience.lit_forges([forge_set], all_shut).is_empty()
			and Ambience.lit_forges([], all_open).is_empty(),
			"the forge's roar at its cell once its door is open; shut, none; a tomb's plates none")
	var forge_cues := ["sfx.bellows_wheeze", "sfx.lever_clank", "sfx.forge_whoomph", "amb.forge_roar"].filter(func(slot: String) -> bool:
		return not SoundKit.positional(slot) or SoundKit.noise(slot) != "" or SoundKit.takes(slot).size() < 3)
	_check(forge_cues.is_empty() and str(SoundKit.spec("sfx.bellows_wheeze").get("fallback", "")) == "sfx.plate_click"
			and str(SoundKit.spec("sfx.lever_clank").get("fallback", "")) == "sfx.plate_click" and SoundKit.reach("sfx.forge_whoomph") > SoundKit.reach("sfx.lever_clank"),
			"the forge's bellows, lever, catching and roar placed, unheard by monsters, three takes each; the pieces a plate's click without (%s)" % [forge_cues])
	# 395 amended (1): the store's trades heard (ui's Store tab plays them from its
	# foot line): each on the UI bus, flat, under ui.notify, in the "trade" cut
	# group, falling back to the coin or the bag so none is silent, two takes or more.
	var trades := {"buy": "ui.reward_coin", "sell": "ui.reward_coin", "give": "ui.reward_item"}
	var trade_off: Array[String] = []
	for kind: String in trades:
		var slot := "ui.trade_" + kind
		if SoundKit.bus(slot) != "ui" or SoundKit.positional(slot) or SoundKit.volume_db(slot) >= SoundKit.volume_db("ui.notify") \
				or SoundKit.cut(slot) != "trade" or str(SoundKit.spec(slot).get("fallback", "")) != trades[kind] \
				or SoundKit.played_from(slot, false) != slot or SoundKit.takes(slot).size() < 2:
			trade_off.append(slot)
	_check(trade_off.is_empty() and SoundKit.cut("ui.click") == "" and SoundKit.cut("ui.reward_coin") == "",
			"each trade cue on the UI bus, flat, under ui.notify, cut as one group, else the coin's or the bag's; a click never cut (%s)" % [trade_off])
	# Five buys clicked at once: one heard, the four before it faded and freed;
	# a click among them is no trade and plays on.
	var cut_sfx := Sfx.new()
	add_child(cut_sfx)
	for i in 3:
		cut_sfx.play_flat("ui.trade_buy")
	cut_sfx.play_flat("ui.click")
	cut_sfx.play_flat("ui.trade_sell")
	cut_sfx.play_flat("ui.trade_give", 1.0, -6.0)
	var by_slot := func(slot: String) -> Array:
		return cut_sfx.get_children().filter(func(node: Node) -> bool: return node is AudioStreamPlayer and str(node.get_meta("slot", "")) == slot)
	var trading := func() -> Array:
		return cut_sfx.get_children().filter(func(node: Node) -> bool: return node is AudioStreamPlayer and str(node.get_meta("slot", "")).begins_with("ui.trade_"))
	var fading: Array = trading.call().filter(func(node: Node) -> bool: return node.has_meta(&"cut"))
	var left: Array = trading.call().filter(func(node: Node) -> bool: return not node.has_meta(&"cut"))
	_check(trading.call().size() == 5 and fading.size() == 4 and left.size() == 1 and str(left[0].get_meta("slot")) == "ui.trade_give",
			"five trade cues at once: the last plays, the four before it fade (%d fading, %d left)" % [fading.size(), left.size()])
	_check((by_slot.call("ui.click") as Array).size() == 1 and not (by_slot.call("ui.click")[0] as Node).has_meta(&"cut"), "a click among them plays on")
	# Frames, not a timer: a frame that loaded the takes is long, and a timer
	# fires before that frame's tweens step.
	var faded_at := Time.get_ticks_msec()
	while Time.get_ticks_msec() - faded_at < 1000 and trading.call().any(func(node: Node) -> bool: return node.has_meta(&"cut")):
		await get_tree().process_frame
	_check(trading.call().size() <= 1 and trading.call().all(func(node: Node) -> bool: return not node.has_meta(&"cut")),
			"the faded ones are gone soon after (%d left, %d ms)" % [trading.call().size(), Time.get_ticks_msec() - faded_at])
	cut_sfx.play_flat("ui.trade_buy")
	_check(trading.call().filter(func(node: Node) -> bool: return not node.has_meta(&"cut")).size() == 1, "one trade cue after another, never two at full")
	for node: Node in [button, slider, panel, ui, sfx, cut_sfx]:
		node.queue_free()
	await get_tree().process_frame


## 967: a loop's or bed's takes (Music's aside) each carry their mean level
## (art/audio/takes.json "mean_db", tools/take_means.py), and lie within
## TAKE_SPREAD_DB of each other: what a take is heard at is its slot's gain
## plus its mean, so a slot's takes far apart are heard louder or softer by
## the draw (the square's fire, 11-17: one take 27 dB over its others). The
## bound is the well-behaved slots' widest (the chatter's 4.9 dB), rounded up.
## TAKES_OWED_LEVEL's slots are known and owed a re-cut each, the forge first;
## each still spreads past the bound, so one re-cut is struck off the list.
const TAKE_SPREAD_DB := 5.0
const TAKES_OWED_LEVEL: Array[String] = ["amb.forge_roar", "sfx.bow_creak", "sfx.minecart_roll"]


## The quietest blow a player hears at a camp, 1 cell off (974): the swing's
## quietest take, sfx.swing.2 (volumedetect mean -26.1 dB, 11-17) at the
## slot's -8. A camp's fire stays under it; a change to the swing's gain or
## takes measures it again.
const QUIETEST_BLOW_DB := -34.1
const QUIETEST_BLOW_GAIN := -8.0
const QUIETEST_BLOW_TAKES := 4


## The camps heard from the road (974): the bandits' murmur over the fire,
## the fire under every blow; the murmur reaching 12 cells by day in the open
## within the bandits' leash; the wake's fade.
func _test_camps_heard() -> void:
	var mean_of := func(slot: String, loudest: bool) -> float:
		var means: Array[float] = []
		for take: Dictionary in SoundKit.takes(slot):
			means.append(float(take.get("mean_db", 0.0)))
		return means.max() if loudest else means.min()
	var murmur_low: float = SoundKit.volume_db("amb.camp_bandit") + mean_of.call("amb.camp_bandit", false)
	var fire_top: float = SoundKit.volume_db("amb.campfire") + Ambience.CAMP_FIRE_DB + mean_of.call("amb.campfire", true)
	_check(murmur_low > fire_top and fire_top < QUIETEST_BLOW_DB and SoundKit.volume_db("sfx.swing") == QUIETEST_BLOW_GAIN
			and SoundKit.takes("sfx.swing").size() == QUIETEST_BLOW_TAKES,
			"the bandits' murmur over the fire, the fire under every blow (heard at the ring: murmur's quietest take %.1f, a camp's fire's loudest %.1f, the quietest blow %.1f)" % [murmur_low, fire_top, QUIETEST_BLOW_DB])
	# Heard 12 cells off by day in the open, against the forest's day bed: gain + mean + Sfx.hearing's slope.
	var bed: float = SoundKit.volume_db("amb.forest_day") + mean_of.call("amb.forest_day", false)
	var reach := SoundKit.reach("amb.camp_bandit")
	var murmur: float = SoundKit.volume_db("amb.camp_bandit") + (mean_of.call("amb.camp_bandit", false) + mean_of.call("amb.camp_bandit", true)) / 2.0
	var at_12 := murmur + Sfx.EDGE_DB * (12.0 - 1.0) / float(reach - 1)
	_check(reach == 14 and absf(at_12 - bed) <= 1.0 and Ambience.CAMP_NIGHT_DB == 2.0,
			"the murmur the camp's warning: range 14 (the bandits' leash), level with the open forest's day bed 12 cells off (%.1f against %.1f), 2 dB more by night" % [at_12, bed])
	var trader: float = SoundKit.volume_db("amb.camp_trader") + (mean_of.call("amb.camp_trader", false) + mean_of.call("amb.camp_trader", true)) / 2.0
	var trader_at_5 := trader + Sfx.EDGE_DB * 4.0 / float(SoundKit.reach("amb.camp_trader") - 1)
	_check(absf(trader_at_5 - bed) <= 1.0, "the traders' talk heard 5 cells off by day in the open (%.1f against %.1f)" % [trader_at_5, bed])
	# The wake: out over 1.5 s from the first holder off IDLE, silent while any is, back over 4 s after 10 s at rest.
	var state := Vector2(1.0, 10.0)
	var steps := 0
	while state.x > 0.0 and steps < 100:
		state = Ambience.wake_step(state, true, 0.05)
		steps += 1
	var out_s := steps * 0.05
	var quiet := true
	for i in 100:  # 5 s more of a woken camp
		state = Ambience.wake_step(state, true, 0.05)
		quiet = quiet and state.x == 0.0
	for i in 199:  # 9.95 s at rest
		state = Ambience.wake_step(state, false, 0.05)
		quiet = quiet and state.x == 0.0
	steps = 0
	while state.x < 1.0 and steps < 400:
		state = Ambience.wake_step(state, false, 0.05)
		steps += 1
	_check(absf(out_s - 1.5) < 0.06 and quiet and absf(steps * 0.05 - 4.0) < 0.11,
			"a camp's murmur falls silent over %.2f s as one of them wakes, never sounds while one is woken or before 10 s at rest, and comes back over %.2f s" % [out_s, steps * 0.05])
	var camps: Array = [{"at": Vector2i(10, 10), "mix": "bandit"}, {"at": Vector2i(60, 10), "mix": "mixed"}]
	var woken := Ambience.woken_camps(camps, [Vector2i(24, 12), Vector2i(75, 10)])
	_check(woken == [Vector2i(10, 10)] and Ambience.CAMP_WAKE_CELLS == 14,
			"a camp woken by one of its bandits hunting 14 off its fire (the leash), not by one 15 off (%s)" % [woken])


func _test_take_levels() -> void:
	print("\n== a loop's or bed's takes each carry their mean level, and lie within %.1f dB of each other (967) ==" % TAKE_SPREAD_DB)
	var unlevelled: Array[String] = []
	var spread_out: Array[String] = []
	var owed_level: Array[String] = []
	var checked := 0
	for slot: String in SoundKit.slots():
		var spec := SoundKit.spec(slot)
		if not str(spec.get("type", "")) in ["loop", "bed"] or slot.begins_with("music.") or SoundKit.bus(slot).to_lower() == "music":
			continue
		var means: Array[float] = []
		for take: Dictionary in SoundKit.takes(slot):
			if not (take.get("mean_db") is float or take.get("mean_db") is int):
				unlevelled.append("%s %s" % [slot, take.get("file")])
				continue
			means.append(float(take["mean_db"]))
		if means.size() < 2:
			continue
		checked += 1
		var spread: float = means.max() - means.min()
		if slot in TAKES_OWED_LEVEL:
			if spread <= TAKE_SPREAD_DB:
				owed_level.append("%s (%.1f dB)" % [slot, spread])
		elif spread > TAKE_SPREAD_DB:
			spread_out.append("%s %.1f dB" % [slot, spread])
	_check(unlevelled.is_empty(), "every loop's and bed's take carries mean_db (tools/take_means.py fills them): %s" % [unlevelled])
	_check(checked >= 10 and spread_out.is_empty(), "%d slots with two takes or more, each within %.1f dB but the owed: %s" % [checked, TAKE_SPREAD_DB, spread_out])
	_check(owed_level.is_empty(), "each owed slot still spreads past the bound (one re-cut: struck off TAKES_OWED_LEVEL): %s" % [owed_level])
	var fire: Array[float] = []
	for take: Dictionary in SoundKit.takes("amb.campfire"):
		fire.append(float(take.get("mean_db", 0.0)))
	_check(fire.size() >= 3 and fire.max() - fire.min() <= 3.0 and not SoundKit.takes("amb.campfire").any(
			func(take: Dictionary) -> bool: return take.get("file") == "amb.campfire.ogg"),
			"the fire's takes within 3 dB, its hot loop struck off for its re-cut (%s)" % [fire])


## 967: a dealt point (Ambience.Turns) plays its takes whole, in turn, never
## the same twice running, the next begun DEALT_FADE s before the last ends
## and cross-faded over it, never more than two at once; the first begun
## somewhere along its take; stop() stills both.
func _test_dealt_point() -> void:
	print("\n== the square's fire dealt in turn, cross-faded, never looped (967) ==")
	_check("amb.campfire" in Ambience.DEALT_POINTS, "the fire is a dealt point")
	if SoundKit.files("amb.campfire").size() < 2:
		print("  (the fire's takes are not synced here: its dealing is not run)")
		return
	var owner := Node3D.new()
	add_child(owner)
	var rng := RandomNumberGenerator.new()
	rng.seed = 967
	var fade := Ambience.DEALT_FADE
	var dealt := Ambience.Turns.new("amb.campfire", fade, rng)
	dealt.place(owner, Vector3(2, 1, 3), "Ambience", -12.0)
	var first: Dictionary = dealt.plays[dealt.front]
	_check(dealt.player() != null and dealt.player().playing and dealt.player().position == Vector3(2, 1, 3)
			and float(first["at"]) <= float(first["length"]) - 2.0 * fade,
			"placed: a take begun, somewhere along it (%.1f s of %.1f)" % [float(first["at"]), float(first["length"])])
	var step := 0.25
	var begun := dealt.played.size()
	var late: Array[String] = []
	var twice := 0
	var most := 0
	var faded := true
	for i in 1600:
		var before: Dictionary = dealt.plays[dealt.front].duplicate()
		dealt.step(step)
		var on := 0
		for side in 2:
			on += 0 if dealt.plays[side].is_empty() else 1
		most = maxi(most, on)
		if dealt.played.size() > begun:
			begun = dealt.played.size()
			var left := float(before["length"]) - float(before["at"]) - step
			if left > fade + 0.01 or left < fade - step - 0.01:
				late.append("%.2f" % left)
			twice += 1 if dealt.played[-1] == dealt.played[-2] else 0
		if on == 2:
			for side in 2:
				faded = faded and dealt.players[side].volume_db <= -12.0 + 0.01
	var pairs := {}
	for i in range(1, dealt.played.size()):
		pairs["%s>%s" % [str(dealt.played[i - 1]).get_file(), str(dealt.played[i]).get_file()]] = true
	_check(begun >= 8 and twice == 0 and pairs.size() > SoundKit.files("amb.campfire").size(),
			"%d takes dealt over 400 s, none twice running, never round in one fixed order (%d of the %d turns seen)"
			% [begun, pairs.size(), SoundKit.files("amb.campfire").size() * (SoundKit.files("amb.campfire").size() - 1)])
	_check(late.is_empty() and most == 2 and faded,
			"each next begun %.1f s before the last ends, two at most at once, both under the slot's level while they cross (%s)" % [fade, late])
	dealt.stop()
	_check(not dealt.players[0].playing and not dealt.players[1].playing, "stopped: both still")
	owner.queue_free()


## Worst 1: the forest's calls, birds and gusts in the crowns, flat and
## sparse, and only where calls_open lets them: out of town, under the sky, by
## the forest's day weight, in no fight, and no creature drawn near.
func _test_forest_calls() -> void:
	print("\n== the forest by day: its bed dealt, its birds and gusts now and then, hushed near a creature (worst 1) ==")
	_check(SoundKit.spec(Ambience.FOREST).get("type") == "bed" and SoundKit.takes(Ambience.FOREST).size() >= 6,
			"the forest's day bed: %d takes, dealt" % SoundKit.takes(Ambience.FOREST).size())
	var shapes := true
	for slot: String in [Ambience.BIRD, Ambience.GUST]:
		shapes = shapes and SoundKit.spec(slot).get("type") == "oneshot" and not SoundKit.positional(slot) \
				and SoundKit.bus(slot) == "ambience" and SoundKit.noise(slot) == "" and SoundKit.takes(slot).size() >= 4
	var high := SoundKit.takes(Ambience.GUST).all(func(take: Dictionary) -> bool: return "high-passed at 400 Hz" in str(take.get("original", "")))
	_check(shapes and high, "a bird and a gust: one-shots, flat, on Ambience, unheard by monsters, four takes or more; each gust cut with nothing under 400 Hz")
	var every: Vector2 = Ambience.FOREST_DAY["call_every_s"]
	_check(every.x >= 20.0 and every.y <= 50.0 and float(Ambience.FOREST_DAY["gust_share"]) < 0.5 and int(Ambience.FOREST_DAY["quiet_cells"]) == 18,
			"sparse: one every %.0f to %.0f s, gusts the fewer, hushed within 18 cells" % [every.x, every.y])
	_check(is_equal_approx(Ambience.forest_day_weight({Ambience.FOREST: 0.3, "amb.forest_deep_day": 0.4, "amb.town_day": 1.0}), 0.7),
			"the forest's day weight: its open bed's and its canopy's")
	_check(Ambience.calls_open(0.7, 0.0, true, 0.0, false), "the forest by day, out of town, under the sky, nothing near: a call")
	_check(not Ambience.calls_open(0.4, 0.0, true, 0.0, false), "the forest faint (dusk, the fields): none")
	_check(not Ambience.calls_open(0.7, 0.05, true, 0.0, false), "in a town's reach at all: none")
	_check(not Ambience.calls_open(0.7, 0.0, false, 0.0, false), "under a roof: none")
	_check(not Ambience.calls_open(0.7, 0.0, true, 0.2, false), "a fight's tension: none")
	_check(not Ambience.calls_open(0.7, 0.0, true, 0.0, true), "a creature drawn near: none")


func _test_status_current() -> void:
	print("\n== docs/sound_status.md and THIRD_PARTY.md say what each slot plays from now ==")
	var status := FileAccess.get_file_as_string("res://docs/sound_status.md")
	_check(status == SoundKit.status_markdown(), "docs/sound_status.md is current (run tools/sound_status.tscn if not)")
	var third := FileAccess.get_file_as_string("res://THIRD_PARTY.md")
	_check(SoundKit.third_party_block() in third, "THIRD_PARTY.md's sound slot block is current (run tools/sound_status.tscn if not)")


func _check(ok: bool, label: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + label)
	if not ok:
		_failures += 1


## 925: Level.HEARD_OVER, the SOLID buildings hearing passes over, held to
## art-kit's drawn heights: each SOLID slot drawn HEARD_OVER_HEIGHT high or
## lower is in it, and the taller ones in it are HEARD_OVER_TALL's (the
## market stall, open under its canopy); none outside SOLID.
func _test_heard_over_list() -> void:
	print("\n== the solids a sound passes over, by art-kit's drawn heights (925) ==")
	var kit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/kit/slots.json"))
	var slots: Dictionary = kit.get("slots", kit)
	var wrong: Array[String] = []
	var heights: Array[String] = []
	for slot: String in Level.SOLID:
		var size: Variant = (slots.get(slot, {}) as Dictionary).get("size")
		var height := float(size[1]) if size is Array and (size as Array).size() == 3 else -1.0
		var low := height >= 0.0 and height <= Level.HEARD_OVER_HEIGHT
		if (low or slot in Level.HEARD_OVER_TALL) != (slot in Level.HEARD_OVER):
			wrong.append("%s (%.2f m)" % [slot, height])
		if slot in Level.HEARD_OVER:
			heights.append("%s %.2f" % [slot.trim_prefix("building."), height])
	print("  heard over: %s" % ", ".join(heights))
	_check(wrong.is_empty(), "every SOLID slot drawn %.2f m or lower heard over, and only the stall taller (%s)" % [Level.HEARD_OVER_HEIGHT, wrong])
	_check(Level.HEARD_OVER.all(func(slot: String) -> bool: return slot in Level.SOLID), "none heard over that isn't SOLID")
	var sorted := Level.HEARD_OVER.duplicate()
	sorted.sort()
	_check(sorted == Level.HEARD_OVER, "the list kept sorted, one a line (816)")
