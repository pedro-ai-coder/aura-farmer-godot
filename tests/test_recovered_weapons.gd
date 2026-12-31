extends SceneTree
func _initialize() -> void:
    call_deferred("verify")

func verify() -> void:
    var g = load("res://scenes/main.tscn").instantiate()
    root.add_child(g)
    g.set_process(false)
    var kits := [["ratio-blaster"],["keyboard-warrior","ban-hammer","touch-grass"],["cope-shield","chad-hands","personal-space"]]
    for appearance in ["original","female"]:
        for i in 3:
            for id in kits[i]:
                g.hero_appearance = appearance
                g.start_run(i)
                g.player_pos = Vector2(700,550)
                g.rng.seed = 451
                g.manual_aim = true
                g.aim_point = Vector2(900,550)
                g.weapons.clear()
                g.weapons.append({"id":id,"level":1,"rarity":"common","timer":0.0})
                if i == 1: g.passives.append({"id":"let-him-cook","level":1,"rarity":"common"})
                g._spawn_enemy("npc",{"pos":Vector2(750,550)})
                var e = g.enemies.back()
                e.hp = 10000.0
                e.max = e.hp
                g._fire_weapons(0.01)
                for t in [0.0,0.08,0.12,0.18,0.30,0.38]:
                    g.run_time = t
                    g._step_weapon_areas()
                    if t == 0.08: g._step_player_shots(t)
                    g.weapon_presentation.synchronize(g.weapon_areas,g.player_shots,t)
                    g.queue_redraw()
                    await process_frame
                    await process_frame
                    print([appearance,id,t,e.hp,e.pos,g.rng.state,g.aura,g.weapon_shields,g.cook_stacks,g.cook_expires,g.weapon_areas.size(),g.player_shots.size(),g.weapon_presentation.emitted_contacts])
                if e.hp >= 10000 or g.weapon_presentation.emitted_contacts == 0:
                    push_error(id)
                    quit(1)
                    return
                if i == 1:
                    for j in 5: g._primary_activation(e.pos)
                    if g.cook_stacks != 5 or g.cook_expires != g.run_time+3.0:
                        quit(1)
                        return
                    g.queue_redraw()
                    await process_frame
                    await process_frame
    g.queue_free()
    quit()
