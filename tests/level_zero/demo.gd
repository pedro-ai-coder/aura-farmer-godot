extends "res://scripts/solo_run.gd"

const Candidate = preload("res://tests/level_zero/candidate_v1.gd")
var portrait: Texture2D

func _ready() -> void:
    enemy_data = enemy_data.duplicate()
    enemy_data[Candidate.BOSS_ID] = Candidate.BOSS
    var path := "res://tests/level_zero/imitation.png"
    if FileAccess.get_sha256(path) != "7510fb0805f8ec9afa2ce1148a6ca50e2bb996bbc721bc6a6c4a90d68ae67fcb":
        push_error("Stage the verified #115 imitation PNG before launching Level Zero")
        get_tree().quit(1)
        return
    portrait = ImageTexture.create_from_image(Image.load_from_file(path))
    super._ready()

func open_map_select(index: int) -> void:
    super.open_map_select(index)
    start_selected_map(SoloMaps.MSG_FACTORY, false, false, 0, -1, 0, true)

func _load_profile() -> void:
    _restore_profile(ProfileStoreScript.defaults())

func _save_profile() -> void:
    pass

func _record_result(_result: Dictionary) -> void:
    pass

func _check_legendary_window() -> void:
    pass

func wave_count() -> int:
    return Candidate.WAVE_COUNT

func encounter_portrait(enemy: Dictionary) -> Texture2D:
    return portrait if enemy.get("kind") == Candidate.BOSS_ID else super.encounter_portrait(enemy)

func _draw_enemy_actor(e: Dictionary) -> void:
    if e.kind != Candidate.BOSS_ID or run_time < e.born:
        super._draw_enemy_actor(e)
        return
    draw_texture_rect(portrait, Rect2(e.pos + e.demo_bounds.position, e.demo_bounds.size), false)

func encounter_at() -> float:
    return Candidate.BOSS_AT

func encounter_kind() -> String:
    return Candidate.BOSS_ID

func encounter_events() -> Array:
    return []

func encounter_warning() -> String:
    if boss_spawned: return "PROTOTYPE / EXPERIMENTAL"
    if run_time >= Candidate.WARNING_AT:
        return "PROTOTYPE IN %ds" % ceili(Candidate.BOSS_AT-run_time)
    return ""

func _spawn_enemy(kind: String, special: Dictionary = {}) -> void:
    var position_override := special.duplicate(true)
    if kind == Candidate.BOSS_ID:
        position_override["pos"] = Vector2(724,445)
    super._spawn_enemy(kind, position_override)
    if kind == Candidate.BOSS_ID and not enemies.is_empty():
        var enemy: Dictionary = enemies.back()
        var factor := 93.6 / portrait.get_height()
        enemy.demo_bounds = Rect2(-Vector2(590,1146)*factor, portrait.get_size()*factor)
        enemy["prototype_next"] = run_time + Candidate.FIRST_ATTACK_DELAY
        enemy["next_attack"] = INF
        enemy["next_aux"] = INF

func _enemy_auxiliary(enemy: Dictionary, facing: Vector2) -> void:
    if enemy["kind"] != Candidate.BOSS_ID:
        super._enemy_auxiliary(enemy, facing)
        return
    if run_time < float(enemy["prototype_next"]): return
    var slam: bool = int(enemy["attack_slot"]) % 2 == 0
    var attack: Dictionary = Candidate.SLAM if slam else Candidate.BEAM
    _schedule_hazard(enemy["pos"], attack["radius"], attack["delay"], attack["active"], attack["damage"], "cone" if slam else "line", facing, enemy)
    # Direction locks at the start of the tell, with no tracking or hidden retarget.
    enemy["recover_from"] = run_time
    enemy["recover_until"] = run_time + float(attack["delay"]) + float(attack["active"])
    enemy["prototype_next"] = run_time + Candidate.ATTACK_INTERVAL
    enemy["attack_slot"] = int(enemy["attack_slot"]) + 1
