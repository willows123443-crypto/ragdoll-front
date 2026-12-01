extends Control
# F8: a bug report. The picture is taken the moment F8 is pressed (before this box covers anything);
# then a line of what went wrong, and Save writes one .zip holding:
#   report.txt     what build it is, the computer, the battle's settings, the time into it, the
#                  watchdogs' counts, every error since the game started, and the black box: the last
#                  two minutes of orders, deaths, the radio and the watchdogs' findings
#   picture.png    the screen when F8 was pressed
#   battle.save    the battle itself, loadable here to watch it go on from that moment
# In a browser the file downloads; on Windows it goes on the Desktop. Either way: drop it in the chat.
#
# Also the red counter at the top left that shows up once anything has gone wrong in the game's own
# scripts (errors that, in a browser, nobody ever saw): click it for the errors themselves.

var box: PanelContainer = null
var note_edit: LineEdit = null
var status: Label = null
var shot: Image = null
var shot_t = 0.0
var light: Button = null
var err_box: PanelContainer = null
var err_text: RichTextLabel = null
var shown_n = -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# the red counter
	light = Button.new()
	light.focus_mode = Control.FOCUS_NONE
	light.visible = false
	light.position = Vector2(8, 8)
	light.tooltip_text = "Something went wrong in the game's scripts. Click to see what; F8 saves a bug report with it in"
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.55, 0.08, 0.06, 0.92)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	for st in ["normal", "hover", "pressed", "focus"]:
		light.add_theme_stylebox_override(st, sb)
	light.add_theme_font_size_override("font_size", 13)
	light.add_theme_color_override("font_color", Color(1, 0.92, 0.88))
	light.pressed.connect(_toggle_errors)
	add_child(light)

func _process(_dt: float) -> void:
	if BugBox.err_n != shown_n:
		shown_n = BugBox.err_n
		light.visible = shown_n > 0
		light.text = "⚠ %d error%s" % [shown_n, "" if shown_n == 1 else "s"]
		light.reset_size()
		if err_box != null and err_box.visible:
			_fill_errors()
	# (under the score, to the left: the corner is the menu button's, and the squad cards come down the left)
	if light.visible:
		light.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 250.0 - light.size.x, 80.0)

func _toggle_errors() -> void:
	if err_box == null:
		err_box = PanelContainer.new()
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.08, 0.09, 0.96)
		sb.border_color = Color(0.7, 0.2, 0.15)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(10)
		err_box.add_theme_stylebox_override("panel", sb)
		err_box.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 320.0, 80)
		err_box.custom_minimum_size = Vector2(640, 300)
		var v = VBoxContainer.new()
		var head = Label.new()
		head.text = "Errors in the game's scripts (the newest last)"
		head.add_theme_font_size_override("font_size", 15)
		v.add_child(head)
		err_text = RichTextLabel.new()
		err_text.custom_minimum_size = Vector2(620, 220)
		err_text.scroll_following = true
		err_text.selection_enabled = true
		err_text.add_theme_font_size_override("normal_font_size", 12)
		v.add_child(err_text)
		var h = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var b1 = G.ui._button(" Save a bug report (F8) ", func(): err_box.visible = false; open())
		var b2 = G.ui._button(" Copy them ", func(): DisplayServer.clipboard_set(_errors_text()); status_msg("Copied"))
		var b3 = G.ui._button(" Close ", func(): err_box.visible = false)
		h.add_child(b1)
		h.add_child(b2)
		h.add_child(b3)
		v.add_child(h)
		err_box.add_child(v)
		add_child(err_box)
		err_box.visible = false
	err_box.visible = not err_box.visible
	if err_box.visible:
		_fill_errors()

func status_msg(t: String) -> void:
	G.ui.message(t)

func _errors_text() -> String:
	var out = []
	for e in BugBox.errors:
		out.append("%s  %s" % [BugBox.clock(float(e[0])), str(e[1])])
	if BugBox.err_n > BugBox.errors.size():
		out.append("... and %d more" % (BugBox.err_n - BugBox.errors.size()))
	return "\n".join(out)

func _fill_errors() -> void:
	err_text.text = _errors_text()

func is_open() -> bool:
	return box != null and box.visible

# F8
func open() -> void:
	# the picture first, before the box is drawn over it
	shot = null if DisplayServer.get_name() == "headless" else get_viewport().get_texture().get_image()
	shot_t = G.sim_time
	BugBox.note("report", "F8 pressed")
	if box == null:
		box = PanelContainer.new()
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.09, 0.1, 0.97)
		sb.border_color = Color(0.85, 0.7, 0.35)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(14)
		box.add_theme_stylebox_override("panel", sb)
		box.set_anchors_preset(Control.PRESET_CENTER)
		box.custom_minimum_size = Vector2(560, 0)
		var v = VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		var head = Label.new()
		head.text = "Report a bug"
		head.add_theme_font_size_override("font_size", 20)
		v.add_child(head)
		var tip = Label.new()
		tip.text = "What went wrong? One line is plenty (what you saw, and what you expected). The picture of the screen, the battle and the last two minutes of what happened go in with it."
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.custom_minimum_size = Vector2(530, 0)
		tip.add_theme_font_size_override("font_size", 13)
		tip.add_theme_color_override("font_color", Color(0.75, 0.77, 0.75))
		v.add_child(tip)
		note_edit = LineEdit.new()
		note_edit.placeholder_text = "e.g. two men stood in the wall of the keep and wouldn't move"
		note_edit.custom_minimum_size = Vector2(530, 34)
		note_edit.text_submitted.connect(func(_t): save())
		v.add_child(note_edit)
		var h = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.add_child(G.ui._button("  Save the report  ", save))
		h.add_child(G.ui._button("  Cancel  ", close))
		v.add_child(h)
		status = Label.new()
		status.add_theme_font_size_override("font_size", 13)
		status.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status.custom_minimum_size = Vector2(530, 0)
		v.add_child(status)
		box.add_child(v)
		add_child(box)
	box.visible = true
	status.text = ""
	note_edit.text = ""
	box.reset_size()
	box.position = (get_viewport().get_visible_rect().size - box.size) * 0.5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	note_edit.grab_focus()

