class_name AI
extends RefCounted
# Soldier brains: what they know, where they take cover, how they move and when they shoot.

# ---------------------------------------------------------------- knowledge
# Soldiers only know about enemies they have seen or heard, or that a teammate reported:
# squadmates share contacts by radio, anyone else has to be within shouting range.
static func add_intel(s, enemy, at: Vector3, noise: float, seen: bool) -> void:
	if enemy == null or not is_instance_valid(enemy) or enemy.team == s.team or enemy.state == "dead":
		return
	var e = s.intel.get(enemy)
	if e != null and e["seen"] and G.sim_time - e["t"] < 1.5 and not seen:
		return
	var p = Vector3(at.x + randf_range(-noise, noise), at.y, at.z + randf_range(-noise, noise))
	s.intel[enemy] = {"p": p, "t": G.sim_time, "seen": seen}

static func share_intel(s, enemy, at: Vector3) -> void:
	for o in G.soldiers:
		if o == s or o.team != s.team or o.state == "dead" or o.state == "down":
			continue
		var radio = o.squad != null and o.squad == s.squad
		if radio or o.pos.distance_squared_to(s.pos) < 35.0 * 35.0:
			add_intel(o, enemy, at, 1.0 if radio else 2.5, false)

static func best_intel(s):
	var best = null
	var bs = 1e9
	for e in s.intel.keys():
		var k = s.intel[e]
		var age = G.sim_time - k["t"]
		if age > 25.0 or not is_instance_valid(e) or e.state == "dead":
			s.intel.erase(e)
			continue
		var sc = k["p"].distance_to(s.pos) * 0.5 + age * 4.0
		if sc < bs:
			bs = sc
			best = k
	return best

static func team_intel_center(team: int):
	var sum = Vector3.ZERO
	var n = 0
	for s in G.soldiers:
		if s.team != team or s.state == "dead":
			continue
		for k in s.intel.values():
			if G.sim_time - k["t"] < 20.0:
				sum += k["p"]
				n += 1
	if n == 0:
		return null
	return sum / n

static func bearing_text(from: Vector3, to: Vector3) -> String:
	var dirs = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var a = atan2(to.x - from.x, -(to.z - from.z))
	var i = int(round(fposmod(a, TAU) / (PI / 4.0))) % 8
	return dirs[i]

# where an enemy is, the way a soldier would shout it: relative to the way he's facing, and by
# whatever's next to the enemy ("Contact left, by the truck!")
static func rel_text(s, to: Vector3) -> String:
	var a = G.wrap_a(atan2(to.x - s.pos.x, to.z - s.pos.z) - s.body_yaw)
	if absf(a) < 0.5:
		return "front"
	if absf(a) > 2.5:
		return "behind us"
	return "left" if a > 0.0 else "right"

static func landmark(p: Vector3) -> String:
	for v in G.vehicles:
		if G.dist2d(v.pos, p) < 6.0:
			var nm: String = v.spec["name"].to_lower()
			return ("by the burning " + nm) if v.dead else ("by the " + nm)
	if Doors.building_at(p) >= 0:
		return "upstairs window" if p.y > G.world.ground_y(p.x, p.z) + 2.0 else "in the house"
	for c in G.world.cols_in_rect(p.x - 2.5, p.z - 2.5, p.x + 2.5, p.z + 2.5):
		if not c.alive:
			continue
		if c.has_meta("tree"):
			return "by the trees"
		if c.prop == 2:
			return "in the hedge"
		if c.hi.y - c.lo.y < 2.0 and c.hi.y - c.lo.y > 0.6:
			return "behind the wall"
	return ""

static func order_of(s) -> Dictionary:
	return s.order if s.order != null else G.orders[s.team]

# men spawned together (a squad you drop in, a truck of recruits, a vehicle's crew) form their own squad
# instead of topping up whatever squad happens to have room
static var batch_stack: Array = []
const CREW = {"guard": true, "follow": true, "crew": true}

static func batch_begin(extra: Dictionary = {}, q = null) -> void:
	batch_stack.push_back({"extra": extra, "q": q})

static func batch_end():
	if batch_stack.is_empty():
		return null
	return batch_stack.pop_back()["q"]

static func new_squad(team: int, extra: Dictionary = {}) -> Dictionary:
	var q = {"team": team, "members": [], "id": G.squads.size(), "form": "wedge", "bound": 0}
	q.merge(extra)
	G.squads.append(q)
	return q

static func assign_squad(s) -> void:
	var q = null
	if not batch_stack.is_empty():
		var b = batch_stack.back()
		var bq = b["q"]
		if bq != null:
			bq["members"] = bq["members"].filter(func(m): return is_instance_valid(m) and m.state != "dead")
		if bq == null or bq["team"] != s.team or bq["members"].size() >= (4 if b["extra"].get("crew", false) else 6) or not (bq in G.squads):
			bq = new_squad(s.team, b["extra"].merged({"sealed": true}))
			b["q"] = bq
		_into(s, bq)
		return
	for sq in G.squads:
		if sq["team"] == s.team and not sq.get("guard", false) and not sq.get("sealed", false):
			sq["members"] = sq["members"].filter(func(m): return is_instance_valid(m) and m.state != "dead")
			if sq["members"].size() < 5:
				q = sq
				break
	if q == null:
		q = new_squad(s.team)
	_into(s, q)

static func _into(s, q: Dictionary) -> void:
	if s.squad != null and s.squad != q:
		s.squad["members"].erase(s)
		if s.squad.get("leader") == s:
			s.squad["leader"] = null
			s.set_leader(false)
	q["members"].append(s)
	s.squad = q
	var ld = q.get("leader")
	if ld == null or not is_instance_valid(ld) or ld.state == "dead":
		q["leader"] = s
		s.set_leader(true)
		s.flares = 3
	s.role = "flanker" if q["members"].size() == 3 else "rifleman"

static func squad_movers(q) -> int:
	var n = 0
	for m in q["members"]:
		if is_instance_valid(m) and m.state == "alive" and m.move_target != null and not m.in_cover and not m.is_player:
			n += 1
	return n

static func objective_for(s) -> Vector3:
	var o = order_of(s)
	if o["mode"] == "move" and o["point"] != null:
		return o["point"]
	var mt = Modes.target_for(s)
	if mt != null:
		return mt
	var ct = Commander.target_for(s)
	if ct != null:
		return ct
	if Obj.uses_points() and not Obj.points.is_empty():
		var i = squad_point(s)
		if i >= 0:
			# everyone takes a different patch of the point rather than its exact centre
			var a = float(s.id) * 2.39
			return Obj.points[i]["p"] + Vector3(cos(a), 0, sin(a)) * (2.5 + float(s.id % 4) * 1.2)
	var c = team_intel_center(s.team)
	# commander mode: the war is won at the enemy HQ, so that's where everyone's heading in the end
	if G.mode == "commander" and G.team_count() == 2:
		var eh = Build.hq((s.team + 1) % 2)
		# (old sightings don't hold them back: with nothing seen for a while they push on for the HQ)
		if eh != null and Build.alive(eh) and (c == null or G.dist2d(c, s.pos) > 70.0 or G.sim_time - s.seen_t > 25.0):
			var a3 = float(s.id) * 2.39
			return eh["p"] + Vector3(cos(a3), 0, sin(a3)) * (16.0 + float(s.id % 5) * 3.0)
	if c != null:
		return c
	return G.world.capture if G.dist2d(s.pos, G.world.capture) > 18.0 else G.world.rally_point((s.team + 1) % G.team_count())

# which control point a soldier's squad is working on (attack the front, or hold a threatened point)
static func squad_point(s) -> int:
	var n = Obj.points.size()
	if n == 1:
		return 0
	var q = s.squad
	if q != null and G.sim_time < q.get("obj_t", -1.0) and q.get("obj", -1) >= 0 and q.get("obj", -1) < n:
		return q["obj"]
	var team = s.team
	var pick = Obj.front(team)
	var qi = 0
	if q != null:
		var k = 0
		for sq in G.squads:
			if sq["team"] == team:
				if sq == q:
					qi = k
				k += 1
	if G.mode == "assault" and team == 1:
		# defenders: most squads hold the flag they still have that's nearest the attackers, the rest the
		# next one back
		var f = Obj.def_front()
		pick = f if qi % 3 != 2 or f >= n - 1 else f + 1
	else:
		# hold a point of ours that has enemies on it
		for i in range(n):
			var pt = Obj.points[i]
			if pt["owner"] == team and pt["n"][(team + 1) % 2] > 0 and qi % 3 == 2:
				pick = i
				break
	if q != null:
		q["obj"] = pick
		q["obj_t"] = G.sim_time + 8.0
	return pick

# ---------------------------------------------------------------- cover
static func release_cover(s) -> void:
	if s.cover != null and s.cover.owner_s == s:
		s.cover.owner_s = null
	s.cover = null
	s.in_cover = false
	s.want_peek = false
	s.lean_t = 0.0
	s.force_peek = false

static func take_cover(s, cp) -> void:
	_cover_me(s, cp.p)
	release_cover(s)
	cp.owner_s = s
	s.cover = cp
	s.in_cover = false
	s.cover_time = 0.0
	s.cover_bad = 0
	s.prone_t = false
	go_to(s, cp.p, 4.8)

# about to dash across open ground under fire: "Cover me!", and the mates nearby open up on the enemy
static func _cover_me(s, to: Vector3) -> void:
	if s.is_player or s.squad == null or s.zombie or G.sim_time - s.seen_t > 6.0 or G.dist2d(to, s.pos) < 8.0:
		return
	if G.sim_time < s.get_meta("cover_me_t", -99.0):
		return
	s.set_meta("cover_me_t", G.sim_time + 14.0)
	var n = 0
	for m in s.squad["members"]:
		if m == s or not is_instance_valid(m) or m.state != "alive" or m.vehicle != null or m.is_player:
			continue
		if G.dist2d(m.pos, s.pos) < 24.0 and m.move_target == null and m.ammo_frac() > 0.25:
			m.set_meta("cover_fire_t", G.sim_time + 3.5)
			m.last_seen = s.last_seen
			m.seen_t = maxf(m.seen_t, s.seen_t)
			n += 1
	if n > 0:
		G.fx.callout(s, ["Cover me!", "Moving! Cover me!", "Cover me, I'm going!"])
		Squad.events["suppress"] += 1

static func cover_safe(cp, threat: Vector3) -> bool:
	return G.blocked(Vector3(threat.x, threat.y + 1.5, threat.z), Vector3(cp.p.x, cp.p.y + 1.0, cp.p.z))

static func peek_pos(cp) -> Vector3:
	if cp.type == "corner":
		return Vector3(cp.p.x + cp.t.x * 0.7, cp.p.y + 1.45, cp.p.z + cp.t.z * 0.7)
	if cp.type == "wall":
		return Vector3(cp.p.x + cp.t.x * cp.side, cp.p.y + 1.45, cp.p.z + cp.t.z * cp.side)
	return Vector3(cp.p.x, cp.p.y + 1.55, cp.p.z)

# the direction a soldier leans along a wall: toward a window, doorway, gap or broken top
static func wall_lean_dir(cp) -> Vector3:
	return cp.t * signf(cp.side)

static func can_fire_from(cp, threat: Vector3) -> bool:
	var tp = Vector3(threat.x, threat.y + 1.2, threat.z)
	if cp.type == "wall":
		# lean (and shuffle) up to a metre and a bit either way, to a window, doorway or gap
		var first = signf(cp.side) if cp.side != 0.0 else 1.0
		for sd in [first * 0.8, -first * 0.8, first * 1.25, -first * 1.25]:
			var pp = Vector3(cp.p.x + cp.t.x * sd, cp.p.y + 1.45, cp.p.z + cp.t.z * sd)
			if not G.blocked(pp, tp):
				cp.side = sd
				return true
		cp.side = 0.0
		return false
	return not G.blocked(peek_pos(cp), tp)

static func cover_free(cp, s) -> bool:
	return cp.owner_s == null or cp.owner_s == s or not is_instance_valid(cp.owner_s) or cp.owner_s.state == "dead"

# how badly a spot sits in the way of his own side's fire, or behind one of them: 6 for a friend in front of it,
# 5 for standing in front of a friend, both looking toward the threat
static func lane_crowd(s, p: Vector3, threat: Vector3) -> float:
	var u = G.flat(threat - p)
	var de = u.length()
	if de < 2.0:
		return 0.0
	u /= de
	var pen = 0.0
	for o in G.soldiers:
		if o == s or o.team != s.team or o.state != "alive" or o.zombie:
			continue
		var op: Vector3 = o.cover.p if o.cover != null and is_instance_valid(o.cover) else o.pos
		if G.dist2d(op, p) > 25.0 or absf(op.y - p.y) > 2.5:
			continue
		var v = G.flat(op - p)
		var t = v.dot(u)
		if t > 1.0 and t < minf(de, 25.0) and (v - u * t).length() < 1.0:
			pen = maxf(pen, 6.0)
		var uf = G.flat(threat - op).normalized()
		var w = G.flat(p - op)
		var t2 = w.dot(uf)
		if t2 > 1.0 and t2 < 25.0 and (w - uf * t2).length() < 1.0:
			pen = maxf(pen, 5.0)
	return pen

static func find_cover(s, threat: Vector3, mode: String):
	var dme = G.dist2d(s.pos, threat)
	var max_d = 10.0 if mode == "hold" else (20.0 if mode == "defend" else 32.0)
	var ideal = (s.W["range"][0] + s.W["range"][1]) / 2.0
	var tdir = G.flat(threat - s.pos) / maxf(dme, 0.01)
	var cands: Array = []
	var i = 0
	for cp in G.world.cover_near(s.pos, max_d):
		i += 1
		if cp.upper or not cover_free(cp, s) or cp.ban > G.sim_time:
			continue
		var dx = cp.p.x - s.pos.x
		var dz = cp.p.z - s.pos.z
		var dm = Vector2(dx, dz).length()
		if dm > max_d:
			continue
		var ex = threat.x - cp.p.x
		var ez = threat.z - cp.p.z
		var de = Vector2(ex, ez).length()
		if de < 6.0:
			continue
		if (ex * cp.n.x + ez * cp.n.z) / de > -0.3:
			continue
		var sc = 0.0
		if mode == "advance":
			if de > dme - 5.0:
				continue
			sc = dm + de * 0.4
		elif mode == "flank":
			if de > dme - 3.0:
				continue
			var lat = absf(dx * tdir.z - dz * tdir.x)
			sc = dm * 0.6 + de * 0.3 - minf(lat, 15.0) * 1.2
		elif mode == "retreat":
			if de < dme + 4.0:
				continue
			sc = dm
		elif mode == "hold":
			sc = dm
		else:
			sc = dm + maxf(0.0, de - dme) * 0.8 + (10.0 if de < 12.0 else 0.0)
		var hide = s.hp < 40.0 or s.supp > 1.1
		# men like to fight from inside buildings: thick walls, windows to shoot from, a roof over them
		if cp.get_meta("inside", -1) != 0:
			var ins = cp.get_meta("inside", -1)
			if ins == -1:
				ins = 1 if Squad._building_at(cp.p) != null else 0
				cp.set_meta("inside", ins)
			if ins == 1:
				if mode == "hold" or mode == "defend":
					sc -= 9.0 if hide else 7.0
				elif mode != "retreat":
					sc -= 3.5
		# an upstairs window: the best view over the street, for a man holding a house
		if cp.tower != null and (mode == "hold" or mode == "defend") and not hide and de > 15.0 and cp.p.y - G.world.ground_y(cp.p.x, cp.p.z) > 2.0:
			sc -= 5.0
		sc += absf(de - ideal) * 0.12
		sc += Tactics.danger_at(cp.p, s.team) * 4.0      # not where our men keep getting killed
		sc += float((i * 7919 + s.id * 31) % 100) / 50.0
		cands.append([sc, cp])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var best = null
	var bs = 1e9
	# (a place he can't shoot from is only worth going to if he's hiding: looked at before he sets off,
	# not found out when he gets there)
	var hiding = mode == "retreat" or s.hp < 40.0 or s.supp > 1.1
	for k in range(mini(10, cands.size())):
		var cp = cands[k][1]
		if not cover_safe(cp, threat):
			continue
		var sc2 = cands[k][0]
		# (not a spot with one of his own between it and the enemy, nor one right in front of a man of his own:
		# in the office against the dead, half the time spent by men with one in sight and no shot was two men
		# holding spots one behind the other down the same corridor, the one at the back unable to fire)
		if not hiding:
			sc2 += lane_crowd(s, cp.p, threat)
		if cp.type == "wall":
			sc2 += -1.0 if can_fire_from(cp, threat) else (2.0 if hiding else 8.0)
		elif not can_fire_from(cp, threat):
			sc2 += 6.0 if hiding else 9.0
		# the way there matters too: cover he'd have to cross open ground in the enemy's sights to reach
		# is worth less than cover he can get to unseen (a street a machine gun is looking down, say)
		var dcp = G.dist2d(cp.p, s.pos)
		if dcp > 6.0 and G.sim_time - s.seen_t < 20.0:
			var mid = s.pos.lerp(cp.p, 0.5) + Vector3(0, 1.0, 0)
			if not G.blocked(Vector3(threat.x, threat.y + 1.3, threat.z), mid):
				sc2 += minf(dcp * 0.35, 7.0)
		if sc2 < bs:
			bs = sc2
			best = cp
	return best

# how badly we outnumber them round here: our men within 40 m against the enemies we know of near the threat
static func odds(s, threat: Vector3) -> float:
	var f = 0
	for o in G.soldiers:
		if o.team == s.team and o.state == "alive" and o.vehicle == null and G.dist2d(o.pos, s.pos) < 40.0:
			f += 1
	var e = 0
	for k in s.intel:
		var r = s.intel[k]
		if is_instance_valid(k) and k.state != "dead" and G.sim_time - r["t"] < 20.0 and G.dist2d(r["p"], threat) < 50.0:
			e += 1
	return float(f) / float(maxi(1, e))

# the next bit of cover on the way to a point: a real bound forward (8 to 25 m), not a shuffle
static func hop_cover(s, goal: Vector3):
	var dg = G.dist2d(s.pos, goal)
	var best = null
	var bs = 1e9
	for cp in G.world.cover_near(s.pos, 28.0):
		if cp.upper or not cover_free(cp, s) or cp.ban > G.sim_time:
			continue
		var dm = G.dist2d(cp.p, s.pos)
		var de = G.dist2d(cp.p, goal)
		if dm < 6.0 or de > dg - 7.0:
			continue
		var sc = absf(dm - 15.0) + de * 0.15 + Tactics.danger_at(cp.p, s.team) * 4.0 + float((cp.get_instance_id() + s.id) % 7) * 0.4
		if sc < bs:
			bs = sc
			best = cp
	return best

# commander mode and destroy-their-base: men who've fought their way up to an enemy HQ (or, in destroy,
# a FOB) and see nobody to shoot set about destroying it: satchels and grenades if they have them,
# rockets, and everyone else shoots it to pieces. (Only in commander battles once: in destroy-their-base
# a side's men got to within 15 m of the other side's HQ and stood about there for minutes, and nothing
# but the shells - not let loose on an HQ until six minutes in - ever scratched it. --hqwatch)
static func raze_tick(s) -> bool:
	if not (G.mode in ["commander", "destroy"]) or s.vehicle != null or s.is_player or s.zombie or s.task in ["medic", "stretcher", "construct", "get_radio", "salvage"]:
		return false
	var hq = null
	var hd = 1e9
	for st in Build.sites:
		if st["team"] == s.team or st["team"] < 0 or not Build.alive(st):
			continue
		if not (st["kind"] == "hq" or (G.mode == "destroy" and st["kind"] in ["fob", "fob2"])):
			continue
		var d0 = G.dist2d(st["p"], s.pos)
		if d0 < hd:
			hd = d0
			hq = st
	if hq == null:
		return false
	var hp: Vector3 = hq["p"]
	var d = G.dist2d(s.pos, hp)
	# sappers and rocket men close to it go for the HQ even with the defenders shooting at them (shells
	# can't touch it: it's only ever taken like this); everyone else clears the defenders first
	var sapper = d < 38.0 and (s.satchels > 0 or s.W["rocket"]) and not s.broken
	if (s.vis_t != null or G.sim_time - s.seen_t < 4.0 or ClassAI.busy(s)) and not (sapper and not ClassAI.busy(s)):
		if s.task == "raze":
			s.task = null
		return false
	var o = order_of(s)
	if o["mode"] == "move" and not o.get("arrived", false) and G.dist2d(o["point"], hp) > 30.0:
		return false
	if d > 48.0:
		if s.task == "raze":
			s.task = null
		return false
	# aim at what's left of it
	var aim = hp + Vector3(0, 1.2, 0)
	var bd = 1e9
	for c in hq["cols"]:
		if c.alive and c.lo.y - c.gy < 1.0:
			var cc = (c.lo + c.hi) * 0.5
			var dd = G.dist2d(cc, s.pos)
			if dd < bd:
				bd = dd
				aim = Vector3(cc.x, c.lo.y + minf(1.3, (c.hi.y - c.lo.y) * 0.6), cc.z)
	s.set_meta("raze_p", aim)
	s.set_meta("raze_st", hq)
	s.decide_t = randf_range(1.5, 2.5)
	if s.task != "raze":
		s.task = "raze"
		G.fx.callout(s, ["That's their HQ! Bring it down!", "Hit the HQ!", "Blow it up!"])
	if s.satchels > 0:
		if ClassAI._satchel_site(s, 42.0) >= 0:
			s.task = "raze"
			return true
	if s.grenades > 0 and d < 22.0 and s.throw_t <= 0.0 and randf() < 0.4 and not G.blocked(s.head_pos(), aim):
		Combat.throw_grenade(s, aim, "frag")
		return true
	# get within easy range, behind something if there's cover about
	var want = 26.0 if not s.W["rocket"] else 34.0
	if d > want + 6.0 or G.blocked(s.head_pos(), aim):
		var c2 = find_cover(s, aim, "advance")
		if c2 != null and G.dist2d(c2.p, hp) < d - 3.0:
			take_cover(s, c2)
		else:
			release_cover(s)
			go_to(s, hp + G.flat(s.pos - hp).normalized() * want + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), 4.4)
		s.task = "raze"
		return true
	stop_move(s)
	s.kneel = true
	s.aim_yaw = atan2(aim.x - s.pos.x, aim.z - s.pos.z)
	return true

# the free spots inside buildings near a point that look out towards the threat, a window if there is one
static func garrison_cover(s, center: Vector3, threat: Vector3, rad: float):
	var cands = []
	for cp in G.world.cover_near(center, rad):
		if cp.upper or not cover_free(cp, s) or cp.ban > G.sim_time:
			continue
		var ins = cp.get_meta("inside", -1)
		if ins == -1:
			ins = 1 if Squad._building_at(cp.p) != null else 0
			cp.set_meta("inside", ins)
		if ins != 1:
			continue
		var de = G.dist2d(threat, cp.p)
		if de < 8.0 or ((threat.x - cp.p.x) * cp.n.x + (threat.z - cp.p.z) * cp.n.z) / de > -0.3:
			continue
		cands.append([G.dist2d(cp.p, center) * 0.5 + G.dist2d(cp.p, s.pos) * 0.3 + Tactics.danger_at(cp.p, s.team) * 4.0 + float((cp.get_instance_id() + s.id * 17) % 10) * 0.2, cp])
	if cands.is_empty():
		return null
	cands.sort_custom(func(a, b): return a[0] < b[0])
	for k in range(mini(5, cands.size())):
		if can_fire_from(cands[k][1], threat):
			return cands[k][1]
	return cands[0][1]

static func find_post(s, threat: Vector3):
	var best = null
	var bs = 1e9
	for T in G.world.towers:
		# a building whose floor (or ladder) is gone isn't somewhere to go up to
		if not G.world.tower_ok(T):
			continue
		for cp in T["cps"]:
			if not cover_free(cp, s) or cp.ban > G.sim_time or not G.world.cp_ok(cp):
				continue
			var d = G.dist2d(cp.p, s.pos)
			if d > 70.0:
				continue
			var de = G.dist2d(threat, cp.p)
			if de < 15.0:
				continue
			if ((threat.x - cp.p.x) * cp.n.x + (threat.z - cp.p.z) * cp.n.z) / de > -0.3:
				continue
			var sc = d + absf(de - 60.0) * 0.3
			if sc < bs:
				bs = sc
				best = cp
	return best

static func take_post(s, cp) -> void:
	if not G.world.cp_ok(cp):
		cp.ban = G.sim_time + 600.0
		return
	release_cover(s)
	cp.owner_s = s
	s.cover = cp
	s.tower = cp.tower
	s.task = "post"
	s.prone_t = false
	s.route = {"pts": [cp.tower["stair_bottom"], cp.tower["stair_top"], cp.p], "i": 0, "nav": true}
	go_to(s, s.route["pts"][0], 4.4)

# which building or tower a spot is in, if any
static func tower_at(p: Vector3) -> Variant:
	for T in G.world.towers:
		if absf(p.x - T["x"]) < T["w"] / 2.0 + 0.3 and absf(p.z - T["z"]) < T["d"] / 2.0 + 0.3:
			return T
	return null

# go somewhere, by the stairs (or ladder) if it's upstairs, or down them first if we're up and it isn't
static func route_to(s, goal: Vector3, speed: float) -> void:
	# a building with real floors: the path finder knows the stairs
	if Levels.on and (Levels.inside(goal, 1.0) or Levels.inside(s.pos, 1.0)):
		s.tower = null
		go_to(s, goal, speed)
		return
	var up_goal = goal.y - G.world.ground_y(goal.x, goal.z) > 1.5
	if up_goal:
		var T = tower_at(goal)
		if T != null and G.world.tower_ok(T) and G.world.floor_at(goal.x, goal.z, goal.y):
			if upstairs(s) and s.tower != T:
				go_downstairs(s)
				return
			if not upstairs(s):
				s.tower = T
				s.route = {"pts": [T["stair_bottom"], T["stair_top"], goal], "i": 0, "nav": true}
				go_to(s, T["stair_bottom"], speed)
				return
		elif T != null:
			# the floor up there is gone: the nearest spot on the ground below instead
			goal = Vector3(goal.x, G.world.ground_y(goal.x, goal.z), goal.z)
	elif upstairs(s) and G.dist2d(s.pos, goal) > 3.0:
		go_downstairs(s)
		return
	go_to(s, goal, speed)

static func upstairs(s) -> bool:
	# (on a floor of a building with floors he's not "up a tower": he moves and fights there like anywhere)
	return s.pos.y - G.world.ground_y(s.pos.x, s.pos.z) > 1.5 and not Levels.inside(s.pos, 0.6)

static func go_downstairs(s) -> void:
	if Levels.inside(s.pos, 0.6):
		release_cover(s)
		stop_move(s)
		return
	var T = s.tower
	if T == null:
		for t2 in G.world.towers:
			if absf(s.pos.x - t2["x"]) < t2["w"] / 2.0 + 0.5 and absf(s.pos.z - t2["z"]) < t2["d"] / 2.0 + 0.5:
				T = t2
	release_cover(s)
	stop_move(s)
	if T == null:
		return
	s.route = {"pts": [T["stair_top"], T["stair_bottom"], T["inside"]], "i": 0, "nav": false}
	s.task = "descend"

