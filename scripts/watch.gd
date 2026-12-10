class_name Watch
extends RefCounted
# Watchdogs: checks that run through every battle, every two seconds, for things that should never
# happen. Each finding is counted, written into the black box with who and where, and shown by the
# automatic tests; the build isn't published when the worst of them turn up (see --soak).
#   bad position       a man or one of the dead with a position that isn't a number
#   under the ground   a living man more than a metre below the ground, two checks running
#   in a wall          a living man's chest inside a wall, twice running
#   stuck              a man with a move order 3 m or more from where he was sent, who has moved less
#                      than 60 cm in 30 s and hasn't fired in 10
#   outside his house  a man sent to hold a house, a minute later not in it
#   the dead stuck     one of the dead after one of the living 3 m or more off, that has moved less than
#                      a metre in a minute and isn't tearing at anything or waiting where it was told
#   on its side        a vehicle lying on its side or its roof for 6 s
#   firing at a wall   a man whose rounds hit a wall or floor within 3 m of his muzzle 15 times in 10 s
#   vehicle stuck      a driven vehicle trying to get somewhere that has moved less than a metre in 20 s
#   idle in a fight    a man with a gun and rounds who has seen the enemy in the last 5 s, within
#                      60 m, and hasn't fired or moved for two minutes
#   killed by his own  a man killed by his own side (each one counted)
#   wave never ends    a horde wave that has gone on for ten minutes
#   slow               under 30 frames a second for 4 s running (in a test with no window, the battle
#                      itself taking over 30 ms a step), with what was on the field and on screen
#   lifted out of the ground   a man on his feet found more than a metre under the ground and put back
#                      on top by his own check (it says what was around him, to find out how he got there)
# A unit is counted for a kind of finding once in two minutes, however long it stays that way.
#
# Replays: with --replays=DIR (the soak, the monkey, the nightly test) each finding also saves the battle
# twice - as it was 20 to 40 s before, and as it is now - with a note of what was found, so the bug can be
# loaded and watched happening (--replay=FILE). Two of each kind and 24 in all, per run.

const KINDS = ["bad position", "under the ground", "in a wall", "stuck", "outside his house", "the dead stuck", "on its side", "firing at a wall", "vehicle stuck", "idle in a fight", "killed by his own", "wave never ends", "lifted out of the ground", "slow"]
# the ones that fail the build (the rest are counted and shown)
const FATAL = ["bad position", "under the ground"]

static var counts = {}
static var _seen = {}        # "kind:id" -> when it was last counted
static var _track = {}       # instance id -> [position, when it was there]
static var _flag = {}        # "kind:id" -> how many checks running it has been so
static var _t = 0.0
static var examples = {}     # kind -> the first few findings, in words
static var _wall_hits = {}   # instance id -> [times his rounds hit a wall at his muzzle]
static var _vtrack = {}      # vehicle instance id -> [position, when it was there]
static var _tk_n = 0         # how many of the friendly-fire deaths have been looked at
static var _wave = [-1, 0.0] # the horde wave, and when it began
static var replay_dir = ""   # where findings are saved as battles to watch again ("" = not saved)
static var verbose = false   # print each finding as it's found (--replay)
static var _snaps = []       # [when, the battle as it was], the last two, 20 s apart
static var _snap_t = -99.0
static var _saved = {}       # kind -> how many saved this run
static var _saved_n = 0

static func reset() -> void:
	counts = {}
	_seen = {}
	_track = {}
	_flag = {}
	examples = {}
	_wall_hits = {}
	_vtrack = {}
	_tk_n = Stats.tk_log.size()
	_wave = [-1, 0.0]
	_snaps = []
	_snap_t = -99.0
	_t = 0.0

# called by a man's own check when it finds him under the ground, before it puts him back on top
static func lifted(s, depth: float) -> void:
	if G.world == null:
		return
	_found("lifted out of the ground", s.get_instance_id(), "%s at %s, %.1f m under; %s" % [BugBox.who(s), BugBox.where(s.pos), depth, _under_why(s)])

