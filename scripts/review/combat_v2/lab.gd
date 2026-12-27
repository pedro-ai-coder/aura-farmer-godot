extends RefCounted
## Only the review export and explicit editor tests can load these fixtures.
## The existing map screen owns the controls; ordinary Start Run bypasses them.
const Neon = preload("res://scripts/neon_arcade.gd")
const World = preload("res://scripts/solo_world_rules.gd")
const Enemies = preload("res://scripts/solo_enemy_rules.gd")
const PRIORITY := ["absolute-cinema","w-squad","aura-viral","big-chad","so-back","too-sigma",
    "homie-check","let-him-cook","no-cap-streak","w-wifi","six-to-seven","no-u"]
var builds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/review/combat_v2/matrix.json")).builds
var scenario_seed := 451
var damage := {}
var waste := 0.0
var candidate := true

func record_hit(id: String, before: float, after: float) -> void:
    damage[id] = damage.get(id,0.0)+maxf(0,before-maxf(0,after))

var dense := false
var weapon := ""
var passive := ""
var controls: Array[Button] = []
var roles: Array[String] = []
var options: Array[String] = []
var previous_aim := false
var previous_point := Vector2.ZERO
var role := ""
var origin := 0.0
var step := 0
var game
var panel
var lab_label: Label
var quick: Array[Button] = []
const SHORTCUTS := [KEY_R,KEY_C,KEY_B,KEY_TAB,KEY_F]
const SCENARIOS := ["Training lane","Moving pack","Dense horde","Ranged pressure","Elites","Big Hater","Shield pressure","Low HP recovery","Natural wave"]
const DESCRIPTIONS := [
    "Synthetic • lined-up dummies. Test aim, cleave and primary triggers.",
    "Moving • pursue runners and hold a combo against real close-range attacks.",
    "Horde • successive groups of 24. Control the flanks and keep an escape route.",
    "Ranged • dodge snipers and mobile shooters. Test zone commitment.",
    "Elites • break shields against armored and charging enemies.",
    "Boss • Big Hater with live attacks. Watch the windups and stagger windows.",
    "Synthetic • real attackers plus repeated damage pulses. Test shield consumption.",
    "Synthetic • start at 32% HP. A controlled hit triggers recovery before enemies close.",
    "Natural • regular opening wave with live spawns, pickups and progression."]
var scenario := 0
var editor
var validator
var custom := {}
var last := {}
var last_setup := ""
var reviewing := false
var breakdown: Label
var triggers := {}
var control_hits := 0
var reinforcements := 0.0
var recharge_count := 0
var setup_key := ""

func proc(id: String) -> void:
    triggers[id] = int(triggers.get(id,0))+1

func legal(build: Dictionary) -> bool:
    return validator.valid_build(game,game.HEROES[game.hero_index].id,build)

func tip(it: Dictionary, experimental: bool) -> String:
    if experimental:
        var info: Dictionary = load(game.COMBAT_ROOT+"rules.gd").GUIDE
        if it.id in info: return info[it.id]
    if it.id in game.WEAPONS: return str(game.WEAPONS[it.id].name)+"  /  "+str(it.rarity).to_upper()
    return game.PassiveFeedbackScript.inspection(it.id,it.level)

func from_id(code: String,gear: String) -> Dictionary:
    var ws := [gear]
    var ps := [] if code=="" else [code]
    var legend := ""
    if code in builds:
        ws = builds[code].weapon_ids
        ps = builds[code].passive_ids
        legend = builds[code].legendary_id
    elif code=="mix":
        ps = ["aura-viral","six-to-seven","w-squad"]
        ps.append_array({"tank":["big-chad","so-back"],"melee":["let-him-cook","homie-check"],"ranged":["no-cap-streak","w-wifi"]}[role])
    var out := {"weapons":[],"passives":[]}
    for id in ws: out.weapons.append({"id":id,"level":1,"rarity":"legendary" if id==legend else "common"})
    for id in ps: out.passives.append({"id":id,"level":1,"rarity":game.SoloOfferRulesScript.PASSIVE_DATA[id].rarity})
    return out

func loadout() -> Dictionary:
    return custom if passive=="custom" else from_id(passive,weapon)


