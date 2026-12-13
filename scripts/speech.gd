extends Node
# Spoken words, made with ElevenLabs (tools/make_voices.py builds sounds/voices.pak from them):
#  - the soldiers' shouts. A man says out loud what is written over his head ("Reloading!", "Grenade!",
#    "Flank them!"), in one of two voices for his side: Americans for Alpha, Britons for Bravo, older,
#    rougher men for the militia. An officer or a radio operator passing an order on ("Requesting
#    support!", "Command says push!") is heard as if over a field radio.
#  - an announcer in a sandbox battle, calling the big moments: first blood, a tank destroyed, a side
#    breaking, the last man standing, who won.
#  - chatter on the net while you command a battle from above: your squads reporting in, asking for
#    support, the battery calling its shots, and the odd word between callsigns when nothing is going on.
# Each line in the pack is its own small MP3, unpacked when it is first wanted (a browser holds every sound
# it plays as raw samples, so only the lines that are spoken are ever unpacked, and old ones are let go).

var ok = false
var lines = {}            # voice -> {line: [offset, bytes, seconds]}
var styles = {}           # "alpha" / "bravo" / "mil" -> [voice, voice]
var radio_voices = {}     # style -> the voice heard on the commander's net
var mandown = {}          # style -> what a man shouts when a mate goes down (said in place of a name)
var data = PackedByteArray()
var cache = {}
var cache_order: Array = []
var re_num: RegEx
var re_name: RegEx

# what was said and what wasn't, for the tests
var dists = []
var missed = {}           # (the lines asked for that the pack hasn't got, for the tests)
var stats = {"shouts": 0, "spoken": 0, "no_line": 0, "radio": 0, "far": 0, "busy": 0, "ann": 0, "chat": 0}

func _ready() -> void:
	re_num = RegEx.create_from_string("\\d+")
	re_name = RegEx.create_from_string("\\b(" + "|".join(G.NAMES) + ")\\b")
	_load()
	for i in range(4):
		var p = AudioStreamPlayer3D.new()
		p.bus = G.audio.world_bus
		p.unit_size = 14.0
		p.max_distance = 120.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		shout_players.append(p)
	ann_player = AudioStreamPlayer.new()
	ann_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ann_player)
	chat_player = AudioStreamPlayer.new()
	add_child(chat_player)

func _load() -> void:
	var f = FileAccess.open("res://sounds/voices.pak", FileAccess.READ)
	if f == null:
		return
	if f.get_buffer(4).get_string_from_ascii() != "THV1":
		push_error("sounds/voices.pak is not a voice pack")
		return
	var jl = f.get_32()
	var index = JSON.parse_string(f.get_buffer(jl).get_string_from_utf8())
	if not (index is Dictionary):
		return
	data = f.get_buffer(f.get_length() - 8 - jl)
	lines = index.get("lines", {})
	styles = index.get("styles", {})
	radio_voices = index.get("radio", {})
	mandown = index.get("mandown", {})
	ok = not lines.is_empty()

func has(voice: String, key: String) -> bool:
	return lines.has(voice) and lines[voice].has(key)

func dur(voice: String, key: String) -> float:
	return float(lines[voice][key][2]) if has(voice, key) else 0.0

# a line as a sound, unpacked the first time it's wanted; the ninety most recently wanted are kept
func stream(voice: String, key: String) -> AudioStream:
	var ck = voice + "|" + key
	if cache.has(ck):
		cache_order.erase(ck)
		cache_order.append(ck)
		return cache[ck]
	if not has(voice, key):
		return null
	var e: Array = lines[voice][key]
	var m = AudioStreamMP3.new()
	m.data = data.slice(int(e[0]), int(e[0]) + int(e[1]))
	cache[ck] = m
	cache_order.append(ck)
	if cache_order.size() > 90:
		cache.erase(cache_order.pop_front())
	return m

# the pack knows a line with its numbers and names taken out: "Target, east, # metres." "{n}'s hit!"
func line_key(text: String) -> String:
	return re_name.sub(re_num.sub(text, "#", true), "{n}", true)

func _clock() -> float:
	return G.audio._clock()

func _vol() -> float:
	return linear_to_db(clampf(float(G.settings.get("voice_vol", 1.0)), 0.001, 1.0))

