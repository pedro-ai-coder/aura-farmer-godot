extends "res://scripts/full_hero_atlases.gd"
## Approved presentation set. Keep combat's atlas cache and frame table untouched.
const HD_ROOT := "res://assets/production/heroes/hd-v1/"
const ORDER := [24,25,26,27,36,37,38,39,52,53,32,33,34,35]

static func load_art(identity: String, names: Array, extent: Vector2i) -> Array[ImageTexture]:
    var result: Array[ImageTexture] = []
    var file := HD_ROOT + "manifest.json"
    if not FileAccess.file_exists(file):
        return result
    var roster = JSON.parse_string(FileAccess.get_file_as_string(file))
    if not roster is Dictionary or not roster.has(identity):
        return result
    for key in names:
        var source := HD_ROOT + identity + "-" + str(key) + ".bin"
        var image := Image.new()
        if not FileAccess.file_exists(source) or FileAccess.get_sha256(source) != roster[identity].hashes[key] \
                or image.load_png_from_buffer(FileAccess.get_file_as_bytes(source)) != OK or image.get_size() != extent:
            result.clear()
            break
        result.append(ImageTexture.create_from_image(image))
    return result

func prepare_hd(hero: String, appearance: String) -> bool:
    var identity := slug(hero, appearance)
    var sheet := load_art(identity, ["atlas"], Vector2i(3072, 3072))
    if sheet.is_empty():
        return false
    var entry: Dictionary = manifest[identity]
    entry.foot_pivot = [384, 720]
    entry.world_scale /= 4.0
    for slot in ORDER.size():
        entry.frames[ORDER[slot]].cell_rect = [slot % 4 * 768, floori(slot / 4.0) * 768, 768, 768]
    cache[path(hero, appearance, "atlas")] = sheet[0]
    return true
