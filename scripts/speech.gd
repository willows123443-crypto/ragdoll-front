class_name Speech
extends Node
# Spoken words, made with ElevenLabs (tools/make_voices.py builds sounds/voices.pak from them):
#  - the soldiers' shouts. A man says out loud what is written over his head ("Reloading!", "Grenade!",
#    "Flank them!"), in one of two voices for his side: Americans for Alpha, Britons for Bravo,
#    Australians for Charlie, Scots for Delta, older, rougher men for the militia. An officer or a radio
#    operator passing an order on ("Requesting support!", "Command says push!") is heard as if over a
#    field radio.
#  - talk in the quiet: two men standing together when nobody has seen the enemy for a while pass the
#    time ("Anybody got a smoke?" "Quit asking. You don't even smoke."), and stop dead at a shot.
#  - the sergeant answering you: pick a squad and he says which ("Second squad."), give an order and he
#    says he's on it ("Moving.", "Digging in.").
#  - the men cheering a tank brewed up, a whole side cheering when it has won, a squad breaking shouting
#    to run (crowd sounds, made with ElevenLabs Sound Effects; in sounds.pak).
#  - an announcer in a sandbox battle, calling the big moments: first blood, a tank destroyed, a side
#    breaking, the last man standing, who won.
#  - chatter on the net while you command a battle from above: your squads reporting in, asking for
#    support, the battery calling its shots, and the odd word between callsigns when nothing is going on.
# Each line in the pack is its own small MP3, unpacked when it is first wanted (a browser holds every sound
# it plays as raw samples, so only the lines that are spoken are ever unpacked, and old ones are let go).

var ok = false
var lines = {}            # voice -> {line: [offset, bytes, seconds]}
var styles = {}           # "alpha" / "bravo" / "charlie" / "delta" / "mil" -> [voice, voice]
var texts = {}            # voice -> {key: the words}, for a line whose key isn't its own words (subtitles, talk)
var alts = {}             # line -> other lines that mean the same (sounds/linealts.json, from the lists in the code)
var radio_voices = {}     # style -> the voice heard on the commander's net
var pilots = {}           # style -> the pilot's voice (P| lines, over the radio)
var officers = {}         # style -> your officer's voice (O| lines: "Second squad," "Move up!")
var mandown = {}          # style -> what a man shouts when a mate goes down (said in place of a name)
var data = PackedByteArray()
var cache = {}
var cache_order: Array = []
var re_num: RegEx
var re_name: RegEx

# what was said and what wasn't, for the tests
var dists = []
var missed = {}           # (the lines asked for that the pack hasn't got, for the tests)
var stats = {"shouts": 0, "spoken": 0, "no_line": 0, "radio": 0, "far": 0, "busy": 0, "ann": 0, "chat": 0,
	"talk": 0, "talk_cut": 0, "reply": 0, "cheer": 0, "victory": 0, "rout": 0, "subs": 0,
	"pilot": 0, "officer": 0, "crew": 0, "taunt": 0, "narrated": 0}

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
	talk_pl = AudioStreamPlayer3D.new()
	talk_pl.bus = G.audio.world_bus
	talk_pl.unit_size = 9.0
	talk_pl.max_distance = 70.0
	talk_pl.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(talk_pl)
	cmd_player = AudioStreamPlayer.new()
	add_child(cmd_player)
	taunt_pl = AudioStreamPlayer3D.new()
	taunt_pl.bus = G.audio.world_bus
	taunt_pl.unit_size = 16.0
	taunt_pl.max_distance = 220.0
	add_child(taunt_pl)
	crew_pl = AudioStreamPlayer3D.new()
	crew_pl.bus = G.audio.world_bus
	crew_pl.unit_size = 8.0
	crew_pl.max_distance = 45.0
	add_child(crew_pl)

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
	texts = index.get("texts", {})
	pilots = index.get("pilots", {})
	officers = index.get("officers", {})
	ok = not lines.is_empty()
	var af = FileAccess.open("res://sounds/linealts.json", FileAccess.READ)
	if af != null:
		var a = JSON.parse_string(af.get_as_text())
		if a is Dictionary:
			alts = a

