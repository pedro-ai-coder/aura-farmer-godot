extends SceneTree
## Use -- --combat-review [--capture ABSOLUTE_DIRECTORY] on the editor binary.
const Trace = preload("res://tests/frame_pacing/state_trace.gd")
var failures: Array[String] = []
var output := ""
var g

func _initialize() -> void:
    call_deferred("verify")

func check(ok: bool, why: String) -> void:
    if not ok: failures.append(why)

func capture(name: String) -> void:
    if output.is_empty(): return
    g._update_text()
    g.clean_cut_skin.refresh()
    g.queue_redraw()
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(output+"/"+name+".png") == OK,name)

func trace() -> PackedByteArray:
    var values: Array = [g.rng.state,g.hero,g.hero_appearance]
    for key in Trace.KEYS: values.append(g.get(key))
    return var_to_bytes(values)

func verify() -> void:
    var args := OS.get_cmdline_user_args()
    if args.has("--capture"):
        output = args[args.find("--capture")+1]
        DirAccess.make_dir_recursive_absolute(output)
    root.size = Vector2i(1280,720)
    g = load("res://scenes/main.tscn").instantiate()
    root.add_child(g)
    g.set_process(false)
    g.clean_cut_skin.set_process(false)
    var profile: Dictionary = g.profile.duplicate(true)
    if not g.combat_review():
        check(g.map_select.combat_controls == null,"Lab leaked")
        g.start_run(0)
        check(g.signature == null and g.weapon_presentation.style == null,"Candidate leaked")
    else:
        for i in 6:
            var kit := i%3
            g.hero_appearance = "original" if i < 3 else "female"
            g.open_map_select(kit)
            g.map_select._select(g.SoloMaps.RUIN_ALLEY if i < 3 else g.SoloMaps.MSG_FACTORY)
            var lab = g.map_select.combat_controls
            lab.dense = i >= 3
            lab.passive = "absolute-cinema" if i < 3 else "mix"
            lab.candidate = true
            lab._labels()
            if i == 0: await capture("setup")
            var reference := []
            for candidate in [true,false]:
                if candidate: lab._launch()
                else: lab.key(KEY_B)
                check(g.combat_lab == lab and g.aura == 100 and (g.signature != null) == candidate,"Opt-in")
                g.profile.settings.reducedMotion = i == 4
                g._use_flex()
                var seen := false
                for frame in 381:
                    g._process(1.0/60)
                    if frame == 30:
                        var before := trace()
                        g._toggle_pause()
                        g._process(0.20)
                        g._toggle_pause()
                        check(before == trace(),"Pause drift")
                    if candidate: reference.append(trace())
                    else: check(reference[frame] == trace(),"Parity %d/%d" % [i,frame])
                    if frame == 6 and candidate: await capture("hero%d-entry"%i)
                    if frame == [53,68,126][kit]: await capture("hero%d-%s"%[i,"candidate" if candidate else "baseline"])
                    if candidate and not seen and g.hero_state.flex_finisher:
                        seen = true
                        print("PAYOFF ",i," ",frame," ",g.hero_state," damage=",g.run_metrics.flex_damage)
                    if candidate and g.hero_state.flex_finisher and frame == [205,276,336][kit]:
                        await capture("hero%d-payoff"%i)
                check(g.run_metrics.flex_finishers == 1 and g.run_metrics.flex_damage > 0,"Payoff %d"%i)
                check(g.flex_time == 0 and g.flex_lock > 0,"Expiry")
                if kit == 1: check(g.hero_state.flex_beats == 6,"Beats")
                if kit == 2: check(g.hero_state.flex_slams == 3 and g.hero_state.flex_absorbed > 0,"Slams")
            lab.key(KEY_R)
            check(g.aura == 100 and g.flex_time == 0 and g.run_metrics.flexes == 0,"Retry")
            g._finish(i%2==0)
            g._return_to_menu()
            check(g.profile == profile and g.combat_lab == null,"Profile isolation")
        for kit in 3:
            g.open_map_select(kit)
            g.map_select._select(g.SoloMaps.RUIN_ALLEY)
            var lab = g.map_select.combat_controls
            lab.dense = false
            lab.candidate = true
            for id in lab.roles:
                lab.weapon = id
                lab.passive = ["no-cap-streak","let-him-cook","big-chad"][kit]
                if g.combat_lab == null: lab._launch()
                else: lab.key(KEY_R)
                check(g.weapons.size() == 1 and g.weapons[0].id == id,"Weapon "+id)
                for frame in 60:
                    g._process(1.0/60)
                    if frame == (32 if id == "brainrot-feed" else 23 if id == "ban-hammer" else 3): await capture(id)
                check(g.run_metrics.damage > 0,"Contact "+id)
            for id in lab.options:
                if id in ["","mix"]: continue
                lab.passive = id
                lab.key(KEY_R)
                check(g._passive_level(id) == 1,"Passive "+id)
                g._use_flex()
                for frame in 36: g._process(0.1)
            g._return_to_menu()
            check(g.profile == profile,"Fixture profile")
        g.start_run(0)
        check(g.signature != null and g.combat_lab == null and g.aura == 0,"Default ordinary candidate")
    g.queue_free()
    if failures.is_empty(): print("PASS combat configuration and targeted regressions")
    else:
        for message in failures.slice(0,8): push_error(message)
    quit(0 if failures.is_empty() else 1)
