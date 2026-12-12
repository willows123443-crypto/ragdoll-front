extends Control
# Commander-view overlay: a whole-map minimap you can click to move the camera (squads with arrows,
# vehicle icons, flags, fading last-seen enemy marks and red pings where your men are under fire),
# alerts down the side that fly the camera to trouble when clicked (Space: the latest one), a slim
# health bar over whatever the mouse is on, and supply income under the score.

var font: Font
var click: Control
var alerts_box: VBoxContainer
var alerts: Array = []          # {"t": time, "p": Vector3, "text": String, "btn": Button}
var last_seen = {}              # enemy -> [pos, time]
var pings: Array = []           # [pos, time]
var ping_cd = {}                # soldier/squad -> next time
var alert_cd = {}               # key -> next time
var earn_hist: Array = []       # [time, earned]
var mm_rect = Rect2()
var hot_btn: Button = null
var hp_seen = {}                # site/vehicle -> hp last tick (for "under fire")
var tick_t = 0.0
const MMS = 250.0
const ORD = ["First", "Second", "Third", "Fourth", "Fifth", "Sixth", "Seventh", "Eighth", "Ninth"]

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font
	click = Control.new()
	click.mouse_filter = Control.MOUSE_FILTER_STOP
	click.gui_input.connect(_mm_input)
	add_child(click)
	alerts_box = VBoxContainer.new()
	alerts_box.add_theme_constant_override("separation", 4)
	alerts_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(alerts_box)
	# a button under the map: jump to the heaviest fighting (Home key)
	hot_btn = Button.new()
	hot_btn.text = "Where's the fighting?  (Home)"
	hot_btn.focus_mode = Control.FOCUS_NONE
	hot_btn.add_theme_font_size_override("font_size", 11)
	hot_btn.tooltip_text = "Jump the camera to the heaviest fighting on the map; click again for the next spot"
	hot_btn.pressed.connect(func(): G.pc.jump_to_fight())
	add_child(hot_btn)

func active() -> bool:
	return G.started and G.mode == "commander" and G.player == null and G.pc.rts and G.ui.visible and not G.ui.menu_open() \
		and (G.ui.tacmap == null or not G.ui.tacmap.visible)

func _process(dt: float) -> void:
	var hp0 = Time.get_ticks_usec()
	_process_all(dt)
	G.hp["commander view, working out"] = G.hp.get("commander view, working out", 0) + Time.get_ticks_usec() - hp0

func _process_all(dt: float) -> void:
	# (this runs while the game is paused, which the battle's own frame doesn't: the lesson's panel and
	# the row of orders get out of the way of the menu and the battle setup screen)
	var in_menu = G.ui.menu_open()
	if Tutorial.panel != null and is_instance_valid(Tutorial.panel) and Tutorial.panel.visible == in_menu:
		Tutorial.panel.visible = not in_menu
	if in_menu and G.ui.order_card != null and G.ui.order_card.visible:
		G.ui.order_card.visible = false
	# (the hint line sits where the row of orders goes: it gives way while that row is up)
	if G.ui.tip != null and G.ui.order_card != null:
		var want_tip = not G.ui.order_card.visible
		if G.ui.tip.modulate.a != (1.0 if want_tip else 0.0):
			G.ui.tip.modulate.a = 1.0 if want_tip else 0.0
	var on = active()
	visible = on
	click.visible = on
	# the kill feed moves over to make room for the map
	var fb = G.ui.get("feed_box")
	if fb != null:
		fb.offset_left = -MMS - 24.0 - 320.0 if on else -330.0
		fb.offset_right = -MMS - 24.0 if on else -10.0
	if not on:
		return
	var vs = get_viewport_rect().size
	# top right, under the frame counter: the bottom right is the order dock and the unit card
	var mh = MMS * clampf(G.world.bounds.size.y / maxf(1.0, G.world.bounds.size.x), 0.45, 1.0)
	mm_rect = Rect2(vs.x - MMS - 12.0, 30.0, MMS, mh)
	click.position = mm_rect.position
	click.size = mm_rect.size
	hot_btn.visible = on
	hot_btn.position = Vector2(mm_rect.position.x, mm_rect.end.y + 4.0)
	hot_btn.size = Vector2(mm_rect.size.x, 22.0)
	alerts_box.position = Vector2(vs.x - 252.0, mm_rect.end.y + 32.0)
	alerts_box.size.x = 240.0
	tick_t -= dt
	if tick_t <= 0.0:
		tick_t = 0.5
		_watch()
	# alerts fade out after a while
	for a in alerts.duplicate():
		var age = G.sim_time - a["t"]
		if age > 14.0 or not is_instance_valid(a["btn"]):
			if is_instance_valid(a["btn"]):
				a["btn"].queue_free()
			alerts.erase(a)
		elif age > 11.0:
			a["btn"].modulate.a = (14.0 - age) / 3.0
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if not active():
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_SPACE and not Prep.active() and not alerts.is_empty():
		_jump(alerts[alerts.size() - 1]["p"])
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- what to warn about
func alert(key: String, text: String, p: Vector3, cd: float = 25.0, col: Color = Color(1.0, 0.55, 0.4), say: String = "") -> void:
	if G.sim_time < alert_cd.get(key, 0.0):
		return
	alert_cd[key] = G.sim_time + cd
	# and over the radio, in so many words
	G.audio.radio_say(say if say != "" else text)
	if G.audio.speech != null:
		G.audio.speech.on_alert(key, text)
	var b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = "  " + text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", Hud.SIZE_BODY - 1)
	var sb = Hud.strip(Hud.BG, col)
	b.add_theme_stylebox_override("normal", sb)
	var sh = sb.duplicate()
	sh.bg_color = Color(0.16, 0.17, 0.18, 0.95)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_color_override("font_color", Hud.TEXT)
	b.tooltip_text = "Click to go there (Space: the latest alert)"
	b.pressed.connect(func(): _jump(p))
	alerts_box.add_child(b)
	# slide in from the right
	b.modulate.a = 0.0
	var tw = b.create_tween()
	tw.tween_property(b, "modulate:a", 1.0, 0.25)
	alerts.append({"t": G.sim_time, "p": p, "text": text, "btn": b})
	while alerts.size() > 5:
		var o = alerts.pop_front()
		if is_instance_valid(o["btn"]):
			o["btn"].queue_free()
	if G.audio != null:
		G.audio.order_tick(false)

