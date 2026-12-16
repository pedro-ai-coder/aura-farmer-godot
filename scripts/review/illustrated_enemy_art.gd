extends RefCounted

## The native review only consumes clocks and poses already emitted by the run.
const ROOT := "res://assets/art-candidates/enemies/illustrated-v1/"
const FLAG := "--illustrated-enemies"
const Clock = preload("res://scripts/solo_clock.gd")
const Rules = preload("res://scripts/solo_enemy_rules.gd")
const CLIPS := {
    "Idle": [0, 1],
    "Locomotion": [2, 3, 4, 5],
    "Anticipation": [6, 7],
    "Attack": [8, 9],
    "Recovery": [10, 11],
    "Hit / stagger": [12, 13],
    "Defeat": [14, 15],
}
const TYRANT_CLIPS := {"Entrance": [16, 17], "Berserk": [18, 19]}
const RHYTHM := {
    "scrollbound": {"stride": 0.72, "idle": 1.4},
    "ragebaiter": {"stride": 1.08, "idle": 2.5},
    "reply-goblin": {"stride": 1.18, "idle": 2.8, "impact": 0.35},
    "beta": {"stride": 0.72, "idle": 1.2},
    "ratio-ram": {"stride": 0.78, "idle": 1.6, "impact": 0.23},
    "doomscroller": {"stride": 0.94, "idle": 1.7},
    "hype-bot": {"stride": 1.10, "idle": 2.6, "impact": 0.64},
    "clout-leech": {"stride": 0.86, "idle": 1.6},
    "ping-sniper": {"stride": 0.88, "idle": 1.35, "impact": 0.30},
    "copium-puffer": {"stride": 0.76, "idle": 1.5},
    "threadkeeper": {"stride": 0.90, "idle": 1.5},
}

var subjects: Dictionary = {}
var runtime_ids: Dictionary = {}
var stock := false

static func enabled() -> bool:
    return OS.has_feature("enemy_art_review") or (OS.has_feature("editor") and FLAG in OS.get_cmdline_user_args())

func _init() -> void:
    var file := FileAccess.open(ROOT + "manifest.json", FileAccess.READ)
    if file == null:
        return
    var manifest: Variant = JSON.parse_string(file.get_as_text())
    if not manifest is Dictionary:
        return
    for row: Dictionary in manifest.get("subjects", []):
        var path: String = ROOT + row["id"] + ".png"
        var expected := 20 if row.get("tyrant", false) else 16
        if not ResourceLoader.exists(path) or row["frames"].size() != expected or row["anchors"].size() != expected:
            continue
        var atlas := load(path) as Texture2D
        if atlas == null:
            continue
        var frames: Array[AtlasTexture] = []
        for rect: Array in row["frames"]:
            var frame := AtlasTexture.new()
            frame.atlas = atlas
            frame.region = Rect2(rect[0], rect[1], rect[2], rect[3])
            frame.filter_clip = true
            frames.append(frame)
        row["textures"] = frames
        subjects[row["id"]] = row
        if not str(row.get("runtime_id", "")).is_empty():
            runtime_ids[row["runtime_id"]] = row["id"]

func clips_for(subject: String) -> Dictionary:
    var clips := {}
    for label: String in CLIPS:
        var title := label
        if label == "Attack":
            if subject == "hype-bot": title = "Shield pulse"
            if subject == "doomscroller": title = "Zone cast"
        elif label == "Defeat" and subject == "copium-puffer":
            title = "Defeat / vent"
        clips[title] = CLIPS[label]
    if subjects[subject].get("tyrant", false):
        clips.merge(TYRANT_CLIPS)
    return clips

func preview_rate(subject: String, clip: int) -> float:
    var kind := str(subjects[subject].get("runtime_id", ""))
    var rhythm: Dictionary = RHYTHM.get(subject if kind.is_empty() else kind, {})
    if clip == 0: return float(rhythm.get("idle", 1.6))
    if clip == 1: return 7.0 * float(rhythm.get("stride", 0.80))
    return 4.0

static func _body_action_end(kind: String, attack: Dictionary) -> float:
    var impact := float(attack["impact"])
    var scheduled_end := maxf(impact, float(attack["end"]) - 0.22)
    # The spell body settles while the already-created ground hazard keeps ticking.
    if kind == "doomscroller" and impact - float(attack["start"]) >= 0.9:
        return minf(scheduled_end, impact + 0.38)
    return scheduled_end

