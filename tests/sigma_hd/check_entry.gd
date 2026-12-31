extends SceneTree

func _initialize() -> void:
    call_deferred("verify")

func verify() -> void:
    const ENTRY := "res://sigma_entrance/garage.tscn"
    const HASHES := {
        "cool-recovery.bin": "d6768f6d3dd57ac17d89fb8fb1d5826b1ee10348c21b808d0e8255b46b255b28",
        "cool-idle.bin": "e4f554e1fafef47e4419addab62bc04ab136680155ad058395683369954e8bb1",
        "cool-front.bin": "ec53ca0651c407ad3ae735b06881aca677406f4fb8a4bf16260a3402301e6ebc",
        "cool-anticipation.bin": "caf95134a74a9c38be3ceef0ccd4097f171d86948811ccc08571560de55e1b00",
        "anticipation.bin": "1018cfef9d37ef21c3b2ddd9948f6a6069a24c02f80e6e9cb2707749a160b7bd",
        "front.bin": "77c8f8f4f6b61335cb61f5a57beb27c41b27e74fb8fa4dde9b9634bb91df9b88",
        "idle.bin": "345ce5ff40a2f232b5aff18183afb76e8b7c3f160699b2ee31e6a021175052ad",
        "recovery.bin": "ed9709a7c46b41a3096cc4f35bb9855a57a7f4064abbfeedaa85a0fbf4a36a04",
    }
    if ProjectSettings.get_setting("application/run/main_scene") != ENTRY:
        quit(1)
        return
    for name in HASHES:
        if FileAccess.get_sha256("res://sigma_hd/" + name) != HASHES[name]:
            quit(1)
            return
    if FileAccess.get_sha256("res://sigma_entrance/atlas.bin") != "add10d2672678568d32ceedbfd01e60eb2ce9175bf667c7aef8bae32033f51cd":
        quit(1)
        return
    if FileAccess.get_sha256("res://sigma_entrance/cool-atlas.bin") != "c878c12e75151e28a4bbbb6f5083ab6da8fd68f14d244a423ded69a78ffa0639":
        quit(1)
        return
    var garage = load(ENTRY).instantiate()
    root.add_child(garage)
    await process_frame
    await process_frame
    if not garage.active or not garage.overlay.visible or garage.poses.size() != 4:
        quit(1)
        return
    if garage.entrance_sheets != null:
        quit(1)
        return
    garage.start_selected()
    var game = garage.game
    game.set_process(false)
    game.map_select._select(&"msg-factory")
    game.map_select._start_run()
    var entrance = game.hero_entrance
    if not entrance.running or garage.entrance_sheets == null or not is_same(entrance.stage.game.art.hero_sheets, garage.entrance_sheets):
        quit(1)
        return
    entrance.complete()
    game._return_to_menu()
    garage._process(0)
    garage.select_identity(1)
    garage._sync_pose()
    if not garage.overlay.visible or garage.poses.size() != 4 or garage.overlay.texture.get_size() != Vector2(968, 1232):
        quit(1)
        return
    garage.start_selected()
    game.set_process(false)
    game.map_select._select(&"ruin-alley")
    game.map_select._start_run()
    if not entrance.running or garage.entrance_sheets == null or not is_same(entrance.stage.game.art.hero_sheets, garage.entrance_sheets):
        quit(1)
        return
    print("Verified Sigma and Cool Kid entrance and Garage HD")
    quit()
