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

const HD := {
    "the-sigma": {"prefix": "", "extent": [1036, 1192], "hashes": {"idle": "345ce5ff40a2f232b5aff18183afb76e8b7c3f160699b2ee31e6a021175052ad", "anticipation": "1018cfef9d37ef21c3b2ddd9948f6a6069a24c02f80e6e9cb2707749a160b7bd", "recovery": "ed9709a7c46b41a3096cc4f35bb9855a57a7f4064abbfeedaa85a0fbf4a36a04", "front": "77c8f8f4f6b61335cb61f5a57beb27c41b27e74fb8fa4dde9b9634bb91df9b88", "atlas": "add10d2672678568d32ceedbfd01e60eb2ce9175bf667c7aef8bae32033f51cd"}},
    "cool-kid": {"prefix": "cool-", "extent": [968, 1232], "hashes": {"idle": "e4f554e1fafef47e4419addab62bc04ab136680155ad058395683369954e8bb1", "anticipation": "caf95134a74a9c38be3ceef0ccd4097f171d86948811ccc08571560de55e1b00", "recovery": "d6768f6d3dd57ac17d89fb8fb1d5826b1ee10348c21b808d0e8255b46b255b28", "front": "ec53ca0651c407ad3ae735b06881aca677406f4fb8a4bf16260a3402301e6ebc", "atlas": "8f78d935f210229c4733dafd4183118aa073176c3fe989d5fdfc7b7e130e438a"}},
    "alpha-chad": {"prefix": "alpha-chad-", "extent": [1116, 1236], "hashes": {"idle": "1b95e716a81d099e8523da02d854119f87aa93e66134db2ce217c26dbc3a8670", "anticipation": "6f31611a9fd458744e174653cc6acc10d9699dd6dda7b943ef1bee1354e78f3b", "recovery": "d3fb9fb540c432c14e05e82285e873e287ef8500b73edd726f177a776e8ac460", "front": "37c51f3ea5e84ca46d519d548bfcac59a2c71ac9d534db00732d13d3a79abb42", "atlas": "7e83f426d823e4570c8bd8a06b0f706f90695b647220e514a4ac745516cb0320"}},
    "pixel-vixen": {"prefix": "pixel-vixen-", "extent": [1140, 1180], "hashes": {"idle": "c9cab01fd11d3a5f9d57c85267017f87187c2cbed0c43e59e083c868fe480b27", "anticipation": "23b92fe9d12e9b151b8ee8b7976530a6d0c3339f0398da59caf99ef355560ed2", "recovery": "fba2052947cfc994bbcd8058d302369760c3dcb0fb65fcdd4bf6c9d45213a0af", "front": "25bf0a7740c33588389a43d108dbc0a8fe9d575ad74ca12a41f20bc3964d0d51", "atlas": "2f6fe04e3e93d7dbf3fd726c80e5ed0e1181abc5f0a1f89e69744ebdee1b3467"}},
    "byte-baddie": {"prefix": "byte-baddie-", "extent": [1152, 1216], "hashes": {"idle": "ffc7755759c2354db7e596cb6a28cac3bb093f7cc82e5f8cf2b283b012cc88bc", "anticipation": "3a10857ea9bb82685ae571543b0408ea99fa4bd0ef8192f0c75878202e13f8d9", "recovery": "4d8aae1dc15060a23467b013583816dcb8260acf08ce6051feb4f8cd61b34bc5", "front": "f14f8f3b1470fce964ac3c38bb2cf07144a8ad754fe82ac0a531fdfc8ad4cdb1", "atlas": "451db999d9c8ac864f080b40abb07c6ed92ac374cd6416368efa65057d659bac"}},
    "block-queen": {"prefix": "block-queen-", "extent": [1108, 1256], "hashes": {"idle": "eb2621bb4a4a4ace96b07eb3153a72e0ee2ab372806ea1120a2b2cd9e64beaca", "anticipation": "405a35e9b710693b73c07c37610be880f556cb8c7dbd3b82674b34b8686315d6", "recovery": "696fddd6152b2386636f73d12081472b5d6ba830758feed9b0f20883db812370", "front": "53e239a9479789b17d65c66c5d540faf66c9e52d08a4c1006c862a2abb38b308", "atlas": "8838b6be490ff3cd7b19ae9f3bb628d3ea0e5b8d2d14d2b02782876bed2a628e"}},
}
var loaded := ""

func _leave_garage() -> void:
    super()
    _sync_pose()

func _load_poses(identity: String) -> void:
    loaded = identity
    overlay.texture = null
    poses.clear()
    if not HD.has(identity):
        return
    var art: Dictionary = HD[identity]
    var extent := Vector2i(art.extent[0], art.extent[1])
    for pose in ["idle", "anticipation", "recovery", "front"]:
        var image := Image.new()
        var path := "res://tests/sigma_hd/%s.bin" % (art.prefix + pose)
        if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != art.hashes[pose] or image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK or image.get_size() != extent:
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
    var identity: String = showcase.identity if active and use_hd else ""
    if loaded != identity:
        _load_poses(identity)
        compare.disabled = use_hd and poses.is_empty()
    _fit_overlay()
    var index: int = showcase.current_frame
    compare.visible = HD.has(showcase.identity) and not selection_open
    var hd: bool = HD.has(showcase.identity) and use_hd and index >= 0 and index < poses.size()
    compare.text = "B · HD" if hd else "A · Original"
    overlay.texture = poses[index] if hd else null
    overlay.visible = hd
    hero_art.self_modulate.a = 0.0 if hd else 1.0