func _jump(p: Vector3) -> void:
	G.pc.rts_focus = Vector3(p.x, G.world.ground_y(p.x, p.z), p.z)

func _watch() -> void:
	# a man down with nobody on the way to him
	for s in G.soldiers:
		if s.team == 0 and s.state == "wounded" and (s.medic == null or not is_instance_valid(s.medic)) and s.dragger == null and s.carried_by == null:
			alert("down%d" % s.id, "%s is down and nobody's with him" % s.sname, s.pos, 45.0, Color(1.0, 0.75, 0.2))
			break
	# squads pinned
	for q in G.squads:
		if q["team"] != 0:
			continue
		var men = q["members"].filter(func(m): return is_instance_valid(m) and m.state == "alive")
		if men.size() < 2:
			continue
		var pinned = men.filter(func(m): return m.supp > 1.2).size()
		if pinned * 2 >= men.size():
			alert("pin%d" % q["id"], "Squad %d pinned down" % (q["id"] + 1), men[0].pos, 40.0, Color(1.0, 0.55, 0.4),
				G.pick(["%s squad pinned! We need support!", "%s squad, we're pinned down!", "This is %s squad, taking heavy fire!"]) % ORD[mini(q["id"], ORD.size() - 1)])
	# a squad coming into contact: said once, with a ring on the map where it is (not again until it's
	# been out of the fight for a while)
	for q in G.squads:
		if q["team"] != 0:
			continue
		var men2 = q["members"].filter(func(m): return is_instance_valid(m) and m.state == "alive" and m.vehicle == null)
		if men2.is_empty():
			continue
		var d: Array = SquadCards.doing(q)
		var hot = d[0] == "Fighting" or d[0] == "Pinned!"
		if hot:
			if G.sim_time - float(q.get("contact_t", -999.0)) > 40.0:
				alert("con%d" % q["id"], "Squad %d in contact" % (q["id"] + 1), men2[0].pos, 20.0, Color(1.0, 0.75, 0.35), "")
				pings.append([men2[0].pos, G.sim_time])
			q["contact_t"] = G.sim_time
	# men under fire: pings on the map
	for s in G.soldiers:
		if s.team == 0 and s.state == "alive" and s.supp > 1.1 and G.sim_time > ping_cd.get(s, 0.0):
			ping_cd[s] = G.sim_time + 5.0
			var close = false
			for pg in pings:
				if pg[0].distance_to(s.pos) < 15.0 and G.sim_time - pg[1] < 3.0:
					close = true
					break
			if not close:
				pings.append([s.pos, G.sim_time])
	while pings.size() > 30:
		pings.pop_front()
	# structures and vehicles being hit, and vehicles lost
	for st in Build.sites:
		if st["team"] != 0 or st["dead"]:
			continue
		var hp = Build.damage(st)
		# keyed by where it stands: a site's dictionary is too big (and loops back on itself) to hash
		var sk = "s%d_%d" % [int(st["p"].x * 4.0), int(st["p"].z * 4.0)]
		var was = hp_seen.get(sk, hp)
		hp_seen[sk] = hp
		if hp > was + 0.02:
			alert("st" + str(st["p"]), "%s under fire" % st["name"], st["p"], 30.0, Color(1.0, 0.3, 0.3) if st["kind"] == "hq" else Color(1.0, 0.6, 0.35),
				"%s under fire!" % ("HQ is" if st["kind"] == "hq" else "The " + st["name"].to_lower() + " is"))
	for v in G.vehicles:
		if v.team != 0:
			continue
		var vk = v.get_instance_id()
		var was2 = hp_seen.get(vk, v.hp)
		hp_seen[vk] = v.hp
		if v.dead and not v.has_meta("lost_said"):
			v.set_meta("lost_said", true)
			alert("vl" + str(v.get_instance_id()), "%s lost" % v.spec["name"], v.pos, 1.0, Color(1.0, 0.25, 0.25),
				"We've lost a %s, grid %s" % [v.spec["name"].to_lower(), AI.grid_ref(v.pos)])
		elif not v.dead and v.hp < was2 - 40.0:
			alert("vh" + str(v.get_instance_id()), "%s taking hits" % v.spec["name"], v.pos, 25.0)
		# running dry: send a supply or ammo truck alongside to fill it up
		if not v.dead and not v.spec.get("static", false) and not v.spec.get("air", false):
			if v.fuel <= 0.0 and not v.has_meta("dry_said"):
				v.set_meta("dry_said", true)
				alert("vf" + str(v.get_instance_id()), "%s out of fuel" % v.spec["name"], v.pos, 60.0, Color(1.0, 0.6, 0.3),
					"%s is out of fuel at grid %s, send a supply truck" % [v.spec["name"], AI.grid_ref(v.pos)])
			elif v.fuel < 0.15 and v.fuel > 0.0 and not v.has_meta("low_said"):
				v.set_meta("low_said", true)
				alert("vl2" + str(v.get_instance_id()), "%s low on fuel" % v.spec["name"], v.pos, 60.0, Color(1.0, 0.8, 0.35))
			elif v.fuel > 0.5:
				v.remove_meta("dry_said")
				v.remove_meta("low_said")
	# enemy armour or aircraft coming into view: called out over the radio
	for v in G.vehicles:
		if v.team == 0 or v.dead or not v.visible or v.has_meta("spotted_said"):
			continue
		if v.spec["tracked"] or v.kind in ["armoredcar", "halftrack"] or v.spec.get("air", false):
			v.set_meta("spotted_said", true)
			var what = "Aircraft" if v.spec.get("air", false) else ("Armour" if v.spec["tracked"] else "Enemy %s" % v.spec["name"].to_lower())
			alert("sp" + str(v.get_instance_id()), "%s spotted" % what, v.pos, 1.0, Color(1.0, 0.75, 0.3), "%s spotted, grid %s!" % [what, AI.grid_ref(v.pos)])
	# enemies we've seen, remembered where they were last seen
	for s in G.soldiers:
		if s.team == 0 or s.state == "dead":
			continue
		if not Fog.hidden(s):
			last_seen[s] = [s.pos, G.sim_time]
	for k in last_seen.keys():
		if not is_instance_valid(k) or G.sim_time - last_seen[k][1] > 30.0:
			last_seen.erase(k)
	# income: a sample every few seconds
	if Support.earned.size() > 0:
		earn_hist.append([G.sim_time, Support.earned[0]])
		while earn_hist.size() > 2 and G.sim_time - earn_hist[0][0] > 120.0:
			earn_hist.pop_front()

