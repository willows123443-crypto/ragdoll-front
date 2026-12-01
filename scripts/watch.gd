class_name Watch
extends RefCounted
# Watchdogs: checks that run through every battle, every two seconds, for things that should never
# happen. Each finding is counted, written into the black box with who and where, and shown by the
# automatic tests; the build isn't published when the worst of them turn up (see --soak).
#   bad position       a man or one of the dead with a position that isn't a number
#   under the ground   a living man more than a metre below the ground
#   in a wall          a living man's chest inside a wall, twice running
#   stuck              a man with a move order 3 m or more from where he was sent, who has moved less
#                      than 60 cm in 30 s and hasn't fired in 10
#   outside his house  a man sent to hold a house, a minute later not in it
#   the dead stuck     one of the dead after one of the living 3 m or more off, that has moved less than
#                      a metre in a minute and isn't tearing at anything or waiting where it was told
#   on its side        a vehicle lying on its side or its roof for 6 s
# A unit is counted for a kind of finding once in two minutes, however long it stays that way.

const KINDS = ["bad position", "under the ground", "in a wall", "stuck", "outside his house", "the dead stuck", "on its side"]
# the ones that fail the build (the rest are counted and shown)
const FATAL = ["bad position", "under the ground"]

static var counts = {}
static var _seen = {}        # "kind:id" -> when it was last counted
static var _track = {}       # instance id -> [position, when it was there]
static var _flag = {}        # "kind:id" -> how many checks running it has been so
static var _t = 0.0
static var examples = {}     # kind -> the first few findings, in words

static func reset() -> void:
	counts = {}
	_seen = {}
	_track = {}
	_flag = {}
	examples = {}
	_t = 0.0

static func total() -> int:
	var n = 0
	for k in counts:
		n += int(counts[k])
	return n

static func summary() -> String:
	var out = []
	for k in KINDS:
		if int(counts.get(k, 0)) > 0:
			out.append("%s %d" % [k, int(counts[k])])
	return ", ".join(out) if not out.is_empty() else "nothing"

static func _found(kind: String, uid: int, text: String) -> void:
	var key = "%s:%d" % [kind, uid]
	if G.sim_time - float(_seen.get(key, -999.0)) < 120.0:
		return
	_seen[key] = G.sim_time
	counts[kind] = int(counts.get(kind, 0)) + 1
	if not examples.has(kind):
		examples[kind] = []
	if examples[kind].size() < 4:
		examples[kind].append("%s %s" % [BugBox.clock(G.sim_time), text])
	BugBox.note("watch", "%s: %s" % [kind, text])

# how many checks running a thing has been true (cleared when it isn't)
static func _run(kind: String, uid: int, on: bool) -> int:
	var key = "%s:%d" % [kind, uid]
	if not on:
		_flag.erase(key)
		return 0
	_flag[key] = int(_flag.get(key, 0)) + 1
	return int(_flag[key])

# the solid thing (wall, floor, box...) that a point is inside, if any: strictly inside, so standing
# against a wall or on a floor isn't
static func _wall_at(p: Vector3):
	for c in G.world.cell_at(p.x, p.z):
		if c.alive and p.x > c.lo.x + 0.02 and p.x < c.hi.x - 0.02 and p.y > c.lo.y + 0.02 and p.y < c.hi.y - 0.02 and p.z > c.lo.z + 0.02 and p.z < c.hi.z - 0.02:
			return c
	return null

static func _wall_text(c) -> String:
	var sz: Vector3 = c.hi - c.lo
	var what = "a solid block"
	for m in ["board", "stairbar", "fort", "vault"]:
		if c.has_meta(m):
			what = m
	return "%s %.1f x %.1f x %.1f m (from %.1f m up to %.1f)" % [what, sz.x, sz.y, sz.z, c.lo.y, c.hi.y]

static func _finite(p: Vector3) -> bool:
	return is_finite(p.x) and is_finite(p.y) and is_finite(p.z)

