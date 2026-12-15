extends Node
## What may join is decided by Net.protocol(), not the build (decision 239),
## so everything that goes over the wire has to be in it. This walks the
## project's scripts and fails, naming the file and line, on a message kind
## not in Net.MESSAGE_KINDS, a script with RPCs not in Net.RPC_SCRIPTS, or a
## property replicate()d that is not in Net.SUBCLASS_REPLICATED (and on
## names listed there that nothing uses any more). It also checks the
## version comparison the join uses, and that protocol() sees RPC
## arguments. Run it with tests/run.ps1 or tests/run.sh.

const SKIP: Array[String] = ["res://.godot", "res://build", "res://tests", "res://tools", "res://addons"]

var _failures := 0


func _ready() -> void:
	World.set_process(false)
	var scripts := _scripts("res://")
	_test_message_kinds(scripts)
	_test_rpc_scripts(scripts)
	_test_replicated(scripts)
	_test_versions()
	_test_self_update()
	_test_fingerprint()
	_test_token_from_env()
	_test_token_credential()
	_test_no_unsafe_tls()
	_test_token_lockout()
	await _test_reconnect_one_attempt()
	print("")
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


## Every .gd under [param dir] but SKIP's folders: path -> its lines.
func _scripts(dir: String) -> Dictionary:
	var out := {}
	for sub in DirAccess.get_directories_at(dir):
		var path := dir.path_join(sub)
		if path not in SKIP:
			out.merge(_scripts(path))
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out[dir.path_join(file)] = FileAccess.get_file_as_string(dir.path_join(file)).split("\n")
	return out


func _test_message_kinds(scripts: Dictionary) -> void:
	print("== every message kind sent is in Net.MESSAGE_KINDS ==")
	var call := RegEx.create_from_string("(?:message_to|broadcast_to|broadcast)\\(")
	var literal := RegEx.create_from_string("\"([a-z_]+)\"")
	var found := {}
	var unlisted: Array[String] = []
	for path: String in scripts:
		var lines: PackedStringArray = scripts[path]
		for i in lines.size():
			var line := lines[i]
			if line.strip_edges().begins_with("func ") or line.strip_edges().begins_with("#"):
				continue
			var at := call.search(line)
			if at == null:
				continue
			var kind := literal.search(line, at.get_end())
			if kind == null:
				continue  # A kind passed on in a variable (Net's own helpers).
			found[kind.get_string(1)] = true
			if kind.get_string(1) not in Net.MESSAGE_KINDS:
				unlisted.append("message kind \"%s\" at %s:%d is not in Net.MESSAGE_KINDS (net/net.gd): add it there, which changes protocol()" % [
					kind.get_string(1), path.trim_prefix("res://"), i + 1])
	for line in unlisted:
		print("    " + line)
	_check(unlisted.is_empty(), "every kind sent is listed (%s)" % ", ".join(found.keys()))
	var unused := Net.MESSAGE_KINDS.filter(func(kind: String) -> bool: return not found.has(kind))
	_check(unused.is_empty(), "and every kind listed is sent somewhere (unused: %s)" % [unused])


func _test_rpc_scripts(scripts: Dictionary) -> void:
	print("== every script with RPCs is in Net.RPC_SCRIPTS ==")
	var missing: Array[String] = []
	for path: String in scripts:
		var lines: PackedStringArray = scripts[path]
		for i in lines.size():
			if lines[i].begins_with("@rpc") and path not in Net.RPC_SCRIPTS:
				missing.append("%s:%d has an @rpc, but %s is not in Net.RPC_SCRIPTS (net/net.gd): add it there, which changes protocol()" % [
					path.trim_prefix("res://"), i + 1, path])
				break
	for line in missing:
		print("    " + line)
	_check(missing.is_empty(), "every script with RPCs is listed (%s)" % [Net.RPC_SCRIPTS])