# ---------------------------------------------------------------- drawing
# what each of your squads is up to, written over it: only when it's something you'd want to know at a
# glance (in a fight, pinned, out of ammunition, clearing a building, building, with a tank); a squad
# that's just walking or waiting gets nothing. From high up it shrinks to a coloured dot.
const SHOWN = ["Fighting", "Pinned!", "Out of ammo", "Clearing rooms", "Building", "With the tank"]
# From high up a man is a few pixels of green on green. Each one gets a small dot in his side's colour
# once the view is far enough out that he can't be made out (your own always; the enemy's where they can
# be seen).
func _man_dots() -> void:
	var cam: Camera3D = G.pc.cam
	if cam == null or not G.pc.rts or G.pc.rts_dist < 78.0:
		return
	var a = clampf((G.pc.rts_dist - 78.0) / 30.0, 0.0, 1.0)
	var vs = get_viewport_rect().size
	for s in G.soldiers:
		if s.state != "alive" or s.vehicle != null or (s.team != 0 and not s.visible):
			continue
		var wp: Vector3 = s.pos + Vector3(0, 1.0, 0)
		if cam.is_position_behind(wp):
			continue
		var p = cam.unproject_position(wp)
		if p.x < 0.0 or p.y < 0.0 or p.x > vs.x or p.y > vs.y or _on_panel(p):
			continue
		var col: Color = G.team_color(s.team).lightened(0.25)
		Hud.dot(self, p, 3.6, Color(0, 0, 0, 0.55 * a))
		Hud.dot(self, p, 2.5, Color(col.r, col.g, col.b, 0.95 * a))

func _on_panel(p: Vector2) -> bool:
	return _over_panel(Rect2(p, Vector2.ZERO))

# (the whole tag, not just its middle: a long one whose middle was just clear of the dock still lay
# across the supply count; and the top bar, the radio lines and the alerts are panels too)
func _over_panel(r: Rect2) -> bool:
	# (.abs() throughout: a panel squeezed to nothing by a small window has a negative width, and Godot
	# complained of it every picture, 24,000 times in three minutes of the monkey tester)
	r = r.abs()
	for c in [G.ui.dock, G.ui.squad_cards, G.ui.order_card, G.ui.top_bar, G.ui.radio_box, G.ui.feed_box]:
		if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
			continue
		var cr: Rect2 = c.get_global_rect().abs()
		# (the radio and the alerts only where they have lines in them)
		if (c == G.ui.radio_box or c == G.ui.feed_box) and c.get_child_count() == 0:
			continue
		if c == G.ui.radio_box:
			cr = Rect2(cr.position.x, cr.end.y - c.get_combined_minimum_size().y, cr.size.x, c.get_combined_minimum_size().y)
		elif c == G.ui.feed_box:
			cr = Rect2(cr.position, Vector2(cr.size.x, c.get_combined_minimum_size().y))
		if cr.abs().grow(6.0).intersects(r):
			return true
	if income_rect.size.x > 0.0 and income_rect.abs().grow(4.0).intersects(r):
		return true
	return mm_rect.abs().grow(6.0).intersects(r) or mm_rect.abs().grow(6.0).has_point(r.position)

