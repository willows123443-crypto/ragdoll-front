class_name AmmoShare
extends RefCounted
# Ammunition passed between men of a squad.
#   A man who has run dry calls for it and a squad mate close by with rounds to spare tosses him a magazine
#   (or two, if he has plenty): you see it fly across.
#   A machine gunner running low on belts calls for more and the nearest squad mate with rounds to spare
#   carries some up to him, kneels by the gun and hands them over, then goes back to what he was doing.

static var events = {"mag": 0, "belt": 0, "asked": 0}

static func reset() -> void:
	events = {"mag": 0, "belt": 0, "asked": 0}

# once per decision, for every AI soldier; true if he's busy carrying ammo (the rest of his decision waits)
static func step(s) -> bool:
	if s.is_player or s.zombie or s.state != "alive" or s.vehicle != null:
		return false
	if s.task == "carry_ammo":
		return _carry(s)
	if s.task == "get_mag":
		return _fetch(s)
	if s.task == "get_nade":
		return _nade_fetch(s)
	if s.task == "loader":
		return _loader(s)
	# a machine gunner in a squad of four or more gets a loader: the nearest rifleman, who stays at his side
	if s.W["id"] == "lmg" and s.squad != null and G.sim_time > float(s.get_meta("loader_cd", 0.0)) and G.mode != "horde":
		var ld = s.get_meta("loader") if s.has_meta("loader") else null
		if ld == null or not is_instance_valid(ld) or ld.state != "alive" or ld.task != "loader":
			s.set_meta("loader_cd", G.sim_time + 15.0)
			var alive_n = 0
			for m in s.squad["members"]:
				if is_instance_valid(m) and m.state == "alive":
					alive_n += 1
			if alive_n >= 4:
				var best = null
				var bd = 20.0
				for m in s.squad["members"]:
					if m == s or not is_instance_valid(m) or m.is_player or m.state != "alive" or m.broken or m.vehicle != null:
						continue
					if m.cls in ["medic", "engineer", "officer", "radio", "spotter", "sniper"] or m.W["rocket"] or m.W["id"] in ["lmg", "sniper", "flame"]:
						continue
					if not (m.task in [null, "", "hold", "advance", "post"]):
						continue
					# (never the squad leader: the rest follow him, and with him following the gunner nobody
					# led - the playtest's squad walked in a circle 110 m from the flags for five minutes)
					if Squad.leader_of(s.squad) == m:
						continue
					var d = G.dist2d(m.pos, s.pos)
					if d < bd:
						bd = d
						best = m
				if best != null:
					best.task = "loader"
					best.set_meta("loader_for", s)
					s.set_meta("loader", best)
					AI.release_cover(best)
					events["loader"] = int(events.get("loader", 0)) + 1
					if randf() < 0.5:
						G.fx.callout(best, G.pick(["I'll feed the gun!", "On the gun with you!", "I've got your belts!"]))
	if s.grenades <= 0 and s.vis_t == null and not s.broken and s.task in [null, "", "hold", "advance", "post", "clear"] and G.mode != "horde" \
			and G.sim_time > float(s.get_meta("nade_look_cd", 0.0)):
		s.set_meta("nade_look_cd", G.sim_time + 4.0)
		var body = null
		var bd = 6.0
		for o in G.soldiers:
			if o.state != "dead" or o.zombie or o.grenades <= 0 or o.vehicle != null or absf(o.pos.y - s.pos.y) > 1.5:
				continue
			var d = G.dist2d(o.pos, s.pos)
			if d < bd:
				bd = d
				body = o
		if body != null:
			var keep_task = s.task
			s.task = "get_nade"
			s.set_meta("nade_from", body)
			s.set_meta("nade_t", G.sim_time)
			s.set_meta("nade_task", keep_task if keep_task != null else "")
			if bd > 1.6:
				AI.go_to(s, body.pos, 3.5)
			return true
	if s.squad == null or s.W["rocket"] or s.W["flame"] or G.sim_time < float(s.get_meta("ammo_ask_cd", 0.0)):
		return _gun_hunt(s)
	# a machine gunner low on belts: someone brings them up
	if s.W["id"] == "lmg" and s.ammo_frac() < 0.35:
		var b = s.get_meta("bearer") if s.has_meta("bearer") else null
		if b != null and is_instance_valid(b) and b.state == "alive" and b.task == "carry_ammo":
			return false
		s.set_meta("ammo_ask_cd", G.sim_time + 20.0)
		var best = null
		var bd = 35.0
		for m in s.squad["members"]:
			if m == s or not is_instance_valid(m) or m.is_player or m.state != "alive" or m.broken or m.vehicle != null:
				continue
			if m.W["id"] == "lmg" or m.reserve < int(m.W["mag"]) * 2 or str(m.task) in ["medic", "flank_move", "drag", "help_walk", "stretcher", "clear", "carry_ammo", "rearguard"]:
				continue
			var d = G.dist2d(m.pos, s.pos)
			if d < bd and absf(m.pos.y - s.pos.y) < 2.0:
				bd = d
				best = m
		if best != null:
			AI.release_cover(best)
			best.task = "carry_ammo"
			best.set_meta("ammo_for", s)
			best.set_meta("ammo_t", G.sim_time)
			AI.go_to(best, s.pos + G.flat(best.pos - s.pos).normalized() * 0.9, 4.8)
			s.set_meta("bearer", best)
			events["asked"] += 1
			G.fx.callout(s, G.pick(["Belt! I need a belt over here!", "Ammo for the gun!", "I'm nearly out, bring me ammo!"]))
			G.fx.callout(best, G.pick(["Bringing ammo up!", "Coming, hold on!", "Belts on the way!"]))
		return false
	# anyone else, dry: a mate close by throws him a magazine (dry counts a man whose rifle is empty and who's
	# fighting on with his pistol: the pistol had rounds, so he never asked)
	if gun_dry(s) or (s.primary == null and s.reserve <= 0 and s.mag < int(s.W["mag"]) * 0.5):
		s.set_meta("ammo_ask_cd", G.sim_time + 18.0)
		var giver = null
		var gd = 11.0
		for m in s.squad["members"]:
			if m == s or not is_instance_valid(m) or m.is_player or m.state != "alive" or m.vehicle != null or m.zombie:
				continue
			if m.W["rocket"] or m.W["flame"] or m.reserve < int(m.W["mag"]) * 2:
				continue
			var d = G.dist2d(m.pos, s.pos)
			if d < gd and absf(m.pos.y - s.pos.y) < 2.0 and not G.blocked(m.head_pos(), s.head_pos()):
				gd = d
				giver = m
		if giver != null:
			_give(giver, s)
			G.fx.callout(s, G.pick(["I'm out! Ammo!", "Magazine! Anyone!", "I'm dry, need a mag!"]))
			G.fx.callout(giver, G.pick(["Here, catch!", "Mag coming!", "Take this!"]))
			return false
		# nobody close enough to throw one: he goes over to the nearest mate within 30 m who has some
		var far = null
		var fd = 30.0
		for m in s.squad["members"]:
			if m == s or not is_instance_valid(m) or m.is_player or m.state != "alive" or m.vehicle != null or m.zombie:
				continue
			if m.W["rocket"] or m.W["flame"] or m.reserve < int(m.W["mag"]) * 2:
				continue
			var d2 = G.dist2d(m.pos, s.pos)
			if d2 < fd and absf(m.pos.y - s.pos.y) < 3.0:
				fd = d2
				far = m
		# (a man dry in a defensive spot goes too: with "defend" left out, one stood dry for a minute 9 m from a mate
		# with rounds to spare, a wall between them so nothing could be thrown)
		if far != null and s.task in [null, "", "hold", "advance", "post", "defend", "fight", "follow"] and not s.broken:
			AI.release_cover(s)
			s.task = "get_mag"
			s.set_meta("mag_from", far)
			s.set_meta("mag_t", G.sim_time)
			AI.go_to(s, far.pos, 4.8)
			events["walk"] = int(events.get("walk", 0)) + 1
			G.fx.callout(s, G.pick(["I'm dry, coming to you for a mag!", "Out of ammo, moving to you!", "Need a mag, I'm coming over!"]))
			return false
	return _gun_hunt(s)

