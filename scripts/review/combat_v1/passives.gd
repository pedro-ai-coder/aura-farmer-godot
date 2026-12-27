extends "res://scripts/passive_feedback.gd"
## EXPERIMENTAL presentation adapter. Existing authoritative callbacks only.
const IDS := ["big-chad", "too-sigma", "so-back", "w-squad", "absolute-cinema"]
const TIMING := {"big-chad": [0.09,0.64], "too-sigma": [0.16,0.88],
    "so-back": [0.20,0.80], "w-squad": [0.12,0.72], "absolute-cinema": [0.055,0.56]}
const PROFILES := [[0.16,220.0,70.0,0.24], [0.22,110.0,390.0,0.12],
    [0.11,660.0,1320.0,0.02], [0.17,440.0,880.0,0.05], [0.19,190.0,760.0,0.20]]
var textures: Dictionary = {}
var bursts: Array[Dictionary] = []
var shields: Dictionary = {}
const Ink = preload("ink.gd")
var cinema_at := -INF
var heal_at := -INF
var grant_at := -INF
var grant_source := ""
var block_at := -INF
var viral_at := -INF

func install(game) -> void:
    suppress_six_to_seven_ring = true
    for i in IDS.size():
        textures[IDS[i]] = load("res://assets/experimental/passive-batch-01/%s.png" % IDS[i])
        if game.combat_audio != null and game.combat_audio.playback_enabled:
            var key: String = "batch_" + IDS[i]
            if not game.combat_audio.clips.has(key):
                game.combat_audio.clips[key] = game.combat_audio.make_clip(PROFILES[i])

func reset() -> void:
    super.reset()
    bursts.clear()
    shields.clear()
    cinema_at = -INF
    heal_at = -INF
    grant_at = -INF
    block_at = -INF
    viral_at = -INF

func _event(game, id: String, kind: String, amount: float = 0.0) -> void:
    if id not in IDS or game.mode != "playing": return
    if bursts.size() >= 8: bursts.pop_front()
    bursts.append({"id":id,"kind":kind,"at":game.run_time,"pos":game.player_pos,"value":amount})
    if kind in ["shield","heal","flex"] and game.combat_audio != null:
        game.combat_audio.play_event("batch_"+id,game.run_time,3)

func shield_granted(game, source: String, amount: float, duration: float) -> void:
    super.shield_granted(game,source,amount,duration)
    if amount <= 0: return
    if source in ["cope-shield","so-back"]:
        grant_at = game.run_time
        grant_source = source
    if source not in ["big-chad","too-sigma","cope-shield","so-back"]: return
    shields[source] = {"remaining":amount,"until":game.run_time+duration}
    if source in ["big-chad","too-sigma"]: _event(game,source,"shield",amount)

func healed(game, source: String, effective: float) -> void:
    super.healed(game,source,effective)
    if source == "homie-check" and effective > 0.0:
        heal_at = game.run_time
        if game.combat_audio != null: game.combat_audio.play_event("heal",game.run_time,3)
    # Shield acquisition never produces a restoration plume. Only actual HP restored.
    if source == "so-back" and effective > 0.0: _event(game,source,"heal",effective)

func absorbed(game, amount: float) -> void:
    super.absorbed(game,amount)
    if amount <= 0.0: return
    for id: String in shields:
        var remaining: float = game.weapon_shields.get(id,{}).get("remaining",0.0)
        if game.run_time >= float(shields[id].until): continue
        var consumed: float = maxf(0.0,float(shields[id].remaining)-remaining)
        if consumed > 0.0:
            block_at = game.run_time
            if id != "so-back": _event(game,id,"absorb",consumed)
            shields[id].remaining = remaining

func flex_started(game) -> void:
    super.flex_started(game)
    if game._passive_level("w-squad") > 0: _event(game,"w-squad","flex")
    if game._passive_level("aura-viral") > 0:
        viral_at = game.run_time
        if game.combat_audio != null: game.combat_audio.play_event("viral",game.run_time,2)

