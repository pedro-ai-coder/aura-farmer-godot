extends RefCounted
## COMBAT_V2_EXPERIMENTAL. Run-local and driven exclusively by active time.
const GUIDE := {
    "no-cap":"Pierce a line. Targets after the first take 25% more primary damage.",
    "keyboard-warrior":"Connect two pairs, then sweep 180° with longer reach and 40% more power.",
    "let-him-cook":"Five stacks fuel a full-circle Keyboard Warrior finisher. Spend the heat and rebuild.",
    "cope-shield":"Spend Cope guard to power the next pulse. That pulse restores 25% less shield.",
    "absolute-cinema":"Flex • primaries hit 30% harder but incoming damage rises 25%.",
    "w-squad":"After Flex starts, land 3 primaries to heal 3% HP. Twice per 6s window.",
    "w-wifi":"Stand in the zone for haste and two angled side shots on projectile attacks.",
    "aura-viral":"Move during the 5s Flex boost to charge your next primary. Up to 3 charges.",
    "so-back":"Below 30% HP, land hits to bring the five recovery ticks forward."
}
var travel := 0.0
var charges := 0
var squad_hits := 0
var rally_next := 0.0
var return_cast := false
var powered := false

func start_flex() -> void:
    travel = 0.0
    charges = 0
    squad_hits = 0

func move(g, distance: float) -> void:
    if g.run_time < g.passive_timers.get("viral_until",0.0) and charges<3:
        travel = minf(100.0,travel+distance)

func cinema(g) -> bool:
    return g.flex_time>0 and g._passive_level("absolute-cinema")>0

func primary_scale(g) -> float:
    var factor := 1.30 if cinema(g) else 1.0
    powered = travel>=100 and charges<3 and g.run_time<g.passive_timers.get("viral_until",0.0)
    if powered:
        travel = 0
        charges+=1
        factor += 0.35+0.15*g._passive_level("aura-viral")
        mark(g,"VIRAL")
        if g.combat_lab!=null: g.combat_lab.proc("Momentum")
    return factor

func fan(g,id: String,heading: Vector2,power: float,reach: float) -> void:
    var t: Dictionary = g.passive_timers
    if g.run_time>=t.get("wifi_until",0.0) or g.player_pos.distance_to(t.wifi_center)>160: return
    # Deliberately secondary. No Streak, Verdict, passive counters or fan recursion.
    for sign_value in [-1,1]:
        g._queue_player_shot(id,heading.rotated(0.31*sign_value),power*0.32,reach*0.85,1,false,0.04)
    if g.combat_lab!=null: g.combat_lab.proc("Split")

func successful(g) -> void:
    var t: Dictionary = g.passive_timers
    if g.run_time<t.get("w_squad_until",0.0) and squad_hits<6:
        squad_hits+=1
        if squad_hits%3==0:
            g._heal_player(g.max_hp*0.03*g.SoloPassiveRulesScript.support_scale(g.passives),"w-squad")
            if g.combat_lab!=null: g.combat_lab.proc("Rally")
    if t.get("so_back_remaining",0)>0 and g.run_time>=rally_next:
        # Advance one existing installment. Keep the original total healing budget.
        t.so_back_next = minf(t.so_back_next,g.run_time)
        rally_next = g.run_time+0.35

const GOLD := Color("ffda58")
const MINT := Color("5effd3")
const PINK := Color("ff83cc")
const INK := Color("17132e")
const CHAIN_WINDOW := 1.15
const RETURN_WINDOW := 2.25
const LANE_BONUS := 0.25
var beats := 0
var beat_until := 0.0
var return_until := 0.0
var procs := {}

func mark(g, title: String) -> void:
    procs[title] = int(procs.get(title,0))+1
    if g.combat_lab != null and title in ["SWEEP 180°","RETURN +25%","LANE +25%","Overheat"]:
        g.combat_lab.proc(title.get_slice(" ",0))

