extends SceneTree

var cool := "--cool" in OS.get_cmdline_user_args()

const Maps = preload("res://scripts/solo_maps.gd")
const Cast = preload("res://scripts/entrance_cast.gd")
const Camera = preload("res://scripts/entrance_choreography.gd")
const Sheets = preload("res://scripts/full_hero_atlases.gd")
var seen := {}
var failed := false

func draw(_canvas, _feet, hero, appearance, pose, ctx):
    ctx.hero_id = hero
    ctx.appearance = appearance
    seen[Sheets.frame_index(pose.state, ctx)] = true

func expect(value: bool, label: String):
    if not value:
        push_error(label)
        failed = true

func _initialize():
    call_deferred("verify")

func click(button: Button):
    for down in [true, false]:
        var event := InputEventMouseButton.new()
        event.position = button.get_global_rect().get_center()
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = down
        root.push_input(event, true)

func verify():
    var g = load("res://tests/sigma_entrance/garage.tscn").instantiate()
    root.add_child(g)
    if cool:
        g.select_identity(1)
        g._sync_pose()
    root.size = Vector2i(1920, 1080)
    var game = g.game
    game.presentation._window_changed()
    await process_frame
    var e = game.hero_entrance
    var stage = e.stage
    var original = game.art.hero_sheets
    var base = original.manifest["cool-kid" if cool else "the-sigma"].duplicate(true)
    expect(g.overlay.visible and g.entrance_sheets == null, "Garage only at startup")
    expect(not g.EntranceSheets.new().prepare_hd("res://project.godot"), "reject wrong bytes")
    for arena in Maps.NAMES:
        for reduced in [false, true]:
            g.play_button.pressed.emit()
            game.set_process(false)
            game.map_select._select(arena)
            game.profile.settings.reducedMotion = reduced
            var before = [game.rng.state, game.run_time, game.run_id, game.profile.duplicate(true)]
            game.map_select._start_run()
            e.set_process(false)
            expect(e.running and e.reduced == reduced and g.controls.visible and stage.arena == arena, "entry")
            var hd = g.entrance_sheets
            if hd == null:
                push_error("missing HD")
                quit(1)
                return
            await process_frame
            await process_frame
            expect(stage.hero_id == ("cool-kid" if cool else "sigma"), "selected hero")
            var entry = hd.manifest["cool-kid" if cool else "the-sigma"]
            expect(stage.game.art.hero_sheets == hd and hd.texture("cool-kid" if cool else "sigma","original","atlas").get_size() == Vector2(3072,3072), "HD source")
            expect(entry.foot_pivot == [384,720] and entry.world_scale * 4 == base.world_scale and Vector2(base.foot_pivot[0],base.foot_pivot[1]) == Vector2(96,180), "pivot and scale")
            var native := Rect2(-96,-180,192,192)
            var scaled := Rect2(-384,-720,768,768)
            print("Pivot ", base.foot_pivot, " types ", typeof(base.foot_pivot[0]), "/", typeof(entry.foot_pivot[0]), " scale ",base.world_scale, " -> ",entry.world_scale)
            expect(native.position * base.world_scale == scaled.position * entry.world_scale and native.size * base.world_scale == scaled.size * entry.world_scale, "world rectangle")
            expect(not g.switch_art.get_global_rect().intersects(e.skip.get_global_rect()), "skip hitbox")
            var order = [24,25,26,27,36,37,38,39,52,53,32,33,34,35]
            for slot in range(14):
                expect(entry.frames[order[slot]].cell_rect == [768*(slot%4),768*floori(slot/4.0),768,768], "cell")
            var lane = e.Stage.ARENAS[arena].lane
            seen.clear()
            for tick in range(1230):
                var t := tick / 120.0
                e.age = t
                e._sync()
                var frame := Camera.sample(t, e.get_viewport_rect().size, e.spawn, lane, game.touch_device, reduced)
                expect(stage.frame == frame and stage.scale == Vector2.ONE * frame.zoom, "camera")
                Cast.draw(self, stage, frame.feet, (-lane).angle(), "cool-kid" if cool else "sigma", "original", frame.shot, t, reduced)
            expect(seen.keys() == ([36,53,32] if reduced else order), "timeline")
            print(arena, " reduced=", reduced, " frames=", seen.keys())
            click(g.switch_art)
            expect(stage.game == game and e.age > 10.0, "A original without restart")
            click(g.replay)
            e.set_process(false)
            expect(e.age == 0 and stage.game == game and stage.arena == arena, "Replay A")
            click(g.switch_art)
            click(g.replay)
            e.set_process(false)
            expect(stage.game.art.hero_sheets == hd and e.age == 0, "Replay B")
            expect(before == [game.rng.state, game.run_time, game.run_id, game.profile], "state")
            expect(game.art.hero_sheets == original and original.manifest["cool-kid" if cool else "the-sigma"] == base, "ordinary sheets")
            g.entrance_sheets = null
            g._apply_art()
            expect(stage.game == game and g.switch_art.disabled, "unavailable fallback")
            e.complete()
            expect(game.mode == "playing" and stage.game == game and g.entrance_sheets == null, "cleanup")
            game._return_to_menu()
            g._process(0)
    for slot in range(2,6):
        g.select_identity(slot)
        g.start_selected()
        game.set_process(false)
        game.map_select._select(Maps.RUIN_ALLEY)
        game.map_select._start_run()
        expect(e.running and stage.game == game and not g.controls.visible and g.entrance_sheets == null, "other identity")
        e.complete()
        game._return_to_menu()
        g._process(0)
    print("Entrance checks failed: ", failed)
    quit(1 if failed else 0)
