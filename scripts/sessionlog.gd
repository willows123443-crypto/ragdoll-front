class_name SessionLog
extends RefCounted
# The playtest report. While someone plays, it keeps a short account of the whole session: what they
# clicked on the title screen, each battle they started (mode, map, how long it ran, how it ended, how
# smoothly it ran on their machine, how long before the first man fell, what they did in it), how far
# they got in the First battle lesson and how long each step took them, the messages the game showed
# them, and any script errors. It's written to user://playtest_report.txt as it goes, so it survives
# the browser tab being closed, and the title screen's "Playtest report" button shows it with a button
# that copies it, to paste into a chat. Nothing leaves the player's machine unless they copy it.

const PATH = "user://playtest_report.txt"
const MAX_EVENTS = 400

static var t0_ms = 0                 # when the game was opened (real time)
static var events: Array = []        # [real seconds since opening, text]
static var battles: Array = []       # one Dictionary per battle started
static var cur = {}                  # the battle going on now (empty if none)
static var clicks = {}               # button label -> times pressed
static var tut = {}                  # lesson step name -> seconds spent on it
static var tut_step = ""
static var tut_t = 0.0
static var _fps_acc = 0.0
static var _fps_n = 0
static var _save_t = 0.0
static var _last_msg = ""
static var _started = false

static func now() -> float:
	return (Time.get_ticks_msec() - t0_ms) / 1000.0

static func clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]

static func start() -> void:
	if _started:
		return
	_started = true
	t0_ms = Time.get_ticks_msec()
	var sz = DisplayServer.window_get_size()
	note("Opened the game (version %s, %s, window %dx%d, graphics %s)" % [Career.VERSION, OS.get_name(), sz.x, sz.y, str(G.settings.get("graphics", "?"))])

static func note(text: String) -> void:
	if not _started:
		return
	events.append([now(), text])
	if events.size() > MAX_EVENTS:
		events.pop_front()
	_save_t = 0.0

# a title-screen or menu button pressed
static func click(label: String) -> void:
	clicks[label] = int(clicks.get(label, 0)) + 1
	note("Clicked \"%s\"" % label)

# a message shown to the player (repeats in a row are kept once)
static func message(text: String) -> void:
	if text == _last_msg or text.strip_edges() == "":
		return
	_last_msg = text
	note("The game said: %s" % text.substr(0, 140))

static func battle_started(o: Dictionary) -> void:
	# (not the battle playing behind the title screen: it's started "quiet")
	if not _started or G.attract or o.get("quiet", false):
		_close_battle("left for the title screen")
		return
	_close_battle("left for another battle")
	cur = {"mode": str(o.get("mode", "?")), "map": str(o.get("map", "?")), "start": now(), "first_kill": -1.0,
		"kills": 0, "fps_min": 999.0, "fps_sum": 0.0, "fps_n": 0, "low_s": 0.0, "msgs": 0, "end": "", "lesson": Tutorial.on}
	battles.append(cur)
	note("Started a battle: %s on %s%s" % [cur["mode"], cur["map"], " (the First battle lesson)" if Tutorial.on else ""])

static func kill() -> void:
	if cur.is_empty():
		return
	cur["kills"] += 1
	if cur["first_kill"] < 0.0:
		cur["first_kill"] = now() - float(cur["start"])

static func battle_over(win_team: int) -> void:
	if cur.is_empty():
		return
	_close_battle("won" if win_team == 0 else ("lost" if win_team >= 0 else "ended"))

static func _close_battle(how: String) -> void:
	if cur.is_empty():
		return
	cur["end"] = how
	cur["len"] = now() - float(cur["start"])
	note("Battle %s after %s" % [how, clock(cur["len"])])
	cur = {}
	save()

static func tutorial_step(name: String) -> void:
	if tut_step != "":
		tut[tut_step] = float(tut.get(tut_step, 0.0)) + (now() - tut_t)
	tut_step = name
	tut_t = now()
	note("Lesson step: %s" % name)

# every frame: how smoothly it's running, and saving now and then
static func frame(dt: float) -> void:
	if not _started:
		return
	if not cur.is_empty() and G.started and not G.over and dt > 0.0:
		var fps = 1.0 / dt
		_fps_acc += dt
		_fps_n += 1
		if _fps_acc >= 2.0:
			var avg = float(_fps_n) / _fps_acc
			cur["fps_sum"] += avg
			cur["fps_n"] += 1
			cur["fps_min"] = minf(cur["fps_min"], avg)
			if avg < 30.0:
				cur["low_s"] += _fps_acc
			_fps_acc = 0.0
			_fps_n = 0
	_save_t += dt
	if _save_t > 10.0:
		_save_t = 0.0
		save()

static func report() -> String:
	var L = []
	L.append("TIN HAT TACTICS - PLAYTEST REPORT")
	L.append("Version %s on %s. Session so far: %s." % [Career.VERSION, OS.get_name(), clock(now())])
	L.append("")
	L.append("BATTLES (%d)" % battles.size())
	for b in battles:
		var ln = float(b.get("len", now() - float(b["start"])))
		var fps = "-" if int(b["fps_n"]) == 0 else "%.0f fps on average, %.0f at worst, %s under 30 fps" % [float(b["fps_sum"]) / int(b["fps_n"]), float(b["fps_min"]), clock(b["low_s"])]
		L.append("- %s on %s%s: %s, %s. First man down after %s, %d down in all. %s" % [b["mode"], b["map"], " (lesson)" if b["lesson"] else "",
			"still going" if b["end"] == "" else str(b["end"]), clock(ln), "-" if float(b["first_kill"]) < 0.0 else clock(b["first_kill"]), int(b["kills"]), fps])
	if not tut.is_empty() or tut_step != "":
		L.append("")
		L.append("FIRST BATTLE LESSON (time on each step)")
		for k in Tutorial.STEPS:
			var nm = str(k[0])
			var t = float(tut.get(nm, 0.0)) + ((now() - tut_t) if nm == tut_step and Tutorial.on else 0.0)
			if tut.has(nm) or nm == tut_step:
				L.append("- %s: %s%s" % [nm, clock(t), "  (still on it)" if nm == tut_step and Tutorial.on else ""])
		L.append("Finished it: %s" % ("yes" if G.settings.get("tut_done", false) else "no"))
	if not clicks.is_empty():
		L.append("")
		L.append("BUTTONS PRESSED")
		var ks = clicks.keys()
		ks.sort_custom(func(a, b): return int(clicks[a]) > int(clicks[b]))
		for k in ks.slice(0, 25):
			L.append("- %s x%d" % [k, int(clicks[k])])
	if BugBox.err_n > 0:
		L.append("")
		L.append("ERRORS: %d (the last few below)" % BugBox.err_n)
		for e in BugBox.errors.slice(maxi(0, BugBox.errors.size() - 5)):
			L.append("- %s" % str(e[1]).substr(0, 200))
	L.append("")
	L.append("TIMELINE")
	for e in events:
		L.append("%s  %s" % [clock(e[0]), e[1]])
	return "\n".join(L)

static func save() -> void:
	var f = FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(report())
		f.close()

static func clear() -> void:
	events.clear()
	battles.clear()
	clicks.clear()
	tut.clear()
	tut_step = ""
	cur = {}
	t0_ms = Time.get_ticks_msec()
	note("Report cleared")
	save()