func has(voice: String, key: String) -> bool:
	return lines.has(voice) and lines[voice].has(key)

# The voices were recorded per side, from scripts of the lines each side said most, so about seventy lines
# had a recording for Bravo's men and not Alpha's, and as many the other way: in a 90-second battle one
# shout in ten came out as a bubble with no voice. A man now picks, from the lines that mean the same, one
# his voice has (and the bubble shows that one).
func voiced(s, text: String) -> bool:
	var voice = voice_of(s)
	if voice == "":
		return false
	var key = line_key(text)
	if key.contains("{n}"):
		return true
	return has(voice, key) or has(voice, "R|" + key)

func _usable(s, text: String) -> bool:
	if voiced(s, text):
		return true
	var st = Voice.style(s)
	var sw = Voice.SWAP_MIL if st == "mil" else (Voice.SWAP_BRAVO if st == "bravo" else {})
	if sw.has(text):
		for t in sw[text]:
			if voiced(s, str(t)):
				return true
	return false

# one of a list of lines that mean the same: one this man's voice has, if any of them is
func pick_line(s, list: Array) -> String:
	if not ok or s == null or not is_instance_valid(s):
		return str(G.pick(list))
	var good = []
	for t in list:
		if _usable(s, str(t)):
			good.append(str(t))
	if good.is_empty():
		stats["pick_none"] = int(stats.get("pick_none", 0)) + 1
		return str(G.pick(list))
	if good.size() < list.size():
		stats["pick_swap"] = int(stats.get("pick_swap", 0)) + 1
	return str(G.pick(good))

# a line said straight from the code (not picked from a list there): if his voice hasn't got it, another
# from the same list in the code that it has, when the line is in only one such list (a line used for both
# "go" and "fall back" isn't swapped: the other lines would say the wrong thing)
func alt_line(s, text: String) -> String:
	if not ok or not alts.has(text) or s == null or not is_instance_valid(s) or voiced(s, text):
		return text
	var good = []
	for t in alts[text]:
		if voiced(s, str(t)):
			good.append(str(t))
	if good.is_empty():
		return text
	stats["alt"] = int(stats.get("alt", 0)) + 1
	return str(G.pick(good))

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

# whose voices a man speaks in: his side's (Voice.style), but the third and fourth sides have their own
# men, Australians and Scots, saying Alpha's and Bravo's lines (a four-side battle used to sound like two)
func vstyle(s) -> String:
	var st = Voice.style(s)
	if st == "alpha" and s.team == 2 and styles.has("charlie"):
		return "charlie"
	if st == "bravo" and s.team == 3 and styles.has("delta"):
		return "delta"
	return st

func voice_of(s) -> String:
	var vs: Array = styles.get(vstyle(s), [])
	return "" if vs.is_empty() else str(vs[s.id % vs.size()])

# the words of a line (its key, or what the pack says it is)
func words(voice: String, key: String) -> String:
	var t = texts.get(voice, {})
	return str(t[key]) if t is Dictionary and t.has(key) else key

# one of the takes of a line: the line itself, or "key#0".."key#4"
func _take(voice: String, key: String) -> String:
	if has(voice, key):
		return key
	var vs = []
	for k in range(6):
		if has(voice, key + "#%d" % k):
			vs.append(key + "#%d" % k)
	return "" if vs.is_empty() else str(G.pick(vs))

func _sub(who: String, voice: String, key: String) -> void:
	if not bool(G.settings.get("subtitles", true)) or G.ui == null or not G.ui.has_method("subtitle"):
		return
	stats["subs"] += 1
	G.ui.subtitle(who, words(voice, key), dur(voice, key))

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
	var st = vstyle(s)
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
		if missed.size() < 2000:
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
	_sub("Announcer", ANN, key)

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
	talk.clear()
	talk_used.clear()
	if talk_pl != null:
		talk_pl.stop()
	# (soon after the start: on most maps the shooting starts within a quarter of a minute, and after
	# that a quiet spell near where you're watching is rare)
	talk_next = _clock() + randf_range(3.0, 6.0)
	cheer_t = -99.0
	rout_t = -99.0
	rout_said.clear()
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
	if v.spec.get("air", false) or v.spec.get("tracked", false):
		_cheer_kill(v)
	if v.spec.get("air", false):
		announce("air", 2, 12.0)
	elif v.spec.get("tracked", false):
		announce("tank", 2, 12.0)
	elif not v.spec.get("static", false):
		announce("vehicle", 1, 20.0)

