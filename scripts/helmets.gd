class_name Helmets
# A helmet knocked off (Soldier.drop_helmet) lies where it landed. A man of the same side with nothing on
# his head who comes within a few steps of one when things are quiet goes over, picks it up and puts it
# on: down on one knee for it, both hands to it, up onto his head.

static var loose: Array = []      # the helmets lying about (each knows its side: meta helm_team)
static var why = ""               # (the tests: why the last errand was given up)

static func dropped(rb: RigidBody3D, team: int) -> void:
	rb.set_meta("helm_team", team)
	loose.append(rb)
	if loose.size() > 60:
		loose.pop_front()

static func clear() -> void:
	loose.clear()

static func bare(s) -> bool:
	if s.parts.size() < 3:
		return false
	for ch in s.parts[2].get_children():
		if ch.has_meta("helmet"):
			return false
	return true

# (what a man is doing when it's fine to step aside for a moment: holding, moving up, on his way somewhere)
const FREE = ["hold", "advance", "move", "defend", "objective", "regroup", "follow", "fight", "patrol"]

static func _calm(s) -> bool:
	return s.state == "alive" and not s.is_player and not s.zombie and not s.broken and s.vehicle == null and (s.task == null or s.task in FREE) \
		and s.vis_t == null and s.supp < 0.3 and s.dragging == null and s.hand_t == null and not ClassAI.busy(s)

# every half second or so: a bareheaded man near a helmet of his side's goes for it
static func look(s) -> void:
	if loose.is_empty() or s.has_meta("helm_go") or not _calm(s) or not bare(s):
		return
	var best = null
	var bd = 5.0
	for i in range(loose.size() - 1, -1, -1):
		var rb = loose[i]
		if not is_instance_valid(rb):
			loose.remove_at(i)
			continue
		if int(rb.get_meta("helm_team", -1)) != s.team:
			continue
		var who = rb.get_meta("claimed") if rb.has_meta("claimed") else null
		if who != null and is_instance_valid(who) and who.state == "alive" and who.has_meta("helm_go"):
			continue
		# (still rolling: wait for it to stop; the debris keeper freezes it once it has)
		if (not rb.freeze and rb.linear_velocity.length_squared() > 0.1) or absf(rb.global_position.y - s.pos.y) > 1.2:
			continue
		var d = G.dist2d(rb.global_position, s.pos)
		if d < bd:
			bd = d
			best = rb
	if best == null:
		return
	best.set_meta("claimed", s)
	# (held where it lies: walking up to it he kicked it on ahead of him, and chased it across the field)
	best.freeze = true
	best.collision_layer = 0
	best.set_meta("lifted", true)
	s.set_meta("helm_go", {"rb": best, "t0": G.sim_time, "grab": -1.0, "from": Vector3.ZERO, "task": s.task})
	if s.cover != null:
		AI.release_cover(s)

static func _quit(s, rb, reason: String) -> void:
	why = reason
	s.remove_meta("helm_go")
	s.hand_t = null
	if rb != null and is_instance_valid(rb):
		rb.remove_meta("claimed")
		# (dropped again half way up: it falls back to the ground)
		if rb.has_meta("lifted"):
			rb.remove_meta("lifted")
			rb.collision_layer = G.L_DEBRIS
			rb.collision_mask = G.L_WORLD | G.L_DEBRIS
			rb.freeze = false

# each tick while he's about it: true while he's stooping for it and putting it on (nothing else is done)
static func go_tick(s) -> bool:
	var g: Dictionary = s.get_meta("helm_go")
	var rb = g["rb"]
	if rb == null or not is_instance_valid(rb) or s.state != "alive" or not bare(s):
		_quit(s, rb, "gone")
		return false
	# shot at, an enemy in sight, given something to do: never mind the helmet
	if s.vis_t != null or s.supp > 0.4 or s.task != g["task"] or s.broken or s.vehicle != null or G.sim_time - float(g["t0"]) > 12.0:
		_quit(s, rb, "vis %s supp %.2f task %s/%s broken %s veh %s time %.1f" % [s.vis_t != null, s.supp, str(s.task), str(g["task"]), s.broken, s.vehicle != null, G.sim_time - float(g["t0"])])
		return false
	var hp: Vector3 = rb.global_position
	if float(g["grab"]) < 0.0:
		# (within arm's reach of it as he stoops: walking right onto it, he'd stop a step short and stand there)
		# (walking over: the rest of his tick runs, so he follows his path, but nothing new is decided)
		if G.dist2d(hp, s.pos) > 1.15:
			if s.move_target == null or G.dist2d(s.move_target, hp) > 0.5:
				AI.go_to(s, hp, 2.4)
			s.decide_t = maxf(s.decide_t, 0.4)
			return false
		AI.stop_move(s)
		g["grab"] = G.sim_time
		g["from"] = hp
		var to = hp - s.pos
		if to.length() > 0.1:
			s.body_yaw = atan2(to.x, to.z)
			s.aim_yaw = s.body_yaw
	var t = G.sim_time - float(g["grab"])
	s.crouch_t = 0.5
	var head: Node3D = s.parts[2]
	if t < 0.4:
		# down to it, both hands on it
		s.hand_t = hp + Vector3(0, 0.08, 0)
	elif t < 0.8:
		# up it comes, to his head
		rb.freeze = true
		rb.set_meta("lifted", true)
		var k = (t - 0.4) / 0.4
		var top: Vector3 = head.global_position + Vector3(0, 0.12, 0)
		rb.global_position = (g["from"] as Vector3).lerp(top, k * k * (3.0 - 2.0 * k))
		s.hand_t = rb.global_position + Vector3(0, 0.06, 0)
	else:
		put_on(s, rb)
		s.remove_meta("helm_go")
		s.hand_t = null
		s.decide_t = 0.0
	return true

static func put_on(s, rb) -> void:
	var head: Node3D = s.parts[2]
	for b in rb.get_children():
		if b.has_meta("helmet"):
			b.reparent(head, false)
			if b.has_meta("hlocal"):
				b.transform = b.get_meta("hlocal")
			if b is MeshInstance3D:
				b.layers = 2
	loose.erase(rb)
	rb.queue_free()
	Soldier.helmets_on += 1