func _test_replicated(scripts: Dictionary) -> void:
	print("== every property replicate()d is in Net.SUBCLASS_REPLICATED ==")
	var call := RegEx.create_from_string("\\breplicate\\(\"([a-z_]+)\"\\)")
	var found := {}
	var unlisted: Array[String] = []
	for path: String in scripts:
		var lines: PackedStringArray = scripts[path]
		for i in lines.size():
			for each in call.search_all(lines[i]):
				found[each.get_string(1)] = true
				if each.get_string(1) not in Net.SUBCLASS_REPLICATED:
					unlisted.append("replicate(\"%s\") at %s:%d is not in Net.SUBCLASS_REPLICATED (net/net.gd): add it there, which changes protocol()" % [
						each.get_string(1), path.trim_prefix("res://"), i + 1])
	for line in unlisted:
		print("    " + line)
	_check(unlisted.is_empty(), "every replicated property is listed (%s)" % ", ".join(found.keys()))
	var unused := Net.SUBCLASS_REPLICATED.filter(func(name: String) -> bool: return not found.has(name))
	_check(unused.is_empty(), "and every one listed is replicated somewhere (unused: %s)" % [unused])


func _test_versions() -> void:
	print("== which build is newer ==")
	_check(Net.newer_version("0.1.140", "0.1.139") and not Net.newer_version("0.1.139", "0.1.140"), "0.1.140 is newer than 0.1.139")
	_check(Net.newer_version("0.2.0", "0.1.999") and Net.newer_version("0.1.10", "0.1.9"), "by number, not by text: 0.2.0 > 0.1.999, 0.1.10 > 0.1.9")
	_check(not Net.newer_version("0.1.139", "0.1.139"), "a build is not newer than itself")
	_check(Net.newer_version("0.0.1", "0.0.0") and Net.newer_version("0.0.1", "nonsense") and not Net.newer_version("", "0.0.1"),
		"a version that does not read as numbers is older than any that does")


