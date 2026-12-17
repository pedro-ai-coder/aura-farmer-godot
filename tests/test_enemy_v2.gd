extends SceneTree

const Garage = preload("res://scenes/signal_breaker_garage.tscn")
const Maps = preload("res://scripts/solo_maps.gd")
const Rules = preload("res://scripts/solo_enemy_rules.gd")
const World = preload("res://scripts/solo_world_rules.gd")

var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_verify")

func expect(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)

func _verify() -> void:
    var garage := Garage.instantiate()
    root.add_child(garage)
    var game = garage.game
    game.set_process(false)
    if game.enemy_v2_script == null:
        push_error("Start this test with -- --enemy-v2-review")
        quit(1)
        return
    var original_profile: Dictionary = game.profile.duplicate(true)
    garage.play_button.pressed.emit()
    expect(game.mode == "maps" and game.map_select.enemy_lab_button != null and game.enemy_v2 == null,
        "Garage offers the lab separately from a normal run")
    game.map_select.choices[Maps.RUIN_ALLEY].pressed.emit()
    game.map_select.enemy_lab_button.pressed.emit()
    expect(game.mode == "playing" and game.enemies.size() == 3, "Normal menu signals enter the encounter")
    expect(game.no_u_qa_label.visible and "ENEMY V2 LAB" in game.no_u_qa_label.text,
        "Historical encounter keeps a visible QA label")
    expect(game.no_u_qa_label.position.y >= game.presentation.position.y + 150.0,
        "Historical encounter label clears the visible boss health bar")
    game.set_process(false)
    var player_start: Vector2 = game.player_pos
    game.touch_direction = Vector2.DOWN
    game._advance(1.0 / 60.0)
    expect(game.player_pos.distance_to(player_start) > 0.0, "Normal player movement drives the lab")
    for map_id in Maps.NAMES:
        game.map_id = map_id
        game.start_run(0)
        expect(game.enemies.size() == 3, "All three encounters spawn on %s" % map_id)
        for enemy: Dictionary in game.enemies:
            expect(World.walkable(enemy["pos"], enemy["radius"], game.map_geometry), "%s starts outside cover" % enemy["kind"])
    game.map_id = Maps.RUIN_ALLEY
    game.start_run(0)
    var actors: Dictionary = {}
    for enemy: Dictionary in game.enemies:
        actors[enemy["kind"]] = enemy
        expect(is_equal_approx(enemy["hp"], Rules.DATA[enemy["kind"]]["hp"]), "%s retains source HP" % enemy["kind"])
    if actors.size() != 3:
        push_error("Missing opening actors: %s" % [actors.keys()])
        quit(1)
        return

    var seen := {}
    var seen_hazards := {}
    var saw_shot := false
    var saw_charge := false
    var dt := 1.0 / 60.0
    for step in range(27 * 60):
        # Keep a stationary QA target alive while sampling a full attack rotation.
        game.hp = game.max_hp
        game.run_time = (step + 1) * dt
        game._spawn_logic(dt)
        game._step_enemies(dt)
        for kind: String in actors:
            var enemy: Dictionary = actors[kind]
            var sampled: Dictionary = game.enemy_v2.pose(enemy, game.run_time, false)
            var current: String = sampled.phase
            if current.is_empty():
                continue
            if not seen.has(kind):
                seen[kind] = {}
            seen[kind][current] = true
            var body: Transform2D = sampled.joints.body
            expect(body.origin == Vector2.ZERO, "Rig stays on the sorted ground pivot")
            var reduced: Dictionary = game.enemy_v2.pose(enemy, game.run_time, true)
            expect(reduced.joints.body == Transform2D.IDENTITY and reduced.phase == current, "Reduced motion keeps the tell and removes deformation")
            var slot: Transform2D = sampled.joints.tell
            var neutral: Transform2D = reduced.joints.tell
            expect(slot.origin.is_equal_approx(body * neutral.origin), "Attachment inherits its parent joint deformation")
        for shot: Dictionary in game.hostile_shots:
            if shot["source"]["kind"] == "ping-sniper":
                saw_shot = true
        if actors["ratio-ram"]["phase"] == "charging":
            saw_charge = true
        for zone: Dictionary in game.hazard_zones:
            seen_hazards[zone["shape"]] = true
        game._step_hostile_shots(dt)
        game._step_hazards(dt)
    for kind: String in actors:
        expect(seen.get(kind, {}).size() == 3, "%s exposes anticipation, impact and recovery" % kind)
    expect(saw_shot and saw_charge, "Phase cues accompany a real projectile and charge")
    expect(seen_hazards.has_all(["cone", "line", "ring"]), "Boss runs its normal hazard geometry")
    expect(game.enemies.size() > 3 and game.enemies.size() <= 11, "Boss commits its bounded summons without scheduled wave spawns")

    game.start_run(0)
    var boss: Dictionary = game.enemies[2]
    game.run_time = 5.0
    game._step_enemies(dt)
    expect(game.enemy_v2.phase(boss, game.run_time) == "anticipation", "Cone enters anticipation before stagger")
    boss["stagger"] = 80.0
    game._stagger_enemy(boss, 20.0)
    expect(game.enemy_v2.phase(boss, game.run_time).is_empty() and game.hazard_zones.is_empty(), "Stagger cancels the pending hazard and its pose")
    game.start_run(0)
    boss = game.enemies[2]
    game.run_time = 1.0
    game._schedule_hazard(boss["pos"], 280.0, 0.5, 1.5, 25.0, "ring", Vector2.RIGHT, boss)
    game._schedule_hazard(boss["pos"], 280.0, 1.4, 1.5, 25.0, "ring", Vector2.RIGHT, boss)
    game.run_time = 2.0
    boss["stagger"] = 80.0
    game._stagger_enemy(boss, 20.0)
    expect(game.hazard_zones.size() == 1 and is_equal_approx(boss["v2_attack"]["active_end"], 3.0),
        "Stagger keeps the active ring and removes the cancelled secondary ring from its pose timing")
    game._finish(false)
    expect(game.profile == original_profile, "Preview never changes selection or records a result")
    game._return_to_menu()
    expect(game.enemy_v2 == null and game.profile == original_profile, "Returning to Garage restores the original profile")
    game.open_map_select(0)
    game.map_select.choices[Maps.RUIN_ALLEY].pressed.emit()
    game.map_select.enemy_lab_button.pressed.emit()
    expect(game.enemies.size() == 3 and game.hazard_zones.is_empty(), "Reopening starts a clean fixture")
    garage.queue_free()
    if failures.is_empty():
        print("PASS: Enemy V2 real-scene registry, placement, three attack phases, boss rotation/stagger and profile isolation")
    else:
        for failure in failures:
            push_error(failure)
    quit(0 if failures.is_empty() else 1)