func install(owner, menu) -> void:
    game = owner
    panel = menu
    validator = load("res://tests/passive_vfx_lab/scenario_builds.gd" if OS.has_feature("editor") else game.COMBAT_ROOT+"scenario_builds.gd")
    editor = preload("editor.gd").new()
    panel.add_child(editor)
    editor.install(self)
    breakdown = game._make_label(Vector2.ZERO,17)
    breakdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
    breakdown.add_theme_stylebox_override("normal",Neon.Base.box(Color("100f1af5"),Neon.MAGENTA,2,6))
    breakdown.add_theme_constant_override("line_spacing",5)
    breakdown.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    breakdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    breakdown.hide()
    controls.assign([menu._button("",editor.open),menu._button("",_passive),menu._button("",_density),
        menu._button("",_compare),menu._button("COMBAT LAB  /  REVIEW",_launch,true)])
    for button in controls:
        button.add_theme_font_size_override("font_size",17)
    lab_label = game._make_label(Vector2.ZERO,14)
    lab_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lab_label.add_theme_color_override("font_color",Color("9ff7ff"))
    lab_label.add_theme_constant_override("outline_size",5)
    for code in SHORTCUTS:
        var button: Button = game._make_button("",Vector2.ZERO,Vector2(108,34))
        button.focus_mode = Control.FOCUS_NONE
        button.add_theme_font_override("font",Neon.Base.DISPLAY)
        button.add_theme_font_size_override("font_size",13)
        for state in ["normal","hover","pressed"]:
            var box := Neon.box(Color(Neon.INK,0.88),Neon.MAGENTA if state != "normal" else Color("9587ac"))
            box.set_content_margin_all(2)
            button.add_theme_stylebox_override(state,box)
        button.add_theme_color_override("font_color",Neon.WHITE)
        button.add_theme_color_override("font_hover_color",Neon.LIME)
        button.pressed.connect(key.bind(code))
        quick.append(button)
    close()

func close() -> void:
    lab_label.hide()
    for button in quick: button.hide()

func refresh(left: float, top: float, width: float) -> void:
    var hero: Dictionary = game.HEROES[game.hero_index]
    if role != hero.role:
        role = hero.role
        roles.assign([hero.starter])
        for id in game.WEAPONS:
            if game.WEAPONS[id].role == role and id != hero.starter: roles.append(id)
        weapon = roles[0]
        options.assign([""])
        for code in builds:
            if builds[code].kit == role: options.append(code)
        options.append("mix")
        var data: Dictionary = game.SoloOfferRulesScript.PASSIVE_DATA
        for id in PRIORITY+data.keys():
            if id not in options and data[id].role in ["",role]: options.append(id)
        passive = ""
    if editor.visible: editor.layout()
    var w := width*2+20
    for i in 5:
        var columns := 2 if i < 2 else 3
        var span := (w+10)/columns
        controls[i].position = Vector2(left+span*(i if i<2 else i-2),top+(0 if i<2 else 52))
        controls[i].size = Vector2(span-10,46)
    controls[4].disabled = panel.selected.is_empty()
    _labels()

func _labels() -> void:
    controls[0].text = "EDIT BUILD   /   SANDBOX"
    var name := "STARTER"
    if passive in builds: name = passive+"  "+builds[passive].archetype
    elif passive=="custom": name = "CUSTOM BUILD"
    elif passive=="mix": name = "COMBO"
    elif passive!="": name = game.SoloOfferRulesScript.PASSIVE_DATA[passive].name
    controls[1].text = "PRESET   /   "+name.to_upper()
    controls[2].text = SCENARIOS[scenario].to_upper()
    controls[3].text = "COMBAT V2" if candidate else "BASELINE"

func _passive() -> void:
    passive = options[(options.find(passive)+1)%options.size()]
    _labels()

func _density() -> void:
    scenario = (scenario+1)%SCENARIOS.size()
    _labels()

func _compare() -> void:
    candidate = not candidate
    _labels()

func _launch() -> void:
    if game.mode != "maps" or panel.selected.is_empty() or not game.combat_review(): return
    if not legal(loadout()): return
    previous_aim = game.manual_aim
    previous_point = game.aim_point
    game.manual_aim = false
    game.enemy_qa_profile = game.profile
    game.profile = game.profile.duplicate(true)
    game.combat_lab = self
    game.map_id = panel.selected
    game.start_run(game.hero_index)

func leave() -> void:
    reviewing = false
    breakdown.hide()
    close()
    game.manual_aim = previous_aim
    game.aim_point = previous_point

