class_name Prod
extends RefCounted
# Commander mode's war economy.
# Vehicles you buy are built one after another at your vehicle depot (a queue you can watch fill).
# Upgrades are researched at your HQ, one at a time.
# Supplies come by road: every so often a truck sets off from your edge of the map for each supply dump,
# and the points only count when it gets there. Lose the truck on the way and they're lost with it.

const TIME = {"jeep": 18.0, "technical": 16.0, "motorbike": 12.0, "halftrack": 30.0, "armoredcar": 38.0, "tank": 55.0,
	"heavytank": 75.0, "flametank": 60.0, "plough": 60.0, "atgun": 22.0, "ambulance": 18.0, "radar": 32.0, "jammer": 30.0, "bridger": 32.0, "oldtank": 50.0, "gunbus": 30.0, "techaa": 18.0}
const UPGRADES = {
	"armour": {"name": "Heavier armour", "cost": 30, "time": 60.0, "desc": "vehicles take a third less damage",
		"long": "every vehicle you have and buy afterwards takes a third less damage from bullets, rockets and shells"},
	"engineers": {"name": "Field engineering", "cost": 20, "time": 45.0, "desc": "engineers build twice as fast",
		"long": "engineers put up structures and repair them twice as fast (other soldiers who help build are unchanged)"},
	"artillery": {"name": "Heavy artillery", "cost": 30, "time": 60.0, "desc": "barrages fire more and bigger shells",
		"long": "artillery barrages fire twelve heavier shells instead of eight, so they hit harder and cover more ground"},
	"logistics": {"name": "Logistics", "cost": 20, "time": 45.0, "desc": "supply convoys carry half as much again",
		"long": "each supply truck run to a dump brings in half as many points again (12 instead of 8)"},
}
const CONVOY_EVERY = 45.0
const CONVOY_LOAD = 8

static var queues: Array = [[], []]
static var research: Array = [[], []]
static var done: Array = [{}, {}]
static var convoy_t: Array = [20.0, 20.0]

# ---------------------------------------------------------------- men trained at the HQ or a FOB
# Recruits in commander mode are trained at a base - the HQ, or the FOB nearest where they're wanted - and
# walk out of its door one after another, instead of coming in by lorry from the edge of the map (the lorries
# got stuck, were shot up on the way and let men off in odd places). Vehicles likewise drive out of the depot.
static var training: Array = [[], []]     # per side: {"cls", "t", "need", "site", "dest", "name", "cost"}
static var exiting: Array = []             # men walking out of a door: {"team", "cls", "site", "dest", "next", "q", "name", "i"}

# the base that trains them: the HQ, or the FOB nearest the spot they're wanted at
static func train_site(team: int, dest = null):
	var best = null
	var bd = 1e9
	for st in Build.sites:
		if st["team"] != team or not (st["kind"] in ["hq", "fob", "fob2"]) or not st["done"] or not Build.alive(st):
			continue
		var d = G.dist2d(st["p"], dest) if dest != null else (0.0 if st["kind"] == "hq" else 1000.0 + G.dist2d(st["p"], G.world.spawn[team]))
		if d < bd:
			bd = d
			best = st
	return best

# where a base's door is, and which way is out
static func door(st: Dictionary) -> Array:
	var f = Build._front(st)
	var sz: Vector2 = Build.KINDS[st["kind"]]["size"]
	var p: Vector3 = st["p"] + f * (maxf(sz.x, sz.y) * 0.5 + 1.6)
	p.y = G.world.ground_y(p.x, p.z)
	return [p, f]

# paid for: into the training queue at a base. False if the side has no base to train them (the caller sends
# a lorry as before)
static func recruit(team: int, cls: Array, dest = null, name: String = "Recruits", cost: int = 0) -> bool:
	if not active() or team >= training.size():
		return false
	var st = train_site(team, dest)
	if st == null:
		return false
	var need = 6.0 + 1.1 * cls.size()
	training[team].append({"cls": cls.duplicate(), "t": 0.0, "need": need, "site": st, "dest": dest, "name": name, "cost": cost})
	var ahead = 0
	for e in training[team]:
		if is_same(e["site"], st):
			ahead += 1
	G.ui.radio(team, "%s: training %s (%d s)%s" % [Build.KINDS[st["kind"]]["name"], name.to_lower(), int(need), "" if ahead <= 1 else ", %d ahead of them" % (ahead - 1)])
	return true

