extends "res://tests/sigma_hd/garage.gd"

# A private sheet instance for the entrance stage only. Inherit the original
# selector, canvas drawing, transforms and source-relative scaling.
class EntranceSheets extends "res://scripts/full_hero_atlases.gd":
    const ORDER := [24,25,26,27,36,37,38,39,52,53,32,33,34,35]
    const PATH := "res://tests/sigma_entrance/atlas.bin"
    const SHA := "add10d2672678568d32ceedbfd01e60eb2ce9175bf667c7aef8bae32033f51cd"

    func prepare_hd(file := PATH, hero := "sigma") -> bool:
        var expected := "c878c12e75151e28a4bbbb6f5083ab6da8fd68f14d244a423ded69a78ffa0639" if hero == "cool-kid" else SHA
        if not FileAccess.file_exists(file) or FileAccess.get_sha256(file) != expected:
            return false
        var image := Image.new()
        if image.load_png_from_buffer(FileAccess.get_file_as_bytes(file)) != OK or image.get_size() != Vector2i(3072, 3072):
            return false
        var entry: Dictionary = manifest[slug(hero, "original")]
        entry.foot_pivot = [384, 720]
        entry.world_scale /= 4.0
        for slot in ORDER.size():
            entry.frames[ORDER[slot]].cell_rect = [slot % 4 * 768, floori(slot / 4.0) * 768, 768, 768]
        cache[path(hero, "original", "atlas")] = ImageTexture.create_from_image(image)
        return true

var entrance_sheets: EntranceSheets
var controls := HBoxContainer.new()
var switch_art := Button.new()
var replay := Button.new()
var hd_selected := true

func _ready() -> void:
    super()
    var entrance = game.hero_entrance
    entrance.add_child(controls)
    for button in [switch_art, replay]:
        button.focus_mode = Control.FOCUS_NONE
        button.custom_minimum_size.y = 48
        controls.add_child(button)
    replay.text = "Replay"
    replay.pressed.connect(_replay)
    switch_art.pressed.connect(_switch_art)
    entrance.visibility_changed.connect(_entry_changed)

func _entry_changed() -> void:
    var entrance = game.hero_entrance
    var stage = entrance.stage
    controls.visible = entrance.running and stage.hero_id in ["sigma", "cool-kid"] and stage.appearance == "original"
    if not controls.visible:
        stage.game = game
        entrance_sheets = null
        return
    controls.position = game.presentation.position + Vector2(8, 8)
    entrance_sheets = EntranceSheets.new()
    var file := "res://tests/sigma_entrance/cool-atlas.bin" if stage.hero_id == "cool-kid" else EntranceSheets.PATH
    if not entrance_sheets.prepare_hd(file, stage.hero_id):
        entrance_sheets = null
    _apply_art()

func _apply_art() -> void:
    var stage = game.hero_entrance.stage
    var enabled := hd_selected and entrance_sheets != null
    stage.game = game
    if enabled:
        stage.game = {"COVERS": game.COVERS, "art": {"hero_sheets": entrance_sheets}}
    switch_art.disabled = entrance_sheets == null
    switch_art.text = "B · HD" if enabled else "A · Original"
    stage.queue_redraw()

func _switch_art() -> void:
    hd_selected = not hd_selected
    _apply_art()

func _replay() -> void:
    var entrance = game.hero_entrance
    if entrance.running and controls.visible:
        entrance.cue.stop()
        entrance.begin(game.HEROES[game.hero_index], game.hero_appearance, entrance.stage.arena, entrance.spawn)
