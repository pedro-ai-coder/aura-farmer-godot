extends RefCounted

## One schedule per run. Solo applies world effects between these transitions.
const Clock = preload("res://scripts/solo_clock.gd")
const Rules = preload("res://scripts/solo_enemy_rules.gd")
const DENSITY := [1.0, 1.20, 1.40, 1.65, 1.90]

var wave := 1
var event_index := 0
var boss_spawned := false
var spawn_timer := 0.7
var _events: Array
var _boss_at: float
var _wave_limit: int

func _init(limit: int = 5, events: Array = Rules.EVENT_SCHEDULE, boss_at: float = Clock.BOSS_AT) -> void:
    assert(limit > 0 and limit <= DENSITY.size())
    _wave_limit = limit
    _events = events
    _boss_at = boss_at

func start_wave(number: int) -> float:
    wave = number
    var elapsed := (wave - 1) * Clock.WAVE_SECONDS
    event_index = 0
    for event: Dictionary in _events:
        if float(event["at"]) < elapsed:
            event_index += 1
    return elapsed

func advance_wave(elapsed: float) -> bool:
    if boss_spawned or wave >= mini(_wave_limit, 1 + int(elapsed / Clock.WAVE_SECONDS)):
        return false
    wave += 1
    return true

func due_event(elapsed: float) -> String:
    if not boss_spawned and event_index < _events.size():
        var event: Dictionary = _events[event_index]
        if elapsed >= float(event["at"]):
            return str(event["kind"])
    return ""

# The attempt consumes the event even when the world rejects every position.
func finish_event_attempt() -> void:
    event_index += 1

func enter_boss(elapsed: float) -> bool:
    if boss_spawned or elapsed < _boss_at:
        return false
    boss_spawned = true
    return true

func ordinary_spawn_due(dt: float, elapsed: float, population: int) -> bool:
    spawn_timer -= dt
    if spawn_timer > 0.0 or population >= 100:
        return false
    if boss_spawned:
        spawn_timer = 5.0
        return false
    var progress := 0.10 * fmod(elapsed, Clock.WAVE_SECONDS) / Clock.WAVE_SECONDS
    spawn_timer = 1.0 / (0.8 * float(DENSITY[wave - 1]) * (1.0 + progress))
    return true

func spawn_kind(elapsed: float, rng) -> String:
    return Rules.spawn_kind(wave, elapsed, rng)

func roll_elite(elites: int, rng) -> bool:
    return wave >= 3 and elites < 2 and rng.randf() < 0.07