static func _train_step(dt: float) -> void:
	for t in range(training.size()):
		var busy = {}
		var i2 = 0
		while i2 < training[t].size():
			var e = training[t][i2]
			var st = e["site"]
			# the base went: train them somewhere else, or give the points back
			if st == null or not Build.alive(st):
				var other = train_site(t, e["dest"])
				if other == null:
					Support.points[t] += int(e["cost"])
					G.ui.radio(t, "%s lost: %s's training called off (+%d pts back)" % [Build.KINDS[st["kind"]]["name"] if st != null else "Base", e["name"].to_lower(), int(e["cost"])])
					training[t].remove_at(i2)
					continue
				e["site"] = other
				st = other
			# one lot at a time through each base's door (keyed by where it stands: a site itself as a key is
			# hashed through everything it holds)
			var bk: Vector3 = st["p"]
			if not busy.has(bk):
				busy[bk] = true
				e["t"] += dt
				if e["t"] >= e["need"]:
					training[t].remove_at(i2)
					exiting.append({"team": t, "cls": e["cls"], "site": st, "dest": e["dest"], "next": 0.0, "q": null, "name": e["name"], "i": 0})
					continue
			i2 += 1
	for k in range(exiting.size() - 1, -1, -1):
		var x = exiting[k]
		x["next"] -= dt
		if x["next"] > 0.0:
			continue
		var st2 = x["site"]
		if x["cls"].is_empty() or st2 == null or not Build.alive(st2):
			if x["cls"].is_empty() and x["team"] == 0:
				G.ui.radio(0, "%s out of the %s and %s" % [x["name"], Build.KINDS[st2["kind"]]["name"], "on their way" if x["dest"] != null else "waiting for orders"])
			exiting.remove_at(k)
			continue
		var d = door(st2)
		var f: Vector3 = d[1]
		var side = Vector3(f.z, 0, -f.x)
		var at: Vector3 = G.main._free_spot(d[0] + side * randf_range(-0.6, 0.6))
		G.main.force_cls = [x["cls"].pop_front()]
		AI.batch_begin({}, x["q"])
		var s = G.main.spawn_soldier(x["team"], at.x, at.z, "")
		x["q"] = AI.batch_end()
		G.main.force_cls = []
		x["next"] = 0.55
		if s == null:
			continue
		s.body_yaw = atan2(f.x, f.z)
		s.aim_yaw = s.body_yaw
		events["trained"] = int(events.get("trained", 0)) + 1
		if x["team"] == 0 and not G.ai_runs(0):
			# ours: on to where they were sent, or into a line outside the door to wait for orders
			if x["dest"] != null:
				s.order = {"mode": "move", "point": G.main._free_spot(x["dest"] + side * float(x["i"] % 4 - 1.5) * 1.6 + f * float(x["i"] / 4) * 1.6)}
			else:
				s.order = {"mode": "hold", "point": G.main._free_spot(d[0] + f * 6.0 + side * float(x["i"] % 5 - 2) * 1.4 + f * float(x["i"] / 5) * 1.5)}
		x["i"] += 1

static var events = {}

static func training_count(team: int) -> int:
	var n = 0
	if team < training.size():
		for e in training[team]:
			n += e["cls"].size()
	for x in exiting:
		if x["team"] == team:
			n += x["cls"].size()
	return n

static func reset() -> void:
	training = [[], []]
	exiting = []
	events = {}
	queues = [[], []]
	research = [[], []]
	done = [{}, {}]
	convoy_t = [20.0, 25.0]
	Logistics.reset()

static func active() -> bool:
	return G.mode == "commander"

static func queue_size(team: int) -> int:
	return queues[team].size() if team < queues.size() else 0

static func is_vehicle(what: String) -> bool:
	return TIME.has(what)

static func has(team: int, up: String) -> bool:
	return active() and team < done.size() and done[team].has(up)