# out of rounds for his own gun: an empty rifle slung and the pistol out, or nothing left but the last of a magazine
static func gun_dry(s) -> bool:
	if s.zombie:
		return false
	if s.primary != null and s.wid in ["pistol", "silenced"]:
		return int(s.primary[1]) + int(s.primary[2]) <= 0
	if s.W["rocket"] or s.W["flame"] or s.wid in ["pistol", "silenced"]:
		return false
	return s.reserve <= 0 and s.mag < int(s.W["mag"]) * 0.3

# Dry, and no mate close by with rounds to spare: the nearest dead man's gun - his own side's or the enemy's -
# within 40 m that can be got to without walking into the enemy. Before this a man whose rifle ran dry drew
# his pistol and nothing ever sent him for another rifle; only a man still holding his empty rifle went for one,
# and only from 22 m.
static func _gun_hunt(s) -> bool:
	if not gun_dry(s) or s.broken or s.is_player or G.sim_time < float(s.get_meta("gun_hunt_cd", 0.0)):
		return false
	if not (s.task in [null, "", "hold", "advance", "post", "defend", "fight", "hunt", "flank", "follow"]):
		return false
	s.set_meta("gun_hunt_cd", G.sim_time + 3.0)
	# (a squad mate with a magazine to spare comes first: the toss and the walk over to him run before this, and
	# a man walking for one has the task get_mag; a man of another squad close by never hands anything over,
	# and in the first test two men stood dry 2 m and 11 m from a rifle because of one)
	var threat = s.threat if s.has_seen and G.sim_time - s.seen_t < 30.0 else null
	var best = null
	var bs = 1e9
	for o in G.soldiers:
		if o.state != "dead" or o.zombie or o.gun_body == null or not is_instance_valid(o.gun_body) or o.reserve + o.mag <= 0:
			continue
		if o.W["rocket"] or o.W["flame"] or o.W.get("gl", false) or o.wid in ["pistol", "silenced", "pfaust"]:
			continue
		var d = G.dist2d(o.pos, s.pos)
		if d > 40.0 or absf(o.pos.y - s.pos.y) > 1.6 or AI._rs_banned(s, o):
			continue
		var sc = d
		var foe_close = false
		for e in G.soldiers:
			if e.team != s.team and e.state == "alive" and G.dist2d(e.pos, o.pos) < 10.0:
				foe_close = true
				break
		if foe_close:
			continue
		# (one lying further towards the enemy than he is only if it's close and he isn't pinned: in the first
		# test the three men who went for an enemy rifle 28-35 m out towards the enemy were all killed on the way)
		if threat != null and G.dist2d(o.pos, threat) < G.dist2d(s.pos, threat) - 3.0:
			if d > 20.0 or s.supp > 0.6:
				continue
			sc += 10.0
		if sc < bs:
			bs = sc
			best = o
	if best == null:
		events["gun_none"] = int(events.get("gun_none", 0)) + 1
		return false
	AI.release_cover(s)
	s.supply_target = best
	s.task = "resupply"
	s.set_meta("rs_t", G.sim_time)
	AI.go_to(s, best.pos, 5.2)
	events["gun_go"] = int(events.get("gun_go", 0)) + 1
	s.set_meta("gun_hunt", [G.sim_time, G.dist2d(best.pos, s.pos), best.team])
	G.fx.callout(s, G.pick(["I'm out! Going for his rifle!", "Dry! I'll take his gun!", "Out of rounds, grabbing a weapon!"]) if best.team == s.team \
			else G.pick(["I'm out - taking one of theirs!", "Grabbing their rifle!", "Dry! I'll use theirs!"]))
	return true

