extends SceneTree
const Recorder = preload("res://tests/passive_vfx_lab/qa_recorder.gd")
class ReviewGame extends "res://scripts/solo_run.gd":
    func _load_profile() -> void: profile = ProfileStoreScript.defaults()
    func _save_profile() -> void: pass
    func qa_context() -> Dictionary:
        return {"session_type":"lab","scenario_id":combat_lab.SCENARIOS[combat_lab.scenario],"candidate":combat_lab.candidate}

var g
var lab
var output := ""
var errors := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
    if not ok:
        errors+=1
        push_error(label)

func photo(id: String) -> void:
    if output.is_empty(): return
    g._update_text()
    g.clean_cut_skin.refresh()
    g.queue_redraw()
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(output+"/"+id+".png")==OK,id)

func run() -> void:
    var args := OS.get_cmdline_user_args()
    if args.has("--capture"):
        output = args[args.find("--capture")+1]
        DirAccess.make_dir_recursive_absolute(output)
    root.size = Vector2i(1280,720)
    g = ReviewGame.new()
    root.add_child(g)
    g.set_process(false)
    g.clean_cut_skin.set_process(false)
    lab = g.map_select.combat_controls
    var initial: Dictionary = g.profile.duplicate(true)
    for kit in 3:
        g.open_map_select(kit)
        g.map_select._select(g.SoloMaps.RUIN_ALLEY)
        lab.passive = "absolute-cinema"
        lab.candidate = true
        lab.scenario = 0
        if kit==0:
            var e = lab.editor
            e.open()
            e._load(2)
            e._level(1)
            e._tier(1)
            check(e.slots[1].level==2 and e.slots[1].rarity=="rare","editor level and tier")
            e._choose(e.candidates[1].find("w-squad")+1,3)
            check(e.slots[3].id=="no-cap-streak","duplicate legendary")
            e._choose(e.candidates[1].find("w-wifi")+1,6)
            await photo("editor")
            e._apply(true)
            check(g.weapons[1].level==2 and g._passive_level("w-wifi")==1,"custom commit")
            lab.key(KEY_F)
            lab.passive = "absolute-cinema"
        lab._launch()
        check(g.signature!=null and g.weapon_presentation.style!=null and g.passive_feedback.has_method("emitted"),"identity missing")
        g._use_flex()
        var hp_before: float = g.hp
        if kit==0:
            g._deal_damage_to_player(8)
            check(is_equal_approx(g.hp,hp_before-10),"Cinema risk")
            lab.key(KEY_R)
            g._use_flex()
        var payoff := -1
        for frame in 381:
            g._process(1.0/60)
            if frame==6: await photo("hero%d-entry"%kit)
            if frame==[53,68,126][kit]: await photo("hero%d-candidate"%kit)
            if payoff<0 and g.hero_state.flex_finisher: payoff=frame
            if payoff>=0 and frame==payoff+6: await photo("hero%d-payoff"%kit)
        check(payoff>0 and g.run_metrics.flex_finishers==1,"signature payoff")
        lab.key(KEY_B)
        check(g.aura==100 and g.flex_lock==0,"refill")
        lab.key(KEY_C)
        check(g.signature!=null and g.combat_v2==null and g.primary_hits==0,"shared presentation")
        lab.key(KEY_TAB)
        g._process(0.1)
        check(g.run_time==0.0 and lab.last.hits>0,"comparison freeze")
        lab.key(KEY_TAB)
        lab.candidate = true
        lab.passive = ["R4","M4","T4"][kit]
        lab.scenario = 7 if kit==2 else 0
        g.start_run(kit)
        if kit!=2: g._use_flex()
        for frame in 310:
            if kit==0: g.touch_direction = Vector2.DOWN if frame<40 else Vector2.ZERO
            g._process(1.0/60)
            if frame==[76,20,45][kit]: await photo("passive%d"%kit)
        if kit==0:
            check(g.combat_v2.charges>0 and lab.triggers.get("Split",0)>0,"mobile and stationary")
            check(g.primary_hits<=g.directional_hits,"fan proc leak")
        if kit==1: check(lab.triggers.get("Rally",0)==2 and g.run_metrics.healing>0,"sustain cap")
        if kit==2: check(g.run_metrics.healing>0 and lab.triggers.has("too-sigma"),"recovery")
        if kit==1:
            lab.passive="M1"
            g.start_run(kit)
            for i in 240:
                g._process(1.0/60)
                if i==90: await photo("combo")
            check(g.combat_v2.procs.has("Overheat"),"Cook finisher")
        if output.is_empty():
            for s in 9:
                lab.scenario=s
                lab.passive=["R4","M1","T1"][kit]
                var baseline_layout: Array = []
                for v in [false,true]:
                    lab.candidate=v
                    g.start_run(kit)
                    var layout: Array = g.enemies.map(func(enemy):return [enemy.kind,enemy.pos,enemy.hp,enemy.shield])
                    if v: check(layout==baseline_layout,"seed parity")
                    else: baseline_layout=layout
                    if s!=8: check(not layout.is_empty(),"spawn")
                    if s==4: check(g.enemies[0].elite and g.enemies[0].shield>0,"elite")
                    if s==5: check(g.boss_spawned and g.enemies[0].kind=="boss","boss")
                    var recorder = Recorder.new()
                    recorder.start(g,{"commit":OS.get_environment("BUILD_SHA")})
                    if s!=7: g._use_flex()
                    for i in 720:
                        if g.mode!="playing": break
                        g.touch_direction = Vector2.from_angle(i/43.0)*0.45
                        g._advance(1.0/60)
                    var result: Dictionary = lab.snapshot()
                    result.merge({"scenario":s,"kit":kit,"kills":g.kills,"hp":g.hp,"seed":lab.scenario_seed})
                    recorder.event(g,"scenario_result",result)
                    recorder.stop(g)
                    print("SCENARIO ",JSON.stringify(result))
        else:
            lab.scenario=2
            lab.passive=["R4","M1","T1"][kit]
            lab.candidate=false
            g.start_run(kit)
            g._use_flex()
            for i in 240: g._process(1.0/60)
            lab.key(KEY_C)
            g._use_flex()
            for i in 240:
                g._process(1.0/60)
                if i==98: await photo("horde%d"%kit)
            lab.key(KEY_TAB)
            if kit==1: await photo("comparison")
            lab.key(KEY_TAB)
        g._return_to_menu()
        check(g.profile==initial,"profile isolation")
    print("RECOVERY errors=",errors)
    quit(1 if errors else 0)