# called by Combat.fire_ray when a round stops in a wall or floor within 3 m of where it was fired
static func wall_shot(s, o: Vector3) -> void:
	if s == null or not is_instance_valid(s) or s.zombie:
		return
	var uid = s.get_instance_id()
	var now = G.sim_time
	var a: Array = _wall_hits.get(uid, [])
	a.append(now)
	while not a.is_empty() and now - float(a[0]) > 10.0:
		a.pop_front()
	_wall_hits[uid] = a
	if a.size() >= 15:
		_found("firing at a wall", uid, "%s at %s, %d rounds into the wall in front of him in 10 s, aiming at %s%s" % [BugBox.who(s), BugBox.where(o), a.size(), BugBox.who(s.target) if s.target != null and is_instance_valid(s.target) else "nobody",
			", on foot with %s" % str(s.wid) if s.vehicle == null or not is_instance_valid(s.vehicle) else ", manning a %s's gun" % str(s.vehicle.kind)])
		a.clear()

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
	if verbose:
		print("WATCH %s %s: %s" % [BugBox.clock(G.sim_time), kind, text])
	if replay_dir != "":
		_save_replay(kind, text)

static func _write(path: String, d) -> void:
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_var(d)
		f.close()

static func _save_replay(kind: String, text: String) -> void:
	if int(_saved.get(kind, 0)) >= 2 or _saved_n >= 24 or Scenario.can_save() != "":
		return
	_saved[kind] = int(_saved.get(kind, 0)) + 1
	_saved_n += 1
	DirAccess.make_dir_recursive_absolute(replay_dir)
	# (the soak and the monkey save into the same folder: each run's files carry its own number)
	var base = "%s/%d_%02d_%s_%s_%s" % [replay_dir, OS.get_process_id(), _saved_n, kind.replace(" ", "-"), G.map_id, G.mode]
	var note = "%s %s on %s (%s)\n%s\n" % [BugBox.clock(G.sim_time), kind, G.map_id, G.mode, text]
	if not _snaps.is_empty():
		var old = _snaps[0]
		var d0: Dictionary = old[1]
		d0["name"] = "%s, %.0f s before" % [kind, G.sim_time - float(old[0])]
		_write(base + "_before.save", d0)
		note += "before.save: the battle %.0f s before it was found\n" % (G.sim_time - float(old[0]))
	var d = Scenario.capture_battle()
	d["name"] = kind + ", when found"
	d["when"] = Time.get_unix_time_from_system()
	_write(base + "_now.save", d)
	note += "now.save: the battle when it was found\nwatch it: godot --path . -- --replay=FILE [--secs=60] [--shots=DIR --look=X,Z]\n"
	var f = FileAccess.open(base + ".txt", FileAccess.WRITE)
	if f != null:
		f.store_string(note)
		f.close()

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

