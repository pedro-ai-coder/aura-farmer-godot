extends RefCounted

const World = preload("res://scripts/solo_world_rules.gd")
const Rules = preload("res://scripts/solo_enemy_rules.gd")

# Attack pacing is review-only. Damage, collision and cooldowns remain with
# the real resolvers. The atlas binds to the root joint until parts exist.
const PROFILES := {
    "ratio-ram": {"recovery": 0.68, "lean": 0.23, "squash": 0.14, "cue": "charge"},
    "ping-sniper": {"recovery": 0.54, "lean": 0.09, "squash": 0.08, "cue": "shot"},
    "boss": {"recovery": 0.78, "lean": 0.15, "squash": 0.12, "cue": "hazard"},
}
const OPENING := {
    "ratio-ram": [Vector2(-182, -110), 2.0],
    "ping-sniper": [Vector2(285, 75), 3.6],
    "boss": [Vector2(70, -170), 5.0],
}
const WARNING := Color("ffcf75")
const ACTIVE := Color("ff665f")
const RECOVERY := Color("84dae3")
const INK := Color("152039")
const JOINTS := [
    {"id": "body", "parent": "foot", "rest": Vector2.ZERO},
    {"id": "tell", "parent": "body", "rest": Vector2(0.43, -2.1)},
]

func setup(run) -> void:
    for kind: String in OPENING:
        var start: Vector2 = run.player_pos + Vector2(OPENING[kind][0])
        var radius: float = Rules.DATA[kind]["radius"]
        if not World.walkable(start, radius, run.map_geometry):
            var fallback = World.spawn_point(run.player_pos, run.rng, radius, run.map_geometry)
            if fallback == null:
                continue
            start = fallback
        run._spawn_enemy(kind, {"pos": start, "telegraph": true})
        run.enemies.back()["next_attack"] = float(OPENING[kind][1])

func begin(enemy: Dictionary, cue: String, clock: float, impact: float, active_for: float) -> void:
    var spec: Dictionary = PROFILES.get(enemy["kind"], {})
    if spec.get("cue") != cue:
        return
    var current: Dictionary = enemy.get("v2_attack", {})
    if cue == "hazard" and not current.is_empty() and clock < float(current["active_end"]):
        # A late wave/beam shares the initial windup and keeps recovery
        # behind the last live hazard in the authored sequence.
        current["active_end"] = maxf(current["active_end"], impact + active_for)
        return
    enemy["v2_attack"] = {"start": clock, "impact": impact, "active_end": impact + active_for}

func commit(enemy: Dictionary, clock: float, duration: float) -> void:
    var attack: Dictionary = enemy.get("v2_attack", {})
    if not attack.is_empty():
        attack["impact"] = clock
        attack["active_end"] = clock + duration

func sync_stagger(enemy: Dictionary, clock: float, surviving_zones: Array) -> void:
    var attack: Dictionary = enemy.get("v2_attack", {})
    if attack.is_empty():
        return
    if clock < float(attack["impact"]):
        enemy.erase("v2_attack")
        enemy.erase("v2_summon_at")
        return
    # Stagger leaves active damage alone but may remove a secondary warning.
    # Project recovery from the hazards that actually survived cancellation.
    var active_until := clock
    for zone: Dictionary in surviving_zones:
        if is_same(zone.get("source"), enemy):
            active_until = maxf(active_until, zone["end"])
    attack["active_end"] = minf(float(attack["active_end"]), active_until)

func recovery_end(enemy: Dictionary, attack: Dictionary) -> float:
    return maxf(float(attack["active_end"]) + float(PROFILES[enemy["kind"]]["recovery"]),
        float(enemy.get("recover_until", 0.0)))

func phase(enemy: Dictionary, clock: float) -> String:
    var attack: Dictionary = enemy.get("v2_attack", {})
    if attack.is_empty() or clock < float(attack["start"]):
        return ""
    if clock < float(attack["impact"]):
        return "anticipation"
    if clock < float(attack["active_end"]):
        return "impact"
    if clock < recovery_end(enemy, attack):
        return "recovery"
    return ""

func stops_movement(enemy: Dictionary, clock: float) -> bool:
    var current := phase(enemy, clock)
    return current == "anticipation" or current == "recovery"

func sample_rig(radius: float, facing: float, local_poses: Dictionary) -> Dictionary:
    var joints := {"foot": Transform2D.IDENTITY}
    for joint: Dictionary in JOINTS:
        var rest := Transform2D(0.0, Vector2(joint.rest) * Vector2(facing, 1.0) * radius)
        joints[joint.id] = joints[joint.parent] * rest * local_poses.get(joint.id, Transform2D.IDENTITY)
    return joints

