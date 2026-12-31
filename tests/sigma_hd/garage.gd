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

const COOL := {"idle": "e4f554e1fafef47e4419addab62bc04ab136680155ad058395683369954e8bb1", "front": "ec53ca0651c407ad3ae735b06881aca677406f4fb8a4bf16260a3402301e6ebc", "anticipation": "caf95134a74a9c38be3ceef0ccd4097f171d86948811ccc08571560de55e1b00", "recovery": "d6768f6d3dd57ac17d89fb8fb1d5826b1ee10348c21b808d0e8255b46b255b28"}
var loaded := ""

func _load_poses() -> void:
    loaded = showcase.identity
    poses.clear()
    var cool := loaded == "cool-kid"
    var extent := Vector2i(968, 1232) if cool else Vector2i(1036, 1192)
    if not cool and loaded != "the-sigma":
        return
    for pose in ["idle", "anticipation", "recovery", "front"]:
        var image := Image.new()
        var path := "res://tests/sigma_hd/%s.bin" % (("cool-" if cool else "") + pose)
        if not FileAccess.file_exists(path) or (cool and FileAccess.get_sha256(path) != COOL[pose]) or image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK or image.get_size() != extent:
            poses.clear()
            break
        poses.append(ImageTexture.create_from_image(image))

func _ready() -> void:
    super()
    overlay = _image(hero_art)
    # Keep zero anchors: full-rect offsets can retain fractional entry rounding.
    hero_art.resized.connect(_fit_overlay)
    ui.add_child(compare)
    compare.position = Vector2(8, 4)
    compare.focus_mode = Control.FOCUS_NONE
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
    if loaded != showcase.identity:
        _load_poses()
        compare.disabled = poses.is_empty()
    _fit_overlay()
    var index: int = showcase.current_frame
    compare.visible = loaded in ["the-sigma", "cool-kid"] and not selection_open
    var hd: bool = loaded in ["the-sigma", "cool-kid"] and use_hd and index >= 0 and index < poses.size()
    compare.text = "B · HD" if hd else "A · Original"
    overlay.texture = poses[index] if hd else null
    overlay.visible = hd
    hero_art.self_modulate.a = 0.0 if hd else 1.0