func on_end(t: int) -> void:
	if t >= 0:
		_cheer_win(t)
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
	var who = "Radio"
	if kind.begins_with("P|"):
		# a pilot of ours
		voice = str(pilots.get("alpha", ""))
		who = "Pilot"
	var key = _take(voice, kind)
	if key == "":
		return
	G.audio.radio_click(false)
	chat_player.stream = stream(voice, key)
	chat_player.volume_db = -8.0 + G.audio.fx_db() + _vol()
	chat_player.pitch_scale = randf_range(0.97, 1.03)
	chat_player.play()
	chat_next = now + dur(voice, key) + randf_range(5.0, 9.0)
	chat_fill = maxf(chat_fill, now + 25.0)
	stats["chat"] += 1
	if who == "Pilot":
		stats["pilot"] += 1
		chat_next = now + dur(voice, key) + 1.0
	_sub(who, voice, key)

# a pilot of ours on the net, from the commander's view: "Rolling in hot." "Off target." (team 0's air
# support only; the militia has none)
func pilot(team: int, kind: String, delay: float = 0.0) -> void:
	if team != 0 or Faction.militia(0) or pilots.is_empty():
		return
	chatter("P|" + kind, delay, 4, 3.0)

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

# ---------------------------------------------------------------- talk in the quiet
# Two men of a side standing within a few steps of each other, near where you're listening, when neither
# has seen the enemy for a while (or the nearest they know of is far off) and no shot has been heard for
# twenty seconds: one says something,
# the other answers. A shot, a man seeing the enemy, a man hit, and it stops mid-word. One exchange at a
# time, half a minute or more between them, and the same one not twice in a battle.
var talk_pl: AudioStreamPlayer3D
var talk = {}                  # {"a", "b", "n", "step", "at", "since", "st"}
var talk_next = 0.0
var talk_used = {}             # style -> the exchanges had this battle
var talk_t = 0.0

func talk_on() -> bool:
	return ok and G.started and not G.attract and not G.over and bool(G.settings.get("voices", true)) \
		and float(G.settings.get("voice_vol", 1.0)) > 0.01

func _calm(s) -> bool:
	return s != null and is_instance_valid(s) and s.state == "alive" and not s.zombie and not s.broken and not s.is_player \
		and s.vehicle == null and s.vis_t == null and s.supp < 0.15 \
		and (not s.has_seen or G.sim_time - s.seen_t > 25.0 or G.dist2d(s.last_seen, s.pos) > 90.0)

func _talk_line(s, key: String) -> void:
	var voice = voice_of(s)
	talk_pl.stream = stream(voice, key)
	talk_pl.global_position = s.parts[2].global_position
	talk_pl.volume_db = -7.0 + G.audio.world_trim + G.audio.fx_db() + _vol()
	talk_pl.pitch_scale = 0.96 + fmod(absf(s.seed_) * 3.17, 1.0) * 0.08
	talk_pl.attenuation_filter_cutoff_hz = 900.0 if G.audio.occluded(talk_pl.global_position) else 9000.0
	talk_pl.play()
	if G.fx != null and G.fx.has_method("bubble"):
		G.fx.bubble(s, words(voice, key), dur(voice, key) + 0.8)

