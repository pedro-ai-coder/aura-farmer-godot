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
const SHORTCUTS := [KEY_R,KEY_C,KEY_U,KEY_T,KEY_F]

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
    var name := str(passive)+" "+str(builds[passive].archetype) if passive in builds else "NONE" if passive == "" else "COMBO" if passive == "mix" else str(game.SoloOfferRulesScript.PASSIVE_DATA[passive].name)
    controls[1].text = "PASSIVE   /   "+name.to_upper()
    controls[0].disabled = passive in builds
    if passive in builds:
        controls[0].text = "PRIMARY  /  "+str(game.WEAPONS[builds[passive].weapon_id].name).to_upper()
        controls[1].text = name.to_upper()
    controls[2].text = "DENSE" if dense else "NORMAL"
    controls[3].text = "COMBAT V2" if candidate else "BASELINE"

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
    previous_aim = game.manual_aim
    previous_point = game.aim_point
    game.manual_aim = false
    game.enemy_qa_profile = game.profile
    game.profile = game.profile.duplicate(true)
    game.combat_lab = self
    game.map_id = panel.selected
    game.start_run(game.hero_index)

func leave() -> void:
    close()
    game.manual_aim = previous_aim
    game.aim_point = previous_point

func prepare() -> void:
    damage.clear()
    waste = 0.0
    game.rng.seed = scenario_seed
    var ids := [] if passive == "" else [passive]
    if passive == "mix":
        ids = ["aura-viral","six-to-seven","w-squad"]
        ids.append_array({"tank":["big-chad","so-back"],"melee":["let-him-cook","homie-check"],"ranged":["no-cap-streak","w-wifi"]}[role])
    if passive in builds:
        var preset: Dictionary = builds[passive]
        ids = preset.passive_ids
        for id in preset.weapon_ids:
            if id != game.hero.starter:
                game._apply_card({"type":"weapon","id":id,"rarity":"common","level":1})
        if preset.legendary_id in game.WEAPONS:
            game._apply_card({"type":"promote_weapon","id":preset.legendary_id,"rarity":"legendary","level":1})
    elif weapon != game.hero.starter:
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
    if passive in ["too-sigma","so-back","T4"]: game.hp = game.max_hp*0.32
    elif "homie-check" in ids: game.hp = game.max_hp*0.74
    game.enemies.clear()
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

func tick_inputs() -> void:
    # Feed the actual resolver, including mitigation, caps and shield ordering.
    var elapsed: float = game.run_time-origin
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
    if game.mode != "playing":
        close()
        return
    var view: Vector2 = game.presentation.view
    var start: Vector2 = game.presentation.position+Vector2(view.x*0.5,74)
    lab_label.show()
    lab_label.position = start+Vector2(-230,-15)
    lab_label.size.x = 460
    lab_label.text = "LAB   /   %s   /   %s" % ["COMBAT V2" if candidate else "BASELINE","DENSE" if dense else "NORMAL"]
    lab_label.text += "  /  SEED %d\nDMG %.0f   HIT %d   HEAL %.0f   BLOCK %.0f   LOST %.0f" % [scenario_seed,game.run_metrics.damage,game.primary_hits,game.run_metrics.healing,game.run_metrics.protection,waste]
    var labels := ["R  RESET","C  SWAP","U  SOUND" if game.profile.settings.sound else "U  MUTED",
        "T  REDUCED" if game.profile.settings.reducedMotion else "T  MOTION","F  SETUP"]
    var w := minf(110,(view.x-12)/5.0)
    for i in quick.size():
        quick[i].show()
        quick[i].add_theme_font_size_override("font_size",clampi(int(w/8),10,13))
        quick[i].position = start+Vector2((i-2.5)*w,23)
        quick[i].size = Vector2(w-4,34)
        quick[i].text = labels[i]

func key(code: int) -> bool:
    if game.combat_lab != self or game.mode not in ["playing","won","lost","paused"]: return false
    match code:
        KEY_N:
            scenario_seed += 1
            game.start_run(game.hero_index)
        KEY_R: game.start_run(game.hero_index)
        KEY_C:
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