# standing on something built (a floor, a slab) whose top is at his feet: a post or a pillbox set into
# a hillside has its floor below the ground on the uphill side, and a man on it isn't under the ground
static func on_block(p: Vector3) -> bool:
	if G.world == null:
		return false
	for c in G.world.cell_at(p.x, p.z):
		if c.alive and p.x > c.lo.x and p.x < c.hi.x and p.z > c.lo.z and p.z < c.hi.z and absf(c.hi.y - p.y) < 0.35:
			return true
	return false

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
	# (the battle as it was, kept for the replays)
	if replay_dir != "" and G.sim_time - _snap_t >= 20.0 and Scenario.can_save() == "":
		_snap_t = G.sim_time
		var d = Scenario.capture_battle()
		d["when"] = Time.get_unix_time_from_system()
		_snaps.append([G.sim_time, d])
		if _snaps.size() > 2:
			_snaps.pop_front()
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
		# (two checks running: a man who drops through is put back on top by his own check within half a
		# second, and listed as lifted out of the ground; still under it two seconds later is a real fault)
		if _run("under the ground", uid, p.y < gy - 1.0 and not on_block(p)) >= 2:
			_found("under the ground", uid, "%s at %s, %.1f m below the ground; %s" % [BugBox.who(s), BugBox.where(p), gy - p.y, _under_why(s)])
		# in a wall, at the chest (low walls and sandbags are below it), two checks running
		var wc = _wall_at(Vector3(p.x, p.y + 1.15, p.z))
		if _run("in a wall", uid, wc != null) >= 2:
			_found("in a wall", uid, "%s at %s, in %s" % [BugBox.who(s), BugBox.where(p), _wall_text(wc)])
		# idle in a fight: sees the enemy close by, has a gun and rounds, and hasn't fired or moved in 2 min
		var tg2 = s.target
		if not s.is_player and not s.broken and tg2 != null and is_instance_valid(tg2) and tg2.state != "dead" and tg2.team != s.team \
				and now - float(s.seen_t) < 5.0 and G.dist2d(tg2.pos, p) < 60.0 and now - float(s.fired_t) > 120.0 and still > 120.0 \
				and s.cls != "medic" and (int(s.mag) > 0 or int(s.reserve) > 0) and s.wid != "" and s.wid != "none":
			_found("idle in a fight", uid, "%s at %s, %s in sight %.0f m off, hasn't fired in %.0f s, still for %.0f s; %s" % [BugBox.who(s), BugBox.where(p), BugBox.who(tg2), G.dist2d(tg2.pos, p), now - float(s.fired_t), still, fire_state(s)])
		var o = s.order
		if s.is_player or o == null or not (o is Dictionary):
			continue
		var op = o.get("point")
		if str(o.get("mode", "")) == "move" and op is Vector3 and G.dist2d(op, p) > 3.0 and still > 30.0 and now - float(s.fired_t) > 10.0:
			_found("stuck", uid, "%s at %s, sent to %s (%.0f m off, order '%s'), still for %.0f s, task %s" % [BugBox.who(s), BugBox.where(p), BugBox.where(op), G.dist2d(op, p), str(o.get("tag", "")), still, str(s.task)])
		if o.has("in") and o["in"] != null and int(o["in"]) >= 0:
			if not o.has("t0"):
				o["t0"] = now
			# (not a medic gone out to the wounded, nor a man on his way back in)
			elif now - float(o["t0"]) > 60.0 and Doors.building_at(p) != int(o["in"]) and now - float(s.fired_t) > 10.0 \
					and not (str(s.task) in ["patch", "medic", "drag", "stretcher", "help_walk", "crawl_med"]) \
					and not (s.move_target is Vector3 and Doors.building_at(s.move_target) == int(o["in"])) \
					and not (o.get("point") is Vector3 and G.dist2d(o["point"], p) < 2.0) \
					and not (o.get("point") is Vector3 and s.move_target is Vector3 and G.dist2d(o["point"], s.move_target) < 3.0):
				# (nor one still on his way to that place)
				# (nor a man at the place he was given: a doorway of the house is one of its places, and it
				# stands on the line of the wall, just outside the house as building_at reckons it)
				_found("outside his house", uid, "%s at %s, sent to hold the house at %s a minute ago; order %s to %s, task %s, going to %s; %s" % [BugBox.who(s), BugBox.where(p), BugBox.where(Vector3(W.buildings[int(o["in"])]["x"], 0, W.buildings[int(o["in"])]["z"])),
					str(o.get("tag", o.get("mode", ""))), BugBox.where(o["point"]) if o.get("point") is Vector3 else "-", str(s.task), BugBox.where(s.move_target) if s.move_target is Vector3 else "nowhere", fire_state(s)])
	# (forget the ones that have gone)
	if _track.size() > G.soldiers.size() * 2 + 50:
		var keep = {}
		for s in G.soldiers:
			if is_instance_valid(s) and _track.has(s.get_instance_id()):
				keep[s.get_instance_id()] = _track[s.get_instance_id()]
		_track = keep
	# slow
	var fps = Engine.get_frames_per_second()
	var headless = DisplayServer.get_name() == "headless"
	var slow_now = (float(G.main.sim_ms) > 30.0) if headless else (fps > 0 and fps < 30 and DisplayServer.window_is_focused())
	if _run("slow", 3000000, slow_now) >= 2:
		_found("slow", 3000000, _slow_text(fps, headless))
	# killed by his own side
	while _tk_n < Stats.tk_log.size():
		_tk_n += 1
		_found("killed by his own", 1000000 + _tk_n, str(Stats.tk_log[_tk_n - 1]))
	# a horde wave that never ends
	# (not when the player is the horde: there the waves are whatever he sends, and wave 4 is fixed)
	if G.mode == "horde" and Hive.on == "":
		if int(Modes.horde_wave) != int(_wave[0]):
			_wave = [int(Modes.horde_wave), now]
		elif now - float(_wave[1]) > 600.0:
			_found("wave never ends", 2000000 + int(_wave[0]), "wave %d has gone on for %.0f s, %d of the dead still up" % [int(_wave[0]), now - float(_wave[1]), _dead_up()])
	for v in G.vehicles:
		if not is_instance_valid(v) or v.dead:
			continue
		# a driven vehicle with somewhere to go that isn't getting anywhere
		var vid = v.get_instance_id()
		var vp: Vector3 = v.global_position
		var vt = _vtrack.get(vid)
		if vt == null or G.dist2d(vt[0], vp) > 1.0:
			_vtrack[vid] = [vp, now, 0, 0]
			vt = _vtrack[vid]
		var drv = v.driver()
		# (nobody at the wheel - the driver shot dead, a new one on his way over - isn't stuck: the clock starts
		# when someone is driving it. Before, the time it stood empty counted, because "why" still said "drive"
		# from before the driver died, and every jeep reported stuck had lost its driver to a bullet 20-30 s
		# earlier, the new driver had just climbed in, and the report fired the moment he sat down.)
		if drv == null or not is_instance_valid(drv):
			_vtrack[vid] = [vp, now, 0, 0]
			vt = _vtrack[vid]
		# (only when it's trying to drive: parked in its bay, waiting for the infantry before a built-up street,
		# holding at its stand-off, unloading - those set why to "w1".."w12" or "convoy" and are meant)
		var going = str(v.why) == "drive" and not v.path.is_empty() and G.dist2d(v.goal, vp) > 6.0 and G.sim_time >= float(v.get_meta("inf_wait", 0.0))
		# (trying to drive for most of the time it has stood there, not only at this moment: one parked in its
		# bay, or holding where it was sent, flicks to "drive" for a moment now and then as it looks again,
		# and more than half of the vehicles this reported had been parked or holding the whole time)
		vt[3] = int(vt[3]) + 1
		if going:
			vt[2] = int(vt[2]) + 1
		var mostly = int(vt[2]) >= int(vt[3]) * 0.75
		if going and mostly and drv != null and is_instance_valid(drv) and not drv.is_player and now - float(vt[1]) > 20.0:
			# (in a test, the map round it too)
			if DisplayServer.get_name() == "headless" and not _seen.has("vehicle stuck:%d" % vid):
				StuckLog._dump(v)
			_found("vehicle stuck", vid, "%s at %s, going to %s (%.0f m off), still for %.0f s; %s" % [str(v.spec.get("name", "vehicle")), BugBox.where(vp), BugBox.where(v.goal), G.dist2d(v.goal, vp), now - float(vt[1]), _veh_why(v)])
		var up: Vector3 = v.global_transform.basis.y
		if _run("on its side", v.get_instance_id(), up.y < 0.35) >= 3:
			_found("on its side", v.get_instance_id(), "%s at %s" % [str(v.spec.get("name", "vehicle")), BugBox.where(v.global_position)])