func _talk_tick(dt: float) -> void:
	var now = _clock()
	if not talk.is_empty():
		var a = talk["a"]
		var b = talk["b"]
		# (a shot heard since they started, or either of them with something better to do: not another word)
		if not talk_on() or G.audio.last_shot > float(talk["since"]) or not _calm(a) or not _calm(b):
			if talk_pl.playing:
				talk_pl.stop()
				stats["talk_cut"] += 1
			talk.clear()
			talk_next = now + randf_range(20.0, 35.0)
			return
		if talk_pl.playing or now < float(talk["at"]):
			return
		if int(talk["step"]) == 0:
			talk["step"] = 1
			_talk_line(b, "T|%db" % int(talk["n"]))
			talk["at"] = now + 0.2
		else:
			talk.clear()
			talk_next = now + randf_range(30.0, 50.0)
		return
	if now < talk_next or not talk_on():
		return
	talk_t -= dt
	if talk_t > 0.0:
		return
	talk_t = 1.0
	if now - G.audio.last_shot < 20.0 or G.game_time < 4.0:
		return
	# men near where you're listening who have nothing on their minds
	var near = []
	for s in G.soldiers:
		if s.state == "alive" and not s.zombie and s.parts.size() >= 3 and G.audio.cam_dist(s.pos) < 28.0 and _calm(s):
			near.append(s)
			if near.size() >= 24:
				break
	for a in near:
		if a.id % 2 != 0:
			continue
		var st = vstyle(a)
		var vs: Array = styles.get(st, [])
		if vs.size() < 2:
			continue
		for b in near:
			if b == a or b.team != a.team or b.id % 2 != 1 or vstyle(b) != st or a.pos.distance_to(b.pos) > 6.0:
				continue
			var free = []
			for n in range(12):
				if has(str(vs[0]), "T|%da" % n) and has(str(vs[1]), "T|%db" % n) and not (n in talk_used.get(st, [])):
					free.append(n)
			if free.is_empty():
				return
			var n: int = G.pick(free)
			if not talk_used.has(st):
				talk_used[st] = []
			talk_used[st].append(n)
			talk = {"a": a, "b": b, "n": n, "step": 0, "at": 0.0, "since": now}
			_talk_line(a, "T|%da" % n)
			# (the answer comes a moment after the first man has finished)
			talk["at"] = now + dur(str(vs[0]), "T|%da" % n) + randf_range(0.35, 0.75)
			stats["talk"] += 1
			return

# ---------------------------------------------------------------- the sergeant answering you
# Pick a squad and its sergeant says which it is; give an order and he says he's on it. Heard as if he
# were beside you (not out in the battle: you'd seldom hear him from up there), and only one at a time.
var cmd_player: AudioStreamPlayer
var cmd_t = -99.0
const CMD_KEYS = {"move": "move", "patrol": "move", "garrison": "move", "cover": "move", "amove": "attack", "charge": "attack",
	"hold": "hold", "holdfire": "hold", "ambush": "hold", "fallback": "back", "free": "ack"}

func _cmd_say(s, key: String) -> String:
	if not ok or not G.started or G.attract or not bool(G.settings.get("voices", true)) or float(G.settings.get("voice_vol", 1.0)) <= 0.01:
		return ""
	if s == null or not is_instance_valid(s) or s.zombie:
		return ""
	var voice = voice_of(s)
	var k = _take(voice, key)
	if k == "":
		return ""
	cmd_player.stop()
	cmd_player.stream = stream(voice, k)
	cmd_player.volume_db = -6.0 + G.audio.fx_db() + _vol()
	cmd_player.pitch_scale = 0.96 + fmod(absf(s.seed_) * 3.17, 1.0) * 0.08
	cmd_player.play()
	cmd_t = _clock()
	stats["reply"] += 1
	# (the net's own "Roger" on top of him would be two men answering one order)
	chat_cd["ack"] = cmd_t + 8.0
	for i in range(chat_q.size() - 1, -1, -1):
		if chat_q[i][0] == "ack":
			chat_q.remove_at(i)
	return words(voice, k)

# a squad picked: "Second squad." (n is its number; 0 or more than six: "Ready.", "Sir?")
func reply_select(s, n: int) -> String:
	if _clock() - cmd_t < 0.5:
		return ""
	return _cmd_say(s, "C|sq%d" % n if n >= 1 and n <= 6 and has(voice_of(s), "C|sq%d" % n) else "C|sel")

# an order given (the kinds in PlayerCam.ACK): what he answered, or "" if there's no voice for it
func reply(s, kind: String) -> String:
	return _cmd_say(s, "C|" + str(CMD_KEYS.get(kind, "ack")))

