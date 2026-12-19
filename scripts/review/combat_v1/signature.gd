extends RefCounted
## Read-only choreography. Strike/lock snapshots use the actual resolver origin
## and aim. All other frames sample Solo time, including pause and recovery.
const Ink = preload("ink.gd")
const COLORS := {"sigma":Ink.ICE,"cool-kid":Ink.BLUE,"alpha":Ink.GOLD}
const KEYS := ["Q","W","E","ALT","TAB","DEL","ENTER"]
const CUTS := [1,-1,1,-1,-1,1,1]
const LEAN := [-0.10,0.08,-0.14,0.12,-0.07,0.14,0.18]
var strike := {}
var verdict_at := -INF
var verdict_pos := Vector2.ZERO
var confirmed_at := -INF
var lock_at := -INF
var absorption_at := -INF
var ready_at := -INF
var was_ready := false
var successful := 0

func play(g, id: String) -> void:
    if g.combat_audio != null and g.mode == "playing":
        g.combat_audio.play_event(id,g.run_time,4)

func sync(g) -> void:
    if g.mode != "playing": return
    var ready: bool = g.aura >= 100 and g.flex_lock <= 0 and g.flex_time <= 0
    if ready and not was_ready:
        ready_at = g.run_time
        play(g,"ready_"+g.hero.id)
    was_ready = ready

func start(g) -> void:
    strike.clear()
    successful = 0
    was_ready = false
    play(g,"entry_"+g.hero.id)
    if g.hero.id == "sigma": lock(g)

func lock(g) -> void:
    if g.sigma_target.is_empty(): return
    lock_at = g.run_time
    play(g,"acquire")

func confirm(g, point: Vector2) -> void:
    if g.hero_state.flex_finisher: return
    confirmed_at = g.run_time
    if g.hero_state.verdict_count == 3:
        verdict_at = g.run_time
        verdict_pos = point
        play(g,"verdict")
    else:
        play(g,"confirm_"+str(g.hero_state.verdict_count))

func absorb(g) -> void:
    absorption_at = g.run_time
    play(g,"brace")

func resolve(g, geometry: Dictionary, hit: bool) -> void:
    strike = geometry.duplicate()
    strike.at = g.run_time
    strike.hit = hit
    strike.final = g.hero_state.flex_finisher
    if g.hero.id == "cool-kid":
        strike.index = 6 if strike.final else g.hero_state.flex_beats-1
        if hit and not strike.final: successful |= 1 << int(strike.index)
        if hit: play(g,"enter" if strike.final else "tap_"+str(strike.index))
    else:
        strike.index = 3 if strike.final else g.hero_state.flex_slams-1
        if hit: play(g,"shock" if strike.final else "slam_"+str(strike.index))

func hud(g) -> String:
    if g.hero.id == "sigma": return "%d / 3" % g.hero_state.get("verdict_count",0)
    if g.hero.id == "cool-kid": return "%d / 6" % g.hero_state.get("flex_success",0)
    return "+%d%%" % roundi(minf(50,200*g.hero_state.get("flex_absorbed",0.0)/g.max_hp))

## Pose numbers refer to the unmodified individual sheets. Rotation and
## compression are keyed about the existing foot pivot, never the actor origin.
func pose(g, context: Dictionary) -> void:
    if g.flex_time <= 0 or g.mode in ["won","lost"]: return
    var t: float = g.flex_age
    var age: float = g.run_time-strike.get("at",-INF)
    var cell := 4
    var lean := 0.0
    var height := 1.0
    if g.hero.id == "sigma":
        var hit_age: float = g.run_time-confirmed_at
        cell = 8 if t < 0.24 else 9 if hit_age < 0.11 else 10 if hit_age < 0.30 else 1
        if g.hero_appearance == "female" and cell == 1: cell = 8
        height = 0.92 if t < 0.16 else 1.04 if hit_age < 0.12 else 1.0
        lean = -0.07 if hit_age < 0.10 else 0.0
    elif g.hero.id == "cool-kid":
        var i: int = strike.get("index",0)
        var next: float = 0.35+0.70*g.hero_state.flex_beats if g.hero_state.flex_beats < 6 else 4.50
        if age < 0.24:
            cell = 9 if age < 0.115 else 10
            lean = LEAN[i] * (1.0 if age < 0.115 else 0.45)
            height = 1.07 if age < 0.085 else 0.96
        elif next > t and next-t < 0.23:
            cell = 8
            lean = -LEAN[g.hero_state.flex_beats]*0.75
            height = 0.88 if next-t < 0.10 else 0.96
        else: cell = 5 if g.visual_moving else 4
    else:
        var next: float = [0.0,2.0,4.0,5.50][g.hero_state.flex_slams]
        if age < 0.34:
            cell = 9 if age < 0.16 else 10
            height = 0.82 if age < 0.09 else 0.92 if age < 0.18 else 1.035
            lean = 0.09 if age < 0.16 else 0.03
        elif next > t and next-t < 0.34:
            cell = 8
            lean = -0.10
            height = 1.08
        else:
            cell = 4
            height = 0.94
    if g.flex_time < 0.14:
        cell = 10
        lean = 0
        height = 1
    context.combat_cell = cell
    if not context.reduced_motion:
        context.combat_scale = Vector2(1+(1-height)*0.48,height)
        context.combat_lean = lean

