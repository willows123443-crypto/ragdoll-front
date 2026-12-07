class_name Obj
extends RefCounted
# Control points and the game modes built on them.
#   capture    one point in the middle; holding it scores points
#   frontline  a chain of points across the map; take them in order, push the front forward;
#              each side has tickets (one per soldier lost) and holding more points drains the enemy's
#   assault    Alpha attacks a chain of points Bravo defends, in order, with limited tickets
#   laststand  Alpha holds the centre against waves of Bravo attackers that grow every wave

const RADIUS = 10.0

static var points: Array = []      # {"p", "name", "owner", "prog", "contested", "n": [per team]}
static var tickets: Array = []
const ALL_HOLD = 60.0
static var all_t = [0.0, 0.0]
static var bleed_t = 0.0
static var wave = 0
static var wave_t = 0.0
static var wave_left = 0

static func uses_points() -> bool:
	return G.mode in ["capture", "frontline", "assault", "laststand", "breakthrough", "siege", "koth"]

const MODE_INFO = {
	"sandbox": "Free play with no way to win or lose. Drop in soldiers, vehicles and buildings and watch what happens.",
	"deathmatch": "First side to reach the kill limit wins. Reinforcements arrive at your HQ or FOBs.",
	"capture": "Three or more flags across the middle of the map. Every flag you hold earns points each second; first side to the points limit wins.",
	"frontline": "A chain of flags across a big map. Take them one after another; whoever holds more drains the other side's tickets. Run out of tickets, or let them hold every flag for a full minute, and you lose.",
	"assault": "Alpha attacks a chain of flags held by Bravo, with limited tickets. Bravo digs in with bunkers, wire and MG nests.",
	"laststand": "Alpha holds one flag against bigger and bigger enemy waves. Survive as long as you can.",
	"destroy": "Each side has an HQ and builds FOBs. Blow up an enemy's HQ and all its FOBs to knock it out; the last side with a base wins.",
	"breakthrough": "Bravo holds a fortified line of bunkers, wire and MG nests. Alpha must take every flag on the line before its tickets run out, then hold at least one against the counter-attack.",
	"sabotage": "At night, a small Alpha raiding party must blow up Bravo's radio mast and vehicle depot with satchel charges. The raiders get no reinforcements.",
	"escort": "Alpha drives a convoy of trucks across the map, with an armoured car up front. Get at least two trucks to the marker; Bravo sets ambushes along the way.",
	"rescue": "A pilot is down behind enemy lines. Alpha has to reach him, get him on his feet (or carry him) and bring him back to base before time runs out. Bravo hunts him: if they reach him first, they take him prisoner.",
	"koth": "King of the hill: one flag, and every 90 seconds it moves somewhere else. Holding it earns points; first to the points limit wins.",
	"commander": "A battle you fight from above: destroy the enemy HQ to win, and keep yours standing. Earn supply from supply dumps, build a vehicle depot for armour and a radio mast for air support. You can't take over soldiers: click a man (double-click for his squad) or box-select, and right-click to send them (Ctrl+number saves a group). You only see the enemy where your men can see them. Vehicles are built at the depot, upgrades at HQ; supply dumps (70 m or more from HQ) pay when one of your supply trucks gets there. WASD pans, the wheel zooms, Q/E turn the view (or a blueprint).",
	"hive": "You are the horde. Soldiers hold the buildings in the middle of the map, boarded up, as many to each as it has room for. Buy the dead with biomass, gather them out of sight, send them in, grow the hive and dig pits nearer the fight; take control of any one of them. Kill every soldier before the relief column arrives (11 to 15 minutes, by difficulty). The town, the city, the Ministry and the factory have the most to fight over. Defending the hive against the army is on the title screen, under Play the horde.",
	"horde": "Alpha holds out against ten waves of the walking dead. Between waves there's a short break: spend points from kills on barricades, boarded windows and weapons. After dark there are more of them, and later waves bring armoured ones, bloaters and spitters.",
	"general": "Each side's general hides in a house on its own half, with a bodyguard. Find theirs and kill him before they find yours. Once he's spotted the whole side converges, and a general who's found moves somewhere further back.",
	"siege": "Alpha holds a fortified town while its supplies run down; holding the supply-road flags slows the drain. Bravo wins by taking the town, Alpha by holding out until the timer ends.",
}

