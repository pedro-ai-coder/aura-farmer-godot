extends RefCounted
## COMBAT_V2_EXPERIMENTAL. Run-local and driven exclusively by active time.
const GUIDE := {}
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
var caption := ""
var caption_until := 0.0
var procs := {}

func mark(g, title: String) -> void:
    procs[title] = int(procs.get(title,0))+1
    caption = title
    caption_until = g.run_time+0.52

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
    if id == "keyboard-warrior" and beats == 2 and g.run_time < beat_until:
        beats = 0
        boost.arc = 180.0
        mark(g,"SWEEP 180°")
    elif id == "cope-shield" and g.run_time < return_until:
        return_until = 0.0
        boost.power = 1.25
        boost.radius = 1.20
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
    for shot in g.player_shots:
        if shot.get("charged",false):
            g.draw_line(shot.pos-shot.direction*38,shot.pos,GOLD,4)
            g.draw_arc(shot.pos,shot.radius+5,0,TAU,24,GOLD,3)
    if now < caption_until: label(g,0,caption,GOLD)
    elif now < return_until: label(g,0,"RETURN READY",MINT)
    elif now < beat_until: label(g,0,"SWEEP READY" if beats == 2 else "COMBO 1/2",GOLD)
    elif g._passive_level("no-cap-streak") > 0 and g.directional_hits%5 == 4:
        label(g,0,"NEXT  /  FIFTH",GOLD)
    var rate := tempo(g)
    if rate != "": label(g,1,rate,MINT)
    if g.flex_time > 0 and g._passive_level("absolute-cinema") > 0:
        label(g,2,"CINEMA  /  +45% WEAPON",GOLD)
        for i in 4:
            var corner := Vector2(1 if i%2 else -1,1 if i>1 else -1)
            var p: Vector2 = g.player_pos+corner*Vector2(42,33)
            g.draw_line(p,p-Vector2(14*corner.x,0),GOLD,3)
            g.draw_line(p,p-Vector2(0,10*corner.y),GOLD,3)
    var left: float = g.passive_timers.get("w_squad_until",0.0)-now
    if left > 0:
        label(g,2,"SQUAD +10%% ATK  %.1fs" % left,MINT)
        g.draw_arc(g.player_pos,39,-PI/2,TAU*left/6-PI/2,40,MINT,3)
    var line := 3
    for id in ["so-back","too-sigma","big-chad"]:
        var remaining: float = g.weapon_shields.get(id,{}).get("remaining",0.0)
        if remaining > 0:
            var title: String = {"so-back":"BACK","too-sigma":"SIGMA","big-chad":"CHAD"}[id]
            label(g,line,"%s  /  %.1f SHIELD" % [title,remaining],PINK if id=="too-sigma" else MINT)
            line += 1