# ---------------------------------------------------------------- movement
# Something is in the way of the shot (a wall, a window frame, the corner of a house). He used to take a
# step and a half to one side, left or right at random, and try again: a man in a room with the enemy the
# other side of the wall did that for minutes, back and forth, and never fired. Now he looks first: the
# nearest spot to either side that really has a clear line is where he goes, and if there isn't one he
# stops trying to shoot through the wall for a while and gets on with what he was doing.
static func _step_for_shot(s, point: Vector3, dir: Vector3) -> void:
	if G.sim_time < float(s.get_meta("noshot_t", 0.0)):
		return
	# (a man with a wound to dress does that first: he isn't sent out of his cover and back again)
	if s.bleed > 0.35 and s.dressings > 0:
		return
	var side = Vector3(-dir.z, 0, dir.x)
	var mh: float = s.muzzle.y - s.pos.y
	var best = null
	for d in [1.5, -1.5, 3.0, -3.0]:
		var q: Vector3 = s.pos + side * d
		var from: Vector3 = q + Vector3(0, mh, 0)
		# (he has to be able to walk there, and to see the target from there)
		if not G.ray(s.pos + Vector3(0, 0.9, 0), q + Vector3(0, 0.9, 0), G.L_WORLD).is_empty():
			continue
		if G.ray(from, point, G.L_WORLD).is_empty():
			best = q
			break
	if best != null:
		s.set_meta("side_n", 0)
		go_to(s, best, 3.0)
		return
	var n = int(s.get_meta("side_n", 0)) + 1
	s.set_meta("side_n", n)
	if n >= 2:
		s.set_meta("side_n", 0)
		s.set_meta("noshot_t", G.sim_time + 9.0)
		s.decide_t = 0.0

# A friend in his line of fire: the nearest spot a step or two to the side (or back) where he can walk to,
# still sees the target, and has nobody of his own in the way. The old side-step was a coin toss for
# which side, never looked at whether the new spot was any better, and wasn't tried at all by a man in
# cover - so in a crowded room men stood behind each other for half a minute at a time: of the men
# against the dead in the office who could see one of them and hadn't fired in 30 s, two in three had
# a friend in the way.
static func _step_past_friend(s, point: Vector3, dir: Vector3, ff) -> bool:
	var side = Vector3(-dir.z, 0, dir.x)
	# (away from the friend first)
	var away = -1.0 if ff is Node3D and side.dot(ff.global_position - s.pos) > 0.0 else 1.0
	var mh: float = s.muzzle.y - s.pos.y
	for off in [side * 1.5 * away, side * 2.5 * away, side * -1.5 * away, side * -2.5 * away, side * 2.0 * away - dir * 1.5, side * -2.0 * away - dir * 1.5, side * 3.5 * away, side * -3.5 * away]:
		var q: Vector3 = s.pos + off
		var from: Vector3 = q + Vector3(0, mh, 0)
		if not G.ray(s.pos + Vector3(0, 0.9, 0), q + Vector3(0, 0.9, 0), G.L_WORLD).is_empty():
			continue
		if not G.ray(from, point, G.L_WORLD).is_empty():
			continue
		var d2 = point - from
		if friendly_in_line(s, from, d2.normalized(), d2.length()) != null:
			continue
		go_to(s, q, 3.0)
		return true
	return false

# Told to hold fire (1) or lying in ambush (2): no shooting until he's shot at, or the enemy is close.
# An ambush is sprung for the whole squad by the first man who fires, and then it's over.
static func _held(s, point: Vector3) -> bool:
	var hf = int(s.get_meta("hold_fire", 0))
	if hf == 0:
		return false
	var sprung = s.pos.distance_to(point) < (15.0 if hf == 1 else 30.0) or s.hurt_t > 0.0 or s.supp > 0.6
	if hf == 2:
		if not sprung and s.squad != null and G.sim_time < float(s.squad.get("ambush_go", 0.0)):
			sprung = true
		if sprung:
			if s.squad != null:
				s.squad["ambush_go"] = G.sim_time + 20.0
			s.set_meta("hold_fire", 0)
			return false
	return not sprung

static var react_fix = true       # (--flanktest --old=1 switches the new reactions off, to compare)
static var MARCH = true           # (--moveprobe --march=0: the old cover-to-cover all the way, to compare)
static var shot_log = null        # (--rangetest: every AI shot: [side, gun, range, at a man he can see, how]
static var pace_dbg = false       # (--pacetest: who sent each man where)
static func go_to(s, point: Vector3, speed: float) -> void:
	if s.has_meta("bench") and point != s.get_meta("bench_to", point) and not s.has_meta("bench_said"):
		s.set_meta("bench_said", true)
		print("BENCHGOTO sent to (%.1f,%.1f,%.1f) at %.1f from (%.1f,%.1f): %s" % [point.x, point.y, point.z, speed, s.pos.x, s.pos.z, str(get_stack().slice(1, 5))])
	if pace_dbg:
		var st = get_stack()
		var who = ""
		for k in range(1, mini(st.size(), 4)):
			who += "%s:%d<" % [st[k]["function"], st[k]["line"]]
		var lg: Array = s.get_meta("pace_log", [])
		lg.append("%.0fs %s task=%s to(%.0f,%.0f)" % [G.sim_time, who, str(s.task), point.x, point.z])
		if lg.size() > 14:
			lg.pop_front()
		s.set_meta("pace_log", lg)
	if s.move_target != null and s.move_target.distance_squared_to(point) < 0.25 and not s.path.is_empty():
		s.speed_t = speed
		return
	# don't head straight back to a spot we just got stuck on
	if s.bad_spot != null and G.sim_time < s.bad_t and G.dist2d(point, s.bad_spot) < 2.5:
		var a = randf() * TAU
		var alt = point + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 5.0)
		if not G.world.inside_any(alt.x, alt.z, 0.45):
			point = alt
	# at night, out of contact, men pick their way forward slower
	if speed > 3.0 and s.vis_t == null and G.sim_time - s.seen_t > 8.0 and s.task != "charge" and s.task != "flee" and G.main.is_night():
		speed *= 0.72
	s.move_target = point
	s.path = []
	s.need_path = true
	s.speed_t = speed
	s.prog_t = 0.0
	s.prog_p = s.pos
	s.stuck_n = 0

static func stop_move(s) -> void:
	s.move_target = null
	s.path = []
	s.need_path = false

static func follow_path(s) -> String:
	if s.scramble != null:
		var sc = s.scramble
		sc["k"] += G.DT / sc["dur"]
		var k = clampf(sc["k"], 0.0, 1.0)
		var hop = sin(k * PI) * 0.35
		s.pos = sc["a"].lerp(sc["b"], k) + Vector3(0, hop, 0)
		s.vel = Vector3.ZERO
		s.want = Vector3.ZERO
		s.crouch = maxf(s.crouch, 0.6)
		if k >= 1.0:
			s.scramble = null
			s.need_path = true
		return "moving"
	if s.move_target == null:
		s.want = Vector3.ZERO
		return "idle"
	# stopped for a moment to take an aimed shot (see aim_and_fire)
	if G.sim_time < float(s.get_meta("halt_t", 0.0)):
		s.want = Vector3.ZERO
		return "wait"
	if s.need_path:
		# men the player just ordered don't queue behind everyone else's planning
		if G.path_budget <= 0 and not s.path_prio:
			s.want = Vector3.ZERO
			return "wait"
		G.path_budget -= 1
		s.path_prio = false
		s.need_path = false
		var tgt: Vector3 = s.move_target
		s.partial = false
		var far = G.dist2d(s.pos, tgt)
		if Levels.on and (Levels.level_of(s.pos) > 0 or Levels.target_level(s.pos, tgt) > 0):
			# up or down floors (or along one): the whole way at once, stairs and all
			s.path = Levels.path(s.pos, tgt)
			if s.path.is_empty():
				s.path = [tgt]
			s.path_i = 0
			far = -1.0
		if far < 0.0:
			pass
		elif far > 22.0 and not upstairs(s) and absf(tgt.y - G.world.ground_y(tgt.x, tgt.z)) < 1.5:
			# know the whole way first, then walk it a leg at a time
			var r: Array = G.world.find_route(s.pos, tgt, s.team)
			if r.size() > 1:
				var acc = 0.0
				var prev = s.pos
				var leg = r[0]
				for w in r:
					acc += G.dist2d(prev, w)
					if acc > 45.0 and w != r[0]:
						break
					leg = w
					prev = w
				if leg != r[r.size() - 1]:
					if G.dist2d(s.pos, leg) > 58.0:
						leg = s.pos + G.flat(leg - s.pos).normalized() * 55.0
					tgt = leg
					s.partial = true
		if not s.partial and far > 70.0:
			# long trips are planned in legs so path searches stay cheap on large maps
			tgt = s.pos + G.flat(tgt - s.pos).normalized() * 55.0
			s.partial = true
		if far >= 0.0:
			s.path = G.world.find_path(s.pos, tgt)
			if s.path.is_empty():
				s.path = [tgt]
			s.path_i = 0
	var wp: Vector3 = s.path[s.path_i]
	var d = G.dist2d(wp, s.pos)
	while d < 0.55 and s.path_i < s.path.size() - 1:
		s.path_i += 1
		wp = s.path[s.path_i]
		d = G.dist2d(wp, s.pos)
	var last = s.path_i == s.path.size() - 1
	if last and s.partial and d < 2.5:
		s.need_path = true
		return "moving"
	if last and d < 0.35:
		s.want = Vector3.ZERO
		return "arrived"
	var sp = s.speed_t
	if last and d < 1.2:
		sp *= maxf(0.3, d / 1.2)
	if s.unstick_t > 0.0:
		s.unstick_t -= G.DT
		s.want = s.unstick_dir * maxf(sp, 2.5)
		return "moving"
	var dir = G.flat(wp - s.pos) / maxf(d, 0.01)
	# slide round corners and posts instead of walking into them
	s.slide_t -= G.DT
	if s.slide_t > 0.0 and s.slide_dir.dot(dir) > 0.0:
		dir = s.slide_dir       # keep going the way we picked round the corner, no dithering
	elif d > 0.8 and G.world.solid_at(s.pos.x + dir.x * 0.6, s.pos.z + dir.z * 0.6, 0.22, s.pos.y):
		for ang in [0.6, -0.6, 1.1, -1.1, 1.6, -1.6]:
			var nd = dir.rotated(Vector3.UP, ang)
			if not G.world.solid_at(s.pos.x + nd.x * 0.6, s.pos.z + nd.z * 0.6, 0.22, s.pos.y):
				dir = nd
				s.slide_dir = nd
				s.slide_t = 0.5
				break
	# someone of ours just ahead, in the way: pass him on the right, early, instead of walking into his back
	# (and both keeping right means two men meeting in a corridor or a doorway don't dance)
	# (the dead don't stand aside for anyone: a dozen of them waited their turn at the head of a staircase
	# for the men on it to come up)
	if not s.zombie and (Engine.get_physics_frames() + s.id) % 3 == 0:
		var side = Vector3.ZERO
		var rt = Vector3(-dir.z, 0, dir.x)
		for o in G.soldiers_near(s.pos):
			if o == s or o.state != "alive" or o.vehicle != null or absf(o.pos.y - s.pos.y) > 1.2:
				continue
			var rel = G.flat(o.pos - s.pos)
			var ah = rel.dot(dir)
			if ah < 0.15 or ah > 1.7:
				continue
			var lat = rel.dot(rt)
			if absf(lat) > 0.7:
				continue
			# he's going my way and at least as fast: just follow him
			if o.vel.dot(dir) > sp * 0.8:
				continue
			var pass_side = -1.0 if lat > 0.25 else 1.0
			var cand = rt * pass_side
			if G.world.solid_at(s.pos.x + cand.x * 0.7, s.pos.z + cand.z * 0.7, 0.22, s.pos.y):
				cand = -cand
				if G.world.solid_at(s.pos.x + cand.x * 0.7, s.pos.z + cand.z * 0.7, 0.22, s.pos.y):
					# nowhere to pass (a doorway, a stair): wait his turn rather than shove
					# (meeting head on, the one with the lower number waits and the other comes through)
					# (a man standing still in a doorway isn't waited for: squeeze by as before)
					if o.vel.length() > 0.4 and not (o.vel.dot(dir) < -0.3 and s.id > o.id):
						s.set_meta("yield_until", G.sim_time + 0.35)
					cand = Vector3.ZERO
			side = cand
			break
		s.set_meta("pass_dir", side)
	if G.sim_time < s.get_meta("yield_until", 0.0):
		sp *= 0.15
	var pd: Vector3 = s.get_meta("pass_dir", Vector3.ZERO)
	if pd != Vector3.ZERO and s.slide_t <= 0.0:
		dir = (dir + pd * 0.8).normalized()
	s.want = dir * sp
	s.prog_t += G.DT
	if s.prog_t > 1.2:
		var moved = G.dist2d(s.pos, s.prog_p)
		s.prog_p = s.pos
		s.prog_t = 0.0
		if moved < 0.35 and s.vault == null and last and d < 1.0:
			# (within a step of the spot but something's in the way of the last bit of it - a desk, the corner
			# of a wall: that's there. The tests found a man circling a spot 40 cm off for a minute and more,
			# backing off and coming round at it again each time he found he couldn't get onto it)
			s.stuck_n = 0
			s.want = Vector3.ZERO
			return "arrived"
		if moved < 0.35 and s.vault == null:
			s.stuck_n += 1
			stuck_events += 1
			s.need_path = true
			# back off and step sideways before trying again
			var side = Vector3(-dir.z, 0, dir.x) * (1.0 if randf() < 0.5 else -1.0)
			s.unstick_dir = (side - dir * 0.6).normalized()
			s.unstick_t = 0.6 + 0.3 * s.stuck_n
			if s.stuck_n >= 3:
				s.stuck_n = 0
				stuck_hard += 1
				StuckLog.soldier(s)
				s.bad_spot = s.move_target
				s.bad_t = G.sim_time + 12.0
				# stuck over and over in the same spot: step out to the nearest open ground
				if G.dist2d(s.pos, s.wedge_p) < 2.0:
					s.wedge_n += 1
				else:
					s.wedge_n = 1
					s.wedge_p = s.pos
				if s.wedge_n >= 2 and not AI.upstairs(s):
					s.wedge_n = 0
					unwedge(s)
				return "stuck"
		else:
			s.stuck_n = 0
	return "moving"

static func unwedge(s) -> void:
	var W = G.world
	var best = null
	var lk = Levels.level_of(s.pos)
	if lk > 0:
		# upstairs in a building with floors: the nearest open floor on his own storey
		var ly = Levels.floor_y(lk)
		for k in range(24):
			var a = randf() * TAU
			var q = s.pos + Vector3(cos(a), 0, sin(a)) * (1.0 + (k % 6) * 0.4)
			q.y = ly
			if Levels.walkable(lk, q) and not W.inside_any(q.x, q.z, 0.45, ly):
				best = q
				break
		if best == null:
			best = Levels.free_near(s.pos)
		s.scramble = {"a": s.pos, "b": best, "k": 0.0, "dur": clampf(G.dist2d(s.pos, best) * 0.28, 0.4, 1.4)}
		s.need_path = true
		return
	for k in range(24):
		var a = randf() * TAU
		var q = s.pos + Vector3(cos(a), 0, sin(a)) * (1.5 + (k % 6) * 0.5)
		if not W.inside_any(q.x, q.z, 0.45) and not W.astar.is_point_solid(W.nav_cell(q.x, q.z)) and not W.in_water(q.x, q.z):
			best = q
			break
	if best == null:
		best = W.nav_pos(W._nearest_free(W.nav_cell(s.pos.x, s.pos.z)))
	if G.dist2d(best, s.pos) < 8.0:
		var to = Vector3(best.x, W.surface_y(best.x, best.z, s.pos.y + 0.5), best.z)
		var cam = G.main.get_viewport().get_camera_3d()
		var seen = cam != null and cam.is_position_in_frustum(s.pos) and cam.global_position.distance_to(s.pos) < 90.0
		if not seen:
			s.pos = to
			s.vel = Vector3.ZERO
		else:
			# in view: clamber out over a moment instead of popping across
			s.scramble = {"a": s.pos, "b": to, "k": 0.0, "dur": clampf(G.dist2d(s.pos, to) * 0.28, 0.5, 1.6)}
		s.need_path = true

static func follow_route(s) -> void:
	var R = s.route
	if s.climb != null:
		return
	# heading up somewhere that's been knocked down since: give it up instead of climbing into thin air
	var last: Vector3 = R["pts"][R["pts"].size() - 1]
	if s.tower != null and last.y > s.pos.y + 1.0 and (Engine.get_physics_frames() + s.id) % 20 == 0:
		if not G.world.tower_ok(s.tower) or (s.cover != null and not G.world.cp_ok(s.cover)):
			if s.cover != null:
				s.cover.ban = G.sim_time + 600.0
			release_cover(s)
			s.route = null
			s.tower = null
			s.task = null
			s.decide_t = 0.0
			stop_move(s)
			return
	var wp: Vector3 = R["pts"][R["i"]]
	var d = G.dist2d(wp, s.pos)
	# a ladder instead of stairs: at its foot (or the top) climb it in one go
	var T = s.tower
	if T != null and T.get("ladder", false) and R["i"] <= 1 and R["pts"].size() > 1:
		var end0: Vector3 = R["pts"][0]
		if G.dist2d(end0, s.pos) < 0.7 and absf(end0.y - s.pos.y) < 1.2:
			s.start_climb(T, R["pts"][1].y > end0.y + 1.0)
			R["i"] = 2 if R["pts"].size() > 2 else 1
			return
	# Not getting any nearer the next point of the route: a man on the stairs of a house with another man,
	# a crate or a broken step in the way stood there for good (a watchdog found a machine gunner on a
	# roof trying to come down for half a minute and more). After 8 s without getting a pace nearer he
	# takes the next point if it's close; after 15 s on the way down he's put at the foot of the stairs.
	if not s.zombie:
		var key = "%d" % R["i"]
		if str(s.get_meta("rt_i", "")) != key or d < float(s.get_meta("rt_best", 1e9)) - 0.5:
			s.set_meta("rt_i", key)
			s.set_meta("rt_best", d)
			s.set_meta("rt_t", G.sim_time)
		var stuck_for = G.sim_time - float(s.get_meta("rt_t", G.sim_time))
		if stuck_for > 8.0 and d < 2.5 and absf(wp.y - s.pos.y) < 2.0:
			s.set_meta("rt_t", G.sim_time)
			d = 0.0
			wp.y = s.pos.y
		elif stuck_for > 15.0 and s.task == "descend":
			var foot: Vector3 = R["pts"][mini(1, R["pts"].size() - 1)]
			s.move_to(G.main._free_spot(foot))
			BugBox.note("unstick", "%s couldn't get down the stairs for 15 s: put at the foot of them" % BugBox.who(s))
			s.route = null
			s.task = null
			s.tower = null
			s.decide_t = 0.0
			stop_move(s)
			return
	# (the dead come to a stair in a crowd: the ones behind count as there when they are within a pace of it)
	if d < (0.9 if s.zombie else 0.4) and absf(wp.y - s.pos.y) < 1.2:
		R["i"] += 1
		if R["i"] >= R["pts"].size():
			s.route = null
			s.want = Vector3.ZERO
			if s.task == "post" and s.cover != null:
				s.in_cover = true
				s.cover_time = 0.0
			else:
				s.task = null
				s.tower = null
				s.decide_t = 0.0
		return
	s.want = G.flat(wp - s.pos) / maxf(d, 0.01) * 2.6

# ---------------------------------------------------------------- perception
# A sniper in his ghillie suit, still and quiet, can't be picked out beyond 45 m lying or crouched low
# (70 m on his feet), a tenth less on grass or snow and four tenths less in cover. Moving, showing a
# light, or for a few seconds after a shot, he's as plain to see as anyone.
static func ghillie_hidden(o, d: float) -> bool:
	if not o.has_meta("ghillie") or o.zombie or o.state != "alive":
		return false
	if G.sim_time - o.fired_t < 4.0 or Vector2(o.vel.x, o.vel.z).length() > 1.2 or o.light_on:
		return false
	var low = o.prone or o.crouch > 0.6
	var lim = 45.0 if low else 70.0
	if G.world != null and G.world.paint_at(o.pos.x, o.pos.z) in [0, 1, 2, 7]:
		lim *= 0.9
	if o.in_cover:
		lim *= 0.6
	return d > lim

static func perceive(s) -> void:
	s.think = randf_range(0.25, 0.4) if G.soldiers.size() < 90 else randf_range(0.45, 0.75)
	if G.main.is_night():
		# light discipline: only the man on point shows a light, and nobody does once the enemy is near
		var contact = s.vis_t != null or G.sim_time - s.seen_t < 10.0 or s.supp > 0.3
		var point_man = s.squad == null or s.squad["members"].find(s) % 3 == 0
		var near_enemy = s.has_seen and G.dist2d(s.threat, s.pos) < 70.0 and G.sim_time - s.seen_t < 40.0
		s.light_on = (not contact and not near_enemy and point_man and s.state == "alive" and s.cls != "sniper") or s.has_meta("force_light")
	elif s.light_on:
		s.light_on = false
	var eye = s.head_pos()
	var in_c = s.in_cover and s.cover != null
	var shot_ok = true
	if in_c and s.has_threat:
		shot_ok = can_fire_from(s.cover, s.threat)
	# in cover with the enemy about, and no line of fire from it at all (a wall, not a window, between
	# him and them): after a few seconds he looks for somewhere he can actually shoot from
	if in_c and s.has_seen and G.sim_time - s.seen_t < 5.0 and not s.broken and s.supp < 0.5 and s.task != "post":
		if not shot_ok:
			if not s.has_meta("noshot"):
				s.set_meta("noshot", G.sim_time)
			elif G.sim_time - float(s.get_meta("noshot")) > 5.0:
				s.remove_meta("noshot")
				s.cover.ban = G.sim_time + 20.0
				release_cover(s)
				s.decide_t = 0.0
				in_c = false
		elif s.has_meta("noshot"):
			s.remove_meta("noshot")
	# On a post (a roof, an upper floor, a tower) with the enemy known close and no line of fire from it at
	# all: after 8 s he crosses to another post up there that has one, and with none he gives it up. (A
	# sniper on an upper floor facing the wrong way stayed there for six minutes with the enemy 40 m off
	# on the other side of the house, his spotter calling the targets out to him; the rule above leaves
	# men on posts alone.)
	# (judged on where the man he's after was last reported - by his spotter, say - not on the general
	# threat, which can be a spot he could see when the man himself is behind the house)
	var post_blind = not shot_ok
	var post_aim: Vector3 = s.threat
	if in_c and s.task == "post" and s.target != null and is_instance_valid(s.target) and s.target.state != "dead" and s.intel.has(s.target) and G.sim_time - float(s.intel[s.target]["t"]) < 10.0:
		post_aim = s.intel[s.target]["p"]
		var tc: Vector3 = post_aim + Vector3(0, 1.2, 0)
		post_blind = G.blocked(eye, tc) and G.blocked(peek_pos(s.cover), tc)
	if in_c and s.task == "post" and s.has_threat and not s.is_player and not s.broken and s.cover.tower != null and G.dist2d(post_aim, s.pos) < 120.0 and post_blind:
		if not s.has_meta("postshot"):
			s.set_meta("postshot", G.sim_time)
		elif G.sim_time - float(s.get_meta("postshot")) > 8.0:
			s.remove_meta("postshot")
			var alt = null
			var ad = 1e9
			for cp in s.cover.tower["cps"]:
				if cp != s.cover and cover_free(cp, s) and cp.ban <= G.sim_time and G.world.cp_ok(cp) and absf(cp.p.y - s.cover.p.y) < 1.0 and can_fire_from(cp, post_aim):
					var dd = cp.p.distance_to(s.pos)
					if dd < ad:
						ad = dd
						alt = cp
			s.cover.ban = G.sim_time + 30.0
			if alt != null:
				release_cover(s)
				alt.owner_s = s
				s.cover = alt
				s.tower = alt.tower
				s.task = "post"
				go_to(s, alt.p, 3.2)
				G.fx.callout(s, ["Can't see them from here. Moving.", "Other window!", "Shifting position."])
			else:
				release_cover(s)
				s.task = null
				s.decide_t = 0.0
			in_c = false
	elif s.has_meta("postshot"):
		s.remove_meta("postshot")
	var pe = peek_pos(s.cover) if in_c else Vector3.ZERO
	var vis = null
	var peek_only = false
	var cand: Array = []
	for o in G.soldiers:
		if o.team != s.team and o.state != "dead" and not o.spare and (o != Modes.pilot or o.state != "wounded"):
			var d2 = o.pos.distance_squared_to(s.pos)
			if d2 < 160.0 * 160.0:
				# (the one who's just hit him, or who's firing at him now, comes first even if he's further
				# off or behind: a man used to keep shooting at the enemy in front while another shot him
				# in the back)
				var wt = (0.5 if o == s.target else 1.0) * (6.0 if o == Modes.pilot else 1.0)
				if not react_fix:
					pass
				elif o == s.last_attacker and s.hurt_t > 0.0:
					wt *= 0.3
				elif o.target == s and G.sim_time - o.fired_t < 1.5:
					wt *= 0.6
				if TARGET_WORTH and smart(s):
					wt *= _target_worth(s, o)
				cand.append([d2 * wt, o])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	# (the nearest six that could be in view, and more than six if none of those is: indoors the nearest
	# enemies are often through a wall or on the floor above, and men were walking past the one enemy
	# they could see because he was the seventh nearest)
	var looked = 0
	var my_lv = Levels.level_of(s.pos) if Levels.on and Levels.inside(s.pos, 0.6) else -1
	for k in range(cand.size()):
		if looked >= 6 and (vis != null or looked >= 14):
			break
		var o = cand[k][1]
		var d = sqrt(cand[k][0])
		# someone on another floor of the building, away from its stairs: can't be seen, don't waste a look
		if my_lv >= 0 and d < 30.0 and Levels.inside(o.pos, 0.6) and Levels.level_of(o.pos) != my_lv and absf(o.pos.y - s.pos.y) > 2.4:
			continue
		looked += 1
		var rng = G.view_range
		if rng < 100.0:
			# in the dark you see what's lit by flares, or the flash of someone firing
			# (a searchlight gives its man away only to those it's shining towards: lit up on every side
			# at once, both lights in a test battle had lost their crews in the first ten seconds)
			if Combat.lit(o.pos) or G.sim_time - o.fired_t < 1.2 or o.light_on or (o.vehicle != null and is_instance_valid(o.vehicle) and o.vehicle.lights_on \
					and (o.vehicle.kind != "searchlight" or o.vehicle._gun_dir().dot(G.flat(s.pos - o.vehicle.pos).normalized()) > 0.8)):
				rng = 150.0
		if d > rng:
			continue
		if ghillie_hidden(o, d):
			continue
		var ch = o.chest()
		var seen = false
		var po = false
		if not G.blocked(eye, ch, true):
			seen = true
		elif in_c and (s.cover.type != "wall" or s.cover.side != 0.0) and not G.blocked(pe, ch, true):
			seen = true
			po = true
		if not seen:
			continue
		var prev = s.intel.get(o)
		var fresh = not (prev != null and prev["seen"] and G.sim_time - prev["t"] < 6.0)
		add_intel(s, o, o.pos, 0.0, true)
		if fresh or G.sim_time - s.report_t > 2.0:
			s.report_t = G.sim_time
			share_intel(s, o, o.pos)
		if fresh and s.is_up() and G.sim_time - s.seen_t > 6.0:
			var dist = int(round(s.pos.distance_to(o.pos) / 5.0)) * 5
			var lm = landmark(o.pos)
			var rel = rel_text(s, o.pos)
			var lines = ["Contact %s, %dm!" % [bearing_text(s.pos, o.pos), dist], "Contact %s!" % rel]
			if lm != "":
				lines += ["Contact %s, %s!" % [rel, lm], "Enemy %s, %dm!" % [lm, dist], "Movement %s, %s!" % [lm, rel]]
			if o.W["id"] == "lmg":
				lines = ["MG %s, %s!" % [rel, lm if lm != "" else "%dm" % dist]]
			elif o.W["rocket"]:
				lines = ["Rocket team %s!" % (lm if lm != "" else rel)]
			Voice.callout_line(s, G.pick(lines))
		if vis == null:
			vis = o
			peek_only = po
	s.vis_t = vis
	s.peek_vis = peek_only
	# anti-tank weapons look for enemy vehicles too
	s.vis_veh = null
	if s.W["rocket"] or s.W["ap"] or s.fausts > 0:
		var bdv = s.W["range"][1] * 1.2 if (s.W["rocket"] or s.W["ap"]) else 48.0
		for v in G.vehicles:
			if v.team != s.team and v.team >= 0 and not v.dead and v.kind != "mortar":
				var dv = G.dist2d(v.pos, s.pos)
				if dv < bdv and dv > 12.0 and not G.blocked(eye, v.center()):
					bdv = dv
					s.vis_veh = v
	if vis != null:
		s.target = vis
	var best = best_intel(s)
	if best != null:
		s.threat = best["p"]
		s.last_seen = best["p"]
		s.seen_t = best["t"]
		s.has_seen = true
		s.has_threat = true
	else:
		s.has_seen = false
		s.seen_t = -99.0
		s.threat = objective_for(s)
		s.has_threat = true
	var known = s.has_seen and G.sim_time - s.seen_t < 12.0
	if s.cover != null and known and (s.in_cover or s.pos.distance_to(s.cover.p) < 6.0):
		if not cover_safe(s.cover, s.threat):
			s.cover_bad += 1
		else:
			s.cover_bad = 0
	# live grenades nearby
	if s.flee == null and not upstairs(s):
		for g in G.grenades:
			if not is_instance_valid(g):
				continue
			# (and a satchel charge or a sticky bomb about to go off - his own side's too: men ran in among
			# their own engineers' charges and were killed by them, 3 to 8 m from the blast)
			var gt = str(g.get_meta("type"))
			var gr = {"frag": 6.5, "satchel": 12.0, "sticky": 7.5}.get(gt, 0.0)
			var gf = {"frag": 2.3, "satchel": 3.5, "sticky": 2.8}.get(gt, 0.0)
			if gr <= 0.0:
				continue
			if g.get_meta("fuse") < gf and g.global_position.distance_to(s.pos) < gr and g.get_meta("owner") != s:
				var away = G.flat(s.pos - g.global_position)
				if away.length_squared() < 0.01:
					away = Vector3(1, 0, 0)
				s.flee = s.pos + away.normalized() * maxf(8.0, gr - g.global_position.distance_to(s.pos) + 3.0)
				s.flee_t = 3.0
				release_cover(s)
				s.route = null
				go_to(s, s.flee, 6.0)
				s.task = "flee"
				G.fx.callout(s, "Grenade!" if gt == "frag" else "Frag, get clear!")
				if s.dragging != null:
					s.dragging.dragger = null
					s.dragging = null
					s.hand_t = null
				break

