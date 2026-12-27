extends "res://scripts/review/combat_v1/weapons.gd"
## Same brush renderer for both modes. Accents follow actual attacks only.
func area(c: CanvasItem, a: Dictionary, age: float, fade: float, still: bool) -> void:
    super.area(c,a,age,fade,still)
    if age<0 or not a.primary or not a.activation.get("accent",false): return
    var u := 0.75 if still else clampf(age/0.12,0,1)
    var d: Vector2 = a.facing
    var p: Vector2 = a.center
    if a.id=="keyboard-warrior":
        if a.arc==360:
            for i in 4:
                var axis := d.rotated(i*PI*0.5+u*0.55)
                Ink.key(c,p+axis*a.radius*0.78,["C","O","O","K"][i],Color(Ink.FIRE,fade),0.17)
            return
        var at: Vector2 = p+d*a.radius*(0.6+0.32*u)
        Ink.key(c,at,"!",Color(Ink.GOLD,fade),0.14 if a.get("second",false) else -0.14)
        Ink.sweep(c,p,d.angle()-PI/2,PI,a.radius*(0.68+0.18*u),5,Color(Ink.GOLD,fade))
    else:
        for i in 5:
            var v := d.rotated(TAU*i/5)
            Ink.spark(c,p+v*a.radius*(0.55+0.42*u),v.angle(),16,Color(Ink.GOLD,fade))

func projectile(c: CanvasItem, shot: Dictionary, p: Vector2, d: Vector2, now: float, still: bool) -> void:
    super.projectile(c,shot,p,d,now,still)
    if shot.id=="no-cap" and shot.primary and not shot.hit.is_empty() and c.combat_v2!=null:
        Ink.spark(c,p-d*16,d.angle(),22,Ink.GOLD)
