extends SceneTree

var errors := 0
var g
func _initialize(): call_deferred("verify")

func poll(at: float, expected: int) -> void:
    g.run_time = at
    var f = g.passive_feedback
    f.synchronize(g)
    var shown = f.statuses.get("aura-viral",{}).get("short","-")
    var notices := []
    for row in [f.current]+f.pending:
        if row.get("id")=="aura-viral": notices.append(row.detail)
    print(at," charges=",g.passive_timers.viral_hits," status=",shown," notices=",notices)
    if g.passive_timers.viral_hits!=expected or shown!=(str(expected) if expected else "-"): errors+=1
    if notices.size()>1: errors+=1
    for line in notices:
        if line!=("Empowered attacks left: %d"%expected if expected else "Bonus ended"): errors+=1

func verify():
    g = preload("res://scripts/remix/run.gd").new()
    root.add_child(g)
    g.set_process(false)
    g.start_run(1)
    g.passives.append({"id":"aura-viral","level":1,"rarity":"common"})
    g._spawn_enemy("boss",{"pos":g.player_pos+Vector2.RIGHT*80})
    var enemy = g.enemies[0]
    g.aura=100
    g._use_flex()
    poll(0,3)
    poll(0.11,3)
    var pair := {}
    g._weapon_hit(enemy,1,false,pair)
    poll(0.12,3)
    g._weapon_hit(enemy,1,true,pair)
    g._weapon_hit(enemy,1,true,pair)
    poll(0.14,2)
    poll(0.3,2)
    g.flex_time=0
    poll(8,2)
    g._weapon_hit(enemy,1,true,{})
    poll(8.2,1)
    g._weapon_hit(enemy,1,true,{})
    poll(8.25,0)
    poll(8.5,0)
    if g.passive_feedback.current.get("detail")!="Bonus ended": errors+=1
    poll(11,0)
    poll(11.2,0)
    if not g.passive_feedback.current.is_empty() or not g.passive_feedback.pending.is_empty(): errors+=1
    print("errors ",errors)
    quit(int(errors>0))
