extends RefCounted
const Ink = preload("ink.gd")
const Art = preload("res://scripts/weapon_presence_art.gd")
const Draw = preload("res://scripts/weapon_presentation.gd")
const TINT := {"no-cap":Ink.GOLD,"ratio-blaster":Ink.PINK,"brainrot-feed":Color("c483ff"),
    "keyboard-warrior":Ink.BLUE,"touch-grass":Color("aeff51"),"ban-hammer":Ink.FIRE,
    "cope-shield":Ink.ICE,"personal-space":Color("b78bff"),"chad-hands":Ink.GOLD}
var empowered := false
var marked: Array[Dictionary] = []

func track(shot: Dictionary) -> void:
    if empowered: marked.append(shot)

func prune(shots: Array) -> void:
    for i in range(marked.size()-1,-1,-1):
        if not shots.has(marked[i]): marked.remove_at(i)

func projectile(c: CanvasItem, shot: Dictionary, p: Vector2, d: Vector2, now: float, still: bool) -> void:
    var streak := marked.has(shot)
    var color: Color = Ink.WHITE if streak else TINT[shot.id]
    var n := d.orthogonal()
    var angle := d.angle()
    var age: float = now-shot.at
    for i in [-1,1]:
        var at: Vector2 = p+n*6*i
        Ink.shape(c,[at-d*(47 if streak else 27),at-d*4+n*2,at-d*7-n],Color(Ink.GOLD if streak else color,0.84))
    if streak:
        Ink.spark(c,p-d*24,angle+PI,32,Ink.WHITE)
    if shot.id == "no-cap":
        var spin := angle if still else angle+age*14
        Ink.sweep(c,p,spin-2.6,2.4,19,3,Ink.WHITE)
        Draw.sprite(c,Art.TEXTURES["no-cap"],p,Vector2(39,39),spin)
    else:
        Draw.sprite(c,Art.BOLT,p,Vector2(32,14),angle)
        c.draw_line(p-d*19-n*6,p-d*13+n*6,Ink.PINK,3)
        for i in [-1,1]: c.draw_circle(p-d*16+(d*6-n*4)*i,2,Ink.WHITE)

func area(c: CanvasItem, a: Dictionary, age: float, fade: float, still: bool) -> void:
    var p: Vector2 = a.center
    var d: Vector2 = a.facing
    var r: float = a.radius
    var half := deg_to_rad(a.arc/2.0)
    var color := Color(TINT[a.id],fade)
    var u := 0.80 if still else clampf(age/0.18,0,1)
    var second: bool = a.get("second",false)
    if a.id == "brainrot-feed":
        Draw.sprite(c,Art.TEXTURES[a.id],p+Vector2(0,-16),Vector2(32,38),0,Color(Color.WHITE,fade))
        for i in 4:
            var at := p+Vector2.from_angle(PI*0.5*i+0.4)*(r*0.62 if age < 0 else r*(0.39+u*0.4))
            Ink.type(c,at,["#","?!","@","xD"][i],14,color,0.22 if i%2 else -0.22)
        return
    if age < 0:
        if a.id == "ban-hammer":
            for i in 3:
                var at := p+d*r*(0.44+i*0.16)
                c.draw_line(at-d.orthogonal()*9,at+d.orthogonal()*9,Color(Ink.FIRE,0.55),4)
        return
    var start := d.angle()+half*(1 if second else -1)
    var span := half*(-2 if second else 2)
    match a.id:
        "keyboard-warrior","touch-grass","cope-shield","ban-hammer":
            Ink.sweep(c,p,start,span,r-2,14,Color(Ink.BLACK,0.65*fade))
            Ink.sweep(c,p,start,span,r-3,10,color)
            Ink.sweep(c,p,start,span,r-5,3,Color(Ink.WHITE,fade))
            if a.id == "keyboard-warrior":
                for i in 2:
                    var q := p+Vector2.from_angle(start+span*(0.21+i*0.48))*r*(0.52+0.28*u)
                    Ink.key(c,q,"X" if second else "Z",color,0.32 if second else -0.29)
            elif a.id == "touch-grass":
                for i in 6:
                    var v := Vector2.from_angle(start+span*(0.09+i*0.16))
                    var q := p+v*r*(0.5+0.29*u)
                    Ink.shape(c,[q-v*9,q+v.orthogonal()*5,q+v*13-v.orthogonal()*4,q-v.orthogonal()*4],color,3)
            elif a.id == "ban-hammer":
                Ink.type(c,p+d*r*0.58,"BAN",18,color,-0.16)
            else:
                for i in 4:
                    var v := Vector2.from_angle(start+span*(0.12+0.25*i))
                    c.draw_line(p+v*r*0.58,p+v*r*0.81,color,4)
        "personal-space":
            for i in 8:
                var v := Vector2.from_angle(i*PI*0.25)
                var q := p+v*r*(0.48+0.47*u)
                c.draw_polyline([q-v*10+v.orthogonal()*9,q,q-v*10-v.orthogonal()*9],color,4,true)
        "chad-hands":
            var q := p+d*r*(0.48+0.29*u)+d.orthogonal()*(-12 if second else 12)
            c.draw_line(p+d*22,q,color,8)
            Draw.sprite(c,Art.TEXTURES[a.id],q,Vector2(42,42),d.angle(),Color(Color.WHITE,fade),second)
            if second and a.activation.get("slam",false): Ink.spark(c,q,d.angle(),23,color)

func contact(c: CanvasItem, e: Dictionary, fade: float, still: bool) -> void:
    var p: Vector2 = e.point
    var d: Vector2 = e.direction
    var color := Color(TINT[e.id],fade)
    var size: float = e.weight*(17 if still else 14+13*(1-fade))
    if e.id == "keyboard-warrior":
        Ink.key(c,p,"!",color,-0.21)
    elif e.id in ["brainrot-feed","ratio-blaster"]:
        Ink.type(c,p,"?!" if e.id == "brainrot-feed" else "%",18,color,0.18)
    else:
        var axis := d.angle()
        Ink.spark(c,p,axis,size*1.35,Color(Ink.BLACK,fade))
        Ink.spark(c,p,axis,size,color)
        Ink.spark(c,p,axis+1.04,size*0.65,Color(Ink.WHITE,fade))
        if e.id in ["ban-hammer","chad-hands"]: Ink.spark(c,p,axis-1.13,size,color)