# ---------------------------------------------------------------- the soldiers' shouts
# In a firefight a man shouts every few seconds and dozens are shouting: all of it out loud would be a
# din (the wordless shout there used to be, forty times a minute, was the worst sound in the game). So a
# shout is heard only from close to where you are listening, no more than two at once (three when it's
# a grenade or a man down), not one on top of the start of another, and the same words not again from
# someone else straight away.
var shout_players: Array = []
var last_shout = -99.0
var said_at = {}
const URGENT = ["Grenade", "Frag", "Bomb", "Sniper", "down!", "Medic", "Doctor", "casualty", "I'm hit", "They got me", "Tank", "Incoming", "Get down", "RPG", "Rocket"]
const RADIO_CLS = ["officer", "radio"]

func _urgent(key: String) -> bool:
	for u in URGENT:
		if key.contains(u):
			return true
	return false

func bark(s, text: String) -> void:
	if not ok or not G.started or G.attract or not bool(G.settings.get("voices", true)):
		return
	if float(G.settings.get("voice_vol", 1.0)) <= 0.01:
		return
	if s == null or not is_instance_valid(s) or s.zombie or s.state == "dead" or s.parts.size() < 3:
		return
	stats["shouts"] += 1
	var st = Voice.style(s)
	var key = line_key(text)
	if key.contains("{n}"):
		key = str(mandown.get(st, ""))
	var vs: Array = styles.get(st, [])
	if vs.is_empty():
		return
	var voice: String = vs[s.id % vs.size()]
	var radio = s.cls in RADIO_CLS and has(voice, "R|" + key)
	var k2 = ("R|" + key) if radio else key
	if not has(voice, k2):
		stats["no_line"] += 1
		if missed.size() < 300:
			missed[st + "|" + key] = int(missed.get(st + "|" + key, 0)) + 1
		return
	var p: Vector3 = s.parts[2].global_position
	var urgent = _urgent(key)
	if dists.size() < 2000:
		dists.append(int(G.audio.cam_dist(p)))
	var mine = G.player != null and is_instance_valid(G.player) and (s == G.player or (s.squad != null and s.squad == G.player.squad))
	if G.audio.cam_dist(p) > (55.0 if urgent or mine else 38.0):
		stats["far"] += 1
		return
	var now = _clock()
	if now - last_shout < (0.35 if urgent else 0.9) or now < float(said_at.get(key, -99.0)) + 3.5:
		stats["busy"] += 1
		return
	var free_pl: AudioStreamPlayer3D = null
	var busy = 0
	for pl in shout_players:
		if pl.playing:
			busy += 1
		elif free_pl == null:
			free_pl = pl
	if free_pl == null or busy >= (3 if urgent else 2):
		stats["busy"] += 1
		return
	var occ = G.audio.occluded(p)
	free_pl.stream = stream(voice, k2)
	free_pl.global_position = p
	free_pl.volume_db = (0.0 if urgent else -2.0) - (6.0 if occ else 0.0) + G.audio.world_trim + G.audio.fx_db() + _vol()
	free_pl.attenuation_filter_cutoff_hz = 900.0 if occ else 9000.0
	# (each man a shade higher or lower than the next with the same voice)
	free_pl.pitch_scale = 0.96 + fmod(absf(s.seed_) * 3.17, 1.0) * 0.08
	free_pl.play()
	last_shout = now
	said_at[key] = now
	stats["spoken"] += 1
	if radio:
		stats["radio"] += 1

# ---------------------------------------------------------------- the announcer (sandbox battles)
# One voice over the whole battle, not placed in it. Things are queued and said one at a time, the most
# important first; a moment that has waited too long is dropped (news a minute old isn't news), and the
# same kind of thing isn't called again for a while.
var ann_player: AudioStreamPlayer
var ann_q: Array = []          # [key, prio, queued at]
var ann_next = 0.0
var ann_cd = {}
const ANN = "atlas"

func ann_on() -> bool:
	return ok and G.started and not G.attract and G.mode == "sandbox" and bool(G.settings.get("announcer", true)) and lines.has(ANN)

# kind: "tank", "breaking" ... (a line for a side: "breaking:Bravo", or the plain one if the side has a
# name of its own); prio 3 is never dropped
func announce(kind: String, prio: int = 1, cd: float = 20.0, team: int = -1) -> void:
	if not ann_on():
		return
	var key = kind
	if team >= 0 and team < G.TEAM_NAMES.size() and has(ANN, kind + ":" + str(G.TEAM_NAMES[team])):
		key = kind + ":" + str(G.TEAM_NAMES[team])
	elif not has(ANN, kind) and not has(ANN, kind + "#0"):
		return
	var now = _clock()
	# (the wait before the same thing again is per side: Alpha breaking doesn't keep Bravo's from being called)
	var ck = kind + (":%d" % team if team >= 0 else "")
	if now < float(ann_cd.get(ck, -99.0)):
		return
	ann_cd[ck] = now + cd
	ann_q.append([key, prio, now])