static var phase = 0
static var hold_t = 0.0
static var supply = 0.0
static var siege_t = 0.0
static var sab_targets: Array = []
static var mode_t = 0.0

static func chain() -> bool:
	return G.mode in ["frontline", "assault"]

static func reset() -> void:
	points = []
	var src: Array = G.world.objectives
	if G.mode == "laststand":
		src = [{"p": G.world.capture, "name": "A"}]
	elif G.mode == "capture":
		src = _capture_points()
	elif G.mode == "koth":
		src = [{"p": _free_near(G.world.capture), "name": "K"}]
	elif G.mode in ["escort", "rescue", "horde", "general"]:
		src = []
	elif G.mode == "breakthrough":
		src = _line_points(2)
	elif G.mode == "siege":
		src = _siege_points()
	elif G.mode in ["destroy", "sabotage"]:
		src = []
	# (the night assault is after the first three flags only: the ridge, before first light)
	if G.night_op and src.size() > 3:
		src = src.slice(0, 3)
	# no flags at all in modes that aren't about holding ground
	if not uses_points():
		src = []
	for o in src:
		# (a flag on an upper floor of a building with floors: held by whoever's on that floor)
		var lv: int = o.get("lv", 0) if Levels.on else 0
		points.append({"p": Vector3(o["p"].x, G.world.ground_y(o["p"].x, o["p"].z) + lv * Levels.FH, o["p"].z), "name": o["name"],
			"owner": -1, "prog": 0.0, "contested": false, "n": _zeros(), "amt": 0.0, "ct": -1, "dy": 1.8 if Levels.on and Levels.inside(o["p"]) else 6.0, "lv": lv})
	if G.mode == "frontline" and points.size() >= 2:
		# each side starts holding the flags on its own side of the line; the middle one (if any) is open.
		# (with every flag neutral, whoever got to them first in the opening minute won outright)
		var axis = G.flat(G.world.spawn[1] - G.world.spawn[0]).normalized()
		var order = points.duplicate()
		order.sort_custom(func(a, b): return a["p"].dot(axis) < b["p"].dot(axis))
		var half = order.size() / 2
		for i in range(half):
			order[i]["owner"] = 0
			order[i]["prog"] = 1.0
			order[order.size() - 1 - i]["owner"] = 1
			order[order.size() - 1 - i]["prog"] = -1.0
	all_t = [0.0, 0.0]
	if G.mode == "frontline" and OS.get_cmdline_user_args().has("--enddbg"):
		print("FRONTLINE flags ", points.map(func(pt): return [pt["name"], pt["owner"]]))
	if G.mode == "assault":
		for pt in points:
			pt["owner"] = 1
			pt["prog"] = -1.0
	if G.mode == "laststand":
		points[0]["owner"] = 0
		points[0]["prog"] = 1.0
	if G.mode == "breakthrough":
		for pt in points:
			pt["owner"] = 1
			pt["prog"] = -1.0
	if G.mode == "siege":
		for pt in points:
			pt["owner"] = 0
			pt["prog"] = 1.0
	phase = 0
	hold_t = 150.0
	supply = float(G.limit) * 1.2 if G.limit < 100000 else 160.0
	siege_t = 480.0
	sab_targets = []
	mode_t = 0.0
	night_said = {}
	tickets = [G.limit, G.limit] if G.limit < 100000 else [200, 200]
	bleed_t = 0.0
	wave = 0
	wave_t = 8.0
	wave_left = 0