# You give the order out loud first - your officer: "Second squad," "move up!" - and then the sergeant
# answers. n: the squad's number (1-6), 0 for men picked by hand ("You men,"), -1 for all of them.
const OFF_KEYS = {"move": "move", "patrol": "patrol", "garrison": "garrison", "cover": "cover", "amove": "attack", "charge": "charge",
	"hold": "hold", "holdfire": "holdfire", "ambush": "ambush", "fallback": "back", "free": "free", "wait": "wait", "go": "go"}
var cmd_q: Array = []          # [voice, key], played one after another on cmd_player
var cmd_next = 0.0

func officer_voice(s) -> String:
	return str(officers.get(vstyle(s), "")) if s != null and is_instance_valid(s) else ""

func order_and_reply(s, kind: String, n: int) -> String:
	if not ok or not G.started or G.attract or not bool(G.settings.get("voices", true)) or float(G.settings.get("voice_vol", 1.0)) <= 0.01:
		return ""
	if s == null or not is_instance_valid(s) or s.zombie:
		return ""
	var ov = officer_voice(s)
	var ok_key = _take(ov, "O|" + str(OFF_KEYS.get(kind, "move")))
	var sv = voice_of(s)
	var rk = _take(sv, "C|" + str(CMD_KEYS.get(kind, "ack")))
	cmd_q.clear()
	cmd_player.stop()
	if ok_key != "" and kind != "go":
		var nk = "O|sq%d" % n if n >= 1 and n <= 6 else ("O|all" if n < 0 else "O|you")
		if has(ov, nk):
			cmd_q.append([ov, nk, 0.06])
		cmd_q.append([ov, ok_key, 0.35])
		stats["officer"] += 1
	elif ok_key != "":
		cmd_q.append([ov, ok_key, 0.35])
		stats["officer"] += 1
	if rk != "":
		cmd_q.append([sv, rk, 0.0])
		stats["reply"] += 1
		chat_cd["ack"] = _clock() + 8.0
		for i in range(chat_q.size() - 1, -1, -1):
			if chat_q[i][0] == "ack":
				chat_q.remove_at(i)
	cmd_next = 0.0
	cmd_t = _clock()
	return words(sv, rk) if rk != "" else ""

# your officer alone (held orders: "Wait for my signal.", and the "Go! Go! Go!" that sends them)
func officer_says(s, kind: String) -> void:
	if not ok or not G.started or G.attract or not bool(G.settings.get("voices", true)):
		return
	var ov = officer_voice(s)
	var k = _take(ov, "O|" + str(OFF_KEYS.get(kind, kind)))
	if k == "":
		return
	cmd_q.clear()
	cmd_player.stop()
	cmd_q.append([ov, k, 0.2])
	cmd_next = 0.0
	stats["officer"] += 1

func _cmd_tick() -> void:
	if cmd_q.is_empty() or cmd_player.playing:
		return
	var now = _clock()
	if now < cmd_next:
		return
	var it = cmd_q.pop_front()
	cmd_player.stream = stream(str(it[0]), str(it[1]))
	cmd_player.volume_db = -6.0 + G.audio.fx_db() + _vol()
	cmd_player.pitch_scale = 1.0
	cmd_player.play()
	cmd_next = now + dur(str(it[0]), str(it[1])) + float(it[2])

# ---------------------------------------------------------------- cheers and a rout
var cheer_t = -99.0
var rout_t = -99.0
var rout_said = {}

# an enemy tank (or an aircraft) brewed up: the nearest of the men who saw it go up whoop
func _cheer_kill(v) -> void:
	if G.attract or not G.started:
		return
	var now = _clock()
	if now - cheer_t < 4.0:
		return
	var men = []
	for s in G.soldiers:
		if s.state == "alive" and not s.zombie and s.team >= 0 and s.team != v.team and not s.broken and s.pos.distance_to(v.pos) < 70.0 \
				and G.audio.cam_dist(s.pos) < 50.0:
			men.append(s)
	if men.size() < 2:
		return
	men.sort_custom(func(x, y): return G.audio.cam_dist(x.pos) < G.audio.cam_dist(y.pos))
	var c = Vector3.ZERO
	var k = mini(4, men.size())
	for i in range(k):
		c += men[i].parts[2].global_position
	cheer_t = now
	stats["cheer"] += 1
	G.audio.crowd("cheer", c / k, -3.0, randf_range(0.5, 0.9))
	if G.fx != null and G.fx.has_method("bubble"):
		G.fx.bubble(men[0], G.pick(["Yeah!", "Got him!", "Brewed up!", "Ha! Burn!"]), 1.6)

