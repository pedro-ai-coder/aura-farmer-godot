extends Control
## Map-local sandbox sheet. No profile writes or equipment commits until launch.
const N = preload("res://scripts/neon_arcade.gd")
const Rules = preload("res://scripts/solo_offer_rules.gd")
const TIERS := ["common","rare","epic","legendary"]
const FRAME := Vector2(1020,610)
var lab
var slots: Array = []
var sheet := Panel.new()
var rows := []
var hint := Label.new()
var seed_field := SpinBox.new()
var preset := OptionButton.new()
var scenario := OptionButton.new()
var mode := Button.new()
var title := Label.new()
var selected := ""
var candidates := []

func place(c: Control, x: int, y: int, w: int, h: int, pts := 16) -> void:
    sheet.add_child(c)
    c.position = Vector2(x,y)
    c.size = Vector2(w,h)
    c.add_theme_font_size_override("font_size",pts)
    if c is Button:
        c.clip_text = true
        for state in ["normal","hover","pressed","disabled","focus"]:
            var box := N.box(Color("242138") if state=="normal" else Color("171625"),N.MAGENTA if state in ["hover","pressed","focus"] else Color("494362"),2)
            box.skew = Vector2.ZERO
            box.set_content_margin_all(5)
            if state=="focus": box.bg_color = Color.TRANSPARENT
            c.add_theme_stylebox_override(state,box)
        if c is OptionButton:
            c.get_popup().add_theme_font_size_override("font_size",17)

func note(value: String, x: int, y: int, w: int, tint: Color=N.MUTED) -> void:
    var label := Label.new()
    label.text = value
    label.add_theme_color_override("font_color",tint)
    label.add_theme_font_override("font",N.Base.DISPLAY)
    place(label,x,y,w,24,14)

func button(value: String,x: int,y: int,w: int,fn: Callable) -> Button:
    var b := Button.new()
    b.text = value
    b.pressed.connect(fn)
    place(b,x,y,w,41)
    return b

func install(owner_lab) -> void:
    lab = owner_lab
    mouse_filter = MOUSE_FILTER_STOP
    var shade := ColorRect.new()
    shade.color = Color("090815ee")
    add_child(shade)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(sheet)
    sheet.add_theme_stylebox_override("panel",N.Base.box(N.PANEL,Color("696180"),2,6))
    sheet.size = FRAME
    title.add_theme_font_override("font",N.Base.DISPLAY)
    title.add_theme_color_override("font_color",N.LIME)
    place(title,28,17,720,36,24)
    button("DISCARD",855,16,136,hide)
    note("START FROM",30,71,250)
    place(preset,30,99,315,41)
    preset.item_selected.connect(_load)
    note("SCENARIO",365,71,210)
    place(scenario,365,99,240,41)
    for name in lab.SCENARIOS: scenario.add_item(name)
    scenario.item_selected.connect(func(i): hint.text=lab.DESCRIPTIONS[i])
    note("SEED",624,71,110)
    seed_field.min_value = 1
    seed_field.max_value = 999999
    seed_field.update_on_text_changed = true
    place(seed_field,624,99,142,41)
    note("COMBAT",788,71,190)
    place(mode,788,99,202,41)
    mode.pressed.connect(func(): mode.text = "BASELINE" if mode.text=="COMBAT V2" else "COMBAT V2")
    for x in [30,520]:
        note("WEAPONS" if x==30 else "PASSIVES",x,165,220,N.WHITE)
        note("RARITY",x+260,165,115)
        note("LEVEL",x+393,165,75)
    for i in 8:
        var x := 30 if i<3 else 520
        var y := 198+51*(i if i<3 else i-3)
        var item := OptionButton.new()
        item.fit_to_longest_item = false
        place(item,x,y,249,42)
        item.item_selected.connect(_choose.bind(i))
        var tier := button("",x+259,y,120,_tier.bind(i))
        var level := button("",x+389,y,80,_level.bind(i))
        rows.append([item,tier,level])
    note("ONE LEGENDARY",30,366,400,N.MAGENTA)
    note("Click weapon rarity or any level to cycle.",30,394,465)
    note("Passive rarities are fixed. Pick — to unequip.",30,420,470)
    place(hint,30,463,956,50,17)
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hint.add_theme_color_override("font_color",Color("9ff7ff"))
    button("RESET TO STARTER",30,541,228,func(): preset.select(0); _load(0))
    button("APPLY BUILD",537,541,201,_apply.bind(false))
    var run := button("RUN SANDBOX",752,541,238,_apply.bind(true))
    run.add_theme_color_override("font_color",N.LIME)
    hide()