func pose(enemy: Dictionary, clock: float, reduced: bool) -> Dictionary:
    var current := phase(enemy, clock)
    var body := Transform2D.IDENTITY
    var frame := -1
    var weight := 0.0
    var radius: float = enemy["radius"]
    var facing := -1.0 if cos(float(enemy.get("attack_pose", {}).get("angle", enemy["angle"]))) < -0.05 else 1.0
    if not current.is_empty():
        var spec: Dictionary = PROFILES[enemy["kind"]]
        var attack: Dictionary = enemy["v2_attack"]
        match current:
            "anticipation":
                frame = 4
                weight = -smoothstep(attack["start"], attack["impact"], clock)
            "impact":
                frame = 5
                weight = 1.0 - 0.55 * smoothstep(attack["impact"], attack["active_end"], clock)
            "recovery":
                frame = 0
                weight = -0.4 * (1.0 - smoothstep(attack["active_end"], recovery_end(enemy, attack), clock))
        if not reduced:
            body = Transform2D(weight * float(spec["lean"]) * facing,
                Vector2(1.0 - weight * float(spec["squash"]), 1.0 + weight * float(spec["squash"])), 0.0, Vector2.ZERO)
    var joints := sample_rig(radius, facing, {"body": body})
    return {"joints": joints, "frame": frame, "phase": current}

func draw_actor(run, enemy: Dictionary, reaction: Vector2, reduced: bool) -> bool:
    if phase(enemy, run.run_time).is_empty() or run.run_time < float(enemy["stagger_until"]):
        return false
    var sampled := pose(enemy, run.run_time, reduced)
    var ground := Vector2(enemy["pos"])
    var radius: float = enemy["radius"]
    var illustrated = run.art.illustrated_enemies
    var drawn: bool = illustrated != null and illustrated.draw_enemy(run, enemy, run.run_time, -1.0, reduced, reaction)
    if not drawn:
        drawn = run.art.draw_enemy(run, enemy, run.run_time, -1.0, reduced, reaction, sampled.frame, sampled.joints.body)
    match sampled.phase:
        "anticipation":
            draw_foot_arc(run, ground, radius, 0.15, PI - 0.15, WARNING)
        "impact":
            draw_foot_arc(run, ground, radius, 0.0, TAU, ACTIVE)
            var socket: Transform2D = sampled.joints.tell
            run.draw_circle(ground + reaction + socket.origin, 4.0, ACTIVE)
        "recovery":
            draw_foot_arc(run, ground, radius, 0.2, 0.95, RECOVERY)
            draw_foot_arc(run, ground, radius, PI - 0.95, PI - 0.2, RECOVERY)
    return drawn

func draw_foot_arc(run, ground: Vector2, radius: float, from: float, to: float, color: Color) -> void:
    run.draw_arc(ground, radius + 5.0, from, to, 24, INK, 6.0, true)
    run.draw_arc(ground, radius + 5.0, from, to, 24, color, 2.5, true)

func draw_aim(run, enemy: Dictionary) -> bool:
    var spec: Dictionary = PROFILES.get(enemy["kind"], {})
    var cue: String = spec.get("cue", "")
    if cue not in ["charge", "shot"]:
        return false
    if phase(enemy, run.run_time) != "anticipation":
        return true
    var start: Vector2 = enemy["pos"]
    var heading: Vector2 = enemy["locked_direction"]
    var charge := cue == "charge"
    var reach := 280.0 if charge else 800.0
    var points := PackedVector2Array([start])
    var cursor := start
    if charge:
        # Sample the same axis-separated movement at the simulation step size.
        var step := 320.0 / 60.0
        for index in range(ceili(reach / step)):
            cursor = World.move(cursor, heading * minf(step, reach - index * step), enemy["radius"], run.map_geometry)
            if index % 8 == 7 or index + 1 == ceili(reach / step):
                points.append(cursor)
        for index in range(1, points.size()):
            if points[index] == points[index - 1]:
                continue
            run.draw_line(points[index - 1], points[index], Color(WARNING, 0.18), 2.0 * float(enemy["radius"]))
            var back := (points[index - 1] - points[index]).normalized() * 13.0
            run.draw_polyline(PackedVector2Array([points[index] + back.rotated(-0.7), points[index], points[index] + back.rotated(0.7)]), WARNING, 3.0, true)
    else:
        # Shot collision uses the field bounds and cover, not the walk polygon.
        for distance in range(8, int(reach) + 1, 8):
            var sample := start + heading * float(distance)
            if not run.FIELD.has_point(sample) or not World.clear_line(cursor, sample, run.map_geometry):
                break
            cursor = sample
        run._draw_hostile_path(PackedVector2Array([start, cursor]), true)
        run.draw_arc(cursor, 8.0, 0.0, TAU, 16, WARNING, 2.0, true)
    return true