# the battle won: the side that won cheers, from where its men are (or faintly from their way, if they're
# nowhere near where you're watching)
func _cheer_win(t: int) -> void:
	if G.attract or not G.started:
		return
	var men = []
	for s in G.soldiers:
		if s.team == t and not s.zombie and s.state in ["alive", "riding", "down", "getup"]:
			men.append(s)
	if men.size() < 2:
		return
	men.sort_custom(func(x, y): return G.audio.cam_dist(x.pos) < G.audio.cam_dist(y.pos))
	var c = Vector3.ZERO
	var k = mini(6, men.size())
	for i in range(k):
		c += men[i].pos + Vector3(0, 1.5, 0)
	c /= k
	var vol = 0.0
	if G.audio.cam_dist(c) > 60.0 and G.audio.ear_ok:
		var dir: Vector3 = c - G.audio.ear_pos
		c = G.audio.ear_pos + dir.normalized() * 40.0
		vol = -5.0
	stats["victory"] += 1
	G.audio.crowd("victory", c, vol, 0.7)

# a man breaking: if the men around him are going too, they shout to run
func on_break(s) -> void:
	if G.attract or not G.started or s.zombie or s.state != "alive":
		return
	var now = _clock()
	var sq = s.squad["id"] if s.squad != null else -1
	if now - rout_t < 6.0 or now < float(rout_said.get(sq, -99.0)) or G.audio.cam_dist(s.pos) > 55.0:
		return
	var n = 0
	var c = Vector3.ZERO
	for o in G.soldiers:
		if o.team == s.team and o.broken and o.state == "alive" and not o.zombie and o.pos.distance_to(s.pos) < 12.0:
			n += 1
			c += o.parts[2].global_position
	if n < 2:
		return
	rout_t = now
	rout_said[sq] = now + 30.0
	stats["rout"] += 1
	G.audio.crowd("rout", c / n, -3.0, 0.0)

# ---------------------------------------------------------------- tank crews
# Close to a tank (within 32 m of where you're listening), you hear its crew over the intercom: the
# commander calling a target and the gunner answering ("Gunner, tank, two o'clock!" "Identified!"), the
# shot ("Fire!" "On the way!"), the loader ("Load AP!" "Up!"), the driver's orders as she moves off, backs
# up or stops, and the bad moments ("We're hit!", "Fire in the engine!", "Bail out!"). The commander speaks
# in his side's first voice, the crew in its second. The militia's old tanks have no intercom lines.
const TANKS = ["tank", "oldtank"]
var crew_pl: AudioStreamPlayer3D
var crew_q: Array = []          # [voice, key, vehicle]
var crew_next = 0.0
var crew_v = null               # the tank whose crew you're hearing (the nearest)
var crew_move = {}              # that tank: "state" (stopped / fwd / back), "t" (since when)

func _crew_voices(v) -> Array:
	if v == null or not is_instance_valid(v) or v.dead or not (v.kind in TANKS):
		return []
	var who = v.driver()
	if who == null:
		for s in v.seats:
			if s != null and is_instance_valid(s):
				who = s
				break
	if who == null:
		return []
	var vs: Array = styles.get(vstyle(who), [])
	if vs.size() < 2 or not has(str(vs[0]), "K|fire#0"):
		return []
	return vs

# the commander says one thing and the crew answers (either may be ""); urgent: said even if the crew has
# just spoken
func crew(v, cmd_key: String, crew_key: String = "", urgent: bool = false) -> void:
	if not talk_on() or v == null or not is_instance_valid(v) or G.audio.cam_dist(v.pos) > 32.0:
		return
	var vs = _crew_voices(v)
	if vs.is_empty():
		return
	var now = _clock()
	if not urgent and (now < crew_next or crew_pl.playing or not crew_q.is_empty()):
		return
	if urgent:
		crew_q.clear()
		crew_pl.stop()
	if cmd_key != "":
		var k = _take(str(vs[0]), cmd_key)
		if k != "":
			crew_q.append([str(vs[0]), k, v])
	if crew_key != "":
		var k2 = _take(str(vs[1]), crew_key)
		if k2 != "":
			crew_q.append([str(vs[1]), k2, v])
	crew_next = now + randf_range(5.0, 8.0)