# a vehicle that's been paid for joins the depot's queue
static func order(team: int, what: String) -> void:
	queues[team].append({"what": what, "t": 0.0, "need": TIME.get(what, 30.0)})
	if queues[team].size() > 1:
		G.ui.radio(team, "%s added to the depot's queue (%d waiting)" % [Support.NAMES[what].split(" (")[0], queues[team].size() - 1])
	else:
		G.ui.radio(team, "Depot: building a %s" % Support.NAMES[what].split(" (")[0].to_lower())

static func can_research(team: int, up: String) -> bool:
	if done[team].has(up):
		return false
	for r in research[team]:
		if r["what"] == up:
			return false
	return true

static func start_research(team: int, up: String) -> bool:
	if not can_research(team, up) or Support.points[team] < UPGRADES[up]["cost"]:
		return false
	Support.points[team] -= UPGRADES[up]["cost"]
	research[team].append({"what": up, "t": 0.0, "need": UPGRADES[up]["time"]})
	G.ui.radio(team, "HQ: work starts on %s" % UPGRADES[up]["name"].to_lower())
	return true

static func step(dt: float) -> void:
	if not active() or G.over:
		return
	for t in range(2):
		# the depot works through its queue (twice as fast with two depots)
		if not queues[t].is_empty():
			var depots = 0
			for st in Build.sites:
				if st["team"] == t and st["kind"] == "depot" and Build.alive(st):
					depots += 1
			if depots > 0:
				var q = queues[t][0]
				q["t"] += dt * (1.0 if depots == 1 else 1.6)
				if q["t"] >= q["need"] and _door_clear(t):
					queues[t].pop_front()
					_roll_out(t, q["what"])
		if not research[t].is_empty():
			var h = Build.hq(t)
			if h != null and Build.alive(h):
				var r = research[t][0]
				r["t"] += dt
				if r["t"] >= r["need"]:
					research[t].pop_front()
					done[t][r["what"]] = true
					G.ui.radio(t, "HQ: %s ready (%s)" % [UPGRADES[r["what"]]["name"], UPGRADES[r["what"]]["desc"]])
		pass
	_train_step(dt)
	Logistics.step(dt)

# a finished vehicle drives out of the depot (or in from the rear if the depot's gone)
static func _roll_out(team: int, what: String) -> void:
	var dep = null
	for st in Build.sites:
		if st["team"] == team and st["kind"] == "depot" and Build.alive(st):
			dep = st
			break
	if dep != null:
		_out_of(dep, team, what)
		G.ui.radio(team, "Depot: %s ready" % Support.NAMES[what].split(" (")[0].to_lower())
	else:
		Support.deliver(team, what)

# a vehicle called in (an ammunition lorry, an ambulance): out of the depot, or the HQ if there's no depot.
# False if there's neither, and it comes in from the rear as before
static func roll_out_at_base(team: int, what: String) -> bool:
	var b = vehicle_base(team)
	if b == null:
		return false
	_out_of(b, team, what)
	G.ui.radio(team, "%s out of the %s" % [Support.NAMES.get(what, what).split(" (")[0], Build.KINDS[b["kind"]]["name"]])
	return true

# where a side's vehicles come from in commander mode: the depot, or the HQ if there's no depot
static func vehicle_base(team: int):
	if not active():
		return null
	for st in Build.sites:
		if st["team"] == team and st["kind"] == "depot" and Build.alive(st):
			return st
	var h = Build.hq(team)
	if h != null and Build.alive(h):
		return h
	return null

# any vehicle that would drive in from the edge of the map (a lorry, an ambulance): out of the base instead
static func out_of_base(team: int, what: String):
	var b = vehicle_base(team)
	if b == null:
		return null
	return _out_of(b, team, what, false)