func emitted(game) -> void:
    if game.flex_time > 0 and game._passive_level("absolute-cinema") > 0:
        if game.run_time-cinema_at > 0.62: _event(game,"absolute-cinema","flex")
        cinema_at = game.run_time

func synchronize(game) -> void:
    super.synchronize(game)
    if game.mode != "playing": return
    for i in range(bursts.size()-1,-1,-1):
        if game.run_time-float(bursts[i].at) >= float(TIMING[bursts[i].id][1]): bursts.remove_at(i)
    for id: String in shields.keys():
        var entry: Dictionary = game.weapon_shields.get(id,{})
        var remaining: float = entry.get("remaining",0.0)
        if entry.is_empty() or remaining <= 0.0 or game.run_time >= float(entry.get("until",0.0)):
            if id in ["big-chad","too-sigma"] and float(shields[id].remaining) > 0: _event(game,id,"end")
            shields.erase(id)
        else: shields[id] = entry.duplicate()

func _sprite(canvas: CanvasItem, id: String, point: Vector2, extent: Vector2, alpha: float, angle: float = 0.0) -> void:
    var texture: Texture2D = textures.get(id)
    if texture == null or alpha <= 0.0: return
    canvas.draw_set_transform(point,angle)
    canvas.draw_texture_rect(texture,Rect2(-extent*0.5,extent),false,Color(1,1,1,alpha))
    canvas.draw_set_transform(Vector2.ZERO)

func draw_ground(canvas, game) -> void:
    super.draw_ground(canvas,game)
    if game.mode in ["won","lost"]: return
    _accents(game)
    var reduced: bool = game.profile.settings.reducedMotion
    var now: float = game.run_time
    # Status artwork follows real remaining protection and stored deadlines.
    for id: String in shields:
        if id not in ["big-chad","too-sigma"]: continue
        var remaining: float = game.weapon_shields.get(id,{}).get("remaining",0.0)
        if remaining <= 0.0 or now >= float(shields[id].until): continue
        var fade := clampf((float(shields[id].until)-now)/0.35,0.0,1.0)
        var size := Vector2(112,94) if id == "big-chad" else Vector2(94,128)
        _sprite(canvas,id,game.player_pos+Vector2(0,-7),size,0.60*fade)
    if game._passive_level("w-squad") > 0 and now < float(game.passive_timers.get("w_squad_until",0.0)):
        var fade := clampf((float(game.passive_timers.w_squad_until)-now)/0.35,0.0,1.0)
        _sprite(canvas,"w-squad",game.player_pos+Vector2(-54,12),Vector2(82,64),0.62*fade,-0.12)
    if now-cinema_at < 0.32 and game.flex_time > 0.0:
        _sprite(canvas,"absolute-cinema",game.player_pos+Vector2(0,12),Vector2(102,102),0.40*clampf(game.flex_time/0.4,0,1),-0.25)
    for effect: Dictionary in bursts:
        var age: float = now-float(effect.at)
        if effect.id == "absolute-cinema" and game.flex_time <= 0: continue
        if effect.kind == "shield" and game.weapon_shields.get(effect.id,{}).get("remaining",0.0) <= 0: continue
        if effect.kind == "end":
            # Broken edge, never draw a whole shield after it expires.
            for side in [-1,1]:
                var q: Vector2 = game.player_pos+Vector2(36*side,-21)
                var fade_out := 1.0-smoothstep(0.0,0.28,age)
                canvas.draw_line(q,q+Vector2(6*side,13),Color(Ink.ICE,fade_out),3)
            continue
        var timing: Array = TIMING[effect.id]
        var life: float = timing[1]
        if age < 0.0 or age >= life: continue
        var punch := 1.0-pow(1.0-clampf(age/float(timing[0]),0.0,1.0),4.0)
        var fade := 1.0-smoothstep(float(timing[0]),life,age)
        var point: Vector2 = effect.pos
        var extent := Vector2(140,115)
        var angle := 0.0
        match str(effect.id):
            "big-chad":
                extent = Vector2(142,112)
                point += Vector2(0,8)
            "too-sigma":
                extent = Vector2(125,170)
                point += Vector2(0,-13)
            "so-back":
                extent = Vector2(106,142)
                point += Vector2(18,-13 if reduced else -13-37*smoothstep(0.0,life,age))
                angle = -0.15
            "w-squad":
                extent = Vector2(180,110)
                point += Vector2(-22,10)
                angle = -0.12
            "absolute-cinema":
                extent = Vector2(168,168)
                angle = -0.25 if reduced else lerpf(-0.43,-0.25,punch)
        if effect.kind == "absorb":
            extent *= 0.66
            point += Vector2(23,-12)
            fade *= 0.85
        var scale := 1.0 if reduced else lerpf(0.42,1.05,punch)*(1.0+0.07*smoothstep(0.20,life,age))
        if effect.id == "w-squad" and not reduced:
            extent.y *= lerpf(0.76,1.0,punch)
        # Two briefly misregistered ink impressions give activation weight without glow.
        if age < 0.10 and effect.kind not in ["end","absorb"]:
            _sprite(canvas,effect.id,point+Vector2(-4,3),extent*scale*1.13,fade*0.28,angle)
        _sprite(canvas,effect.id,point,extent*scale,fade*(0.68 if reduced else 0.94),angle)

