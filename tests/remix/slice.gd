extends SceneTree

func _initialize(): call_deferred("verify")
func pick(g,id):
    for i in g.selection.size():
        if g.selection[i].id==id:
            g.pick_upgrade(i)
            g._confirm_selection()
            return true
    return false

func verify():
    var menu = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(menu)
    await process_frame
    menu.buttons[1].pressed.emit()
    var garage = menu.garage
    await process_frame
    garage.play_button.pressed.emit()
    var g = garage.game
    g.set_process(false)
    g.map_select.choices[&"ruin-alley"].pressed.emit()
    g.map_select.start.pressed.emit()
    g.hero_entrance.skip.pressed.emit()
    print("entry ",g.mode,g.weapons)
    if g.mode!="playing": quit(1);return
    for n in range(2,24):
        g._gain_xp(30+8*g.level+g.level*g.level)
        g._open_choice()
        if g.mode!="choice":continue
        if g.selection.size()!=3:quit(1);return
        if not pick(g,"no-cap") and not pick(g,"ratio-blaster"):
            pick(g,g.selection[0].id)
    print("drafts ",g.deck.drafts," ",g.weapons,g.passives)
    if g.deck.drafts!=16: quit(1);return
    for t in [239.99,240.0,419.99,420.0]:
        g.run_time = t
        g._check_legendary_window()
        if t in [240.0,420.0]:
            if not pick(g,"no-cap" if t==240.0 else "ratio-blaster"):quit(1);return
            g.pick_upgrade(0)
            g._confirm_selection()
        elif g.mode!="playing": quit(1);return
    print("controlled ",g.deck.times)
    if g.deck.spent!=2: quit(1);return
    g._deal_damage_to_player(99999)
    if g.mode!="lost": quit(1);return
    g.retry_button.pressed.emit()
    if g.mode!="playing" or g.weapons.size()!=1 or g.deck.spent!=0:quit(1);return
    print("PASS controlled loss and retry")
    quit()