func _status_pills() -> void:
	var cam: Camera3D = G.pc.cam
	if cam == null:
		return
	var high = G.pc.rts and G.pc.rts_dist > 140.0
	var card_order: Array = G.pc.my_squads()
	var tags = []
	for q in G.squads:
		if q["team"] != 0:
			continue
		var men = q["members"].filter(func(m): return is_instance_valid(m) and m.state == "alive" and m.vehicle == null)
		if men.is_empty():
			continue
		# What a squad is doing can change several times a second (a man loses sight of his target and
		# finds it again), and the tag came and went with it: words flashing over the squad. A word
		# that goes up now stays up a couple of seconds, and another doesn't replace it until it has.
		var now = G.sim_time
		var cur: Array = SquadCards.doing(q)
		var h = q.get("pill")
		if cur[0] in SHOWN:
			if h == null or (h[0][0] != cur[0] and now >= h[1]):
				h = [cur, now + 2.5, h[2] if h != null else null]
			elif h[0][0] == cur[0]:
				h[1] = maxf(h[1], now + 2.0)
		elif h != null and now >= h[1]:
			h = null
		if h == null:
			q.erase("pill")
			continue
		q["pill"] = h
		var st: Array = h[0]
		var c = Vector3.ZERO
		for m in men:
			c += m.pos
		c /= men.size()
		# The tag hangs on one of the squad's men, the one nearest its middle. (It used to sit over the
		# middle itself, and when a squad was strung out or split in two that was a patch of empty
		# ground: a word floating over nothing.)
		# (and it stays on the same man while he's still about the middle of the squad, instead of
		# hopping from one to another as they move)
		var anchor = h[2]
		if anchor == null or not is_instance_valid(anchor) or not (anchor in men) or anchor.pos.distance_to(c) > 12.0:
			anchor = men[0]
			for m in men:
				if m.pos.distance_squared_to(c) < anchor.pos.distance_squared_to(c):
					anchor = m
			h[2] = anchor
		var foot: Vector3 = anchor.pos + Vector3(0, 1.9, 0)
		if cam.is_position_behind(foot):
			continue
		var head_p = cam.unproject_position(foot)
		var p = head_p - Vector2(0, 22.0)
		# (not on top of the buttons, the squad cards or the map)
		if _on_panel(p):
			continue
		var col: Color = st[1]
		if not high:
			var num0 = card_order.find(q) + 1
			var txt0: String = ("%d  %s" % [num0, st[0]]) if num0 >= 1 and num0 <= 9 else str(st[0])
			var w0 = font.get_string_size(txt0, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 16.0
			if _over_panel(Rect2(p.x - w0 * 0.5, p.y - 9.0, w0, 18.0).merge(Rect2(head_p, Vector2(1, 1)))):
				continue
		if high:
			Hud.dot(self, p, 5.0, Color(0, 0, 0, 0.6))
			Hud.dot(self, p, 3.5, col)
			continue
		# (the squad's number, the same one as on its card, and a stem down to the man it's pinned to)
		var num = card_order.find(q) + 1
		var txt: String = ("%d  %s" % [num, st[0]]) if num >= 1 and num <= 9 else str(st[0])
		draw_line(head_p - Vector2(0, 2.0), p + Vector2(0, 9.0), Color(col.r, col.g, col.b, 0.7), 1.5)
		var w = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 16.0
		var box = Rect2(p.x - w * 0.5, p.y - 9.0, w, 18.0)
		# a pinned squad's tag pulses so it catches the eye
		var a = 0.86 if st[0] != "Pinned!" else 0.6 + 0.3 * absf(sin(G.sim_time * 5.0))
		tags.append([box, col])
		_word(box.position + Vector2(8, 13), txt, 11, Color(col.r, col.g, col.b, a + 0.14))
	# (every stem, then every tag: a stem and a tag by turns was two draw calls a squad)
	for e in tags:
		draw_style_box(Hud.pill(Color(0.06, 0.07, 0.08, 0.86), e[1]), e[0])

# Casualties you can read from above: every one of your men who's down and still alive gets a white disc
# with a red cross over him, ringed by how much life he has left. A green line runs to him from whoever
# is coming to treat or carry him; with nobody coming the ring turns amber and blinks.
func _casualty_marks() -> void:
	var cam: Camera3D = G.pc.cam
	if cam == null:
		return
	var vs = get_viewport_rect().size
	var blink = 0.5 + 0.5 * sin(G.sim_time * 7.0)
	for s in G.soldiers:
		if s.team != 0 or s.state != "wounded" or s.parts.is_empty():
			continue
		var wp: Vector3 = s.parts[1].global_position + Vector3(0, 1.1, 0)
		if cam.is_position_behind(wp):
			continue
		var p = cam.unproject_position(wp)
		if p.x < 0.0 or p.y < 0.0 or p.x > vs.x or p.y > vs.y or _on_panel(p):
			continue
		var helper = null
		for h in [s.medic, s.dragger, s.carried_by]:
			if h != null and is_instance_valid(h) and h.state == "alive":
				helper = h
				break
		var r = 8.5
		if helper != null:
			var hp3: Vector3 = helper.pos + Vector3(0, 1.3, 0)
			if not cam.is_position_behind(hp3):
				var hp2 = cam.unproject_position(hp3)
				draw_dashed_line(hp2, p, Color(0.5, 1.0, 0.6, 0.85), 1.6, 6.0)
				Hud.dot(self, hp2, 5.0, Color(0, 0, 0, 0.6))
				draw_rect(Rect2(hp2 - Vector2(3.5, 1.2), Vector2(7.0, 2.4)), Color(0.5, 1.0, 0.6))
				draw_rect(Rect2(hp2 - Vector2(1.2, 3.5), Vector2(2.4, 7.0)), Color(0.5, 1.0, 0.6))
		Hud.dot(self, p, r + 2.5, Color(0, 0, 0, 0.6))
		Hud.dot(self, p, r, Color(0.96, 0.96, 0.93))
		draw_rect(Rect2(p - Vector2(5.5, 1.8), Vector2(11.0, 3.6)), Color(0.85, 0.12, 0.1))
		draw_rect(Rect2(p - Vector2(1.8, 5.5), Vector2(3.6, 11.0)), Color(0.85, 0.12, 0.1))
		var life = clampf(s.hp / 60.0, 0.05, 1.0)
		var ring = Color(0.5, 1.0, 0.6) if helper != null else Color(1.0, 0.75, 0.2, 0.45 + 0.55 * blink)
		draw_arc(p, r + 4.5, -PI / 2.0, -PI / 2.0 + TAU * life, 24, ring, 2.2)

func _draw() -> void:
	var hp0 = Time.get_ticks_usec()
	_draw_all()
	G.hp["commander view, drawing"] = G.hp.get("commander view, drawing", 0) + Time.get_ticks_usec() - hp0

func _draw_all() -> void:
	if not active():
		return
	words = []
	_man_dots()
	_casualty_marks()
	_order_icons()
	_status_pills()
	_truck_tags()
	_flush_words()
	_minimap(mm_rect)
	_flush_words()
	_hover_bar()
	_income()

# Lettering is kept back and drawn together, after the shapes it sits on: letters come off the font's
# sheet and shapes don't, and every change from one to the other is another draw call.
var words: Array = []

func _word(at: Vector2, text: String, size: int, col: Color) -> void:
	words.append([at, text, size, col])

func _flush_words() -> void:
	words.sort_custom(func(a, b): return a[2] < b[2])
	for e in words:
		draw_string(font, e[0], e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, e[2], e[3])
	words = []

func _w2m(p: Vector3, r: Rect2, b: Rect2) -> Vector2:
	return r.position + Vector2((p.x - b.position.x) / b.size.x, (p.z - b.position.y) / b.size.y) * r.size

func _minimap(r: Rect2) -> void:
	var b: Rect2 = G.world.bounds
	if b.size.x < 1.0:
		return
	draw_rect(r.grow(3.0), Color(0, 0, 0, 0.6))
	draw_rect(r, Color(0.2, 0.24, 0.16, 0.92))
	for w in G.world.water:
		var a = _w2m(Vector3(w[0], 0, w[2]), r, b)
		var c = _w2m(Vector3(w[1], 0, w[3]), r, b)
		draw_rect(Rect2(a, c - a).abs().intersection(r), Color(0.25, 0.4, 0.55, 0.9))
	for rd in G.world.roads:
		var a2 = _w2m(Vector3(rd[0], 0, rd[2]), r, b)
		var c2 = _w2m(Vector3(rd[1], 0, rd[3]), r, b)
		draw_rect(Rect2(a2, c2 - a2).abs().intersection(r), Color(0.5, 0.46, 0.38, 0.9))
	for bd in G.world.buildings:
		var a3 = _w2m(Vector3(bd["x"] - bd["w"] / 2.0, 0, bd["z"] - bd["d"] / 2.0), r, b)
		var c3 = _w2m(Vector3(bd["x"] + bd["w"] / 2.0, 0, bd["z"] + bd["d"] / 2.0), r, b)
		draw_rect(Rect2(a3, (c3 - a3).max(Vector2(2, 2))), Color(0.12, 0.12, 0.1, 0.95))
	for pt in Obj.points:
		var p = _w2m(pt["p"], r, b)
		var col = G.team_color(pt["owner"]) if pt["owner"] >= 0 else Color(0.92, 0.92, 0.92)
		draw_circle(p, 7.0, Color(0, 0, 0, 0.5))
		draw_arc(p, 7.0, 0, TAU, 20, col, 2.0)
		_word(p + Vector2(-4, 5), pt["name"], 11, col)
	for st in Build.sites:
		if st["dead"] or (st["team"] != 0 and not st.get("seen0", false)):
			continue
		var p2 = _w2m(st["p"], r, b)
		var sz = 9.0 if st["kind"] == "hq" else 5.0
		draw_rect(Rect2(p2 - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), G.team_color(st["team"]).darkened(0.1))
		draw_rect(Rect2(p2 - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(0, 0, 0, 0.8), false, 1.0)
	# where enemies were last seen: fading crosses
	for k in last_seen:
		var e = last_seen[k]
		var age = G.sim_time - e[1]
		if age < 0.6:
			continue
		var a4 = clampf(1.0 - age / 30.0, 0.0, 1.0) * 0.8
		var p3 = _w2m(e[0], r, b)
		draw_line(p3 - Vector2(3, 3), p3 + Vector2(3, 3), Color(1, 0.3, 0.25, a4), 1.5)
		draw_line(p3 + Vector2(-3, 3), p3 + Vector2(3, -3), Color(1, 0.3, 0.25, a4), 1.5)
	# soldiers: yours as dots, enemies you can see in red
	for s in G.soldiers:
		if s.state == "dead" or s.state == "riding":
			continue
		var p4 = _w2m(s.pos, r, b)
		if s.team == 0:
			Hud.dot(self, p4, 1.8, G.team_color(0).lightened(0.45))
		elif not Fog.hidden(s):
			Hud.dot(self, p4, 2.4, Color(1.0, 0.3, 0.25))
	# squads: an arrow from where they are the way they're heading
	var arrows = []
	for q in G.squads:
		if q["team"] != 0:
			continue
		var men = q["members"].filter(func(m): return is_instance_valid(m) and m.state == "alive")
		if men.is_empty():
			continue
		var c4 = Vector3.ZERO
		var vel = Vector3.ZERO
		for m in men:
			c4 += m.pos
			vel += m.vel
		c4 /= men.size()
		vel /= men.size()
		var pc = _w2m(c4, r, b)
		Hud.dot(self, pc, 5.0, Color(0.15, 0.3, 0.6, 0.9))
		_word(pc + Vector2(-3, 4), str(q["id"] + 1), 9, Color(1, 1, 1))
		if G.flat(vel).length() > 0.5:
			arrows.append([pc, Vector2(vel.x / b.size.x, vel.z / b.size.y).normalized()])
	# (the arrows after all the discs: the same kind of thing together)
	for e in arrows:
		var d: Vector2 = e[1]
		var tipp: Vector2 = e[0] + d * 14.0
		draw_line(e[0] + d * 5.0, tipp, Color(0.75, 0.9, 1.0), 2.0)
		_poly(PackedVector2Array([tipp + d * 4.0, tipp + Vector2(-d.y, d.x) * 3.5, tipp - Vector2(-d.y, d.x) * 3.5]), Color(0.75, 0.9, 1.0))
	# vehicles: a tank with its gun, lorries as long boxes, the rest small squares
	for v in G.vehicles:
		if v.dead or (v.team != 0 and not v.visible) or v.spec.get("air", false):
			continue
		var p5 = _w2m(v.pos, r, b)
		var f = Vector2(sin(v.yaw), cos(v.yaw))
		var sd = Vector2(f.y, -f.x)
		var col2 = G.team_color(v.team).lightened(0.2) if v.team == 0 else Color(1.0, 0.35, 0.3)
		var L = 4.5 if v.spec["tracked"] or v.kind.ends_with("truck") or v.kind == "truck" else 3.0
		var W = 2.6
		var pts = PackedVector2Array([p5 + f * L + sd * W, p5 + f * L - sd * W, p5 - f * L - sd * W, p5 - f * L + sd * W])
		_poly(pts, col2)
		for e in range(4):
			draw_line(pts[e], pts[(e + 1) % 4], Color(0, 0, 0, 0.9), 1.0)
		if v.turret != null and v.spec["tracked"]:
			var gy = v.yaw + v.turret_yaw
			draw_line(p5, p5 + Vector2(sin(gy), cos(gy)) * 7.0, Color(0, 0, 0, 0.9), 1.5)
	# a command post's reach
	var cpv = VehExt.command_post(0)
	if cpv != null:
		var pcp = _w2m(cpv.pos, r, b)
		draw_arc(pcp, VehExt.CP_R / b.size.x * r.size.x, 0, TAU, 24, Color(0.6, 0.85, 1.0, 0.6), 1.0)
	# under fire: expanding red rings
	for pg in pings:
		var age2 = G.sim_time - pg[1]
		if age2 > 2.5:
			continue
		var p6 = _w2m(pg[0], r, b)
		draw_arc(p6, 4.0 + age2 * 7.0, 0, TAU, 20, Color(1, 0.2, 0.15, 1.0 - age2 / 2.5), 2.0)
	# what the camera is looking at: the patch of ground the screen's corners fall on, turned with the
	# camera, and kept inside the map's frame
	var cam = get_viewport().get_camera_3d()
	if cam != null:
		var vs = get_viewport().get_visible_rect().size
		var gy: float = G.pc.rts_focus.y
		var pts = PackedVector2Array()
		for sc in [Vector2(0, 0), Vector2(vs.x, 0), Vector2(vs.x, vs.y), Vector2(0, vs.y)]:
			var o = cam.project_ray_origin(sc)
			var d = cam.project_ray_normal(sc)
			var t = 260.0
			if d.y < -0.02:
				t = minf(260.0, (gy - o.y) / d.y)
			var w: Vector3 = o + d * t
			var m = _w2m(w, r, b)
			pts.append(Vector2(clampf(m.x, r.position.x, r.end.x), clampf(m.y, r.position.y, r.end.y)))
		pts.append(pts[0])
		draw_polyline(pts, Color(1, 1, 1, 0.8), 1.5)
	draw_rect(r, Color(0, 0, 0, 0.9), false, 2.0)
	_word(r.position + Vector2(5, 14), "MAP · click to look", 10, Color(1, 1, 1, 0.55))

func _mm_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0):
		var b: Rect2 = G.world.bounds
		var k = ev.position / mm_rect.size
		_jump(Vector3(b.position.x + k.x * b.size.x, 0, b.position.y + k.y * b.size.y))
		click.accept_event()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		# right-click on the map: send the selected men there
		var b2: Rect2 = G.world.bounds
		var k2 = ev.position / mm_rect.size
		var p = Vector3(b2.position.x + k2.x * b2.size.x, 0, b2.position.y + k2.y * b2.size.y)
		p.y = G.world.ground_y(p.x, p.z)
		var k3 = 0
		for m in G.pc.selection:
			if is_instance_valid(m) and m.state == "alive" and m.team == 0:
				var q = G.main._free_spot(p + Vector3((k3 % 4) - 1.5, 0, int(k3 / 4)) * 2.0)
				m.order = {"mode": "move", "point": q}
				G.pc._obey(m, q)
				k3 += 1
		if k3 > 0:
			G.ui.message("Moving to the point on the map")
		click.accept_event()

# a slim health bar over whatever's under the mouse
func _hover_bar() -> void:
	var cam: Camera3D = G.pc.cam
	var mp = get_viewport().get_mouse_position()
	if mm_rect.has_point(mp):
		return
	var o = cam.project_ray_origin(mp)
	var d = cam.project_ray_normal(mp)
	var s = G.pc.pick_soldier(o, d)
	var hp = -1.0
	var top = Vector3.ZERO
	var name_ = ""
	if s != null and (s.team == 0 or not Fog.hidden(s)) and s.state != "dead":
		hp = clampf(s.hp / 100.0, 0.0, 1.0)
		top = s.pos + Vector3(0, 2.1, 0)
		name_ = s.sname
	else:
		var v = G.pc.pick_vehicle(o, d)
		if v != null and not v.dead and (v.team == 0 or v.visible):
			hp = clampf(v.hp / v.spec["hp"], 0.0, 1.0)
			top = v.pos + Vector3(0, 3.2, 0)
			name_ = v.spec["name"]
		else:
			var hit = G.ray(o, o + d * 600.0, G.L_WORLD)
			if not hit.is_empty():
				var st = Build.site_at(hit["position"], 1.5)
				if st != null and not st["dead"] and (st["team"] == 0 or st.get("seen0", false)):
					hp = 1.0 - Build.damage(st)
					top = st["p"] + Vector3(0, 3.5, 0)
					name_ = st["name"]
	if hp < 0.0 or cam.is_position_behind(top):
		return
	var sp = cam.unproject_position(top)
	var w = 54.0
	draw_rect(Rect2(sp + Vector2(-w / 2.0 - 1, -1), Vector2(w + 2, 7)), Color(0, 0, 0, 0.75))
	var col = Color(0.4, 0.95, 0.4) if hp > 0.6 else (Color(1.0, 0.8, 0.3) if hp > 0.3 else Color(1.0, 0.3, 0.25))
	draw_rect(Rect2(sp + Vector2(-w / 2.0, 0), Vector2(w * hp, 5)), col)
	var tw = font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(font, sp + Vector2(-tw / 2.0, -4), name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.9))