func _ann_tick() -> void:
	if not ann_on():
		# (left the battle, or turned off: nothing left over is said on the title screen)
		ann_q.clear()
		return
	if ann_q.is_empty() or ann_player.playing:
		return
	var now = _clock()
	if now < ann_next:
		return
	var best = -1
	for i in range(ann_q.size() - 1, -1, -1):
		var q: Array = ann_q[i]
		if int(q[1]) < 3 and now - float(q[2]) > (8.0 if int(q[1]) >= 2 else 5.0):
			ann_q.remove_at(i)
	for i in range(ann_q.size()):
		if best < 0 or int(ann_q[i][1]) > int(ann_q[best][1]):
			best = i
	if best < 0:
		return
	var key: String = ann_q[best][0]
	ann_q.remove_at(best)
	if not has(ANN, key):
		var vs = []
		for k in range(4):
			if has(ANN, key + "#%d" % k):
				vs.append(key + "#%d" % k)
		if vs.is_empty():
			return
		key = G.pick(vs)
	ann_player.stream = stream(ANN, key)
	ann_player.volume_db = 0.0 + G.audio.fx_db()
	ann_player.play()
	ann_next = now + dur(ANN, key) + 1.6
	stats["ann"] += 1

# what happens in a battle, as the announcer hears of it
var first_blood = false
var kills_at: Array = []       # [clock, position] of the last few kills, for a blast that took several
var said_start = false
var side_said = {}             # "break0", "last1" ... said once a battle
var leader = -1
var lead_t = 0.0
var watch_t = 0.0
var men0 = {}                  # the most each side has had up at once

func reset() -> void:
	ann_q.clear()
	chat_q.clear()
	first_blood = false
	kills_at.clear()
	said_start = false
	side_said.clear()
	leader = -1
	lead_t = 0.0
	men0.clear()
	ann_cd.clear()
	chat_cd.clear()
	squad_was.clear()
	chat_fill = _clock() + randf_range(25.0, 45.0)
	if ann_player != null and ann_player.playing:
		ann_player.stop()

func on_kill(s, attacker) -> void:
	if not ann_on() or s.zombie:
		return
	var now = _clock()
	if not first_blood and attacker != null and is_instance_valid(attacker) and attacker.team != s.team:
		first_blood = true
		announce("first_blood", 2, 999.0)
	# several down at once in one place: a shell or a grenade that did it
	kills_at.append([now, s.pos])
	while kills_at.size() > 8:
		kills_at.pop_front()
	var n = 0
	for k in kills_at:
		if now - float(k[0]) < 1.2 and (k[1] as Vector3).distance_to(s.pos) < 14.0:
			n += 1
	if n >= 3:
		announce("blast", 2, 25.0)
	if attacker != null and is_instance_valid(attacker) and attacker.team != s.team and attacker.kills in [5, 10, 15]:
		announce("streak", 1, 30.0)

func on_vehicle(v) -> void:
	if v.spec.get("air", false):
		announce("air", 2, 12.0)
	elif v.spec.get("tracked", false):
		announce("tank", 2, 12.0)
	elif not v.spec.get("static", false):
		announce("vehicle", 1, 20.0)

func on_end(t: int) -> void:
	if t >= 0:
		ann_q.clear()
		announce("wins", 3, 999.0, t)
	elif t == -1:
		announce("draw", 3, 999.0)