# ---------------------------------------------------------------- the machine gun's loader
# He keeps a step to the side of the gun and a little behind it, down as low as the gunner; what he sees, the
# gunner is told; with him there a belt goes in and a barrel's changed in a little over half the time
# (Soldier.start_reload and Combat's barrel change look for him); and if the gunner falls he goes to the gun
# and carries on with it.
static func loader_at_gun(g) -> bool:
	if not g.has_meta("loader"):
		return false
	var ld = g.get_meta("loader")
	return ld != null and is_instance_valid(ld) and ld.state == "alive" and ld.task == "loader" and G.dist2d(ld.pos, g.pos) < 2.8

static func _loader(s) -> bool:
	var g = s.get_meta("loader_for") if s.has_meta("loader_for") else null
	# (and a loader whose squad leader has fallen and who now leads goes back to leading)
	if g == null or not is_instance_valid(g) or s.broken or (s.squad != null and Squad.leader_of(s.squad) == s):
		_loader_done(s)
		return false
	if g.state != "alive":
		# the gunner's down: to the gun, and carry on with it
		if g.W["id"] == "lmg" and (g.mag + g.reserve) > 0 and G.dist2d(s.pos, g.pos) < 12.0 and s.W["id"] != "lmg":
			if G.dist2d(s.pos, g.pos) > 1.8:
				if s.move_target == null and s.route == null:
					AI.go_to(s, g.pos, 5.2)
				return true
			s.set_weapon("lmg")
			s.mag = maxi(g.mag, mini(int(s.W["mag"]), g.reserve))
			s.reserve = maxi(0, g.reserve - (s.mag - g.mag if s.mag > g.mag else 0))
			g.mag = 0
			g.reserve = 0
			events["took_gun"] = int(events.get("took_gun", 0)) + 1
			G.fx.callout(s, G.pick(["Gunner's down! I've got the gun!", "I'm on the gun!", "Taking the gun, keep moving!"]))
		_loader_done(s)
		return false
	# beside the gun, a step to the side and a little back, as low as he is
	var fw = Vector3(sin(g.aim_yaw), 0, cos(g.aim_yaw))
	var sd = Vector3(fw.z, 0, -fw.x)
	var spot = g.pos + sd * 1.3 - fw * 0.6
	if G.dist2d(s.pos, spot) > 1.2:
		if s.move_target == null or not (s.move_target is Vector3) or G.dist2d(s.move_target, spot) > 1.5:
			AI.go_to(s, spot, 4.6)
	else:
		AI.stop_move(s)
		s.aim_yaw = G.turn_to(s.aim_yaw, g.aim_yaw, 4.0 * G.DT)
		if g.prone:
			s.prone_t = true
		else:
			s.crouch_t = 1.0
	# what he sees, the gunner knows
	if s.vis_t != null and is_instance_valid(s.vis_t) and s.vis_t.state != "dead":
		AI.add_intel(g, s.vis_t, s.vis_t.pos, 1.0, true)
		if g.vis_t == null and randf() < 0.2:
			var rel = G.flat(s.vis_t.pos - g.pos)
			var side_w = "left" if rel.dot(sd) < 0.0 else "right"
			G.fx.callout(s, G.pick(["Target, %s! %d metres!" % [side_w, int(rel.length())], "Movement %s, by the wall!" % side_w, "There, %s, %d out!" % [side_w, int(rel.length())]]))
	return true

