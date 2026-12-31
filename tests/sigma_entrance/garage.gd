extends "res://tests/sigma_hd/garage.gd"

# A private sheet instance for the entrance stage only. Inherit the original
# selector, canvas drawing, transforms and source-relative scaling.
class EntranceSheets extends "res://scripts/full_hero_atlases.gd":
    const ORDER := [24,25,26,27,36,37,38,39,52,53,32,33,34,35]

    func prepare_hd(file: String, expected: String, hero: String, appearance: String) -> bool:
        if not FileAccess.file_exists(file) or FileAccess.get_sha256(file) != expected:
            return false
        var image := Image.new()
        if image.load_png_from_buffer(FileAccess.get_file_as_bytes(file)) != OK or image.get_size() != Vector2i(3072, 3072):
            return false
        var entry: Dictionary = manifest[slug(hero, appearance)]
        entry.foot_pivot = [384, 720]
        entry.world_scale /= 4.0
        for slot in ORDER.size():
            entry.frames[ORDER[slot]].cell_rect = [slot % 4 * 768, floori(slot / 4.0) * 768, 768, 768]
        cache[path(hero, appearance, "atlas")] = ImageTexture.create_from_image(image)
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
    controls.visible = entrance.running and HD.has(EntranceSheets.slug(stage.hero_id, stage.appearance))
    if not controls.visible:
        stage.game = game
        entrance_sheets = null
        return
    controls.position = game.presentation.position + Vector2(8, 8)
    _apply_art(true)

func _apply_art(load_art := false) -> void:
    var stage = game.hero_entrance.stage
    stage.game = game
    if not hd_selected:
        entrance_sheets = null
    elif load_art and entrance_sheets == null:
        var art: Dictionary = HD[EntranceSheets.slug(stage.hero_id, stage.appearance)]
        var file := "res://tests/sigma_entrance/%satlas.bin" % art.prefix
        entrance_sheets = EntranceSheets.new()
        if not entrance_sheets.prepare_hd(file, art.hashes.atlas, stage.hero_id, stage.appearance):
            entrance_sheets = null
    var enabled := entrance_sheets != null
    if enabled:
        stage.game = {"COVERS": game.COVERS, "art": {"hero_sheets": entrance_sheets}}
    switch_art.disabled = hd_selected and entrance_sheets == null
    switch_art.text = "B · HD" if enabled else "A · Original"
    stage.queue_redraw()

func _switch_art() -> void:
    hd_selected = not hd_selected
    _apply_art(true)

func _replay() -> void:
    var entrance = game.hero_entrance
    if entrance.running and controls.visible:
        entrance.cue.stop()
        entrance.begin(game.HEROES[game.hero_index], game.hero_appearance, entrance.stage.arena, entrance.spawn)
