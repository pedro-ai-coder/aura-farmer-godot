extends SceneTree

func _initialize() -> void:
    call_deferred("verify")

func verify() -> void:
    const ENTRY := "res://sigma_entrance/garage.tscn"
    const HASHES := {
        "sigma_entrance/alpha-chad-atlas.bin": "7e83f426d823e4570c8bd8a06b0f706f90695b647220e514a4ac745516cb0320",
        "sigma_entrance/atlas.bin": "add10d2672678568d32ceedbfd01e60eb2ce9175bf667c7aef8bae32033f51cd",
        "sigma_entrance/block-queen-atlas.bin": "8838b6be490ff3cd7b19ae9f3bb628d3ea0e5b8d2d14d2b02782876bed2a628e",
        "sigma_entrance/byte-baddie-atlas.bin": "451db999d9c8ac864f080b40abb07c6ed92ac374cd6416368efa65057d659bac",
        "sigma_entrance/cool-atlas.bin": "8f78d935f210229c4733dafd4183118aa073176c3fe989d5fdfc7b7e130e438a",
        "sigma_entrance/pixel-vixen-atlas.bin": "2f6fe04e3e93d7dbf3fd726c80e5ed0e1181abc5f0a1f89e69744ebdee1b3467",
        "sigma_hd/alpha-chad-anticipation.bin": "6f31611a9fd458744e174653cc6acc10d9699dd6dda7b943ef1bee1354e78f3b",
        "sigma_hd/alpha-chad-front.bin": "37c51f3ea5e84ca46d519d548bfcac59a2c71ac9d534db00732d13d3a79abb42",
        "sigma_hd/alpha-chad-idle.bin": "1b95e716a81d099e8523da02d854119f87aa93e66134db2ce217c26dbc3a8670",
        "sigma_hd/alpha-chad-recovery.bin": "d3fb9fb540c432c14e05e82285e873e287ef8500b73edd726f177a776e8ac460",
        "sigma_hd/anticipation.bin": "1018cfef9d37ef21c3b2ddd9948f6a6069a24c02f80e6e9cb2707749a160b7bd",
        "sigma_hd/block-queen-anticipation.bin": "405a35e9b710693b73c07c37610be880f556cb8c7dbd3b82674b34b8686315d6",
        "sigma_hd/block-queen-front.bin": "53e239a9479789b17d65c66c5d540faf66c9e52d08a4c1006c862a2abb38b308",
        "sigma_hd/block-queen-idle.bin": "eb2621bb4a4a4ace96b07eb3153a72e0ee2ab372806ea1120a2b2cd9e64beaca",
        "sigma_hd/block-queen-recovery.bin": "696fddd6152b2386636f73d12081472b5d6ba830758feed9b0f20883db812370",
        "sigma_hd/byte-baddie-anticipation.bin": "3a10857ea9bb82685ae571543b0408ea99fa4bd0ef8192f0c75878202e13f8d9",
        "sigma_hd/byte-baddie-front.bin": "f14f8f3b1470fce964ac3c38bb2cf07144a8ad754fe82ac0a531fdfc8ad4cdb1",
        "sigma_hd/byte-baddie-idle.bin": "ffc7755759c2354db7e596cb6a28cac3bb093f7cc82e5f8cf2b283b012cc88bc",
        "sigma_hd/byte-baddie-recovery.bin": "4d8aae1dc15060a23467b013583816dcb8260acf08ce6051feb4f8cd61b34bc5",
        "sigma_hd/cool-anticipation.bin": "caf95134a74a9c38be3ceef0ccd4097f171d86948811ccc08571560de55e1b00",
        "sigma_hd/cool-front.bin": "ec53ca0651c407ad3ae735b06881aca677406f4fb8a4bf16260a3402301e6ebc",
        "sigma_hd/cool-idle.bin": "e4f554e1fafef47e4419addab62bc04ab136680155ad058395683369954e8bb1",
        "sigma_hd/cool-recovery.bin": "d6768f6d3dd57ac17d89fb8fb1d5826b1ee10348c21b808d0e8255b46b255b28",
        "sigma_hd/front.bin": "77c8f8f4f6b61335cb61f5a57beb27c41b27e74fb8fa4dde9b9634bb91df9b88",
        "sigma_hd/idle.bin": "345ce5ff40a2f232b5aff18183afb76e8b7c3f160699b2ee31e6a021175052ad",
        "sigma_hd/pixel-vixen-anticipation.bin": "23b92fe9d12e9b151b8ee8b7976530a6d0c3339f0398da59caf99ef355560ed2",
        "sigma_hd/pixel-vixen-front.bin": "25bf0a7740c33588389a43d108dbc0a8fe9d575ad74ca12a41f20bc3964d0d51",
        "sigma_hd/pixel-vixen-idle.bin": "c9cab01fd11d3a5f9d57c85267017f87187c2cbed0c43e59e083c868fe480b27",
        "sigma_hd/pixel-vixen-recovery.bin": "fba2052947cfc994bbcd8058d302369760c3dcb0fb65fcdd4bf6c9d45213a0af",
        "sigma_hd/recovery.bin": "ed9709a7c46b41a3096cc4f35bb9855a57a7f4064abbfeedaa85a0fbf4a36a04",
    }
    if ProjectSettings.get_setting("application/run/main_scene") != ENTRY:
        quit(1)
        return
    for name in HASHES:
        if FileAccess.get_sha256("res://" + name) != HASHES[name]:
            quit(1)
            return
    var garage = load(ENTRY).instantiate()
    root.add_child(garage)
    await process_frame
    await process_frame
    var game = garage.game
    var sizes := [Vector2(1036,1192), Vector2(968,1232), Vector2(1116,1236), Vector2(1140,1180), Vector2(1152,1216), Vector2(1108,1256)]
    for slot in range(6):
        if slot:
            garage.select_identity(slot)
            garage._sync_pose()
        if not garage.active or not garage.overlay.visible or garage.poses.size() != 4 or garage.entrance_sheets != null or garage.overlay.texture.get_size() != sizes[slot]:
            quit(1)
            return
        garage.start_selected()
        game.set_process(false)
        game.map_select._select(&"msg-factory" if slot % 2 == 0 else &"ruin-alley")
        game.map_select._start_run()
        var entrance = game.hero_entrance
        if not entrance.running or garage.entrance_sheets == null or not is_same(entrance.stage.game.art.hero_sheets, garage.entrance_sheets):
            quit(1)
            return
        entrance.complete()
        game._return_to_menu()
        garage._process(0)
    print("Verified roster entrance and Garage HD")
    quit()
