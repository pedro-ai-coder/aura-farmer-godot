extends RefCounted

const SHARED := ["ratio-blaster","brainrot-feed","ban-hammer","touch-grass","chad-hands","personal-space"]
const POOL := ["built-different","six-to-seven","so-back","no-u","no-cap-streak","w-wifi","let-him-cook",
    "homie-check","big-chad","aura-viral","caught-4k","big-meme"]
const LEVELS := [2,3,4,5,6,7,8,9,10,11,12,13,15,17,20,23]
const DESCRIPTIONS := {
    "no-cap-streak":"Every fifth projectile volley gains pierce and damage",
    "w-wifi":"Stand in the Wi-Fi zone to launch supporting shots",
    "let-him-cook":"Build five close hits. Cash out on the next close hit",
    "homie-check":"Heal on close contact with a weapon every four seconds",
    "big-chad":"Periodic shield. Absorbed damage powers your next hit",
    "aura-viral":"Flex empowers your next three connected attacks",
    "caught-4k":"Move faster. Travel 300 units to load a slowing hit",
    "big-meme":"Wider areas at the cost of damage per target",
    "built-different":"More health and stronger recovery pickups"
}
const BRANCHES := {
    "brainrot-feed":["Infinite Scroll","Doom Feed"],
    "ban-hammer":["Perma Ban","Hard Reset"],
    "touch-grass":["Go Outside","Grass Route"],
    "chad-hands":["Gigachad Moment","One-Two"],
    "personal-space":["My Aura, My Rules","Get Out"],
    "no-cap":["Final Verdict","Return to Sender"],
    "keyboard-warrior":["Caps Lock","Combo Breaker"],
    "cope-shield":["Unbothered","Payback"],
    "ratio-blaster":["Comment Apocalypse","Crossfire"]
}
const EFFECTS := {
    "brainrot-feed":["Two nearby follow-up impacts","Smaller impact with concentrated damage"],
    "ban-hammer":["Delayed fissure along the swing","Higher stagger and damage, slower swings"],
    "touch-grass":["Every second sweep surrounds you","Leave slowing patches behind"],
    "chad-hands":["Stronger third slam","Faster pairs with lighter slams"],
    "personal-space":["Connected pulses grant protection","Push enemies back, more damage, slower pulses"],
    "no-cap":["Detonate along the firing line","Reposition to bend the return shot"],
    "keyboard-warrior":["Every third pair ends in a wide cut","Focus three pairs on one foe for bonus damage"],
    "cope-shield":["Connect to gain a second shield","Absorb with Cope to charge the next bash"],
    "ratio-blaster":["Fire a focused burst","Split weaker fire among nearby enemies"]
}
const THIRD := {"no-cap":"Wider + two extra pierces","keyboard-warrior":"Wider cone","cope-shield":"Stronger shield","ratio-blaster":"Extra shot","brainrot-feed":"Wider impact","touch-grass":"Longer slow","personal-space":"Wider perimeter","ban-hammer":"Longer reach","chad-hands":"Wider slam"}
var random = preload("res://scripts/phaser_rng.gd").new()
var spent := 0
var times := []
var drafts := 0

static func rank(items: Array, id: String) -> int:
    for item in items:
        if item.id == id: return item.level
    return 0

static func card(id: String, kind: String, level: int, info: String) -> Dictionary:
    return {"id":id,"type":kind,"level":level,"rarity":"common","label":id.replace("-"," ").capitalize(),"info":info}

func draw(pool: Array, result: Array) -> void:
    if not pool.is_empty():
        result.append(pool.pop_at(random.randi_range(0,pool.size()-1)))

func draft(g) -> Array:
    var upgrades := []
    var shared := []
    var support := []
    for item in g.weapons:
        var n: int = item.level + 1
        if n <= 4:
            upgrades.append(card(item.id,"mastery",n,["","","+25% base power",THIRD[item.id],"+50% base power total • 10% faster interval"][n]))
    if g.weapons.size() < 3:
        for id in SHARED:
            if not rank(g.weapons,id):
                shared.append(card(id,"weapon",1,"Shared weapon • R3: "+THIRD[id]))
    var shots := rank(g.weapons,"no-cap")+rank(g.weapons,"ratio-blaster")
    var close: int = g.weapons.size()-int(rank(g.weapons,"no-cap")>0)-int(rank(g.weapons,"ratio-blaster")>0)-int(rank(g.weapons,"brainrot-feed")>0)
    for id in POOL:
        if id=="no-cap-streak" and not shots: continue
        if id=="big-meme" and not close and not rank(g.weapons,"brainrot-feed"): continue
        if id in ["let-him-cook","homie-check"] and not close: continue
        var n := rank(g.passives,id)
        if n == 0 and g.passives.size() >= 4: continue
        if n < (1 if id=="no-u" else 2):
            support.append(card(id,"passive",n+1,DESCRIPTIONS.get(id,"")))
    var result := []
    draw(upgrades,result)
    draw(shared,result)
    draw(support,result)
    var rest := upgrades+shared+support
    while result.size()<3 and not rest.is_empty(): draw(rest,result)
    # Even with three ranks left to earn, they can all belong to one weapon.
    if result.size()<3: result.append(card("","recover",1,"Recover 8% HP"))
    if result.size()<3: result.append(card("reserve","guard",1,"Shield 8% of max HP for 10 seconds"))
    return result

func evolution(g) -> Array:
    var tickets := int(g.run_time>=240.0)+int(g.run_time>=420.0)
    var available := []
    if spent < tickets:
        for w in g.weapons:
            if w.level>=3 and not w.has("branch") and BRANCHES.has(w.id):
                available.append(card(w.id,"evolve",w.level,"Choose between "+ " / ".join(BRANCHES[w.id])))
    return available

func branches(item: Dictionary) -> Array:
    var result := []
    for i in 2:
        var choice := card(item.id,"branch",item.level,EFFECTS[item.id][i])
        choice.branch = i+1
        choice.label = BRANCHES[item.id][i]
        result.append(choice)
    return result
