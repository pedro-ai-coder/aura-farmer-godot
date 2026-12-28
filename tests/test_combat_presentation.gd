extends SceneTree
## Presentation follows resolved Solo events. No alternate combat rules.
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("verify")

func check(ok: bool, message: String) -> void:
    if not ok: failures.append(message)

func verify() -> void:
    var game = load("res://scenes/main.tscn").instantiate()
    root.add_child(game)
    game.set_process(false)
    for index in [0,1,2]:
        for appearance in ["original","female"]:
            game.hero_appearance = appearance
            game.start_run(index)
            var original: bool = appearance == "original"
            check(game.weapon_presentation.sigma_feed == (original and index == 0),"Feed identity")
            check((game.signature != null) == (original and index != 0),"Flex identity")
            if not original: continue
            game.player_pos = Vector2(700,550)
            game.weapons.clear()
            game._spawn_enemy("npc",{"pos":Vector2(760,550)})
            var enemy: Dictionary = game.enemies.back()
            enemy.hp = 10000.0
            enemy.max = 10000.0
            game.manual_aim = true
            game.aim_point = Vector2(900,550)
            if index == 0:
                game.weapons.append({"id":"brainrot-feed","level":1,"rarity":"common","timer":0.0})
                game._fire_weapons(0.01)
                var area: Dictionary = game.weapon_areas.front()
                check(area.at == 0.45 and enemy.hp == 10000.0,"Feed warning")
                check(is_same(game.weapon_presentation.gestures[0].model,area),"Live area")
                game.run_time = 0.45
                game._step_weapon_areas()
                check(enemy.hp == 9935.0 and game.weapon_presentation.impacts[0].id == "brainrot-feed","Feed contact")
                continue
            game.aura = 100
            game._use_flex()
            var cool: bool = index == 1
            check(game.signature.CELS.get_size() == Vector2(800,480),"Ink grid")
            for age in ([0.35,4.5] if cool else [0.0,5.5]):
                game.run_time = age
                game.flex_age = age
                game.flex_time = game.hero.duration-age
                game._step_signature_flex()
                var final_hit: bool = age > 4.0
                var strike: Dictionary = game.signature.strike
                check(strike.hit and strike.at == age and strike.final == final_hit,"Resolved strike")
                check(strike.origin == game.hero_state.flex_outline.origin,"Resolver origin")
                var before: Dictionary = game.hero_state.duplicate(true)
                var rng_state: int = game.rng.state
                for reduced in [false,true]:
                    var context := {"reduced_motion":reduced}
                    game.signature.pose(game,context)
                    check(context.combat_cell == (54 if cool else 55),"Impact exposure")
                    check(context.has("combat_lean") == not reduced,"Reduced motion")
                check(game.hero_state == before and game.rng.state == rng_state,"Read-only pose")
                if final_hit:
                    check(game.signature.hud(game) == ("ENTER" if cool else "GIGA"),"Finisher")
    game.queue_free()
    for message in failures: push_error(message)
    if failures.is_empty(): print("PASS: Feed, CTRL + CHAOS and Rampage presentation, appearance isolation and reduced motion")
    quit(0 if failures.is_empty() else 1)