# capture mode: several points spread across the middle of the map, so squads split up
static func _capture_points() -> Array:
	var n = 3 if G.team_count() == 2 else G.team_count() + 1
	var W = G.world
	var out = []
	if G.team_count() == 2 and W.objectives.size() >= 3:
		var ci = 0
		for i in range(W.objectives.size()):
			if W.objectives[i]["p"].distance_to(W.capture) < 1.0:
				ci = i
		var a = clampi(ci - 1, 0, W.objectives.size() - 3)
		for i in range(3):
			out.append({"p": W.objectives[a + i]["p"], "name": "ABC"[i], "lv": W.objectives[a + i].get("lv", 0)})
		return out
	var c: Vector3 = W.capture
	var axis = G.flat(W.spawn[1] - W.spawn[0])
	axis = axis.normalized() if axis.length_squared() > 1.0 else Vector3(1, 0, 0)
	var perp = Vector3(-axis.z, 0, axis.x)
	var b: Rect2 = W.bounds
	var R = clampf(minf(b.size.x, b.size.y) * 0.3, 26.0, 70.0)
	var raw = []
	if n == 3:
		raw = [c + perp * R, c, c - perp * R]
	else:
		raw.append(c)
		for k in range(n - 1):
			var ang = k * TAU / (n - 1) + 0.4
			raw.append(c + (perp * cos(ang) + axis * sin(ang)) * R)
	var names = "ABCDE"
	for i in range(raw.size()):
		var p: Vector3 = raw[i]
		p.x = clampf(p.x, b.position.x + 18.0, b.end.x - 18.0)
		p.z = clampf(p.z, b.position.y + 18.0, b.end.y - 18.0)
		for k in range(12):
			if not W.inside_any(p.x, p.z, 2.5) and not W.in_water(p.x, p.z):
				break
			p = raw[i] + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))
		out.append({"p": p, "name": names[i]})
	return out

# a line of n points across the middle, square to the line between the bases
static func _line_points(n: int) -> Array:
	var W = G.world
	var c: Vector3 = W.capture
	var axis = G.flat(W.spawn[1] - W.spawn[0])
	axis = axis.normalized() if axis.length_squared() > 1.0 else Vector3(1, 0, 0)
	var perp = Vector3(-axis.z, 0, axis.x)
	var R = clampf(minf(W.bounds.size.x, W.bounds.size.y) * 0.22, 20.0, 50.0)
	var out = []
	for i in range(n):
		var k = (float(i) - (n - 1) * 0.5)
		out.append({"p": _free_near(c + perp * k * R * 1.6), "name": "ABCDE"[i]})
	return out

# siege: the town (A) and two supply roads (B, C) back toward Alpha's edge
static func _siege_points() -> Array:
	var W = G.world
	var c: Vector3 = W.capture
	var home: Vector3 = W.spawn[0]
	var back = G.flat(home - c)
	var L = back.length()
	back = back.normalized() if L > 1.0 else Vector3(-1, 0, 0)
	var perp = Vector3(-back.z, 0, back.x)
	var d = clampf(L * 0.55, 30.0, 90.0)
	return [{"p": c, "name": "A"}, {"p": _free_near(c + back * d + perp * d * 0.6), "name": "B"}, {"p": _free_near(c + back * d - perp * d * 0.6), "name": "C"}]

static func _free_near(p: Vector3) -> Vector3:
	var W = G.world
	var b: Rect2 = W.bounds
	var q = p
	for k in range(14):
		q.x = clampf(q.x, b.position.x + 18.0, b.end.x - 18.0)
		q.z = clampf(q.z, b.position.y + 18.0, b.end.y - 18.0)
		if not W.inside_any(q.x, q.z, 2.5) and not W.in_water(q.x, q.z):
			return q
		q = p + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))
	return q

