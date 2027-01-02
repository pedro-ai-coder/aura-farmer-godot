extends SceneTree
## Controlled tests. No balance or natural play claim.
const Deck = preload("res://scripts/remix/deck.gd")
class Reference extends "res://scripts/solo_run.gd":
    func _save_profile() -> void: pass
    func _load_profile() -> void: _restore_profile(ProfileStoreScript.defaults())

var failures := 0
func expect(ok,why):
    if not ok:
        failures += 1
        push_error(why)

func _initialize(): call_deferred("verify")

func capture(g):
    return var_to_bytes([g.mode,g.run_time,g.player_pos,g.hp,g.shield,g.aura,g.weapons,g.passives,g.enemies,g.pickups,g.player_shots,g.weapon_areas,g.rng.state,g.kills,g.total_xp])

func verify():
    var menu = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(menu)
    await process_frame
    menu.buttons[0].pressed.emit()
    var base = Reference.new()
    root.add_child(base)
    var classic = menu.garage.game
    for game in [classic,base]:
        game.set_process(false)
        game.start_run(0)
    for tick in 600:
        base._advance(1.0/60)
        classic._advance(1.0/60)
        if capture(base)!=capture(classic):
            expect(false,"Classic divergence "+str(tick))
            break
    base.rng.randf()
    expect(capture(base)!=capture(classic),"RNG mutation missed")
    print("Classic 600 substeps and RNG negative ",failures)
    base.queue_free()
    menu.reset()
    await process_frame
    menu.buttons[2].pressed.emit()
    menu.options[0].select(1)
    menu.options[1].select(2)
    menu.options[2].select(1)
    menu.options[3].select(1)
    menu.options[6].select(4)
    menu.launch_lab()
    var garage = menu.garage
    garage.select_button.pressed.emit()
    garage.hero_cards[5].pressed.emit()
    garage.play_button.pressed.emit()
    var g = garage.game
    g.set_process(false)
    g.map_select.choices[&"ruin-alley"].pressed.emit()
    g.map_select.start.pressed.emit()
    g.hero_entrance.skip.pressed.emit()
    expect(g.hero.id=="alpha" and g.hero_appearance=="female" and g.weapons[0].id=="cope-shield" and g.weapons[0].branch==2 and g.weapons[1].branch==1,"Lab loadout")
    g._advance(0.016)
    expect(g.boss_spawned and g.enemies[0].hp==30000 and g.no_u_qa_label.visible,"boss lab")
    var boss = g.enemies[0]
    for i in 140: g._advance(1.0/60)
    expect(g.boss_read.contains("DODGE") and is_equal_approx(g.hazard_zones[0].at-g.hazard_zones[0].lock_at,0.55),"anticipation")
    for i in 60: g._advance(1.0/60)
    expect(g.boss_read.contains("PUNISH") and boss.exposed_until>g.run_time,"punish")
    g._stagger_enemy(boss,50)
    expect(boss.stagger_added==20,"stagger cap")
    g._hit_enemy(boss,999999)
    expect(g.mode=="won","controlled win")
    g.retry_button.pressed.emit()
    expect(g.mode=="playing" and g.run_time==600,"lab retry")
    print("Lab Block Queen + boss warning, recovery, win, retry ",failures)
    g.lab.clear()
    var guards := 0
    for kit in 3:
        for seed in 32:
            var a = Deck.new()
            var b = Deck.new()
            a.random.seed = seed
            b.random.seed = seed
            var inventory = {"weapons":[{"id":g.HEROES[kit].starter,"level":1}],"passives":[]}
            for level in Deck.LEVELS:
                var offers = a.draft(inventory)
                if offers.size()!=3: print("exhaustion ",seed," ",level," ",inventory.weapons.map(func(w):return [w.id,w.level]),inventory.passives.map(func(w):return [w.id,w.level]))
                expect(offers==b.draft(inventory) and offers.size()==3,"seeded draft")
                var ids = []
                for c in offers:
                    expect(not c.id in ids,"duplicate")
                    ids.append(c.id)
                    if c.type=="guard": guards+=1
                    if c.type in ["recover","guard"]: continue
                    var passive = c.type=="passive"
                    var items = inventory.passives if passive else inventory.weapons
                    expect(c.level==Deck.rank(items,c.id)+1 and c.level<=(4 if not passive else (1 if c.id=="no-u" else 2)),"rank")
                    if c.level==1: expect(items.size()<(4 if passive else 3) and c.id in (Deck.POOL if passive else Deck.SHARED),"illegal acquisition")
                var item = offers[(seed+level)%3]
                if item.type in ["recover","guard"]:continue
                var target = inventory.passives if item.type=="passive" else inventory.weapons
                if item.level==1: target.append(item)
                else:
                    for equipped in target:
                        if equipped.id==item.id:equipped.level=item.level
    expect(guards>0,"seed 17 saturation not exercised")
    print("96 seeded inventories x16 ",failures)
    g.start_run(0)
    g.run_time=421
    g._check_legendary_window()
    expect(g.mode=="playing" and g.deck.spent==0,"bank")
    g.weapons[0].level=3
    g._check_legendary_window()
    expect(g.mode=="choice" and g.selection.size()==1,"late offer")
    for i in 2:
        if i==1:
            expect(g.clean_cut_skin.offer_parts[0].name.text=="Final Verdict" and g.clean_cut_skin.offer_parts[1].name.text=="Return to Sender","visible branch names")
        g.pick_upgrade(0)
        g._confirm_selection()
    expect(g.mode=="playing" and g.deck.spent==1 and g.deck.evolution(g).is_empty(),"duplicate evolution")
    for id in Deck.BRANCHES:
        var observations = []
        for branch in [1,2]:
            g.start_run(0)
            g.weapons[0]={"id":id,"timer":0.0,"rarity":"common","level":3,"branch":branch}
            g._spawn_enemy("boss",{"pos":g.player_pos+Vector2.RIGHT*50})
            var target = g.enemies[0]
            g.weapon_activations[id]=1 if id=="touch-grass" else 2
            g.chad_successful_activations=2
            g.combo_target=target.id
            g.combo=2
            g._fire_weapons(0)
            for frame in 72:
                g.run_time+=1.0/60
                g._tick_passives(1.0/60)
                g._step_weapon_areas()
                g._step_player_shots(1.0/60)
            expect(g.primary_hits==1 and g.aura==1,"proc count "+id)
            observations.append([target.hp,g.shield,g.weapons[0].timer,target.stagger])
        expect(observations[0]!=observations[1],"indistinguishable "+id)
    print("18 branch outcomes, one proc per activation ",failures)
    g.start_run(2)
    g.weapons[0].branch=2
    g._grant_weapon_shield("cope-shield",1e4,1)
    expect(is_equal_approx(g.shield,g.max_hp*0.4) and g.banks.is_empty(),"unused credit")
    g._deal_damage_to_player(70)
    expect(g.banks["cope-shield"]==28,"initial cap-limited shield")
    g.weapon_activations["cope-shield"]=1
    g._grant_weapon_shield("cope-shield",1e4,1)
    g._deal_damage_to_player(70)
    expect(is_equal_approx(g.banks["cope-shield"],g._base_power()*0.5),"payback cap")
    g.start_run(2)
    g.weapons[0].branch=2
    g._grant_weapon_shield("cope-shield",8,2)
    g._deal_damage_to_player(10)
    expect(g.banks["cope-shield"]==4,"actual absorption")
    g._spawn_enemy("npc",{"pos":g.player_pos+Vector2.RIGHT*60})
    g._fire_weapons(0)
    expect(g.banks["cope-shield"]==0,"spent once")
    g.start_run(1)
    for i in 6:
        g._spawn_enemy("hater",{"pos":g.player_pos+Vector2.RIGHT*220})
        g.enemies.back().next_attack=0
    g._step_enemies(0.01)
    expect(g.enemies.filter(func(e):return e.phase=="warning").size()==2,"warning budget")
    g._toggle_pause()
    var frozen=capture(g)
    g._process(0.2)
    expect(frozen==capture(g),"pause")
    g._toggle_pause()
    print("Shield, warning budget, pause errors ",failures)
    g.start_run(1)
    for id in ["let-him-cook","homie-check","no-u","aura-viral"]:
        g.passives.append({"id":id,"level":1,"rarity":"common"})
    g._spawn_enemy("boss",{"pos":g.player_pos+Vector2.RIGHT*100})
    boss=g.enemies[0]
    g._deal_damage_to_player(15,boss)
    expect(g.passive_timers.no_u_next==15 and boss.weaken==0.10,"reactive No U")
    var h = g.hp
    g._primary_activation(g.player_pos+Vector2.RIGHT*180)
    expect(g.hp==h and g.cook_stacks==0,"distant sustain")
    for i in 5: g._primary_activation(boss.pos)
    expect(g.hp>h and g.cook_stacks==5 and g.aura==2,"sustain and aura cap")
    g.aura=100
    g._use_flex()
    var shared={}
    g._weapon_hit(boss,5,false,shared)
    expect(g.passive_timers.viral_hits==3 and g.cook_stacks==5,"secondary consumed charge")
    g._weapon_hit(boss,5,true,shared)
    g._weapon_hit(boss,5,true,shared)
    expect(g.passive_timers.viral_hits==2 and g.cook_stacks==0,"one charge per pair")
    g._toggle_pause()
    g.presentation.open_build()
    g._update_text()
    expect(g.presentation.equipment_headings[1].text.contains("4 SLOTS") and not g.presentation.equipment_slots[7].panel.visible,"fifth slot")
    print("Passive reach, No U, Flex charges, build errors ",failures)
    g.start_run(0)
    g._spawn_enemy("reply-guy",{"pos":g.player_pos+Vector2.RIGHT*45})
    g._weapon_hit(g.enemies[0],2000,false,{})
    expect(g.kills==1 and g.aura==0 and g.primary_hits==0,"secondary event Aura leak")
    g._spawn_enemy("reply-guy",{"pos":g.player_pos+Vector2.RIGHT*45})
    g._weapon_hit(g.enemies[0],2000,true,{})
    expect(g.kills==2 and g.aura==10,"primary event Aura missing")
    menu.reset()
    await process_frame
    menu.buttons[1].pressed.emit()
    garage=menu.garage
    g=garage.game
    for slot in 6:
        garage.select_button.pressed.emit()
        garage.hero_cards[slot].pressed.emit()
        garage.play_button.pressed.emit()
        g.set_process(false)
        var map_id = &"msg-factory" if slot>=3 else &"ruin-alley"
        g.map_select.choices[map_id].pressed.emit()
        g.map_select.start.pressed.emit()
        g.hero_entrance.skip.pressed.emit()
        expect(g.mode=="playing" and g.map_id==map_id and g.hero_appearance==garage.IDENTITIES[slot][1] and g.hero_index==slot%3,"appearance "+str(slot))
        expect(g.weapons.size()==1 and g.weapons[0].id==["no-cap","keyboard-warrior","cope-shield"][slot%3] and g.passives.is_empty(),"starter")
        g._return_to_menu()
        garage._process(0)
    print("Event Aura negative, six Remix starts, both maps errors ",failures)
    quit(int(failures>0))