static func _dead_up() -> int:
	var n = 0
	for s in G.soldiers:
		if is_instance_valid(s) and s.zombie and s.state != "dead":
			n += 1
	return n

# what's around a man found under the ground, for the report: what he was doing, and what a line straight
# down through him from above meets
static func _under_why(s) -> String:
	var p: Vector3 = s.pos
	var out = "task %s, state %s%s%s%s" % [str(s.task), str(s.state), ", vaulting" if s.vault != null else "", ", climbing" if s.climb != null else "", ", swimming" if s.swim else ""]
	if s.order is Dictionary:
		out += ", order '%s'" % str(s.order.get("tag", s.order.get("mode", "")))
	var hit = G.ray(p + Vector3(0, 8.0, 0), p - Vector3(0, 4.0, 0), G.L_WORLD, [])
	if hit.is_empty():
		out += ", nothing below him from 8 m up"
	else:
		var c = hit.collider.get_meta("col") if hit.collider.has_meta("col") else null
		out += ", from above a line down meets %s at %.1f m" % [_wall_text(c) if c != null else str(hit.collider.name), hit.position.y]
	var cs = []
	for c in G.world.cell_at(p.x, p.z):
		if c.alive and c.lo.y < p.y + 1.0 and c.hi.y > p.y - 1.0:
			cs.append(_wall_text(c))
	if not cs.is_empty():
		out += "; blocks at his height: " + ", ".join(cs.slice(0, 3))
	return out