func _test_self_update() -> void:
	print("== when a client updates itself (decision 241) ==")
	var dir := preload("res://tests/test_ports.gd").scratch_path("self_update")
	DirAccess.make_dir_recursive_absolute(dir)
	for name in [SelfUpdate.SCRIPT, SelfUpdate.MARKER]:
		DirAccess.remove_absolute(dir.path_join(name))
	var now := int(Time.get_unix_time_from_system())
	var newer := "99.0.0"
	_check(SelfUpdate.refusal("server out of date", newer, dir, now) != "", "never when the server is the one behind")
	_check(SelfUpdate.refusal("client out of date", "0.0.1", dir, now) != "", "never for a server that is not a newer build")
	_check(SelfUpdate.refusal("client out of date", newer, "", now) == "not an exported game", "never run from the editor or a checkout")
	var why := SelfUpdate.refusal("client out of date", newer, dir, now)
	_check(why.begins_with("no update.ps1"), "never without update.ps1 beside the game (%s)" % why)
	FileAccess.open(dir.path_join(SelfUpdate.SCRIPT), FileAccess.WRITE).store_line("# a stand-in")
	why = SelfUpdate.refusal("client out of date", newer, dir, now)
	_check(why == "", "a newer server and update.ps1 there: it updates (%s)" % why)
	FileAccess.open(dir.path_join(SelfUpdate.MARKER), FileAccess.WRITE).store_line("just now")
	why = SelfUpdate.refusal("client out of date", newer, dir, now)
	_check(why.begins_with("it updated"), "but not again within 10 minutes of the last (%s)" % why)
	why = SelfUpdate.refusal("client out of date", newer, dir, now + SelfUpdate.MIN_GAP_SEC + 5)
	_check(why == "", "and again once they are past (%s)" % why)
	# 430 amended (1): what makes a game say `stay`.
	var past := now + SelfUpdate.MIN_GAP_SEC + 5
	_check(SelfUpdate.cannot(dir, past) == "" and SelfUpdate.cannot(dir, past, "203.0.113.5", PackedStringArray(["--renderer=x", "--controls=y"])) == "",
		"an exported game with update.ps1, joining a far server, started as a player starts it: it may update")
	_check(SelfUpdate.cannot("", past) == "not an exported game" and SelfUpdate.cannot(dir, now).begins_with("it updated"),
		"not an exported game, or one that updated just now: it stays")
	var near := true
	for address in ["127.0.0.1", "localhost", "::1"]:
		near = near and SelfUpdate.cannot(dir, past, address) != ""
	_check(near, "a game joining this machine's own server never fetches a release over a run's own folder")
	var harness := true
	for arg in ["--scene=res://tests/tour/tour.tscn", "--test-move=1,0", "--tour-out=x", "--tour-bot=2", "--bench=map", "--run-marker=3",
			"--movie-path=a.avi", "--script", "--shot=a.png", "--clip=a"]:
		harness = harness and SelfUpdate.cannot(dir, past, "", PackedStringArray([arg])) != ""
		if SelfUpdate.cannot(dir, past, "", PackedStringArray([arg])) == "":
			print("    not read as a harness's: %s" % arg)
	_check(harness, "started by a tour, a still, a clip, a bench or a test scene (each flag the runners pass): it stays")
	_check(SelfUpdate.refusal("client out of date", newer, dir, past, "127.0.0.1") != "", "and its refusal says so with the address")
	_check(SelfUpdate.refusal("client out of date", newer, dir, past, "", PackedStringArray(), true) == "it already said it stays"
		and SelfUpdate.refusal("client out of date", newer, "", past) == "not an exported game"
		and SelfUpdate.refusal("client out of date", newer, "", past, "", PackedStringArray(), true) == "it already said it stays",
		"turned away again after a cancel that made it say stay: no second fetch, whatever else holds")
	_check(SelfUpdate.stay_helps({}, "abc") and SelfUpdate.stay_helps({"ok": true, "protocol": "abc"}, "abc")
		and SelfUpdate.stay_helps({"ok": false, "why": "no answer"}, "abc") and not SelfUpdate.stay_helps({"ok": true, "protocol": "xyz"}, "abc"),
		"a joining with stay is skipped when the server's status says its protocol is not this game's")
	_check(SelfUpdate.stay_line("0.1.246", "0.1.260") == "This game is v0.1.246 and the server runs v0.1.260. Joining with this one."
		and SelfUpdate.stay_line("0.1.246", "0.1.260", "no connection") == "This game is v0.1.246 and the server runs v0.1.260 (no connection). Joining with this one.",
		"the line after a cancel or a failed fetch names both builds")
	var kept := [Net.stay, Net.test_update]
	Net.stay = false
	Net.test_update = false
	var editor_says := Net.says_stay()
	Net.test_update = true
	var test_says := Net.says_stay()
	Net.stay = true
	var asked_says := Net.says_stay()
	Net.stay = kept[0]
	Net.test_update = kept[1]
	_check(editor_says and not test_says and asked_says,
		"a hello says stay when this run may not update (here, an editor run), only when asked under --test-update, and when Main asked")


func _test_fingerprint() -> void:
	print("== protocol() ==")
	var signatures := Net.rpc_signatures(load("res://net/net.gd"))
	_check("authenticate(hello)" in signatures and "rejected(reason,server_version)" in signatures,
		"it takes each RPC with its arguments' names (%s)" % ", ".join(signatures))
	_check(Net.protocol().length() == 12 and Net.protocol() == Net.protocol(), "a 12-character fingerprint, the same each time (%s)" % Net.protocol())


## The service gives the token only in the environment (decision 690): it is
## used when no --token is given, and an explicit --token, read after, wins.
func _test_token_from_env() -> void:
	print("== the token from PSYKINETIC_TOKEN ==")
	var was_token := Net.token
	var was_env := OS.get_environment("PSYKINETIC_TOKEN")
	Net.token = ""
	OS.set_environment("PSYKINETIC_TOKEN", "from-env")
	Net._token_from_env()
	_check(Net.token == "from-env", "no --token: the environment's token is used")
	Net._set_option("--token", "from-flag")
	_check(Net.token == "from-flag", "an explicit --token, read after, overrides it")
	OS.unset_environment("PSYKINETIC_TOKEN")
	Net.token = ""
	Net._token_from_env()
	_check(Net.token == "", "no PSYKINETIC_TOKEN: the token is left alone")
	if was_env != "":
		OS.set_environment("PSYKINETIC_TOKEN", was_env)
	Net.token = was_token


