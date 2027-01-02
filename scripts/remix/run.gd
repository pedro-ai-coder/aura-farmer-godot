extends "session.gd"

const Deck = preload("deck.gd")
const Recorder = preload("recorder.gd")
var deck := Deck.new()
var recorder := Recorder.new()
var lab := {}
var banks := {}
var combo_target := -1
var combo := 0
var result := {}

func _ready() -> void:
    passive_feedback = preload("feedback.gd").new()
    super()
    if no_u_qa_label==null:
        no_u_qa_label = _make_label(Vector2.ZERO,16)
        no_u_qa_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        no_u_qa_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        no_u_qa_label.hide()

func qa_context() -> Dictionary:
    return {"session_type":"remix" if lab.is_empty() else "lab","scenario_config":lab}

func start_run(index: int) -> void:
    deck = Deck.new()
    banks.clear()
    boss_read = ""
    exposure.clear()
    boss_damage = 0
    result.clear()
    combo_target = -1
    combo = 0
    super(index)
    if mode != "playing": return
    deck.random.seed = rng.seed
    legendary_spent = true
    if not lab.is_empty():
        _configure_lab()
    recorder.start(self,{})
    recorder.run_started(self)

func _configure_lab() -> void:
    var setup: Dictionary = lab.shared.duplicate()
    setup[hero.starter] = lab.signature
    weapons.clear()
    for id in [hero.starter]+lab.shared.keys():
        var w := {"id":id,"timer":0.0,"level":3,"rarity":"common"}
        if setup[id] and Deck.BRANCHES.has(id): w.branch = setup[id]
        weapons.append(w)
    for id in lab.passives:
        if Deck.POOL.has(id): passives.append({"id":id,"level":1,"rarity":"common"})
    no_u_runtime.on_equipment_committed(self,[])
    _recompute_max_hp()
    if lab.boss:
        event_index = SoloEnemyRulesScript.EVENT_SCHEDULE.size()
        wave = 5
        run_time = SoloClock.BOSS_AT
    _show_ui()

func _process(delta: float) -> void:
    var start := Time.get_ticks_usec()
    super(delta)
    if mode in ["build","choice","won","lost"] and clean_cut_skin.layout_key!=skin_key:
        _remix_text()
    if recorder.enabled: recorder.frame(self,Time.get_ticks_usec()-start)

func _gain_xp(amount: float) -> void:
    var previous := level
    super(amount)
    for n in range(previous+1,level+1):
        if not lab.is_empty() or not Deck.LEVELS.has(n): pending_choices -= 1

func _open_legendary() -> void:
    pass

func _check_legendary_window() -> void:
    if mode!="playing" or not lab.is_empty() or run_time<240 or deck.spent>=2: return
    var cards := deck.evolution(self)
    if not cards.is_empty(): _choose(cards)

func _open_choice() -> void:
    if mode=="playing" and pending_choices>0: _choose(deck.draft(self))

func _choose(cards: Array) -> void:
    selection.assign(cards)
    mode = "choice"
    selected_card_index = -1
    _clear_touch()
    _show_ui()

func _apply_card(card: Dictionary, _replace_id: String = "") -> void:
    if mode!="choice" or not selection.has(card): return
    if card.type=="evolve":
        _choose(deck.branches(card))
        return
    var id: String = card.id
    var old_ids: Array = passives.map(func(p): return p.id)
    var old_max := max_hp
    if card.type=="branch":
        for w in weapons:
            if w.id==id and w.level>=3 and not w.has("branch"):
                w.branch = card.branch
                deck.spent += 1
                deck.times.append(run_time)
    else:
        pending_choices -= 1
        deck.drafts += 1
        var inventory: Array = passives if card.type=="passive" else weapons
        if card.type=="recover":
            _heal_player(max_hp*0.08)
        elif card.type=="guard":
            _grant_weapon_shield("reserve",max_hp*0.08,10)
        elif card.level==1:
            inventory.append({"id":id,"level":1,"rarity":"common","timer":0.0})
        else:
            for item in inventory:
                if item.id==id: item.level = card.level
        _recompute_max_hp()
        hp = minf(max_hp,hp+max_hp-old_max)
        no_u_runtime.on_equipment_committed(self,old_ids)
    recorder.event(self,"pick",card)
    selection.clear()
    mode = "playing"
    _show_ui()
    _check_legendary_window()
    if pending_choices>0: _open_choice()

func _show_ui() -> void:
    super()
    _remix_text()

func _update_text() -> void:
    super()
    _remix_text()

var skin_key := ""

