class_name Tactics
extends RefCounted
# Squad tactics that need a memory or a bit of coordination:
# - pinned down: men under heavy fire go flat; the squad answers with a base of fire on whoever's
#   shooting and sends the other fireteam round the side
# - calling for help: a squad in trouble radios for it; the nearest squad that isn't busy comes,
#   and any mortar on the side is told where the attackers are
# - clearing buildings: stack up outside the door, grenade in, then go in together
# - defenders inside a building watch its doors and stairs instead of the wall
# - danger memory: each side remembers where its men were killed, keeps out of those places when
#   it can and smokes them when it has to cross

const DANGER_LIFE = 150.0

static var danger: Array = [[], [], [], []]       # per team: {"p", "w", "t"}
static var STORM_FAR = true    # (--rangetest --storm=0: only houses within 45 m are stormed, as before)
static var events = {"pinned": 0, "help": 0, "stack": 0, "danger_smoke": 0, "doorwatch": 0, "screen": 0, "cover_smoke": 0, "duck": 0, "bail": 0, "road_smoke": 0}

static func reset() -> void:
	danger = [[], [], [], []]
	for k in events:
		events[k] = 0

# ---------------------------------------------------------------- danger memory
static func note_death(s) -> void:
	if s.zombie or s.team < 0 or s.team >= danger.size():
		return
	var list: Array = danger[s.team]
	for d in list:
		if G.dist2d(d["p"], s.pos) < 10.0:
			d["w"] += 1.0
			d["t"] = G.sim_time
			return
	list.append({"p": s.pos, "w": 1.0, "t": G.sim_time})
	if list.size() > 40:
		list.pop_front()

# pinned under fire: not as bad as a death, but enough that men route round it next time
static func note_fire(s) -> void:
	if s.zombie or s.team < 0 or s.team >= danger.size():
		return
	var list: Array = danger[s.team]
	for d in list:
		if G.dist2d(d["p"], s.pos) < 8.0:
			d["w"] = minf(d["w"] + 0.25, 6.0)
			d["t"] = G.sim_time
			return
	list.append({"p": s.pos, "w": 0.35, "t": G.sim_time})
	if list.size() > 40:
		list.pop_front()

# how dangerous a place is for a team (0 = nothing known)
static func danger_at(p: Vector3, team: int) -> float:
	if team < 0 or team >= danger.size():
		return 0.0
	var w = 0.0
	for d in danger[team]:
		var age = G.sim_time - d["t"]
		if age > DANGER_LIFE:
			continue
		var dd = G.dist2d(d["p"], p)
		if dd < 12.0:
			w += d["w"] * (1.0 - dd / 12.0) * (1.0 - age / DANGER_LIFE)
	return w