# ---------------------------------------------------------------- scouts
# a scout creeps forward alone, lies up where he can watch, radios back what he sees,
# and slips away rather than getting into a fight
static func scout_tick(s) -> bool:
	if s.order != null and s.order.get("mode", "") == "move":
		return false
	var t = s.team
	var n = 0
	var c = Vector3.ZERO
	for e in s.intel.keys():
		var k = s.intel[e]
		if k["seen"] and G.sim_time - k["t"] < 3.0 and is_instance_valid(e) and e.state != "dead":
			n += 1
			c += k["p"]
	if n > 0:
		c /= n
		if Comms.ok(t):
			Commander.report(t, c, n)
			if G.sim_time - s.get_meta("rep_t", -99.0) > 25.0:
				s.set_meta("rep_t", G.sim_time)
				G.ui.radio(t, "Scout %s: %d enemy near %s" % [s.sname, n, grid_ref(c)])
				G.fx.callout(s, G.pick(["Scout to command: contact, %d men, %s." % [n, bearing_text(s.pos, c)], "I see %d of them. Reporting." % n]))
		if G.dist2d(c, s.pos) < 30.0 or s.supp > 0.25 or s.hp < 70.0:
			# too close: back off the way he came
			release_cover(s)
			s.task = "scout"
			go_to(s, s.pos + G.flat(s.pos - c).normalized() * 25.0, 4.4)
			return true
		if s.cover == null:
			var cv = find_cover(s, c, "hold")
			if cv != null:
				take_cover(s, cv)
			else:
				stop_move(s)
				s.kneel = true
		s.task = "scout"
		return true
	var wp = s.get_meta("scout_wp") if s.has_meta("scout_wp") else null
	if wp == null or G.dist2d(s.pos, wp) < 8.0 or G.sim_time > s.get_meta("scout_wp_t", 0.0):
		wp = _scout_point(s)
		s.set_meta("scout_wp", wp)
		s.set_meta("scout_wp_t", G.sim_time + 50.0)
	if s.cover != null:
		release_cover(s)
	s.task = "scout"
	go_to(s, wp, 3.0)
	return true

# somewhere on the enemy's side worth a look, usually out on a flank
static func _scout_point(s) -> Vector3:
	var t = s.team
	var enemy: Vector3 = G.world.spawn[(t + 1) % G.team_count()]
	var mid: Vector3 = G.world.capture
	var cands = []
	for pt in Obj.points:
		if pt["owner"] != t:
			cands.append(pt["p"])
	var axis = G.flat(enemy - mid)
	var perp = Vector3(-axis.z, 0, axis.x).normalized()
	for k in range(3):
		cands.append(mid + axis * randf_range(0.15, 0.6) + perp * randf_range(-1.0, 1.0) * clampf(axis.length() * 0.8, 20.0, 70.0))
	var p: Vector3 = G.pick(cands)
	var b: Rect2 = G.world.bounds
	p.x = clampf(p.x, b.position.x + 8.0, b.end.x - 8.0)
	p.z = clampf(p.z, b.position.y + 8.0, b.end.y - 8.0)
	return p

# ---------------------------------------------------------------- wire cutters
# engineers, assault troops and raiders cut through enemy wire that's in their way
static func wire_tick(s) -> bool:
	if s.has_meta("cut_st"):
		var st = s.get_meta("cut_st")
		if st == null or st["dead"] or not Build.sites.has(st):
			s.remove_meta("cut_st")
			return false
		stop_move(s)
		s.crouch_t = 0.8
		s.hand_t = st["p"] + Vector3(0, 0.4, 0)
		if G.sim_time > s.get_meta("cut_t", 0.0):
			s.remove_meta("cut_st")
			s.hand_t = null
			Build.dismantle(st)
			G.fx.callout(s, "Wire's cut! Through!")
		return true
	# (sent to breach the wire before a push: he cuts it even under fire, and gives up if it's gone)
	if s.task == "breach":
		var bst = s.get_meta("breach_st", null)
		if bst == null or bst["dead"] or not Build.sites.has(bst):
			s.task = null
			s.remove_meta("breach_st")
			return false
		if G.dist2d(bst["p"], s.pos) < 4.5:
			s.remove_meta("breach_st")
			s.task = null
			s.set_meta("cut_st", bst)
			s.set_meta("cut_t", G.sim_time + 2.5)
			G.fx.callout(s, ["Cutting the wire!", "Cutters out, cover me!"])
			return true
		if s.move_target == null:
			go_to(s, bst["p"], 4.6)
		return true
	if not (s.cls in ["engineer", "assault"] or s.has_meta("knife")) or s.vis_t != null or s.move_target == null:
		return false
	for st in Build.sites:
		if st["kind"] == "wire" and st["team"] != s.team and not st["dead"] and G.dist2d(st["p"], s.pos) < 4.5:
			s.set_meta("cut_st", st)
			s.set_meta("cut_t", G.sim_time + 2.5)
			G.fx.callout(s, ["Cutting the wire!", "Cutters out, cover me!"])
			return true
	return false

# ---------------------------------------------------------------- ambushes
# defenders who haven't been spotted hold their fire until the enemy is close or out in the open,
# then the whole squad opens up at once
static var ambushes = 0
static var ambush_waits = 0

static func ambush_hold(s, tgt) -> bool:
	if tgt == null or s.is_player or s.squad == null or Commander.style_of(s.team) == "reckless":
		return false
	var q = s.squad
	if G.sim_time - q.get("sprung_t", -99.0) < 25.0:
		return false
	var holding = q.get("dig", false) or (q.get("cmd") != null and q["cmd"]["job"] == "defend") or order_of(s)["mode"] == "hold"
	if not holding or not s.in_cover or s.task == "charge":
		return false
	var d = G.dist2d(tgt.pos, s.pos)
	var open = not tgt.in_cover and tgt.vehicle == null
	var spotted = s.supp > 0.15 or s.hurt_t > 0.0
	# (holding fire is for letting them walk INTO the trap: one who's crossing in front or going away
	# isn't coming any closer, and gets shot now. Men were letting the enemy walk right past them)
	var tv = Vector3(tgt.vel.x, 0, tgt.vel.z)
	var closing = tv.length() > 0.6 and tv.normalized().dot(G.flat(s.pos - tgt.pos).normalized()) > 0.45
	if d < 34.0 or (open and d < 48.0) or spotted or not closing:
		q["sprung_t"] = G.sim_time
		ambushes += 1
		var L = Squad.leader_of(q)
		G.fx.callout(L if L != null else s, ["Now! Open fire!", "Fire! Fire!", "Let 'em have it!"])
		return false
	ambush_waits += 1
	if G.sim_time - q.get("wait_said", -99.0) > 20.0:
		q["wait_said"] = G.sim_time
		G.fx.callout(s, ["Hold your fire... wait for it.", "Steady. Let them come closer.", "Nobody shoots yet."])
	return true

# ---------------------------------------------------------------- decisions
# soldiers left to themselves size things up and act on it, instead of only doing what the squad does:
# someone cut off pulls back to his mates, a handful facing a crowd falls back to better cover,
# the badly hurt get out of the line, and nobody stands in the open in front of an enemy tank
static func _initiative(s, known: bool, threat: Vector3, dT: float) -> bool:
	# (a man moving back to the others or out of a tank's sight who has stopped - got there, or found no
	# way - is done with it: a rifleman in the tank factory was left "regrouping" on the spot for three
	# minutes with the dead in plain sight 50 m off, and never fired)
	if s.task in ["regroup", "withdraw"] and s.move_target == null and s.route == null and not s.in_cover:
		s.task = null
	if s.zombie or s.task in ["medic", "resupply", "regroup", "withdraw", "sapper", "post"] and s.move_target != null:
		return false
	if not known or dT > 70.0:
		return false
	var friends = 0
	var nearest_f = null
	var nfd = 80.0
	for o in G.soldiers:
		if o == s or o.team != s.team or o.state != "alive" or o.vehicle != null:
			continue
		var d = G.dist2d(o.pos, s.pos)
		if d < 20.0:
			friends += 1
		if d < nfd and d > 4.0:
			nfd = d
			nearest_f = o
	var foes = 0
	for e in s.intel:
		var k = s.intel[e]
		if G.sim_time - k["t"] < 8.0 and G.dist2d(k["p"], s.pos) < 40.0:
			foes += 1
	# enemy armour close and nothing to stop it with: get out of its sight
	if not (s.W["rocket"] or s.W["ap"]) and s.fausts <= 0:
		for v in G.vehicles:
			if v.team != s.team and v.team >= 0 and not v.dead and (v.spec["tracked"] or v.kind == "armoredcar") and G.dist2d(v.pos, s.pos) < 35.0:
				if s.in_cover and s.cover != null and G.blocked(v.center(), s.chest()):
					break        # already out of its sight
				var hc = find_cover(s, v.pos, "retreat")
				if hc != null:
					Tactics.cover_smoke(s, v.pos)
					take_cover(s, hc)
					s.task = "withdraw"
					G.fx.callout(s, ["Tank! Get behind something!", "Armour, take cover!"])
					return true
				break
	# cut off from the others: work back to the nearest friend rather than fight it out alone
	if friends == 0 and nearest_f != null and nfd > 22.0 and not (s.in_cover and s.cover_bad == 0 and foes <= 1):
		release_cover(s)
		var side = Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		go_to(s, nearest_f.pos + side, 4.8)
		s.task = "regroup"
		G.fx.callout(s, ["Moving to you!", "Coming to you, cover me!", "I'm on my own here, falling in!"])
		return true
	# badly outnumbered where he is: fall back to cover further off and keep shooting from there
	if foes >= friends + 3 and s.cover_bad < 3:
		var rc = find_cover(s, threat, "retreat")
		if rc != null and G.dist2d(rc.p, s.pos) > 3.0:
			if s.supp > 0.25 or foes >= friends + 5:
				Tactics.cover_smoke(s, threat)
			take_cover(s, rc)
			s.task = "withdraw"
			if randf() < 0.5:
				G.fx.callout(s, ["Too many of them, fall back!", "Pull back, pull back!", "Back to the next cover!"])
			return true
	# badly hurt: no more fighting. He drags himself toward the nearest medic (who comes to meet him),
	# or into cover if there's no medic about
	if s.hp < 30.0 and s.state == "alive" and not s.is_player and s.vehicle == null and not s.zombie and s.task != "crawl_med":
		var med = null
		var md = 70.0
		for o in G.soldiers:
			if o != s and o.team == s.team and o.cls == "medic" and o.state == "alive" and o.vehicle == null:
				var d = G.dist2d(o.pos, s.pos)
				if d < md:
					md = d
					med = o
		if med != null and md > 2.5:
			release_cover(s)
			s.task = "crawl_med"
			s.set_meta("crawl_med", med)
			go_to(s, med.pos.lerp(s.pos, 0.4), 2.2)
			if not s.has_meta("said_hurt"):
				s.set_meta("said_hurt", true)
				G.fx.callout(s, ["I'm hit bad! Medic!", "Doc! I need you!", "I can't fight, I'm hit!"])
			if med.task == null or med.task == "patch":
				med.patient = s
				med.task = "patch"
				med.job_cd = 6.0
				go_to(med, s.pos.lerp(med.pos, 0.4), 5.0)
			return true
	if s.task == "crawl_med":
		var med2 = (s.get_meta("crawl_med") if s.has_meta("crawl_med") else null)
		if s.hp >= 45.0 or med2 == null or not is_instance_valid(med2) or med2.state != "alive" or G.dist2d(med2.pos, s.pos) < 2.0:
			s.task = null
			s.remove_meta("crawl_med")
			stop_move(s)
		else:
			if s.move_target == null or s.move_target.distance_to(med2.pos) > 4.0:
				go_to(s, med2.pos, 2.2)
			return true
	# hurt and out in the open: get out of the line, to a field hospital if there's one close
	if s.hp < 40.0 and not s.in_cover:
		if s.supp > 0.3:
			Tactics.cover_smoke(s, threat)
		var hosp = Medical.hospital_near(s.team, s.pos, 60.0)
		if hosp != null:
			go_to(s, hosp["p"], 4.0)
			s.task = "withdraw"
			return true
		var hcv = find_cover(s, threat, "hold")
		if hcv != null:
			take_cover(s, hcv)
			return true
	return false

static var stuck_events = 0     # times a man following a path made no headway for a second (for the tests)
static var stuck_hard = 0       # ...three times running

# ordered to fall back, and not yet where he was sent
static func _falling_back(s) -> bool:
	if s.order == null or str(s.order.get("tag", "")) != "fallback" or s.order.get("point") == null:
		return false
	var fp: Vector3 = s.order["point"]
	# (a place of his own in a house, or behind a barricade on the stairs: right on it, not five metres off)
	return G.dist2d(s.pos, fp) > (1.6 if s.order.has("guard") else (1.3 if s.order.has("in") else 5.0)) or absf(fp.y - s.pos.y) > 1.6

