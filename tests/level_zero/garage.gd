extends "res://scripts/signal_breaker_garage.gd"

func _create_run() -> Node:
    return preload("res://tests/level_zero/demo.gd").new()

func _layout() -> void:
    super._layout()
    if play_button:
        play_button.text = "LEVEL ZERO"
