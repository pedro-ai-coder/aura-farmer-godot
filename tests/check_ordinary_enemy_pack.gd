extends SceneTree

## Run outside the exported project with --main-pack so all res:// reads hit the release PCK.
const ROOT := "res://assets/art-candidates/enemies/illustrated-v1/"
const QA_SCRIPTS := ["enemy_v2", "illustrated_enemy_gallery"]

class ReleaseProbe extends RefCounted:
    var failures: Array[String] = []

    func check(ok: bool, message: String) -> void:
        if not ok:
            failures.append(message)

func _initialize() -> void:
    call_deferred("_verify")

func _verify() -> void:
    var probe := ReleaseProbe.new()
    probe.check(not OS.has_feature("enemy_art_review"), "Review feature in ordinary export")
    probe.check(not DirAccess.dir_exists_absolute("res://qa"), "Lab files in ordinary export")
    probe.check(not DirAccess.dir_exists_absolute("res://tests"), "Test fixtures in ordinary export")
    for script: String in QA_SCRIPTS:
        var path := "res://scripts/review/" + script + ".gd"
        probe.check(not ResourceLoader.exists(path) and not FileAccess.file_exists(path + ".remap")
            and not FileAccess.file_exists(path + "c"), "Review script in ordinary export: " + script)
    if not FileAccess.file_exists(ROOT + "manifest.json"):
        push_error("Missing illustrated enemy manifest in ordinary export")
        quit(1)
        return
    var entry: String = ProjectSettings.get_setting("application/run/main_scene")
    var remix := OS.get_environment("VERCEL_GIT_COMMIT_REF") == "experiment/signature-remix"
    if remix or entry == "res://scenes/remix.tscn":
        if not remix or OS.get_environment("VERCEL_ENV") != "preview" or entry != "res://scenes/remix.tscn":
            push_error("Remix requires the dedicated Preview branch and entry")
            quit(1)
            return
    var scene := load(entry) as PackedScene
    if scene == null:
        push_error("Cannot load exported Garage")
        quit(1)
        return
    var garage = scene.instantiate()
    root.add_child(garage)
    if remix:
        var menu = garage
        probe.check(menu.buttons.size() == 3 and menu.garage == null, "Missing mode picker")
        for index in [1, 2, 0]:
            var button: Button = menu.buttons[index]
            var title: String = ["Classic Run", "Remix Run", "Combat Lab"][index]
            probe.check(button.is_visible_in_tree() and button.text.get_slice("\n", 0) == title, title)
            button.pressed.emit()
            if index == 2:
                probe.check(menu.lab.is_visible_in_tree() and menu.garage == null, "Lab setup bypassed")
                menu.launch_lab()
            garage = menu.garage
            var run = garage.game
            var script := "session" if index == 0 else "run"
            probe.check(garage.active and garage.rules == index and run.mode == "menu"
                and run.get_script() == load("res://scripts/remix/"+script+".gd"), title+" route")
            if index != 0:
                probe.check(run.lab.is_empty() == (index == 1) and run.recorder != null, title+" isolation")
                probe.check(not run.enemy_art_review and run.map_select.enemy_gallery == null
                    and run.map_select.enemy_lab_button == null, title+" enemy diagnostics")
                menu.reset()
                await process_frame
            print("Checked route ", title)
        # Continue all original Garage and asset checks on the Classic route.
    var game = garage.game
    game.set_process(false)
    probe.check(garage.active and game.mode == "menu", "Export did not start at the Garage")
    probe.check(not game.enemy_art_review and game.map_select.enemy_gallery == null
        and game.map_select.enemy_lab_button == null and game.no_u_qa_label == null, "QA controls in ordinary Garage")
    var art = game.art.illustrated_enemies
    var subjects: Dictionary = art.subjects
    var expected: Array = game.SoloEnemyRulesScript.DATA.keys()
    expected.erase("terminal")
    probe.check(subjects.size() == 16 and art.runtime_ids.size() == 16 and art.runtime_ids.has_all(expected),
        "Missing ordinary runtime ID or atlas")
    var frames := 0
    for id: String in subjects:
        var row: Dictionary = subjects[id]
        var count: int = row.textures.size()
        probe.check(count == (20 if row.get("tyrant", false) else 16), id + " frame inventory")
        for frame: AtlasTexture in row.textures:
            probe.check(frame.atlas != null and frame.get_size().x > 0 and frame.get_size().y > 0, id + " invalid texture")
        frames += count
    probe.check(frames == 276, "Incomplete illustrated roster in PCK")
    for failure: String in probe.failures:
        push_error(failure)
    print("Ordinary pack: %d enemies, %d frames, %d failures." % [subjects.size(), frames, probe.failures.size()])
    quit(0 if probe.failures.is_empty() else 1)
