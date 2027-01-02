extends "res://scripts/solo_run.gd"
## Even Classic is disposable in the experimental build.
func _load_profile() -> void:
    profile = ProfileStoreScript.defaults()

func _save_profile() -> void:
    pass