func prepare() -> void:
    damage.clear()
    waste = 0.0
    game.rng.seed = scenario_seed
    reviewing = false
    breakdown.hide()
    triggers.clear()
    control_hits = 0
    recharge_count = 0
    var build := loadout()
    setup_key = str([build,scenario,scenario_seed,game.map_id,game.hero.id,game.hero_appearance,dense])
    if setup_key != last_setup: last.clear()
    last_setup = setup_key
    game.weapons.clear()
    var ids := []
    for it in build.weapons+build.passives:
        var kind := "weapon" if it.id in game.WEAPONS else "passive"
        if kind=="passive": ids.append(it.id)
        for lv in range(1,it.level+1):
            game._apply_card({"type":kind if lv==1 else "upgrade_"+kind,"id":it.id,"rarity":it.rarity,"level":lv})
    game.passive_feedback.reset()
    game.aura = 100
    step = 0
    game.enemies.clear()
    game.run_time = 0.0
    origin = 0.0
    reinforcements = 5.0
    if scenario==8: return
    game.spawn_timer = INF
    if "big-chad" in ids: game.passive_timers.big_chad_next = 1.0
    if "w-wifi" in ids: game.passive_timers.wifi_next = 1.0
    if scenario==7 or (scenario==0 and passive in ["too-sigma","so-back","T4"]): game.hp = game.max_hp*0.32
    elif "homie-check" in ids: game.hp = game.max_hp*0.74
    if scenario!=0:
        spawn_group()
        return
    # Stationary, high-health targets as in Batch 01. The first is in front
    # of the idle hero, in reach of every starter. No synthetic hit events.
    for i in (34 if dense else 6):
        var kind := "beta" if i%3==0 else "npc"
        var radius: float = Enemies.DATA[kind].radius
        var distance := 77.0 if i==0 else 88.0+6*i if i<6 else 154.0+34*(i%3)
        if role == "ranged" and not dense: distance = 190+18*i
        for attempt in 12:
            var axis := Vector2.RIGHT if role == "ranged" and not dense else Vector2.DOWN
            var point: Vector2 = game.player_pos+axis.rotated(i*2.4+attempt*0.28)*distance
            if not dense and attempt == 0:
                if role == "ranged" and i < 4: point = game.player_pos+Vector2(135+52*i,0)
                if role == "melee" and i == 1: point = game.player_pos+Vector2.DOWN.rotated(1.27)*81
            if World.walkable(point,radius,game.map_geometry) and World.clear_line(game.player_pos,point,game.map_geometry):
                game._spawn_enemy(kind,{"pos":point,"add":true})
                var enemy: Dictionary = game.enemies.back()
                enemy.speed = 0.0
                enemy.hp = 10000.0
                enemy.max = 10000.0
                enemy.born = origin
                break
    print("Combat Lab ",game.hero.id," ",game.hero_appearance," ",game.map_id," ",passive if passive in builds else weapon," ",ids," candidate=",candidate," dense=",dense)

func spawn_group() -> void:
    var pool: Array = [[],["reply-goblin","npc","ratio-ram"],["npc","hater","beta","reply-goblin"],
        ["doomscroller","ping-sniper","hater"],["beta","ratio-ram"],["boss"],["ratio-ram","beta"],["npc","hater"]][scenario]
    var count: int = [0,8,24,7,3,1,4,4][scenario]
    var offset: float = game.rng.randf()*TAU
    for i in count:
        var kind: String = pool[i%pool.size()]
        var radius: float = Enemies.DATA[kind].radius*(1.2 if scenario==4 else 1.0)
        for attempt in 16:
            var axis := Vector2.from_angle(offset+i*2.4+attempt*0.4)
            var distance: float = (290 if scenario in [3,7] else 135)+36*(i%4)
            if scenario==5: distance = 245 if role=="ranged" else 148
            var point: Vector2 = game.player_pos+axis*distance
            if not World.walkable(point,radius,game.map_geometry): continue
            if game.enemies.any(func(e):return point.distance_to(e.pos)<radius+e.radius+5): continue
            game._spawn_enemy(kind,{"pos":point,"add":true,"elite":scenario==4,"telegraph":game.run_time>0})
            break
    if scenario==5:
        game.boss_spawned = true
        game.big_hater_presentation.entrance_at = game.run_time
        game.combat_audio.begin_boss(game.run_time)

func tick_inputs() -> void:
    # Feed the actual resolver, including mitigation, caps and shield ordering.
    var elapsed: float = game.run_time-origin
    if scenario!=0:
        if scenario in [1,2,3,4,6,7] and elapsed>=reinforcements:
            reinforcements += 5.0
            if game.enemies.size()<[0,6,16,5,2,0,3,3][scenario]: spawn_group()
        if scenario==6 and elapsed>=1.36+step*2.0:
            step+=1
            game._deal_damage_to_player(game.max_hp*0.07)
        if scenario==7 and step==0 and elapsed>=0.5:
            step=1
            game._deal_damage_to_player((game.shield+game.max_hp*0.13)/(1.0-game.hero.resist))
        return
    if step == 0 and elapsed >= 1.36:
        step = 1
        if passive in ["too-sigma","so-back","T4"]:
            game._deal_damage_to_player((game.shield+game.max_hp*0.13)/(1.0-game.hero.resist))
        elif role == "tank" or passive == "no-u":
            game._deal_damage_to_player(game.max_hp*0.13)
    elif step == 1 and elapsed >= 3.26:
        step = 2
        if role == "tank": game._deal_damage_to_player(game.max_hp*0.12)