# supply in hand and coming in, under the score
var income_rect = Rect2()
func _income() -> void:
	if Support.points.is_empty() or earn_hist.size() < 2:
		return
	var vs = get_viewport_rect().size
	var a = earn_hist[0]
	var z = earn_hist[earn_hist.size() - 1]
	var span = maxf(10.0, z[0] - a[0])
	var per_min = (z[1] - a[1]) * 60.0 / span
	# falling? compare the last minute with the minute before
	var mid_i = 0
	for i in range(earn_hist.size()):
		if z[0] - earn_hist[i][0] <= 60.0:
			mid_i = i
			break
	var recent = (z[1] - earn_hist[mid_i][1]) * 60.0 / maxf(10.0, z[0] - earn_hist[mid_i][0])
	var older = (earn_hist[mid_i][1] - a[1]) * 60.0 / maxf(10.0, earn_hist[mid_i][0] - a[0]) if mid_i > 0 else recent
	var trend = "(rising)" if recent > older + 1.0 else ("(falling)" if recent < older - 1.0 else "")
	var t = "Supply %d   ·   +%.0f / min %s" % [Support.points[0], maxf(0.0, per_min), trend]
	var tw = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var at = Vector2(vs.x * 0.5 - tw * 0.5, 90.0)
	income_rect = Rect2(at + Vector2(-10, -16), Vector2(tw + 20, 22))
	draw_rect(income_rect, Color(0, 0, 0, 0.5))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.88, 0.5))
	if trend == "(falling)":
		var fw = font.get_string_size(trend, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, at + Vector2(tw - fw, 0), trend, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.35, 0.3))