func emit(g, id: String, streak: bool) -> void:
    if streak:
        mark(g,"FIFTH +10%" if id == "brainrot-feed" else "FIFTH +10%%  /  +%d PIERCE" % g._passive_level("no-cap-streak"))
    if g.flex_time > 0 and g._passive_level("absolute-cinema") > 0:
        procs["cinema emissions"] = int(procs.get("cinema emissions",0))+1

func projectile(g, shot: Dictionary) -> float:
    if shot.id == "no-cap" and shot.primary and shot.hit.size() >= 2:
        if shot.hit.size() == 2: mark(g,"LANE +25%")
        return 1.0+LANE_BONUS
    return 1.0

func connected(g, id: String) -> void:
    if id != "keyboard-warrior": return
    beats = 1 if g.run_time >= beat_until else mini(2,beats+1)
    beat_until = g.run_time+CHAIN_WINDOW

func absorb(g) -> void:
    return_until = g.run_time+RETURN_WINDOW

func area(g, id: String) -> Dictionary:
    var boost := {"power":1.0,"arc":0.0,"radius":1.0}
    return_cast = false
    if id=="keyboard-warrior" and g.cook_stacks>=5 and g.run_time<g.cook_expires and g._passive_level("let-him-cook")>0:
        g.cook_stacks = 0
        g.cook_expires = 0.0
        beats = 0
        boost.arc = 360.0
        boost.radius = 1.45
        boost.power = 1.55
        mark(g,"Overheat")
    elif id == "keyboard-warrior" and beats == 2 and g.run_time < beat_until:
        beats = 0
        boost.arc = 180.0
        boost.radius = 1.25
        boost.power = 1.4
        mark(g,"SWEEP 180°")
    elif id == "cope-shield" and g.run_time < return_until:
        return_until = 0.0
        boost.power = 1.25
        return_cast = true
        mark(g,"RETURN +25%")
    return boost

func label(g, line: int, value: String, tint: Color) -> void:
    var font: Font = g.Typography.font("hud_secondary")
    var at: Vector2 = g.player_pos+Vector2(-130,56+18*line)
    g.draw_string_outline(font,at,value,HORIZONTAL_ALIGNMENT_CENTER,260,15,5,INK)
    g.draw_string(font,at,value,HORIZONTAL_ALIGNMENT_CENTER,260,15,tint)

func tempo(g) -> String:
    var t: Dictionary = g.passive_timers
    var viral: bool = g.run_time < t.get("viral_until",-1)
    var zone: bool = g.run_time < t.get("wifi_until",-1)
    if not viral and not zone: return ""
    var inside: bool = zone and g.player_pos.distance_to(t.wifi_center) <= 160
    if not inside and not viral: return "WI-FI  /  OUTSIDE"
    var a: int = 6+6*g._passive_level("aura-viral") if viral else 0
    var b: int = 4+4*g._passive_level("w-wifi") if inside else 0
    var source := "VIRAL" if a >= b else "WI-FI"
    return "%s +%d%% RATE%s" % [source,maxi(a,b),"  /  BEST" if viral and inside else ""]

func draw(g) -> void:
    var now: float = g.run_time
    # The recovered ink director owns weapon trails, shields and burst art.
    if g.cook_stacks>=5 and now<g.cook_expires and g.weapons.any(func(w): return w.id=="keyboard-warrior"):
        label(g,0,"OVERHEAT",GOLD)
    elif now < beat_until and beats==2:
        label(g,0,"SWEEP READY",GOLD)
    elif now < return_until: label(g,0,"RETURN READY",MINT)
    elif now < g.passive_timers.get("viral_until",0.0) and charges<3:
        label(g,0,"VIRAL   %d%%" % int(travel),MINT)
    elif g._passive_level("no-cap-streak")>0 and g.directional_hits%5==4:
        label(g,0,"NEXT  /  FIFTH",GOLD)
