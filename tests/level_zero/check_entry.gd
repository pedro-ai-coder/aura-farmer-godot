extends SceneTree

func _initialize() -> void:
    var path := "res://level_zero/imitation.png"
    var entry := "res://level_zero/demo.tscn"
    if ProjectSettings.get_setting("application/run/main_scene") != entry or not ResourceLoader.exists(entry):
        quit(1)
        return
    if FileAccess.get_sha256(path) != "7510fb0805f8ec9afa2ce1148a6ca50e2bb996bbc721bc6a6c4a90d68ae67fcb":
        quit(1)
        return
    var image := Image.load_from_file(path)
    if image == null or image.is_empty():
        quit(1)
        return
    print("Verified Level Zero entry and raw image ", image.get_size())
    quit()