static func step(dt: float) -> void:
	if not G.started or G.attract or G.world == null:
		return
	_t += dt
	if _t < 2.0:
		return
	_t = 0.0
	var W = G.world
	var now = G.sim_time
	for s in G.soldiers:
		if not is_instance_valid(s) or s.state == "dead":
			continue
		var uid = s.get_instance_id()
		var p: Vector3 = s.pos
		if not _finite(p):
			_found("bad position", uid, "%s at %s" % [BugBox.who(s), str(p)])
			continue
		if s.vehicle != null or s.state != "alive":
			_track.erase(uid)
			continue
		# how far he has moved since he was last measured, and how long ago that was
		var tr = _track.get(uid)
		if tr == null or G.dist2d(tr[0], p) > (1.0 if s.zombie else 0.6):
			_track[uid] = [p, now]
			tr = _track[uid]
		var still = now - float(tr[1])
		if s.zombie:
			var tg = s.target
			if tg != null and is_instance_valid(tg) and tg.state != "dead" and G.dist2d(tg.pos, p) > 3.0 and still > 60.0:
				var waiting = Hive.on != "" and Hive.order != null and Hive.order["hold"]
				var tearing = now - float(s.get_meta("bar_t", -99.0)) < 3.0 or now - float(s.get_meta("tear_t", -99.0)) < 3.0
				if not waiting and not tearing and not s.has_meta("hive"):
					_found("the dead stuck", uid, "%s at %s, after %s %.0f m off, still for %.0f s" % [BugBox.who(s), BugBox.where(p), BugBox.who(tg), G.dist2d(tg.pos, p), still])
			continue
		# under the ground
		var gy = W.ground_y(p.x, p.z)
		if p.y < gy - 1.0:
			_found("under the ground", uid, "%s at %s, %.1f m below the ground" % [BugBox.who(s), BugBox.where(p), gy - p.y])
		# in a wall, at the chest (low walls and sandbags are below it), two checks running
		var wc = _wall_at(Vector3(p.x, p.y + 1.15, p.z))
		if _run("in a wall", uid, wc != null) >= 2:
			_found("in a wall", uid, "%s at %s, in %s" % [BugBox.who(s), BugBox.where(p), _wall_text(wc)])
		var o = s.order
		if s.is_player or o == null or not (o is Dictionary):
			continue
		var op = o.get("point")
		if str(o.get("mode", "")) == "move" and op is Vector3 and G.dist2d(op, p) > 3.0 and still > 30.0 and now - float(s.fired_t) > 10.0:
			_found("stuck", uid, "%s at %s, sent to %s (%.0f m off, order '%s'), still for %.0f s, task %s" % [BugBox.who(s), BugBox.where(p), BugBox.where(op), G.dist2d(op, p), str(o.get("tag", "")), still, str(s.task)])
		if o.has("in") and o["in"] != null and int(o["in"]) >= 0:
			if not o.has("t0"):
				o["t0"] = now
			elif now - float(o["t0"]) > 60.0 and Doors.building_at(p) != int(o["in"]) and now - float(s.fired_t) > 10.0:
				_found("outside his house", uid, "%s at %s, sent to hold the house at %s a minute ago" % [BugBox.who(s), BugBox.where(p), BugBox.where(Vector3(W.buildings[int(o["in"])]["x"], 0, W.buildings[int(o["in"])]["z"]))])
	# (forget the ones that have gone)
	if _track.size() > G.soldiers.size() * 2 + 50:
		var keep = {}
		for s in G.soldiers:
			if is_instance_valid(s) and _track.has(s.get_instance_id()):
				keep[s.get_instance_id()] = _track[s.get_instance_id()]
		_track = keep
	for v in G.vehicles:
		if not is_instance_valid(v) or v.dead:
			continue
		var up: Vector3 = v.global_transform.basis.y
		if _run("on its side", v.get_instance_id(), up.y < 0.35) >= 3:
			_found("on its side", v.get_instance_id(), "%s at %s" % [str(v.spec.get("name", "vehicle")), BugBox.where(v.global_position)])