# things each mode sets up once the bases exist
static func setup_mode() -> void:
	var W = G.world
	match G.mode:
		"breakthrough":
			# Bravo's fortified line in front of the points
			var axis = G.flat(W.spawn[1] - W.spawn[0]).normalized()
			var perp = Vector3(-axis.z, 0, axis.x)
			for pt in points:
				var front = -axis
				var base: Vector3 = pt["p"]
				for item in [["bunker", 0.0, -6.0], ["mgnest", -9.0, 7.0], ["mgnest", 9.0, 7.0], ["wire", -6.0, 15.0], ["wire", 6.0, 15.0],
						["traps", 0.0, 21.0], ["sandbags", -4.0, 8.0], ["sandbags", 4.0, 8.0], ["tower", 12.0, -5.0]]:
					var sp = Build.find_spot(base + perp * item[1] + front * item[2], item[0], 4.0, 10, true)
					if sp != null:
						Build.place(item[0], 1, sp, front, true)
		"siege":
			var a: Vector3 = points[0]["p"]
			var toward = G.flat(W.spawn[1] - a).normalized()
			var perp2 = Vector3(-toward.z, 0, toward.x)
			for item in [["bunker", 0.0, 9.0], ["mgnest", -11.0, 12.0], ["mgnest", 11.0, 12.0], ["wire", 0.0, 22.0], ["wire", -12.0, 20.0],
					["wire", 12.0, 20.0], ["sandbags", -6.0, 11.0], ["sandbags", 6.0, 11.0], ["hospital", 0.0, -12.0], ["traps", 0.0, 27.0]]:
				var sp = Build.find_spot(a + perp2 * item[1] + toward * item[2], item[0], 5.0, 10, true)
				if sp != null:
					Build.place(item[0], 0, sp, toward, true)
		"sabotage":
			# the raid targets, between Bravo's HQ and the middle of the map
			var h: Vector3 = W.spawn[1]
			var to_mid = G.flat(W.capture - h).normalized()
			var side = Vector3(-to_mid.z, 0, to_mid.x)
			for item in [["radio", 22.0, 14.0], ["depot", 22.0, -14.0]]:
				var sp = Build.find_spot(h + to_mid * item[1] + side * item[2], item[0], 10.0, 30, true)
				if sp != null:
					sab_targets.append(Build.place(item[0], 1, sp, to_mid, true))
			for item in [["mgnest", 34.0, 0.0], ["tower", 30.0, 22.0], ["wire", 38.0, -8.0]]:
				var sp2 = Build.find_spot(h + to_mid * item[1] + side * item[2], item[0], 6.0, 20, true)
				if sp2 != null:
					Build.place(item[0], 1, sp2, to_mid, true)

# can this team start capturing point i right now?
static func capturable(i: int, team: int) -> bool:
	if not chain():
		return true
	var n = points.size()
	if G.mode == "assault" and team == 1:
		# defenders may retake a flag, but only before the attackers have dug in on it (see _step_two),
		# and not in the first 40 s after it fell: the attackers get a moment to take it over
		return not points[i].get("secured", false) and G.sim_time - float(points[i].get("taken_t", -999.0)) > GRACE_T
	if team == 0:
		return i == 0 or points[i - 1]["owner"] == 0
	return i == n - 1 or points[i + 1]["owner"] == 1

# the point a team should be fighting over: the first one it doesn't own in its direction of travel
static func front(team: int) -> int:
	var n = points.size()
	if n == 0:
		return -1
	if team == 0:
		for i in range(n):
			if points[i]["owner"] != 0:
				return i
		return n - 1
	for i in range(n - 1, -1, -1):
		if points[i]["owner"] != 1:
			return i
	return 0

# the most forward point a team holds (where its reinforcements gather), or -1
static func forward_held(team: int) -> int:
	var best = -1
	for i in range(points.size()):
		var pt = points[i]
		if pt["owner"] == team and not pt["contested"] and pt["n"][1 - team] == 0:
			if best < 0 or (team == 0 and i > best) or (team == 1 and i < best):
				best = i
	return best

static func step(dt: float) -> void:
	if G.over:
		return
	_mode_step(dt)
	if points.is_empty() or G.over:
		return
	for pt in points:
		pt["n"] = _zeros()
	for s in G.soldiers:
		if (s.state == "alive" or s.state == "riding") and s.team < G.team_count():
			for pt in points:
				if G.dist2d(s.pos, pt["p"]) < RADIUS and absf(s.pos.y - pt["p"].y) < pt.get("dy", 6.0):
					pt["n"][s.team] += 1
	if G.team_count() > 2:
		_step_multi(dt)
	else:
		_step_two(dt)
	_score(dt)

