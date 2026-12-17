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
    var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
    if scene == null:
        push_error("Cannot load exported Garage")
        quit(1)
        return
    var garage = scene.instantiate()
    root.add_child(garage)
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
