class_name SandboxTips
# The first battle from the title's Start a battle: a sandbox that is already going, with four short tips
# at the top of the screen. Each moves on as soon as you have tried what it says (or after a while, so
# nobody is held up): look around, drop men in, take one over, and where the rest is. No buttons to press
# to begin; the battle is the lesson.

static var on = false
static var starting = false
static var i = -1
static var t = 0.0
static var cam0 = Vector3.ZERO
static var dropped = 0
static var took_t = -1.0
static var panel: PanelContainer = null
static var head: Label = null
static var body: Label = null

const TIPS = [
	["The battle runs itself", "Two armies are fighting it out on their own. Fly round and watch: W A S D to move, hold the right mouse button to look about, mouse wheel to zoom."],
	["Drop in soldiers", "Pick a card on the tool dock (or press 1 to 9), then click the ground: the men appear there and join the fight."],
	["Take over anyone", "Put a soldier in the middle of the screen and press F: now you are him. The mouse aims, left-click fires, R reloads. X lets him go again."],
	["That's the sandbox", "T slows time down, V commands a side from above, M is the menu, and Controls has everything else. The battle is yours."],
]
# how long each waits before moving on by itself
const WAIT = [16.0, 30.0, 40.0, 10.0]

# a battle going on the town, with the tips if they haven't been seen yet
static func start(tips: bool = true) -> void:
	stop()
	starting = true
	G.main.start_game({"map": "town", "mode": "sandbox", "size": 30, "limit": 999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
	starting = false
	if not tips:
		return
	on = true
	i = -1
	_build_panel()
	_next()

static func stop() -> void:
	on = false
	if panel != null and is_instance_valid(panel):
		panel.queue_free()
		if G.ui != null and G.ui.msg != null and is_instance_valid(G.ui.msg):
			G.ui._place(G.ui.msg, Control.PRESET_CENTER_TOP, -260, 200, 520, 40)
	panel = null

static func _done() -> void:
	if not G.settings.get("sbtips_done", false):
		G.settings["sbtips_done"] = true
		G.save_prefs()

# the free camera used a tool on the ground (from player_cam.use_tool)
static func used_tool(tool: String) -> void:
	if on and not (tool in ["ctl", "sel", "mv"]):
		dropped += 1

static func _next() -> void:
	i += 1
	t = 0.0
	if i >= TIPS.size():
		_done()
		stop()
		return
	if i == 0:
		cam0 = G.pc.free_pos
	if i == 1:
		dropped = 0
	if i == 2:
		took_t = -1.0
	if i == TIPS.size() - 1:
		_done()
	head.text = "TIP %d OF %d · %s" % [i + 1, TIPS.size(), TIPS[i][0].to_upper()]
	body.text = TIPS[i][1]
	SessionLog.tutorial_step("sandbox: " + TIPS[i][0])

static func step(dt: float) -> void:
	if not on:
		return
	if panel == null or not is_instance_valid(panel) or G.over:
		stop()
		return
	t += dt
	var done = t > WAIT[i]
	match i:
		0:
			done = done or (t > 4.0 and (G.pc.free_pos.distance_to(cam0) > 14.0 or G.player != null))
		1:
			done = done or (dropped > 0 and t > 2.0)
		2:
			# (once he's taken one over, a few seconds to try it before the last tip)
			if G.player != null and took_t < 0.0:
				took_t = t
			done = done or (took_t >= 0.0 and t > took_t + 7.0)
	if done:
		_next()

static func _build_panel() -> void:
	if panel != null and is_instance_valid(panel):
		panel.queue_free()
	panel = G.ui._panel(Color(0.05, 0.06, 0.07, 0.88))
	G.ui._place(panel, Control.PRESET_CENTER_TOP, -290, 102, 580, 96)
	G.ui._place(G.ui.msg, Control.PRESET_CENTER_TOP, -260, 258, 520, 40)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	head = G.ui._label("", 13, Color(1.0, 0.78, 0.3))
	body = G.ui._label("", 15)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(548, 0)
	var row = HBoxContainer.new()
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hide = G.ui._button("Hide tips", func():
		_done()
		SandboxTips.stop())
	hide.custom_minimum_size = Vector2(110, 24)
	var nx = G.ui._button("Next tip", func(): SandboxTips._next())
	nx.custom_minimum_size = Vector2(110, 24)
	row.add_child(sp)
	row.add_child(hide)
	row.add_child(nx)
	v.add_child(head)
	v.add_child(body)
	v.add_child(row)
	panel.add_child(v)
	G.ui.root.add_child(panel)
