extends "res://tests/passive_vfx_lab/test_lab.gd"

class Probe extends Lab.ReturnSlash:
    var marks := []
    func _paint(_canvas: CanvasItem, cell: int, center: Vector2, extent: Vector2, _alpha: float, angle: float = 0.0) -> void:
        marks.append([cell, center, extent, angle])

func run() -> void:
    var lab = Comparison.instantiate()
    root.add_child(lab)
    lab.set_process(false)
    for i in lab.passive.item_count:
        if lab.passive.get_item_metadata(i) == "no-u":
            lab.passive.select(i)
    for reduced in [false, true]:
        lab.reduced.button_pressed = reduced
        lab.density.select(0)
        lab.replay()
        var a: Lab = lab.games[0]
        var b: Lab = lab.games[1]
        check(a.no_u_vfx.get_script() == Lab.NoUV4 and b.no_u_vfx is Lab.ReturnSlash, "Wrong renderer")
        var probe := Probe.new()
        b.no_u_vfx = probe
        check(a.no_u_vfx._at == -INF, "Replay reset")
        for tick in 150:
            lab._tick()
            check(state(a) == state(b), "Simulation drift")
            check(a.no_u_vfx._at == b.no_u_vfx._at and a.no_u_vfx._contacts == b.no_u_vfx._contacts and a.no_u_vfx._weakened == b.no_u_vfx._weakened, "Event drift")
        print("reduced=", reduced, " at=", b.no_u_vfx._at, " contacts=", b.no_u_vfx._contacts.size(), " incoming=", b.no_u_vfx._incoming)
        check(b.no_u_vfx._at > Lab.START and b.no_u_vfx._contacts.size() > 0, "Missing pulse")
        check(probe._incoming == Vector2.RIGHT and probe._radius == 200, "Source and reach")
        check(is_equal_approx(float(b.passive_timers.no_u_next), probe._at + 15), "Cooldown")
        probe.draw_ground(b, probe._at + 0.03, reduced)
        probe.draw_ground(b, probe._at + 0.19, reduced)
        check(probe.marks.size() == 2 and probe.marks[0][0] == 2 and probe.marks[0][3] == 0, "Return slash")
        check((probe.marks[0][1] == probe.marks[1][1]) == reduced, "Motion")
        probe.marks.clear()
        probe.draw_contacts(b, probe._at + 0.1, reduced)
        check(probe.marks.size() == probe._contacts.size(), "False or missing accents")
        for mark in probe.marks:
            check(mark[1] in probe._contacts and mark[2].x <= 32, "Unresolved accent")
        probe.marks.clear()
        probe.draw_ground(b, probe._at + 1, reduced)
        probe.draw_contacts(b, probe._at + 1, reduced)
        check(probe.marks.is_empty(), "Expired marks")
        lab.replay()
        b.passives.clear()
        var before_hp := b.hp
        for tick in 120:
            lab._tick()
        check(b.hp < before_hp and b.no_u_vfx._at == -INF and a.no_u_vfx._at > Lab.START, "Passive removal")
        print("No passive: HP lost, no pulse. Baseline triggered.")
    lab.free()
    print("failures=", failures)
    quit(1 if failures else 0)