static func _zeros() -> Array:
	var z = []
	for t in range(G.team_count()):
		z.append(0)
	return z

# three or four teams: whoever is alone on a point takes it over
static func _step_multi(dt: float) -> void:
	for i in range(points.size()):
		var pt = points[i]
		var present = []
		for t in range(G.team_count()):
			if pt["n"][t] > 0:
				present.append(t)
		pt["contested"] = present.size() > 1
		if present.size() != 1:
			continue
		var k = present[0]
		var rate = 0.09 * mini(pt["n"][k], 4) * dt
		if pt["owner"] >= 0 and pt["owner"] != k:
			pt["amt"] -= rate
			if pt["amt"] <= 0.0:
				var prev = pt["owner"]
				pt["owner"] = -1
				pt["amt"] = 0.0
				pt["ct"] = k
				G.main.on_point_changed(i, prev, -1)
		elif pt["owner"] == k:
			pt["amt"] = minf(1.0, pt["amt"] + rate)
		else:
			if pt["ct"] != k:
				pt["ct"] = k
				pt["amt"] = 0.0
			pt["amt"] += rate
			if pt["amt"] >= 1.0:
				pt["amt"] = 1.0
				pt["owner"] = k
				G.main.on_point_changed(i, -1, k)
		pt["prog"] = pt["amt"] * (1.0 if (pt["owner"] if pt["owner"] >= 0 else pt["ct"]) % 2 == 0 else -1.0)

static var night_said = {}
const SECURE_T = 60.0
const GRACE_T = 40.0

# an assault's defenders: the first flag they still hold. They fall back to it rather than go back for
# one the attackers have taken (or half taken): with the "first flag the attackers don't own" as their
# goal, a flag the defenders had started to win back pulled every defending squad back to it, and in
# the valley the battle turned into ten minutes of counter-attacks on the second flag.
static func def_front() -> int:
	for i in range(points.size()):
		if points[i]["owner"] == 1:
			return i
	return front(0)

static func _step_two(dt: float) -> void:
	for i in range(points.size()):
		var pt = points[i]
		var a = pt["n"][0]
		var b = pt["n"][1]
		pt["contested"] = a > 0 and b > 0
		# An assault flag the attackers have held for a minute with no defender on it is theirs for good.
		# Before, Bravo could always take a flag back: in the valley one counter-attack on B after another
		# kept the attack at the second flag for the last ten minutes of the battle.
		if G.mode == "assault" and pt["owner"] == 0 and not pt.get("secured", false):
			if b == 0:
				pt["held_t"] = pt.get("held_t", 0.0) + dt
				if pt["held_t"] >= SECURE_T:
					pt["secured"] = true
					G.ui.message("Point %s secured" % pt["name"])
			else:
				pt["held_t"] = maxf(0.0, pt.get("held_t", 0.0) - dt * 2.0)
		var rate = 0.0
		if a > 0 and b == 0 and capturable(i, 0):
			rate = 0.09 * mini(a, 4)
		elif b > 0 and a == 0 and capturable(i, 1):
			# (winning back a flag the attackers took goes at half speed)
			rate = -0.09 * mini(b, 4) * (0.5 if G.mode == "assault" and pt["owner"] == 0 else 1.0)
		elif a == 0 and b == 0 and pt["owner"] >= 0:
			rate = 0.03 if pt["owner"] == 0 else -0.03     # an owned, empty point drifts back to its owner
		pt["prog"] = clampf(pt["prog"] + rate * dt, -1.0, 1.0)
		var owner = pt["owner"]
		if pt["prog"] >= 1.0:
			owner = 0
		elif pt["prog"] <= -1.0:
			owner = 1
		elif (owner == 0 and pt["prog"] <= 0.0) or (owner == 1 and pt["prog"] >= 0.0):
			owner = -1
		if owner != pt["owner"]:
			var prev = pt["owner"]
			pt["owner"] = owner
			pt["held_t"] = 0.0
			if owner == 0:
				pt["taken_t"] = G.sim_time
			G.main.on_point_changed(i, prev, owner)