static func decide(s) -> void:
	s.decide_t = randf_range(1.6, 2.6)
	# the battle's over: everyone stays where he is, the medics (and anyone helping a wounded man along or
	# carrying one) carry on
	if G.ceasefire and not s.is_player and s.vehicle == null and s.cls != "medic" and not (s.task in ["medic", "drag", "help_walk", "stretcher", "carry"]):
		if s.task in ["charge", "flee", "rout", "retreat", "withdraw", "regroup", "board", "raze", "post", "recrew"]:
			s.task = null
		stop_move(s)
		s.target = null
		return
	# the floor he was keeping watch from (or its stairs or ladder) has been blown away: forget that spot
	if s.cover != null and s.cover.upper and not G.world.cp_ok(s.cover):
		s.cover.ban = G.sim_time + 600.0
		release_cover(s)
		if s.task == "post":
			s.task = null
		s.tower = null
	if s.task == "stretcher" and Stretcher.busy(s):
		return
	# back to the vehicle his crew bailed out of, now it's quiet (Vehicle._recrew_check): patch her up and in
	if s.task == "recrew" and not s.is_player:
		var rv = s.board_target
		var close_foe = s.vis_t != null and is_instance_valid(s.vis_t) and s.vis_t.state != "dead" and G.dist2d(s.vis_t.pos, s.pos) < 45.0
		if rv == null or not is_instance_valid(rv) or rv.dead or rv.burning or close_foe or G.sim_time - rv.heavy_t < 25.0 or s.broken:
			s.task = null
			s.board_target = null
			s.remove_meta("recrew_t")
		elif G.dist2d(rv.pos, s.pos) < rv.spec["len"] * 0.5 + 2.2:
			stop_move(s)
			s.crouch_t = 0.7
			Medical.work_hands(s, rv.center(), "fix")
			if not s.has_meta("recrew_t"):
				s.set_meta("recrew_t", G.sim_time)
				s.decide_t = 3.0
				if randf() < 0.5:
					G.fx.callout(s, ["Getting the track back on!", "Patching her up!", "Give me a minute with her!"])
				return
			if G.sim_time - float(s.get_meta("recrew_t")) > 2.5:
				rv.tracks_broken = false
				rv.tyres = 0
				rv.hp = maxf(rv.hp, rv.spec["hp"] * 0.35)
				var want_seat = "driver" if rv.driver() == null else ("gunner" if rv.gunner_seat() >= 0 and rv.seats[rv.gunner_seat()] == null else "pass")
				s.task = null
				s.board_target = null
				s.remove_meta("recrew_t")
				if rv.free_seat(want_seat) >= 0 and s.mount(rv, rv.free_seat(want_seat)):
					rv.bailed = false
					rv.fix_by = null
					Tactics.events["recrew"] = int(Tactics.events.get("recrew", 0)) + 1
					if randf() < 0.6:
						G.fx.callout(s, ["She'll run! Everyone in!", "We're back in it!", "Mount up, she's going!"])
			return
		elif s.move_target == null and s.route == null:
			go_to(s, rv.pos + G.flat(s.pos - rv.pos).normalized() * (rv.spec["wid"] * 0.5 + 1.2), 4.8)
		if s.task == "recrew":
			return
	# ammunition and grenades passed about (AmmoShare): early, so the walk over to a mate for a magazine or to
	# a body for its grenades isn't overruled by the rest of his decision before it's done - placed further
	# down, the long test had ten men set off for a magazine and none get there
	if AmmoShare.step(s):
		return
	# the man left behind to cover the others pulling back: he holds and fires until his time is up (or he's
	# hit, or out of rounds), then runs for it after them
	if s.task == "rearguard" and not s.is_player:
		if G.sim_time > float(s.get_meta("rg_until", 0.0)) or s.hp < 35.0 or s.broken or s.ammo_frac() < 0.12:
			s.task = null
			if s.cover != null:
				release_cover(s)
			s.order = {"mode": "move", "point": s.get_meta("rg_back", s.pos)}
			s.remove_meta("base_fire")
			G.fx.callout(s, ["Moving! Right behind you!", "I'm coming back!", "Covering's done, moving!"])
			s.decide_t = 0.0
			return
		return
	if s.task == "flee" or s.route != null or s.task == "board" or s.task == "get_radio" or s.task == "fortify":
		if not (s.task == "get_radio" and _falling_back(s)):
			return
	# Told to fall back and not there yet: that comes before whatever his squad had him doing (working
	# round a flank, clearing a room, fetching the radio). Only a man carrying or tending someone
	# finishes that first. (Men sent up a floor went off to clear rooms on the floor they were leaving.)
	if _falling_back(s) and not s.is_player and s.vehicle == null and s.dragging == null and not (s.task in ["medic", "stretcher", "drag", "help_walk"]):
		if s.cover != null:
			release_cover(s)
		# (no nearer for 20 s: a man a few metres short of a spot he can't get to - a wall or the others in
		# the way - stops there and holds where he is; one further off is sent to the nearest spot to it
		# that he can stand on)
		var fd = G.dist2d(s.pos, s.order["point"]) + absf(s.order["point"].y - s.pos.y)
		if fd < float(s.get_meta("fb_best", 1e9)) - 0.5 or not s.has_meta("fb_ord") or not is_same(s.get_meta("fb_ord"), s.order):
			s.set_meta("fb_best", fd)
			s.set_meta("fb_t", G.sim_time)
			s.set_meta("fb_ord", s.order)
		elif G.sim_time - float(s.get_meta("fb_t", G.sim_time)) > 20.0:
			s.set_meta("fb_t", G.sim_time)
			var fp: Vector3 = s.order["point"]
			# (or on another floor of the building he can't get to - the stairs barricaded, or the way down
			# shut - which kept men in the Ministry standing at the top or the foot of the stairs: he holds
			# the floor he's on)
			var other_floor = absf(fp.y - s.pos.y) >= 1.6 and Levels.on and Levels.inside(s.pos, 1.0)
			if (fd < 8.0 and absf(fp.y - s.pos.y) < 1.6) or other_floor:
				BugBox.note("unstick", "%s %.1f m short of where he was sent to fall back to%s: holds where he is" % [BugBox.who(s), fd, " on another floor" if other_floor else ""])
				s.order["point"] = s.pos
				stop_move(s)
				s.task = null
				return
			if Levels.on and Levels.inside(fp, 1.0):
				var k = Levels.level_of(fp)
				for tries in range(10):
					var q = fp + Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0))
					if Levels.walkable(k, q):
						BugBox.note("unstick", "%s can't get to %s: tries %s" % [BugBox.who(s), BugBox.where(fp), BugBox.where(q)])
						s.order["point"] = q
						break
		s.task = "move"
		s.prone_t = false
		s.kneel = false
		route_to(s, s.order["point"], 5.8)
		s.decide_t = 0.8
		return
	# nothing left to fight with but a pistol and a knife: straight at the nearest enemy
	if s.has_meta("lastditch"):
		if s.primary == null and s.wid != "pistol":
			s.remove_meta("lastditch")        # restocked from a crate or picked up a gun
		elif s.vehicle == null:
			var foe = s.vis_t if (s.vis_t != null and is_instance_valid(s.vis_t) and s.vis_t.state == "alive") else null
			var fp = foe.pos if foe != null else Vector3.ZERO
			if foe == null:
				var bd = 1e9
				for e in s.intel:
					var k = s.intel[e]
					if is_instance_valid(e) and e.state == "alive" and G.sim_time - k["t"] < 30.0 and k["p"].distance_squared_to(s.pos) < bd:
						bd = k["p"].distance_squared_to(s.pos)
						fp = k["p"]
						foe = e
			if foe != null:
				release_cover(s)
				s.task = "charge"
				s.broken = false
				s.prone_t = false
				s.kneel = false
				go_to(s, fp, 5.8)
				s.decide_t = 0.7
				return
	if raze_tick(s):
		return
	# routed: keep running to the rear, then cower in cover until morale comes back
	if s.broken:
		var home: Vector3 = G.world.fallback_point(s.team, s.pos)
		if G.dist2d(s.pos, home) > 12.0:
			if s.move_target == null:
				release_cover(s)
				go_to(s, home + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), 5.8)
		elif s.cover == null:
			var hc = find_cover(s, s.threat, "hold")
			if hc != null:
				take_cover(s, hc)
		s.task = "rout"
		return
	if s.task == "rout":
		s.task = null
	if s.has_meta("scout") and scout_tick(s):
		return
	if wire_tick(s):
		return
	# at night, leaders put up flares over where the enemy was last seen
	if G.main.is_night() and s.flares > 0 and Morale.is_leader(s):
		s.flare_cd -= 2.0
		if s.flare_cd <= 0.0 and s.has_seen and G.sim_time - s.seen_t < 25.0 and s.vis_t == null and not Combat.lit(s.threat):
			s.flares -= 1
			s.flare_cd = randf_range(18.0, 28.0)
			Combat.flare(s.pos, s.threat)
			G.fx.callout(s, ["Flare up!", "Light 'em up!"])
	# on his way round a flank or in to clear a building, and there's an enemy right there in plain view:
	# he doesn't run on past him. The errand's off; what follows is the usual business of a contact
	if s.task in ["flank_move", "clear"] and s.move_target != null and s.vis_t != null and is_instance_valid(s.vis_t) and s.vis_t.state == "alive" and G.dist2d(s.vis_t.pos, s.pos) < 30.0:
		s.task = null
		stop_move(s)
	if ClassAI.busy(s) or (s.task in ["sapper", "flank_move", "clear"] and s.move_target != null):
		return
	if s.task == "fetch" and s.vis_t == null:
		return
	if ammo_run(s):
		return
	# low on ammunition: go and get some
	if s.task == "resupply":
		# (a body he was heading for may have been cleared away: asking a freed thing what it is fails)
		if s.supply_target == null or (typeof(s.supply_target) == TYPE_OBJECT and (not is_instance_valid(s.supply_target) or s.supply_target.reserve + s.supply_target.mag <= 0)):
			s.task = null
		# (and not for ever: a man on the Ministry's second floor sent for the rounds on a body on the
		# floor below, or one he couldn't get a way to, stood there with "resupply" for minutes - with the
		# dead in sight and six rounds left - and never fired; 45 s, or no way there, and he gives it up)
		elif G.sim_time - float(s.get_meta("rs_t", G.sim_time)) > 45.0 or (s.move_target == null and s.route == null and G.sim_time - float(s.get_meta("rs_t", G.sim_time)) > 3.0 \
				and G.dist2d(s.supply_target.pos if typeof(s.supply_target) == TYPE_OBJECT else s.supply_target["p"], s.pos) > 2.8):
			BugBox.note("unstick", "%s gives up going for ammo" % BugBox.who(s))
			if typeof(s.supply_target) == TYPE_OBJECT and is_instance_valid(s.supply_target):
				s.set_meta("rs_ban", [s.supply_target.get_instance_id(), G.sim_time + 60.0])
			s.task = null
			s.supply_target = null
			s.remove_meta("rs_t")
		else:
			return
	# completely dry, or there's armour about and a dead man's rocket launcher lying close: go and take his weapon
	var dry = s.reserve <= 0 and s.mag < s.W["mag"] * 0.3
	if (dry or (not s.W["rocket"] and s.cls in ["rifleman", "assault", "engineer"])) and not s.zombie:
		var armour = dry or G.vehicles.any(func(v): return v.team != s.team and not v.dead and (v.spec["tracked"] or v.kind == "armoredcar") and G.dist2d(v.pos, s.pos) < 120.0)
		if armour:
			for o in G.soldiers:
				if o.state != "dead" or o.zombie or o.gun_body == null or not is_instance_valid(o.gun_body) or o.reserve + o.mag <= 0 or o.wid == s.wid:
					continue
				if not dry and not o.W["rocket"]:
					continue
				if G.dist2d(o.pos, s.pos) < (22.0 if dry else 15.0) and absf(o.pos.y - s.pos.y) < 1.6 and not _rs_banned(s, o):
					release_cover(s)
					s.supply_target = o
					s.task = "resupply"
					s.set_meta("rs_t", G.sim_time)
					go_to(s, o.pos, 5.0)
					return
	# A man with only a pistol or a shotgun, in a fight at rifle range, picks up a fallen man's rifle if
	# there's one lying close: the officers, radiomen and engineers were the men most often watching an
	# enemy 40-60 m off without a shot to fire.
	if short_gun(s) and not s.is_player and s.has_seen and G.sim_time - s.seen_t < 20.0 and G.dist2d(s.threat, s.pos) > float(s.W["range"][1]) * 1.1 \
			and s.task != "resupply" and G.sim_time > float(s.get_meta("lg_cd", 0.0)):
		s.set_meta("lg_cd", G.sim_time + 6.0)
		var bo = null
		var bod = 16.0
		for o in G.soldiers:
			if o.state != "dead" or o.zombie or o.team != s.team or o.gun_body == null or not is_instance_valid(o.gun_body) or o.reserve + o.mag <= 0:
				continue
			if float(o.W["range"][1]) < 60.0 or o.W["rocket"] or o.W["flame"] or o.W.get("gl", false):
				continue
			var od = G.dist2d(o.pos, s.pos)
			if od < bod and absf(o.pos.y - s.pos.y) < 1.6 and not _rs_banned(s, o):
				bod = od
				bo = o
		if bo != null:
			release_cover(s)
			s.supply_target = bo
			s.task = "resupply"
			s.set_meta("rs_t", G.sim_time)
			go_to(s, bo.pos, 5.0)
			G.fx.callout(s, ["Taking his rifle!", "I need a proper rifle - grabbing his!", "Pistol's no good at this range!"])
			return
	# and with no rifle lying about, he moves up a bound toward the man he can see but can't reach, cover to
	# cover, until his gun does reach (not a man on a post, under orders, broken or pinned; not into the
	# middle of them either - only from up to twice his gun's reach)
	if s.vis_t != null and is_instance_valid(s.vis_t) and not s.is_player and s.move_target == null and s.route == null and not s.broken and s.supp < 0.5 \
			and (s.task == null or str(s.task) in ["hold", "advance", "defend", "hunt"]) and not Squad.posted(s) and order_of(s)["mode"] == "free" \
			and not s.W["rocket"] and G.sim_time > float(s.get_meta("close_cd", 0.0)) and not (s.squad != null and s.squad.get("dig", false)):
		var rng = float(s.W["range"][1])
		var dv = G.dist2d(s.vis_t.pos, s.pos)
		if dv > rng * 1.15 and dv < rng * 2.2 and rng <= 45.0:
			s.set_meta("close_cd", G.sim_time + 8.0)
			var hc = hop_cover(s, s.vis_t.pos)
			if hc != null and G.dist2d(hc.p, s.vis_t.pos) < dv - 4.0:
				take_cover(s, hc)
				s.task = "advance"
				return
	if s.ammo_frac() < 0.7 and s.vis_t == null and s.task != "resupply":
		for o in G.soldiers:
			if o.state == "dead" and not o.zombie and o.reserve > 0 and G.dist2d(o.pos, s.pos) < 9.0 and absf(o.pos.y - s.pos.y) < 1.6 and not _rs_banned(s, o):
				release_cover(s)
				s.supply_target = o
				s.task = "resupply"
				s.set_meta("rs_t", G.sim_time)
				go_to(s, o.pos, 4.0)
				return
	if s.ammo_frac() < 0.4 and (s.vis_t == null or s.mag == 0):
		var src = find_ammo(s)
		if src != null:
			release_cover(s)
			s.supply_target = src
			s.task = "resupply"
			s.set_meta("rs_t", G.sim_time)
			go_to(s, src.pos if src is Object else src["p"], 4.8)
			G.fx.callout(s, ["I need ammo!", "Running low, going for ammo!", "Out of mags!"])
			return
	var order = order_of(s)
	var known = s.has_seen and G.sim_time - s.seen_t < 12.0
	var threat: Vector3 = s.threat
	var W = s.W
	var dT = G.dist2d(threat, s.pos)
	if upstairs(s):
		# sent up here on purpose: stay up, at the nearest window or parapet if there's a free one
		var op = order.get("point")
		if order["mode"] == "move" and op != null and op.y - G.world.ground_y(op.x, op.z) > 1.5 and G.dist2d(s.pos, op) < 8.0:
			if s.task != "post":
				var T = tower_at(s.pos)
				var best = null
				var bd = 7.0
				if T != null:
					for cp in T["cps"]:
						if cover_free(cp, s) and cp.ban < G.sim_time and G.world.cp_ok(cp) and G.dist2d(cp.p, s.pos) < bd:
							bd = G.dist2d(cp.p, s.pos)
							best = cp
				if best != null:
					release_cover(s)
					best.owner_s = s
					s.cover = best
					s.tower = T
					s.task = "post"
					s.route = {"pts": [best.p], "i": 0, "nav": false}
				else:
					stop_move(s)
					s.task = "hold"
			if s.order != null and not s.order.has("arrived"):
				s.order["arrived"] = G.sim_time
			return
		# A post with nothing to watch: an attacker left at a window far behind the fighting (an MG and a
		# radioman sat upstairs at flag A for the whole valley assault, 200 m from the next flag) comes
		# down and goes after his squad's objective once nothing has been seen for a while.
		if s.task == "post" and s.cover != null and not s.is_player and not s.has_threat and G.sim_time - s.seen_t > 45.0 \
				and G.mode in ["assault", "breakthrough"] and s.team == 0 and s.cls != "sniper" and G.dist2d(objective_for(s), s.pos) > 120.0:
			release_cover(s)
			s.task = null
			s.tower = null
			s.route = null
			return
		if s.task == "post" and s.cover != null and order["mode"] != "move" and order["mode"] != "charge":
			if s.cover_bad < 2:
				return
			# The enemy has turned up on a side his parapet doesn't face. He used to climb straight down
			# again (a sniper would get onto a roof and be off it two seconds later, with the whole
			# street under his rifle). Now he crosses to a parapet on the same roof that does face them;
			# if there isn't one free he still keeps the height, and only comes down once they've found
			# his range.
			if s.tower is Dictionary:
				for cp in s.tower.get("cps", []):
					if cp != s.cover and cover_free(cp, s) and cp.ban < G.sim_time and G.world.cp_ok(cp) and cover_safe(cp, s.threat):
						release_cover(s)
						cp.owner_s = s
						s.cover = cp
						s.cover_bad = 0
						s.task = "post"
						s.route = {"pts": [cp.p], "i": 0, "nav": false}
						return
			if s.supp < 0.7 and s.hp > 50.0:
				s.cover_bad = 0
				return
		# (an AI-run side's man with a target under his sights from up here finishes the job before he
		# answers a move order; your own orders are obeyed at once)
		if s.task == "post" and s.cover != null and order["mode"] == "move" and s.vis_t != null and s.supp < 0.7 and G.ai_runs(s.team) and not s.is_player:
			return
		if s.cover != null and s.cover_bad >= 2:
			s.cover.ban = G.sim_time + 20.0
		go_downstairs(s)
		return
	if ClassAI.jobs(s, known, threat):
		return
	# medic duty (medics come from far; anyone else only helps a buddy right next to them)
	if s.task == "medic" and s.patient != null and is_instance_valid(s.patient) and s.patient.state == "wounded":
		return
	if s.vis_t == null and G.sim_time - s.seen_t > 2.0 and s.hp > 40.0:
		for w in G.soldiers:
			if w.team == s.team and w.state == "wounded" and w.medic == null and w.pos.distance_to(s.pos) < (45.0 if s.cls == "medic" else 6.0):
				w.medic = s
				s.patient = w
				s.task = "medic"
				release_cover(s)
				go_to(s, w.pos, 5.0)
				G.fx.callout(s, ["Hang on!", "Coming to you!", "I got you!"])
				if known and s.smokes > 0:
					Combat.throw_grenade(s, w.pos + G.flat(threat - w.pos).normalized() * 5.0, "smoke")
				return
	if s.task == "medic":
		s.task = null
		s.patient = null
		s.hand_t = null
	# grenades at enemies hiding behind cover
	s.nade_cd -= 2.0
	if s.grenades > 0 and s.nade_cd <= 0.0 and not G.ceasefire and known and s.target != null and is_instance_valid(s.target) and s.target.state != "dead" and s.intel.has(s.target) and dT > 11.0 and dT < 30.0 and (s.target.in_cover or s.vis_t == null) \
			and not (int(s.get_meta("hold_fire", 0)) > 0 and _held(s, s.target.pos)):
		if randf() < 0.35:
			var e = s.intel[s.target]
			var gp = Doors.throw_point(s, e["p"])
			if gp == e["p"]:
				gp += Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
			elif randf() < 0.6:
				G.fx.callout(s, ["Grenade, through the window!", "Frag in the window!", "Fire in the hole!"])
			# indoors, under a ceiling, a grenade can't be lobbed over anything: without a clear line to
			# where it's to land it comes back off the wall among his own squad
			if Levels.on and (Levels.inside(s.pos, 0.5) or Levels.inside(gp, 0.5)) and G.blocked(s.head_pos(), gp + Vector3(0, 0.8, 0)):
				s.nade_cd = 4.0
			else:
				Combat.throw_grenade(s, gp, "frag")
				s.burst = 0
				s.burst_cd = 0.8
		s.nade_cd = randf_range(28.0, 45.0)
	if REACT_TO_FIRE and smart(s) and _react_to_fire(s, order, threat, dT):
		return
	if order["mode"] == "free" and _initiative(s, known, threat, dT):
		return
	if order["mode"] == "follow":
		var L = order.get("who")
		if L == null or not is_instance_valid(L) or L.state == "dead":
			s.order = null
		else:
			var lp: Vector3 = L.pos if L.vehicle == null else L.vehicle.pos
			var k1 = (s.id * 37) % 5 - 2
			var k2 = (s.id * 13) % 3 + 1
			var back = G.flat(Vector3(-sin(L.body_yaw), 0, -cos(L.body_yaw)))
			var side = Vector3(back.z, 0, -back.x)
			var spot = lp + back * k2 * 1.8 + side * k1 * 1.8
			if G.dist2d(s.pos, spot) > 5.0:
				release_cover(s)
				s.task = "follow"
				s.prone_t = false
				go_to(s, spot, 5.6 if G.dist2d(s.pos, spot) > 18.0 else 4.2)
			elif known and s.cover == null:
				var fc = find_cover(s, threat, "defend")
				if fc != null and G.dist2d(fc.p, lp) < 9.0:
					take_cover(s, fc)
				else:
					stop_move(s)
					s.kneel = true
			else:
				stop_move(s)
				s.kneel = known
			return
	if order["mode"] == "charge":
		release_cover(s)
		if s.fix_bayonet() and Morale.is_leader(s):
			G.fx.callout(s, ["Fix bayonets!", "Bayonets! Up and at 'em!", "Cold steel, lads!"])
		s.task = "charge"
		s.prone_t = false
		var best = null
		var bd = 1e9
		for k in s.intel.values():
			var d = k["p"].distance_squared_to(s.pos)
			if d < bd:
				bd = d
				best = k["p"]
		go_to(s, best if best != null else objective_for(s), 5.4)
		return
	if order["mode"] == "hold":
		s.task = "hold"
		if s.cover != null and s.cover_bad < 2:
			return
		var c = find_cover(s, threat, "hold")
		if c != null:
			take_cover(s, c)
		else:
			stop_move(s)
			s.kneel = true
		return
	if order["mode"] == "move" and order["point"] != null:
		var k1 = (s.id * 37) % 9 - 4
		var k2 = (s.id * 13) % 5 - 2
		var goal: Vector3 = order["point"] if s.order != null else order["point"] + Vector3(k2 * 1.8, 0, k1 * 1.8)
		# (sent into a particular house: "there" is the spot inside it, not the nearest cover within five
		# metres, which for a small house was the outside of its walls. Nine men in twelve sent to the
		# keep took cover round it.)
		var in_b: int = int(s.order.get("in", -1)) if s.order != null else -1
		if G.dist2d(s.pos, goal) > (1.3 if in_b >= 0 else 5.0) or absf(goal.y - s.pos.y) > 1.6:
			if s.in_cover and s.supp > 1.1:
				return
			# attack-move: an enemy in sight on the way, so get into cover near here and fight it out;
			# once it's been quiet for a few seconds, carry on to the point
			# Any other move: he still defends himself. An AI-run side's men treat every move as an
			# attack-move; yours stop for an enemy close by, or for anyone who's shooting at them, and go
			# on when it's quiet. (They used to walk on to the point past enemies in plain sight.) Only
			# "Fall back" keeps them moving whatever happens.
			var recent = s.has_seen and G.sim_time - s.seen_t < 4.0
			var d_seen = G.dist2d(s.last_seen, s.pos)
			var engage = false
			if s.order != null and s.order.get("attack", false):
				engage = recent and d_seen < 80.0
			elif react_fix and not (s.order != null and str(s.order.get("tag", "")) == "fallback") and not s.broken:
				if G.ai_runs(s.team):
					engage = recent and d_seen < 70.0
				else:
					engage = recent and (d_seen < 40.0 or ((s.hurt_t > 0.0 or s.supp > 0.5) and d_seen < 90.0))
			# (the dead only bite: with them in sight a hundred metres off there's no reason to stop where
			# he stands, so a man sent somewhere in a zombie battle keeps going until they're close)
			if engage and G.mode == "horde" and d_seen > 10.0:
				engage = false
			if engage:
				if s.cover == null or s.cover_bad >= 2:
					var ca = find_cover(s, s.last_seen, "hold")
					if ca != null and G.dist2d(ca.p, s.pos) < 14.0:
						take_cover(s, ca)
					else:
						stop_move(s)
						s.kneel = true
				s.task = "hold"
				return
			if s.cover != null:
				release_cover(s)
			s.task = "move"
			s.prone_t = false
			# (told to fall back, he runs)
			route_to(s, goal, 5.8 if (s.order != null and str(s.order.get("tag", "")) == "fallback") else 4.4)
			return
		# a patrol: at the end of the beat he waits a few seconds, and if it's quiet walks back the other way
		if s.order != null and s.order.has("patrol"):
			if not s.order.has("arrived"):
				s.order["arrived"] = G.sim_time
			if (not s.has_seen or G.sim_time - s.seen_t > 6.0) and G.sim_time - float(s.order["arrived"]) > 5.0:
				var pr: Array = s.order["patrol"]
				var nxt: Vector3 = pr[0] if G.dist2d(s.pos, pr[1]) < G.dist2d(s.pos, pr[0]) else pr[1]
				s.order["point"] = nxt
				s.order.erase("arrived")
				if s.cover != null:
					release_cover(s)
				s.task = "move"
				go_to(s, nxt, 3.2)
			return
		# more waypoints queued with Shift: on to the next one
		if s.order != null and not s.order.get("queue", []).is_empty():
			s.order["point"] = s.order["queue"].pop_front()
			s.order.erase("arrived")
			s.path_prio = true
			go_to(s, s.order["point"], 4.4)
			return
		# told which way to face (a dragged line): look that way while it's quiet, and pick cover facing it
		var quiet_now = not s.has_seen or G.sim_time - s.seen_t > 6.0
		if s.order != null and s.order.has("face") and quiet_now:
			var fy: float = s.order["face"]
			threat = goal + Vector3(sin(fy), 0, cos(fy)) * 30.0
			s.threat = threat
			s.has_threat = true
		if in_b >= 0:
			if s.cover != null and Doors.building_at(s.cover.p) != in_b:
				release_cover(s)
			if s.cover == null:
				var c3 = find_cover(s, threat, "hold")
				if c3 != null and Doors.building_at(c3.p) == in_b:
					take_cover(s, c3)
				else:
					stop_move(s)
		elif s.cover == null or s.cover_bad >= 2:
			var c2 = find_cover(s, threat, "hold")
			if c2 != null:
				take_cover(s, c2)
			else:
				stop_move(s)
		s.task = "hold"
		# got where you sent them: dig in and fight from here; if it stays quiet, rejoin the battle
		if s.order != null:
			if not s.order.has("arrived"):
				s.order["arrived"] = G.sim_time
			var quiet = not s.has_seen or G.sim_time - s.seen_t > 15.0
			# (your own men stay where you put them until you send them on: only a side the computer is
			# commanding drifts back into the battle by itself)
			var yours = s.team == 0 and not G.ai_runs(0)
			if quiet and G.sim_time - s.order["arrived"] > 25.0 and not yours and not (G.tutorial and s.team == 0):
				s.order = null
				s.decide_t = 0.0
				if randf() < 0.4:
					G.fx.callout(s, ["Nothing here. Moving up.", "All quiet, rejoining the push.", "Position's clear, let's go."])
		return
	# nobody seen for a good while, by him or his squad leader, and the flag still a long way off: the squad
	# marches there, spread out, instead of hopping from cover to cover across empty ground and waiting half
	# the squad at each hop. (On the valley both sides spent the first minute and a half covering 60-70 m
	# of the 160 to the nearest flag, and nobody fired a shot.) Cover-to-cover starts again within 60 m of
	# the flag, or the moment anyone sees anything.
	if MARCH and Obj.uses_points() and not Obj.points.is_empty() and s.order == null and not s.is_player and not s.broken and s.vis_t == null and s.supp < 0.3 \
			and s.hurt_t <= 0.0 and (not s.has_seen or G.sim_time - s.seen_t > 25.0) and not (s.task in ["post", "garrison", "loader", "medic", "drag", "help_walk", "stretcher", "board", "scout", "salvage", "recrew", "defend", "raze", "flank"]) \
			and s.cls != "sniper" and s.cls != "spotter" and not ClassAI.busy(s):
		var lq = s.squad
		var ldr = Squad.leader_of(lq) if lq != null else null
		var lq_quiet = ldr == null or not is_instance_valid(ldr) or not ldr.has_seen or G.sim_time - ldr.seen_t > 25.0
		var goal: Vector3 = objective_for(s)
		var dg = G.dist2d(s.pos, goal)
		if lq_quiet and dg > 70.0:
			var fwd = G.flat(goal - s.pos).normalized()
			var side = Vector3(-fwd.z, 0, fwd.x)
			# (each man his own lane, a few metres apart, so they don't walk in single file)
			var lane = (float((Squad.index_of(s) if lq != null else s.id) % 6) - 2.5) * 3.0
			var step = s.pos + fwd * minf(32.0, dg - 55.0) + side * lane * 0.5
			if s.cover != null:
				release_cover(s)
			s.task = "march"
			s.prone_t = false
			go_to(s, step, 3.4)
			Squad.events["march"] = int(Squad.events.get("march", 0)) + 1
			return
	# capture mode: keep pushing onto the objective when nobody is in sight
	var holding_house = s.task == "garrison" and s.cover != null and G.dist2d(s.cover.p, objective_for(s)) < 26.0
	if Obj.uses_points() and not Obj.points.is_empty() and s.vis_t == null and s.supp < 0.7 and s.task != "post" and not holding_house and G.dist2d(s.pos, objective_for(s)) < 60.0:
		var C: Vector3 = objective_for(s)
		var dc = G.dist2d(s.pos, C)
		var q = s.squad
		var can_move = q == null or squad_movers(q) < ceili(q["members"].size() / 2.0) + 1
		if dc > 9.0 and can_move and (not s.in_cover or s.cover_time > 4.0):
			var bestc = null
			var bdc = 1e9
			var idx = 0
			for cp in G.world.cover_near(C, 9.5):
				idx += 1
				if cp.upper or not cover_free(cp, s) or cp.ban > G.sim_time:
					continue
				var d = G.dist2d(cp.p, C)
				if d > 9.0:
					continue
				var sc = d + float((idx * 31 + s.id * 7) % 10) * 0.3
				if sc < bdc and (not known or cover_safe(cp, threat)):
					bdc = sc
					bestc = cp
			if bestc != null:
				take_cover(s, bestc)
				s.task = "objective"
				return
			if s.cover != null:
				release_cover(s)
			s.task = "objective"
			go_to(s, C + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)), 4.6)
			return
	# marksmen and some gunners head for upstairs windows
	# marksmen, some gunners and the odd rifleman go up high where they can see a long way
	if s.cover == null and (known or W["id"] == "sniper") and (W["id"] == "sniper" or (W["id"] == "lmg" and s.id % 3 == 0) or (W["id"] == "rifle" and s.id % 7 == 0)):
		var post = find_post(s, threat if known else objective_for(s))
		if post != null:
			take_post(s, post)
			return
	# in cover: stay, or leapfrog forward when the squad allows it
	if s.cover != null:
		if s.cover_bad >= 2:
			s.cover.ban = G.sim_time + 8.0
			release_cover(s)
		elif not s.in_cover:
			return
		else:
			s.cover_time += 2.0
			var too_far = dT > W["range"][1]
			var too_close = W["id"] == "sniper" and dT < W["range"][0]
			var q2 = s.squad
			var can_move2 = q2 == null or squad_movers(q2) < ceili(q2["members"].size() / 2.0)
			if too_close:
				var cr = find_cover(s, threat, "retreat")
				if cr != null:
					take_cover(s, cr)
					s.task = "retreat"
				return
			# men holding a house by the objective stay in it while the enemy is in range
			if s.task == "garrison" and dT < W["range"][1] * 1.5:
				return
			# commander mode: no settling into a long-range firefight, keep pushing cover to cover
			var push = G.mode == "commander" and s.order == null and s.cover_time > 10.0 + float(s.id % 5) and dT > 22.0 and (s.supp < 0.4 or (s.supp < 1.0 and odds(s, threat) >= 3.0))
			if can_move2 and Squad.may_bound(s) and s.morale >= Morale.SHAKEN and (s.supp < 0.5 or (too_far and s.supp < 0.9) or push) and ((s.vis_t == null and s.cover_time > 5.0) or too_far or push):
				# nothing seen lately: the next cover is towards where we're going, not where the last enemy was
				var ca = find_cover(s, threat, "flank" if s.role == "flanker" else "advance") if known else hop_cover(s, objective_for(s))
				if ca != null:
					take_cover(s, ca)
					s.task = "advance"
				elif not known:
					release_cover(s)
				elif too_far and s.supp < 0.9:
					release_cover(s)
					var fwd = G.flat(threat - s.pos).normalized()
					if s.smokes > 0 and randf() < 0.5:
						Combat.throw_grenade(s, s.pos + fwd * 10.0, "smoke")
					go_to(s, s.pos + fwd * 14.0 + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), 5.0)
					s.task = "advance"
			if s.cover != null:
				return
	if not known:
		var obj = objective_for(s)
		var k3 = (s.id * 37) % 11 - 5
		var k4 = (s.id * 13) % 7 - 3
		var goal2 = obj + Vector3(k4 * 1.5, 0, k3 * 1.6)
		# holding a house by the point: stay at the window while the point is still here
		if s.task == "garrison" and s.cover != null and G.dist2d(s.cover.p, obj) < 26.0:
			return
		# a long walk: hop on a friendly vehicle heading up
		if G.dist2d(s.pos, obj) > 110.0 and s.vehicle == null and G.sim_time > s.no_board_t and s.order == null:
			for v in G.vehicles:
				if v.team == s.team and not v.dead and v.mission == null and v.cmd == null and not v.spec.get("static", false) and not v.spec.get("air", false) and v.driver() != null and not v.driver().is_player and G.dist2d(v.pos, s.pos) < 25.0 and not (v.kind in ["radar", "ammotruck", "supplytruck", "ambulance", "bridger"]) and absf(v.speed) < 6.0:
					var fsi = v.free_seat("pass")
					if fsi >= 0 and v.spec["seats"][fsi]["role"] == "pass":
						s.task = "board"
						s.board_target = v
						go_to(s, v.pos, 5.0)
						return
		# commander mode, in the enemy's half with no orders: up from cover to cover, a pause in each
		if G.mode == "commander" and s.order == null and G.dist2d(s.pos, obj) > 14.0 and G.team_count() == 2 and G.sim_time - s.seen_t < 90.0:
			var own: Vector3 = G.world.spawn[s.team]
			var foe: Vector3 = G.world.spawn[(s.team + 1) % 2]
			if G.dist2d(s.pos, foe) < G.dist2d(own, foe) * 0.62:
				var hc = hop_cover(s, obj)
				if hc != null:
					take_cover(s, hc)
					s.set_meta("hop_t", G.sim_time)
					s.task = "advance"
					return
		var fs = Squad.slot(s)
		var in_form = false
		if fs != null and G.dist2d(s.pos, obj) > 12.0:
			# keep formation on the squad leader while moving up (round a building the way he went)
			goal2 = Squad.follow_point(s, fs)
			in_form = true
		# nobody's shooting at us: no ducking into cover on the way up, keep moving
		if s.cover != null and s.supp < 0.3 and G.dist2d(s.pos, obj) > 12.0:
			release_cover(s)
			if G.dist2d(s.pos, goal2) < 2.5:
				stop_move(s)
				s.task = "advance"
				return
		s.prone_t = false
		if in_form:
			# keeping pace with the leader: a short wait at the slot, never a dive for cover
			if G.dist2d(s.pos, goal2) < 2.5:
				if goal2 != fs:
					s.set_meta("fp_t", 0.0)      # reached that bit of the leader's trail: on to the next
					goal2 = Squad.follow_point(s, fs)
				if goal2 == fs or G.dist2d(s.pos, goal2) < 2.5:
					stop_move(s)
					s.task = "advance"
					return
			s.task = "advance"
			go_to(s, goal2, 3.6)
			return
		if G.dist2d(s.pos, goal2) < 5.0 or (s.task == "garrison" and s.cover != null):
			var foe_side: Vector3 = G.world.spawn[(s.team + 1) % G.team_count()]
			# a house by the point: go in and take a window facing the way the enemy will come
			if s.task != "garrison" and s.id % 3 != 0 and G.sim_time - s.get_meta("garrison_t", -999.0) > 60.0:
				var gc = garrison_cover(s, obj, foe_side, 24.0)
				if gc != null:
					take_cover(s, gc)
					s.set_meta("garrison_t", G.sim_time)
					s.task = "garrison"
					return
			if s.task == "garrison" and s.cover != null:
				return
			var ch = find_cover(s, foe_side, "hold")
			if ch != null:
				take_cover(s, ch)
			else:
				stop_move(s)
			s.task = "hold"
			return
		s.task = "advance"
		go_to(s, goal2, 3.6)
		return
	# A man who knows where the enemy is, is out in the open with no line on him and has had none for a
	# few seconds, moves to the nearest place close by that has one - cover he can fire from if there is
	# any, a step round the corner if not - instead of standing where he is. (The sweep of every map
	# found a quarter of the men with an enemy in sight of their squad standing about with no shot.)
	if SEEK_SHOT and smart(s) and _seek_shot(s, threat, dT):
		return
	var stl = Commander.style_of(s.team)
	var supp_lim = 0.75 if stl == "reckless" else (0.3 if stl == "cautious" else 0.45)
	var hp_lim = 40.0 if stl == "reckless" else (65.0 if stl == "cautious" else 55.0)
	var mode = "defend" if (s.supp > supp_lim or s.hp < hp_lim or (s.vis_t != null and stl != "reckless") or s.morale < Morale.SHAKEN) else ("flank" if s.role == "flanker" else "advance")
	var c3 = find_cover(s, threat, mode)
	if c3 != null:
		take_cover(s, c3)
		s.task = mode
	elif s.vis_t != null or s.supp > 0.8:
		stop_move(s)
		s.task = "fight"
		if s.supp > 1.2 and s.smokes > 0:
			Combat.throw_grenade(s, s.pos + G.flat(threat - s.pos).normalized() * 4.0, "smoke")
		if (s.supp > 0.8 or W["id"] == "sniper") and G.mode != "horde":
			s.prone_t = true
		else:
			s.kneel = true
	elif dT > 12.0:
		s.prone_t = false
		go_to(s, s.pos + G.flat(threat - s.pos).normalized() * minf(14.0, dT - 8.0), 4.0)
		s.task = "advance"

# ---------------------------------------------------------------- every tick
# soldiers who've stood in the same spot a long while with nothing happening get moving again
static func _watchdog(s) -> void:
	s.idle_t += G.DT
	if G.dist2d(s.pos, s.idle_p) > 2.5:
		s.idle_p = s.pos
		s.idle_t = 0.0
		return
	if s.idle_t < 22.0:
		return
	s.idle_t = 0.0
	s.idle_p = s.pos
	if s.vis_t != null or G.sim_time - s.seen_t < 8.0 or ClassAI.busy(s) or s.task in ["hold", "post", "defend", "medic", "garrison"] or s.broken:
		return
	var o = order_of(s)
	if o["mode"] == "hold" or o["mode"] == "follow":
		return
	if s.cover != null and s.cover.type != "low":
		s.cover.ban = G.sim_time + 20.0
	release_cover(s)
	stop_move(s)
	s.route = null
	s.task = null
	var goal = objective_for(s)
	if G.dist2d(goal, s.pos) < 12.0:
		return
	var a = randf() * TAU
	go_to(s, goal + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 6.0), 4.6)
	s.decide_t = 3.0