func _remix_text() -> void:
    if presentation==null: return
    if clean_cut_skin!=null and mode in ["build","choice","won","lost"]:
        clean_cut_skin.refresh()
        skin_key = clean_cut_skin.layout_key
    if mode=="choice" and not selection.is_empty():
        var evo: bool = selection[0].type in ["branch","evolve"]
        presentation.title.text = "EVOLVE  /  %d" % (deck.spent+1) if evo else "REMIX  /  %d" % level
        presentation.subtitle.text = "Choose one permanent branch" if evo else "Four weapon ranks • Evolve R3+ at 4:00 and 7:00"
        for i in selection.size():
            var c := selection[i]
            var parts: Dictionary = presentation.card_parts[i]
            parts.meta.text = "EVOLUTION" if evo else "REMIX"
            parts.category.text = c.type.to_upper()+"  /  R"+str(c.level)
            if c.type=="branch": parts.name.text = c.label
            if c.type in ["recover","guard"]:
                parts.name.text = "Recovery" if c.type=="recover" else "Shield"
                parts.category.text = "RECOVERY"
            if c.info!="": parts.body.text = c.info
            parts.comparison.text = c.id.replace("-"," ").capitalize() if evo else "Rank %d" % c.level
            offer_buttons[i].tooltip_text = parts.name.text+" • "+parts.body.text
        if clean_cut_skin!=null:
            # Clean Cut copies and measures the native labels on layout.
            clean_cut_skin.cards_layout()
            var title := "REMIX   /   LV %d" % level
            if evo: title = "CHOOSE A BRANCH" if selection[0].type=="branch" else "EVOLVE A WEAPON"
            clean_cut_skin.heading.text = title
            clean_cut_skin.fit_line(clean_cut_skin.heading,18)
            for i in selection.size():
                var live: Dictionary = clean_cut_skin.offer_parts[i]
                live.meta.text = presentation.card_parts[i].category.text
                if selection[i].type in ["recover","guard"]: live.category.text = "RECOVERY"
    if mode=="build":
        presentation.equipment_headings[1].text = "PASSIVES — 4 SLOTS"
        presentation.subtitle.text = "REMIX  /  3 weapons • 4 passives • %d/2 evolved" % deck.spent
        if presentation.equipment_slots.size()>=8:
            presentation.equipment_slots[7].panel.hide()
            for i in 7:
                var tile: Dictionary = presentation.equipment_slots[i]
                var inventory: Array = weapons if i<3 else passives
                var index := i if i<3 else i-3
                if index>=inventory.size():
                    if i>=3: tile.meta.text = "%d / 4" % (index+1)
                    continue
                var item: Dictionary = inventory[index]
                var evolution := ""
                if item.has("branch"): evolution = Deck.BRANCHES[item.id][item.branch-1]
                tile.meta.text = "R%d" % item.level
                var extra: Dictionary = clean_cut_skin.auxiliary.build_parts[i]
                if item.has("branch"):
                    extra.details.text = evolution+" • "+Deck.EFFECTS[item.id][item.branch-1]
                elif Deck.DESCRIPTIONS.has(item.id):
                    extra.details.text = Deck.DESCRIPTIONS[item.id]
                    extra.status.text = "EQUIPPED"
                elif i<3: extra.details.text = "R3 • "+Deck.THIRD[item.id]
                tile.panel.tooltip_text = extra.details.text
    if no_u_qa_label!=null:
        no_u_qa_label.visible = mode=="playing" and (lab.size()>0 or boss_read!="")
        no_u_qa_label.text = ("LAB • CONTROLLED   " if lab.size()>0 else "")+boss_read
    if mode in ["won","lost"]:
        presentation.subtitle.text = ("REMIX" if lab.is_empty() else "LAB")+" • Session only • %d drafts • %d evolutions" % [deck.drafts,deck.spent]

        clean_cut_skin.auxiliary.caption.text = ("REMIX" if lab.is_empty() else "LAB")+"  /  %d PICKS  /  %d EVO" % [deck.drafts,deck.spent]
        clean_cut_skin.fit_line(clean_cut_skin.auxiliary.caption,14)

func _finish(won: bool) -> void:
    if mode!="playing": return
    result = {"won":won,"time":run_time,"drafts":deck.drafts,"evolutions":deck.times.duplicate(),"kills":kills,"damage":run_metrics.damage}
    result["boss_seconds"] = maxf(0,run_time-SoloClock.BOSS_AT)
    recorder.event(self,"result",result)
    recorder.stop(self,"result")
    var previous := profile.duplicate(true)
    super(won)
    profile = previous

