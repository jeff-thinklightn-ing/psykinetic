extends "res://tests/companion_test.gd"
## companion_test's third part (983 amended (2)'s commit, the coordinator's
## TASK 58): the same script's _test_heel_client_stops and the second half's
## late sections, in a scene of its own so companion_b_test no longer runs past
## the suite's slow line. Its own port here; its scratch folder is its scene's (test_ports.gd
## scratch()).


func _part() -> int:
	return 3


func _listen() -> void:
	Net.port = preload("res://tests/test_ports.gd").of(17820)