# ---------------------------------------------------------------- what each squad's been told to do
# a small badge over each of your squads: a shield (holding / in cover), an arrow (moving, charging,
# falling back), a crosshair (attack-move), chevrons (following); readable when zoomed right out
# what each supply truck is doing, over the truck: loading at HQ (with a bar), driving out to a dump,
# unloading (with a bar), heading back; and a dotted line on the ground to where it's going
func truck_state(v) -> Array:
	var m = v.mission
	if m == null or m.get("type", "") != "supply":
		var lt = v.get_meta("load_t", 0.0) if v.has_meta("load_t") else 0.0
		if lt > G.sim_time:
			return ["Loading at HQ", 1.0 - (lt - G.sim_time) / Logistics.LOAD_TIME, Color(0.95, 0.8, 0.35), null]
		if v.cmd != null and G.dist2d(v.cmd, v.pos) > 8.0:
			return ["Driving", -1.0, Color(0.8, 0.85, 0.9), v.cmd]
		return ["Loaded · waiting for a dump to supply", -1.0, Color(0.75, 0.78, 0.72), null]
	var st = m.get("site")
	var nm = st["name"].to_lower() if st != null else "dump"
	match int(m["stage"]):
		0:
			return ["Taking supplies to the %s · %dm" % [nm, int(G.dist2d(v.pos, m["drop"]))], -1.0, Color(0.55, 0.85, 1.0), m["drop"]]
		1:
			return ["Unloading", 1.0 - clampf(m["wait"] / 6.0, 0.0, 1.0), Color(0.45, 0.9, 0.45), null]
	return ["Heading back to HQ to load up", -1.0, Color(0.8, 0.85, 0.9), m.get("exit")]

