extends "res://scripts/passive_feedback.gd"

# Keep the existing effect renderer, replace Classic trigger text only.
func notify(game, id: String, title: String, detail: String, kind: String="proc", value: float=0.0) -> void:
    if kind=="proc":
        if id=="let-him-cook" and game.cook_stacks:
            detail = "%d/5 close hits • finisher at full charge" % game.cook_stacks
        if id=="w-wifi" and game.run_time<game.passive_timers.get("wifi_until",0):
            detail = "Stay in the zone for supporting shots"
        # Flex announces a timed bonus before Remix assigns the charges.
        if id=="aura-viral": return
    super(game,id,title,detail,kind,value)

func synchronize(game) -> void:
    # Keep the charge slot out of the inherited timed-expiry comparison.
    var previous: Dictionary = statuses.get("aura-viral",{})
    if game.mode=="playing": statuses.erase("aura-viral")
    super(game)
    if game.mode!="playing": return
    var t: Dictionary = game.passive_timers
    if statuses.has("homie-check"):
        var left := maxf(0,t.get("homie_ready",0)-game.run_time)
        statuses["homie-check"] = state("%.1fs"%left if left else "READY","Close hit heal",left/4)
    if statuses.has("w-wifi"):
        statuses["w-wifi"].detail = "Supporting shots within the zone"
    var hits: int = t.get("viral_hits",0)
    var detail := "Empowered attacks left: %d" % hits if hits else "Bonus ended"
    if hits>0: statuses["aura-viral"] = state(str(hits),detail,hits/3.0)
    if str(hits)!=previous.get("short","0"):
        super.notify(game,"aura-viral",name_for("aura-viral"),detail)
        revision+=1