# A man hit in the leg puts an arm over a mate's shoulder and the two of them make their way back to a
# medic (or the hospital, or the rear): the helper walks him there with an arm round his waist.
static func _help_walk(s) -> bool:
	if s.is_player or s.state != "alive" or s.vehicle != null:
		return false
	# the one helping
	if s.task == "help_walk":
		var w = (s.get_meta("helping") if s.has_meta("helping") else null)
		var done = w == null or not is_instance_valid(w) or w.state != "alive" or not w.has_meta("leg_wound") or w.vehicle != null
		var dest: Vector3 = s.get_meta("help_to", s.pos)
		if not done and (G.dist2d(s.pos, dest) < 3.0 or G.sim_time > s.get_meta("help_until", 0.0) or s.supp > 1.4):
			done = true
			if w != null and is_instance_valid(w) and w.state == "alive":
				w.order = {"mode": "hold", "point": w.pos}
				w.prone_t = false
				w.crouch_t = 0.8
				G.fx.callout(s, ["Medic! Got one for you!", "Sit tight, doc's coming.", "Here, rest that leg."])
		if done:
			s.task = null
			s.remove_meta("helping")
			if w != null and is_instance_valid(w):
				w.remove_meta("helper")
			s.decide_t = 0.0
			return false
		s.ready_ = false
		s.prone_t = false
		if s.move_target == null or G.dist2d(s.move_target, dest) > 2.0:
			go_to(s, dest, 2.0)
		# his arm round the wounded man's waist
		s.hand_t = w.parts[0].global_position + Vector3(0, 0.12, 0) if not w.parts.is_empty() else w.pos + Vector3(0, 1.0, 0)
		s.set_meta("work_hands_t", G.sim_time)
		s.hands_t = [s.hand_t, s.chest() + Vector3(0, -0.2, 0)]
		return true
	if not s.has_meta("leg_wound") or s.task in ["medic", "stretcher"]:
		return false
	var h = (s.get_meta("helper") if s.has_meta("helper") else null)
	if h != null and is_instance_valid(h) and h.state == "alive" and h.task == "help_walk":
		# beside him, his arm over the helper's shoulders
		var hr = Vector3(-cos(h.body_yaw), 0, sin(h.body_yaw))
		var side_p: Vector3 = h.pos + hr * 0.52
		s.want = G.flat(side_p - s.pos) * 5.0
		if s.want.length() > 3.0:
			s.want = s.want.normalized() * 3.0
		s.body_yaw = G.turn_to(s.body_yaw, h.body_yaw, 6.0 * G.DT)
		s.aim_yaw = s.body_yaw
		s.ready_ = false
		s.prone_t = false
		s.crouch_t = 0.25
		var sh: Vector3 = h.parts[1].global_position + Vector3(0, 0.22, 0) if not h.parts.is_empty() else h.pos + Vector3(0, 1.4, 0)
		s.hand_t = sh
		s.hands_t = [sh - hr * 0.15, s.chest() + Vector3(0, -0.15, 0)]
		s.set_meta("work_hands_t", G.sim_time)
		return true
	if h != null:
		s.remove_meta("helper")
	# ask a mate for a hand now and then, when it's quiet enough to move
	if G.sim_time < s.get_meta("help_ask_t", 0.0) or s.supp > 0.9 or s.vis_t != null:
		return false
	s.set_meta("help_ask_t", G.sim_time + 6.0)
	var best = null
	var bd = 16.0
	for o in G.soldiers_near(s.pos):
		if o != s and o.team == s.team and o.state == "alive" and not o.is_player and o.vehicle == null and not o.has_meta("leg_wound") \
				and not (o.task in ["medic", "stretcher", "construct", "repair", "build", "fixwheel", "help_walk", "board", "flee", "rout", "charge", "sweep", "mine", "patch", "salvage", "drag"]) \
				and o.cls != "medic" and o.supp < 0.6 and o.order == null and o.dragging == null and not o.has_meta("helping"):
			var d = G.dist2d(o.pos, s.pos)
			if d < bd:
				bd = d
				best = o
	if best == null:
		return false
	# where to: a medic close by, the field hospital, or back toward the rally point
	var to = null
	var md = 90.0
	for o in G.soldiers:
		if o.team == s.team and o.state == "alive" and o.cls == "medic" and o.vehicle == null and G.dist2d(o.pos, s.pos) < md:
			md = G.dist2d(o.pos, s.pos)
			to = o.pos
	if to == null:
		var hosp = Medical.hospital_near(s.team, s.pos, 120.0)
		if hosp != null:
			to = hosp["p"]
	if to == null:
		var back = G.flat(G.world.rally_point(s.team) - s.pos)
		to = s.pos + (back.normalized() * minf(30.0, back.length()) if back.length() > 1.0 else Vector3.ZERO)
	release_cover(best)
	release_cover(s)
	best.task = "help_walk"
	best.set_meta("helping", s)
	best.set_meta("help_to", G.main._free_spot(to))
	best.set_meta("help_until", G.sim_time + 40.0)
	s.set_meta("helper", best)
	stop_move(s)
	G.fx.callout(best, ["I've got you, lean on me.", "Arm over my shoulder, come on.", "Let's get you to the doc."])
	return true

# an underarm lob: a magazine spinning across in an arc, and the rounds are his when it lands
static func toss_mag(s, o) -> void:
	if s.reserve < s.W["mag"]:
		return
	G.bal_add("toss")
	s.throw_t = 0.45
	s.body_yaw = atan2(o.pos.x - s.pos.x, o.pos.z - s.pos.z)
	s.aim_yaw = s.body_yaw
	G.fx.callout(s, ["Catch!", "Here! Heads up!", "Mag, coming over!"])
	var mg = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.05, 0.16, 0.09)
	mg.mesh = bm
	mg.material_override = VModel.mat(Color(0.15, 0.15, 0.14))
	G.fx.add_child(mg)
	var a: Vector3 = s.chest() + Vector3(0, 0.1, 0)
	var dur = 0.35 + G.dist2d(o.pos, s.pos) * 0.04
	var tw = mg.create_tween()
	tw.tween_method(func(k: float):
		if not is_instance_valid(o):
			return
		var b: Vector3 = o.chest()
		mg.global_position = a.lerp(b, k) + Vector3(0, sin(k * PI) * (0.6 + a.distance_to(b) * 0.12), 0)
		mg.rotation = Vector3(k * 9.0, k * 4.0, 0), 0.0, 1.0, dur)
	tw.tween_callback(func():
		mg.queue_free()
		if is_instance_valid(s) and is_instance_valid(o) and o.state == "alive" and s.reserve >= s.W["mag"]:
			s.reserve -= s.W["mag"]
			o.reserve += o.W["mag"] * 2
			G.fx.callout(o, ["Got it!", "Cheers, back in it!", "Thanks!"]))

# Out of magazines next to a mate who has plenty: he passes a couple over, hand to hand.
static func _ammo_handoff(s) -> bool:
	if s.is_player or s.state != "alive" or s.vehicle != null:
		return false
	if s.has_meta("handoff"):
		var h: Dictionary = s.get_meta("handoff")
		var o = h["with"]
		if not is_instance_valid(o) or o.state != "alive" or G.sim_time > h["t"] or G.dist2d(o.pos, s.pos) > 3.0:
			s.remove_meta("handoff")
			return false
		var mid = (s.chest() + o.chest()) * 0.5 + Vector3(0, -0.15, 0)
		s.want = Vector3.ZERO
		s.ready_ = false
		s.body_yaw = G.turn_to(s.body_yaw, atan2(o.pos.x - s.pos.x, o.pos.z - s.pos.z), 6.0 * G.DT)
		s.aim_yaw = s.body_yaw
		s.hand_t = mid
		s.hands_t = [mid + Vector3(0, 0.04, 0), s.chest() + Vector3(0, -0.2, 0)]
		s.set_meta("work_hands_t", G.sim_time)
		# the moment it changes hands
		if h["giver"] and not h.get("given", false) and G.sim_time > h["t"] - 0.45:
			h["given"] = true
			var n = mini(2 * o.W["mag"], int(s.reserve / 3))
			s.reserve -= n
			o.reserve += maxi(n, o.W["mag"])
			G.fx.callout(o, ["Cheers!", "Got it, thanks.", "Back in it!"])
		return true
	if G.sim_time < s.get_meta("handoff_chk", 0.0):
		return false
	s.set_meta("handoff_chk", G.sim_time + 2.0)
	# I'm the one with plenty: anyone dry right beside me?
	if s.reserve < s.W["mag"] * 3 or s.supp > 1.0 or s.W["rocket"]:
		return false
	# a squadmate a little way off calling for ammo: a magazine tossed across to him, no need to walk over
	if s.squad != null and s.throw_t <= 0.0:
		for o in s.squad["members"]:
			if is_instance_valid(o) and o.state == "alive" and o != s and not o.is_player and o.vehicle == null and o.reserve <= 0 and o.mag < o.W["mag"] * 0.5 and not o.W["rocket"] \
					and not o.has_meta("handoff") and G.sim_time > o.get_meta("asked_ammo", -99.0) + 8.0:
				var d = G.dist2d(o.pos, s.pos)
				if d >= 2.6 and d < 13.0 and absf(o.pos.y - s.pos.y) < 2.5 and not G.blocked(s.chest(), o.chest()):
					o.set_meta("asked_ammo", G.sim_time)
					G.fx.callout(o, ["Mags! I'm out!", "Ammo! Somebody!", "Throw me a mag!"])
					var giver = s
					var taker = o
					G.main.get_tree().create_timer(0.6, false).timeout.connect(func():
						if is_instance_valid(giver) and is_instance_valid(taker) and giver.state == "alive" and taker.state == "alive":
							toss_mag(giver, taker))
					return false
	return false
	for o in G.soldiers_near(s.pos):
		if o != s and o.team == s.team and o.state == "alive" and not o.is_player and o.vehicle == null and o.reserve <= 0 \
				and o.mag < o.W["mag"] * 0.5 and not o.W["rocket"] and G.dist2d(o.pos, s.pos) < 2.6 and not o.has_meta("handoff"):
			s.set_meta("handoff", {"with": o, "t": G.sim_time + 1.2, "giver": true})
			o.set_meta("handoff", {"with": s, "t": G.sim_time + 1.2, "giver": false})
			stop_move(s)
			stop_move(o)
			G.fx.callout(o, ["I'm out! Mags!", "Need ammo!", "Anyone got a mag?"])
			G.fx.callout(s, ["Here, take these.", "Catch!", "Two mags, make 'em count."])
			return true
	return false

# Fighting through a town: a man inside one house heading for the next one along doesn't go out of the
# door into the street. He sets a small charge on the wall between, steps back, and goes through the hole.
static func _mousehole(s) -> bool:
	if s.is_player or s.state != "alive" or s.vehicle != null:
		return false
	if s.has_meta("mh"):
		var m: Dictionary = s.get_meta("mh")
		s.want = Vector3.ZERO
		s.ready_ = false
		var t = G.sim_time - m["t0"]
		if t < 1.2:
			# kneeling at the wall, fixing the charge
			s.crouch_t = 0.9
			Medical.work_hands(s, m["p"], "wrap")
			return true
		if t < 2.4:
			# back off and turn away
			var back = G.flat(s.pos - m["p"])
			s.want = (back.normalized() if back.length() > 0.01 else Vector3(1, 0, 0)) * 2.5 if back.length() < 3.0 else Vector3.ZERO
			s.crouch_t = 1.0
			return true
		var c = m["c"]
		s.remove_meta("mh")
		if c != null and c.alive:
			G.fx.explosion(m["p"], 0.5)
			G.audio.boom(m["p"])
			G.world.destroy_col(c)
			G.fx.callout(s, ["Through the wall!", "We're through, go!", "Hole's open!"])
		s.decide_t = 0.0
		return false
	if s.move_target == null or s.vis_t != null or G.sim_time < s.get_meta("mh_chk", 0.0):
		return false
	s.set_meta("mh_chk", G.sim_time + 1.5)
	if not (s.cls in ["engineer", "assault", "rifleman"]) or s.satchels + s.grenades <= 0 and s.cls != "engineer":
		return false
	var here = Squad._building_at(s.pos)
	var there = Squad._building_at(s.move_target)
	if here == null or there == null or here == there or upstairs(s):
		return false
	# a wall right in front of him on the way, close by, with the other house just behind it
	var to = G.flat(s.move_target - s.pos)
	if to.length() > 25.0:
		return false
	var eye = s.pos + Vector3(0, 1.0, 0)
	var hit = G.ray(eye, eye + to.normalized() * 3.0, G.L_WORLD)
	if hit.is_empty() or not hit.collider.has_meta("col"):
		return false
	var c = hit.collider.get_meta("col")
	if not c.alive or not c.dest or c.hi.y - c.lo.y < 1.5:
		return false
	var beyond: Vector3 = hit.position + to.normalized() * 1.6
	if Squad._building_at(beyond) == null and Squad._building_at(beyond + to.normalized() * 2.5) != there:
		return false
	# only worth it when the way round by the doors is a good deal longer
	var dd = G.dist2d(s.pos, s.move_target)
	if s.route != null and s.route.size() > 0 and s.route.size() < 4 and dd > 8.0:
		return false
	if s.cls != "engineer":
		if s.satchels > 0:
			s.satchels -= 1
		else:
			s.grenades -= 1
	s.set_meta("mh", {"t0": G.sim_time, "p": hit.position, "c": c})
	G.fx.callout(s, ["Making a hole!", "Charge on the wall!", "Going through!"])
	return true

# blown up onto a roof: walk to the nearest edge and drop off it, rather than standing about up there
static func _off_the_roof(s) -> bool:
	if s.vehicle != null or s.state != "alive" or G.world.roof_cols.is_empty():
		return false
	# (a man who climbed up there on purpose, to a post on the roof, stays: this is for the ones who
	# were thrown up by a blast)
	if s.task == "post" or s.tower != null or s.climb != null or s.route != null:
		s.remove_meta("roof_go")
		return false
	if G.sim_time < s.get_meta("roof_chk", 0.0):
		return s.has_meta("roof_go")
	s.set_meta("roof_chk", G.sim_time + 1.0)
	var c = G.world.roof_under(s.pos)
	if c == null:
		s.remove_meta("roof_go")
		return false
	# the nearest edge, and a spot just past it on the ground
	var p: Vector3 = s.pos
	var opts = [[p.x - c.lo.x, Vector3(c.lo.x - 1.6, 0, p.z)], [c.hi.x - p.x, Vector3(c.hi.x + 1.6, 0, p.z)], [p.z - c.lo.z, Vector3(p.x, 0, c.lo.z - 1.6)], [c.hi.z - p.z, Vector3(p.x, 0, c.hi.z + 1.6)]]
	opts.sort_custom(func(a, b): return a[0] < b[0])
	var dest: Vector3 = opts[0][1]
	dest.y = G.world.ground_y(dest.x, dest.z)
	s.route = null
	s.want = G.flat(dest - p).normalized() * 2.2
	s.set_meta("roof_go", dest)
	if not s.has_meta("roof_said"):
		s.set_meta("roof_said", true)
		G.fx.callout(s, ["How'd I get up here?!", "Jumping down!", "Off the roof!"])
	return true

static var pf = {}

static func update(s) -> void:
	# (--pathbench: a man who only walks where he's sent, nothing else)
	if s.has_meta("bench"):
		if s.move_target == null and not s.has_meta("bench_got"):
			go_to(s, s.get_meta("bench_to"), 3.5)
		var fr = follow_path(s)
		s.set_meta("bench_fr", fr)
		if fr == "arrived":
			s.set_meta("bench_got", G.sim_time)
			stop_move(s)
		return
	if s.zombie:
		Modes.zombie_tick(s)
		return
	# one of the dead has hold of him: he can do nothing else until he's free of it or under it
	if s.grab_t > 0.0:
		Modes.grab_tick(s)
		return
	# it has hold of the man next to him: that comes before anything else he was doing
	if not Modes.held_men.is_empty() and (not G.builder or Modes.test_rescue) and Modes.rescue(s):
		return
	# battle builder: everyone stands where he was put until the battle starts
	if G.builder and not s.is_player:
		s.want = Vector3.ZERO
		s.ready_ = false
		s.target = null
		stance(s)
		return
	if _off_the_roof(s):
		return
	if _mousehole(s):
		return
	if _help_walk(s):
		return
	if _ammo_handoff(s):
		return
	if s.has_meta("helm_go") and Helmets.go_tick(s):
		return
	if (s.bleed > 0.0 or s.bandage_t > 0.0 or s.think <= 0.05) and Medical.ai_tick(s):
		stance(s)
		s.crouch_t = 0.8
		return
	if s.think <= 0.05 and not s.in_cover and s.has_seen and G.sim_time - s.seen_t < 8.0 and not G.world.tables.is_empty():
		_try_flip(s)
	s.think -= G.DT
	s.decide_t -= G.DT
	s.morale_t -= G.DT
	if s.morale_t <= 0.0:
		s.morale_t = 0.5
		Morale.tick(s, 0.5)
		supply_tick(s, 0.5)
		pass_ammo(s)
		Helmets.look(s)
	if Soldier.PERF:
		var q0 = Time.get_ticks_usec()
		if s.think <= 0.0:
			perceive(s)
		var q1 = Time.get_ticks_usec()
		_watchdog(s)
		var q2 = Time.get_ticks_usec()
		if s.decide_t <= 0.0:
			decide(s)
		var q3 = Time.get_ticks_usec()
		pf["perceive"] = pf.get("perceive", 0) + q1 - q0
		pf["watchdog"] = pf.get("watchdog", 0) + q2 - q1
		pf["decide"] = pf.get("decide", 0) + q3 - q2
	else:
		if s.think <= 0.0:
			perceive(s)
		_watchdog(s)
		if s.decide_t <= 0.0:
			decide(s)
	if s.task == "flee":
		s.flee_t -= G.DT
		if s.flee_t <= 0.0 or s.move_target == null:
			s.task = null
			s.flee = null
			s.decide_t = 0.0
	s.hand_t = null
	s.hands_t = null
	s.tool_mode = ""
	if s.task == "stretcher" and Stretcher.busy(s):
		Stretcher.drive(s)
		return
	# just landed by parachute: out of the harness, then a look round before moving off
	if s.has_meta("landed"):
		var lt: float = s.get_meta("landed") - G.DT
		if lt <= 0.0 or s.vis_t != null or s.is_player:
			s.remove_meta("landed")
		else:
			s.set_meta("landed", lt)
			stop_move(s)
			s.want = Vector3.ZERO
			s.ready_ = false
			s.crouch_t = 0.6
			if lt > 1.5:
				# hands at the chest working the harness release
				var f = Vector3(sin(s.body_yaw), 0, cos(s.body_yaw))
				s.hand_t = s.chest() + f * 0.28 + Vector3(0, -0.05 + sin(lt * 18.0) * 0.04, 0)
			else:
				s.aim_yaw += sin(lt * 2.8) * 2.2 * G.DT
			return
	if s.task == "fetch":
		fetch_tick(s)
	if s.task == "fortify":
		Modes.fort_tick(s)
	if ClassAI.busy(s):
		ClassAI.work(s)
	# climbing into a vehicle
	if s.task == "board":
		var v = s.board_target
		# (and not for ever: nothing gave up on a vehicle he couldn't get to or into - the long test found a
		# rifleman stood 43 m from his lorry for two minutes, his every other decision skipped meanwhile)
		if v != null and is_instance_valid(v) and (not s.has_meta("board_t0") or not is_same(s.get_meta("board_v", null), v)):
			s.set_meta("board_t0", G.sim_time)
			s.set_meta("board_v", v)
		var board_long = G.sim_time - float(s.get_meta("board_t0", G.sim_time)) > 40.0
		if board_long and v != null and is_instance_valid(v):
			BugBox.note("unstick", "%s gives up boarding the %s" % [BugBox.who(s), v.kind])
		# (an enemy in sight makes him think again only if he's close: anyone at all in view, however far off,
		# had men give up on the lorry or the half-track they were running for, and on the river - where the
		# far bank is always in view - about half of those the assault boats called turned back, over and
		# over, as the boat called them again: 19 got in over two test battles, 37 with this)
		var foe_close = s.vis_t != null and is_instance_valid(s.vis_t) and G.dist2d(s.vis_t.pos, s.pos) < 40.0
		if v == null or not is_instance_valid(v) or v.dead or v.free_seat() < 0 or foe_close or board_long:
			if v != null and is_instance_valid(v) and not v.dead:
				s.set_meta("board_quit_t", G.sim_time)
			s.task = null
			s.board_target = null
			s.remove_meta("board_t0")
			s.remove_meta("board_v")
			s.decide_t = 0.0
		elif G.dist2d(v.pos, s.pos) < v.spec["len"] * 0.5 + (4.5 if v.has_meta("in_pit") else 1.5):
			# (a gun in a dug pit: he climbs down into it from the lip rather than walking into the wall)
			var want = "driver" if v.driver() == null else ("gunner" if v.gunner_seat() >= 0 and v.seats[v.gunner_seat()] == null else "pass")
			if s.mount(v, v.free_seat(want)):
				return
		elif s.move_target == null or G.dist2d(s.move_target, v.pos) > 3.0:
			go_to(s, v.pos, 5.0)
	# medic: drag the wounded out of the line of fire, then patch them up
	if s.task == "medic":
		var w = s.patient
		if w == null or not is_instance_valid(w) or w.state != "wounded":
			s.task = null
			s.patient = null
			s.decide_t = 0.0
			if s.dragging != null:
				s.dragging.dragger = null
				s.dragging = null
		elif s.dragging != null:
			var to = G.flat(s.drag_to - s.pos)
			var d = to.length()
			if d < 0.6:
				s.dragging.dragger = null
				s.dragging = null
				s.want = Vector3.ZERO
			else:
				s.want = to / d * 1.5
			var wp = w.parts[1].global_position
			s.aim_yaw = G.turn_to(s.aim_yaw, atan2(wp.x - s.pos.x, wp.z - s.pos.z), 5.0 * G.DT)
			s.ready_ = false
			s.crouch_t = 0.5
			s.hand_t = wp
			# both hands under his arms
			var p3: Vector3 = w.parts[3].global_position
			var p5: Vector3 = w.parts[5].global_position
			if p3.distance_squared_to(s.hand_l()) <= p5.distance_squared_to(s.hand_l()):
				s.hands_t = [p3, p5]
			else:
				s.hands_t = [p5, p3]
		elif G.dist2d(w.pos, s.pos) > 1.1:
			var dw = G.dist2d(w.pos, s.pos)
			var hot = s.has_seen and G.sim_time - s.seen_t < 6.0
			# under fire: screen him with smoke first, then go in low and crawl the last few metres
			if hot and dw < 22.0 and s.smokes > 0 and (s.get_meta("smoked_for") if s.has_meta("smoked_for") else null) != w:
				s.set_meta("smoked_for", w)
				Combat.throw_grenade(s, w.pos + G.flat(s.threat - w.pos).normalized() * 5.0, "smoke")
				G.fx.callout(s, ["Smoke out, I'm going for him!", "Covering smoke! Going in!"])
			var spd = 5.0 if not hot else (4.2 if dw > 9.0 else 1.4)
			if s.move_target == null or s.move_target.distance_to(w.pos) > 1.0 or absf(s.speed_t - spd) > 0.5:
				go_to(s, w.pos, spd)
		else:
			stop_move(s)
			var exposed = s.has_seen and G.sim_time - s.seen_t < 8.0 and not G.blocked(Vector3(s.threat.x, s.threat.y + 1.5, s.threat.z), w.pos + Vector3(0, 0.4, 0))
			var dest = null
			# a field hospital close by: carry them there, where they can be saved
			# too far to drag him but a hospital's behind us: get a second man and a stretcher
			if w.heal_t <= 0.0 and Medical.hospital_near(s.team, w.pos, 45.0) == null and Stretcher.try_start(w, s):
				return
			var hosp = Medical.hospital_near(s.team, w.pos, 45.0)
			if hosp != null and G.dist2d(hosp["p"], w.pos) > 5.0 and w.heal_t <= 0.0:
				s.dragging = w
				w.dragger = s
				s.drag_to = hosp["p"] + G.flat(w.pos - hosp["p"]).normalized() * 3.0
				G.fx.callout(s, ["Getting you to the aid station!", "Hang on, the hospital's right here!"])
				return
			if exposed and w.heal_t <= 0.0:
				var bd = 1e9
				for cp in G.world.cover_near(w.pos, 14.0):
					if cp.upper or not cover_free(cp, s):
						continue
					var dd = cp.p.distance_to(w.pos)
					if dd > 1.5 and dd < 14.0 and dd < bd and cover_safe(cp, s.threat):
						bd = dd
						dest = cp
			if dest != null:
				s.dragging = w
				w.dragger = s
				s.drag_to = dest.p
				G.fx.callout(s, "Moving you!")
			else:
				w.heal_t += G.DT
				s.hand_t = w.parts[1].global_position
				s.aim_yaw = G.turn_to(s.aim_yaw, atan2(w.pos.x - s.pos.x, w.pos.z - s.pos.z), 4.0 * G.DT)
	if s.dragging != null and s.task != "medic":
		s.dragging.dragger = null
		s.dragging = null
	if s.dragging == null:
		if s.route != null and not (s.route["i"] == 0 and s.route["nav"]):
			follow_route(s)
		else:
			var res = follow_path(s)
			if res == "arrived":
				if s.route != null and s.route["i"] == 0:
					s.route["i"] = 1
				else:
					if s.task == "flee":
						s.flee = null
						s.task = null
						s.decide_t = 0.0
					if s.task == "regroup" or s.task == "withdraw":
						s.task = null
					if s.cover != null and s.cover.p.distance_to(s.pos) < 0.8:
						s.in_cover = true
						s.cover_time = 0.0
				stop_move(s)
			elif res == "stuck":
				if s.cover != null:
					s.cover.ban = G.sim_time + 15.0
					release_cover(s)
				stop_move(s)
				s.route = null
				s.decide_t = 0.0
				if s.task == "flee":
					s.flee = null
					s.task = null
	if (Engine.get_physics_frames() + s.id) % 15 == 0:
		_turret_check(s)
	# far off and simplified: elbow room and walking round vehicles only now and then (nobody can see it)
	var far_s = s.lod_frozen and (Engine.get_physics_frames() + s.id) % 4 != 0
	if not far_s:
		_keep_apart(s)
	if not far_s:
		_round_vehicles(s)
	_keep_from_zombies(s)
	s.nf_why = "-"
	aim_and_fire(s)
	# (test tools: where his time goes, with an enemy in sight, between one shot and the next)
	if s.vis_t != null and is_instance_valid(s.vis_t) and s.vis_t.state != "dead":
		s.vis_run += G.DT
		var nk = s.nf_why
		if s.move_target != null or s.route != null:
			nk = "on the move: " + nk
		s.nf_hist[nk] = float(s.nf_hist.get(nk, 0.0)) + G.DT
	stance(s)
	if s.vis_t == null and s.move_target == null:
		if not Tactics.door_watch(s):
			Rooms.watch(s)