func _deal_damage_to_player(amount: float, source: Dictionary = {}, contact: bool = false, hazard: bool = false) -> void:
    var previous := {}
    for id in ["cope-shield","big-chad"]:
        previous[id] = weapon_shields.get(id,{}).get("remaining",0.0)
    var health := hp
    super(amount,source,contact,hazard)
    if hp<health:
        var cause: String = source.get("kind","environment")
        exposure[cause] = exposure.get(cause,0.0)+health-hp
    for id in previous:
        var used := float(previous[id])-float(weapon_shields.get(id,{}).get("remaining",0.0))
        if used>0 and (id=="big-chad" or weapons[0].get("branch",0)==2):
            banks[id] = minf(_base_power()*0.5,float(banks.get(id,0))+used*0.5)

func _fire_weapons(dt: float) -> void:
    for w in weapons:
        w.timer = maxf(0,w.timer-dt)
        if w.timer>0: continue
        var id: String = w.id
        var cfg: Dictionary = WEAPONS[id]
        var reach := 115.0 if id=="keyboard-warrior" else float(cfg.range)
        var r3: bool = w.level>=3
        var branch: int = w.get("branch",0)
        if r3 and id in ["personal-space","ban-hammer"]: reach += 30
        var closest := _nearest_target(reach)
        if closest.is_empty():
            w.timer = 0.1
            continue
        var count := int(weapon_activations.get(id,0))+1
        weapon_activations[id] = count
        w.timer = float(cfg.interval)*(0.9 if w.level==4 else 1.0)
        var power: float = _base_power()*float(cfg.power)*[1.0,1.0,1.25,1.25,1.5][w.level]
        if hero_state.get("certified",false):
            power *= 1.20
            hero_state.certified = false
        var facing := _aim_direction(closest)
        if id in ["no-cap","ratio-blaster"]:
            _projectile(id,branch,r3,closest,facing,power,reach)
        else:
            var center: Vector2 = closest.pos if id=="brainrot-feed" else player_pos
            var radius := 100.0 if id=="brainrot-feed" else reach
            var arc := float({"keyboard-warrior":135 if r3 else 100,"ban-hammer":120,"touch-grass":180,"chad-hands":90,"cope-shield":100}.get(id,360))
            if id=="brainrot-feed":
                if r3: radius += 25
                if branch==2:
                    radius *= 0.65
                    power *= 1.8
            if id=="touch-grass" and branch==1 and count%2==0: arc = 360
            if id=="personal-space" and branch==2 or id=="ban-hammer" and branch==2:
                w.timer *= 1.25
                power *= 1.45
            if id=="chad-hands" and branch==2: w.timer *= 0.68
            var meme := _passive_level("big-meme")
            radius *= 1.0+0.12*meme
            power *= 1.0-0.05*meme
            var delay := 0.45 if id=="brainrot-feed" else (0.30 if id=="ban-hammer" else 0.0)
            var activation := {"hit":false,"chad_counted":false,"slam":false,"id":id+":"+str(count),"weapon":id,"branch":branch}
            if id=="cope-shield" and branch==2:
                power += float(banks.get(id,0))
                banks[id] = 0
            var paired := id in ["keyboard-warrior","chad-hands"]
            _queue_weapon_area(id,center,facing,radius,arc,power*(0.5 if paired else 1.0),delay,activation,{"enhanced_grass":r3,"weapon_power":1.5 if r3 else 1.0,"shield_legend":id=="cope-shield" and branch==1})
            if id=="brainrot-feed" and branch==1:
                for side in [-1,1]:
                    _queue_weapon_area(id,center+facing.orthogonal()*side*50, facing,radius*0.7,360,power*0.55,0.75+side*0.1,{},{"primary":false})
            if id=="ban-hammer" and branch==1:
                _queue_weapon_area(id,center,facing,240,360,power*0.7,0.8,{},{"primary":false,"shape":"line"})
            if id=="touch-grass" and branch==2:
                passive_timers.trail_until = run_time+1.2
            if paired:
                _queue_weapon_area(id,center,facing,radius,arc,power*0.5,0.12 if id=="keyboard-warrior" else 0.18,activation,{"second":true})
            if id=="keyboard-warrior" and branch==1 and count%3==0:
                _queue_weapon_area(id,center,facing,160,210,power,0.24,activation,{"primary":false})
        attack_flash = 0.22
        attack_target = closest.pos
        visual_facing = (attack_target-player_pos).angle()
    _step_weapon_areas()

