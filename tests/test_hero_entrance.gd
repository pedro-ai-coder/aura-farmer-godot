extends SceneTree

const Motion = preload("res://scripts/entrance_choreography.gd")
const Maps = preload("res://scripts/solo_maps.gd")
const Framing = preload("res://scripts/camera_framing.gd")
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_verify")

func _expect(ok: bool, reason: String) -> void:
    if not ok:
        failures.append(reason)

func _initial(game) -> Array:
    return [game.hero.id, game.hero_appearance, game.map_id, game.player_pos, game.run_time,
        game.rng.state, game.enemies.size(), game.total_xp, game.hp, game.weapons.duplicate(true), game.spawn_timer]

class CueSpy extends "res://scripts/hero_entrance.gd":
    var requests: Array[int] = []
    var force_count := false

    func _play(index: int) -> void:
        requests.append(index)

    func _count() -> int:
        return 3 if force_count else super._count()

func _verify_timing(game) -> void:
    var before := _initial(game)
    for reduced in [false, true]:
        var spy := CueSpy.new()
        spy.install(game)
        spy.set_process(false)
        spy.stage.arena = game.map_id
        spy.spawn = game.player_pos
        spy.reduced = reduced
        spy.stage.reduced = reduced
        var expected: Array[int] = []
        # Age, shot, count, new cue. The final jump forces competing transitions.
        for row in [
            [0.0,0,0,-1], [2.449,0,0,-1], [2.45,1,0,0], [2.451,1,0,-1],
            [4.449,1,0,-1], [4.45,2,0,1], [4.451,2,0,-1], [6.049,2,0,-1],
            [6.05,3,0,-1], [6.051,3,0,-1], [6.65,3,0,-1], [7.249,3,0,-1],
            [7.25,3,3,2], [7.251,3,3,-1], [8.249,3,3,-1], [8.25,3,2,2],
            [8.251,3,2,-1], [9.249,3,2,-1], [9.25,3,1,2], [9.251,3,1,-1],
            [10.249,3,1,-1], [2.45,1,3,2]]:
            spy.age = row[0]
            spy.force_count = row[1] == 1 and row[2] == 3
            if row[3] >= 0:
                expected.append(row[3])
            for repeat in range(2):
                spy._sync()
                var mix: float = spy.stage.entrance_mix
                var shot: int = spy.stage.frame.shot
                var count := spy._count()
                var trace := JSON.stringify([spy.age,reduced,shot,mix,count,spy.last_shot,spy.last_count,spy.requests])
                _expect(shot == row[1] and count == row[2] and spy.last_shot == shot and spy.last_count == count,trace)
                _expect(spy.requests == expected and _initial(game) == before,trace)
                if reduced or spy.age <= 6.05 or spy.age >= 7.25:
                    _expect(mix == (0.0 if shot == 3 and (reduced or spy.age >= 7.25) else 1.0),trace)
                elif spy.age == 6.65:
                    _expect(is_equal_approx(mix,0.5),trace)
                if repeat == 0:
                    print(trace)
        spy.get_parent().queue_free()

func _verify() -> void:
    var garage = load("res://scenes/signal_breaker_garage.tscn").instantiate()
    root.add_child(garage)
    var game = garage.game
    _expect(garage.active and game.mode == "menu", "Startup opens Garage")
    garage.start_selected()
    game.set_process(false)
    for arena in Maps.NAMES:
        var expected := Vector2(724, 540) if arena == Maps.RUIN_ALLEY else Maps.FactoryGeometry.SPAWN
        for appearance in ["original", "female"]:
            for index in range(game.HEROES.size()):
                game.map_id = arena
                game.hero_appearance = appearance
                game.start_run(index)
                var baseline := _initial(game)
                for skip in [false, true]:
                    game._return_to_menu()
                    game.open_map_select(index)
                    game.map_select._select(arena)
                    var prior := _initial(game)
                    var old_id: String = game.run_id
                    game.profile.settings.reducedMotion = appearance == "female"
                    game.map_select._start_run()
                    var entrance = game.hero_entrance
                    var label := "%s / %s / %s" % [arena, appearance, game.HEROES[index].id]
                    _expect(game.mode == "entrance" and entrance.running and not game.layer.visible, label + " enters cinematic")
                    _expect(entrance.stage.hero_id == game.HEROES[index].id and entrance.stage.appearance == appearance, label + " uses selected atlas")
                    _expect(entrance.stage.arena == arena and entrance.spawn == expected, label + " uses selected arena spawn")
                    _expect(entrance.reduced == (appearance == "female"), label + " respects Reduced Motion")
                    game._advance(1.0)
                    _expect(_initial(game) == prior and game.run_id == old_id, label + " holds gameplay state")
                    game.start_selected_map(arena)
                    _expect(game.run_id == old_id, label + " rejects duplicate map confirmation")
                    if skip:
                        entrance.skip.pressed.emit()
                    else:
                        entrance.age = Motion.COUNTDOWN
                        entrance._sync()
                        _expect(entrance._count() == 3, label + " starts 3–2–1")
                        entrance.age = Motion.END - 0.01
                        entrance._process(0.02)
                    _expect(game.mode == "playing" and _initial(game) == baseline and game.run_id != old_id, label + " matches the ordinary start")
                    var new_id: String = game.run_id
                    entrance.complete()
                    _expect(game.run_id == new_id, label + " cannot initialize twice")
                print("PASS: ", Maps.NAMES[arena], " / ", game.hero_entrance.hero_name, " / complete + skip")
    for view in [Vector2(1440, 900), Vector2(844, 390), Vector2(390, 844)]:
        var lane := Vector2(66, 198)
        var spawn := Vector2(724, 540)
        for time in [0.0, Motion.REVEAL, Motion.SIGNATURE, Motion.HANDOFF]:
            var still := Motion.sample(time, view, spawn, lane, true, true)
            _expect(still == Motion.sample(time + 0.2, view, spawn, lane, true, true), "Reduced Motion holds each composition")
        var final := Motion.sample(Motion.COUNTDOWN, view, spawn, lane, true, false)
        var zoom := Framing.zoom_for(view, true)
        _expect(final.feet == spawn and final.zoom == zoom and final.center == Framing.clamp_center(spawn, view, zoom), "Countdown aligns with real camera and spawn")
    _verify_timing(game)
    game._finish(false)
    game.retry_button.pressed.emit()
    _expect(game.mode == "playing" and not game.hero_entrance.running, "Retry starts without replay")
    game._return_to_menu()
    garage._process(0.0)
    _expect(garage.active and not game.hero_entrance.visible, "Results return to Garage")
    for failure in failures:
        push_error(failure)
    quit(int(not failures.is_empty()))