func _crew_tick() -> void:
	if crew_q.is_empty() or crew_pl.playing:
		return
	var it = crew_q.pop_front()
	var v = it[2]
	if v == null or not is_instance_valid(v):
		crew_q.clear()
		return
	crew_pl.stream = stream(str(it[0]), str(it[1]))
	crew_pl.global_position = v.pos + Vector3(0, 1.8, 0)
	crew_pl.volume_db = -3.0 + G.audio.world_trim + G.audio.fx_db() + _vol()
	crew_pl.play()
	stats["crew"] += 1

# once a second: the tank nearest you, and its driver's orders as it moves off, backs up or stops
func _crew_watch() -> void:
	var best = null
	var bd = 32.0
	for v in G.vehicles:
		if not v.dead and v.kind in TANKS and v.driver() != null:
			var d = G.audio.cam_dist(v.pos)
			if d < bd:
				bd = d
				best = v
	if best != crew_v:
		crew_v = best
		crew_move = {"state": "", "t": G.sim_time}
	if best == null:
		return
	var sp: float = best.speed
	var st = "fwd" if sp > 1.2 else ("back" if sp < -0.8 else ("stop" if absf(sp) < 0.25 else str(crew_move.get("state", ""))))
	if st != str(crew_move.get("state", "")):
		var was = str(crew_move.get("state", ""))
		var held = G.sim_time - float(crew_move.get("t", 0.0))
		crew_move = {"state": st, "t": G.sim_time}
		if was != "" and held > 2.5:
			match st:
				"fwd":
					crew(best, "K|move", "K|drv#0")
				"back":
					crew(best, "K|back", "K|drv#1")
				"stop":
					if was == "fwd":
						crew(best, "K|stop", "")

# ---------------------------------------------------------------- taunts across the lines
# In a quiet spell (no shot heard for a dozen seconds) a man near you who knows where the enemy is, but
# can't see him to shoot, shouts something across at them ("Is that all you've got?"), and one of theirs
# near where he thinks they are shouts back. A minute or more between them.
var taunt_t = 0.0
var taunt_next = 0.0
var taunt_q = {}                # the answer to come: {"b", "key", "at"}
var taunt_pl: AudioStreamPlayer3D

func _shout_line(s, key: String) -> void:
	var voice = voice_of(s)
	taunt_pl.stream = stream(voice, key)
	taunt_pl.global_position = s.parts[2].global_position
	taunt_pl.volume_db = -2.0 + G.audio.world_trim + G.audio.fx_db() + _vol()
	taunt_pl.pitch_scale = 0.96 + fmod(absf(s.seed_) * 3.17, 1.0) * 0.08
	taunt_pl.attenuation_filter_cutoff_hz = 1500.0 if G.audio.occluded(taunt_pl.global_position) else 9000.0
	taunt_pl.play()
	if G.fx != null and G.fx.has_method("bubble"):
		G.fx.bubble(s, words(voice, key), dur(voice, key) + 0.8)