static func frame_index(enemy: Dictionary, time: float, death_age: float, reduced: bool, tyrant := false) -> int:
    if death_age >= 0.0:
        return 14 if death_age < 0.14 else 15
    if time < float(enemy.get("stagger_until", 0.0)):
        return 13
    var kind := str(enemy.get("kind", ""))
    var rhythm: Dictionary = RHYTHM.get(kind, {})
    var attack: Dictionary = enemy.get("attack_pose", {})
    if not attack.is_empty() and time >= float(attack["start"]):
        var impact := float(attack["impact"])
        var recovery := _body_action_end(kind, attack)
        var finish := minf(float(attack["end"]), recovery + 0.22)
        if time < impact:
            return 6 if time < lerpf(float(attack["start"]), impact, 0.60) else 7
        if time < recovery:
            return 8 if time < lerpf(impact, recovery, float(rhythm.get("impact", 0.45))) else 9
        if time < finish:
            return 10 if time < lerpf(recovery, finish, 0.52) else 11
    var hit_age := time - float(enemy.get("hurt_at", -100.0))
    if hit_age < 0.16:
        return 12 if hit_age < 0.085 else 13
    if enemy.get("anim_moving", false):
        return 2 + posmod(int(float(enemy.get("anim_walk", 0.0)) * float(rhythm.get("stride", 1.0))), 4)
    if tyrant and kind == "boss" and time >= Clock.BERSERK_AT:
        return 18 if reduced else 18 + posmod(int((time - Clock.BERSERK_AT) * 2.0), 2)
    return 0 if reduced else posmod(int((time - float(enemy.get("born", 0.0))) * float(rhythm.get("idle", 2.0))), 2)

func active_subject(kind: String) -> String:
    return "" if stock else runtime_ids.get(kind, "")

func portrait(subject: String, kind: String, time: float) -> Texture2D:
    var frame := TYRANT_CLIPS["Berserk"][0] as int if kind == "boss" and time >= Clock.BERSERK_AT else 0
    return subjects[subject]["textures"][frame]

func _faces_left(enemy: Dictionary, time: float) -> bool:
    var angle := float(enemy.get("angle", 0.0))
    if str(enemy.get("phase", "")) in ["warning", "charge-warning", "charging"]:
        angle = Vector2(enemy.get("locked_direction", Vector2.RIGHT)).angle()
    var attack: Dictionary = enemy.get("attack_pose", {})
    if not attack.is_empty() and time < _body_action_end(enemy["kind"], attack) + 0.22:
        angle = float(attack["angle"])
    return cos(angle) < -0.05

func _height(enemy: Dictionary) -> float:
    var scale := 2.6 if bool(Rules.DATA[enemy["kind"]]["boss"]) else 3.1
    return float(enemy.get("radius", 15.0)) * scale

func actor_bounds(subject: String, enemy: Dictionary, time: float, reduced: bool, offset: Vector2) -> Rect2:
    var row: Dictionary = subjects[subject]
    var frame := frame_index(enemy, time, -1.0, reduced, row.get("tyrant", false))
    var transform := _subject_transform(subject, Vector2(enemy["pos"]) + offset, _faces_left(enemy, time))
    return transform * _subject_rect(row, frame, _height(enemy))

func draw_enemy(canvas: CanvasItem, enemy: Dictionary, time: float, death_age: float, reduced: bool, offset: Vector2, entry_progress := -1.0) -> bool:
    var subject := active_subject(enemy["kind"])
    if subject.is_empty():
        return false
    var tyrant: bool = subjects[subject].get("tyrant", false)
    if entry_progress >= 0.0 and not tyrant:
        return false
    var opacity := 1.0 if death_age < 0.0 else clampf((0.85 - death_age) / 0.30, 0.0, 1.0)
    var frame := frame_index(enemy, time, death_age, reduced, tyrant)
    if entry_progress >= 0.0:
        frame = 16 if reduced or entry_progress < 0.5 else 17
    draw_subject(canvas, subject, frame, Vector2(enemy["pos"]) + offset,
        _height(enemy), _faces_left(enemy, time), opacity)
    return true

func _subject_rect(row: Dictionary, frame: int, height: float) -> Rect2:
    var image: Texture2D = row["textures"][frame]
    var anchor: Array = row["anchors"][frame]
    var pivot := Vector2(anchor[0], anchor[1])
    var scale := height / float(row["height"])
    return Rect2(-pivot * scale, image.get_size() * scale)

func _subject_transform(subject: String, foot: Vector2, left: bool) -> Transform2D:
    var mirror := left != (subject == "scrollbound")
    return Transform2D(0.0, Vector2(-1, 1) if mirror else Vector2.ONE, 0.0, foot)

func draw_subject(canvas: CanvasItem, subject: String, frame: int, foot: Vector2, height: float, left: bool, opacity := 1.0) -> void:
    var row: Dictionary = subjects[subject]
    canvas.draw_set_transform_matrix(_subject_transform(subject, foot, left))
    canvas.draw_texture_rect(row["textures"][frame], _subject_rect(row, frame, height), false, Color(1, 1, 1, opacity))
    canvas.draw_set_transform(Vector2.ZERO)
