extends RefCounted
## Only the review export and explicit editor tests can load these fixtures.
## The existing map screen owns the controls; ordinary Start Run bypasses them.
const World = preload("res://scripts/solo_world_rules.gd")
const Enemies = preload("res://scripts/solo_enemy_rules.gd")
const PRIORITY := ["absolute-cinema","w-squad","aura-viral","big-chad","so-back","too-sigma",
    "homie-check","let-him-cook","no-cap-streak","w-wifi","six-to-seven","no-u"]
var candidate := true
var dense := false
var weapon := ""
var passive := ""
var controls: Array[Button] = []
var roles: Array[String] = []
var options: Array[String] = []
var role := ""
var origin := 0.0
var step := 0
var game
var panel
var lab_label: Label

func install(owner, menu) -> void:
    game = owner
    panel = menu
    controls.assign([menu._button("",_weapon),menu._button("",_passive),menu._button("",_density),
        menu._button("",_compare),menu._button("COMBAT LAB  /  REVIEW",_launch,true)])
    for button in controls:
        button.add_theme_font_size_override("font_size",17)
    lab_label = game._make_label(Vector2.ZERO,14)
    lab_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lab_label.add_theme_color_override("font_color",Color("9ff7ff"))
    lab_label.add_theme_constant_override("outline_size",5)
    lab_label.hide()

func refresh(left: float, top: float, width: float) -> void:
    var hero: Dictionary = game.HEROES[game.hero_index]
    if role != hero.role:
        role = hero.role
        roles.assign([hero.starter])
        for id in game.WEAPONS:
            if game.WEAPONS[id].role == role and id != hero.starter: roles.append(id)
        weapon = roles[0]
        options.assign(["","mix"])
        var data: Dictionary = game.SoloOfferRulesScript.PASSIVE_DATA
        for id in PRIORITY+data.keys():
            if id not in options and data[id].role in ["",role]: options.append(id)
        passive = ""
    var w := width*2+20
    for i in 5:
        var columns := 2 if i < 2 else 3
        var span := (w+10)/columns
        controls[i].position = Vector2(left+span*(i if i<2 else i-2),top+(0 if i<2 else 52))
        controls[i].size = Vector2(span-10,46)
    controls[4].disabled = panel.selected.is_empty()
    _labels()

func _labels() -> void:
    controls[0].text = "GEAR   /   "+str(game.WEAPONS[weapon].name).to_upper()
    var name := "NONE" if passive == "" else "COMBO" if passive == "mix" else str(game.SoloOfferRulesScript.PASSIVE_DATA[passive].name)
    controls[1].text = "PASSIVE   /   "+name.to_upper()
    controls[2].text = "DENSE" if dense else "NORMAL"
    controls[3].text = "CANDIDATE" if candidate else "BASELINE"

func _weapon() -> void:
    weapon = roles[(roles.find(weapon)+1)%roles.size()]
    _labels()

func _passive() -> void:
    passive = options[(options.find(passive)+1)%options.size()]
    _labels()

func _density() -> void:
    dense = not dense
    _labels()

func _compare() -> void:
    candidate = not candidate
    _labels()

func _launch() -> void:
    if game.mode != "maps" or panel.selected.is_empty() or not game.combat_review(): return
    game.enemy_qa_profile = game.profile
    game.profile = game.profile.duplicate(true)
    game.combat_lab = self
    game.map_id = panel.selected
    game.start_run(game.hero_index)

func prepare() -> void:
    var ids := [] if passive == "" else [passive]
    if passive == "mix":
        ids = ["aura-viral","six-to-seven","w-squad"]
        ids.append_array({"tank":["big-chad","so-back"],"melee":["let-him-cook","homie-check"],"ranged":["no-cap-streak","w-wifi"]}[role])
    if weapon != game.hero.starter:
        game._apply_card({"type":"weapon","id":weapon,"rarity":"common","level":1})
        game.weapons.remove_at(0)
    for id in ids:
        game._apply_card({"type":"passive","id":id,"rarity":game.SoloOfferRulesScript.PASSIVE_DATA[id].rarity,"level":1})
    game.passive_feedback.reset()
    game.run_time = 9.0 if "big-chad" in ids else 11.0 if "w-wifi" in ids else 0.0
    origin = game.run_time
    step = 0
    game.spawn_timer = INF
    game.aura = 100
    if passive in ["too-sigma","so-back"]: game.hp = game.max_hp*0.32
    elif "homie-check" in ids: game.hp = game.max_hp*0.74
    game.enemies.clear()
    # Stationary, high-health targets as in Batch 01. The first is in front
    # of the idle hero, in reach of every starter. No synthetic hit events.
    for i in (34 if dense else 6):
        var kind := "beta" if i%3==0 else "npc"
        var radius: float = Enemies.DATA[kind].radius
        var distance := 77.0 if i==0 else 88.0+6*i if i<6 else 154.0+34*(i%3)
        for attempt in 12:
            var point: Vector2 = game.player_pos+Vector2.DOWN.rotated(i*2.4+attempt*0.28)*distance
            if World.walkable(point,radius,game.map_geometry) and World.clear_line(game.player_pos,point,game.map_geometry):
                game._spawn_enemy(kind,{"pos":point,"add":true})
                var enemy: Dictionary = game.enemies.back()
                enemy.speed = 0.0
                enemy.hp = 10000.0
                enemy.max = 10000.0
                enemy.born = origin
                break
    print("Combat Lab ",game.hero.id," ",game.hero_appearance," ",game.map_id," ",weapon," ",ids," candidate=",candidate," dense=",dense)

func tick_inputs() -> void:
    # Feed the actual resolver, including mitigation, caps and shield ordering.
    var elapsed: float = game.run_time-origin
    if step == 0 and elapsed >= 1.36:
        step = 1
        if passive in ["too-sigma","so-back"]:
            game._deal_damage_to_player((game.shield+game.max_hp*0.13)/(1.0-game.hero.resist))
        elif role == "tank" or passive == "no-u":
            game._deal_damage_to_player(game.max_hp*0.13)
    elif step == 1 and elapsed >= 3.26:
        step = 2
        if role == "tank": game._deal_damage_to_player(game.max_hp*0.12)

func status() -> void:
    lab_label.visible = game.mode == "playing"
    lab_label.position = game.presentation.position+Vector2(0,104)
    lab_label.size.x = game.presentation.view.x
    lab_label.text = "LAB   /   %s   ·   %s   ·   E FLEX   R RESET   B COMPARE   M AUDIO   T MOTION   L SETUP" % [
        "CANDIDATE" if candidate else "BASELINE","DENSE" if dense else "NORMAL"]

func key(code: int) -> bool:
    match code:
        KEY_R: game.start_run(game.hero_index)
        KEY_B:
            _compare()
            game.start_run(game.hero_index)
        KEY_M: game._toggle_sound()
        KEY_T: game._toggle_motion()
        KEY_L:
            var selected: int = game.hero_index
            var appearance: String = game.hero_appearance
            game._return_to_menu()
            game.hero_appearance = appearance
            game.open_map_select(selected)
            panel._select(game.map_id)
        _: return false
    return true
