extends Node

const Garage = preload("garage.gd")
const Deck = preload("deck.gd")
const MODES := ["Classic Run", "Remix Run", "Combat Lab"]
var garage
var buttons: Array[Button] = []
var menu := CanvasLayer.new()
var modes := VBoxContainer.new()
var lab := VBoxContainer.new()
var back: Button
var options: Array[OptionButton] = []

func _ready() -> void:
    menu.layer = 100
    add_child(menu)
    var background := ColorRect.new()
    background.color = Color("151228")
    menu.add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var scroll := ScrollContainer.new()
    background.add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center := CenterContainer.new()
    center.size_flags_vertical = Control.SIZE_EXPAND_FILL
    center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(center)
    for box in [modes,lab]:
        center.add_child(box)
        box.add_theme_constant_override("separation",10)
        box.custom_minimum_size.x = 292
    lab.hide()
    heading(modes,"CLUTCHPUNKS",30)
    heading(modes,"SIGNATURE  /  REMIX",20)
    heading(modes,"EXPERIMENT   •   No saves",15)
    var details := ["Original rules","Mastery + two evolutions","Controlled builds only"]
    for i in MODES.size():
        var b := button(modes,MODES[i]+"\n"+details[i],choose.bind(i))
        buttons.append(b)
    heading(lab,"COMBAT LAB   /   FIXTURE",20)
    heading(lab,"Pick a hero in the Garage next",15)
    option(["Opening wave","Big Hater"])
    option(["Signature R3","Signature A","Signature B"])
    for i in 2:
        option(["Shared slot %d" % (i+1)]+Deck.SHARED)
        option(["Rank 3","Branch A","Branch B"])
    for i in 4:
        option(["Passive %d" % (i+1)]+Deck.POOL)
    button(lab,"Test setup",launch_lab)
    button(lab,"Back",reset)
    var bar := CanvasLayer.new()
    bar.layer = 99
    add_child(bar)
    back = button(bar,"Modes",reset)
    back.position = Vector2(6,6)
    reset()

func heading(box, line: String, size: int) -> void:
    var label := Label.new()
    label.text = line
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size",size)
    label.add_theme_color_override("font_color",Color("adff83"))
    box.add_child(label)

func button(box, line: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = line
    b.custom_minimum_size.y = 52
    b.pressed.connect(action)
    box.add_child(b)
    return b

func option(names: Array) -> void:
    var o := OptionButton.new()
    for n in names: o.add_item(str(n).replace("-"," ").capitalize())
    o.custom_minimum_size.y = 44
    lab.add_child(o)
    options.append(o)

func reset() -> void:
    if is_instance_valid(garage):
        garage.queue_free()
        garage = null
    back.hide()
    menu.show()
    modes.show()
    lab.hide()
    buttons[1].grab_focus.call_deferred()

func choose(index: int) -> void:
    if index == 2:
        modes.hide()
        lab.show()
        options[0].grab_focus()
    else:
        launch(index,{})

func launch_lab() -> void:
    var setup := {"boss":options[0].selected==1,"signature":options[1].selected,"shared":{},"passives":[]}
    for i in [2,4]:
        if options[i].selected:
            setup.shared[Deck.SHARED[options[i].selected-1]] = options[i+1].selected
    for i in range(6,10):
        if options[i].selected:
            var id: String = Deck.POOL[options[i].selected-1]
            if not setup.passives.has(id): setup.passives.append(id)
    launch(2,setup)

func launch(index: int, setup: Dictionary) -> void:
    menu.hide()
    garage = Garage.new()
    garage.rules = index
    garage.setup = setup
    garage.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(garage)
    garage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    back.text = "‹ Modes  /  "+MODES[index]

func _process(_delta: float) -> void:
    back.visible = is_instance_valid(garage) and garage.active and not garage.selection_open
