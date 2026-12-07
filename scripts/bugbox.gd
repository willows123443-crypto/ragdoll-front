class_name BugBox
extends RefCounted
# The black box. It keeps the last two minutes of what happened in a battle (orders, deaths, the radio,
# the watchdogs' findings, errors) so that a bug report shows what led up to the bug, not just the
# moment the player noticed it. It also catches the game's own script errors as they happen (Godot's
# Logger), which in a browser were never seen by anyone: those light the red counter on the HUD.
# F8 writes it all, with a picture, the settings and the battle itself, into one file (see report()).

const KEEP_SECS = 120.0
const MAX_LINES = 2000

static var lines: Array = []          # [battle time, kind, text]
static var errors: Array = []         # [battle time, text], every one since the game started (up to 200)
static var err_n = 0                  # script errors and engine errors since the game started
static var script_err_n = 0           # of those, errors in the game's own scripts
static var _mutex = Mutex.new()
static var _catcher = null
static var _pending: Array = []       # errors caught on another thread, filed on the next note()

class Catcher extends Logger:
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		# (warnings aren't errors; and the engine's own complaints at shutdown about resources still in
		# use aren't the game's)
		if error_type == ERROR_TYPE_WARNING or code.contains("resources still in use") or code.contains("ObjectDB instances leaked"):
			return
		var where = "%s:%d" % [file.get_file(), line]
		# An error raised on one of the engine's own threads: only the text is filed, under the lock, and
		# nothing else is touched (not the battle clock, not the script backtraces, which belong to the
		# main thread). Script running here at the same time as the game's own was the likeliest cause of a
		# rare crash in the test runs ("malloc(): corrupted top size", or a crash just after an engine
		# complaint that a thread had called into the scene).
		if OS.get_thread_caller_id() != OS.get_main_thread_id():
			BugBox._caught_off_thread("%s%s in %s (%s) [on another thread]" % ["SCRIPT ERROR: " if error_type == ERROR_TYPE_SCRIPT else "ERROR: ", code if rationale == "" else rationale + " (" + code + ")", function, where])
			return
		var bt = ""
		# (an error inside the engine, met while one of the game's scripts was running: where in the
		# script it was. Without it a report says only "a rectangle had a negative size")
		var bts = script_backtraces
		if bts.is_empty():
			bts = Engine.capture_script_backtraces(false)
		if not bts.is_empty() and bts[0] != null:
			bt = bts[0].format(0, 2).strip_edges().replace("\n", " | ")
		var text = "%s%s in %s (%s)%s" % ["SCRIPT ERROR: " if error_type == ERROR_TYPE_SCRIPT else "ERROR: ", code if rationale == "" else rationale + " (" + code + ")", function, where, ("  <- " + bt) if bt != "" else ""]
		BugBox._caught(text, error_type == ERROR_TYPE_SCRIPT)

	func _log_message(_message: String, _error: bool) -> void:
		pass

static func install() -> void:
	if _catcher != null:
		return
	_catcher = Catcher.new()
	OS.add_logger(_catcher)

static func _caught(text: String, scripted: bool) -> void:
	_mutex.lock()
	err_n += 1
	if scripted:
		script_err_n += 1
	if errors.size() < 200:
		errors.append([_now(), text])
	_pending.append(text)
	_mutex.unlock()

static func _caught_off_thread(text: String) -> void:
	_mutex.lock()
	err_n += 1
	_pending.append(text)
	_mutex.unlock()

static func _now() -> float:
	return G.sim_time if G != null else 0.0

# Something worth remembering: kind is a short word ("order", "death", "radio", "watch", "battle"...).
static func note(kind: String, text: String) -> void:
	_mutex.lock()
	var pend = _pending
	_pending = []
	_mutex.unlock()
	for p in pend:
		_add("ERROR", p)
	_add(kind, text)

static func _add(kind: String, text: String) -> void:
	var t = _now()
	lines.append([t, kind, text])
	# (the oldest go once there are more than two minutes' worth, or too many)
	var cut = 0
	while cut < lines.size() and (lines.size() - cut > MAX_LINES or t - float(lines[cut][0]) > KEEP_SECS):
		cut += 1
	if cut > 0:
		lines = lines.slice(cut)

static func clock(t: float) -> String:
	return "%d:%04.1f" % [int(t / 60.0), fmod(t, 60.0)]

static func where(p: Vector3) -> String:
	var s = "(%.0f, %.0f)" % [p.x, p.z]
	if Levels.on and Levels.inside(p, 0.5):
		s += " " + Levels.names[clampi(Levels.storey_of(p), 0, Levels.names.size() - 1)].to_lower()
	elif absf(p.y - G.world.ground_y(p.x, p.z)) > 1.5:
		s += " %.0f m up" % (p.y - G.world.ground_y(p.x, p.z))
	return s

static func who(s) -> String:
	if s == null or not is_instance_valid(s):
		return "nobody"
	if s.zombie:
		return "%s (the dead, #%d)" % [s.ztype if s.ztype != "" else "walker", s.id]
	return "%s %s (side %d, #%d)" % [{"at": "anti-tank man", "mg": "machine gunner"}.get(s.cls, s.cls), s.sname, s.team, s.id]

static func dump() -> String:
	note("", "")       # (files anything caught since the last note)
	lines.pop_back()
	var out = []
	for l in lines:
		out.append("%s  %-7s %s" % [clock(float(l[0])), str(l[1]), str(l[2])])
	return "\n".join(out)

static func clear() -> void:
	lines = []
