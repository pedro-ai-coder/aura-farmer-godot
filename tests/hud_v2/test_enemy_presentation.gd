extends SceneTree

const Art = preload("res://scripts/review/illustrated_enemy_art.gd")
const Bosses := {
    "reply-guy": ["ragecast", "Reply Guy"],
    "mod-supremo": ["null-king", "Mod Supremo"],
    "ohio-express": ["hatemonger", "Ohio Express"],
    "doomscroll-prime": ["the-last-word", "Doomscroll Prime"],
    "boss": ["the-overfeed", "Big Hater"],
}
const Regular := {
    "npc": ["scrollbound", "Phone Guy"],
    "hater": ["ragebaiter", "Hater"],
    "reply-goblin": ["reply-goblin", "Reply Goblin"],
    "beta": ["beta-bot", "Beta Bot"],
    "ratio-ram": ["ratio-ram", "Ratio Ram"],
    "doomscroller": ["doomscroller", "Doomscroller"],
    "hype-bot": ["hype-bot", "Hype Bot"],
    "fanum-leech": ["clout-leech", "Fanum Leech"],
    "ping-sniper": ["ping-sniper", "Ping Sniper"],
    "copium-puffer": ["copium-puffer", "Copium Puffer"],
    "comment-mod": ["threadkeeper", "Comment Mod"],
}

class FixtureRun extends "res://scripts/solo_run.gd":
    func _load_profile() -> void:
        profile = ProfileStoreScript.defaults()

    func _save_profile() -> void:
        pass

var failures: Array[String] = []
var evidence_dir := ""

func _initialize() -> void:
    call_deferred("_verify")

func _check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)

func _capture(name: String) -> void:
    if evidence_dir.is_empty() or DisplayServer.get_name() == "headless":
        return
    await RenderingServer.frame_post_draw
    _check(root.get_texture().get_image().save_png(evidence_dir.path_join(name + ".png")) == OK, "Save " + name)

