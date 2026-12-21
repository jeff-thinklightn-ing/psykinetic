extends Node
## tick_watch_test's child (decision 817): a 3 s tick watchdog, one frame
## at tick 7 after the part "act: monsters", then a main loop that never
## comes back. Its watchdog ends it; "NOT ENDED" if 20 s pass first. With --mark=<a world's
## path>, its last-step marker (817 amended (3)) open beside it, step 7 begun.


func _ready() -> void:
	var watch := preload("res://sim/tick_watch.gd").new()
	watch.stall_msec = 3000
	watch.start()
	watch.alive(7)
	watch.note_part("act: monsters")
	# 817 amended (3): the last-step marker, at the folder the parent names (--mark=<world's path>),
	# marked as World.step marks it, then killed by the watchdog with it open.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mark="):
			var mark := preload("res://sim/step_mark.gd").new()
			if mark.open(preload("res://sim/step_mark.gd").path_for(arg.trim_prefix("--mark="))):
				mark.began(6)
				mark.began(7)
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 20000:
		OS.delay_msec(100)
	print("NOT ENDED")
	watch.stop()
	get_tree().quit(1)