# out of a base's door, not in from the edge of the map: made just outside it facing out, and driven a few
# lengths clear so the next one has room
static func _out_of(dep: Dictionary, team: int, what: String, park_it: bool = true):
	var d = door(dep)
	var f: Vector3 = d[1]
	var side = Vector3(f.z, 0, -f.x)
	var sp: Dictionary = Vehicle.SPECS.get(what, {})
	var L = float(sp.get("len", 5.0))
	var at: Vector3 = d[0] + f * (L * 0.5)
	# (one still standing in the doorway: alongside it)
	for k in range(5):
		var taken = false
		for o in G.vehicles:
			if is_instance_valid(o) and not o.dead and G.dist2d(o.pos, at) < maxf(L, float(o.spec["len"])) * 0.6 + 1.0:
				taken = true
				break
		if not taken:
			break
		at += side * (float(sp.get("wid", 2.5)) + 2.0) * (1.0 if k % 2 == 0 else -2.0)
	at.y = G.world.ground_y(at.x, at.z)
	var v = G.main.spawn_vehicle(what, team, at, atan2(f.x, f.z), true)
	if v != null:
		events["rolled"] = int(events.get("rolled", 0)) + 1
		var park = G.main._free_spot(d[0] + f * (L + 10.0) + side * randf_range(-6.0, 6.0))
		if park_it and team == 0 and not G.ai_runs(0):
			v.command(park)
	return v

# nothing standing in the depot's doorway (the last one out not yet clear of it)
static func _door_clear(team: int) -> bool:
	for st in Build.sites:
		if st["team"] == team and st["kind"] == "depot" and Build.alive(st):
			var d = door(st)
			for v in G.vehicles:
				if is_instance_valid(v) and not v.dead and G.dist2d(v.pos, d[0] + d[1] * 3.0) < 6.0:
					return false
			return true
	return true

# one truck per supply dump, from our edge of the map
static func _send_convoys(team: int) -> void:
	var n = 0
	for st in Build.sites:
		if st["team"] != team or st["kind"] != "supply" or not Build.alive(st) or n >= 3:
			continue
		var tr = st.get("convoy")
		if tr != null and is_instance_valid(tr) and not tr.dead:
			continue        # the last one hasn't got there yet
		n += 1
		var start = Reinforce.offmap(Reinforce.clear_entry(team))
		var drop = G.world.park_spot(st["p"], null, start)
		var v = Vehicle.make("truck", team, start, atan2(drop.x - start.x, drop.z - start.z))
		var load = int(CONVOY_LOAD * (1.5 if has(team, "logistics") else 1.0))
		v.mission = {"type": "supply", "drop": drop, "exit": start, "stage": 0, "wait": 0.0, "site": st, "pts": load}
		AI.batch_begin(AI.CREW)
		var drv = G.main.spawn_soldier(team, start.x, start.z, "rifle")
		AI.batch_end()
		if drv == null:
			v.remove()
			continue
		drv.mount(v, 0)
		st["convoy"] = v
		var cargo = Node3D.new()
		v.add_child(cargo)
		for k in range(6):
			VModel.box(v, cargo, Vector3(0.95, 0.55, 0.65), Vector3(-0.55 + (k % 2) * 1.1, 1.75, -0.2 - (k / 2) * 1.2), Color(0.3, 0.33, 0.2).darkened(randf_range(0.0, 0.15)), {"b": 0.03})
		v.set_meta("cargo", cargo)
	if n > 0:
		G.ui.radio(team, "Supply convoy on the road (%d truck%s): keep the route clear" % [n, "" if n == 1 else "s"])

# what's going on, for the dock
static func status(team: int) -> String:
	var parts = []
	if not queues[team].is_empty():
		var q = queues[team][0]
		var s = "Depot: %s %d%%" % [Support.NAMES[q["what"]].split(" (")[0], int(100.0 * q["t"] / q["need"])]
		if queues[team].size() > 1:
			s += " (+%d)" % (queues[team].size() - 1)
		parts.append(s)
	if not research[team].is_empty():
		var r = research[team][0]
		parts.append("HQ: %s %d%%" % [UPGRADES[r["what"]]["name"], int(100.0 * r["t"] / r["need"])])
	if team < training.size() and not training[team].is_empty():
		var e = training[team][0]
		var s2 = "Training: %s %d%%" % [e["name"], int(100.0 * e["t"] / e["need"])]
		if training[team].size() > 1:
			s2 += " (+%d)" % (training[team].size() - 1)
		parts.append(s2)
	return "  ·  ".join(parts)