# zombies only bite, so you never walk into them: anything close gets backed away from while you keep
# shooting, nobody goes chasing the horde out of the line, and men bunch up back to back when it's thick
static func _keep_from_zombies(s) -> void:
	# standing in acid: get out of it first
	for pd in Modes.puddles:
		var dp = G.flat(s.pos - pd["p"])
		if dp.length() < 1.4:
			stop_move(s)
			s.want = (dp.normalized() if dp.length() > 0.05 else Vector3(1, 0, 0)) * 3.0
			return
	if not (G.mode == "horde" or s.has_meta("zsaw")):
		return
	var t = s.get_meta("zchk", 0.0) - G.DT
	var near = s.get_meta("znear") if s.has_meta("znear") else null
	if t <= 0.0:
		t = 0.25
		near = null
		var bd = 26.0
		var push = Vector3.ZERO
		for o in G.soldiers:
			if not o.zombie or o.state == "dead" or o.team == s.team:
				continue
			var d = G.dist2d(o.pos, s.pos)
			if d < bd:
				bd = d
				near = o
			if d < 14.0:
				push += G.flat(s.pos - o.pos).normalized() * (14.0 - d)
		s.set_meta("znear", near)
		s.set_meta("zpush", push)
		if near != null:
			s.set_meta("zsaw", true)
	s.set_meta("zchk", t)
	if near == null or not is_instance_valid(near) or near.state == "dead":
		return
	var zd = G.dist2d(near.pos, s.pos)
	# Told to fall back and not there yet: he keeps running. (Men sent up a floor used to stop and back
	# away from every one of the dead that came within eight metres, which with the dead in the corridor
	# meant they never reached the stairs.)
	# (the same for a man on his way up the stairs to a window: sent up when the dead got in downstairs,
	# he used to back out of the front door instead)
	if (_falling_back(s) or (s.task == "post" and s.route != null and G.mode == "horde")) and s.task != "medic" and s.dragging == null:
		# (one in his way gets the butt of the rifle, and he's past it)
		if zd < 1.9 and s.throw_t <= 0.0 and absf(near.pos.y - s.pos.y) < 1.0 and G.sim_time > float(s.get_meta("shove_t", 0.0)):
			Combat.shove(s, near)
		return
	# don't head toward them: cancel any move that closes the distance
	# (a man who's been ordered somewhere goes, unless they're almost on him: the rule used to stop
	# anyone you sent toward the middle whenever one of the dead was nearer to it than he was)
	if s.move_target != null and G.dist2d(s.move_target, near.pos) < zd - 2.0 and s.task != "medic" and (s.order == null or zd < 9.0):
		stop_move(s)
		s.decide_t = 1.5
	if s.in_cover and zd > 6.0:
		return
	var danger = 8.0 if near.ztype != "runner" else 12.0
	if zd < danger and s.task != "medic" and s.dragging == null:
		# back off, away from the closest of them and toward the middle of the defence
		var away: Vector3 = s.get_meta("zpush", Vector3.ZERO)
		if away.length_squared() < 0.01:
			away = G.flat(s.pos - near.pos)
		away = away.normalized()
		var home = G.flat(G.world.capture - s.pos)
		if home.length() > 6.0:
			away = (away * 0.75 + home.normalized() * 0.25).normalized()
		# the way out is the one with the most room in it, not just the first free step: backing straight
		# away ended with the whole section wedged in a corner. Each way is scored on how far it runs
		# clear, how far it leads from the horde and whether there's a zombie standing in it; when none
		# of them runs anywhere he stands his ground and fights (the butt of the rifle does the rest)
		var best_d = away
		var best_sc = -1e9
		var best_free = 0.0
		for ang in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.2, -2.2]:
			var nd = away.rotated(Vector3.UP, ang)
			var free = 0.0
			for st in [0.8, 1.6, 2.4, 3.2, 4.0, 5.0]:
				if G.world.solid_at(s.pos.x + nd.x * st, s.pos.z + nd.z * st, 0.25, s.pos.y):
					break
				free = st
			if free < 0.8:
				continue
			var sc = free * 1.4 + nd.dot(away) * 3.0
			var toz = G.flat(near.pos - s.pos)
			if toz.length() < free + 1.5 and nd.dot(toz.normalized()) > 0.55:
				sc -= 9.0      # (that way is through the nearest of them)
			if sc > best_sc:
				best_sc = sc
				best_d = nd
				best_free = free
		release_cover(s)
		stop_move(s)
		if best_free < 1.6:
			s.want = Vector3.ZERO
			s.set_meta("cornered_t", G.sim_time)
		else:
			away = best_d
			s.want = away * (3.2 if zd < danger * 0.5 else 2.2)
		s.prone_t = false
		s.kneel = false
		s.threat = near.pos
		s.has_threat = true
		if zd < 1.9 and s.throw_t <= 0.0 and absf(near.pos.y - s.pos.y) < 1.0 and G.sim_time > float(s.get_meta("shove_t", 0.0)):
			if Combat.dry(s):
				if not s.has_meta("spade_said"):
					s.set_meta("spade_said", true)
					G.fx.callout(s, ["I'm out! Come on then!", "Empty! Spades, lads!", "Nothing left: come and get it!"])
				Combat.spade(s, near)
			else:
				Combat.shove(s, near)
		elif zd < 1.8 and s.throw_t <= 0.0 and s.fire_cd <= 0.0 and s.reload_t > 0.0:
			Combat.knife(s, near)

# indoors with the enemy about and no cover: tip the nearest table over and get behind it
static func _try_flip(s) -> void:
	if randf() > 0.4 or Doors.building_at(s.pos) < 0:
		return
	var t = G.world.table_near(s.pos, 2.6)
	if t == null:
		return
	var to = G.flat(s.threat - t["p"])
	if to.length() < 3.0:
		return
	# only if the table is between us and them (or we can get behind it)
	G.world.flip_table(t, to.normalized())
	s.kick(G.flat(t["p"] - s.pos).normalized())
	G.fx.callout(s, ["Table!", "Get behind this!", "Cover, here!"])
	release_cover(s)
	s.decide_t = 0.0

static func aim_at(s, pt: Vector3, rate: float) -> float:
	var oy = s.pos.y + (0.3 if s.prone else 1.45 - 0.45 * s.crouch)
	var dy = atan2(pt.x - s.pos.x, pt.z - s.pos.z)
	var dp = atan2(pt.y - oy, G.dist2d(pt, s.pos))
	s.aim_yaw = G.turn_to(s.aim_yaw, dy, rate * G.DT)
	s.aim_pitch += clampf(dp - s.aim_pitch, -3.0 * G.DT, 3.0 * G.DT)
	return absf(G.wrap_a(dy - s.aim_yaw))

# how tall a bit of low cover is, as the stance code reckons it
static func low_cover_h(cp) -> float:
	if cp.col != null:
		return clampf(cp.col.hi.y - cp.col.gy, 0.4, 2.0)
	if cp.has_meta("crater"):
		return 0.6
	return 1.6

static func exposed_for_shot(s) -> bool:
	if not s.in_cover or s.cover == null:
		return true
	var t = s.cover.type
	if t == "low":
		# (up far enough that his eyes - and his muzzle - clear the top: the stance code raises him only that
		# far, eyes at 1.53 - 0.42 x crouch, so behind a wall under about 1.4 m he was never "up" by the old
		# test, crouch under 0.35, however long he peeked)
		if not (s.peek_vis or s.force_peek):
			return true
		var h = low_cover_h(s.cover)
		return s.crouch < 0.35 or (1.53 - 0.42 * s.crouch) >= h + 0.1
	if t == "corner" or (t == "wall" and s.cover.side != 0.0):
		return not (s.peek_vis or s.force_peek) or absf(s.lean) > 0.6
	return not s.peek_vis

static func aim_and_fire(s) -> void:
	var W = s.W
	if s.reload_t > 0.0:
		s.reload_t -= G.DT
		if s.reload_t <= 0.0:
			s.finish_reload()
	s.fire_cd -= G.DT
	s.nf_t = G.sim_time
	if G.ceasefire and not s.is_player:
		s.burst = 0
		s.nf_why = "cease-fire"
		return
	if s.swim or s.dragging != null or (s.task == "medic" and s.patient != null and is_instance_valid(s.patient) and G.dist2d(s.patient.pos, s.pos) < 1.3):
		s.burst = 0
		s.nf_why = "hands busy"
		return
	# hands full with a job (building, mending, sweeping): no shooting. An enemy close enough to matter
	# makes him drop the job and fight
	if ClassAI.busy(s) and s.vis_t != null and is_instance_valid(s.vis_t):
		if G.dist2d(s.vis_t.pos, s.pos) < 14.0:
			s.task = null
		else:
			s.burst = 0
			s.nf_why = "busy with a job"
			return
	var tgt = null
	if s.vis_t != null and is_instance_valid(s.vis_t) and s.vis_t.state != "dead" and s.task != "medic":
		tgt = s.vis_t
		if s.broken and tgt.pos.distance_to(s.pos) > 12.0:
			tgt = null
	# a tank in panzerfaust range: out with it
	if s.fausts > 0 and s.vis_veh != null and is_instance_valid(s.vis_veh) and not s.vis_veh.dead and not W["rocket"] and not W["ap"] and s.task != "medic" \
			and G.dist2d(s.vis_veh.pos, s.pos) < 46.0 and s.reload_t <= 0.0 and s.to_faust():
		G.fx.callout(s, ["Panzerfaust!", "I've got a faust, cover me!", "Tank! Going for it!"])
		return
	if W["id"] == "pfaust" and (s.vis_veh == null or not is_instance_valid(s.vis_veh) or s.vis_veh.dead):
		s.from_sidearm()
		return
	# rocket launchers swap to a rifle up close or when out of rockets
	if W["rocket"] and W["id"] != "pfaust" and (s.rockets <= 0 or (tgt != null and tgt.pos.distance_to(s.pos) < 14.0)):
		s.set_weapon("rifle")
		return
	if s.mag <= 0 and s.reserve <= 0 and s.reload_t <= 0.0 and s.to_sidearm():
		G.fx.callout(s, "Switching to pistol!")
		return
	# out of everything: the rifle's empty, no grenades, the last magazine in the pistol. No surrender:
	# up and at them, pistol in one hand and the knife in the other
	if W["id"] == "pistol" and s.primary != null and s.reserve <= 0 and s.grenades <= 0 and tgt != null and not s.zombie \
			and not s.is_player and s.vehicle == null and not s.has_meta("lastditch") and G.dist2d(tgt.pos, s.pos) < 60.0:
		s.set_meta("lastditch", true)
		s.set_meta("knife", true)
		s.decide_t = 0.0
		G.fx.callout(s, ["I'm out! Come on then!", "Nothing left... for the lads!", "Fix knives! At them!", "Last of it, let's go!"])
	# something right on top of him: a shove with the butt (always at a zombie; at a man when the gun's
	# empty or being reloaded) to make room
	if tgt != null and not s.is_player and not s.zombie and not s.has_meta("bayonet") and tgt.state == "alive" and G.sim_time > float(s.get_meta("shove_t", 0.0)) \
			and G.dist2d(tgt.pos, s.pos) < 1.7 and absf(tgt.pos.y - s.pos.y) < 1.0 and (tgt.zombie or s.mag <= 0 or s.reload_t > 0.0):
		# (with nothing left to fire it's the entrenching tool, not a push)
		if Combat.dry(s) or s.has_meta("lastditch"):
			Combat.spade(s, tgt)
		else:
			Combat.shove(s, tgt)
		return
	# fixed bayonets and right on top of him: run him through rather than fumble a shot
	if tgt != null and s.has_meta("bayonet") and s.wid in Soldier.BAYONET_GUNS and s.fire_cd <= 0.0 and tgt.state == "alive" \
			and G.dist2d(tgt.pos, s.pos) < 1.9 and absf(tgt.pos.y - s.pos.y) < 1.0 and not s.is_player:
		Combat.bayonet(s, tgt)
		return
	# raiders and fighters with a knife finish it quietly when they're on top of someone
	if tgt != null and s.has_meta("knife") and s.fire_cd <= 0.0 and tgt.state == "alive" and G.dist2d(tgt.pos, s.pos) < 1.7 and absf(tgt.pos.y - s.pos.y) < 1.0:
		# (the last stand is made with the entrenching tool, where everyone can see it; raiders keep the knife)
		if s.has_meta("lastditch"):
			Combat.spade(s, tgt)
		else:
			Combat.knife(s, tgt)
		return
	if tgt != null and s.has_meta("knife") and G.main.is_night() and G.dist2d(tgt.pos, s.pos) < 9.0 and tgt.vis_t != s and s.task != "medic":
		go_to(s, tgt.pos, 4.6)        # creep in for the knife rather than give ourselves away
		return
	# scouts don't give themselves away: but that means lying low a long way off, not strolling past an
	# enemy forty metres away in plain view with a slung rifle. Close in, seen or shot at, a scout fights
	if tgt != null and s.has_meta("scout") and G.dist2d(tgt.pos, s.pos) > 42.0 and s.supp < 0.3 and s.hurt_t <= 0.0 and tgt.vis_t != s:
		tgt = null
		s.nf_why = "scout lying low"
	if tgt != null and ambush_hold(s, tgt):
		tgt = null
		s.want_peek = false
		s.nf_why = "ambush: holding fire"
	var veh_t = s.vis_veh
	if veh_t != null and (not is_instance_valid(veh_t) or veh_t.dead or not (W["rocket"] or W["ap"]) or s.task == "medic"):
		veh_t = null
	var point = null
	var extra = 0.0
	var fire_mode = ""
	if veh_t != null:
		point = veh_t.center()
	elif tgt != null:
		point = tgt.chest()
	elif s.in_cover and not s.broken and W["auto"] and G.sim_time - s.seen_t < 6.0 and s.squad != null and squad_movers(s.squad) > 0 and s.task != "medic":
		point = s.last_seen + Vector3(0, 1.0, 0)
		extra = 0.045
	elif G.sim_time < s.get_meta("cover_fire_t", -99.0) and not s.broken and s.task != "medic" and G.sim_time - s.seen_t < 12.0:
		# covering a mate's dash: fire at where the enemy is
		point = s.last_seen + Vector3(0, 1.0, 0)
		extra = 0.05
	elif s.task == "raze" and s.has_meta("raze_p") and s.move_target == null:
		point = s.get_meta("raze_p")
		extra = 0.01
	elif tgt == null and veh_t == null and base_fire_point(s) != null:
		# the squad's base of fire while others work round the side: the whole stretch of hedge or wall
		# the enemy is behind, swept from end to end, seen or not
		point = base_fire_point(s)
		extra = 0.035
		fire_mode = "base"
	elif tgt == null and veh_t == null and spot_fire_point(s, W) != null:
		# fired on from somewhere he can't see into now, or the man he was shooting at ducked: he keeps
		# putting rounds into that spot for a few seconds, steadily, not wildly
		point = spot_fire_point(s, W)
		extra = 0.05
		fire_mode = "spot"
	# no spraying blind into a smoke screen: only if he saw them go into it a moment ago
	if point != null and tgt == null and not G.smoke_clouds.is_empty() and G.blocked(s.head_pos(), point, true) and not G.blocked(s.head_pos(), point, false):
		if G.sim_time - s.seen_t > 4.0:
			point = null
	# walking somewhere with nobody actually in his sights: no crabbing along sideways firing blind at
	# where the enemy was; he looks where he's going
	if point != null and tgt == null and veh_t == null and s.task != "raze" and Vector2(s.vel.x, s.vel.z).length() > 1.4:
		var mv = atan2(s.vel.x, s.vel.z)
		var at = atan2(point.x - s.pos.x, point.z - s.pos.z)
		if absf(G.wrap_a(at - mv)) > 1.2:
			point = null
			s.nf_why = "walking away from the enemy"
	if point != null:
		s.ready_ = true
		# (quicker onto something close: men walking with one of the dead a few metres off were turning at the
		# same rate as for a man 80 m away, and a target crossing in front of him close up kept ahead of the
		# muzzle. And at a few metres a body is a wide target, so "on" is a wider angle too.)
		var pd: float = G.dist2d(point, s.pos)
		var err = aim_at(s, point, 5.5 + 5.0 * clampf((15.0 - pd) / 12.0, 0.0, 1.0))
		if pd < 8.0:
			err = maxf(0.0, err - (atan(0.3 / maxf(pd, 0.5)) - 0.04))
		# (his pause between bursts runs down behind the wall too. It used to count down only while he was
		# up and exposed - and he only came up once it had nearly run down - so a man who ducked in the
		# middle of a pause stayed down for good with an enemy in sight: the top reason, on the field map,
		# for men who had had one in sight ten seconds and more without a shot)
		if s.in_cover and s.burst <= 0 and s.reload_t <= 0.0 and s.burst_cd > 0.0 and not exposed_for_shot(s):
			s.burst_cd -= G.DT
		s.want_peek = s.in_cover and (s.burst > 0 or s.burst_cd < 0.35) and s.reload_t <= 0.0
		var nfw = "reloading" if s.reload_t > 0.0 else (("turning to aim" + (" (vaulting)" if s.vault != null else "")) if err >= 0.12 else ("not exposed (in cover)" if not exposed_for_shot(s) else ""))
		if nfw != "":
			s.nf_why = nfw
		if s.reload_t <= 0.0 and err < 0.15 and s.gun_blocked and tgt != null:
			s.nf_why = "gun in the wall"
			# the barrel's in the wall (leaning into it, a doorframe, a window jamb): no use standing
			# there aiming at plaster. Step back from it, or give up this bit of cover for another
			s.block_t += G.DT
			if s.block_t > 1.6:
				s.block_t = 0.0
				if s.in_cover and s.cover != null:
					s.cover.ban = G.sim_time + 15.0
					release_cover(s)
					s.decide_t = 0.0
				elif s.move_target == null:
					var ad = G.flat(point - s.pos).normalized()
					var sd2 = Vector3(-ad.z, 0, ad.x) * (1.0 if randf() < 0.5 else -1.0)
					go_to(s, s.pos - ad * 1.2 + sd2 * 1.2, 3.0)
		elif s.reload_t <= 0.0 and err < 0.12 and exposed_for_shot(s) and not s.gun_blocked:
			if s.burst > 0 and (_held(s, point) or (s.W["rocket"] and not s.is_player and s.has_meta("launcher") and tgt != null and tgt.vehicle == null)):
				# (no rockets at a man on foot: that's what the carbine is for)
				s.burst = 0
				s.nf_why = "held (no rocket at a man)" if not _held(s, point) else "held"
			elif s.burst > 0:
				if s.fire_cd > 0.0:
					s.nf_why = str(s.get_meta("cd_why", "")) if str(s.get_meta("cd_why", "")) != "" else "between shots (rate of fire)"
				if s.fire_cd <= 0.0:
					var dist = s.pos.distance_to(point)
					var dvec: Vector3 = point - s.muzzle
					var L = dvec.length()
					var dir = dvec / maxf(L, 0.01)
					# is the barrel clear? (no shooting into the wall you're hiding behind)
					var hit = G.ray(s.muzzle, s.muzzle + dir * L, G.L_WORLD)
					var clear = hit.is_empty() or (tgt == null and s.muzzle.distance_to(hit.position) > L * 0.8)
					# (his last few rounds went into the wall or the window frame right in front of him)
					if clear and int(s.get_meta("mw_n", 0)) >= 4 and G.sim_time - float(s.get_meta("mw_t", -99.0)) < 4.0:
						clear = false
					var ff = null
					# (not into fuel drums with his own men by them, nor at a man standing beside some: they go
					# up - logged, two men of ours killed 5-8 m from drums a carbine 47 m off set off)
					if clear and not s.is_player:
						var dfr = drum_friend(s, hit, point)
						if dfr != null:
							ff = dfr
					if clear and ff == null:
						# (looked along with the scatter his rounds will really have - the same sum as the shot's
						# own spread below, firing at where the enemy was included)
						var spr0 = W["spread"] * (0.3 if W["pellets"] > 1 else 1.0) + dist * 0.00025 + s.supp * 0.03 + (W["move_spread"] if s.vel.length() > 0.6 else 0.0) + extra + (0.02 if s.task == "charge" else 0.0) + (0.025 if s.morale < Morale.SHAKEN else 0.0) + 0.006 + (0.008 if Faction.militia(s.team) else 0.0)
						ff = friendly_in_line(s, s.muzzle, dir, L, -1.0, spr0)
						# (walking, it's his own wobble that puts the friend at risk: if standing still for the
						# shot would clear him, he stops for a moment and takes it - the same halt as below - rather
						# than walking on with his finger off the trigger. Without this, the wider look along a
						# walking man's scatter had men in the office holding fire on the move again.)
						if ff != null and not s.is_player and s.vel.length() > 0.6 and s.move_target != null and HALT_TO_FIRE and smart(s) \
								and not (s.task in ["charge", "flee", "rout", "retreat", "withdraw", "regroup", "board", "medic", "drag", "help_walk"]) and not s.broken \
								and G.sim_time > float(s.get_meta("halt_cd", 0.0)):
							var spr1 = spr0 - float(W["move_spread"])
							if friendly_in_line(s, s.muzzle, dir, L, -1.0, spr1) == null:
								s.set_meta("halt_t", G.sim_time + randf_range(0.8, 1.4))
								s.set_meta("halt_cd", G.sim_time + 3.0)
								s.nf_why = "stopping to fire clear of a friend"
								s.fire_cd = 0.15
								ff = null
								clear = false
					if not clear and s.nf_why == "stopping to fire clear of a friend":
						pass
					elif not clear:
						s.nf_why = "barrel blocked"
						s.block_t += 0.15
						s.fire_cd = 0.15
						s.set_meta("cd_why", "barrel blocked")
						s.force_peek = true
						if s.block_t > 1.0 and not s.in_cover and s.move_target == null:
							s.block_t = 0.0
							s.set_meta("mw_n", 0)
							_step_for_shot(s, point, dir)
						if s.block_t > 2.5 and s.in_cover:
							s.block_t = 0.0
							# (in cover with no cover point - a hole he dug, a wreck he ducked behind - there's
							# nothing to ban: the random battles found this one as a script error)
							if s.cover != null:
								s.cover.ban = G.sim_time + 10.0
							release_cover(s)
							s.decide_t = 0.0
					elif ff != null:
						s.nf_why = "friend in the line of fire"
						s.ff_t += 0.15
						s.fire_cd = 0.15
						s.set_meta("cd_why", "friend in the line of fire")
						if G.main.has_meta("ffwhy") and s.vis_run > 10.0 and randf() < 0.03 and ff is Node3D and ff.has_method("chest"):
							var fv: Vector3 = ff.chest() - s.muzzle
							var ft = fv.dot(dir)
							print("FFWHY %s %s, %s, task %s, moving %.1f, target %s %.0f m | friend %s, task %s, moving %.1f, %.1f m along (target at %.1f), %.2f m off the line, %s%s | wall between target and friend: %s | wall between shooter and friend: %s" % [
								BugBox.clock(G.sim_time), BugBox.who(s), s.wid, str(s.task), s.vel.length(), BugBox.who(tgt), L, BugBox.who(ff), str(ff.task), ff.vel.length(), ft, L,
								(fv - dir * ft).length(), "beyond the target" if ft > L else "short of the target", (", " + ff.state) if ff.state != "alive" else "",
								str(G.blocked(point, ff.chest())), str(G.blocked(s.muzzle, ff.chest()))] + " | friend's walk along the line %.1f, across it %.1f | shooter's walk along %.1f | shooter in cover %s ff_t %.1f move %s | friend in cover %s, fired %.1f s ago, lane_t %.1f" % [G.flat(ff.vel).dot(G.flat(dir).normalized()), (G.flat(ff.vel) - G.flat(dir).normalized() * G.flat(ff.vel).dot(G.flat(dir).normalized())).length(), G.flat(s.vel).dot(G.flat(dir).normalized()), str(s.in_cover), s.ff_t, str(s.move_target != null), str(ff.in_cover), G.sim_time - ff.fired_t, float(ff.get_meta("lane_t", 0.0)) - G.sim_time])
						# (on the move with one of his own a few metres ahead in the way: he drifts out to the side
						# of him as he goes, rather than walking along in his shadow with the shot blocked - in the
						# office battles, men on the move with a friend in front were the biggest share of those
						# who could see the enemy and hadn't fired in half a minute)
						if s.move_target != null and not s.is_player and ff is Node3D and ff.has_method("chest") and G.dist2d(ff.pos, s.pos) < 10.0:
							var sd0 = Vector3(-dir.z, 0, dir.x).normalized()
							s.set_meta("ff_side", sd0 * (-1.0 if sd0.dot(ff.pos - s.pos) > 0.0 else 1.0))
							s.set_meta("ff_side_t", G.sim_time + 1.2)
						# (and the man in the way clears the lane: he's told, and steps or drifts off the line, the
						# way away from it. Measured in the office against the dead, a friend in the line was two
						# thirds of the time spent by men who had had one of the dead in sight for ten seconds or
						# more without a shot - nearly always a man of his own a few metres in front, walking.)
						if not s.is_player and ff is Node3D and ff.has_method("chest") and not ff.is_player and ff.state == "alive" and G.dist2d(ff.pos, s.pos) < 16.0:
							var sdl = Vector3(-dir.z, 0, dir.x).normalized()
							ff.set_meta("lane_side", sdl * (1.0 if sdl.dot(ff.pos - s.pos) >= 0.0 else -1.0))
							ff.set_meta("lane_t", G.sim_time + 0.8)
						if s.ff_t > 1.2 and s.move_target == null and not s.in_cover and not s.is_player:
							s.ff_t = 0.0
							if not _step_past_friend(s, point, dir, ff):
								go_to(s, s.pos + Vector3(-dir.z, 0, dir.x) * (1.6 if randf() < 0.5 else -1.6), 3.0)
						elif s.ff_t > 3.0 and s.in_cover and s.move_target == null and not s.is_player:
							# (in cover with a friend in front of it for three seconds: a spot of his own, cover or no)
							s.ff_t = 0.0
							var cp0 = s.cover
							var sp = s.pos
							if _step_past_friend(s, point, dir, ff):
								if cp0 != null:
									cp0.ban = G.sim_time + 10.0
								release_cover(s)
								go_to(s, s.move_target if s.move_target != null else sp, 3.0)
					else:
						s.block_t = maxf(0.0, s.block_t - 0.1)
						s.ff_t = maxf(0.0, s.ff_t - 0.1)
						s.nf_why = "fired"
						s.set_meta("cd_why", "")
						var moving = s.vel.length() > 0.6
						# A man on the move with an enemy in plain view and in range stops for a moment to
						# shoot properly instead of firing as he walks (more than half the AI's shots were
						# fired walking, at several times the spread). Not when he's charging, running for
						# it, falling back or told to move by the player.
						if HALT_TO_FIRE and moving and smart(s) and not s.is_player and tgt != null and s.vis_t == tgt and dist < float(W["range"][1]) * 0.8 \
								and not (s.task in ["charge", "flee", "rout", "retreat", "withdraw", "regroup", "board", "medic", "drag", "help_walk"]) and not s.broken \
								and not _falling_back(s) and not (s.order != null and s.order is Dictionary and str(s.order.get("mode", "")) in ["move", "charge"] and not G.ai_runs(s.team)) \
								and G.sim_time > float(s.get_meta("halt_cd", 0.0)):
							s.set_meta("halt_t", G.sim_time + randf_range(1.2, 2.0))
							s.set_meta("halt_cd", G.sim_time + 5.0)
						if moving and s.team < Stats.teams.size():
							Stats.teams[s.team]["shots_moving"] = int(Stats.teams[s.team].get("shots_moving", 0)) + 1
						var spread = W["spread"] * (0.3 if W["pellets"] > 1 else 1.0) + dist * 0.00025 + s.supp * 0.03 + (W["move_spread"] if moving else 0.0) - (0.003 if (s.crouch > 0.5 or s.prone) else 0.0) + extra + (0.02 if s.task == "charge" else 0.0) + (0.025 if s.morale < Morale.SHAKEN else 0.0)
						if s.cls == "sniper" and s.partner != null and is_instance_valid(s.partner) and s.partner.state == "alive" and G.dist2d(s.partner.pos, s.pos) < 10.0:
							spread *= 0.55
						spread *= 1.0 - 0.12 * s.vet
						if G.sim_time - s.get_meta("cp_aura_t", -9.0) < 3.0:
							spread *= 0.85      # an officer on the radio close by
						spread += 0.006       # nobody's a perfect shot under fire
						if Faction.militia(s.team):
							spread += 0.008   # irregulars: less training, worn-out rifles
						# A rocket is fired steady or not at all: the friend check looks along the line and a
						# few degrees either side of it, and one fired on the move at five times the spread
						# clipped a crate 10 m out beside the line, with two of his own men standing by it.
						if W["rocket"]:
							spread = minf(spread, 0.028)
						# (the point he aimed at and looked round for his own men: a rifle grenade is lobbed onto it)
						s.set_meta("aim_pt", point)
						s.set_meta("aim_pt_t", G.sim_time)
						if shot_log != null:
							shot_log.append([s.team, str(W["id"]), dist, tgt != null and s.vis_t == tgt, fire_mode if fire_mode != "" else ("aimed" if tgt != null or veh_t != null else "area"), s.cls])
						Combat.fire_weapon(s, s.muzzle, dir, spread)
						if tgt == null and veh_t == null and s.task == "raze" and s.has_meta("raze_st") and not W["rocket"]:
							Build.raze_damage(s.get_meta("raze_st"), W["dmg"] * 0.5 * W["pellets"])
						s.burst -= 1
						s.mag -= 1
						s.fire_cd = W["rof"]
						if s.mag <= 0:
							s.burst = 0
							if s.start_reload():
								if s.vis_t != null or G.sim_time - s.seen_t < 3.0:
									Voice.say(s, "reload")
							else:
								G.fx.callout(s, "I'm out!")
								s.decide_t = 0.0
			elif s.fire_cd > 0.0:
				s.nf_why = str(s.get_meta("cd_why", "")) if str(s.get_meta("cd_why", "")) != "" else "between shots (rate of fire)"
			elif s.fire_cd <= 0.0:
				s.burst_cd -= G.DT
				s.nf_why = "between bursts (%s)" % ("far past his range" if W["id"] != "sniper" and s.pos.distance_to(point) > W["range"][1] * 1.4 else "pause")
				if s.burst_cd <= 0.0:
					s.nf_why = "between bursts (chose none)"
					var far = W["id"] != "sniper" and s.pos.distance_to(point) > W["range"][1] * 1.4
					# (far past what the gun can do there's no shot at all: a flamethrower, a shotgun, a pistol
					# or a sub-machine gun past its range, anything at more than twice it. A battle on the
					# valley had flamers and pistols firing at men 150-250 m off.)
					var hopeless = W["id"] != "sniper" and (s.pos.distance_to(point) > W["range"][1] * 2.2 or (far and (W["id"] in ["flamer", "shotgun", "pistol", "smg", "silenced"] or W.get("flame", false))))
					if W["rocket"] and tgt == null and veh_t == null and s.task != "raze":
						s.burst = 0
					elif hopeless and not s.is_player:
						s.burst = 0
						s.nf_why = "between bursts (out of range)"
					elif far:
						s.burst = randi_range(1, 3) if randf() < 0.35 else 0
					else:
						s.burst = randi_range(W["burst"][0], W["burst"][1])
					# (nothing in the magazine: no burst, a reload. A gun picked up with its magazine empty and the
					# rounds in the dead man's pouches fired a shot it hadn't got, and read -1)
					if s.mag <= 0:
						s.burst = 0
						s.start_reload()
					# running low: short, aimed bursts and no shooting at shadows
					var af = s.ammo_frac()
					if af < 0.35:
						s.burst = mini(s.burst, maxi(1, W["burst"][0]))
						if tgt == null:
							s.burst = 0
					elif af < 0.6 and tgt == null and randf() < 0.5 and s.task != "raze" and fire_mode != "base":
						s.burst = 0
					s.burst_cd = (randf_range(0.35, 1.1) if W["auto"] else randf_range(0.2, 0.6)) * (1.0 + s.supp) * (3.0 if far else 1.0)
					# (a base of fire: a machine gun keeps up long bursts; a spot he's only guessing at gets a
					# round or two every couple of seconds, not his whole magazine)
					if fire_mode == "base" and W["id"] in ["lmg", "mg", "hmg"] and not far:
						s.burst = W["burst"][1] * 2
						s.burst_cd *= 0.6
					elif fire_mode == "base":
						s.burst = mini(s.burst, 2)
						s.burst_cd *= 1.6
					elif fire_mode == "spot":
						s.burst = mini(s.burst, 2 if W["auto"] else 1)
						s.burst_cd *= 2.4
	else:
		if s.nf_why in ["", "-", "fired", "turning to aim", "reloading", "not exposed (in cover)", "barrel blocked", "friend in the line of fire", "gun in the wall", "between bursts (chose none)"] or s.nf_why.begins_with("held"):
			s.nf_why = "no target in sight" if tgt == null else "no aim point"
		s.burst = 0
		s.want_peek = false
		s.force_peek = false
		var yaw = s.aim_yaw
		if s.in_cover and s.cover != null:
			var cp = s.cover
			var ty = atan2(s.threat.x - s.pos.x, s.threat.z - s.pos.z)
			if cp.type == "wall" and cp.side != 0.0:
				var ld = wall_lean_dir(cp)
				yaw = atan2(ld.x * 0.5 + sin(ty) * 0.5, ld.z * 0.5 + cos(ty) * 0.5)
				s.ready_ = true
			elif cp.type == "wall":
				yaw = atan2(cp.n.x, cp.n.z)
				s.ready_ = false
			elif cp.type == "corner":
				yaw = atan2(cp.t.x * 0.6 + sin(ty) * 0.4, cp.t.z * 0.6 + cos(ty) * 0.4)
				s.ready_ = true
			else:
				yaw = ty
				s.ready_ = true
		elif s.want.length_squared() > 0.1:
			yaw = atan2(s.want.x, s.want.z)
			s.ready_ = G.sim_time - s.seen_t < 6.0 and s.want.length_squared() < 16.0
		elif s.task == "medic":
			s.ready_ = false
		elif s.has_threat:
			yaw = atan2(s.threat.x - s.pos.x, s.threat.z - s.pos.z)
			s.ready_ = G.sim_time - s.seen_t < 12.0
		else:
			s.ready_ = false        # nothing about: rifle down, at ease
		s.aim_yaw = G.turn_to(s.aim_yaw, yaw, 3.5 * G.DT)
		s.aim_pitch *= 0.95
		if s.mag < W["mag"] * 0.5 and s.vis_t == null:
			s.start_reload()

