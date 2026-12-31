extends "res://tests/sigma_entrance/check.gd"

func usable(g, e) -> bool:
    var targets := [g.switch_art, g.replay, e.skip]
    var rects := []
    for button in targets:
        var rect: Rect2 = button.get_global_rect()
        print(button.text, " ", rect, " safe ", e.safe)
        if not button.is_visible_in_tree() or button.disabled or not e.safe.encloses(rect) or rect.size.y < 48:
            return false
        for prior in rects:
            if rect.intersects(prior):
                return false
        rects.append(rect)
    return true

func verify():
    var g = load("res://tests/sigma_entrance/garage.tscn").instantiate()
    root.add_child(g)
    if selected:
        g.select_identity(selected)
        g._sync_pose()
    var game = g.game
    root.size = Vector2i(390, 844)
    game.presentation._window_changed()
    await process_frame
    g.play_button.pressed.emit()
    game.set_process(false)
    game.map_select._select(Maps.MSG_FACTORY)
    game.map_select._start_run()
    var e = game.hero_entrance
    e.set_process(false)
    await process_frame
    await process_frame
    if not e.running or g.entrance_sheets == null or not usable(g, e):
        push_error("Narrow HD entry or hitboxes")
        quit(1)
        return
    var sheet: WeakRef = weakref(g.entrance_sheets)
    var atlas: WeakRef = weakref(g.entrance_sheets.texture(hero,appearance,"atlas"))
    click(g.switch_art)
    root.size = Vector2i(320, 640)
    game.presentation._window_changed()
    await process_frame
    e._sync()
    await process_frame
    if sheet.get_ref() != null or atlas.get_ref() != null or not is_same(e.stage.game, game) or not usable(g, e):
        push_error("Narrow original or resized hitboxes")
        quit(1)
        return
    e._process(0.05)
    click(g.replay)
    e.set_process(false)
    if e.age != 0 or not is_same(e.stage.game, game):
        push_error("Original replay failed")
        quit(1)
        return
    click(g.switch_art)
    await process_frame
    sheet = weakref(g.entrance_sheets)
    atlas = weakref(g.entrance_sheets.texture(hero,appearance,"atlas"))
    if not usable(g, e) or not is_same(e.stage.game.art.hero_sheets, sheet.get_ref()):
        push_error("HD restore")
        quit(1)
        return
    var saved: Vector2 = g.replay.position
    g.replay.position = g.switch_art.position
    if usable(g, e):
        push_error("Overlap escaped detection")
        quit(1)
        return
    g.replay.position = saved
    e._process(0.05)
    click(g.replay)
    e.set_process(false)
    if e.age != 0 or atlas.get_ref() == null or not is_same(e.stage.game.art.hero_sheets, sheet.get_ref()):
        push_error("HD replay failed")
        quit(1)
        return
    click(e.skip)
    if game.mode != "playing" or not is_same(e.stage.game, game) or g.entrance_sheets != null:
        push_error("Live HD exit did not restore the stage")
        quit(1)
        return
    # Let this coroutine's temporary strong references leave scope first.
    call_deferred("released", g, sheet, atlas)

func released(g, sheet: WeakRef, atlas: WeakRef):
    var game = g.game
    var e = game.hero_entrance
    print("Exit ",game.mode," stage restored ", is_same(e.stage.game, game), " owner ",g.entrance_sheets, " sheet ",sheet.get_ref()," atlas ",atlas.get_ref())
    if game.mode != "playing" or not is_same(e.stage.game, game) or sheet.get_ref() != null or atlas.get_ref() != null:
        push_error("Live HD exit or retained reference")
        quit(1)
        return
    if g.EntranceSheets.new().prepare_hd("res://project.godot", g.HD[Sheets.slug(hero, appearance)].hashes.atlas, hero, appearance):
        push_error("Wrong source accepted")
        quit(1)
        return
    print("PASS narrow A/B, Replay, overlap rejection, Skip and HD reference release")
    quit()