static func _score(dt: float) -> void:
	match G.mode:
		"koth":
			var ko = points[0]["owner"]
			if ko >= 0 and not points[0]["contested"]:
				G.cap_score[ko] += dt * 0.5
				if G.cap_score[ko] >= G.limit:
					G.main.end_game(ko)
					return
		"capture", "commander":
			for pt in points:
				var o = pt["owner"]
				if o >= 0:
					G.cap_score[o] += dt * 0.75 / points.size()
					if G.cap_score[o] >= G.limit:
						G.main.end_game(o)
						return
		"frontline":
			var held = [0, 0]
			for pt in points:
				if pt["owner"] >= 0:
					held[pt["owner"]] += 1
			# every flag has to be held for a while, not just touched, before it's over
			for t in range(2):
				# (and never in the opening minutes, while both sides are still coming up to the line)
				all_t[t] = all_t[t] + dt if held[t] == points.size() and (points.size() >= 3 or G.sim_time > 240.0) and G.sim_time > 120.0 else 0.0
				if all_t[t] >= ALL_HOLD:
					G.main.end_game(t)
					return
				if held[t] == points.size() and all_t[t] < dt * 1.5:
					G.ui.radio(1 - t, "They hold every flag! Retake one within %d seconds or we've lost" % int(ALL_HOLD))
			bleed_t += dt
			if bleed_t >= 6.0:
				bleed_t = 0.0
				if held[0] > held[1]:
					_spend(1, held[0] - held[1])
				elif held[1] > held[0]:
					_spend(0, held[1] - held[0])
		"assault":
			var all_taken = true
			for pt in points:
				if pt["owner"] != 0:
					all_taken = false
			if all_taken:
				if G.night_op:
					G.ui.message("All three flags are ours, and it isn't light yet. The night assault has worked")
				G.main.end_game(0)
			elif G.night_op:
				var left = G.main.NIGHT_OP_T - (G.sim_time - G.night_op_t0)
				for mark in [300.0, 120.0, 60.0]:
					if left < mark and not night_said.has(mark):
						night_said[mark] = true
						for t in range(2):
							G.ui.radio(t, ("%d minutes to first light. Get those flags!" % int(mark / 60.0)) if t == 0 else ("%d minutes to first light. Hold on!" % int(mark / 60.0)))
				if left <= 0.0:
					G.ui.message("First light. The attackers are caught in the open: the night assault has failed")
					G.main.end_game(1)
		"laststand":
			_waves(dt)
		"breakthrough":
			var taken = 0
			for pt in points:
				if pt["owner"] == 0:
					taken += 1
			if phase == 0 and taken == points.size():
				phase = 1
				hold_t = 150.0
				G.ui.radio(0, "The line is ours! Dig in, the counter-attack is coming")
				G.ui.radio(1, "We've lost the line. All units, counter-attack!")
				for t in range(Reinforce.timers.size()):
					Reinforce.timers[t] = 999.0 if t == 1 else Reinforce.timers[t]
			elif phase == 1:
				hold_t -= dt
				if taken == 0:
					G.main.end_game(1)
				elif hold_t <= 0.0:
					G.main.end_game(0)
		"siege":
			siege_t -= dt
			var roads = 0
			for i in range(1, points.size()):
				if points[i]["owner"] != 0:
					roads += 1
			supply = maxf(0.0, supply - dt * (0.12 + 0.18 * roads))
			if points[0]["owner"] == 1:
				G.main.end_game(1)
			elif siege_t <= 0.0:
				G.main.end_game(0)
			elif supply <= 0.0 and G.alive_count(0) == 0:
				G.main.end_game(1)

