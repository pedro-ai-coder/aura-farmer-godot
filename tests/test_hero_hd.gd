extends SceneTree

const IDS := ["the-sigma","cool-kid","alpha-chad","pixel-vixen","byte-baddie","block-queen"]
const ORDER := [24,25,26,27,36,37,38,39,52,53,32,33,34,35]

func _initialize() -> void:
    call_deferred("verify")

func fail(label: String) -> void:
    push_error(label)
    quit(1)

func verify() -> void:
    # Exercise the real save path only inside an explicitly seeded disposable profile.
    # Seed a fresh XDG_DATA_HOME with printf '{"runs":7}\n' at godot/app_userdata/Aura Farmer/profile_v2.json.
    if OS.get_environment("XDG_DATA_HOME").is_empty() or FileAccess.get_sha256("user://profile_v2.json") != "f8338f3ede0eebffd782fcf75e81973e6f6d06d04fb85ea388d4a171dbb37b6f":
        return fail("Expected a disposable seeded profile")
    var fallback := "--fallback" in OS.get_cmdline_user_args()
    var garage = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(garage)
    var game = garage.game
    var showcase = garage.showcase
    var original = game.art.hero_sheets
    var entrance = game.hero_entrance
    var stage = entrance.stage
    for slot in IDS.size():
        root.size = Vector2i(320,640) if slot % 2 else Vector2i(1920,1080)
        game.presentation._window_changed()
        game.profile.settings.reducedMotion = slot % 2 == 1
        garage.select_button.pressed.emit()
        garage.hero_cards[slot].pressed.emit()
        garage.select_button.pressed.emit()
        await process_frame
        var id = IDS[slot]
        if showcase.identity != id or stage.hd != null or showcase.poses.size() != (0 if fallback else 4):
            return fail("Garage selection: " + id)
        var before = [game.rng.state,game.run_id,game.run_time,game.profile.duplicate(true)]
        for index in 4:
            showcase._show_frame(index)
            if fallback:
                if showcase.overlay.texture != null or garage.hero_art.self_modulate.a != 1:
                    return fail("Original Garage fallback")
            elif showcase.overlay.texture.get_size() != garage.hero_art.texture.get_size()*4 or showcase.overlay.size != garage.hero_art.size or showcase.overlay.get_global_transform() != garage.hero_art.get_global_transform():
                return fail("Garage geometry: " + id)
        var pose: WeakRef = weakref(showcase.overlay.texture) if not fallback else null
        garage.play_button.pressed.emit()
        game.set_process(false)
        if not showcase.poses.is_empty() or (pose != null and pose.get_ref() != null):
            return fail("Garage texture retained")
        var arena := &"ruin-alley" if slot % 2 else &"msg-factory"
        game.map_select.choices[arena].pressed.emit()
        game.map_select.start.pressed.emit()
        entrance.set_process(false)
        if not entrance.running or stage.arena != arena or (stage.hd == null) != fallback:
            return fail("Entrance selection: " + id)
        var atlas: WeakRef
        if not fallback:
            var entry = stage.hd.manifest[id]
            atlas = weakref(stage.hd.texture(stage.hero_id,stage.appearance,"atlas"))
            if atlas.get_ref().get_size() != Vector2(3072,3072) or entry.world_scale*4 != original.manifest[id].world_scale or entry.foot_pivot != [384,720]:
                return fail("Entrance geometry: " + id)
            for i in ORDER.size():
                if entry.frames[ORDER[i]].cell_rect != [768*(i%4),768*floori(i/4.0),768,768]:
                    return fail("Entrance mapping: " + id)
        if game.art.hero_sheets != original or before != [game.rng.state,game.run_id,game.run_time,game.profile]:
            return fail("Simulation changed before handoff")
        entrance.skip.pressed.emit()
        if stage.hd != null or (atlas != null and atlas.get_ref() != null) or game.mode != "playing":
            return fail("Entrance handoff: " + id)
        var kit: String = game.hero.id if slot < 3 else ""
        if game.weapon_presentation.original_kit != kit or game.weapon_presentation.sigma_feed != (slot == 0):
            return fail("Weapon presentation after handoff: " + id)
        if (game.signature != null) != (slot in [1,2]):
            return fail("Flex presentation after handoff: " + id)
        if slot == 1:
            # Controlled first beat after ordinary Garage, map and Skip.
            game.aura = 100
            game._use_flex()
            game.flex_age = 0.35
            game._step_signature_flex()
            if game.signature.strike.get("index", -1) != 0 or game.signature.KEYS[0] != "Q":
                return fail("CTRL Chaos opening beat")
            print("PASS CTRL Chaos first beat after ordinary Skip")
        game._return_to_menu()
        garage._process(0)
        print("PASS ",id," ",arena," fallback=",fallback)
    quit()