func _accents(g) -> void:
    var now: float = g.run_time
    var p: Vector2 = g.player_pos
    var still: bool = g.profile.settings.reducedMotion
    if now-block_at < 0.20:
        for i in 3: Ink.spark(g,p+Vector2(-28+28*i,-17-9*(i%2)),0.85,22,Ink.ICE)
    elif now-grant_at < 0.36 and g.weapon_shields.get(grant_source,{}).get("remaining",0.0) > 0:
        for s in [-1,1]:
            var a := p+Vector2(s*33,-32)
            g.draw_polyline([a+Vector2(-7*s,-16),a+Vector2(6*s,-12),a+Vector2(4*s,8),a+Vector2(-5*s,16)],Ink.ICE,5,true)
    if now-heal_at < 0.62:
        for i in 3:
            var a := p+Vector2(-29+29*i,-3-12*(i%2))
            if not still: a.y -= 41*(now-heal_at)
            for d in [Vector2.RIGHT,Vector2.DOWN]:
                g.draw_line(a-d*6,a+d*6,Color("65ffa6"),5)
    if g.cook_stacks > 0 and now < g.cook_expires and g._passive_level("let-him-cook") > 0:
        var heat := clampf((g.cook_expires-now)/0.42,0.0,1.0)
        for i in g.cook_stacks:
            var a := p+Vector2(-18+i*9,8)
            var h := 10 if g.cook_stacks >= 5 else 7 if g.cook_stacks >= 3 else 4
            Ink.shape(g,[a+Vector2(-4,1),a+Vector2(1,-h),a+Vector2(4,1),a+Vector2(0,4)],Color(Ink.FIRE if h < 10 else Ink.GOLD,heat),3)
    var wifi: bool = now < g.passive_timers.get("wifi_until",0.0)
    var viral: bool = now < g.passive_timers.get("viral_until",0.0)
    if not wifi and not viral: return
    var hz := Rules.weapon_frequency(g.passives,g.passive_timers,now,p)
    var without: Dictionary = g.passive_timers.duplicate()
    if wifi:
        without.erase("wifi_until")
        var live := hz > Rules.weapon_frequency(g.passives,without,now,p)
        var center: Vector2 = g.passive_timers.wifi_center
        for i in 8:
            g.draw_arc(center,160,i*PI/4,i*PI/4+0.38,10,Ink.ICE if live else Color("78749a"),3,true)
        for i in 3: g.draw_arc(center+Vector2(0,145),6+i*6,-2.36,-0.78,10,Ink.ICE if live else Color("78749a"),3,true)
    if viral:
        without = g.passive_timers.duplicate()
        without.erase("viral_until")
        if hz > Rules.weapon_frequency(g.passives,without,now,p):
            for i in 3:
                var a := p+Vector2(-42,-17-i*10)
                g.draw_polyline([a+Vector2(-5,4),a,a+Vector2(5,4)],Ink.PINK if now-viral_at < 0.5 else Ink.ICE,3,true)
