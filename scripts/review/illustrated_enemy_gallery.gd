extends Control

signal fight_requested(roster: PackedStringArray, wave: int, full_build: bool)

const Neon = preload("res://scripts/neon_arcade.gd")
const Rules = preload("res://scripts/solo_enemy_rules.gd")
const Clock = preload("res://scripts/solo_clock.gd")

var candidate: RefCounted
var production: RefCounted
var subject := OptionButton.new()
var motion := OptionButton.new()
var facing := CheckButton.new()
var large := CheckButton.new()
var back := Button.new()
var encounter := OptionButton.new()
var full_build := CheckButton.new()
var fight := Button.new()
var map_name := ""
var current_clock := 0.0
var preview_frame := -1
var clips: Dictionary = {}

func install(pending_art: RefCounted, stock_art: RefCounted) -> void:
    candidate = pending_art
    production = stock_art
    mouse_filter = Control.MOUSE_FILTER_STOP
    subject.fit_to_longest_item = false
    motion.fit_to_longest_item = false
    encounter.fit_to_longest_item = false
    encounter.add_item("Selected enemy")
    encounter.add_item("All mapped enemies")
    for wave in range(1, 6):
        encounter.add_item("Wave %d" % wave)
    for id: String in candidate.subjects:
        var row: Dictionary = candidate.subjects[id]
        var kind: String = row.get("runtime_id", "")
        subject.add_item(Rules.DATA[kind]["name"] if Rules.DATA.has(kind) else row["label"])
        subject.set_item_metadata(subject.item_count - 1, id)
    _refresh_clips()
    facing.text = "Face left"
    large.text = "Enlarge"
    large.button_pressed = true
    back.text = "Back to map"
    full_build.text = "Full build"
    for button: Button in [subject, motion, facing, large, back, encounter, full_build, fight]:
        Neon.button(button, button == fight)
        button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        add_child(button)
    subject.item_selected.connect(func(_index: int):
        _refresh_clips()
        _refresh_fight())
    motion.item_selected.connect(func(_index: int): current_clock = 0.0)
    encounter.item_selected.connect(func(_index: int): _refresh_fight())
    fight.pressed.connect(func():
        var roster := _encounter_roster()
        var wave := maxi(0, encounter.selected - 1)
        if not roster.is_empty() or wave > 0:
            fight_requested.emit(roster, wave, full_build.button_pressed))
    back.pressed.connect(hide)
    resized.connect(_layout)
    _refresh_fight()
    hide()

func set_map_name(label: String) -> void:
    map_name = label
    _refresh_fight()

func _encounter_roster() -> PackedStringArray:
    if encounter.selected == 1:
        return PackedStringArray(candidate.runtime_ids.keys())
    if subject.selected < 0 or encounter.selected > 1:
        return PackedStringArray()
    var id: String = subject.get_item_metadata(subject.selected)
    var runtime_id := str(candidate.subjects[id].get("runtime_id", ""))
    return PackedStringArray([runtime_id]) if candidate.runtime_ids.has(runtime_id) else PackedStringArray()

func _refresh_fight() -> void:
    fight.text = "QA in " + map_name
    fight.disabled = encounter.selected < 2 and _encounter_roster().is_empty()
    fight.tooltip_text = "Choose a mapped enemy, the mapped group, or a wave." if fight.disabled else ""

func _refresh_clips() -> void:
    motion.clear()
    current_clock = 0.0
    if subject.selected < 0:
        return
    clips = candidate.clips_for(subject.get_item_metadata(subject.selected))
    for clip: String in clips:
        motion.add_item(clip)

func _layout() -> void:
    var gap := 10.0
    var columns := 5 if size.x >= 1024.0 else (3 if size.x >= 600.0 else 2)
    var width := minf(244.0, (size.x - (columns + 1) * gap) / columns)
    var first := (size.x - (columns * width + (columns - 1) * gap)) * 0.5
    var buttons: Array[Button] = [subject, motion, facing, large, back]
    for i in range(buttons.size()):
        buttons[i].add_theme_font_size_override("font_size", 18 if width >= 200.0 else 15)
        buttons[i].position = Vector2(first + (i % columns) * (width + gap), 78 + (i / columns) * 52)
        buttons[i].size = Vector2(width, 44)
    var footer_width := minf(244.0, (size.x - 42.0) / 3.0)
    var footer_x := (size.x - 3.0 * footer_width - 20.0) / 2.0
    for index in range(3):
        var button: Button = [encounter, full_build, fight][index]
        button.add_theme_font_size_override("font_size", 17 if footer_width > 200.0 else 14)
        button.position = Vector2(footer_x + index * (footer_width + 10.0), size.y - 62.0)
        button.size = Vector2(footer_width, 44)

func _process(delta: float) -> void:
    if visible:
        current_clock += delta
        queue_redraw()

func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color("#12101e"))
    var font := ThemeDB.fallback_font
    _caption(font, "FEEDVERSE ENEMY REVIEW", 44, size.x * 0.5, 25, Color("#f6f0ff"))
    if subject.selected < 0:
        _caption(font, "No candidate assets imported", size.y * 0.5, size.x * 0.5, 18, Color.WHITE)
        return
    var id: String = subject.get_item_metadata(subject.selected)
    var clip: Array = clips.values()[motion.selected]
    var frame: int = clip[int(current_clock * candidate.preview_rate(id, motion.selected)) % clip.size()]
    preview_frame = frame
    var runtime_id: String = candidate.subjects[id].get("runtime_id", "")
    var has_stock := Rules.DATA.has(runtime_id)
    var radius := float(Rules.DATA[runtime_id]["radius"]) if has_stock else (31.0 if candidate.subjects[id].get("tyrant", false) else 17.0)
    var scale_factor := 3.2 if large.button_pressed else 1.0
    var foot := Vector2(size.x * (0.25 if has_stock else 0.5), size.y * 0.74)
    var stand_y := foot.y + 32.0
    _caption(font, "%s · PACKAGE 003" % candidate.subjects[id]["label"], stand_y, foot.x, 16, Color("#fda8de"))
    var scale := 2.6 if has_stock and bool(Rules.DATA[runtime_id]["boss"]) else 3.1
    candidate.draw_subject(self, id, frame, foot, radius * scale * scale_factor, facing.button_pressed)
    if has_stock:
        foot.x = size.x * 0.75
        _caption(font, "CURRENT PRODUCTION", stand_y, foot.x, 16, Color("#c7c1d9"))
        var enemy := {"pos": foot, "kind": runtime_id, "radius": radius * scale_factor, "angle": PI if facing.button_pressed else 0.0}
        var stock_frames := [0, 0, 0, 1, 2, 3, 4, 4, 5, 5, 0, 0, 6, 6, 6, 7, 4, 5, 0, 1]
        var stock_clock := Clock.BERSERK_AT + current_clock if frame >= 18 else current_clock
        production.draw_enemy(self, enemy, stock_clock, -1.0, true, Vector2.ZERO, stock_frames[frame])
    else:
        _caption(font, "Visual review only", stand_y + 28, size.x * 0.5, 15, Color("#c7c1d9"))

func _caption(font: Font, value: String, y: float, center: float, pixels: int, color: Color) -> void:
    var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
    draw_string(font, Vector2(center - width * 0.5, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)