## The service's systemd credential "token" (717): read before the
## environment's, trimmed; no directory or no file leaves the environment's.
func _test_token_credential() -> void:
	print("== the token from the systemd credential ==")
	var dir: String = preload("res://tests/test_ports.gd").scratch("protocol_test_credentials/")
	DirAccess.make_dir_recursive_absolute(dir)
	var file := FileAccess.open(dir.path_join("token"), FileAccess.WRITE)
	file.store_string("from-credential
")
	file.close()
	var path := ProjectSettings.globalize_path(dir)
	_check(Net.credential_token(path) == "from-credential", "the credential's token is read, its newline trimmed")
	_check(Net.credential_token("") == null and Net.credential_token(path.path_join("none")) == null,
			"no credentials directory, or no token in it: none")
	var was_token := Net.token
	var was_source := Net.token_source
	var was_env := OS.get_environment("PSYKINETIC_TOKEN")
	var was_dir := OS.get_environment("CREDENTIALS_DIRECTORY")
	OS.set_environment("PSYKINETIC_TOKEN", "from-env")
	OS.set_environment("CREDENTIALS_DIRECTORY", path)
	Net.token = ""
	Net._token_from_env()
	_check(Net.token == "from-credential" and Net.token_source == "credential", "with both, the credential wins over the environment")
	OS.set_environment("CREDENTIALS_DIRECTORY", path.path_join("none"))
	Net.token = ""
	Net._token_from_env()
	_check(Net.token == "from-env" and Net.token_source == "env", "a credentials directory without a token: the environment's")
	file = FileAccess.open(dir.path_join("token"), FileAccess.WRITE)
	file.store_string(" 
")
	file.close()
	OS.set_environment("CREDENTIALS_DIRECTORY", path)
	Net.token = "x"
	Net._token_from_env()
	_check(Net.token == "" and Net.token_source == "credential",
			"a blank credential is no token (a --server refuses), never passed over for the environment's")
	OS.unset_environment("CREDENTIALS_DIRECTORY")
	OS.set_environment("PSYKINETIC_TOKEN", "  ")
	Net.token = "x"
	Net._token_from_env()
	_check(Net.token == "" and Net.token_source == "env", "a blank PSYKINETIC_TOKEN is no token either")
	Net.token_source = was_source
	DirAccess.remove_absolute(dir.path_join("token"))
	if was_dir != "":
		OS.set_environment("CREDENTIALS_DIRECTORY", was_dir)
	else:
		OS.unset_environment("CREDENTIALS_DIRECTORY")
	if was_env != "":
		OS.set_environment("PSYKINETIC_TOKEN", was_env)
	else:
		OS.unset_environment("PSYKINETIC_TOKEN")
	Net.token = was_token


## 717: the client pins the server's certificate (TLSOptions.client with the
## pinned bundle); TLSOptions.client_unsafe, which trusts any, is never used,
## not even by a test's --dtls-trust.
func _test_no_unsafe_tls() -> void:
	print("== no unsafe TLS ==")
	var found: Array[String] = []
	for path: String in ["res://main.gd"] + _scripts_in("res://net/"):
		var text := FileAccess.get_file_as_string(path)
		if "client" + "_unsafe" in text:
			found.append(path)
	_check(found.is_empty(), "no TLSOptions.client_unsafe in main.gd or net/ (%s)" % ", ".join(found))


func _scripts_in(dir: String) -> Array[String]:
	var out: Array[String] = []
	for name: String in DirAccess.get_files_at(dir):
		if name.ends_with(".gd"):
			out.append(dir.path_join(name))
	return out


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])


## Getting back in after a restart, one attempt at a time (240 amended):
## a raw ENet host stands in for the restarted server and counts the
## connections that reach it. A port bound by a socket that never answers is
## a server not up yet (no refusal comes back, as on the box).
var _host: ENetConnection = null
var _host_connects := 0


func _process(_delta: float) -> void:
	if _host == null:
		return
	while true:
		var event: Array = _host.service(0)
		if event[0] == ENetConnection.EVENT_NONE or event[0] == ENetConnection.EVENT_ERROR:
			break
		if event[0] == ENetConnection.EVENT_CONNECT:
			_host_connects += 1


func _host_up(port: int) -> void:
	_host = ENetConnection.new()
	_host.create_host_bound("127.0.0.1", port, 4)
	_host_connects = 0


