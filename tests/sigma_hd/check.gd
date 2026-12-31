extends SceneTree

var selected := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() else 0

func _initialize() -> void:
    call_deferred("check")

func check() -> void:
    var g = load("res://tests/sigma_hd/garage.tscn").instantiate()
    root.add_child(g)
    if selected:
        g.select_identity(selected)
        g._sync_pose()
    root.size = Vector2i(1920, 1080)
    g.game.presentation._window_changed()
    await process_frame
    g._layout()
    print("Window ", root.size, " view ", g.view, " hero ", g.hero_art.size)
    if not (root.size == Vector2i(1920, 1080) and g.view == Vector2(1280, 720) and g.hero_art.size.y == 640):
        push_error("Garage HD: desktop layout")
        quit(1)
        return
    await process_frame
    await process_frame
    if not (g.active and g.overlay.visible and g.poses.size() == 4):
        push_error("Garage HD: initial HD selection")
        quit(1)
        return
    var expected_size: Vector2 = [Vector2(259,298),Vector2(242,308),Vector2(279,309),Vector2(285,295),Vector2(288,304),Vector2(277,314)][selected]
    for expected in [false, true]:
        for down in [true, false]:
            var event := InputEventMouseButton.new()
            event.position = g.compare.get_global_rect().get_center()
            event.button_index = MOUSE_BUTTON_LEFT
            event.pressed = down
            print("Button ", g.compare.get_global_rect(), " input ", event.position, " down ", down)
            root.push_input(event, true)
        print("Expected HD ", expected, " observed ", g.overlay.visible, " age ", g.showcase.age, " offset ", g.showcase.entry_offset)
        if not (g.overlay.visible == expected):
            push_error("Garage HD: A/B click")
            quit(1)
            return
    g.showcase.transition.kill()
    g.showcase.entry_offset = 0.0
    g.hero_art.rotation = 0.0
    g._layout()
    for index in [1, 2, 0, 3]:
        g.showcase._show_frame(index)
        g._sync_pose()
        var original = g.hero_art.texture
        var feet = g.environment.hero_feet
        var home = g.showcase.home
        if not (original.get_size() == expected_size and g.poses[index].get_size() == expected_size * 4):
            push_error("Garage HD: original crop")
            quit(1)
            return
        if not (g.overlay.texture == g.poses[index] and g.overlay.size == g.hero_art.size):
            geometry(g, index)
            push_error("Garage HD: HD texture and size")
            quit(1)
            return
        if not (g.overlay.get_global_transform() == g.hero_art.get_global_transform()):
            push_error("Garage HD: HD transform")
            quit(1)
            return
        g.compare.pressed.emit()
        g._layout()
        if not (g.hero_art.size == home.size and g.hero_art.texture.get_size() == expected_size):
            push_error("Garage HD: original size after toggle")
            quit(1)
            return
        if not (not g.overlay.visible and g.hero_art.self_modulate.a == 1.0):
            push_error("Garage HD: original visibility")
            quit(1)
            return
        if not (g.hero_art.texture == original and g.environment.hero_feet == feet and g.showcase.home == home):
            push_error("Garage HD: texture, ground and home")
            quit(1)
            return
        g.compare.pressed.emit()
        print(index, " ", home, " feet ", feet)
    # Exercise the hosted tween sample and a nearby float rounding boundary.
    for offset in [1.35519623756409, 1.35529623756409]:
        g.showcase.age = 0.15253666666667
        g.showcase.entry_offset = offset
        g.showcase._process(0.0)
        g._sync_pose()
        if not matches(g, 1):
            quit(1)
            return
        g.showcase.entry_offset = 0.0
        g.hero_art.rotation = 0.0
        g._layout()
        g._sync_pose()
        if not matches(g, 1):
            quit(1)
            return
    root.size = Vector2i(390, 844)
    g.game.presentation._window_changed()
    await process_frame
    g._layout()
    for index in [1, 2, 0, 3]:
        g.showcase._show_frame(index)
        g._sync_pose()
        if not matches(g, index):
            quit(1)
            return
    print("Narrow ", g.view, " hero ", g.hero_art.size)
    for i in [(selected+1)%6, (selected+2)%6]:
        var prior: WeakRef = weakref(g.overlay.texture)
        g.select_identity(i)
        g._sync_pose()
        if not (g.overlay.visible and g.compare.visible and g.hero_art.self_modulate.a == 0.0 and prior.get_ref() == null and g.loaded == g.showcase.identity):
            push_error("Garage HD: other identity")
            quit(1)
            return
    g.game.profile.settings.reducedMotion = true
    g.select_identity(selected)
    await process_frame
    await process_frame
    if not (g.overlay.texture == g.poses[0] and g.hero_art.rotation == 0):
        push_error("Garage HD: reduced motion")
        quit(1)
        return
    g.poses.clear()
    g._sync_pose()
    if not (not g.overlay.visible and g.hero_art.self_modulate.a == 1.0):
        push_error("Garage HD: empty fallback")
        quit(1)
        return
    print("PASS Garage HD: four poses, original geometry, identity release, reduced motion, empty fallback")
    quit()

func geometry(g, index: int) -> void:
    print("Pose ", index, " current ", g.showcase.current_frame,
        " texture ", g.overlay.texture, " expected ", g.poses[index],
        " HD %.9f %.9f parent %.9f %.9f" % [g.overlay.size.x, g.overlay.size.y,
        g.hero_art.size.x, g.hero_art.size.y], " transforms ",
        g.overlay.get_global_transform(), " / ", g.hero_art.get_global_transform())

func matches(g, index: int) -> bool:
    geometry(g, index)
    return g.overlay.texture == g.poses[index] and g.overlay.size == g.hero_art.size \
        and g.overlay.position == Vector2.ZERO and g.hero_art.size.y > 0 \
        and g.overlay.get_global_transform() == g.hero_art.get_global_transform()
