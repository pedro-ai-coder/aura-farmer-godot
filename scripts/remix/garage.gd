extends "res://scripts/signal_breaker_garage.gd"

var rules := 0
var setup := {}

func _create_run() -> Node:
    if rules == 0:
        return preload("session.gd").new()
    var run = preload("run.gd").new()
    run.lab = setup.duplicate(true)
    return run