# win conditions for the modes that aren't just about flags
static func _mode_step(dt: float) -> void:
	mode_t += dt
	match G.mode:
		"destroy", "commander":
			if mode_t < 3.0:
				return
			var alive_bases = []
			for t in range(G.team_count()):
				if Build.out[t] if t < Build.out.size() else false:
					continue
				if Build.hq_alive(t) or not Build.fobs(t).is_empty():
					alive_bases.append(t)
				elif t < Build.out.size():
					Build.out[t] = true
					G.ui.radio(t, "Our HQ and every FOB are gone. %s is out!" % G.TEAM_NAMES[t])
					for o in range(G.team_count()):
						if o != t:
							G.ui.radio(o, "%s's base is destroyed!" % G.TEAM_NAMES[t])
			if alive_bases.size() == 1:
				G.main.end_game(alive_bases[0])
		"sabotage":
			if mode_t < 3.0:
				return
			var left = 0
			for st in sab_targets:
				if not st["dead"]:
					left += 1
			if not sab_targets.is_empty() and left == 0:
				G.main.end_game(0)
			elif G.alive_count(0) == 0:
				G.main.end_game(1)

static func _spend(team: int, n: int) -> void:
	if G.mode != "frontline" and not (G.mode in ["assault", "breakthrough"] and team == 0):
		return
	tickets[team] = maxi(0, tickets[team] - n)
	if tickets[team] <= 0:
		G.main.end_game(1 - team)

static func on_death(s) -> void:
	if s.team < 2 and (G.mode == "frontline" or G.mode == "assault" or (G.mode == "breakthrough" and phase == 0)):
		_spend(s.team, 1)
	if G.mode == "laststand" and s.team == 0 and G.alive_count(0) == 0:
		G.main.end_game(1)

# last stand: waves of attackers, each larger than the last; defenders get a few fresh men between waves
static func _waves(dt: float) -> void:
	var attackers = G.alive_count(1)
	if wave_left > 0:
		wave_t -= dt
		if wave_t <= 0.0:
			var n = mini(wave_left, 8)
			wave_left -= n
			wave_t = 6.0
			if G.reinf_mode == "para":
				Reinforce.paradrop(1, n)
			else:
				Reinforce.truck(1, n)
		return
	if attackers > 0:
		return
	wave_t -= dt
	if wave_t > 0.0:
		return
	wave += 1
	wave_left = 4 + wave * 3
	wave_t = 0.0
	var fresh = mini(3, G.team_size - G.alive_count(0))
	for i in range(fresh):
		G.main.base_spawn(0)
	G.ui.message("Wave %d: %d attackers incoming" % [wave, wave_left])

# how much of a side's HQ is left before it counts as lost, 0-100
static func _hq_left(t: int) -> int:
	var h = Build.hq(t)
	if h == null:
		return 100
	if h["dead"]:
		return 0
	var n = h["cols"].size()
	if n == 0:
		return 100
	var alive = 0
	for c in h["cols"]:
		if c.alive:
			alive += 1
	var keep = 0.5 if G.mode == "destroy" else 0.3
	return clampi(int(round(100.0 * (float(alive) / n - keep) / (1.0 - keep))), 0, 100)

static func status_text() -> String:
	match G.mode:
		"frontline":
			return "tickets %d : %d" % [tickets[0], tickets[1]]
		"assault":
			if G.night_op:
				var left = maxf(0.0, G.main.NIGHT_OP_T - (G.sim_time - G.night_op_t0))
				return "attackers' tickets %d · first light in %d:%02d" % [tickets[0], int(left) / 60, int(left) % 60]
			return "attackers' tickets %d" % tickets[0]
		"laststand":
			return "wave %d" % wave
		"breakthrough":
			if phase == 0:
				return "break the line · tickets %d" % tickets[0]
			return "hold! %d:%02d" % [int(hold_t) / 60, int(hold_t) % 60]
		"siege":
			return "supply %d · %d:%02d left" % [int(supply), int(siege_t) / 60, int(siege_t) % 60]
		"destroy":
			# (how much of each HQ is still standing, so there's something to watch: the line used to read the
			# same from the first second to the last)
			var fb = Build.fobs(1).size()
			return "destroy their base · HQ %d%%%s · ours %d%%" % [_hq_left(1), (", %d FOB%s" % [fb, "" if fb == 1 else "s"]) if fb > 0 else "", _hq_left(0)]
		"sabotage":
			var left = 0
			for st in sab_targets:
				if not st["dead"]:
					left += 1
			return "targets left: %d" % left
	return Modes.status_text()
