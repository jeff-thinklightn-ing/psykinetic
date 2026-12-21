extends RefCounted
## The server's last-step marker (decision 817 amended (3); the coordinator's (B)
## of 12-21, after the box's SIGSEGV of 12-20 22:39 with no line): a release template has no crash
## handler, so a segfault prints nothing. One small file beside the world's save (Net.state_path's
## folder), kept open and overwritten in place once a tick, as World.step begins: "step <N> began"
## (a number alone: never a zone's or a person's name, never an id). Once a tick, not at each part:
## a write costs 6.2 to 6.6 us here, and at each part (17 a step in the town soak) it was 5.9% of
## the average step, over the coordinator's 1%; once a tick it is 0.30% (the town soak, a day, 3
## players), and the line names the step a crash ended in, not its part. No fsync: a crash of the process leaves the kernel's copy, which is
## all this needs. A clean stop (World.stop_watch: systemctl stop's
## SIGTERM, a quit) writes "stopped cleanly". At the next start, World prints one line from the
## last run's file when it did not stop cleanly (last_run_line), and nothing otherwise. Made by
## World beside its tick watch, on a dedicated server with a state path only.

const NAME := "last_step.txt"
## Every write the same length, so an overwrite in place never leaves a longer line's tail.
const WIDTH := 96
const CLEAN := "stopped cleanly"

var _file: FileAccess
## How many writes (the bench's, and the test's).
var writes := 0


## The file for [param state_path] (the world's save), or "" with none.
static func path_for(state_path: String) -> String:
	return "" if state_path.is_empty() else state_path.get_base_dir().path_join(NAME)


## The start's line for the last run's file at [param path]: "" when there is none, or when it
## stopped cleanly.
static func last_run_line(path: String) -> String:
	if path.is_empty() or not FileAccess.file_exists(path):
		return ""
	var text := FileAccess.get_file_as_string(path).strip_edges()
	if text == "started":
		return "[tick] the last run ended without a clean stop before its first step"
	var words := text.split(" ", false)
	# "step N began"
	if words.size() != 3 or words[0] != "step" or not words[1].is_valid_int() or words[2] != "began":
		return ""
	return "[tick] the last run ended without a clean stop inside step %s" % words[1]


## Opens [param path] for this run (the last run's line read first by the caller); false if it
## cannot be written (the server goes on unmarked).
func open(path: String) -> bool:
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		return false
	_put("started")
	return true


## A step begins: [param step] World.steps before it.
func began(step: int) -> void:
	if _file != null:
		_put("step %d began" % step)


## The run stops cleanly: the file says so and is closed.
func stopped() -> void:
	if _file == null:
		return
	_put(CLEAN)
	_file.close()
	_file = null


func _put(line: String) -> void:
	_file.seek(0)
	_file.store_string(line.substr(0, WIDTH).rpad(WIDTH))
	_file.flush()
	writes += 1