func _host_down() -> void:
	if _host != null:
		_host.destroy()
		_host = null


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _test_reconnect_one_attempt() -> void:
	print("== a reconnect makes one attempt at a time (240 amended) ==")
	var port: int = preload("res://tests/test_ports.gd").of(17875)
	var saved := [Net.address, Net.port]
	Net.address = "127.0.0.1"
	Net.port = port
	# The server comes up in the wait after an attempt has passed its limit:
	# that attempt is closed, so only the next one gets in.
	var silent := PacketPeerUDP.new()
	silent.bind(port, "127.0.0.1")
	var first: bool = await Net.reconnect_settled(1.0)
	_check(not first, "an attempt with no server up is given up at its limit")
	silent.close()
	_host_up(port)
	await _wait(2.5)
	_check(_host_connects == 0, "the server up in the wait after it: the given-up attempt never gets in (%d)" % _host_connects)
	var second: bool = await Net.reconnect_settled(1.0)
	await _wait(0.5)
	_check(second and _host_connects == 1, "the next attempt gets in: one connection, not two (%s, %d)" % [second, _host_connects])
	Net.shutdown()
	_host_down()
	await _wait(0.3)
	# The ordinary case: the server comes up partway through an attempt,
	# well before its limit; that same attempt gets in.
	silent = PacketPeerUDP.new()
	silent.bind(port, "127.0.0.1")
	var started := Time.get_ticks_msec()
	var done := [false, false]  # Got in, finished (a lambda captures by value: an array it shares).
	var attempt := func() -> void:
		done[0] = await Net.reconnect_settled(4.0)
		done[1] = true
	attempt.call()
	await _wait(0.5)
	silent.close()
	_host_up(port)
	while not done[1] and Time.get_ticks_msec() - started < 6000:
		await _wait(0.1)
	await _wait(0.5)
	_check(done[0] and _host_connects == 1, "up partway through an attempt: that attempt gets in, once (%s, %d, %d ms)" % [
		done[0], _host_connects, Time.get_ticks_msec() - started])
	Net.shutdown()
	_host_down()
	Net.address = saved[0]
	Net.port = saved[1]


## A token guessed at (701): TOKEN_TRIES wrong ones from one address within
## the window lock it out for TOKEN_LOCKOUT_SECONDS; misses spread wider
## than the window never do; another address is not touched.
func _test_token_lockout() -> void:
	print("
== wrong tokens from one address: locked out after %d in %d s, for %d s ==" % [
		Net.TOKEN_TRIES, roundi(Net.TOKEN_WINDOW_SECONDS), roundi(Net.TOKEN_LOCKOUT_SECONDS)])
	var window := roundi(Net.TOKEN_WINDOW_SECONDS * 1000.0)
	var lockout := roundi(Net.TOKEN_LOCKOUT_SECONDS * 1000.0)
	var t0 := 1000000
	var locked := false
	for i in Net.TOKEN_TRIES - 1:
		locked = Net.token_missed("10.0.0.1", t0 + i * 1000) or locked
	_check(not locked and not Net.token_locked("10.0.0.1", t0 + 5000), "%d wrong: still let try" % (Net.TOKEN_TRIES - 1))
	_check(Net.token_missed("10.0.0.1", t0 + 6000) and Net.token_locked("10.0.0.1", t0 + 7000), "the %dth within the window: locked out" % Net.TOKEN_TRIES)
	_check(not Net.token_locked("10.0.0.2", t0 + 7000), "another address: not")
	_check(Net.token_locked("10.0.0.1", t0 + 6000 + lockout - 1000) and not Net.token_locked("10.0.0.1", t0 + 6000 + lockout + 1000),
			"for %d s, then let in again" % roundi(Net.TOKEN_LOCKOUT_SECONDS))
	locked = false
	for i in Net.TOKEN_TRIES * 2:
		locked = Net.token_missed("10.0.0.3", t0 + i * (window / (Net.TOKEN_TRIES - 1) + 1000)) or locked
	_check(not locked, "wrong ones spread wider than the window: never locked out")
	Net._token_misses.clear()
	Net._locked_out.clear()