func _truck_tags() -> void:
	var cam = get_viewport().get_camera_3d()
	if cam == null:
		return
	for v in G.vehicles:
		if v.dead or v.team != 0 or v.kind != "supplytruck":
			continue
		var stt = truck_state(v)
		var top: Vector3 = v.pos + Vector3(0, 3.6, 0)
		if cam.is_position_behind(top):
			continue
		var sp = cam.unproject_position(top)
		var txt: String = stt[0]
		var w = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 16.0
		var box = Rect2(sp.x - w * 0.5, sp.y - 22.0, w, 18.0 + (5.0 if stt[1] >= 0.0 else 0.0))
		draw_style_box(Hud.pill(Color(0.06, 0.07, 0.08, 0.82), stt[2]), box)
		_word(box.position + Vector2(8, 13), txt, 11, stt[2])
		if stt[1] >= 0.0:
			var br = Rect2(box.position.x + 8, box.end.y - 6, w - 16, 3)
			draw_rect(br, Color(0, 0, 0, 0.6))
			draw_rect(Rect2(br.position, Vector2(br.size.x * clampf(stt[1], 0.0, 1.0), 3)), stt[2])
		# where it's headed: a dotted line along the ground
		if stt[3] != null and not cam.is_position_behind(stt[3]):
			var a = cam.unproject_position(v.pos + Vector3(0, 0.3, 0))
			var b2 = cam.unproject_position(stt[3])
			var n = int(a.distance_to(b2) / 10.0)
			for k in range(0, n, 2):
				draw_line(a.lerp(b2, float(k) / maxf(n, 1)), a.lerp(b2, float(k + 1) / maxf(n, 1)), Color(stt[2].r, stt[2].g, stt[2].b, 0.55), 2.0)