func _projectile(id: String, branch: int, r3: bool, closest: Dictionary, facing: Vector2, power: float, reach: float) -> void:
    var cap := id=="no-cap"
    directional_hits += 1
    var streak := _passive_level("no-cap-streak") if directional_hits%5==0 else 0
    var pierce := ((6 if r3 else 4) if cap else 1)+streak+int(hero.id=="sigma" and flex_time>0)
    _queue_player_shot(id,facing,power*(1+0.2*streak),reach,pierce)
    var shot: Dictionary = player_shots.back()
    if streak and not cap and weapon_presentation!=null and weapon_presentation.sigma_feed:
        weapon_presentation.marked.append(shot)
    if cap:
        if r3: shot.radius += 6
        if branch==1:
            _queue_weapon_area(id,player_pos,facing,reach,360,power*0.75,0.55,{},{"primary":false,"shape":"line"})
        elif branch==2:
            _queue_player_shot(id,-facing,power*0.9,reach,6,false,0.65)
            var back: Dictionary = player_shots.back()
            back.pos = player_pos+facing*minf(reach,player_pos.distance_to(closest.pos)+20)
            back.redirect = true
    else:
        if r3: _queue_player_shot(id,facing,power*0.6,reach,1,false,0.10)
        if branch==1:
            for delay in [0.18,0.26]: _queue_player_shot(id,facing,power*0.6,reach,1,false,delay)
        if branch==2:
            shot.damage *= 0.8
            var targets := 0
            for target in enemies:
                if target==closest or player_pos.distance_to(target.pos)>reach: continue
                _queue_player_shot(id,player_pos.direction_to(target.pos),power*0.7,reach,1,false)
                targets += 1
                if targets==3: break

func _step_player_shots(dt: float) -> void:
    for shot in player_shots:
        if shot.get("redirect",false) and run_time>=shot.at:
            shot.direction = Vector2(shot.pos).direction_to(player_pos)
            shot.redirect = false
    super(dt)

func _weapon_hit(enemy: Dictionary, damage: float, primary: bool, activation: Dictionary) -> void:
    var id: String = activation.get("weapon","")
    var branch: int = activation.get("branch",0)
    if id=="trail": _slow(enemy)
    if primary and branch==2:
        if id=="ban-hammer": _stagger_enemy(enemy,15)
        if id=="personal-space" and not SoloEnemyRulesScript.DATA[enemy.kind].boss:
            enemy.pos = SoloWorldRulesScript.move(enemy.pos,player_pos.direction_to(enemy.pos)*65,enemy.radius,map_geometry)
    if primary and not activation.get("boosted",false):
        if id=="personal-space" and branch==1: _grant_weapon_shield("perimeter",max_hp*0.04,2)
        damage += float(banks.get("big-chad",0))
        banks["big-chad"] = 0
        if passive_timers.get("viral_hits",0)>0:
            damage *= 1+0.25*_passive_level("aura-viral")
            passive_timers.viral_hits -= 1
        if passive_timers.get("travel",0)>=300:
            passive_timers.travel = 0
            _slow(enemy)
        if cook_stacks==5 and run_time<cook_expires and player_pos.distance_to(enemy.pos)<=175:
            damage += _base_power()*_passive_level("let-him-cook")
            cook_stacks = 0
        activation.boosted = true
        if activation.get("weapon")=="keyboard-warrior" and activation.branch==2:
            combo = combo+1 if combo_target==enemy.id else 1
            combo_target = enemy.id
            if combo>=3:
                combo = 0
                damage += _base_power()
    super(enemy,damage,primary,activation)

func _qualify_chad_activation(area: Dictionary) -> void:
    var active: Dictionary = area.activation
    if area.id!="chad-hands" or active.chad_counted: return
    super(area)
    if not active.slam: return
    for other in weapon_areas:
        if other.activation==active and other.get("second",false):
            if Deck.rank(weapons,area.id)>=3: other.radius += 35
            other.damage *= [1.0,2.0,0.7][active.branch]

func _slow(enemy: Dictionary) -> void:
    enemy.slow = maxf(enemy.get("slow",0.0),0.25)
    enemy.slow_until = maxf(enemy.get("slow_until",0.0),run_time+1.5)

func _move_player(dt: float) -> void:
    var from := player_pos
    super(dt)
    if _passive_level("caught-4k"):
        passive_timers.travel = minf(300,passive_timers.get("travel",0)+from.distance_to(player_pos))

func _use_flex() -> void:
    var before: int = run_metrics.flexes
    super()
    if run_metrics.flexes>before and _passive_level("aura-viral"):
        passive_timers.viral_hits = 3
        passive_timers.erase("viral_until")

func _heal_player(amount: float, feedback_source: String="") -> void:
    if feedback_source=="": amount *= 1.0+0.08*_passive_level("built-different")
    super(amount,feedback_source)