func ground(g) -> void:
    if g.mode in ["lost","won"] or g.flex_time <= 0: return
    var p: Vector2 = g.player_pos
    var still: bool = g.profile.settings.reducedMotion
    if g.hero.id == "sigma":
        if g.enemies.has(g.sigma_target):
            var q: Vector2 = g.sigma_target.pos
            var a := p+Vector2(0,-32)
            var b := q+Vector2(0,-20)
            g.draw_line(a,b,Color(Ink.BLACK,0.75),4)
            g.draw_dashed_line(a,b,Ink.ICE,1.6,7)
            if not still: Ink.spark(g,a.lerp(b,fmod(g.flex_age*1.9,1.0)),a.angle_to_point(b),14,Ink.WHITE)
        return
    var age: float = g.run_time-strike.get("at",-INF)
    if age < (0.46 if strike.get("final",false) else 0.32):
        var fade := 1.0-smoothstep(0.11,0.46 if strike.final else 0.32,age)
        if not strike.hit: fade *= 0.42
        if g.hero.id == "cool-kid": _combo(g,age,fade,still)
        else: _quake(g,age,fade,still)

func _combo(c: CanvasItem, t: float, fade: float, still: bool) -> void:
    var p: Vector2 = strike.origin
    var radius: float = strike.radius
    var i: int = strike.index
    var half := deg_to_rad(float(strike.arc)*0.5)
    var dir: float = strike.facing.angle()
    var start: float = dir-half*CUTS[i]
    var span: float = 2*half*CUTS[i]
    var accent := Ink.PINK if i in [1,3,5] else Ink.BLUE
    c.draw_arc(p,radius,dir-half,dir+half,36,Color(Ink.ICE,fade),2,true)
    for a in [dir-half,dir+half]:
        c.draw_line(p,p+Vector2.from_angle(a)*radius,Color(Ink.BLUE,0.56*fade),2)
    if not strike.hit: return
    var frame := 2 if still else mini(4,int(t*20))
    var cut: float = [0.38,0.78,1.0,1.0,1.0][frame]
    var weight := 33.0 if strike.final else 14.0+i*1.7
    Ink.sweep(c,p,start,span*cut,radius-3,weight+6,Color(Ink.BLACK,fade))
    Ink.sweep(c,p,start,span*cut,radius-6,weight,Color(accent,fade))
    Ink.sweep(c,p,start,span*cut,radius-8,weight*0.42,Color(Ink.WHITE,fade))
    Ink.sweep(c,p,start+span*0.13,span*cut*0.85,radius-weight-14,6,Color(Ink.BLUE,fade))
    for j in (5 if strike.final else 2+i/2):
        var u := fmod(0.17+j*0.37+i*0.14,0.84)+0.06
        var distance := radius*(0.39+0.08*(j%3)+0.08*frame)
        var at := p+Vector2.from_angle(start+span*u)*distance
        Ink.key(c,at,["/","X",">","#","!"][j],Color(accent,fade),0.17*CUTS[i]*(j-2))

