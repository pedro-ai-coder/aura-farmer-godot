extends RefCounted
## Read-only choreography. Strike/lock snapshots use the actual resolver origin
## and aim. All other frames sample Solo time, including pause and recovery.
const Ink = preload("ink.gd")
const CELS := preload("res://assets/experimental/combat-v1/ink-cels.svg")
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
    if g.hero_state.get("flex_finisher",false): return "3 / 3" if g.hero.id == "sigma" else "ENTER" if g.hero.id == "cool-kid" else "GIGA"
    if g.hero.id == "sigma": return "%d / 3" % g.hero_state.get("verdict_count",0)
    if g.hero.id == "cool-kid": return "%d / 6" % g.hero_state.get("flex_success",0)
    return "+%d%%" % roundi(minf(50,200*g.hero_state.get("flex_absorbed",0.0)/g.max_hp))

## Exposure sheets for the six existing 64-cell atlases. Cells 40–43 are
## front attacks, 52–57 are kit-specific Flex drawings. No mirrored lettering.
const COMBO := [
    [52,53,54,55,56,57], [40,41,42,55,43,52], [53,52,55,54,56,43],
    [40,53,42,41,43,57], [52,40,54,42,43,56], [53,41,55,42,56,57],
    [40,52,54,55,42,57]
]

func pose(g, context: Dictionary) -> void:
    if g.flex_time <= 0 or g.mode in ["won","lost"]: return
    var t: float = g.flex_age
    var age: float = g.run_time-strike.get("at",-INF)
    var cell := 52
    var lean := 0.0
    var height := 1.0
    if g.hero.id == "sigma":
        var hit_age: float = g.run_time-confirmed_at
        if hit_age < 0.32:
            cell = 54 if hit_age < 0.07 else 55 if hit_age < 0.19 else 56
            lean = -0.07 if hit_age < 0.10 else 0.0
        elif t < 0.27:
            cell = 52 if t < 0.13 else 53
            height = 0.93
        else:
            cell = 57 if g.hero_state.flex_finisher else 53 if g.hero_state.verdict_count == 2 else 52
    elif g.hero.id == "cool-kid":
        var i: int = strike.get("index",0)
        var next: float = 0.35+0.70*g.hero_state.flex_beats if g.hero_state.flex_beats < 6 else 4.50
        if age < 0.32:
            var exposure := 2 if age < 0.058 else 3 if age < 0.15 else 4 if age < 0.225 else 5
            cell = COMBO[i][exposure]
            lean = LEAN[i] * (1.0 if exposure <= 3 else 0.38)
            height = 1.07 if age < 0.085 else 0.96
        elif next > t and next-t < 0.23:
            cell = COMBO[g.hero_state.flex_beats][1 if next-t < 0.10 else 0]
            lean = -LEAN[g.hero_state.flex_beats]*0.75
            height = 0.88 if next-t < 0.10 else 0.96
        else: cell = 57
    else:
        var next: float = [0.0,2.0,4.0,5.50][g.hero_state.flex_slams]
        if age < 0.38:
            cell = 55 if age < 0.075 else 56 if age < 0.21 else 57
            height = 0.82 if age < 0.09 else 0.92 if age < 0.18 else 1.035
            lean = 0.09 if age < 0.16 else 0.03
        elif next > t and next-t < 0.36:
            cell = 53 if next-t > 0.20 else 54
            lean = -0.10
            height = 1.08
        else:
            cell = 52
            height = 0.94
    if g.flex_time < 0.14:
        cell = 57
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
    if g.hero.id == "alpha" and not g.hero_state.flex_finisher:
        var next: float = [0.0,2.0,4.0,5.50][g.hero_state.flex_slams]
        var anticipation := 1.0-clampf((next-g.flex_age)/0.32,0,1)
        if anticipation > 0:
            var size := 54.0 if still else lerpf(78,38,anticipation)
            for i in 6:
                var d := Vector2.from_angle(i*TAU/6)
                var a := p+d*size
                Ink.shape(g,[a-d*12,a+d*8-d.orthogonal()*4,a+d*8+d.orthogonal()*4],Color(Ink.GOLD,anticipation),3)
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

