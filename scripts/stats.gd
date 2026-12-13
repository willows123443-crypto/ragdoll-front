class_name Stats
extends RefCounted
# Battle statistics for the after-action report. Records outlive the soldiers (bodies get cleaned up).

static var roster: Array = []
static var teams: Array = []
static var cause = "shot"          # what is doing the damage just now: a shot or a blast
static var tk_log: Array = []
static var timeline: Array = []     # [game_time, [alive per team], [score per team]]
static var sample_t = 0.0

static func reset() -> void:
	death_log = []
	roster = []
	tk_log = []
	teams = []
	for t in range(G.team_count()):
		teams.append({"spawned": 0, "deaths": 0, "kills": 0, "shots": 0, "hits": 0, "dmg": 0.0, "heads": 0, "routs": 0, "teamkills": 0, "heals": 0, "vehicles_lost": 0})
	timeline = []
	sample_t = 0.0

static func register(s) -> void:
	s.rec = {"name": s.sname, "team": s.team, "weapon": s.W["name"], "kills": 0, "deaths": 0, "shots": 0, "hits": 0,
		"dmg": 0.0, "heads": 0, "routs": 0, "heals": 0, "spawn_t": G.game_time, "death_t": -1.0, "player": false, "leader": false}
	roster.append(s.rec)
	if s.team < teams.size():
		teams[s.team]["spawned"] += 1

static func _ok(s) -> bool:
	return s != null and is_instance_valid(s) and s.rec != null

static func shot(s) -> void:
	if _ok(s):
		s.rec["shots"] += 1
		teams[s.team]["shots"] += 1

static var hit_log = null    # (--rangetest: [side, gun, range] of every hit)
static func hit(attacker, victim, dmg: float) -> void:
	if hit_log != null and _ok(attacker) and attacker.team != victim.team and not attacker.zombie:
		hit_log.append([attacker.team, str(attacker.wid), G.dist2d(attacker.pos, victim.pos), Stats.cause])
	if _ok(attacker) and attacker.team != victim.team:
		attacker.rec["hits"] += 1
		attacker.rec["dmg"] += dmg
		teams[attacker.team]["hits"] += 1
		teams[attacker.team]["dmg"] += dmg

# what each man was doing when he was killed, for the AI tests (--deathwhy, --abtest)
static var death_log: Array = []
static func _death_note(victim, attacker) -> void:
	if victim.zombie or victim.is_player:
		return
	var moving = victim.move_target != null or victim.route != null
	var d = attacker.pos.distance_to(victim.pos) if attacker != null and is_instance_valid(attacker) else -1.0
	var where = "in cover" if victim.in_cover else ("in a building" if Doors.building_at(victim.pos) >= 0 else "in the open")
	death_log.append({"team": victim.team, "where": where, "moving": moving, "task": str(victim.task), "supp": float(victim.supp),
		"range": d, "cause": cause, "by_vehicle": attacker != null and is_instance_valid(attacker) and attacker.vehicle != null,
		"saw_him": attacker != null and is_instance_valid(attacker) and victim.target == attacker and G.sim_time - float(victim.seen_t) < 3.0,
		"fired_recently": G.sim_time - float(victim.fired_t) < 5.0, "prone": bool(victim.prone_t) if "prone_t" in victim else false})

static func killed(victim, attacker, head: bool) -> void:
	Career.killed(victim, attacker, head)
	if _ok(victim):
		victim.rec["deaths"] += 1
		victim.rec["death_t"] = G.game_time
		teams[victim.team]["deaths"] += 1
	if _ok(attacker):
		if attacker.team != victim.team:
			attacker.rec["kills"] += 1
			teams[attacker.team]["kills"] += 1
			if head:
				attacker.rec["heads"] += 1
				teams[attacker.team]["heads"] += 1
		else:
			teams[attacker.team]["teamkills"] += 1
			# (how it happened, for the tests)
			if not attacker.zombie:
				var how = "%s, %s, %d m" % [cause, attacker.wid, int(attacker.pos.distance_to(victim.pos))]
				# (for the watchdog: what fired it, and where it went off)
				if attacker.vehicle != null and is_instance_valid(attacker.vehicle):
					how += ", fired from a %s" % str(attacker.vehicle.kind)
				var nb = Combat.boom_near(victim.pos) if cause != "shot" else null
				if nb != null:
					var bp: Vector3 = nb[1]
					how += ", the blast %.0f m from him and %.0f m from the one who fired it" % [bp.distance_to(victim.pos), bp.distance_to(attacker.pos)]
				how += ", at %s" % BugBox.where(victim.pos)
				if attacker.is_player:
					how += " (the player)"
				if attacker == victim:
					how = cause + ", his own"
				tk_log.append(how)

static func rout(s) -> void:
	if _ok(s):
		s.rec["routs"] += 1
		teams[s.team]["routs"] += 1

static func healed(medic) -> void:
	if _ok(medic):
		medic.rec["heals"] += 1
		teams[medic.team]["heals"] += 1

static func step(dt: float) -> void:
	sample_t -= dt
	if sample_t > 0.0:
		return
	sample_t = 5.0
	var alive = []
	for t in range(G.team_count()):
		alive.append(G.alive_count(t))
	var pts = []
	var inc = []
	for t in range(G.team_count()):
		pts.append(Support.points[t] if t < Support.points.size() else 0)
		inc.append(Support.earned[t] if t < Support.earned.size() else 0)
	timeline.append([G.game_time, alive, G.score.duplicate(), pts, inc])

static func mvp(team: int = -1):
	var best = null
	for r in roster:
		if team >= 0 and r["team"] != team:
			continue
		var sc = r["kills"] * 100.0 + r["dmg"] + r["heals"] * 60.0
		if best == null or sc > best[0]:
			best = [sc, r]
	return best[1] if best != null and best[0] > 0.0 else null

static func vehicle_lost(team: int) -> void:
	if team < teams.size():
		teams[team]["vehicles_lost"] += 1
