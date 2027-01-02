extends "res://scripts/passive_feedback.gd"

# Keep the existing effect renderer, replace Classic trigger text only.
func notify(game, id: String, title: String, detail: String, kind: String="proc", value: float=0.0) -> void:
    if kind=="proc":
        if id=="let-him-cook" and game.cook_stacks:
            detail = "%d/5 close hits • finisher at full charge" % game.cook_stacks
        if id=="w-wifi" and game.run_time<game.passive_timers.get("wifi_until",0):
            detail = "Stay in the zone for supporting shots"
        if id=="aura-viral" and game.flex_time>0:
            detail = "Next three connected attacks empowered"
    super(game,id,title,detail,kind,value)

func synchronize(game) -> void:
    super(game)
    if game.mode!="playing": return
    var t: Dictionary = game.passive_timers
    if statuses.has("homie-check"):
        var left := maxf(0,t.get("homie_ready",0)-game.run_time)
        statuses["homie-check"] = state("%.1fs"%left if left else "READY","Close hit heal",left/4)
    if statuses.has("w-wifi"):
        statuses["w-wifi"].detail = "Supporting shots within the zone"
    var hits: int = t.get("viral_hits",0)
    if hits>0: statuses["aura-viral"] = state(str(hits),"Empowered attacks",hits/3.0)
    else: statuses.erase("aura-viral")