# what a stuck vehicle was doing, for the report
static func _veh_why(v) -> String:
	var pushed = ""
	if v.has_meta("push_what"):
		pushed = "RAN INTO %s %.0f s ago | " % [str(v.get_meta("push_what")).substr(str(v.get_meta("push_what")).find(":") + 2), G.sim_time - float(v.get_meta("push_when", 0.0))]
	var tr: Array = v.get_meta("wtrail", [])
	var trs = []
	for e in tr:
		var q: Vector3 = e[0]
		trs.append("(%.0f,%.0f %.0f° %s thr %.1f st %.1f v %.1f)" % [q.x, q.z, q.y, str(e[1]), float(e[2]), float(e[3]), float(e[4])])
	var dv = v.driver()
	var dtxt = "none"
	if dv != null and is_instance_valid(dv):
		dtxt = "%s state %s hp %.0f vehicle-is-this %s" % [BugBox.who(dv), str(dv.state), float(dv.hp), str(dv.vehicle == v)]
	var seat_txt = []
	for i in range(v.seats.size()):
		var c = v.seats[i]
		seat_txt.append("-" if c == null else ("%s/%s" % [str(c.cls) if is_instance_valid(c) else "freed", str(c.task) if is_instance_valid(c) else ""]))
	var dcl = v.get_meta("drv_clean", [])
	if not dcl.is_empty():
		pushed += "driver dropped from the seat list %d times, last %.1f s ago: %s | " % [int(dcl[1]), G.sim_time - float(dcl[0]), str(dcl[2])]
	pushed += "drivers climbed in %d times (this jeep #%d) | " % [int(v.get_meta("drv_in", 0)), v.get_instance_id() % 100000]
	var dout = v.get_meta("drv_out", [])
	if not dout.is_empty():
		pushed += "driver taken out %d times, last %.1f s ago by: %s | " % [int(dout[1]), G.sim_time - float(dout[0]), str(dout[2])]
	pushed = "steps %d, last trail look %.1f s ago | driver %s | seats %s | hull %.0f%% tyres %d tracks %s fix_by %s fix_cd %.0f | towed %s | pos (%.1f,%.1f) node (%.1f,%.1f) | " % [v.step_n, G.sim_time - float(v.get_meta("wtrail_t", -99.0)), dtxt, ",".join(seat_txt),
		100.0 * v.hp / maxf(1.0, v.spec["hp"]), v.tyres, str(v.tracks_broken), "yes" if v.fix_by != null and is_instance_valid(v.fix_by) else "no",
		maxf(0.0, float(v.get_meta("fix_cd", 0.0)) - G.sim_time), str(v.towed_by != null), v.pos.x, v.pos.z, v.global_position.x, v.global_position.z] + pushed
	pushed += "ARC block %.1f pick %s brake %s | %s | " % [float(v.arc_block), str(v.arc_pick), str(v.brake_hard), str(v.get_meta("arc_dbg", "")).substr(0, 400)]
	if v.has_meta("held_dbg"):
		pushed += "HELD AT %s | " % str(v.get_meta("held_dbg"))
	pushed += "circled %d, no-progress rescues %d, unwedged %d | last 8 s: %s | " % [int(v.get_meta("circled", 0)), int(v.get_meta("noprog_n_total", 0)), int(v.get_meta("unw_n", 0)), " ".join(trs)]
	return pushed + _veh_why2(v)