func _verify() -> void:
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--evidence-dir="):
            evidence_dir = argument.trim_prefix("--evidence-dir=")
    var game := FixtureRun.new()
    root.add_child(game)
    game.set_process(false)
    var candidate = game.art.illustrated_enemies
    if candidate == null:
        push_error("The approved roster must load without review flags")
        quit(2)
        return
    var maps = game.map_select
    var gallery = maps.enemy_gallery
    var review := OS.get_cmdline_user_args().has("--illustrated-enemies")
    _check(game.enemy_art_review == review, "Review controls require explicit opt-in")
    if review:
        _check(gallery != null and maps.enemy_lab_button != null and gallery.get_index() > maps.enemy_lab_button.get_index(),
            "Gallery controls render above the map picker Lab button")
    else:
        _check(gallery == null and maps.enemy_lab_button == null and maps.enemy_qa_button == null and maps.enemy_atlas_button == null,
            "Ordinary map picker has no enemy diagnostics")
        _check(game.no_u_qa_label == null and game.enemy_v2_script == null, "No diagnostic HUD or historical Lab")
        game.open_map_select(0)
        game.start_selected_map(game.SoloMaps.RUIN_ALLEY, false, false, 0, -1, 0, false, PackedStringArray(["reply-guy"]))
        _check(game.mode == "maps" and not game.illustrated_enemy_qa, "Single-enemy fixture requires opt-in")
        game.start_selected_map(game.SoloMaps.RUIN_ALLEY, false, false, 0, -1, 0, false, PackedStringArray(), false, 5, true)
        _check(game.mode == "maps" and not game.illustrated_enemy_qa, "Wave and full-build fixtures require opt-in")
        game.close_map_select()
    var roster := Regular.merged(Bosses)
    _check(candidate.runtime_ids.size() == roster.size(), "Sixteen exact runtime IDs")
    for id: String in roster:
        var binding: Array = roster[id]
        var row: Dictionary = candidate.subjects.get(binding[0], {})
        _check(candidate.runtime_ids.get(id) == binding[0] and row.get("runtime_id") == id, id + " exact Package 003 subject")
        _check(game.SoloEnemyRulesScript.DATA[id].name == binding[1], id + " approved GDD name")
        _check(row.get("sha256") == FileAccess.get_sha256(Art.ROOT + binding[0] + ".png"), id + " exact atlas SHA")
        _check(row.get("textures", []).size() == (20 if Bosses.has(id) else 16), id + " complete atlas frames")
        if gallery != null:
            for index in gallery.subject.item_count:
                if gallery.subject.get_item_metadata(index) == binding[0]:
                    _check(gallery.subject.get_item_text(index) == binding[1], id + " canonical gallery encounter label")
    _check(candidate.active_subject("terminal").is_empty(), "Silence Terminal remains a separate objective")

    var skin = game.clean_cut_skin
    var hud = skin.gameplay_hud
    skin.set_process(false)
    root.size = Vector2i(1280, 720)
    game.presentation._window_changed(true)
    game.profile.settings.reducedMotion = true
    for id: String in Bosses:
        game.start_run(0)
        game._spawn_enemy(id, {"pos": game.player_pos + Vector2(200, 30), "telegraph": true})
        var enemy: Dictionary = game.enemies.back()
        var binding: Array = Bosses[id]
        var idle: Texture2D = candidate.subjects[binding[0]].textures[0]
        skin.refresh()
        _check(hud.boss_portrait.visible and hud.boss_portrait.texture == idle, id + " illustrated portrait on first telegraph")
        _check(skin.boss_text.text == binding[1].to_upper(), id + " canonical HUD name")
        game.run_time = 3.0
        enemy.hp -= 1
        skin.refresh()
        _check(hud.boss_portrait.texture == idle, id + " illustrated portrait through active combat")
        _check(hud.boss_hp.text == "%d / %d HP" % [enemy.hp, enemy.max], id + " reports live HP and max HP")
        game.queue_redraw()
        await _capture(id)

        var overlay = hud.threat_overlay
        var original_position: Vector2 = enemy.pos
        var transform: Transform2D = skin.get_global_transform_with_canvas().affine_inverse() * game.get_global_transform_with_canvas()
        var bounds: Rect2 = overlay.enemy_bounds(enemy, transform)
        var offscreen := Vector2(-bounds.size.x - 64.0, skin.view.y * 0.43)
        enemy.pos = transform.affine_inverse() * (transform * original_position + offscreen - bounds.position)
        overlay.reset()
        overlay.sample_at(10000)
        overlay.sample_at(11000)
        _check(overlay.cue.visible and overlay.cue.text == binding[1].to_upper(), id + " canonical off-screen cue")
        game.queue_redraw()
        await _capture(id + "-edge")
        var illustrated_bounds: Rect2 = overlay.enemy_bounds(enemy, Transform2D.IDENTITY)
        var compare := InputEventKey.new()
        compare.keycode = KEY_F8
        compare.pressed = true
        game._unhandled_key_input(compare)
        _check(candidate.stock == review, id + " F8 is available only in the review")
        if review:
            game._unhandled_key_input(compare)
        _check(not candidate.stock, id + " approved art remains active")
        candidate.stock = true
        skin.refresh()
        _check(hud.boss_portrait.texture == game.art.enemy_frame(id, 0), id + " stock comparison updates within the frame")
        _check(illustrated_bounds != overlay.enemy_bounds(enemy, Transform2D.IDENTITY), id + " tracking bounds follow illustrated silhouette")
        candidate.stock = false
        skin.refresh()
        _check(hud.boss_portrait.texture == idle, id + " return from stock without waiting for gameplay")
        enemy.pos = original_position
        overlay.reset()
        game.queue_redraw()

        if id == "boss":
            game.run_time = game.SoloClock.BERSERK_AT
            skin.refresh()
            _check(hud.boss_portrait.texture == candidate.subjects[binding[0]].textures[18], "Big Hater uses the Package 003 Berserk cel")
            _check(skin.warning.text == "FULL HATER MODE", "Berserk keeps the existing warning")
            game.queue_redraw()
            await _capture("boss-berserk")
        enemy.hp = 0
        skin.refresh()
        _check(not hud.boss_portrait.visible, id + " portrait hides at defeat")

    if review:
        _verify_labs(game, skin, hud, candidate)
    for failure: String in failures:
        push_error(failure)
    print("Enemy presentation (%s): %d failures across 16 bindings and 5 boss HUD lifecycles." % ["review" if review else "ordinary", failures.size()])
    quit(0 if failures.is_empty() else 1)

func _verify_labs(game, skin, hud, candidate) -> void:
    game._return_to_menu()
    game.open_map_select(0)
    game.start_selected_map(game.SoloMaps.RUIN_ALLEY, false, false, 0, -1, 0, false, PackedStringArray(["reply-guy"]))
    skin.refresh()
    game._update_text()
    _check(game.no_u_qa_label.visible and game.no_u_qa_label.position.y >= skin.shift.y + hud.boss_rect.end.y,
        "Individual lieutenant QA marker is below its visible HUD")

    game._return_to_menu()
    game.open_map_select(0)
    game.start_selected_map(game.SoloMaps.RUIN_ALLEY, false, false, 0, -1, 0, false, PackedStringArray(), true)
    _check(game.enemy_v2 != null, "Historical Enemy V2 Lab starts through the map picker")
    skin.refresh()
    _check(hud.boss_portrait.visible and hud.boss_portrait.texture == candidate.subjects["the-overfeed"].textures[0],
        "Enemy V2 Lab resolves Big Hater through the exact ordinary HUD path")
