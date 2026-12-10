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
	if s.squad == null or s.W["rocket"] or s.W["flame"] or G.sim_time < float(s.get_meta("ammo_ask_cd", 0.0)):
		return false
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
	# anyone else, dry: a mate close by throws him a magazine
	if s.reserve <= 0 and s.mag < int(s.W["mag"]) * 0.5:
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
		if far != null and s.task in [null, "", "hold", "advance", "post"] and not s.broken:
			AI.release_cover(s)
			s.task = "get_mag"
			s.set_meta("mag_from", far)
			s.set_meta("mag_t", G.sim_time)
			AI.go_to(s, far.pos, 4.8)
			events["walk"] = int(events.get("walk", 0)) + 1
			G.fx.callout(s, G.pick(["I'm dry, coming to you for a mag!", "Out of ammo, moving to you!", "Need a mag, I'm coming over!"]))
	return false

# a magazine (two if he has plenty) from one man's pouches to another's, tossed across
static func _give(giver, s) -> void:
	var n = 2 if giver.reserve >= int(giver.W["mag"]) * 4 else 1
	s.reserve = mini(s.reserve + int(s.W["mag"]) * n, int(s.W["mag"]) * int(s.W["mags"]))
	giver.reserve = maxi(0, giver.reserve - int(giver.W["mag"]) * n)
	_toss(giver.head_pos() + Vector3(0, 0.1, 0), s.chest())
	events["mag"] += 1

# walking over to a mate for a magazine: handed over once he's close, given up after 25 s
static func _fetch(s) -> bool:
	var m = s.get_meta("mag_from") if s.has_meta("mag_from") else null
	if m == null or not is_instance_valid(m) or m.state != "alive" or m.reserve < int(m.W["mag"]) * 2 or s.reserve > 0 \
			or G.sim_time - float(s.get_meta("mag_t", 0.0)) > 25.0 or s.broken:
		var why = "mate gone" if m == null or not is_instance_valid(m) or m.state != "alive" else ("mate short" if m.reserve < int(m.W["mag"]) * 2 else ("got some" if s.reserve > 0 else ("too long, %.0f m off" % G.dist2d(s.pos, m.pos) if G.sim_time - float(s.get_meta("mag_t", 0.0)) > 25.0 else "broke")))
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
	if s.move_target == null and s.route == null or (s.move_target is Vector3 and G.dist2d(s.move_target, m.pos) > 4.0):
		AI.go_to(s, m.pos, 4.8)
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
	if s.move_target == null and s.route == null:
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