func _taunt_tick(dt: float) -> void:
	var now = _clock()
	if not taunt_q.is_empty():
		var b = taunt_q["b"]
		if now >= float(taunt_q["at"]) and not taunt_pl.playing:
			if b != null and is_instance_valid(b) and b.state == "alive" and G.audio.last_shot < float(taunt_q["since"]):
				_shout_line(b, str(taunt_q["key"]))
				stats["taunt"] += 1
			else:
				# (no answer: a shot was heard in between, or he's gone)
				var why = "taunt_cut_shot" if G.audio.last_shot >= float(taunt_q["since"]) else "taunt_cut_gone"
				stats[why] = int(stats.get(why, 0)) + 1
			taunt_q.clear()
		return
	if now < taunt_next or not talk_on() or not talk.is_empty():
		return
	taunt_t -= dt
	if taunt_t > 0.0:
		return
	taunt_t = 1.0
	if now - G.audio.last_shot < 12.0:
		return
	for a in G.soldiers:
		if a.state != "alive" or a.zombie or a.is_player or a.vehicle != null or a.broken or a.vis_t != null or a.supp > 0.2:
			continue
		if not a.has_seen or G.sim_time - a.seen_t > 60.0 or G.audio.cam_dist(a.pos) > 35.0:
			continue
		var dl = G.dist2d(a.last_seen, a.pos)
		if dl < 25.0 or dl > 110.0:
			continue
		var va = voice_of(a)
		var ka = _take(va, "X|t")
		if ka == "":
			continue
		# one of theirs near where he thinks they are, to answer
		var b = null
		var bb = 30.0
		for o in G.soldiers_near(a.last_seen):
			if o.team != a.team and o.team >= 0 and o.state == "alive" and not o.zombie and not o.is_player and o.vehicle == null:
				var d = G.dist2d(o.pos, a.last_seen)
				if d < bb:
					bb = d
					b = o
		if b == null:
			continue
		var kb = _take(voice_of(b), "X|r")
		if kb == "":
			continue
		_shout_line(a, ka)
		stats["taunt"] += 1
		taunt_q = {"b": b, "key": kb, "at": now + dur(va, ka) + randf_range(0.6, 1.2), "since": now}
		taunt_next = now + randf_range(60.0, 100.0)
		return

# ---------------------------------------------------------------- the narrator
# Learn to command: each step read out by the announcer as it comes up.
func narrate(step: int) -> void:
	if not ok or not bool(G.settings.get("voices", true)) or float(G.settings.get("voice_vol", 1.0)) <= 0.01:
		return
	var k = "N|%d" % step
	if not has(ANN, k):
		return
	ann_q.clear()
	ann_player.stop()
	ann_player.stream = stream(ANN, k)
	ann_player.volume_db = -2.0 + G.audio.fx_db() + _vol()
	ann_player.play()
	ann_next = _clock() + dur(ANN, k) + 1.0
	stats["narrated"] += 1

func _process(dt: float) -> void:
	if not ok:
		return
	_talk_tick(dt)
	_taunt_tick(dt)
	_cmd_tick()
	_crew_tick()
	_ann_tick()
	if G.started and not G.attract:
		watch_t -= dt
		if watch_t <= 0.0:
			watch_t = 1.0
			if ann_on():
				_watch_battle()
			if chat_on():
				_watch_squads()
			if talk_on():
				_crew_watch()
	_chat_tick()

# for the sound check in the settings: one of each, whatever the battle is doing
func sample(what: String, at: Vector3) -> void:
	if not ok:
		return
	var st = G.pick(["alpha", "bravo", "charlie", "delta", "mil"] if what in ["shout", "talk", "reply"] else ["alpha", "bravo", "mil"])
	var voice: String = G.pick(styles.get(st, [""]))
	var keys = []
	match what:
		"shout", "officer":
			for k in lines.get(voice, {}).keys():
				if str(k).begins_with("R|") == (what == "officer") and not str(k).begins_with("T|") and not str(k).begins_with("C|"):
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
		"talk", "reply":
			for k in lines.get(voice, {}).keys():
				if str(k).begins_with("T|" if what == "talk" else "C|"):
					keys.append(k)
			if keys.is_empty():
				return
			var k2: String = G.pick(keys)
			if what == "talk":
				talk_pl.stream = stream(voice, k2)
				talk_pl.global_position = at
				talk_pl.volume_db = -4.0 + G.audio.fx_db() + _vol()
				talk_pl.pitch_scale = 1.0
				talk_pl.play()
			else:
				cmd_player.stream = stream(voice, k2)
				cmd_player.volume_db = -6.0 + G.audio.fx_db() + _vol()
				cmd_player.pitch_scale = 1.0
				cmd_player.play()
		"cheer", "victory", "rout":
			G.audio.play(G.audio.snd(what + str(randi() % int(G.audio.CROWD[what]))), at, 0.0 + _vol(), 1.0)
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