static func _veh_why2(v) -> String:
	var mis = "-"
	if v.mission != null:
		mis = "%s stage %s wait %.1f" % [str(v.mission.get("type", "")), str(v.mission.get("stage", -1)), float(v.mission.get("wait", 0.0))]
	var near = []
	for o in G.vehicles:
		if o != v and is_instance_valid(o) and G.dist2d(o.pos, v.pos) < 10.0:
			near.append("%s%s %.0f m" % [str(o.kind), " (wreck)" if o.dead else "", G.dist2d(o.pos, v.pos)])
	var front = 0
	for sx in G.soldiers:
		if is_instance_valid(sx) and sx.state == "alive" and sx.vehicle == null and G.dist2d(sx.pos, v.pos + v.forward() * 4.0) < 4.0:
			front += 1
	# what's physically in front of it and behind it (the vehicle map can say clear when something isn't)
	var phys = []
	var fw: Vector3 = v.forward()
	var hl = float(v.spec.get("len", 5.0)) * 0.5
	for side in [1.0, -1.0]:
		for hgt in [0.5, 1.3]:
			var a = v.pos + Vector3(0, hgt, 0) + fw * side * (hl - 0.3)
			var h = G.ray(a, a + fw * side * 4.0, G.L_WORLD | G.L_VEH, [v.body] if "body" in v and v.body != null else [])
			if not h.is_empty():
				var cc = h.collider.get_meta("col") if h.collider.has_meta("col") else null
				phys.append("%s %.1f m %s at %.1f up: %s" % ["ahead" if side > 0 else "behind", a.distance_to(h.position), "low" if hgt < 1.0 else "high", hgt, _wall_text(cc) if cc != null else str(h.collider.name)])
	var g0 = G.world.ground_y(v.pos.x, v.pos.z)
	var g3 = G.world.ground_y(v.pos.x + fw.x * 3.0, v.pos.z + fw.z * 3.0)
	var phys_s = ("; ".join(phys) if not phys.is_empty() else "nothing in front or behind") + "; ground %+.1f m in 3 m ahead, tilt %.0f deg" % [g3 - g0, rad_to_deg(acos(clampf(v.global_transform.basis.y.y, -1.0, 1.0)))]
	phys_s += " | its last check: %s; unwedge failed %d" % [str(v.get_meta("prog_last", "none yet")), int(v.get_meta("unw_fail", 0))]
	phys_s += " | on rails %s, waiting for infantry %s, odometer %.0f m since its last check, check in %.1f s, supply watch %d" % [str(v._on_rails()), str(G.sim_time < float(v.get_meta("inf_wait", 0.0))), float(v.odo - v.odo_p), 10.0 - float(v.prog_t), int(v.sup_lv)]
	return phys_s + " | why '%s', mission %s, ordered %s, path %d/%d, speed %.2f, yielding %.1f, reversing %.1f, tries %d, detour %s, on road %s, in a building %s, men in front %d, near %s" % [
		str(v.why), mis, str(v.cmd != null), int(v.path_i), v.path.size(), float(v.speed), float(v.yield_t), float(v.reverse_t), int(v.stuck_n), str(v.detour != null),
		str(G.world.on_road(v.pos.x, v.pos.z)), str(G.world.inside_any(v.pos.x, v.pos.z, 1.0)), front, ", ".join(near) if not near.is_empty() else "nothing"]

