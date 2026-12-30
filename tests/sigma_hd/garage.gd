extends "res://scripts/signal_breaker_garage.gd"

# Private Garage comparison. Original TextureRect remains the layout authority.
class PreviewRun extends "res://scripts/solo_run.gd":
    func _load_profile() -> void: profile = ProfileStoreScript.defaults()
    func _save_profile() -> void: pass

func _create_run() -> Node:
    return PreviewRun.new()

var poses: Array[ImageTexture] = []
var overlay: TextureRect
var compare := Button.new()
var use_hd := true

func _ready() -> void:
    super()
    for pose in ["idle", "anticipation", "recovery", "front"]:
        var image := Image.new()
        var path := "res://tests/sigma_hd/%s.bin" % pose
        if not FileAccess.file_exists(path) or image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK or image.get_size() != Vector2i(1036, 1192):
            poses.clear()
            break
        poses.append(ImageTexture.create_from_image(image))
    overlay = _image(hero_art)
    # Keep zero anchors: full-rect offsets can retain fractional entry rounding.
    hero_art.resized.connect(_fit_overlay)
    ui.add_child(compare)
    compare.position = Vector2(8, 4)
    compare.focus_mode = Control.FOCUS_NONE
    compare.disabled = poses.is_empty()
    compare.pressed.connect(_toggle)
    process_priority = 1 # After the unchanged Showcase frame selection.
    _sync_pose()

func _process(delta: float) -> void:
    super(delta)
    _sync_pose()

func _toggle() -> void:
    use_hd = not use_hd
    _sync_pose()

func _fit_overlay() -> void:
    overlay.size = hero_art.size

func _sync_pose() -> void:
    _fit_overlay()
    var index: int = showcase.current_frame
    compare.visible = showcase.identity == "the-sigma" and not selection_open
    var hd: bool = showcase.identity == "the-sigma" and use_hd and index >= 0 and index < poses.size()
    compare.text = "B · HD" if hd else "A · Original"
    overlay.texture = poses[index] if hd else null
    overlay.visible = hd
    hero_art.self_modulate.a = 0.0 if hd else 1.0