static func _seg_dist(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab = G.flat(b - a)
	var L2 = ab.length_squared()
	if L2 < 0.01:
		return G.dist2d(a, p)
	var k = clampf(G.flat(p - a).dot(ab) / L2, 0.0, 1.0)
	return G.dist2d(a + ab * k, p)

# ---------------------------------------------------------------- per squad, about once a second
static func squad(q) -> void:
	var L = Squad.leader_of(q)
	if L == null or not is_instance_valid(L) or L.is_player or L.zombie:
		return
	if G.mode == "horde":
		_call_help(q, L)
		return
	_pinned(q, L)
	_call_help(q, L)
	_danger_cross(q, L)
	_road_cross(q, L)
	_stack_up(q, L)
	Rooms.squad(q, L)

static func _pinned(q, L) -> void:
	var pinned = []
	var shooter = null
	for m in q["members"]:
		if m.state == "alive" and not m.is_player and m.supp > 0.9:
			pinned.append(m)
			for c in [m.last_attacker, m.vis_t, m.target]:
				if shooter == null and c != null and is_instance_valid(c) and c.state != "dead" and c.team != m.team:
					shooter = c
	if pinned.size() < 2 or shooter == null or G.sim_time < q.get("pin_cd", 0.0):
		return
	q["pin_cd"] = G.sim_time + 25.0
	events["pinned"] += 1
	# everyone who can see where it's coming from puts fire on it, the rest go round
	q["supp_until"] = G.sim_time + 15.0
	q["supp_tgt"] = shooter
	for m in q["members"]:
		AI.add_intel(m, shooter, shooter.pos, 2.0, true)
	if q["members"].size() >= 4 and G.sim_time > q.get("flank_cd", 0.0):
		var to = G.flat(shooter.pos - L.pos).normalized()
		var side = 1.0 if (q["id"] + int(G.sim_time)) % 2 == 0 else -1.0
		var perp = Vector3(to.z, 0, -to.x) * side
		var spot = shooter.pos + perp * 16.0 - to * 5.0
		var n = 0
		for m in q["members"]:
			if m != L and not m.is_player and m.state == "alive" and m.supp < 1.0 and n < 2 and not Squad.posted(m):
				AI.release_cover(m)
				m.task = "flank_move"
				m.prone_t = false
				AI.go_to(m, spot + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 5.0)
				n += 1
		if n > 0:
			q["flank_cd"] = G.sim_time + 30.0
	Voice.say(pinned[0], "suppressed")
	if randf() < 0.5:
		Voice.say(L, "suppress")

# a squad that's losing men fast, pinned, or outnumbered asks for help
static func _call_help(q, L) -> void:
	if G.sim_time < q.get("help_cd", 0.0):
		return
	var n = q["members"].filter(func(m): return is_instance_valid(m) and m.state == "alive").size()
	var foes = 0
	var near_foe = null
	for e in L.intel:
		var k = L.intel[e]
		if G.sim_time - k["t"] < 8.0 and G.dist2d(k["p"], L.pos) < 50.0:
			foes += 1
			near_foe = e
	var pinned = q["members"].filter(func(m): return is_instance_valid(m) and m.state == "alive" and m.supp > 1.0).size()
	var hurt = q.get("peak", n) - n >= 2 and G.sim_time - q.get("loss_t", -99.0) < 20.0
	if not ((foes >= n + 2) or pinned >= 2 or hurt) or near_foe == null:
		return
	q["help_cd"] = G.sim_time + 45.0
	events["help"] += 1
	# the nearest squad that isn't in a fight of its own comes over
	var best = null
	var bd = 130.0
	for o in G.squads:
		if o == q or o["team"] != q["team"] or o.get("guard", false) or o.get("helping_t", 0.0) > G.sim_time:
			continue
		var OL = Squad.leader_of(o)
		if OL == null or not is_instance_valid(OL) or OL.is_player:
			continue
		if OL.has_seen and G.sim_time - OL.seen_t < 10.0:
			continue
		var d = G.dist2d(OL.pos, L.pos)
		if d < bd:
			bd = d
			best = o
	if best != null:
		best["helping_t"] = G.sim_time + 40.0
		best["cmd"] = {"job": "support", "p": L.pos + G.flat(L.pos - near_foe.pos).normalized() * 6.0, "t": G.sim_time + 30.0}
		for m in best["members"]:
			if is_instance_valid(m) and m.state == "alive" and not m.is_player:
				m.decide_t = 0.0
		G.ui.radio(q["team"], "%s: we need help at %s! %s's squad is on the way" % [L.sname, AI.grid_ref(L.pos), Squad.leader_of(best).sname])
	else:
		G.ui.radio(q["team"], "%s: we need help at %s!" % [L.sname, AI.grid_ref(L.pos)])
	G.fx.callout(L, G.pick(["We need help here!", "Requesting support!", "We're getting hammered, send help!"]))
	# mortars on our side get told where the attackers are
	for v in G.vehicles:
		if v.team == q["team"] and not v.dead and v.kind == "mortar" and v.gunner() != null:
			AI.add_intel(v.gunner(), near_foe, near_foe.pos, 3.0, true)

# about to cross an open road the enemy can see: smoke on their side of it first, a moment for it to thicken,
# then over
static func _road_cross(q, L) -> void:
	if L.move_target == null or L.is_player or G.sim_time < float(q.get("rsmoke_cd", 0.0)) or not L.has_threat or G.mode == "horde" or G.main.has_meta("noroadsmoke"):
		return
	if G.world.on_road(L.pos.x, L.pos.z):
		return
	var to = G.flat(L.move_target - L.pos)
	var tl = to.length()
	if tl < 6.0:
		return
	var u = to / tl
	var cross = null
	var along = 0.0
	var k = 3.0
	while k < minf(tl, 28.0):
		var p = L.pos + u * k
		if G.world.on_road(p.x, p.z):
			if cross == null:
				cross = p
			along += 1.5
		elif cross != null:
			break
		k += 1.5
	if cross == null or along < 4.5:
		return
	var threat: Vector3 = L.threat
	var dT = G.dist2d(threat, cross)
	if dT > 150.0 or dT < 12.0:
		return
	var cp: Vector3 = cross
	cp.y = G.world.ground_y(cp.x, cp.z)
	if G.blocked(threat + Vector3(0, 1.5, 0), cp + Vector3(0, 1.0, 0)):
		return
	var thrower = null
	for m in q["members"]:
		if m.state == "alive" and not m.is_player and m.smokes > 0 and m.throw_t <= 0.0 and m.vehicle == null and G.dist2d(m.pos, cp) < 25.0 and G.dist2d(m.pos, cp) > 4.0:
			thrower = m
			break
	q["rsmoke_cd"] = G.sim_time + 40.0
	if thrower == null:
		return
	var at = cp + G.flat(threat - cp).normalized() * 5.0
	Combat.throw_grenade(thrower, at, "smoke")
	if thrower.throw_t <= 0.0 and not thrower.has_meta("throw_pending"):
		return
	# everyone close holds a moment while it thickens
	for m in q["members"]:
		if m.state == "alive" and not m.is_player and G.dist2d(m.pos, L.pos) < 20.0:
			m.set_meta("halt_t", G.sim_time + 2.4)
	events["road_smoke"] += 1
	G.fx.callout(thrower, G.pick(["Smoke the road, then we go!", "Popping smoke, wait for it!", "Smoke on the street! Cross behind it!"]))

# about to cross a place where men were killed: smoke it first, and keep low
static func _danger_cross(q, L) -> void:
	if L.move_target == null or G.sim_time < q.get("dsmoke_cd", 0.0):
		return
	var worst = null
	var ww = 1.5
	for d in danger[L.team]:
		if G.sim_time - d["t"] > DANGER_LIFE:
			continue
		if _seg_dist(L.pos, L.move_target, d["p"]) < 10.0 and d["w"] > ww:
			ww = d["w"]
			worst = d
	if worst == null:
		return
	var thrower = null
	for m in q["members"]:
		if m.state == "alive" and not m.is_player and m.smokes > 0 and G.dist2d(m.pos, worst["p"]) < 35.0:
			thrower = m
			break
	q["dsmoke_cd"] = G.sim_time + 35.0
	if thrower == null:
		return
	Combat.throw_grenade(thrower, worst["p"], "smoke")
	G.fx.callout(thrower, G.pick(["Smoke that corner, we lost men there!", "Watch it, that spot's covered! Smoke!", "Don't cross there in the open!"]))
	events["danger_smoke"] += 1

# an enemy holed up in a building: get to the door, stack up, grenade in, then all go in together
static func _stack_up(q, L) -> void:
	var sp = q.get("stack_post")
	if sp != null and G.sim_time > float(sp["t"]):
		q["stack_post"] = null
		var tm = sp["m"]
		if is_instance_valid(tm) and tm.state == "alive":
			AI.go_to(tm, sp["p"], 4.0)
			tm.set_meta("duck_after_t", G.sim_time + 2.4)
	if q.get("stack") != null:
		var sk = q["stack"]
		var go = G.sim_time > sk["t"]
		if not go:
			var ready = 0
			for m in sk["men"]:
				if is_instance_valid(m) and m.state == "alive" and G.dist2d(m.pos, sk["at"]) < 3.5:
					ready += 1
			go = ready >= mini(2, sk["men"].size())
		if go:
			# (the grenade from a man who is at the door, not the first on the list wherever he's got to: the
			# town test found the man picked still 17-38 m off when the others went, and the throw refused)
			var thrower = null
			var tbd = 3.5
			for m in sk["men"]:
				if is_instance_valid(m) and m.state == "alive" and m.grenades > 0 and m.throw_t <= 0.0 and G.dist2d(m.pos, sk["at"]) < tbd:
					tbd = G.dist2d(m.pos, sk["at"])
					thrower = m
			# (nobody with one at the door yet: the nearest within 8 m throws from where he is, if he can)
			if thrower == null:
				tbd = 8.0
				for m in sk["men"]:
					if is_instance_valid(m) and m.state == "alive" and m.grenades > 0 and m.throw_t <= 0.0 and G.dist2d(m.pos, sk["at"]) < tbd \
							and Combat.arc_hit(m, m.head_pos() + Vector3(0, 0.1, 0), sk["in"]) == null:
						tbd = G.dist2d(m.pos, sk["at"])
						thrower = m
			if thrower == null:
				events["stack_nobody"] = events.get("stack_nobody", 0) + 1
			if thrower != null:
				# (a grenade thrown a few seconds ago elsewhere doesn't stop this one)
				thrower.nade_cd = 0.0
				# the door pushed open first, and given a moment to swing back, or the grenade comes straight
				# back off it: thrown at once, the throw was refused with the door still in the way
				var dr = q.get("breach_door")
				if dr != null and dr["alive"] and not sk.has("nade_t"):
					Doors.open(dr, thrower.pos, true)
					sk["nade_t"] = G.sim_time + 0.6
					return
				if sk.has("nade_t") and G.sim_time < float(sk["nade_t"]):
					return
				# where in the room it goes: the spot 3.2 m straight in, or failing that a little nearer, further
				# or to one side - the first round of the fixed door stacks still had most throws refused, the
				# arc meeting a machine or an inside wall, or one of ours close to that one spot
				sk["in"] = _stack_spot(thrower, sk)
				Combat.throw_grenade(thrower, sk["in"], "frag")
				if thrower.has_meta("throw_pending") or thrower.throw_t > 0.0:
					Voice.say(thrower, "frag_in")
					events["stack_nade"] = events.get("stack_nade", 0) + 1
					# and out of the doorway, flat against the wall, until it's gone off
					# (once it has left his hand)
					var dr2 = q.get("breach_door")
					if dr2 != null:
						var off: Vector3 = (dr2["along"] as Vector3) * (1.6 if randf() < 0.5 else -1.6)
						q["stack_post"] = {"m": thrower, "p": sk["at"] + off, "t": G.sim_time + 0.7}
				else:
					events["stack_nonade"] = events.get("stack_nonade", 0) + 1
					if Combat.rlog:
						var ah = Combat.arc_hit(thrower, thrower.head_pos() + Vector3(0, 0.1, 0), sk["in"])
						var hc = G.ray(thrower.head_pos(), sk["in"], G.L_WORLD, thrower.rids)
						var fn = Combat.friend_near(thrower, sk["in"], 7.0, true)
						if fn != null:
							print("SLOG   friend in the way: %.1f m from the spot, %.1f m from the thrower, task %s, in the stack %s, wall between %s" % [
								fn.chest().distance_to(sk["in"]), G.dist2d(fn.pos, thrower.pos), fn.task, str(fn in sk["men"]), str(G.blocked(sk["in"] + Vector3(0, 0.4, 0), fn.chest()))])
						print("SLOG stack throw refused: thrower %.1f m from the door spot, %.1f m from where it goes, grenades %d, nade_cd %.1f, throw_t %.1f | arc touches %s | straight line meets %s | door %s" % [
							G.dist2d(thrower.pos, sk["at"]), G.dist2d(thrower.pos, sk["in"]), thrower.grenades, thrower.nade_cd, thrower.throw_t,
							"nothing" if ah == null else ("%.1f m from the spot" % G.dist2d(ah, sk["in"])),
							"nothing" if hc.is_empty() else ("%s at %.1f m (%s)" % [hc.collider.name, thrower.head_pos().distance_to(hc.position), str(hc.collider.get_meta_list())]),
							"open" if q.get("breach_door") != null and not q["breach_door"]["alive"] else str(q.get("breach_door", {}).get("goal", "?"))])
			q["breach_p"] = sk["in"]
			q["breach_go"] = G.sim_time + (2.6 if thrower != null else 0.3)
			q["breach_rushed"] = false
			q["breach_cd"] = G.sim_time + 30.0
			q["stack"] = null
		return
	if G.sim_time < q.get("breach_cd", 0.0) or G.sim_time < q.get("stack_cd", 0.0):
		return
	var tp = null
	for m in q["members"]:
		var t = m.vis_t if m.vis_t != null else m.target
		if t != null and is_instance_valid(t) and t.state != "dead" and Doors.building_at(t.pos) >= 0 and G.dist2d(t.pos, m.pos) < 45.0 and G.dist2d(t.pos, m.pos) > 8.0:
			tp = t.pos
			break
	# Farther off (up to 90 m): a house a few of them are holding, that the squad knows about and has the
	# numbers for - two of ours for every one of theirs known in it, nobody pinned - is stormed too, not
	# just shot at from across the street until one side runs out of men. (In twenty test battles a squad
	# went into a house once: the fights were at 40-100 m and the stack-up only looked at 45.)
	var far_go = false
	if tp == null and STORM_FAR:
		var alive = q["members"].filter(func(m): return is_instance_valid(m) and m.state == "alive" and not m.is_player and m.vehicle == null)
		var pinned = alive.filter(func(m): return m.supp > 0.7).size()
		if alive.size() >= 4 and pinned * 3 < alive.size():
			var seen_in = {}
			for m in alive:
				for e in m.intel:
					var k = m.intel[e]
					if not is_instance_valid(e) or e.state == "dead" or G.sim_time - float(k["t"]) > 15.0:
						continue
					var bi0 = Doors.building_at(k["p"])
					if bi0 >= 0 and G.dist2d(k["p"], L.pos) < 90.0 and G.dist2d(k["p"], L.pos) > 20.0:
						if not seen_in.has(bi0):
							seen_in[bi0] = {}
						seen_in[bi0][e] = k["p"]
			var best_b = -1
			var best_d = 1e9
			for bi1 in seen_in:
				var n_in = seen_in[bi1].size()
				var some: Vector3 = seen_in[bi1].values()[0]
				var dd = G.dist2d(some, L.pos)
				if n_in * 3 <= alive.size() * 2 and dd < best_d:
					best_d = dd
					best_b = bi1
					tp = some
			far_go = tp != null
	if tp == null:
		return
	var bi = Doors.building_at(tp)
	var door = null
	var bd = 1e9
	for d in Doors.doors:
		if d["b"] == bi:
			var dd = G.dist2d(d["c"], L.pos)
			if dd < bd:
				bd = dd
				door = d
	if door == null or bd > (100.0 if far_go else 60.0):
		return
	q["stack_cd"] = G.sim_time + 40.0
	var at: Vector3 = door["c"] + door["n"] * 1.6
	at.y = G.world.ground_y(at.x, at.z)
	var men = []
	var side: Vector3 = door["along"]
	# the man with the grenade takes the spot square in front of the door, so his throw goes straight in
	# rather than off the frame from the side of it; the rest flatten against the wall either side
	var cands = []
	for m in q["members"]:
		if m.state == "alive" and not m.is_player and m.vehicle == null and not Squad.posted(m):
			cands.append(m)
	cands.sort_custom(func(a, b): return (a.grenades > 0) and not (b.grenades > 0))
	for m in cands:
		if men.size() >= 4:
			break
		AI.release_cover(m)
		m.task = "clear"
		var k = men.size()
		# (the others far enough along the wall that the wall, not the doorway, is between them and the room)
		var spot = at if k == 0 and m.grenades > 0 else at + side * ((1.6 + 0.7 * ((k - 1) / 2)) * (1.0 if k % 2 == 1 else -1.0))
		AI.go_to(m, spot, 4.6)
		men.append(m)
	if men.is_empty():
		return
	# (from farther off, the rest of the squad keeps the windows busy while they go, and they're given
	# the time it takes to get there)
	var run_t = 12.0 + (maxf(0.0, G.dist2d(at, L.pos) - 30.0) / 4.0 if far_go else 0.0)
	if far_go:
		events["storm"] = int(events.get("storm", 0)) + 1
		for m in q["members"]:
			if is_instance_valid(m) and m.state == "alive" and not (m in men) and not m.is_player:
				m.set_meta("cover_fire_t", G.sim_time + run_t)
		# smoke down between them and the house first, from whoever has some, so the run isn't across open
		# ground in full view of the windows
		var to_us = G.flat(L.pos - at).normalized()
		var screen: Vector3 = at + to_us * minf(14.0, G.dist2d(L.pos, at) * 0.4)
		for m in q["members"]:
			if is_instance_valid(m) and m.state == "alive" and not m.is_player and m.vehicle == null and m.smokes > 0 and G.dist2d(m.pos, screen) < 40.0:
				Combat.throw_grenade(m, screen, "smoke")
				events["storm_smoke"] = int(events.get("storm_smoke", 0)) + 1
				G.fx.callout(m, G.pick(["Smoke out! Go!", "Popping smoke, move!", "Smoke! Run through!"]))
				break
	q["stack"] = {"men": men, "at": at, "in": door["c"] - door["n"] * 3.2, "t": G.sim_time + run_t}
	q["breach_door"] = door
	q["breach_b"] = bi
	events["stack"] += 1
	G.fx.callout(L, G.pick(["Stack up on the door!", "On the door, get ready!", "Stack up, we're going in!"]))


# the spot inside a door that a stack's grenade can really get to, without one of ours near it
static func _stack_spot(m, sk: Dictionary) -> Vector3:
	var at: Vector3 = sk["at"]
	var base: Vector3 = sk["in"]
	var dir = G.flat(base - at)
	var d0 = dir.length()
	if d0 < 0.5:
		return base
	dir /= d0
	for dist in [d0, d0 - 0.8, d0 + 1.0]:
		for ang in [0.0, 0.35, -0.35, 0.7, -0.7]:
			var c: Vector3 = at + dir.rotated(Vector3.UP, ang) * dist
			c.y = base.y
			var ah = Combat.arc_hit(m, m.head_pos() + Vector3(0, 0.1, 0), c)
			if (ah == null or G.dist2d(ah, c) <= 1.5) and Combat.friend_near(m, c, 7.0, true) == null:
				return c
	return base

# ---------------------------------------------------------------- defenders inside: watch the way in
static func door_watch(s) -> bool:
	if s.vis_t != null or s.is_player or s.zombie:
		return false
	var bi = Doors.building_at(s.pos)
	if bi < 0:
		return false
	var near = false
	for e in s.intel:
		var k = s.intel[e]
		if G.sim_time - k["t"] < 12.0 and G.dist2d(k["p"], s.pos) < 30.0:
			near = true
			break
	if not near:
		return false
	# face the nearest door of this building (or the top of the stairs, upstairs) and wait
	var look = null
	var bd = 1e9
	var T = s.tower
	if T != null and AI.upstairs(s) and T.has("stair_top"):
		look = T["stair_top"]
	else:
		for d in Doors.doors:
			if d["b"] == bi:
				var dd = G.dist2d(d["c"], s.pos)
				if dd < bd and dd > 1.5:
					bd = dd
					look = d["c"]
	if look == null:
		return false
	s.aim_yaw = G.turn_to(s.aim_yaw, atan2(look.x - s.pos.x, look.z - s.pos.z), 3.0 * G.DT)
	s.ready_ = true
	s.crouch_t = 0.6
	events["doorwatch"] += 1
	return true

# ---------------------------------------------------------------- smoke
# a tank that enemy rocket men have spotted gets a smoke screen thrown between it and them by the
# infantry walking with it
# ---------------------------------------------------------------- tanks and infantry together
# In close country (among buildings, or with enemy infantry near) a tank on its own is a target for
# anyone with a rocket, and infantry on their own have nothing to answer a machine gun with. So the
# tank doesn't drive in alone: it waits for the nearest squad to come up, then goes forward at their
# pace, and the squad walks in behind and beside it instead of in its own formation.
static func tank_infantry() -> void:
	var now = G.sim_time
	for v in G.vehicles:
		if v.dead or not (v.spec["tracked"] or v.kind in ["armoredcar", "halftrack", "gunbus"]) or v.spec.get("air", false) or v.spec.get("static", false):
			continue
		if v.gunner_seat() < 0 or v.driver() == null or v.driver().is_player or v.mission != null or v.team < 0:
			continue
		# (one you've given an order to does as it's told)
		if v.cmd != null and not G.ai_runs(v.team):
			continue
		if v.why != "drive" or G.dist2d(v.goal, v.pos) < 4.0:
			continue
		var f: Vector3 = v.forward()
		var ahead = v.pos + f * 18.0
		var close = G.world.building_index(ahead, 12.0) >= 0 or G.world.building_index(v.pos, 10.0) >= 0
		var near_d = 1e9
		for s in G.soldiers:
			if s.state != "alive" or s.vehicle != null:
				continue
			var d = G.dist2d(s.pos, v.pos)
			if s.team == v.team:
				near_d = minf(near_d, d)
			elif s.team >= 0 and d < 60.0 and not s.zombie:
				close = true
		if not close:
			continue
		# the nearest squad of ours on foot that's free to come
		var bq = null
		var bd = 90.0
		for q in G.squads:
			if q.get("guard", false) or q["members"].is_empty():
				continue
			var L = Squad.leader_of(q)
			if L == null or L.team != v.team or L.is_player or L.vehicle != null or L.order != null or L.zombie:
				continue
			if q.get("tank") != null and q["tank"] != v and is_instance_valid(q["tank"]) and now < q.get("tank_t", 0.0):
				continue
			var d2 = G.dist2d(L.pos, v.pos)
			if d2 < bd:
				bd = d2
				bq = q
		if bq == null:
			continue
		if bq.get("tank") != v:
			events["tank_inf"] = events.get("tank_inf", 0) + 1
			var L2 = Squad.leader_of(bq)
			G.fx.callout(L2, G.pick(["On the tank! Stay close to it!", "Follow the armour in!", "Behind the tank, move up with it!"]))
		bq["tank"] = v
		bq["tank_t"] = now + 5.0
		# not hit hard in the last few seconds? then it can afford to wait for them
		if near_d > 16.0:
			var waited: float = v.get_meta("inf_waited", 0.0)
			# (and not more than 25 s in any two minutes, all told: the count above goes back down each
			# time the infantry come within 16 m, and a half-track outside the Ministry waited for them
			# to come out of it - they never did - for as long as the battle lasted)
			var bud: Array = v.get_meta("inf_budget", [now, 0.0])
			if now - float(bud[0]) > 120.0:
				bud = [now, 0.0]
			if waited < 14.0 and float(bud[1]) < 25.0:
				bud[1] = float(bud[1]) + 1.0
				v.set_meta("inf_budget", bud)
				v.set_meta("inf_wait", now + 1.3)
				v.set_meta("inf_waited", waited + 1.0)
				if now - float(v.get_meta("inf_said", -99.0)) > 25.0:
					v.set_meta("inf_said", now)
					G.fx.callout(v.driver(), G.pick(["Infantry, close up on the tank!", "Not going in there alone. Where's the infantry?", "Waiting on the infantry."]))
		else:
			v.set_meta("inf_waited", maxf(0.0, float(v.get_meta("inf_waited", 0.0)) - 2.0))
			v.set_meta("inf_pace", now + 1.5)

static func screen_armour() -> void:
	for v in G.vehicles:
		if v.dead or not (v.spec["tracked"] or v.kind in ["armoredcar", "halftrack"]) or v.spec.get("air", false) or v.spec.get("static", false):
			continue
		if G.sim_time - v.get_meta("screen_t", -99.0) < 22.0:
			continue
		var hunter = null
		var hd = 85.0
		for e in G.soldiers:
			if e.team == v.team or e.state != "alive" or e.vis_veh != v:
				continue
			if not (e.W["rocket"] or e.W["ap"] or e.fausts > 0 or e.rockets > 0):
				continue
			var d = G.dist2d(e.pos, v.pos)
			if d < hd:
				hd = d
				hunter = e
		if hunter == null or hd < 10.0:
			continue
		var by = null
		var bd = 28.0
		for f in G.soldiers:
			if f.team != v.team or f.state != "alive" or f.vehicle != null or f.is_player or f.smokes <= 0 or f.throw_t > 0.0:
				continue
			var d2 = G.dist2d(f.pos, v.pos)
			if d2 < bd:
				bd = d2
				by = f
		if by == null:
			continue
		# between the tank and the man with the rocket, as far as he can throw it
		var dir = G.flat(hunter.pos - v.pos).normalized()
		var at = v.pos + dir * minf(hd * 0.4, 16.0)
		if G.dist2d(at, by.pos) > 24.0:
			at = by.pos + G.flat(at - by.pos).normalized() * 24.0
		Combat.throw_grenade(by, at, "smoke")
		v.set_meta("screen_t", G.sim_time)
		events["screen"] += 1
		G.fx.callout(by, G.pick(["Rocket team on the tank! Smoke!", "They've seen the tank, screen it!", "Smoke out front of the armour!"]))

# men pulling back under fire throw smoke between themselves and the enemy first
static func cover_smoke(s, threat: Vector3) -> void:
	if s.smokes <= 0 or s.is_player or s.throw_t > 0.0 or s.vehicle != null:
		return
	var dT = G.dist2d(threat, s.pos)
	if dT > 80.0 or dT < 8.0:
		return
	var q = s.squad
	if q != null and G.sim_time - q.get("cover_smoke_t", -99.0) < 18.0:
		return
	if q != null:
		q["cover_smoke_t"] = G.sim_time
	Combat.throw_grenade(s, s.pos + G.flat(threat - s.pos).normalized() * minf(dT * 0.35, 14.0), "smoke")
	events["cover_smoke"] += 1
	G.fx.callout(s, G.pick(["Smoke out! Fall back!", "Popping smoke, move!", "Smoke! Pull back behind it!"]))
