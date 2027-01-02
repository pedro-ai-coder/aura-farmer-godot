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

const Policy = preload("res://tests/survival_review_policy.gd")
var pressed_keys := {}
var goals := {}
var exposure := {}
var last_hit := ""
var carry := Vector2.ZERO

func steer(direction: Vector2) -> void:
    # Resolve sixteen headings onto real WASD combinations.
    var wanted := direction+carry if direction!=Vector2.ZERO else Vector2.ZERO
    var actual := Vector2.ZERO
    if wanted.length()>0.45:
        actual = Vector2.from_angle(snappedf(wanted.angle(),PI/4)).round()
    carry = wanted-actual.normalized()
    var keys := {KEY_D:actual.x>0,KEY_A:actual.x<0,KEY_W:actual.y<0,KEY_S:actual.y>0}
    for code in keys:
        if pressed_keys.get(code,false)!=keys[code]: key(code,keys[code])
    pressed_keys=keys

func strategic_input(g) -> void:
    var center := Vector2(740,620)
    var radii := Vector2(370,205)
    var patrol := center+Vector2.from_angle(((g.player_pos-center)/radii).angle()+0.65)*radii
    var goal := Policy.goal(g,patrol)
    goals[goal.kind]=goals.get(goal.kind,0)+1
    steer(Policy.movement(g,goal))
    var target := Policy.aim_target(g)
    if Policy.should_use_flex(g,target): tap(KEY_SPACE)

func choose(g) -> int:
    var best := -1
    var index := 0
    var options := []
    for i in g.selection.size():
        var c: Dictionary = g.selection[i]
        var score: int = {"homie-check":106,"big-chad":103,"so-back":92,"built-different":88,"six-to-seven":83,"no-u":81,"caught-4k":77,"no-cap-streak":74,"let-him-cook":71}.get(c.id,45)
        if c.type=="passive" and c.level>1: score-=10
        if c.type=="weapon": score=99 if c.id in ["brainrot-feed","ratio-blaster","touch-grass"] else 86
        if c.type=="mastery": score=96 if c.level<=3 else 84
        if c.type=="evolve": score=100 if c.id==g.hero.starter else 85
        if c.type=="branch": score=100 if c.branch==(2 if c.id in ["touch-grass","chad-hands","cope-shield"] else 1) else 0
        if c.type=="recover" and g.hp<g.max_hp*0.5: score=95
        options.append("%s.%s.%d=%d"%[c.id,c.type,c.get("branch",c.level),score])
        if score>best:
            best=score
            index=i
    print("%.2f L%d "%[g.run_time,g.level],options," pick ",index+1)
    return index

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
    var strategic := args.has("--strategic")
    if not args.is_empty() and args[0]!="--strategic":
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
            if strategic:
                strategic_input(g)
            else:
                var direction: Key = [KEY_D,KEY_S,KEY_A,KEY_W][int(g.run_time/1.5)%4]
                if direction != held:
                    if held != KEY_NONE: key(held,false)
                    held = direction
                    key(held,true)
                if g.aura >= 100 and g.flex_lock <= 0: tap(KEY_SPACE)
        elif g.mode in ["choice","replace"]:
            if strategic: steer(Vector2.ZERO)
            if frame%4 == 0: tap(KEY_1+choose(g) if strategic else KEY_1)
            elif frame%4 == 2: tap(KEY_ENTER)
        if started:
            if strategic and previous>g.hp:
                for id in g.exposure:
                    if g.exposure[id]>exposure.get(id,0): last_hit=id
                exposure=g.exposure.duplicate()
            loss += maxf(0,previous-g.hp)
            previous = g.hp
        if g.mode in ["lost","won"] or frame==17999 or (not started and frame>500):
            print("end ",g.mode," active ",g.run_time," wave ",g.wave," net HP drops ",loss," boss ",g.boss_spawned," flex ",g.run_metrics.flexes," kills ",g.kills)
            print(g.weapons,g.passives)
            print("pre ",trace.finish().hex_encode())
            print(g.result," damage sources ",g.exposure," boss damage ",g.boss_damage)
            if not g.mode in ["lost","won"]: quit(1);return
            if strategic:
                print("goals ",goals," recovery ",g.recovery_counts," station ",g.safe_spot_uses," healed ",g.run_metrics.healing," absorbed ",g.run_metrics.protection," last HP-loss frame source ",last_hit)
                steer(Vector2.ZERO)
            else: key(held,false)
            await process_frame
            g.retry_button.grab_focus()
            tap(KEY_ENTER)
            await process_frame
            await process_frame
            print("retry ",g.mode," ",g.weapons.size()," ",g.deck.drafts)
            quit(0 if g.mode=="playing" and g.weapons.size()==1 and g.deck.drafts==0 else 1)
            return
