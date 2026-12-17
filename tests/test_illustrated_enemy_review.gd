extends SceneTree

const Art = preload("res://scripts/review/illustrated_enemy_art.gd")
const Rules = preload("res://scripts/solo_enemy_rules.gd")
var failures: Array[String] = []
var capture_dir := ""

func _initialize() -> void:
    call_deferred("_verify")

func _check(value: bool, message: String) -> void:
    if not value:
        failures.append(message)

func _click(button: Button) -> void:
    var center := button.get_global_rect().get_center()
    for pressed in [true, false]:
        var event := InputEventMouseButton.new()
        event.position = center
        event.global_position = center
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = pressed
        Input.parse_input_event(event)
        Input.flush_buffered_events()
        await process_frame

func _capture(name: String) -> void:
    if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
        return
    await RenderingServer.frame_post_draw
    _check(root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png")) == OK, "Save " + name)

func _capture_poses(gallery: Control, runtime_id: String) -> void:
    if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
        return
    var review_x := gallery.size.x * (0.25 if not runtime_id.is_empty() else 0.5)
    var foot_y := gallery.size.y * 0.74
    var count: int = 20 if gallery.clips.has("Berserk") else 16
    for zoomed in [false, true]:
        gallery.large.button_pressed = zoomed
        var cell := Vector2i(344, 334) if zoomed else Vector2i(128, 112)
        var start := Vector2i(int(review_x) - cell.x / 2, int(foot_y) - cell.y + 8)
        var sheet := Image.create_empty(cell.x * 4, cell.y * (count / 4), false, Image.FORMAT_RGBA8)
        for clip_index in range(gallery.clips.size()):
            gallery.motion.select(clip_index)
            var clip: Array = gallery.clips.values()[clip_index]
            var rate: float = gallery.candidate.preview_rate(gallery.subject.get_item_metadata(gallery.subject.selected), clip_index)
            for pose in range(clip.size()):
                gallery.current_clock = (pose + 0.15) / rate
                await process_frame
                await RenderingServer.frame_post_draw
                var frame: int = clip[pose]
                _check(gallery.preview_frame == frame, "Native gallery paints exact cel %d" % frame)
                var viewport := root.get_texture().get_image()
                viewport.convert(Image.FORMAT_RGBA8)
                sheet.blit_rect(viewport, Rect2i(start, cell), Vector2i(frame % 4, frame / 4) * cell)
        gallery.large.button_pressed = true
        var id: String = gallery.subject.get_item_metadata(gallery.subject.selected)
        var scale := "enlarged" if zoomed else "game-scale"
        _check(sheet.save_png(capture_dir.path_join("poses-%s-%s.png" % [id, scale])) == OK, "Save both native evidence scales")

func _verify() -> void:
    if DisplayServer.get_name() == "headless":
        push_error("Enemy review fixture requires a native viewport for pointer and render checks")
        quit(2)
        return
    var profile_path := ProjectSettings.globalize_path("user://profile_v2.json")
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture="):
            capture_dir = arg.trim_prefix("--capture=")
    if not capture_dir.is_empty() and ProjectSettings.localize_path(capture_dir).begins_with("res://build/"):
        var marker := FileAccess.open(capture_dir.path_join(".gdignore"), FileAccess.WRITE)
        if marker == null:
            push_error("Could not exclude local capture directory from Godot imports")
            quit(2)
            return
        marker.close()
    var packed := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
    var garage = packed.instantiate()
    root.add_child(garage)
    await process_frame
    await process_frame
    var game = garage.game
    var stock_seed: int = game.rng.state
    _check(garage.active and game.mode == "menu", "Actual game starts in Garage")
    var art: RefCounted = game.art.illustrated_enemies
    if art == null:
        push_error("Start fixture with --illustrated-enemies")
        quit(1)
        return
    var required := Rules.DATA.keys()
    required.erase("terminal")
    _check(art.runtime_ids.size() == required.size() and art.runtime_ids.has_all(required),
        "All sixteen canonical combat IDs have exactly one illustrated binding")
    for id: String in art.subjects:
        var row: Dictionary = art.subjects[id]
        _check(FileAccess.get_sha256(Art.ROOT + id + ".png") == row.sha256, id + " exact atlas SHA")
        _check(row.textures.size() == (20 if row.get("tyrant", false) else 16), id + " has all authored poses")
    await _click(garage.select_button)
    await _click(garage.hero_cards[0])
    await _capture("01-garage")
    await _click(garage.play_button)
    var maps = game.map_select
    _check(game.mode == "maps" and stock_seed == game.rng.state, "Garage selection reaches real map picker without RNG drift")
    await _click(maps.enemy_atlas_button)
    var gallery = maps.enemy_gallery
    _check(gallery.visible and gallery.subject.item_count == art.subjects.size(), "Gallery contains all candidate subjects")
    var selectors: Array = [gallery.subject, gallery.motion, gallery.facing, gallery.large, gallery.back,
        gallery.encounter, gallery.full_build, gallery.fight]
    for i in range(selectors.size()):
        for j in range(i):
            _check(not selectors[i].get_global_rect().intersects(selectors[j].get_global_rect()), "Gallery selector hitboxes stay separate")
    for i in range(gallery.subject.item_count):
        gallery.subject.select(i)
        gallery.subject.item_selected.emit(i)
        var id: String = gallery.subject.get_item_metadata(i)
        var runtime_id := str(art.subjects[id].get("runtime_id", ""))
        _check(gallery.fight.disabled == runtime_id.is_empty(), "Individual QA permission for " + id)
        for clip_index in range(gallery.clips.size()):
            gallery.motion.select(clip_index)
            gallery.current_clock = 0.1
            await process_frame
            if DisplayServer.get_name() != "headless":
                await RenderingServer.frame_post_draw
                _check(gallery.preview_frame in gallery.clips.values()[clip_index], "Gallery rendered the selected clip")
        await _capture_poses(gallery, runtime_id)
        gallery.motion.select(2)
        await _capture("02-gallery-" + str(gallery.subject.get_item_metadata(i)))
    await _click(gallery.back)
    await _click(maps.choices[game.SoloMaps.RUIN_ALLEY])
    await _click(maps.start)
    _check(game.mode == "entrance", "Normal entry retains the approved cinematic")
    game.hero_entrance.skip.pressed.emit()
    _check(game.mode == "playing" and not game.illustrated_enemy_qa and game.enemies.is_empty(), "Ordinary entry uses normal timed spawns")
    var saved_hash := FileAccess.get_sha256(profile_path) if FileAccess.file_exists(profile_path) else ""
    game._return_to_menu()
    await process_frame
    await process_frame
    await _click(garage.play_button)
    await _click(maps.choices[game.SoloMaps.RUIN_ALLEY])
    await _click(maps.enemy_qa_button)
    var kinds: Array = game.enemies.map(func(enemy: Dictionary): return enemy.kind)
    _check(game.mode == "playing" and game.illustrated_enemy_qa and kinds == ["reply-goblin", "ratio-ram", "ping-sniper"], "QA button starts three existing opponents immediately")
    _check(game.no_u_qa_label.visible, "Synthetic encounter has visible QA marking")
    var event := InputEventKey.new()
    event.keycode = KEY_F8
    event.pressed = true
    var before: int = game.rng.state
    game.set_process(false)
    Input.parse_input_event(event)
    Input.flush_buffered_events()
    _check(art.stock and before == game.rng.state, "Stock comparison does not consume simulation RNG")
    game.queue_redraw()
    await _capture("03-stock-combat")
    Input.parse_input_event(event.duplicate())
    Input.flush_buffered_events()
    _check(not art.stock, "Comparison returns to candidate sprites")
    game.queue_redraw()
    await _capture("03b-candidate-matched")
    game.set_process(true)
    var deadline: float = game.run_time + 2.45
    while game.run_time < deadline and game.mode == "playing":
        await process_frame
    await _capture("04-candidate-combat")
    _check(game.run_time > 2.0, "Combat advances during the native review")
    _check(game.enemies.all(func(enemy: Dictionary): return enemy.kind in kinds), "Ambient waves never enter QA")
    for id: String in art.runtime_ids:
        await _open_qa_gallery(garage)
        _choose_subject(gallery, art.runtime_ids[id])
        await _click(gallery.fight)
        _check(game.mode == "playing" and game.enemies.size() == 1 and game.enemies[0].kind == id, "Individual real combat for " + id)

    await _open_qa_gallery(garage)
    gallery.encounter.select(1)
    gallery.encounter.item_selected.emit(1)
    await _capture("05-gallery-group")
    await _click(gallery.fight)
    var group: Array = game.enemies.map(func(enemy: Dictionary): return enemy.kind)
    _check(game.map_id == game.SoloMaps.MSG_FACTORY and group == art.runtime_ids.keys(), "Mapped group plays in selected factory map")
    await _capture("06-group-combat")
    game.set_process(false)
    game.start_run(game.hero_index)
    _check(game.enemies.map(func(enemy: Dictionary): return enemy.kind) == group, "Retry preserves the chosen encounter roster")
    game.run_time = 2.0
    game._step_enemies(1.0 / 60.0)
    var caster: Dictionary = game.enemies.filter(func(enemy: Dictionary): return enemy.kind == "doomscroller")[0]
    var support: Dictionary = game.enemies.filter(func(enemy: Dictionary): return enemy.kind == "hype-bot")[0]
    _check(Art.frame_index(caster, 2.0, -1.0, false) == 6 and Art.frame_index(caster, 3.0, -1.0, false) == 8,
        "Doomscroller anticipation and release follow the real hazard clock")
    _check(Art.frame_index(caster, 3.75, -1.0, true) < 6 and game.hazard_zones.any(func(hazard: Dictionary):
        return hazard.source == caster and hazard.end == 6.0), "Doomscroller recovers while its three-second hazard persists")
    _check(Art.frame_index(support, 2.0, -1.0, false) == 8 and game.enemies.any(func(enemy: Dictionary):
        return enemy.shield_until == 6.0), "Hype Bot pulse cel begins on the original shield grant tick")
    var puffer: Dictionary = game.enemies.filter(func(enemy: Dictionary): return enemy.kind == "copium-puffer")[0]
    game._hit_enemy(puffer, 100000.0)
    _check(game.hazard_zones.any(func(hazard: Dictionary): return hazard.source == puffer and hazard.at == 3.0)
        and game.defeated_visuals.any(func(enemy: Dictionary): return enemy.kind == "copium-puffer"), "Puffer has illustrated defeat and original death hazard")
    game.set_process(true)
    await _open_qa_gallery(garage)
    gallery.encounter.select(6)
    gallery.encounter.item_selected.emit(6)
    gallery.full_build.button_pressed = true
    await _click(gallery.fight)
    _check(game.illustrated_enemy_wave == 5 and game.wave == 5 and game.event_index == 3 and game.run_time >= 480.0,
        "Wave fixture starts at the approved boundary and skips earlier timed events")
    _check(game.weapons.size() == 3 and game.passives.size() == 5, "Full build goes through the legal equipment path")
    _check(game.combat_audio.current_wave == 5, "Wave fixture starts its ordinary soundtrack")
    game.start_run(game.hero_index)
    _check(game.wave == 5 and game.weapons.size() == 3, "Retry restores the selected wave and build")
    _check((FileAccess.get_sha256(profile_path) if FileAccess.file_exists(profile_path) else "") == saved_hash, "Synthetic encounters leave profile bytes intact")
    var e := {"attack_pose": {"start": 2.0, "impact": 2.4, "end": 2.8}}
    for sample: Array in [[2.10, 6], [2.28, 7], [2.43, 8], [2.54, 9], [2.63, 10], [2.75, 11]]:
        _check(Art.frame_index(e, sample[0], -1, false) == sample[1], "Existing event timing selects cel %s" % sample[1])
    _check(Art.frame_index({"kind": "boss"}, 720.0, -1.0, true, true) == 18
        and Art.frame_index({"kind": "boss"}, 720.6, -1.0, false, true) == 19,
        "Berserk cels follow the canonical boss clock and Reduced Motion")
    garage.queue_free()
    await process_frame
    for message in failures:
        push_error(message)
    if failures.is_empty():
        print("PASS: Gallery clips, stock toggle, %d individual encounters, mapped group, isolated retry, special cues and profile byte parity" % art.runtime_ids.size())
    quit(1 if not failures.is_empty() else 0)

func _open_qa_gallery(garage: Node) -> void:
    garage.game._return_to_menu()
    await process_frame
    await process_frame
    await _click(garage.play_button)
    var maps = garage.game.map_select
    await _click(maps.choices[garage.game.SoloMaps.MSG_FACTORY])
    await _click(maps.enemy_atlas_button)

func _choose_subject(gallery: Control, id: String) -> void:
    for i in range(gallery.subject.item_count):
        if gallery.subject.get_item_metadata(i) == id:
            gallery.subject.select(i)
            gallery.subject.item_selected.emit(i)
            return