func layout() -> void:
    size = lab.panel.size
    var k := minf(1.0,minf((size.x-20)/FRAME.x,(size.y-20)/FRAME.y))
    sheet.scale = Vector2.ONE*k
    sheet.position = (size-FRAME*k)*0.5

func open() -> void:
    title.text = "COMBAT LAB   /   "+lab.role.to_upper()+"   /   "+str(lab.game.hero_appearance).to_upper()
    candidates = [lab.roles,[]]
    for id in Rules.PASSIVE_DATA:
        if Rules.PASSIVE_DATA[id].role in ["",lab.role]: candidates[1].append(id)
    preset.clear()
    preset.add_item("Starter only")
    for code in lab.options.slice(1,5): preset.add_item(code+"   "+lab.builds[code].archetype)
    preset.add_item("Custom")
    preset.set_item_disabled(5,true)
    var idx: int = lab.options.find(lab.passive)
    preset.select(idx if idx in [1,2,3,4] else 5)
    scenario.select(lab.scenario)
    mode.text = "COMBAT V2" if lab.candidate else "BASELINE"
    seed_field.value = lab.scenario_seed
    populate(lab.loadout())
    hint.text = lab.DESCRIPTIONS[lab.scenario]
    layout()
    show()
    move_to_front()
    preset.grab_focus()

func _load(i: int) -> void:
    populate(lab.from_id(lab.options[i] if i>0 else "",lab.roles[0]))
    hint.text = "Starter only" if i==0 else lab.builds[lab.options[i]].experience

func populate(build: Dictionary) -> void:
    slots = [{},{},{},{},{},{},{},{}]
    for j in build.weapons.size(): slots[j]=build.weapons[j].duplicate()
    for j in build.passives.size(): slots[3+j]=build.passives[j].duplicate()
    refresh()

func refresh() -> void:
    for i in 8:
        var pick: OptionButton = rows[i][0]
        pick.clear()
        pick.add_item("—")
        var data: Dictionary = lab.game.WEAPONS if i<3 else Rules.PASSIVE_DATA
        var it: Dictionary = slots[i]
        for id in candidates[0 if i<3 else 1]:
            pick.add_item(data[id].name)
            var index := pick.item_count-1
            if it.get("id","")==id: pick.select(index)
            elif slots.any(func(other): return other.get("id","")==id): pick.set_item_disabled(index,true)
        rows[i][1].disabled = i>=3 or it.is_empty()
        rows[i][2].disabled = it.is_empty() or it.get("rarity","")=="legendary"
        rows[i][1].text = str(it.get("rarity","")).to_upper()
        rows[i][1].modulate = Color("ffce59") if it.get("rarity","")=="legendary" else N.WHITE
        rows[i][2].text = "" if it.is_empty() else "LV %d" % it.level

func build() -> Dictionary:
    return {"weapons":slots.slice(0,3).filter(func(it):return not it.is_empty()),
        "passives":slots.slice(3).filter(func(it):return not it.is_empty())}

func change(i: int,it: Dictionary) -> void:
    var prior: Dictionary = slots[i]
    slots[i] = it
    if not lab.legal(build()):
        slots[i] = prior
        hint.text = "Keep at least one weapon. Remove the current legendary before selecting another."
    else:
        preset.select(5)
        hint.text = "Empty slot" if it.is_empty() else lab.tip(it,mode.text=="COMBAT V2")
    refresh()

func _choose(idx: int,i: int) -> void:
    if idx==0:
        change(i,{})
        return
    var id: String = candidates[0 if i<3 else 1][idx-1]
    change(i,{"id":id,"level":1,"rarity":"common" if i<3 else Rules.PASSIVE_DATA[id].rarity})

func _tier(i: int) -> void:
    var it: Dictionary = slots[i].duplicate()
    it.rarity = TIERS[(TIERS.find(it.rarity)+1)%4]
    it.level = mini(it.level,Rules.CAPS[it.rarity])
    change(i,it)

func _level(i: int) -> void:
    var it: Dictionary = slots[i].duplicate()
    it.level = 1+int(it.level)%int(Rules.CAPS[it.rarity])
    change(i,it)

func _apply(run: bool) -> void:
    if run and lab.panel.selected.is_empty():
        hint.text = "Apply build and choose a map first."
        return
    if not lab.legal(build()): return
    lab.custom = build().duplicate(true)
    lab.passive = "custom"
    lab.scenario = scenario.selected
    lab.scenario_seed = int(seed_field.value)
    lab.candidate = mode.text=="COMBAT V2"
    lab._labels()
    hide()
    if run: lab._launch()