func _order_icons() -> void:
	var cam: Camera3D = G.pc.cam
	for q in G.squads:
		if q["team"] != 0:
			continue
		var men = q["members"].filter(func(m): return is_instance_valid(m) and m.state == "alive" and m.vehicle == null)
		if men.is_empty():
			continue
		var tally = {}
		var c = Vector3.ZERO
		for m in men:
			c += m.pos
			var o = m.order
			var tg = "free" if o == null else str(o.get("tag", o.get("mode", "")))
			tally[tg] = tally.get(tg, 0) + 1
		c /= men.size()
		var tag = ""
		for k in tally:
			if tag == "" or tally[k] > tally[tag]:
				tag = k
		if tag == "free" or tag == "":
			continue
		var top = c + Vector3(0, 3.0, 0)
		if cam.is_position_behind(top):
			continue
		var p = cam.unproject_position(top)
		var col = {"hold": Color(0.45, 0.75, 1.0), "cover": Color(0.45, 1.0, 0.55), "charge": Color(1.0, 0.45, 0.3), "fallback": Color(1.0, 0.8, 0.3),
			"amove": Color(1.0, 0.55, 0.25), "move": Color(0.9, 0.9, 0.9), "follow": Color(0.8, 0.7, 1.0)}.get(tag, Color(0.9, 0.9, 0.9))
		draw_circle(p, 11.0, Color(0, 0, 0, 0.6))
		draw_arc(p, 11.0, 0, TAU, 20, col, 1.5)
		match tag:
			"hold", "cover":
				var sh = PackedVector2Array([p + Vector2(-6, -6), p + Vector2(6, -6), p + Vector2(6, 0), p + Vector2(0, 7), p + Vector2(-6, 0)])
				_poly(sh, col)
				if tag == "cover":
					draw_line(p + Vector2(-3, -1), p + Vector2(3, -1), Color(0, 0, 0, 0.8), 1.5)
			"amove":
				draw_arc(p, 5.5, 0, TAU, 16, col, 1.5)
				for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					draw_line(p + d * 3.0, p + d * 8.5, col, 1.5)
			"follow":
				for k in range(2):
					var y = -3.0 + k * 5.0
					draw_polyline(PackedVector2Array([p + Vector2(-5, y + 3), p + Vector2(0, y - 1), p + Vector2(5, y + 3)]), col, 2.0)
			_:
				# an arrow the way the squad is heading (back toward home for a fallback)
				var dest: Vector3 = men[0].order.get("point", c) if men[0].order != null and men[0].order.get("point") != null else c + Vector3(0, 0, 1)
				var sd = cam.unproject_position(Vector3(dest.x, top.y, dest.z)) - p
				var dir = sd.normalized() if sd.length() > 1.0 else Vector2(0, -1)
				var tipp = p + dir * 7.0
				var sidev = Vector2(-dir.y, dir.x)
				draw_line(p - dir * 6.0, tipp - dir * 2.0, col, 2.5)
				_poly(PackedVector2Array([tipp + dir * 2.0, tipp - dir * 4.0 + sidev * 4.5, tipp - dir * 4.0 - sidev * 4.5]), col)
		_word(p + Vector2(-3, 22), str(q["id"] + 1), 10, Color(1, 1, 1, 0.8))

# A polygon that can't be cut into triangles (its corners in a line, or not numbers at all: the map is asked
# to draw before it has a size) is an error in the browser's console every time. Those are skipped.
func _poly(pts: PackedVector2Array, col: Color) -> void:
	# (three or four corners: a primitive, which goes to the graphics card with its neighbours. A polygon
	# is a draw call of its own)
	if pts.size() == 3:
		draw_primitive(pts, PackedColorArray([col, col, col]), PackedVector2Array())
	elif pts.size() == 4:
		draw_primitive(pts, PackedColorArray([col, col, col, col]), PackedVector2Array())
	elif pts.size() > 4 and not Geometry2D.triangulate_polygon(pts).is_empty():
		draw_colored_polygon(pts, col)