func _quake(c: CanvasItem, t: float, fade: float, still: bool) -> void:
    var p: Vector2 = strike.origin
    var radius: float = strike.radius
    var i: int = strike.index
    var frame := 2 if still else mini(4,int(t*17))
    c.draw_arc(p,radius,0,TAU,64,Color(Ink.GOLD,fade),2,true)
    if not strike.hit: return
    var length: float = [0.42,0.76,0.98,0.98,0.98][frame]*radius
    var count := 12 if strike.final else 6+i
    for j in count:
        var angle := TAU*j/count+i*0.52
        var d := Vector2.from_angle(angle)
        var n := d.orthogonal()*(1 if j%2==0 else -1)
        var end := p+d*length
        var knee := p+d*length*0.57
        var crack := PackedVector2Array([p+d*19,knee+n*10,knee+d*3-n*3,end])
        c.draw_polyline(crack,Color(Ink.BLACK,fade),8,true)
        c.draw_polyline(crack,Color(Ink.FIRE,fade),4,true)
        c.draw_polyline(crack,Color(Ink.WHITE,fade),1.5,true)
        Ink.sweep(c,p,angle,TAU/count*0.84,length,18 if strike.final else 10,Color(Ink.GOLD,fade))
        var rock := p+d*length*0.77+Vector2.UP*float([2,10,19,13,3][frame])
        Ink.shape(c,[rock-d*9,rock-n*6,rock+d*7,rock+n*4],Color(Ink.GOLD if j%2 else Ink.FIRE,fade),4)
        if strike.final: Ink.spark(c,end,angle,20,Color(Ink.WHITE,fade))

func foreground(g) -> void:
    if g.mode in ["lost","won"]: return
    var kit: String = g.hero.id
    var p: Vector2 = g.player_pos
    var ink: Color = COLORS[kit]
    var still: bool = g.profile.settings.reducedMotion
    if g.flex_time <= 0:
        if g.aura >= 100 and g.flex_lock <= 0:
            var y := 0.0 if still else sin(g.run_time*5)*2
            Ink.type(g,p+Vector2(0,-94+y),"READY" if g.run_time-ready_at < 1.0 else "FLEX",13,ink)
            for s in [-1,1]:
                Ink.spark(g,p+Vector2(s*30,-94+y),0,10,ink)
        return
    if kit == "sigma":
        _scope(g,still)
    elif kit == "cool-kid":
        for i in 6:
            var used: bool = i < g.hero_state.flex_beats
            var lit := successful & (1<<i)
            var key := Rect2(p+Vector2(-30+i*10,-94),Vector2(9,10))
            g.draw_rect(key,Ink.BLACK)
            g.draw_rect(key.grow(-1.5),Ink.BLUE if lit else Color("896b91") if used else Color("473d5f"))
        if not strike.is_empty() and not strike.final and g.run_time-strike.at < 0.28:
            Ink.key(g,p+Vector2(0,-110),KEYS[strike.index],Ink.BLUE if strike.hit else Color("69608d"),-0.09)
    else:
        _guard(g,p,still)
    if g.flex_age < 0.48:
        _entry(g,p,ink,still)
    var age: float = g.run_time-verdict_at if kit == "sigma" else g.run_time-strike.get("at",-INF)
    if g.hero_state.flex_finisher and age < 0.48:
        var impact: bool = kit == "sigma" or strike.hit
        var center: Vector2 = verdict_pos if kit == "sigma" else strike.origin
        if kit == "cool-kid": center += strike.facing*strike.radius*0.68
        var label: String = {"sigma":"VERDICT!", "cool-kid":"ENTER!", "alpha":"GIGA!"}[kit]
        var fade := 1.0-smoothstep(0.30,0.48,age)
        if impact:
            var accent := Ink.PINK if kit != "alpha" else Ink.FIRE
            var size := 1.0 if still else float([0.71,1.14,1.02,1.0][mini(3,int(age*28))])
            if kit == "sigma":
                Ink.spark(g,center+Vector2(0,-16),-1.23,97*size,Color(ink,fade))
                Ink.spark(g,center+Vector2(0,-16),-0.13,65*size,Color(Ink.WHITE,fade))
            var at := center+Vector2(0,-67 if kit != "alpha" else -120)
            if kit == "cool-kid": at.y = minf(at.y,p.y-111)
            g.draw_set_transform(at,-0.09,Vector2.ONE*size)
            Ink.shape(g,[Vector2(-91,10),Vector2(-61,-1),Vector2(-76,-21),Vector2(-25,-14),Vector2(-12,-27),Vector2(1,-16),Vector2(81,-20),Vector2(63,-6),Vector2(89,9),Vector2(40,12),Vector2(54,23),Vector2(-5,15),Vector2(-73,21),Vector2(-59,10)],Color(accent,fade),6)
            g.draw_set_transform(Vector2.ZERO)
            Ink.type(g,at,label,roundi(size*26),Color(Ink.WHITE,fade),-0.09)
        else:
            Ink.type(g,p+Vector2(0,-112),label,16,Color(ink,fade))