static var crawl_saved = 0       # ticks on which a pinned man ran for it where he would have crawled
static var crawl_old = false     # (for measuring only: pinned men crawl as they used to)

static func stance(s) -> void:
	_stance(s)
	# rounds going into the wall right in front of him: his eyes see over it, his muzzle is below it (a
	# man kneeling behind sandbags built where there was no cover before - seven men in one spot in the
	# factory, fifteen rounds each into the bags in ten seconds): up on his feet to fire over it
	if G.sim_time < float(s.get_meta("stand_up_t", 0.0)) and s.vault == null and s.dragging == null and s.task != "crawl_med":
		s.prone_t = false
		s.kneel = false
		s.crouch_t = 0.0

static func _stance(s) -> void:
	s.lean_t = 0.0
	# a grenade just thrown: heads down until it's gone off
	if G.sim_time < s.get_meta("duck_after_t", 0.0):
		s.crouch_t = 1.0
		s.prone_t = false
		return
	if s.dragging != null:
		s.crouch_t = 0.5
		s.prone_t = false
		return
	if s.task == "medic" and s.patient != null and is_instance_valid(s.patient) and G.dist2d(s.patient.pos, s.pos) < 1.3:
		s.crouch_t = 1.0
		s.prone_t = false
		return
	# working round the side of a pinned enemy: bent double as he gets close, and on his belly for the
	# last stretch if rounds are coming his way
	if s.task == "flank_move" and s.has_meta("flank_p"):
		var fd = G.dist2d(s.pos, s.get_meta("flank_p"))
		if fd < 20.0 and s.supp > 0.3:
			s.prone_t = true
			s.crouch_t = 0.0
			return
		if fd < 35.0:
			s.prone_t = false
			s.crouch_t = 1.0
			return
	# badly hurt and under fire: crawls the whole way to the medic or cover
	if s.task == "crawl_med":
		var md = (s.get_meta("crawl_med") if s.has_meta("crawl_med") else null)
		if s.hp >= 45.0 or md == null or not is_instance_valid(md) or md.state != "alive" or G.dist2d(md.pos, s.pos) < 2.0:
			s.task = null
			s.remove_meta("crawl_med")
		else:
			s.prone_t = s.supp > 0.25 or G.sim_time - s.seen_t < 4.0
			return
	if s.want.length_squared() > 0.1 and not s.in_cover:
		s.prone_t = false
	# in a shell hole: lie in it, below the rim
	if s.in_cover and s.cover != null and s.cover.has_meta("crater") and s.want.length_squared() < 0.1:
		s.prone_t = true
		s.crouch_t = 0.0
		return
	# a medic going in under fire crawls the last stretch to the man he's after
	if s.task == "medic" and s.patient != null and is_instance_valid(s.patient) and s.dragging == null and s.has_seen and G.sim_time - s.seen_t < 6.0:
		var dp = G.dist2d(s.patient.pos, s.pos)
		if dp > 1.3 and dp < (9.0 if crawl_old else 4.0):
			s.prone_t = true
	# a machine gunner out in the open with a target goes down behind the gun and gets the bipod on the ground
	# (not against the dead: they only bite, and a man lying down is a man caught)
	if (s.wid == "lmg" or s.wid == "atrifle") and s.vis_t != null and not s.in_cover and s.want.length_squared() < 0.1 and s.vault == null and s.dragging == null and not ClassAI.busy(s) and G.mode != "horde":
		s.prone_t = true
	# Pinned down in the open with nowhere to go: flat on the ground. A man who has somewhere to go runs
	# for it. (He used to crawl there: slow, in the open the whole way, and shot on his belly. Men were
	# crawling across half a field after two rounds had gone past.)
	if s.supp > 1.1 and not s.in_cover and s.task != "flank_move" and s.task != "medic" and s.dragging == null and s.vault == null and not s.zombie and not ClassAI.busy(s) and G.mode != "horde":
		if crawl_old or (s.want.length_squared() < 0.1 and s.move_target == null):
			s.prone_t = true
		else:
			s.prone_t = false
			s.crouch_t = maxf(s.crouch_t, 0.5)       # (head down as he goes)
			crawl_saved += 1
	if s.in_cover and s.cover != null:
		var cp = s.cover
		var peek_now = s.want_peek and (s.peek_vis or s.force_peek)
		s.peek_hold -= G.DT
		if peek_now != s.peek_on and s.peek_hold <= 0.0:
			s.peek_on = peek_now
			s.peek_hold = (1.1 if peek_now else 0.7) * (2.0 if cp.upper else 1.0)
		var peek = s.peek_on
		if cp.type == "low" and cp.upper:
			# at a window or parapet upstairs: a steady kneel, rising a little to fire, never bobbing up and down
			s.prone_t = false
			s.crouch_t = 0.35 if peek else 0.7
		elif cp.type == "low":
			# only as high as it takes to see over the top: eyes just clear of the wall to fire, and below it
			# (flat on the ground if the wall is a low one) while the rounds are coming in
			# (no wall of the map behind it: a vehicle, or a bank: tall enough to hide behind crouching)
			var h = 1.6
			if cp.col != null:
				h = clampf(cp.col.hi.y - cp.col.gy, 0.4, 2.0)
			elif cp.has_meta("crater"):
				h = 0.6
			if peek:
				s.prone_t = false
				# (eyes a hand's breadth over the top, so the barrel clears it too)
				s.crouch_t = clampf((1.53 - h - 0.15) / 0.42, 0.0, 1.0)
			else:
				s.crouch_t = 1.0
				s.prone_t = h < 1.2 and (s.supp > 0.6 or s.reload_t > 0.0)
		elif cp.type == "corner" or (cp.type == "wall" and cp.side != 0.0):
			var ldir: Vector3 = cp.t if cp.type == "corner" else wall_lean_dir(cp)
			s.crouch_t = 0.45 if cp.type == "corner" else 0.3
			if peek:
				var rv = Vector3(-cos(s.body_yaw), 0, sin(s.body_yaw))
				s.lean_t = 1.0 if ldir.dot(rv) >= 0.0 else -1.0
				s.crouch_t = 0.1
				var stp = 0.5 if s.force_peek else 0.3
				if cp.type == "wall":
					stp = absf(cp.side) - 0.45
				s.want = G.flat(cp.p + ldir * stp - s.pos) * 3.0
			else:
				var back = G.flat(cp.p - s.pos)
				if back.length_squared() > 0.01:
					s.want = back * 3.0
		else:
			s.crouch_t = 1.0
		return
	var dark_creep = (G.main.is_night() or s.has_meta("scout")) and s.vis_t == null and s.task != "charge" and s.task != "flee"
	# only take a knee when there's been something to take a knee for: otherwise stand easy
	var alert = G.sim_time - s.seen_t < 25.0 or s.supp > 0.3
	if s.want.length_squared() > 0.1:
		s.kneel = false
		s.crouch_t = 0.3 if s.supp > 0.8 else (0.35 if dark_creep else 0.0)
	else:
		s.crouch_t = 0.85 if ((s.kneel and alert) or dark_creep) else 0.0

# ---------------------------------------------------------------- ammunition
# nearest place to restock: a friendly ammo crate, or a fallen soldier's pouches close by
static func find_ammo(s):
	var best = null
	var bd = 1e9
	for a in G.world.ammo_points:
		if (a["team"] >= 0 and a["team"] != s.team) or a.get("stock", 1.0) <= 0.0:
			continue
		var d = G.dist2d(a["p"], s.pos)
		if d < bd and d < 140.0:
			bd = d
			best = a
	bd *= 1.3      # a long walk to a crate is worth less than a body close by
	for o in G.soldiers:
		if o.state == "dead" and not o.zombie and o.reserve > 0 and o != s:
			var d2 = G.dist2d(o.pos, s.pos)
			if d2 < 45.0 and d2 < bd:
				bd = d2
				best = o
	return best

# an ammo box set down near the squad becomes a small resupply point
static func drop_crate(s) -> void:
	s.set_crate(false)
	var p = s.pos + Vector3(sin(s.body_yaw), 0, cos(s.body_yaw)) * 0.8
	p.y = G.world.ground_y(p.x, p.z)
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.6, 0.35, 0.4)
	mi.mesh = bm
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.33, 0.2)
	mi.material_override = m
	G.world.geo_root.add_child(mi)
	mi.position = p + Vector3(0, 0.17, 0)
	var ap = {"p": p, "team": s.team, "stock": 40.0, "box": true, "node": mi}
	G.world.ammo_points.append(ap)

# a rifleman runs back for an ammo box when his squad is running dry
static func ammo_run(s) -> bool:
	if s.crate or s.cls != "rifleman" or s.vis_t != null or s.squad == null or Morale.is_leader(s):
		return false
	var q = s.squad
	var low = 0
	for m in q["members"]:
		if is_instance_valid(m) and m.state == "alive" and m.ammo_frac() < 0.35:
			low += 1
	if low < 2 or q.get("ammo_run_t", -99.0) > G.sim_time:
		return false
	var best = null
	var bd = 110.0
	for a in G.world.ammo_points:
		if a["team"] == s.team and not a.get("box", false) and a.get("stock", 50.0) > 15.0:
			var d = G.dist2d(a["p"], s.pos)
			if d < bd and d > 15.0:
				bd = d
				best = a
	if best == null:
		return false
	q["ammo_run_t"] = G.sim_time + 60.0
	release_cover(s)
	s.task = "fetch"
	s.supply_target = best
	go_to(s, best["p"], 5.2)
	G.fx.callout(s, ["I'll get us more ammo!", "Running for ammo!"])
	return true

static func fetch_tick(s) -> void:
	if s.task != "fetch":
		return
	var a = s.supply_target
	if s.crate:
		var L = Squad.leader_of(s.squad) if s.squad != null else null
		var goal: Vector3 = L.pos if L != null and is_instance_valid(L) and L != s else s.pos
		if G.dist2d(goal, s.pos) < 3.0:
			drop_crate(s)
			s.task = null
			s.decide_t = 0.0
			G.fx.callout(s, ["Ammo here!", "Grab a mag!"])
		elif s.move_target == null or s.move_target.distance_to(goal) > 3.0:
			go_to(s, goal, 4.2)
		return
	if a == null or not (a is Dictionary) or not G.world.ammo_points.has(a):
		s.task = null
		return
	if G.dist2d(a["p"], s.pos) < 2.4:
		if a.has("stock"):
			a["stock"] -= 15.0
		s.set_crate(true)
		s.supply_target = null
	elif s.move_target == null:
		go_to(s, a["p"], 5.2)

# a man running dry shouts for a mag, and the nearest mate with plenty and the same gun tosses him one
static func pass_ammo(s) -> void:
	if s.state != "alive" or s.vehicle != null or s.zombie or s.is_player or s.reserve > 0 or s.W["rocket"] or s.W["flame"]:
		return
	if G.sim_time < s.get_meta("mag_ask_t", -99.0):
		return
	s.set_meta("mag_ask_t", G.sim_time + 12.0)
	var best = null
	var bd = 9.0
	for o in G.soldiers:
		if o == s or o.team != s.team or o.state != "alive" or o.vehicle != null or o.zombie or o.wid != s.wid:
			continue
		if o.reserve < o.W["mag"] * 2:
			continue
		var d = G.dist2d(o.pos, s.pos)
		if d < bd:
			bd = d
			best = o
	G.fx.callout(s, ["Mag! Anyone got a mag?", "I'm dry, throw me one!", "Need ammo here!"])
	if best == null:
		return
	var n = mini(best.W["mag"] * 2, best.reserve - best.W["mag"])
	best.reserve -= n
	s.reserve += n
	G.fx.callout(best, ["Catch!", "Here, two mags!", "Heads up!"])
	G.fx.toss_mag(best.chest(), s.chest())

# standing at a crate (or over a body) restocks you
static func supply_tick(s, dt: float) -> void:
	if s.state != "alive":
		return
	if s.ammo_frac() >= 0.999 and s.grenades >= 1:
		s.resupply_t = 0.0
		return
	var near = null
	for a in G.world.ammo_points:
		if (a["team"] < 0 or a["team"] == s.team) and G.dist2d(a["p"], s.pos) < 2.6 and a.get("stock", 1.0) > 0.0:
			near = a
			break
	if near != null:
		# down on one knee at the crate, hands in it and back to the pouches
		if not s.is_player:
			s.crouch_t = 0.85
			s.want = Vector3.ZERO
			Medical.work_hands(s, near["p"] + Vector3(0, 0.35, 0), "rummage")
		s.resupply_t += dt
		if s.resupply_t >= 1.0:
			s.resupply_t = 0.0
			s.resupply()
			if near.has("stock"):
				near["stock"] -= 6.0
				if near.get("box", false) and near["stock"] <= 0.0:
					if is_instance_valid(near.get("node")):
						near["node"].queue_free()
					G.world.ammo_points.erase(near)
			if s.is_player:
				G.ui.message("Resupplied")
			elif s.task == "resupply":
				s.task = null
				s.supply_target = null
				s.decide_t = 0.0
				G.fx.callout(s, ["Got ammo!", "Restocked!"])
		return
	s.resupply_t = 0.0
	if s.task == "resupply" and typeof(s.supply_target) == TYPE_OBJECT and is_instance_valid(s.supply_target) and G.dist2d(s.supply_target.pos, s.pos) < 1.8:
		# kneel over him and go through his kit before taking anything
		var body_p: Vector3 = s.supply_target.parts[1].global_position if not s.supply_target.parts.is_empty() else s.supply_target.pos
		s.crouch_t = 0.9
		s.want = Vector3.ZERO
		AI.stop_move(s)
		Medical.work_hands(s, body_p, "rummage")
		var rt = s.get_meta("rummage_t", 0.0) + dt
		s.set_meta("rummage_t", rt)
		if rt < 1.6:
			return
		s.remove_meta("rummage_t")
		scavenge(s, s.supply_target)
		s.task = null
		s.supply_target = null
		s.decide_t = 0.0

static func scavenge(s, body) -> void:
	if body.zombie:
		return          # (the dead carry nothing worth having)
	# out of rounds for my own gun: pick up his instead (a rocket launcher first, if there's armour about)
	var his_left = body.reserve + body.mag
	var armour_near = G.vehicles.any(func(v): return v.team != s.team and not v.dead and (v.spec["tracked"] or v.kind in ["armoredcar", "halftrack", "technical"]) and G.dist2d(v.pos, s.pos) < 120.0)
	var dry = AmmoShare.gun_dry(s) or (s.reserve <= 0 and s.mag < s.W["mag"] * 0.3)
	var on_pistol = s.primary != null and s.wid in ["pistol", "silenced"]
	# (his own kind of gun, with the pistol out: the rifle comes back off his shoulder and takes the dead man's rounds)
	if on_pistol and dry and body.wid == s.primary[0] and his_left > 0:
		s.from_sidearm()
		s.reserve = mini(s.reserve + his_left, s.W["mag"] * s.W["mags"])
		body.reserve = 0
		body.mag = 0
		if not s.is_player:
			AmmoShare.events["own_gun" if body.team == s.team else "enemy_gun"] = int(AmmoShare.events.get("own_gun" if body.team == s.team else "enemy_gun", 0)) + 1
			G.fx.callout(s, ["Got his rounds, back on the rifle!", "Loaded up!"])
		return
	var want_rocket = body.W["rocket"] and not s.W["rocket"] and armour_near and s.cls in ["rifleman", "assault", "engineer", "officer"]
	# (a pistol or a shotgun for a rifle, in a fight at rifle range)
	var want_long = short_gun(s) and float(body.W["range"][1]) >= 60.0 and not body.W["rocket"] and not body.W["flame"] and not body.W.get("gl", false)
	if body.wid != s.wid and his_left > 0 and body.gun_body != null and is_instance_valid(body.gun_body) and (dry or want_rocket or want_long) and not s.zombie:
		var keep_r = body.reserve
		var keep_m = body.mag
		if on_pistol:
			# the empty rifle is dropped: he's taking this one instead
			s.primary = null
			s._sling("")
		# (a gun off the enemy looks like theirs, and is a little slower in his hands to reload)
		if body.team != s.team:
			s.set_meta("gun_team", [body.wid, body.team])
		else:
			s.remove_meta("gun_team")
		s.set_weapon(body.wid)
		s.reserve = mini(keep_r, s.W["mag"] * s.W["mags"])
		s.mag = mini(keep_m, s.W["mag"])
		if s.mag <= 0 and s.reserve > 0:
			s.start_reload()
		body.reserve = 0
		body.mag = 0
		body.gun_body.queue_free()
		body.gun_body = null
		if s.is_player:
			G.ui.message("Picked up %s's %s" % [body.sname, s.W["name"].to_lower()])
		else:
			G.fx.callout(s, G.pick(["Taking his rocket!", "Got a launcher!"]) if s.W["rocket"] else (G.pick(["I'm out, taking his gun!", "Picked up his weapon!"]) if body.team == s.team else G.pick(["Got one of theirs!", "Their rifle'll do!", "Using their gun!"])))
			AmmoShare.events["own_gun" if body.team == s.team else "enemy_gun"] = int(AmmoShare.events.get("own_gun" if body.team == s.team else "enemy_gun", 0)) + 1
		return
	# a fallen soldier's rounds only fit if it's the same kind of gun; otherwise take a couple of generic mags
	var got = body.reserve if body.wid == s.wid else mini(body.reserve, s.W["mag"] * 2)
	s.reserve = mini(s.reserve + got, s.W["mag"] * s.W["mags"])
	body.reserve = 0
	if body.grenades > 0:
		s.grenades += 1
		body.grenades -= 1
	if s.is_player:
		G.ui.message("Picked up ammo from %s" % body.sname)
	else:
		G.fx.callout(s, "Took his ammo.")

# carrying only a short-range gun as his main weapon (a pistol or a shotgun: not the sidearm he's
# drawn because his rifle is empty, and not an SMG, which is the assault men's chosen tool)
static func short_gun(s) -> bool:
	if s.zombie or not s.W.has("range"):
		return false
	if s.wid in ["pistol", "silenced"] and s.primary != null:
		return false
	return s.wid in ["pistol", "silenced", "shotgun"]

# would this shot (or its spread, or a rocket's blast) endanger a friend?
# ---------------------------------------------------------------- base of fire, and fire at a remembered spot
# set by Squad._suppress while part of the squad flanks: {"p", "side", "until"}
static func base_fire_point(s):
	if not s.has_meta("base_fire") or s.broken or s.is_player:
		return null
	var bf: Dictionary = s.get_meta("base_fire")
	if G.sim_time > float(bf["until"]) or s.task in ["medic", "flank_move", "flee", "rout", "retreat", "drag", "help_walk", "board"] \
			or Vector2(s.vel.x, s.vel.z).length() > 1.4 or s.ammo_frac() < 0.3 or s.W["rocket"] or s.W["gl"]:
		return null
	var p: Vector3 = bf["p"]
	if G.dist2d(p, s.pos) > float(s.W["range"][1]) * 1.4:
		return null
	var half = 5.0 if s.W["auto"] else 2.0
	return p + (bf["side"] as Vector3) * sin(G.sim_time * 0.5 + float(s.get_instance_id() % 7)) * half + Vector3(0, 0.9, 0)

# fired on from a spot he can't see into, or the man he was shooting at went to ground: for a few seconds he
# keeps rounds going into that spot (and calls it out, so the men round him do the same)
static func spot_fire_point(s, W):
	if s.broken or s.is_player or G.mode == "horde" or W["rocket"] or W["gl"] or W["id"] in ["sniper", "flame"] \
			or s.task in ["medic", "flank_move", "flee", "rout", "retreat", "drag", "help_walk", "board", "clear"] \
			or Vector2(s.vel.x, s.vel.z).length() > 1.4 or s.ammo_frac() < 0.4:
		return null
	var p = null
	if s.has_meta("fire_from") and G.sim_time - float(s.get_meta("fire_from_t", -99.0)) < 8.0:
		p = s.get_meta("fire_from")
	elif s.has_seen and G.sim_time - s.seen_t < 5.0 and G.sim_time - s.seen_t > 0.6:
		p = s.last_seen
	if p == null or G.dist2d(p, s.pos) > float(W["range"][1]) * 1.2 or G.dist2d(p, s.pos) < 4.0:
		return null
	var aim: Vector3 = p + Vector3(0, 0.9, 0)
	# (into the cover the enemy is behind, yes; into the wall right in front of his own face, no)
	var h = G.ray(s.head_pos(), aim, G.L_WORLD, s.rids)
	if not h.is_empty() and s.head_pos().distance_to(h.position) < s.head_pos().distance_to(aim) * 0.7:
		return null
	if G.sim_time - float(s.get_meta("spot_said_t", -99.0)) > 14.0:
		s.set_meta("spot_said_t", G.sim_time)
		_call_spot(s, p)
	return aim

static func _call_spot(s, p: Vector3) -> void:
	var where = "over there"
	if Doors.building_at(p) >= 0:
		where = G.pick(["that house", "the window", "the building"])
	elif not G.world.cover_near(p, 3.0).is_empty():
		where = G.pick(["that cover", "behind that wall", "that hedge"])
	if randf() < 0.6:
		# ("he's" wants the little word in front: he's IN that house, BEHIND that cover)
		var at = where
		if where in ["that house", "the window", "the building"]:
			at = "in that house"
		elif where in ["that cover", "that hedge"]:
			at = "behind that cover"
		G.fx.callout(s, ["Fire from %s!" % where, "Contact, %s!" % where, "He's %s, keep firing!" % at, "Keep their heads down, %s!" % where])
	# the men round him who have nothing in their sights put rounds there too
	if s.squad != null:
		for m in s.squad["members"]:
			if m != s and is_instance_valid(m) and m.state == "alive" and not m.is_player and m.vis_t == null and G.dist2d(m.pos, s.pos) < 30.0:
				m.set_meta("fire_from", p + Vector3(randf_range(-2.0, 2.0), 0, randf_range(-2.0, 2.0)))
				m.set_meta("fire_from_t", G.sim_time)
				m.set_meta("spot_said_t", G.sim_time)

# one of his own close to fuel drums his rounds would set off: the drum his line runs into, or drums within 2.5 m
# of the man he's aiming at (his misses hit them)
static func drum_friend(s, hit: Dictionary, point: Vector3):
	var cand = []
	if not hit.is_empty() and hit.collider.has_meta("col"):
		var c = hit.collider.get_meta("col")
		if c != null and c.alive and c.has_meta("boom"):
			cand.append((c.lo + c.hi) * 0.5)
	for c in G.world.drums:
		if c.alive and G.dist2d((c.lo + c.hi) * 0.5, point) < 2.5:
			cand.append((c.lo + c.hi) * 0.5)
	if cand.is_empty():
		return null
	for o in G.soldiers:
		if o == s or o.team != s.team or o.state == "dead" or o.zombie:
			continue
		for dp in cand:
			if o.chest().distance_to(dp) < 7.0:
				return o
	return null