func status() -> void:
    if game.mode not in ["playing","lost","won"]:
        breakdown.hide()
        close()
        return
    var view: Vector2 = game.presentation.view
    var start: Vector2 = game.presentation.position+Vector2(view.x*0.5,74)
    lab_label.show()
    lab_label.position = start+Vector2(-230,-15)
    lab_label.size.x = 460
    lab_label.text = "LAB   /   %s   /   %s" % ["COMBAT V2" if candidate else "BASELINE",SCENARIOS[scenario].to_upper()]
    lab_label.text += "  /  SEED %d\nDMG %.0f   HIT %d   HEAL %.0f   BLOCK %.0f   LOST %.0f" % [scenario_seed,game.run_metrics.damage,game.primary_hits,game.run_metrics.healing,game.run_metrics.protection,waste]
    var labels := ["R  RESET","C  SWAP","B  REFILL","TAB  LIVE" if reviewing else "TAB  STATS","F  SETUP"]
    breakdown.visible = reviewing
    if reviewing:
        breakdown.position = start+Vector2(-302,66)
        breakdown.size = Vector2(604,398)
        breakdown.text = report()
    var w := minf(110,(view.x-12)/5.0)
    for i in quick.size():
        quick[i].show()
        quick[i].add_theme_font_size_override("font_size",clampi(int(w/8),10,13))
        quick[i].position = start+Vector2((i-2.5)*w,23)
        quick[i].size = Vector2(w-4,34)
        quick[i].text = labels[i]

func key(code: int) -> bool:
    if game.combat_lab != self or game.mode not in ["playing","won","lost","paused"]: return false
    if code==KEY_TAB and game.mode!="paused":
        reviewing = not reviewing
        game._clear_touch()
        status()
        return true
    if code==KEY_B:
        if game.mode=="playing" and game.flex_time<=0 and not reviewing:
            game.flex_lock = 0
            game.aura = 100
            recharge_count+=1
        return true
    match code:
        KEY_N:
            scenario_seed += 1
            game.start_run(game.hero_index)
        KEY_R: game.start_run(game.hero_index)
        KEY_C:
            last = snapshot()
            _compare()
            game.start_run(game.hero_index)
        KEY_U: game._toggle_sound()
        KEY_T: game._toggle_motion()
        KEY_F:
            var selected: int = game.hero_index
            var appearance: String = game.hero_appearance
            game._return_to_menu()
            game.hero_appearance = appearance
            game.open_map_select(selected)
            panel._select(game.map_id)
        _: return false
    return true

func snapshot() -> Dictionary:
    var m: Dictionary = game.run_metrics
    var lines := PackedStringArray()
    for item in game.weapons:
        lines.append("%s  %.0f" % [game.WEAPONS[item.id].name,damage.get(item.id,0)])
    var procs := PackedStringArray()
    for id in triggers: procs.append("%s ×%d" % [id,triggers[id]])
    return {"title":"COMBAT V2" if candidate else "BASELINE","time":game.run_time-origin,
        "dmg":m.damage,"hits":game.primary_hits,"flex":m.flex_damage,"heal":m.healing,"block":m.protection,
        "control":control_hits,"weapons":"   /   ".join(lines),"triggers":"   /   ".join(procs),"refills":recharge_count}

func report() -> String:
    var now := snapshot()
    var lines := PackedStringArray(["COMBAT REPORT    •    "+SCENARIOS[scenario].to_upper()+"    •    SEED "+str(scenario_seed)])
    for data in [last,now]:
        if data.is_empty():
            lines.append("Press C to save this result and replay the other mode.")
            continue
        lines.append("%s    /    %.1fs    •    %d refills" % [data.title,data.time,data.refills])
        lines.append("Damage %.0f    •    Primary %d    •    Flex %.0f    •    Control %d" % [data.dmg,data.hits,data.flex,data.control])
        lines.append("Healing %.1f    •    Absorbed %.1f" % [data.heal,data.block])
        lines.append(data.weapons)
        lines.append("Triggers   "+(data.triggers if data.triggers!="" else "—"))
        lines.append("")
    return "\n".join(lines)