var resolving_primary := false
var distant := false

func _passive_level(id: String) -> int:
    if resolving_primary and (id=="homie-check" or (id=="let-him-cook" and distant)): return 0
    return super(id)

func _primary_activation(target: Vector2) -> void:
    distant = player_pos.distance_to(target)>175
    resolving_primary = true
    super(target)
    resolving_primary = false
    var sustain := _passive_level("homie-check")
    if not distant and sustain and hp<max_hp and run_time>=passive_timers.get("homie_ready",0):
        passive_timers.homie_ready = run_time+4
        _heal_player(max_hp*(0.02+0.01*sustain),"homie-check")

func _tick_passives(dt: float) -> void:
    super(dt)
    if run_time<passive_timers.get("trail_until",0) and run_time>=passive_timers.get("patch",0):
        passive_timers.patch = run_time+0.3
        _queue_weapon_area("touch-grass",player_pos,Vector2.RIGHT,65,360,_base_power()*0.1,0,{"weapon":"trail"},{"primary":false,"end":run_time+1.0})
    if run_time<passive_timers.get("wifi_until",0) and run_time>=passive_timers.get("wifi_fire",0) and player_pos.distance_to(passive_timers.wifi_center)<=160:
        var enemy := _nearest_target(350)
        if not enemy.is_empty():
            passive_timers.wifi_fire = run_time+0.8
            _queue_player_shot("ratio-blaster",_aim_direction(enemy),_base_power()*0.4*_passive_level("w-wifi"),350,1,false)

func _grant_weapon_shield(source: String, raw_amount: float, duration: float) -> void:
    if source in ["cope-shield","unbothered"]:
        var key := "pulse_"+source
        var pulse: int = weapon_activations.get("cope-shield",0)
        if passive_timers.get(key,-1)==pulse: return
        passive_timers[key] = pulse
    super(source,raw_amount,duration)

# Authored rhythm independent of survival, build and damage.
func _spawn_logic(dt: float) -> void:
    var due := spawn_timer<=dt
    super(dt)
    if not boss_spawned and due and spawn_timer>0:
        var phase := fmod(run_time,60)
        spawn_timer *= 1.45 if phase>=48 else (0.82 if phase>=32 else 1.0)

func _spawn_enemy(kind: String, special: Dictionary={}) -> void:
    if special.has("elite"):
        var phase := fmod(run_time,60)
        if phase>=48 and kind in ["hater","ping-sniper","ratio-ram"]: kind = "npc"
        elif phase>=32 and phase<48 and wave>=2 and next_enemy_id%4==0:
            kind = "ping-sniper" if wave>=4 else "reply-goblin"
    super(kind,special)

func _spawn_hostile_shot(enemy: Dictionary) -> void:
    super(enemy)
    enemy.recover_from = run_time
    enemy.recover_until = run_time+1.0

var boss_read := ""
var boss_damage := 0.0
var exposure := {}

func _step_enemies(dt: float) -> void:
    var slots := 2 if wave<=3 else 3
    var boss := {}
    for e in enemies:
        if e.phase=="warning": slots -= 1
        if e.kind=="boss": boss = e
    for e in enemies:
        if e.kind in ["hater","ping-sniper"] and e.phase=="" and e.born<=run_time and e.next_attack<=run_time:
            if slots<=0: e.next_attack = run_time+0.18
            else: slots -= 1
    super(dt)
    boss_read = ""
    if boss.is_empty(): return
    var end := 0.0
    for zone in hazard_zones:
        if zone.source!=boss: continue
        if zone.get("tracking",false): zone.lock_at = zone.at-0.55
        if zone.at>run_time: boss_read = "DODGE   /   "+str(zone.shape).to_upper()
        else: boss_read = "KEEP CLEAR"
        end = maxf(end,zone.end)
    if end>0:
        boss.recover_from = end
        boss.recover_until = end+1.5
    if run_time>=boss.get("recover_from",INF) and run_time<boss.get("recover_until",0):
        boss.exposed_until = maxf(boss.exposed_until,boss.recover_until)
        boss_read = "PUNISH   /   +10%"
    if run_time<boss.stagger_until: boss_read = "STAGGER   /   +15%"

func _hit_enemy(enemy: Dictionary, amount: float, primary: bool=false, weapon: bool=false) -> void:
    var before: float = enemy.hp
    var before_aura := aura
    super(enemy,amount,primary,weapon)
    # Event kills normally award Aura even without a primary activation.
    if not primary: aura = before_aura
    if enemy.kind=="boss": boss_damage += maxf(0,before-maxf(0,enemy.hp))