func _entry(g, p: Vector2, ink: Color, still: bool) -> void:
    var fade := 1.0-smoothstep(0.30,0.48,g.flex_age)
    var shift := 0.0 if still else 32.0*pow(1.0-minf(g.flex_age/0.115,1),2)
    var at := p+Vector2(-shift,-141)
    var portrait: Texture2D = g.art.hero_sheets.texture(g.hero.id,g.hero_appearance,"hud")
    g.draw_set_transform(at,-0.07)
    Ink.shape(g,[Vector2(-146,16),Vector2(-114,-6),Vector2(-143,-14),Vector2(144,-22),Vector2(122,3),Vector2(140,12),Vector2(-87,23)],Color(ink,fade),4)
    Ink.shape(g,[Vector2(-121,13),Vector2(-91,-16),Vector2(139,-20),Vector2(115,11)],Color(Ink.BLACK,fade))
    if portrait != null:
        g.draw_texture_rect(portrait,Rect2(-119,-38,58,58),false,Color(Color.WHITE,fade))
    g.draw_set_transform(Vector2.ZERO)
    Ink.type(g,at+Vector2(28,-3),str(g.hero.flex).to_upper(),15,Color(Ink.WHITE,fade),-0.07)

func _scope(g, still: bool) -> void:
    var count: int = g.hero_state.verdict_count
    if not g.enemies.has(g.sigma_target): return
    var p: Vector2 = g.sigma_target.pos+Vector2(0,-22)
    var width := maxf(31,float(g.sigma_target.radius)+9)
    var age: float = g.run_time-lock_at
    if not still: width += 18*(1.0-smoothstep(0,0.20,age))
    var tint := Ink.PINK if count == 2 else Ink.ICE
    for i in 4:
        var d := Vector2(1,1).rotated(i*PI*0.5)
        var corner := p+d*width
        var path := PackedVector2Array([corner-Vector2(14*d.x,0),corner,corner-Vector2(0,14*d.y)])
        g.draw_polyline(path,Ink.BLACK,7,true)
        g.draw_polyline(path,tint,3,true)
    if g.run_time-confirmed_at < 0.22:
        Ink.spark(g,p,0.12,width*1.7,Ink.WHITE)
    if not g.hero_state.flex_finisher:
        Ink.type(g,p+Vector2(0,-width-11),"%d / 3" % count,16,tint)
        for i in 3:
            g.draw_rect(Rect2(p+Vector2(-16+11*i,width-2),Vector2(10,5)),tint if i<count else Ink.BLACK)

func _guard(g, p: Vector2, still: bool) -> void:
    var remaining: float = g.weapon_shields.get("giga-rampage",{}).get("remaining",0.0)
    var age: float = g.run_time-absorption_at
    if remaining > 0:
        for s in [-1,1]:
            g.draw_set_transform(p,0,Vector2(s,1))
            Ink.shape(g,[Vector2(18,-63),Vector2(43,-52),Vector2(38,-12),Vector2(8,4),Vector2(28,-19),Vector2(33,-47)],Color(Ink.WHITE if age < 0.10 else Ink.GOLD,0.9),4)
            g.draw_line(Vector2(39,-45),Vector2(34,-17),Ink.FIRE,3)
            g.draw_set_transform(Vector2.ZERO)
    if age < 0.22:
        Ink.spark(g,p+Vector2(31,-29),-0.4,32 if still else 45,Ink.WHITE)
    var charge := clampf(4.0*float(g.hero_state.flex_absorbed)/g.max_hp,0,1)
    g.draw_rect(Rect2(p+Vector2(-28,-94),Vector2(56,10)),Ink.BLACK)
    g.draw_rect(Rect2(p+Vector2(-26,-92),Vector2(52*charge,6)),Ink.GOLD)
    for i in 3:
        g.draw_rect(Rect2(p+Vector2(-14+10*i,8),Vector2(8,5)),Ink.GOLD if i<g.hero_state.flex_slams else Ink.BLACK)