# what the whole battle looks like, once a second: a side breaking, down to its last man, wiped out, a
# side taking the lead or the tide turning
func _watch_battle() -> void:
	if not said_start and G.game_time > 1.5:
		said_start = true
		announce("start", 2, 999.0)
	var nt = G.team_count()
	var alive = []
	var broken = []
	for t in range(nt):
		alive.append(0)
		broken.append(0)
	for s in G.soldiers:
		if s.zombie or s.team < 0 or s.team >= nt or s.state == "dead" or s.state == "wounded":
			continue
		# (a man knocked flat for a moment, getting up, or still under his parachute is still in it: not
		# counting him had the last man standing called while his mate was picking himself up)
		if s.state in ["alive", "riding", "down", "getup", "chute"]:
			alive[s.team] += 1
			if s.broken:
				broken[s.team] += 1
	for t in range(nt):
		men0[t] = maxi(int(men0.get(t, 0)), alive[t])
		var others = 0
		for o in range(nt):
			if o != t:
				others = maxi(others, alive[o])
		if alive[t] >= 4 and broken[t] * 10 >= alive[t] * 4 and not side_said.has("break%d" % t):
			side_said["break%d" % t] = true
			announce("breaking", 2, 15.0, t)
		elif broken[t] * 10 < alive[t] * 1.5 and side_said.has("break%d" % t) and G.game_time > float(side_said.get("break_t%d" % t, 0.0)):
			# (rallied: they can break again, though not called again inside a minute)
			side_said.erase("break%d" % t)
			side_said["break_t%d" % t] = G.game_time + 60.0
		if alive[t] == 1 and int(men0[t]) >= 4 and others >= 2 and not side_said.has("last%d" % t):
			side_said["last%d" % t] = true
			announce("last_man", 2, 30.0)
		if alive[t] == 0 and int(men0[t]) >= 3 and nt > 2 and not side_said.has("wiped%d" % t):
			side_said["wiped%d" % t] = true
			announce("wiped", 2, 5.0, t)
	# who's ahead, on men still up: a clear lead (a fifth more than the next side, and three men at least),
	# held for a few seconds, and a change of leader not called more than once a minute
	var top = -1
	var second = 0
	for t in range(nt):
		if top < 0 or alive[t] > alive[top]:
			top = t
	for t in range(nt):
		if t != top:
			second = maxi(second, alive[t])
	if top >= 0 and alive[top] >= second + maxi(3, int(second * 0.2)) and G.game_time > 40.0:
		if top != leader:
			lead_t += 1.0
			if lead_t >= 4.0:
				var was = leader
				leader = top
				lead_t = 0.0
				if was >= 0:
					announce("turning" if randf() < 0.4 else "lead", 1, 60.0, top)
		else:
			lead_t = 0.0

# ---------------------------------------------------------------- chatter on the net (commanding from above)
var chat_player: AudioStreamPlayer
var chat_q: Array = []         # [kind, due, prio]
var chat_next = 0.0
var chat_cd = {}
var chat_fill = 0.0
var squad_was = {}             # squad id -> what it was doing

func chat_on() -> bool:
	return ok and G.started and not G.over and not G.attract and G.mode == "commander" and G.player == null \
		and G.pc != null and G.pc.rts and bool(G.settings.get("radio_chatter", true))

func _chat_voice() -> String:
	return str(radio_voices.get("mil" if Faction.militia(0) else "alpha", ""))

# kind: "under_fire", "contact", "ack" ... (one of the takes of it is picked)
func chatter(kind: String, delay: float = 0.0, prio: int = 1, cd: float = 20.0) -> void:
	if not chat_on():
		return
	var now = _clock()
	if now < float(chat_cd.get(kind, -99.0)):
		return
	chat_cd[kind] = now + cd
	chat_q.append([kind, now + delay, prio])

func _chat_tick() -> void:
	var now = _clock()
	if not chat_on():
		chat_q.clear()
		return
	# something now and then when nothing's going on: the net is never quite quiet
	if now > chat_fill:
		chat_fill = now + randf_range(35.0, 70.0)
		if chat_q.is_empty():
			chatter(G.pick(["filler", "filler", "moving", "in_pos"]), 0.0, 0, 20.0)
	if chat_q.is_empty() or chat_player.playing or now < chat_next:
		return
	var best = -1
	for i in range(chat_q.size() - 1, -1, -1):
		if now - float(chat_q[i][1]) > 8.0:
			chat_q.remove_at(i)
	for i in range(chat_q.size()):
		if float(chat_q[i][1]) <= now and (best < 0 or int(chat_q[i][2]) > int(chat_q[best][2])):
			best = i
	if best < 0:
		return
	var kind: String = chat_q[best][0]
	chat_q.remove_at(best)
	var voice = _chat_voice()
	var vs = []
	for k in range(4):
		if has(voice, kind + "#%d" % k):
			vs.append(kind + "#%d" % k)
	if vs.is_empty():
		return
	var key: String = G.pick(vs)
	G.audio.radio_click(false)
	chat_player.stream = stream(voice, key)
	chat_player.volume_db = -8.0 + G.audio.fx_db() + _vol()
	chat_player.pitch_scale = randf_range(0.97, 1.03)
	chat_player.play()
	chat_next = now + dur(voice, key) + randf_range(5.0, 9.0)
	chat_fill = maxf(chat_fill, now + 25.0)
	stats["chat"] += 1

