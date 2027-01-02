extends SceneTree

func key(code: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)

func tap(code: Key) -> void:
    key(code,true)
    key(code,false)

func _initialize() -> void:
    call_deferred("play")

func play() -> void:
    var menu = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(menu)
    await process_frame
    await process_frame
    menu.buttons[1].grab_focus()
    tap(KEY_ENTER)
    await process_frame
    await process_frame
    var garage = menu.garage
    await process_frame
    await process_frame
    var args := OS.get_cmdline_user_args()
    if not args.is_empty():
        garage.select_button.grab_focus()
        tap(KEY_ENTER)
        await process_frame
        await process_frame
        garage.hero_cards[int(args[0])].grab_focus()
        tap(KEY_ENTER)
        await process_frame
        await process_frame
    garage.play_button.grab_focus()
    tap(KEY_ENTER)
    var g = garage.game
    await process_frame
    await process_frame
    g.map_select.choices[&"ruin-alley"].grab_focus()
    tap(KEY_ENTER)
    await process_frame
    await process_frame
    g.map_select.start.grab_focus()
    tap(KEY_ENTER)
    await process_frame
    await process_frame
    tap(KEY_ESCAPE)
    var held: Key = KEY_NONE
    var loss := 0.0
    var previous := 0.0
    var started := false
    var trace := HashingContext.new()
    trace.start(HashingContext.HASH_SHA256)
    for frame in 18000:
        await process_frame
        if g.mode == "playing":
            if not started:
                started = true
                previous = g.hp
                print("start ",g.hero.id," ",g.rng.seed," ",g.map_id)
            if not g.boss_spawned:
                trace.update(var_to_bytes([g.run_time,g.rng.state,g.player_pos,g.hp,g.wave,g.total_xp,g.kills]))
            var direction: Key = [KEY_D,KEY_S,KEY_A,KEY_W][int(g.run_time/1.5)%4]
            if direction != held:
                if held != KEY_NONE: key(held,false)
                held = direction
                key(held,true)
            if g.aura >= 100 and g.flex_lock <= 0: tap(KEY_SPACE)
        elif g.mode in ["choice","replace"]:
            if frame%4 == 0: tap(KEY_1)
            elif frame%4 == 2: tap(KEY_ENTER)
        if started:
            loss += maxf(0,previous-g.hp)
            previous = g.hp
        if g.mode in ["lost","won"] or frame==17999 or (not started and frame>500):
            print("end ",g.mode," active ",g.run_time," wave ",g.wave," net HP drops ",loss," boss ",g.boss_spawned," flex ",g.run_metrics.flexes," kills ",g.kills)
            print(g.weapons,g.passives)
            print("pre ",trace.finish().hex_encode())
            print(g.result," damage sources ",g.exposure," boss damage ",g.boss_damage)
            if not g.mode in ["lost","won"]: quit(1);return
            key(held,false)
            await process_frame
            g.retry_button.grab_focus()
            tap(KEY_ENTER)
            await process_frame
            await process_frame
            print("retry ",g.mode," ",g.weapons.size()," ",g.deck.drafts)
            quit(0 if g.mode=="playing" and g.weapons.size()==1 and g.deck.drafts==0 else 1)
            return
