extends SceneTree
var failures := 0

func check(ok: bool, label: String) -> void:
    if not ok:
        push_error(label)
        failures += 1

func _initialize() -> void:
    call_deferred("verify")

func verify() -> void:
    const PROFILE = "user://profile_v2.json"
    var original := FileAccess.get_file_as_bytes(PROFILE)
    check(not original.is_empty(), "Seed isolated profile before running")
    var garage = load("res://tests/level_zero/demo.tscn").instantiate()
    root.add_child(garage)
    garage.play_button.pressed.emit()
    var g = garage.game
    check(g.mode=="entrance" and g.map_id==&"msg-factory","Factory entrance")
    g.hero_entrance.complete()
    g.set_process(false)
    check(g.rng.seed==451 and g.mode=="playing","Solo handoff")
    g.spawn_timer=9999
    for wave in [2,3]:
        g.run_time=120.0*(wave-1)-0.01
        g._advance(0.02)
        check(g.wave==wave and g.pickups.back().xp==40*wave,"Phase crystal")
    g.run_time=330
    check(g.encounter_warning()=="PROTOTYPE IN 30s","Warning")
    g.run_time=359.99
    g._spawn_logic(0)
    check(g.enemies.is_empty() and g.event_index==0,"No lieutenant")
    g.run_time=360
    g._spawn_logic(0)
    var boss: Dictionary=g.enemies[0]
    check(boss.kind=="experimental-lz-prototype-v1" and boss.max==15000 and boss.damage==10.8,"Stats")
    check(g.SoloWorldRulesScript.walkable(boss.pos,36,g.map_geometry),"Spawn clearance")
    g.mode="playing" # Isolate encounter after the transition XP prompt.
    g.run_time=362
    g._step_enemies(0)
    check(g.hazard_zones[0].damage==31.5 and boss.prototype_next==366,"Slam")
    g.run_time=366
    g._step_enemies(0)
    check(g.hazard_zones.back().damage==27 and g.wave==3,"Beam")
    g.clean_cut_skin.refresh()
    g._hit_enemy(boss,15000)
    g.clean_cut_skin.refresh()
    check(g.mode=="won" and g.clean_cut_skin.auxiliary.result_values[1].text=="3 / 3","Victory")
    g.retry_button.pressed.emit()
    check(g.mode=="playing" and not g.boss_spawned and g.wave==1 and g.run_time==0,"Retry")
    g._deal_damage_to_player(99999)
    check(g.mode=="lost","Defeat")
    g._return_to_menu()
    await process_frame
    await process_frame
    check(garage.active and FileAccess.get_file_as_bytes(PROFILE)==original,"Garage/profile")
    print("Level Zero contract failures: ",failures)
    garage.free()
    quit(1 if failures else 0)