# a warning down the side of the commander's screen (CmdHud.alert), by its key
func on_alert(key: String, text: String) -> void:
	if key.begins_with("pin") or key.begins_with("st"):
		chatter("under_fire", 0.3, 2)
	elif key.begins_with("con"):
		chatter("contact", 0.3, 1)
	elif key.begins_with("down"):
		chatter("casualty", 0.5, 1, 25.0)
	elif key.begins_with("sp"):
		chatter("armour" if text.begins_with("Armour") else "contact", 0.3, 2)

# a line in the radio log (G.ui.radio), from our side
func on_radio(team: int, text: String) -> void:
	if team != 0:
		if G.mode == "sandbox" and text.begins_with("Reinforcements have arrived"):
			announce("reinf", 1, 45.0)
		return
	if G.mode == "sandbox" and text.begins_with("Reinforcements have arrived"):
		announce("reinf", 1, 45.0)
	var t = text.to_lower()
	if t.begins_with("fire mission, grid"):
		chatter("fire", 0.4, 2, 6.0)
	elif t.begins_with("fire for effect"):
		# ("Rounds complete": once they're on their way)
		chatter("fire", 7.0, 1, 6.0)
	elif t.contains("we need help"):
		chatter("under_fire", 0.4, 2)
	elif t.contains("is ours") or t.begins_with("objective"):
		chatter("taken", 0.5, 2, 20.0)
	elif t.contains("pinned an enemy") or t.contains("enemy marked") or t.contains("cutting them down"):
		chatter("contact", 0.4, 1)
	elif t.contains("all units, attack") or t.contains("advance") or t.contains("everyone goes in"):
		chatter("moving", 1.5, 1)
	elif t.contains("has arrived") or t.contains("inbound") or t.contains("on station") or t.contains("on its way") or t.contains("on their way"):
		chatter("ack", 0.6, 1, 8.0)

# an order sent (the radio's click as you give it): now and then someone acknowledges it
func on_order() -> void:
	if randf() < 0.6:
		chatter("ack", randf_range(0.5, 0.9), 2, 6.0)

# squads arriving where they were sent, and objectives changing hands
func _watch_squads() -> void:
	for q in G.squads:
		if q["team"] != 0:
			continue
		var d: String = SquadCards.doing(q)[0]
		var was: String = squad_was.get(q["id"], "")
		squad_was[q["id"]] = d
		if was == "Moving" and d in ["Holding", "In cover"]:
			chatter("in_pos", 0.2, 1, 12.0)

func _process(dt: float) -> void:
	if not ok:
		return
	_ann_tick()
	if G.started and not G.attract:
		watch_t -= dt
		if watch_t <= 0.0:
			watch_t = 1.0
			if ann_on():
				_watch_battle()
			if chat_on():
				_watch_squads()
	_chat_tick()

# for the sound check in the settings: one of each, whatever the battle is doing
func sample(what: String, at: Vector3) -> void:
	if not ok:
		return
	var st = G.pick(["alpha", "bravo", "mil"])
	var voice: String = G.pick(styles.get(st, [""]))
	var keys = []
	match what:
		"shout", "officer":
			for k in lines.get(voice, {}).keys():
				if str(k).begins_with("R|") == (what == "officer"):
					keys.append(k)
			if keys.is_empty():
				return
			var pl: AudioStreamPlayer3D = shout_players[0]
			pl.stream = stream(voice, G.pick(keys))
			pl.global_position = at
			pl.volume_db = -4.0 + G.audio.fx_db() + _vol()
			pl.attenuation_filter_cutoff_hz = 9000.0
			pl.pitch_scale = 1.0
			pl.play()
		"announcer":
			keys = lines.get(ANN, {}).keys()
			ann_player.stream = stream(ANN, G.pick(keys))
			ann_player.volume_db = 0.0 + G.audio.fx_db()
			ann_player.play()
		"chatter":
			voice = str(radio_voices.get(st, ""))
			keys = lines.get(voice, {}).keys()
			if keys.is_empty():
				return
			G.audio.radio_click(false)
			chat_player.stream = stream(voice, G.pick(keys))
			chat_player.volume_db = -8.0 + G.audio.fx_db() + _vol()
			chat_player.pitch_scale = 1.0
			chat_player.play()
