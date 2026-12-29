extends SceneTree

const Encounter = preload("res://scripts/solo_encounter.gd")
const Rng = preload("res://scripts/phaser_rng.gd")
var failures := 0

func check(ok: bool, reason: String) -> void:
    if not ok:
        push_error(reason)
        failures += 1

func _initialize() -> void:
    var schedule := Encounter.new()
    var rng := Rng.new()
    check(not schedule.advance_wave(119.99), "No early wave")
    for number in range(2, 6):
        check(schedule.advance_wave(600.0) and schedule.wave == number, "One boundary per callback")
    check(not schedule.advance_wave(600.0), "Five-wave limit")
    for kind in ["reply-guy", "mod-supremo", "ohio-express", "doomscroll-prime"]:
        check(schedule.due_event(600.0) == kind, "Ordered overdue event")
        schedule.finish_event_attempt()
    check(schedule.due_event(600.0).is_empty(), "Cursor exhausted")
    check(not schedule.enter_boss(599.99) and schedule.enter_boss(600.0), "Boss deadline")
    check(not schedule.enter_boss(601.0), "Only one boss")
    check(not schedule.ordinary_spawn_due(0.7, 601.0, 1) and schedule.spawn_timer == 5.0, "Boss timer")

    # Historical three-wave contract, without selecting any runtime mode.
    var short := Encounter.new(3, [], 360.0)
    check(short.start_wave(3) == 240.0 and not short.advance_wave(360.0), "No fourth wave")
    check(short.due_event(359.0).is_empty() and short.enter_boss(360.0), "No lieutenants")

    var fresh := Encounter.new()
    check(not fresh.roll_elite(0, rng) and rng.state == 451, "Early waves skip RNG")
    fresh.start_wave(3)
    check(not fresh.roll_elite(2, rng) and rng.state == 451, "Elite cap skips RNG")
    check(not fresh.ordinary_spawn_due(1.0, 300.0, 100) and fresh.spawn_timer < 0.0, "Population cap")
    check(fresh.ordinary_spawn_due(0.0, 300.0, 99), "Resume overdue spawn")
    check(is_equal_approx(fresh.spawn_timer, 1.0 / (0.8 * 1.4 * 1.05)), "Mid-wave density")
    check(fresh.spawn_kind(240.0, rng) == "beta" and rng.state == 1831566264, "Kind draw")
    check(not fresh.roll_elite(0, rng) and rng.state == 3663132077, "Elite draw")
    if failures == 0:
        print("PASS: Solo encounter scheduling and RNG")
    quit(int(failures > 0))