static func _loader_done(s) -> void:
	if s.task == "loader":
		s.task = null
	s.remove_meta("loader_for")
	s.decide_t = 0.0

# a grenade off a body a few steps away: over to it, down on a knee, take it, and back to what he was doing
static func _nade_fetch(s) -> bool:
	var b = s.get_meta("nade_from") if s.has_meta("nade_from") else null
	if b == null or not is_instance_valid(b) or b.grenades <= 0 or s.vis_t != null or G.sim_time - float(s.get_meta("nade_t", 0.0)) > 10.0:
		_nade_done(s)
		return false
	if G.dist2d(s.pos, b.pos) < 1.8:
		AI.stop_move(s)
		s.crouch_t = 1.0
		Medical.work_hands(s, b.chest(), "rummage")
		if G.sim_time - float(s.get_meta("nade_t", 0.0)) > 0.8 and not s.has_meta("nade_took"):
			s.set_meta("nade_took", true)
			var n = mini(b.grenades, 2)
			b.grenades -= n
			s.grenades += n
			events["nade_pick"] = int(events.get("nade_pick", 0)) + 1
			if randf() < 0.3:
				G.fx.callout(s, G.pick(["Got his grenades.", "Taking these.", "He won't need these."]))
			_nade_done(s)
			return false
		return true
	if s.move_target == null and s.route == null:
		AI.go_to(s, b.pos, 3.5)
	return true

static func _nade_done(s) -> void:
	if s.task == "get_nade":
		var kt = str(s.get_meta("nade_task", ""))
		s.task = null if kt == "" else kt
	s.remove_meta("nade_from")
	s.remove_meta("nade_took")
	s.remove_meta("nade_task")
	s.decide_t = 0.0

# a magazine (two if he has plenty) from one man's pouches to another's, tossed across
static func _give(giver, s) -> void:
	if s.primary != null and s.wid in ["pistol", "silenced"]:
		s.from_sidearm()
	var n = 2 if giver.reserve >= int(giver.W["mag"]) * 4 else 1
	s.reserve = mini(s.reserve + int(s.W["mag"]) * n, int(s.W["mag"]) * int(s.W["mags"]))
	giver.reserve = maxi(0, giver.reserve - int(giver.W["mag"]) * n)
	_toss(giver.head_pos() + Vector3(0, 0.1, 0), s.chest())
	events["mag"] += 1

