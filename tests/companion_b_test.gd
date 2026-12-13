extends "res://tests/companion_test.gd"
## companion_test's second part (950): the same script's sections from
## _test_fishing on, in a scene of its own so none runs past the suite's slow
## line; _test_heel_client_stops and the late sections are companion_c_test's
## (983 amended (2)'s commit). Its own port here; its scratch folder is its scene's
## (test_ports.gd scratch()).


func _part() -> int:
	return 2


func _listen() -> void:
	Net.port = preload("res://tests/test_ports.gd").of(17816)