func close() -> void:
	if box != null:
		box.visible = false
	if note_edit != null:
		note_edit.release_focus()

func _version() -> String:
	var v = "dev (not a published build)"
	if FileAccess.file_exists("res://version.txt"):
		var f = FileAccess.open("res://version.txt", FileAccess.READ)
		if f != null:
			v = f.get_as_text().strip_edges()
	return v

func report_text(note: String) -> String:
	var t = []
	t.append("TIN HAT TACTICS BUG REPORT")
	t.append("")
	t.append("What went wrong: %s" % (note if note.strip_edges() != "" else "(nothing written)"))
	t.append("")
	t.append("Build: %s" % _version())
	t.append("Made: %s" % Time.get_datetime_string_from_system(false, true))
	t.append("Computer: %s %s, %s, screen %s, %s" % [OS.get_name(), OS.get_version(), OS.get_processor_name(), str(get_viewport().get_visible_rect().size), RenderingServer.get_video_adapter_name()])
	if OS.has_feature("web"):
		t.append("In a browser: %s" % str(JavaScriptBridge.eval("navigator.userAgent", true)))
	t.append("Frames a second: %d" % Engine.get_frames_per_second())
	t.append("")
	if G.started:
		t.append("Battle: map %s, mode %s, %d men and %d of the dead on their feet, %d vehicles" % [G.map_id, G.mode, G.soldiers.filter(func(s): return not s.zombie and s.state != "dead").size(), G.soldiers.filter(func(s): return s.zombie and s.state != "dead").size(), G.vehicles.size()])
		t.append("Battle time when F8 was pressed: %s (game time %s)" % [BugBox.clock(shot_t), BugBox.clock(G.game_time)])
		if G.mode == "horde":
			t.append("Horde: wave %d, difficulty %d%s" % [Modes.horde_wave, Modes.diff(), (", hive mode " + Hive.on) if Hive.on != "" else ""])
		if ZLesson.on:
			t.append("In a lesson: %s, card %d" % [ZLesson.kind, ZLesson.step_i + 1])
		if G.player != null and is_instance_valid(G.player):
			t.append("You were playing: %s at %s" % [BugBox.who(G.player), BugBox.where(G.player.pos)])
		t.append("Camera at %s" % BugBox.where(get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() != null else Vector3.ZERO))
	else:
		t.append("Not in a battle (menus)")
	t.append("")
	t.append("Watchdogs this battle: %s" % Watch.summary())
	for k in Watch.examples:
		for e in Watch.examples[k]:
			t.append("   %s: %s" % [k, e])
	t.append("")
	t.append("Errors since the game started: %d (%d in the game's scripts)" % [BugBox.err_n, BugBox.script_err_n])
	t.append(_errors_text())
	t.append("")
	t.append("Settings: %s" % JSON.stringify(G.settings))
	t.append("")
	t.append("THE BLACK BOX (the last two minutes, battle time):")
	t.append(BugBox.dump())
	return "\n".join(t)

func save() -> void:
	var note = note_edit.text.strip_edges() if note_edit != null else ""
	var stamp = Time.get_datetime_string_from_system(false, false).replace(":", "-").replace("T", "_")
	var fname = "tinhat_bug_%s.zip" % stamp
	var tmp = "user://bug_report_tmp.zip"
	var zp = ZIPPacker.new()
	if zp.open(tmp) != OK:
		status.text = "The report couldn't be written (the game can't write files here)"
		return
	zp.start_file("report.txt")
	zp.write_file(report_text(note).to_utf8_buffer())
	zp.close_file()
	if shot != null:
		zp.start_file("picture.png")
		zp.write_file(shot.save_png_to_buffer())
		zp.close_file()
	if G.started and Scenario.can_save() == "":
		var d = Scenario.capture_battle()
		d["name"] = "bug report " + stamp
		d["when"] = Time.get_unix_time_from_system()
		zp.start_file("battle.save")
		zp.write_file(var_to_bytes(d))
		zp.close_file()
	zp.close()
	var bytes = FileAccess.get_file_as_bytes(tmp)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	var where_to = ""
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(bytes, fname, "application/zip")
		where_to = "It's downloading as %s." % fname
	else:
		var dirs = [OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP), OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), ProjectSettings.globalize_path("user://")]
		for d2 in dirs:
			if d2 == "" or not DirAccess.dir_exists_absolute(d2):
				continue
			var f = FileAccess.open(d2.path_join(fname), FileAccess.WRITE)
			if f != null:
				f.store_buffer(bytes)
				f.close()
				where_to = "Saved as %s." % d2.path_join(fname)
				break
		if where_to == "":
			status.text = "The report couldn't be saved anywhere"
			return
	BugBox.note("report", "saved: %s" % note)
	status.text = "%s Drop it in the chat. Thanks!" % where_to
	G.ui.message("Bug report saved. Drop the file in the chat")
	get_tree().create_timer(2.5, true).timeout.connect(close)