# walking over to a mate for a magazine: handed over once he's close, given up after 25 s
static func _fetch(s) -> bool:
	var m = s.get_meta("mag_from") if s.has_meta("mag_from") else null
	if m == null or not is_instance_valid(m) or m.state != "alive" or m.reserve < int(m.W["mag"]) * 2 or (s.reserve > 0 and not gun_dry(s)) \
			or G.sim_time - float(s.get_meta("mag_t", 0.0)) > 25.0 or s.broken:
		var why = "mate gone" if m == null or not is_instance_valid(m) or m.state != "alive" else ("mate short" if m.reserve < int(m.W["mag"]) * 2 else ("got some" if s.reserve > 0 and not gun_dry(s) else ("too long, %.0f m off" % G.dist2d(s.pos, m.pos) if G.sim_time - float(s.get_meta("mag_t", 0.0)) > 25.0 else "broke")))
		events["fetch stop: " + why] = int(events.get("fetch stop: " + why, 0)) + 1
		s.task = null
		s.remove_meta("mag_from")
		s.decide_t = 0.0
		return false
	if G.dist2d(s.pos, m.pos) < 3.0:
		_give(m, s)
		G.fx.callout(m, G.pick(["Here.", "Take two, make them count.", "There you go."]))
		s.task = null
		s.remove_meta("mag_from")
		s.decide_t = 0.0
		AI.stop_move(s)
		return false
	# (the mate stops and waits for him: he was walking on with the rest of the squad, and in the test the man
	# coming for a magazine never caught him - one was 62 m behind when he gave up)
	if not m.is_player:
		m.set_meta("halt_t", G.sim_time + 2.5)
		if randf() < 0.05:
			G.fx.callout(m, G.pick(["Over here, I've got one!", "Come on, I'll wait!"]))
	if s.move_target == null and s.route == null or (s.move_target is Vector3 and G.dist2d(s.move_target, m.pos) > 4.0):
		AI.go_to(s, m.pos, 5.4)
	return true

static func _carry(s) -> bool:
	var mg = s.get_meta("ammo_for") if s.has_meta("ammo_for") else null
	if mg == null or not is_instance_valid(mg) or mg.state != "alive" or mg.ammo_frac() > 0.7 or G.sim_time - float(s.get_meta("ammo_t", 0.0)) > 40.0 or s.broken:
		var why = "gunner gone" if mg == null or not is_instance_valid(mg) or mg.state != "alive" else ("gunner filled up" if mg.ammo_frac() > 0.7 else ("too long" if G.sim_time - float(s.get_meta("ammo_t", 0.0)) > 40.0 else "broke"))
		events["stop: " + why] = int(events.get("stop: " + why, 0)) + 1
		_done(s)
		return false
	var d = G.dist2d(s.pos, mg.pos)
	if d < 1.9 and absf(s.pos.y - mg.pos.y) < 1.5:
		AI.stop_move(s)
		s.crouch_t = 1.0
		# kneel by the gun and pass the belts over
		if not s.has_meta("hand_over_t"):
			s.set_meta("hand_over_t", 0.0)
			s.decide_t = 1.2
			return true
		var n = 2 if s.reserve >= int(s.W["mag"]) * 4 else 1
		mg.reserve = mini(mg.reserve + int(mg.W["mag"]) * n, int(mg.W["mag"]) * int(mg.W["mags"]))
		s.reserve = maxi(0, s.reserve - int(s.W["mag"]) * n)
		events["belt"] += 1
		G.fx.callout(mg, G.pick(["Got it, thanks!", "Loading!", "Back in business!"]))
		_done(s)
		return false
	# (the gunner waits for him, as a mate waits for a man walking over for a magazine: in the test one carrier
	# chased an advancing gunner for 40 s and caught up only at the end)
	if d < 30.0 and not mg.is_player:
		mg.set_meta("halt_t", G.sim_time + 2.5)
	if s.move_target == null and s.route == null or (s.move_target is Vector3 and G.dist2d(s.move_target, mg.pos) > 3.0):
		AI.go_to(s, mg.pos + G.flat(s.pos - mg.pos).normalized() * 0.9, 4.8)
	return true

static func _done(s) -> void:
	if s.task == "carry_ammo":
		s.task = null
	s.remove_meta("ammo_for")
	s.remove_meta("hand_over_t")
	s.decide_t = 0.0

# the magazine you see fly from one man's hand to the other's
static func _toss(from: Vector3, to: Vector3) -> void:
	if G.fx == null:
		return
	var g = RigidBody3D.new()
	g.collision_layer = G.L_DEBRIS
	g.collision_mask = G.L_WORLD
	g.mass = 0.4
	var cs = CollisionShape3D.new()
	var bs = BoxShape3D.new()
	bs.size = Vector3(0.06, 0.16, 0.04)
	cs.shape = bs
	g.add_child(cs)
	var m = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = bs.size
	m.mesh = bm
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.2, 0.18)
	m.material_override = mat
	g.add_child(m)
	G.fx.add_child(g)
	g.global_position = from
	var T = clampf(0.35 + from.distance_to(to) * 0.05, 0.4, 0.9)
	g.linear_velocity = Vector3((to.x - from.x) / T, (to.y - from.y) / T - 0.5 * G.GRAV * T, (to.z - from.z) / T)
	g.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	G.main.get_tree().create_timer(T + 0.15).timeout.connect(func(): if is_instance_valid(g): g.queue_free())
