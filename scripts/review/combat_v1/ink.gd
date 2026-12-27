extends RefCounted
## CANDIDATE. Small screen-print primitives in arena units.
const FACE = preload("res://scripts/clean_cut_typography.gd").DISPLAY
const BLACK := Color("130e27")
const WHITE := Color("fff7db")
const ICE := Color("9cfaff")
const PINK := Color("ff46a4")
const BLUE := Color("15deff")
const GOLD := Color("ffce46")
const FIRE := Color("ff7326")

static func shape(c: CanvasItem, points: PackedVector2Array, fill: Color, edge := 0.0) -> void:
    if edge > 0:
        var loop := points.duplicate()
        loop.append(points[0])
        c.draw_polyline(loop,Color(BLACK,fill.a),edge,true)
    c.draw_colored_polygon(points,fill)

static func type(c: CanvasItem, p: Vector2, word: String, size: int, color: Color, tilt := 0.0) -> void:
    var pen := Vector2(-FACE.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5,size*0.36)
    c.draw_set_transform(p,tilt)
    c.draw_string_outline(FACE,pen,word,HORIZONTAL_ALIGNMENT_LEFT,-1,size,5,Color(BLACK,color.a))
    c.draw_string(FACE,pen,word,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
    c.draw_set_transform(Vector2.ZERO)

static func key(c: CanvasItem, p: Vector2, letter: String, tint: Color, tilt: float) -> void:
    c.draw_set_transform(p,tilt)
    var w := 9 + maxi(0,letter.length()-1)*4
    shape(c,[Vector2(-w,-7),Vector2(w,-7),Vector2(w+2,6),Vector2(w,10),Vector2(-w,10),Vector2(-w-2,6)],tint,5)
    c.draw_rect(Rect2(-w,-7,w*2,13),Color(WHITE,tint.a))
    c.draw_string(FACE,Vector2(-w,4),letter,HORIZONTAL_ALIGNMENT_CENTER,2*w,11,Color(BLACK,tint.a))
    c.draw_set_transform(Vector2.ZERO)

static func spark(c: CanvasItem, p: Vector2, angle: float, length: float, tint: Color) -> void:
    c.draw_set_transform(p,angle,Vector2.ONE*length)
    shape(c,[Vector2(-0.4,0),Vector2(-0.08,-0.06),Vector2(0,-0.46),Vector2(0.06,-0.06),Vector2(1,0),Vector2(0.06,0.07),Vector2(0,0.48),Vector2(-0.08,0.06)],tint)
    c.draw_set_transform(Vector2.ZERO)

## Tapered, asymmetric brush stroke. The outer edge never exceeds the real radius.
static func sweep(c: CanvasItem, p: Vector2, start: float, span: float, radius: float, width: float, tint: Color) -> void:
    var edge := PackedVector2Array()
    for i in 21:
        edge.append(p+Vector2.from_angle(start+span*i/20.0)*radius)
    for i in range(19,0,-1):
        var t := i/20.0
        edge.append(p+Vector2.from_angle(start+span*t)*(radius-width*sin(PI*t)*t*1.6))
    shape(c,edge,tint)