static func friendly_in_line(s, from: Vector3, dir: Vector3, L: float, burst_over: float = -1.0, spr: float = -1.0):
	# (how far his rounds will really scatter: a man firing as he walks, or shaken, puts them several degrees
	# off the line - in a logged run of the test battles most rounds that hit a man of his own had strayed
	# 3-7 degrees, from men firing on the move, into men walking 1-3 m to the side of the line, outside the
	# lane the check looked along)
	if spr < 0.0:
		var Ws = s.W
		spr = float(Ws.get("spread", 0.01)) + s.supp * 0.03 + 0.006
		if s.vehicle != null and is_instance_valid(s.vehicle):
			spr = float(G.WEAPONS["hmg"]["spread"]) + (0.008 if absf(s.vehicle.speed) > 1.0 else 0.0)
		elif s.vel.length() > 0.6:
			spr += float(Ws.get("move_spread", 0.0))
		if s.task == "charge":
			spr += 0.02
		if s.morale < Morale.SHAKEN:
			spr += 0.025
	# nobody fires at one of the dead that has hold of a man: the man is in the shot
	if s.target != null and is_instance_valid(s.target) and s.target.zombie and s.target.zhold != null and is_instance_valid(s.target.zhold) and not s.is_player:
		return s.target.zhold
	var rocket = s.W["rocket"]
	# (a launched grenade bursts too: six of seven men killed by their own side in one battle against the
	# dead were killed by blasts, four of them from the grenade launcher, which only ever looked along
	# the line of the shot and never at who was standing where it would land)
	# (a blast reaches seven metres for each unit of its power, and a rocket's is 1.25: 8.75 m, with a
	# little more for the men moving while it flies)
	var burst_r = (12.0 if G.mode == "horde" else 9.5) if rocket else (8.0 if s.W["gl"] else 0.0)
	# (a vehicle's gun fired by its crew: the shell's blast, not the gunner's own rifle - the tank and gun
	# crews' shells were killing their own men round the target, the gunner's rifle having no blast at all)
	if burst_over >= 0.0:
		burst_r = burst_over
	# (a flamethrower's fan is far wider than a bullet's path and reaches 17 m whatever he's aiming at)
	var flame: bool = s.W["flame"]
	var end = from + dir * L
	# (a rocket or a shell goes off at the first thing it hits: the wall or the corner in front of the
	# target, with the men who were waiting beside it - so the blast is looked for there too)
	var burst_at = end
	var early = []
	if burst_r > 0.0 and s.W["gl"] and burst_over < 0.0:
		# (a rifle grenade is lobbed: where its arc really comes down, not the straight line - two men
		# killed together 27 m out by one fired over them)
		burst_at = Combat.gl_impact(s, from, end)
		var af = Combat.arc_friend(s, from, end)
		if af != null:
			return af
		# (and where it comes down if it misses the man it's fired at: it flies on over him. One fired at a
		# man 11 m off went on and burst 33 m out beside an officer of his own.)
		early.append(Combat.gl_impact(s, from, end, false))
		# (and the first few metres a little either side of it: the launcher scatters, and one fired past a
		# wall corner 3 m away went off on it, a man of his own 2 m from it)
		var gsd = Vector3(-dir.z, 0, dir.x).normalized()
		var gup = Vector3.UP
		for gdv in [gsd, -gsd, gup, -gup]:
			var gd2: Vector3 = (dir + gdv * 0.09).normalized()
			var gh = G.ray(from, from + gd2 * 9.0, G.L_WORLD, s.rids)
			if not gh.is_empty():
				early.append(gh.position)
	elif burst_r > 0.0:
		var bh = G.ray(from, end, G.L_WORLD)
		if not bh.is_empty():
			burst_at = bh.position
	# (and a shell or a rocket goes off on the first man it strikes: an enemy standing in its path short
	# of the target, with our own men fighting round him - an anti-tank gun's shells killed two men 3 and
	# 6 m from where they burst, 17 m out, short of what it was aiming at)
	if burst_r > 0.0 and not s.W["gl"]:
		for e in G.soldiers:
			if e.team == s.team or e.state == "dead":
				continue
			var ve = e.chest() - from
			var te = ve.dot(dir)
			if te > 2.0 and te < L - 1.5 and (ve - dir * te).length() < 0.9:
				early.append(e.chest())
	# (a rocket doesn't go exactly where it's pointed - the launcher's spread, his nerves, a step as he
	# fires - and one that strays clips the corner or the wall beside the line and goes off there: of the
	# men killed by their own side in two full runs of the test battles, rockets killed the most, usually
	# 2-5 m from where they burst. So the walls a slightly stray rocket would hit count as well.)
	if rocket and burst_over < 0.0:
		var sd = Vector3(-dir.z, 0, dir.x).normalized()
		var upv = dir.cross(sd).normalized()
		for dv in [sd, -sd, upv, -upv]:
			var d2: Vector3 = (dir + dv * 0.05).normalized()
			var h2 = G.ray(from, from + d2 * L, G.L_WORLD)
			if not h2.is_empty():
				early.append(h2.position)
	# (and where a rocket that misses goes off: it doesn't stop at the man it was fired at but flies on,
	# dropping, into whatever is behind him. In a logged run three fausts aimed 22-37 m out went on
	# 9-21 m past and burst on the ground or a wall 5 m from men of his own further along.)
	if rocket and burst_over < 0.0:
		var faust = s.wid == "pfaust"
		var rsp = 34.0 if faust else 48.0
		var rg = absf(G.GRAV) * (0.35 if faust else 0.15)
		# (flown from the muzzle the way launch_rocket flies it: held a little high for the drop to the
		# aim point, then on past it, falling)
		var lift = 0.5 * rg * pow(L / rsp, 2.0)
		var steps = int(ceil((L + 60.0) / rsp / 0.1))
		# (and once more a little low, as one that scatters downward flies: a long flat shot over rising
		# ground came down 17-20 m short of the aim, by two men of his own 6-8 m from where it burst)
		for low in [0.0, 0.03]:
			var rv: Vector3 = ((dir * L + Vector3.UP * lift).normalized() - Vector3.UP * low).normalized() * rsp
			var rp: Vector3 = from
			for k in range(steps):
				var rq = rp + rv * 0.1
				rv.y -= rg * 0.1
				var hm = G.ray(rp, rq, G.L_WORLD | G.L_VEH, s.rids)
				if not hm.is_empty():
					early.append(hm.position)
					break
				rp = rq
	# (and where his own men will be when it gets there, not just where they are now)
	var fly_t = L / 48.0 if rocket else 0.0
	# how far past the target a miss can go on and still hit someone: 45 m against the dead, 4 m
	# otherwise - but not through a wall or a floor. Indoors, against the dead, a man of his own 30 m
	# beyond the target, in the next room, used to hold his fire: in the office battles a friend "in the
	# line" was the main reason a man who could see one of them hadn't fired in half a minute.
	var past = 45.0 if G.mode == "horde" else 4.0
	# (a round that misses goes on past the man it was fired at, and the wider his rounds scatter the more of
	# them miss: logged, a burst at a man 11 m off hit one of ours 24 m out, and a machine gun firing on the
	# move at one 49 m off hit a man of ours in a jeep at 79 m. Not through a wall, as below.)
	# (against the dead, where the men stand packed round a doorway and the look already goes 45 m past, none
	# of this widening: measured in the office, it had a third of the men holding fire on their own men)
	if not rocket and not flame and burst_over < 0.0 and G.mode != "horde":
		past = maxf(past, minf(40.0, spr * 330.0))
		# (a machine gun's burst, or a mounted gun's - most of the rounds go on past a man at that range: one
		# from a gun nest at a man 67 m off hit one of ours walking 21 m beyond him)
		if s.W.get("auto", false):
			past = maxf(past, 20.0)
		# (a machine gun's bursts go furthest of all: logged, an LMG firing at a man 14 m off hit one of ours
		# 43 m out, twice)
		if s.W["id"] == "lmg":
			past = maxf(past, 35.0)
		# (a mounted gun's rounds carry further still: one from a gun nest at a man 68 m off hit one of ours
		# 27 m beyond him, twice)
		if s.vehicle != null and is_instance_valid(s.vehicle):
			past = maxf(past, 40.0)
	if past > 4.0 and not rocket and not flame:
		var hw = G.ray(end, end + dir * past, G.L_WORLD)
		if not hw.is_empty():
			past = maxf(4.0, end.distance_to(hw.position) + 0.5)
	# against the dead: the one he's aiming at, if it is one of them
	var zt = s.target if G.mode == "horde" and not s.is_player and s.target != null and is_instance_valid(s.target) and s.target.zombie else null
	for o in G.soldiers:
		if o == s or o.team != s.team or o.state == "dead":
			continue
		var c = o.chest()
		if burst_r > 0.0 and (c.distance_to(end) < burst_r or c.distance_to(burst_at) < burst_r):
			return o
		for ep in early:
			if c.distance_to(ep) < burst_r:
				return o
		if fly_t > 0.0:
			var cf: Vector3 = c + G.flat(o.vel) * minf(fly_t, 1.5)
			if cf.distance_to(end) < burst_r or cf.distance_to(burst_at) < burst_r:
				return o
		# Nobody fires at one of the dead with a man of his own within arm's reach of it: at that range the
		# two are one target. (The last men shot by their own side were all shot from under a metre.)
		if zt != null and G.dist2d(o.pos, zt.pos) < 1.2 and absf(o.pos.y - zt.pos.y) < 1.2:
			return o
		var v = c - from
		var t = v.dot(dir)
		# (and a man standing at the shooter's elbow, level with the muzzle or just behind it, is in the
		# way as well: he used to be passed over for being behind the line's start)
		# (in any battle: two men were shot by the man they were standing against, from 0 m)
		if t < 0.0 and t > -0.7 and (v - dir * t).length() < 0.7:
			return o
		# (and a man walking past right beside the muzzle: a machine gunner lying behind his gun shot one
		# crossing 0.9 m to the side of it, level with the barrel)
		if G.mode != "horde" and t > -0.7 and t < 2.0 and (v - dir * t).length() < 1.1:
			return o
		# (against the dead the men stand all round, shooting inwards and across: a round that misses goes
		# on into whoever is beyond, so the look goes a good way past the target there)
		# (45 m past it against the dead: one man was killed by a round fired at one of them that went on
		# 88 m into him)
		if t < 0.0 or t > (17.5 if flame else L + past):
			continue
		var perp = (v - dir * t).length()
		# (his whole height, not just his chest: a man lying wounded at the feet of the one being shot
		# at, or crouched under the line, was over a metre from it at the chest and was hit in the legs
		# or the head. The last three men killed by their own side in the city were all shot.)
		for q in [o.pos + Vector3(0, 0.3, 0), o.pos + Vector3(0, 1.65 if o.state == "alive" else 0.5, 0)]:
			var v3 = q - from
			var t3 = v3.dot(dir)
			if t3 > 0.0:
				perp = minf(perp, (v3 - dir * t3).length())
		# (a shotgun's pattern is wider than a bullet's path: two men were killed by the man beside them
		# firing one at something that had hold of them)
		# (against the dead only the wild shots get the wider look - a man walking and spraying, logged hitting
		# men of his own 1-3 m off his line in the open - and a man standing to shoot keeps the narrow one:
		# packed round the office doorways, the wide look had a third of them holding fire)
		if perp < ((1.1 + t * 0.2) if flame else ((1.0 + t * 0.14) if s.wid == "shotgun" else (0.75 + t * (maxf(0.03, 2.0 * spr - 0.06) if G.mode == "horde" else maxf(0.03, 2.0 * spr))))):
			return o
		# (a rocket goes off on whatever it touches near the line - the ground under a long flat shot, a jeep
		# that drives across it - so nobody of his own close beside its path: logged, a man standing 2.7 m
		# off the line 50 m out was 4 m from where it burst on a jeep that came between)
		if rocket and burst_over < 0.0 and perp < 3.2 + t * 0.02:
			return o
	# our own vehicles in the way (or, for a rocket, near where it'll burst)
	var own = s.vehicle if s.vehicle != null and is_instance_valid(s.vehicle) else null
	for fv in G.vehicles:
		if fv == own or fv.team != s.team or fv.dead or (fv.spec.get("air", false) and fv.alt > 3.0):
			continue
		var cv: Vector3 = fv.center()
		if rocket and cv.distance_to(end) < 9.0:
			return fv
		# (or where a rocket would go off short of it or past it: one was fired point-blank into the side of
		# our own truck by the man standing beside it, two of ours in the back)
		if rocket:
			var rr = maxf(fv.spec["len"], fv.spec["wid"]) * 0.5 + 3.0
			for ep in early:
				if cv.distance_to(ep) < rr:
					return fv
		var v2 = cv - from
		var t2 = v2.dot(dir)
		if t2 < 0.0 or t2 > L + 3.0:
			continue
		var perp2 = (v2 - dir * t2).length()
		if perp2 < maxf(fv.spec["len"], fv.spec["wid"]) * 0.5 + 0.4:
			return fv
	return null

static func grid_ref(p: Vector3) -> String:
	var cols = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	var b: Rect2 = G.world.bounds
	var gx = clampi(int((p.x - b.position.x) / 25.0), 0, 25)
	var gz = clampi(int((p.z - b.position.y) / 25.0), 0, 99)
	return "%s%d" % [cols[gx], gz + 1]

# vehicles aren't on the walking map, so a man heading past one walks round it instead of through it:
# if his next steps would take him into a vehicle's footprint, he slides along its side; if he's already
# inside it (just climbed out, or it rolled up to him) he steps out to the nearer side
# an enemy tank's gun swinging round onto him: get behind something solid, or flat on the ground.
# (anti-tank men stay up: that's their job)
static func _turret_check(s) -> void:
	if s.is_player or s.vehicle != null or s.zombie or s.state != "alive" or s.task in ["flee", "stretcher", "medic", "board", "post"]:
		return
	if s.W["rocket"] or s.W["ap"] or s.fausts > 0 or G.sim_time < s.get_meta("duck_t", -9.0):
		return
	for v in G.vehicles:
		if v.team == s.team or v.team < 0 or v.dead or v.turret == null or not (v.spec["tracked"] or v.kind == "armoredcar"):
			continue
		var to = G.flat(s.pos - v.pos)
		var d = to.length()
		if d > 90.0 or d < 5.0:
			continue
		var a = v.yaw + v.turret_yaw
		if Vector3(sin(a), 0, cos(a)).dot(to / d) < 0.97:
			continue
		if G.blocked(v.center() + Vector3(0, 1.0, 0), s.chest()):
			continue
		s.set_meta("duck_t", G.sim_time + 6.0)
		Tactics.events["duck"] += 1
		if s.in_cover and s.cover != null and cover_safe(s.cover, v.pos):
			s.crouch_t = 1.0           # already behind something: keep his head down
			return
		var cp = find_cover(s, v.pos, "hold")
		if cp != null and G.dist2d(cp.p, s.pos) < 16.0:
			release_cover(s)
			take_cover(s, cp)
		else:
			stop_move(s)
			s.prone_t = true
		if randf() < 0.5:
			G.fx.callout(s, ["Tank! Get down!", "Turret's on us! Cover!", "Armour! Into cover!"])
		return

# men step round each other instead of shoving, and take turns at a doorway
static func _keep_apart(s) -> void:
	if s.prone or s.vault != null or s.vehicle != null or s.climb != null or s.scramble != null or s.dragging != null:
		return
	var moving = s.want.length_squared() > 0.04
	var push = Vector3.ZERO
	var passer = false
	for o in G.soldiers_near(s.pos):
		if o == s or o.state != "alive" or o.vehicle != null or absf(o.pos.y - s.pos.y) > 1.0:
			continue
		var rel = G.flat(s.pos - o.pos)
		var d2 = rel.length_squared()
		if d2 > 0.5 or d2 < 0.0001:
			continue
		var d = sqrt(d2)
		push += rel / d * (0.71 - d) / 0.71
		if o.want.length_squared() > 0.04:
			passer = true
	if moving and s.has_meta("ff_side") and G.sim_time < float(s.get_meta("ff_side_t", 0.0)):
		var sp0 = s.want.length()
		s.want = (s.want + (s.get_meta("ff_side") as Vector3) * sp0 * 0.8).limit_length(sp0 * 1.1)
	# standing in a friend's line of fire: out of it (see aim_and_fire). On the move he drifts aside as he
	# goes; standing about in the open he shuffles a step aside - not out of cover, and not while he's
	# shooting himself (then it's the man behind who moves).
	if s.has_meta("lane_t") and G.sim_time < float(s.get_meta("lane_t", 0.0)) and not s.is_player:
		var ls: Vector3 = s.get_meta("lane_side")
		if moving:
			var sp1 = s.want.length()
			s.want = (s.want + ls * sp1 * 0.9).limit_length(sp1 * 1.1)
		elif not s.in_cover and s.climb == null and G.sim_time - s.fired_t > 1.5 and s.task != "medic" and s.dragging == null:
			s.want = ls * 1.3
	if push != Vector3.ZERO:
		if moving:
			var sp = s.want.length()
			s.want = (s.want + push * sp * 1.4).limit_length(sp * 1.1)
		elif passer and not s.prone and s.order == null and not s.in_cover:
			# someone squeezing past: shuffle aside
			s.want = push * 1.2
	# a doorway: one at a time, whoever is in it first goes first
	if s.door_wait > 0.0:
		s.door_wait -= G.DT
		if moving:
			s.want *= 0.1
		return
	if not moving or (Engine.get_physics_frames() + s.id) % 4 != 0:
		return
	var dr = Doors.door_near(s.pos, 1.7)
	if dr == null or absf(s.pos.y + 1.1 - dr["c"].y) > 1.4:
		return
	var dc: Vector3 = dr["c"]
	var my = G.dist2d(s.pos, dc)
	if my < 0.75 or G.flat(dc - s.pos).dot(s.want) <= 0.0:
		return
	for o in G.soldiers_near(dc):
		if o == s or o.state != "alive" or absf(o.pos.y - s.pos.y) > 1.0:
			continue
		if G.dist2d(o.pos, dc) < 0.7 and o.want.length_squared() > 0.04:
			s.door_wait = 0.45
			s.want *= 0.1
			return

static func _round_vehicles(s) -> void:
	if s.vault != null or s.vehicle != null:
		return
	for v in G.vehicles:
		var R = v.spec["len"] * 0.75 + 2.0
		if absf(s.pos.x - v.pos.x) > R or absf(s.pos.z - v.pos.z) > R:
			continue
		if v.spec.get("air", false) and v.alt > 2.0:
			continue
		if absf(s.pos.y - v.pos.y) > 2.5:
			continue
		# the body as it's really built, in the vehicle's own frame, with a little room round it
		var ex: Array = VehExt.extents(v)
		var inv: Transform3D = v.global_transform.affine_inverse()
		var bas: Basis = v.global_transform.basis
		var m = 0.4
		var lo: Vector3 = ex[0] - Vector3(m, 0, m)
		var hi: Vector3 = ex[1] + Vector3(m, 0, m)
		var lp: Vector3 = inv * Vector3(s.pos.x, v.pos.y + 0.5, s.pos.z)
		# standing inside it: out to the nearest edge
		if lp.x > lo.x and lp.x < hi.x and lp.z > lo.z and lp.z < hi.z:
			var dl = [lp.x - lo.x, hi.x - lp.x, lp.z - lo.z, hi.z - lp.z]
			var mi = 0
			for q in range(1, 4):
				if dl[q] < dl[mi]:
					mi = q
			var step = [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 0, 1)][mi] * minf(dl[mi], 0.1)
			s.pos += bas * step
			continue
		# about to walk into it: steer round it, by whichever way round is shorter to where he's going
		var w: Vector3 = s.want
		if w.length_squared() < 0.01:
			continue
		var wl: Vector3 = bas.inverse() * w
		wl.y = 0.0
		var ahead = lp + wl.normalized() * 1.5
		if not (ahead.x > lo.x and ahead.x < hi.x and ahead.z > lo.z and ahead.z < hi.z):
			continue
		var goal: Vector3 = s.move_target if s.move_target != null else s.pos + w.normalized() * 10.0
		var lg: Vector3 = inv * Vector3(goal.x, v.pos.y + 0.5, goal.z)
		var sp = w.length()
		var out: Vector3
		if lp.x <= lo.x or lp.x >= hi.x:
			# alongside it: run along the side toward whichever end is nearer the goal
			var e_hi = hi.z + 0.6
			var e_lo = lo.z - 0.6
			var to_end = e_hi if absf(lg.z - e_hi) + absf(lp.z - e_hi) < absf(lg.z - e_lo) + absf(lp.z - e_lo) else e_lo
			out = Vector3(0.15 * signf(lp.x - (lo.x + hi.x) * 0.5), 0, signf(to_end - lp.z))
		else:
			# at an end: step out sideways, to the side nearer the goal
			var s_hi = hi.x + 0.6
			var s_lo = lo.x - 0.6
			var to_side = s_hi if absf(lg.x - s_hi) + absf(lp.x - s_hi) < absf(lg.x - s_lo) + absf(lp.x - s_lo) else s_lo
			out = Vector3(signf(to_side - lp.x), 0, 0.15 * signf(lp.z - (lo.z + hi.z) * 0.5))
		s.want = (bas * out.normalized()) * sp
		s.want.y = 0.0

static func _rs_banned(s, o) -> bool:
	if not s.has_meta("rs_ban"):
		return false
	var b = s.get_meta("rs_ban")
	return int(b[0]) == o.get_instance_id() and G.sim_time < float(b[1])

# ---------------------------------------------------------------- the newer AI, for comparing
# --abtest plays the old AI on one side and the new on the other: a side listed here gets the old.
static var old_ai_team = -1
static func smart(s) -> bool:
	return old_ai_team != -2 and s.team != old_ai_team      # (-2: the old AI on every side)

static func _seek_shot(s, threat: Vector3, dT: float) -> bool:
	# (on his way to the spot: let him get there)
	if s.move_target != null and G.sim_time < float(s.get_meta("sp_go", 0.0)) and s.vis_t == null:
		return true
	if s.is_player or s.zombie or s.vehicle != null or s.in_cover or s.vis_t != null:
		s.remove_meta("nl_t")
		return false
	if s.supp > 0.9 or s.hp < 35.0 or s.morale < Morale.SHAKEN or dT > float(s.W["range"][1]) or dT < 6.0 or s.W["id"] in ["none", "binoculars"]:
		return false
	if not s.has_meta("nl_t"):
		s.set_meta("nl_t", G.sim_time)
		return false
	if G.sim_time - float(s.get_meta("nl_t")) < 3.0 or G.sim_time < float(s.get_meta("sp_cd", 0.0)):
		return false
	s.set_meta("sp_cd", G.sim_time + 6.0)
	var tc = threat + Vector3(0, 1.3, 0)
	# cover close by that he can fire from
	var best = null
	var bs = 1e9
	var ideal = (float(s.W["range"][0]) + float(s.W["range"][1])) * 0.5
	for cp in G.world.cover_near(s.pos, 16.0):
		if cp.upper or not cover_free(cp, s) or cp.ban > G.sim_time or not cover_safe(cp, threat) or not can_fire_from(cp, threat):
			continue
		var dm = G.dist2d(cp.p, s.pos)
		var de = G.dist2d(cp.p, threat)
		if dm > 16.0 or de < 6.0:
			continue
		var sc = dm + absf(de - ideal) * 0.1 + Tactics.danger_at(cp.p, s.team) * 4.0
		if sc < bs:
			bs = sc
			best = cp
	if best != null:
		take_cover(s, best)
		s.task = "defend"
		s.remove_meta("nl_t")
		return true
	# no cover with a line: the nearest spot a few steps off that has one
	var eye_h = s.head_pos().y - s.pos.y
	var away = G.flat(threat - s.pos).normalized()
	var side = Vector3(away.z, 0, -away.x)
	var bp = null
	var bd = 1e9
	for r in [2.5, 5.0, 8.0]:
		for k in range(8):
			var a = TAU * k / 8.0
			var dv = (side * cos(a) + away * sin(a) * 0.6).normalized()
			var q = s.pos + dv * r
			q.y = G.world.surface_y(q.x, q.z, s.pos.y + 0.5)
			if absf(q.y - s.pos.y) > 0.8 or G.world.solid_at(q.x, q.z, 0.4, q.y + 0.5):
				continue
			if G.blocked(s.pos + Vector3(0, 0.6, 0), q + Vector3(0, 0.6, 0)):
				continue
			if G.blocked(q + Vector3(0, eye_h, 0), tc):
				continue
			var dd = r + Tactics.danger_at(q, s.team) * 4.0
			if dd < bd:
				bd = dd
				bp = q
		if bp != null:
			break
	if bp != null:
		release_cover(s)
		go_to(s, bp, 3.4)
		s.task = "defend"
		s.remove_meta("nl_t")
		s.set_meta("sp_go", G.sim_time + 4.0)
		return true
	return false

# A man caught in the open by fire - not in cover, not in a building - gets out of it at once: to cover
# close by if there is any, flat on the ground if not; with the enemy right on top of him (under 12 m) he
# fights it out where he is. (Counting what every man killed in the AI's battles was doing: seven in ten
# died in the open, nine in ten under fire, more than half of them standing still with nothing to do.)
const SEEK_SHOT = false     # (moving out to get a line: tried, and it lost more men than it killed)
const HALT_TO_FIRE = true
const TARGET_WORTH = false  # (the exposed, the wounded, the gunners and the squad's target first: even with
							#  the old AI over 24 battles - 307 kills to 309 - so left off)
const REACT_TO_FIRE = false # (to cover or flat at the first shots: tried, and it lost the firefights - the
							#  side that kept shooting back won them; kept for trying again in other forms)
static func _react_to_fire(s, order: Dictionary, threat: Vector3, dT: float) -> bool:
	if s.is_player or s.zombie or s.vehicle != null or s.in_cover or s.cover != null or s.supp < 0.35:
		return false
	if not (order["mode"] in ["free", "follow"]) or s.dragging != null or s.task in ["medic", "drag", "stretcher", "help_walk", "charge", "patch", "crawl_med", "construct", "post", "garrison"]:
		return false
	if Doors.building_at(s.pos) >= 0 or upstairs(s) or dT < 12.0:
		return false
	if G.sim_time < float(s.get_meta("rf_t", -99.0)) + 4.0:
		return false
	s.set_meta("rf_t", G.sim_time)
	var c = find_cover(s, threat, "defend")
	if c != null and G.dist2d(c.p, s.pos) < 14.0:
		take_cover(s, c)
		s.task = "defend"
		if randf() < 0.3:
			G.fx.callout(s, ["Taking fire!", "Get to cover!", "Contact! Cover!"])
		return true
	stop_move(s)
	s.task = "fight"
	if s.supp > 0.6 and G.mode != "horde":
		s.prone_t = true
	else:
		s.kneel = true
	return true

# Which enemy is worth shooting first, beyond who's nearest: one standing in the open over one behind
# cover, a wounded one, a machine gunner or a man with a rocket launcher, and one the rest of his squad
# are already shooting at - so the enemy loses men faster and shoots back less. (Under 1: worth more.)
static func _target_worth(s, o) -> float:
	var w = 1.0
	if not o.in_cover and Doors.building_at(o.pos) < 0:
		w *= 0.8
	if o.hp < 50.0:
		w *= 0.8
	if o.W["id"] in ["lmg", "hmg"] or o.W["rocket"]:
		w *= 0.8
	if s.squad != null:
		var on_him = 0
		for m in s.squad["members"]:
			if m != s and is_instance_valid(m) and m.target == o and G.sim_time - float(m.fired_t) < 2.0:
				on_him += 1
		if on_him > 0:
			w *= 0.8 if on_him < 3 else 0.9
	return w
