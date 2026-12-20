extends SceneTree
const Scenario = preload("res://tests/passive_vfx_lab/scenario_builds.gd")
const Recorder = preload("res://tests/passive_vfx_lab/qa_recorder.gd")
class Fixture extends "res://scripts/solo_run.gd":
    func _save_profile() -> void: pass
    func _load_profile() -> void: profile = ProfileStoreScript.defaults()
    func qa_context() -> Dictionary:
        return {"session_type":"synthetic_scenario","scenario_id":combat_lab.passive,"candidate":combat_lab.candidate}

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
    var g = Fixture.new()
    root.add_child(g)
    g.set_process(false)
    var lab = g.map_select.combat_controls
    if not g.combat_review():
        g.start_run(0)
        assert(lab == null and g.combat_v2 == null)
        print("PASS isolated")
        quit()
        return
    var recorder = Recorder.new()
    for kit in 3:
        g.open_map_select(kit)
        g.map_select._select(g.map_select.choices.keys()[0])
        assert(lab.options.size() > 5)
        lab.passive = lab.options[1]
        lab._launch()
        for code in lab.options.slice(1,5):
            lab.passive = code
            for n in [451,452]:
                lab.scenario_seed = n
                lab.dense = n == 452
                for candidate in [false,true]:
                    lab.candidate = candidate
                    g.start_run(kit)
                    assert((g.combat_v2 != null) == candidate)
                    assert(Scenario.valid_build(g,g.hero.id,{"weapons":g.weapons,"passives":g.passives}))
                    assert(g.legendary_spent and g.passives.size()==5 and g.weapons.size()==3)
                    recorder.start(g,{"commit":OS.get_environment("BUILD_SHA")})
                    if code != "T4": g._use_flex()
                    var start := Time.get_ticks_usec()
                    for i in 720:
                        g._advance(1.0/60)
                    var stats = {"id":code,"seed":n,"v2":candidate,"ms":(Time.get_ticks_usec()-start)/1000.0,
                        "damage":g.run_metrics.damage,"weapons":lab.damage,"casts":g.weapon_activations,"hits":g.primary_hits,
                        "heal":g.run_metrics.healing,"absorbed":g.run_metrics.protection,"waste":lab.waste,"flex":g.run_metrics.flex_damage,
                        "procs":g.combat_v2.procs if candidate else {}}
                    assert(g.mode=="playing" and g.primary_hits>0)
                    recorder.event(g,"combat_result",stats)
                    recorder.stop(g)
                    print("PAIR ",JSON.stringify(stats))
        lab.key(KEY_C)
        assert(g.combat_v2==null and g.primary_hits==0)
        g._return_to_menu()
    print("PASS 48 paired fixture runs")
    quit()