func _fragments(c: CanvasItem, t: float, still: bool) -> void:
    var i: int = strike.index
    var start: float = strike.facing.angle()-deg_to_rad(strike.arc*0.5)*CUTS[i]
    var span: float = deg_to_rad(strike.arc)*CUTS[i]
    var radius: float = strike.radius
    var p: Vector2 = strike.origin
    var accent := Ink.PINK if i in [1,3,5] else Ink.BLUE
    var frame := 2 if still else mini(4,int(t*20))
    var fade := 1.0-smoothstep(0.11,0.27,t)
    for j in (5 if strike.final else 2+i/2):
        var u := fmod(0.17+j*0.37+i*0.14,0.84)+0.06
        var distance := radius*(0.44+0.08*(j%3)+0.07*frame)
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

func _cel(c: CanvasItem, row: int, age: float, point: Vector2, width: float, still: bool, angle := 0.0) -> void:
    if age < 0 or age >= 0.30: return
    var cell := 2 if still else mini(4,int(age*18))
    var fade := 1.0-smoothstep(0.17,0.30,age)
    c.draw_set_transform(point,angle)
    c.draw_texture_rect_region(CELS,Rect2(Vector2.ONE*(-width*0.5),Vector2.ONE*width),
        Rect2(160*cell,160*row,160,160),Color(1,1,1,fade))
    c.draw_set_transform(Vector2.ZERO)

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
        _cel(g,0,g.run_time-verdict_at,verdict_pos+Vector2.UP*17,129,still)
    elif kit == "cool-kid":
        if strike.get("hit",false) and g.run_time-strike.at < 0.27:
            _fragments(g,g.run_time-strike.at,still)
            if strike.final:
                _cel(g,1,g.run_time-strike.at,strike.origin+strike.facing*88,83,still,strike.facing.angle())
        for i in 6:
            var used: bool = i < g.hero_state.flex_beats
            var lit := successful & (1<<i)
            var key := Rect2(p+Vector2(-30+i*10,-94),Vector2(9,10))
            g.draw_rect(key,Ink.BLACK)
            g.draw_rect(key.grow(-1.5),Ink.BLUE if lit else Color("896b91") if used else Color("473d5f"))
        if not strike.is_empty() and not strike.final and g.run_time-strike.at < 0.28 and g.flex_age > 0.46:
            Ink.key(g,p+Vector2(0,-110),KEYS[strike.index],Ink.BLUE if strike.hit else Color("69608d"),-0.09)
    else:
        _guard(g,p,still)
        if strike.get("hit",false):
            _cel(g,2,g.run_time-strike.at,strike.origin+Vector2.DOWN*3,146 if strike.final else 96,still)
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
            var at := center+Vector2(0,-67 if kit != "alpha" else -120)
            if kit == "cool-kid": at.y = minf(at.y,p.y-128)
            if kit == "sigma" and absf(at.x-p.x)<110 and absf(at.y-p.y+34)<65: at.y = p.y-119
            g.draw_set_transform(at,-0.09,Vector2.ONE*size)
            if kit == "sigma":
                Ink.shape(g,[Vector2(-88,-18),Vector2(100,-18),Vector2(68,18),Vector2(-103,18)],Color(Ink.ICE,fade),6)
                g.draw_rect(Rect2(-73,-14,146,28),Color(Ink.BLACK,fade))
                for i in 3:
                    g.draw_line(Vector2(82+6*i,-16),Vector2(69+6*i,0),Color(Ink.PINK,fade),4)
            elif kit == "cool-kid":
                Ink.shape(g,[Vector2(-64,-22),Vector2(64,-22),Vector2(71,13),Vector2(64,22),Vector2(-64,22),Vector2(-71,13)],Color(Ink.BLUE,fade),6)
                g.draw_rect(Rect2(-60,-17,120,31),Color(Ink.PINK,fade))
                g.draw_line(Vector2(-60,16),Vector2(60,16),Color(Ink.BLACK,fade),4)
            else:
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
    if g.run_time-confirmed_at < 0.22 and count < 3:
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
    if g.hero_state.flex_finisher: return
    var charge := clampf(4.0*float(g.hero_state.flex_absorbed)/g.max_hp,0,1)
    g.draw_rect(Rect2(p+Vector2(-28,-94),Vector2(56,10)),Ink.BLACK)
    g.draw_rect(Rect2(p+Vector2(-26,-92),Vector2(52*charge,6)),Ink.GOLD)
    for i in 3:
        g.draw_rect(Rect2(p+Vector2(-14+10*i,8),Vector2(8,5)),Ink.GOLD if i<g.hero_state.flex_slams else Ink.BLACK)