# why a man isn't firing, in one line (the idle watchdog and --replay --follow)
static func fire_state(fol) -> String:
	var tg = fol.target
	var tgs = "none"
	if tg != null and is_instance_valid(tg):
		tgs = "%s %.0f m, seen %.1f s ago, line %s" % [BugBox.who(tg), fol.pos.distance_to(tg.pos), G.sim_time - float(fol.seen_t), "blocked" if G.blocked(fol.head_pos(), tg.chest()) else "clear"]
	var cv = "-"
	if fol.cover != null:
		cv = "%s%s" % [str(fol.cover.type), " upper" if fol.cover.upper else ""]
	return "target %s | last stop '%s' %.1f s ago, sees %s, aim %.2f/bearing %.2f/body %.2f/pitch %.2f | task %s, state %s, burst %d, burst_cd %.1f, fire_cd %.1f, reload %.1f, mag %d+%d | in cover %s (%s), peek %s, force %s, crouch %.1f, prone %s | gun blocked %s, block %.1f, hold fire %s, squad holding %s | up a tower %s, post %s, order %s, weapon %s" % [
		tgs, str(fol.nf_why), G.sim_time - fol.nf_t, "nobody" if fol.vis_t == null or not is_instance_valid(fol.vis_t) else BugBox.who(fol.vis_t),
		fol.aim_yaw, (atan2(fol.vis_t.pos.x - fol.pos.x, fol.vis_t.pos.z - fol.pos.z) if fol.vis_t != null and is_instance_valid(fol.vis_t) else 0.0), fol.body_yaw, fol.aim_pitch, str(fol.task), fol.state, fol.burst, fol.burst_cd, fol.fire_cd, fol.reload_t, fol.mag, fol.reserve,
		str(fol.in_cover), cv, str(fol.peek_vis), str(fol.force_peek), fol.crouch, str(fol.prone),
		str(fol.gun_blocked), fol.block_t, str(fol.get_meta("hold_fire", 0)), str(fol.squad != null and (fol.squad.get("dig", false) or (fol.squad.get("cmd") != null and str(fol.squad["cmd"].get("job", "")) == "defend"))),
		str(fol.tower != null), str(fol.cover != null and fol.cover.upper), str(fol.order.get("mode", "")) if fol.order is Dictionary else "-", str(fol.wid)]

static func _slow_text(fps: float, headless: bool) -> String:
	var alive = 0
	var down = 0
	var dead = 0
	var zed = 0
	for sx in G.soldiers:
		if not is_instance_valid(sx):
			continue
		if sx.state == "dead":
			dead += 1
		elif sx.state == "alive":
			alive += 1
			if sx.zombie:
				zed += 1
		else:
			down += 1
	var vl = 0
	for v in G.vehicles:
		if is_instance_valid(v) and not v.dead:
			vl += 1
	var out = "%s%.1f ms a step of the battle (%s a second) | men on their feet %d (the dead %d), down %d, bodies %d, vehicles %d (%d in all), rockets and shells in the air %d" % [
		"" if headless else "%.0f frames a second, " % fps, float(G.main.sim_ms), "30" if G.main.half_rate else "60", alive, zed, down, dead, vl, G.vehicles.size(), Combat.rockets.size()]
	if not headless:
		out += " | draw calls %d, objects %d, video memory %.0f MB, frame %.1f ms, physics %.1f ms" % [
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0]
	return out
