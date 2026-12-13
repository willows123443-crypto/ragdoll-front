class_name SquadCards
extends VBoxContainer
# Commander view: a slim column of cards, one per squad on your side, next to the menu buttons.
# Each is one line: number, kind (or the vehicle a crew runs), men left, what it's doing, and a thin
# health bar underneath. Click a card to select that squad and look at it; the header folds them away.

var cards: Array = []
var t = 0.0
var folded = false
var head: Button
const CW = 182

var click_k = -1
var click_ms = 0

func _ready() -> void:
	add_theme_constant_override("separation", 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(118, 12)
	visible = false
	head = Button.new()
	head.focus_mode = Control.FOCUS_NONE
	head.custom_minimum_size = Vector2(CW, 20)
	head.add_theme_font_size_override("font_size", 11)
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var hs = StyleBoxFlat.new()
	hs.bg_color = Hud.BG_SOFT
	hs.set_corner_radius_all(Hud.RADIUS)
	hs.content_margin_left = 6
	head.add_theme_stylebox_override("normal", hs)
	head.add_theme_stylebox_override("hover", hs)
	head.add_theme_stylebox_override("pressed", hs)
	head.pressed.connect(func():
		folded = not folded
		t = 0.0)
	add_child(head)

# the vehicle a squad's men are all riding in (as its crew), or null
static func crew_vehicle(q: Dictionary):
	var v = null
	var any = false
	for m in q["members"]:
		if not is_instance_valid(m) or m.state == "dead":
			continue
		any = true
		if m.state != "riding" or m.vehicle == null or not is_instance_valid(m.vehicle):
			return null
		if v == null:
			v = m.vehicle
		elif v != m.vehicle:
			return null
		var role = m.vehicle.spec["seats"][m.seat]["role"] if m.seat >= 0 and m.seat < m.vehicle.spec["seats"].size() else "pass"
		if role == "pass" and not m.vehicle.spec.get("static", false):
			return null
	return v if any else null

static func kind_of(q: Dictionary) -> String:
	var cv = crew_vehicle(q)
	if cv != null:
		var nm: String = cv.spec["name"]
		return nm.replace("Command truck", "Cmd truck").replace("Supply truck", "Supply")
	var roles = {}
	var n = 0
	for m in q["members"]:
		if is_instance_valid(m) and m.state != "dead":
			roles[m.role] = roles.get(m.role, 0) + 1
			n += 1
	if n == 0:
		return "Squad"
	if roles.get("sniper", 0) + roles.get("spotter", 0) >= n:
		return "Snipers"
	if roles.get("mg", 0) * 2 >= n:
		return "MG team"
	if roles.get("at", 0) * 2 >= n:
		return "Anti-tank"
	if roles.get("engineer", 0) * 2 >= n:
		return "Engineers"
	if roles.get("medic", 0) * 2 >= n:
		return "Medics"
	return "Rifles"

static func icon_of(q: Dictionary) -> String:
	var cv = crew_vehicle(q)
	if cv != null:
		# (a lorry isn't a tank: each sort of vehicle gets its own outline)
		if cv.spec.get("static", false):
			return "gun"
		if cv.kind in ["truck", "supplytruck", "ammotruck", "ambulance", "radar", "bridger"]:
			return "truck"
		if cv.kind in ["jeep", "technical", "motorbike"]:
			return "car"
		return "vehicle"
	match kind_of(q):
		"Snipers":
			return "sniper"
		"MG team":
			return "mg"
		"Anti-tank":
			return "at"
		"Engineers":
			return "shotgun"
		"Medics":
			return "medic"
	return "rifle"

# what the squad is up to, from its men (a crew: from its vehicle)
static func doing(q: Dictionary) -> Array:
	var cv = crew_vehicle(q)
	if cv != null:
		if cv.spec.get("static", false):
			return ["Manning", Color(0.75, 0.85, 0.75)]
		if cv.fuel <= 0.0:
			return ["Out of fuel", Color(1.0, 0.45, 0.35)]
		if cv.fuel < 0.2:
			return ["Low fuel", Color(1.0, 0.75, 0.3)]
		if absf(cv.speed) > 1.0:
			return ["Driving", Color(0.75, 0.9, 1.0)]
		return ["Parked", Color(0.8, 0.82, 0.78)]
	var n = 0
	var moving = 0
	var fighting = 0
	var pinned = 0
	var building = 0
	var riding = 0
	var cover = 0
	var dry = 0
	for m in q["members"]:
		if not is_instance_valid(m) or m.state == "dead":
			continue
		n += 1
		# only men actually sitting in a vehicle count as mounted
		if m.state == "riding" and m.vehicle != null and is_instance_valid(m.vehicle) and not m.vehicle.dead:
			riding += 1
			continue
		if m.state != "alive":
			continue
		if m.supp > 0.9:
			pinned += 1
		# (really fighting: an enemy in view within range, shooting, or being shot at. Knowing where the
		# enemy is across the map isn't a fight, and the cards said "Fighting" from the first second)
		if (m.vis_t != null and is_instance_valid(m.vis_t) and m.vis_t.state == "alive" and G.dist2d(m.vis_t.pos, m.pos) < 160.0) or G.sim_time - m.fired_t < 4.0 or m.supp > 0.3:
			fighting += 1
		if m.task in ["construct", "repair"]:
			building += 1
		if m.reserve <= 0 and m.mag <= 0:
			dry += 1
		if m.move_target != null and m.want.length_squared() > 0.5:
			moving += 1
		if m.in_cover:
			cover += 1
	if n == 0:
		return ["Wiped out", Color(0.6, 0.6, 0.6)]
	if riding * 2 > n:
		return ["Mounted", Color(0.7, 0.8, 1.0)]
	if pinned * 2 >= n:
		return ["Pinned!", Color(1.0, 0.45, 0.35)]
	# nothing left to shoot with matters more than anything else that's going on
	if dry * 2 >= n:
		return ["Out of ammo", Color(1.0, 0.5, 0.75)]
	if q.get("room") != null:
		return ["Clearing rooms", Color(1.0, 0.75, 0.4)]
	if fighting > 0:
		return ["Fighting", Color(1.0, 0.7, 0.35)]
	if q.get("tank") != null and is_instance_valid(q["tank"]) and not q["tank"].dead and G.sim_time < q.get("tank_t", 0.0):
		return ["With the tank", Color(0.7, 0.85, 1.0)]
	if building > 0:
		return ["Building", Color(0.95, 0.85, 0.45)]
	if moving * 2 >= n:
		return ["Moving", Color(0.75, 0.9, 1.0)]
	if cover * 2 >= n:
		return ["In cover", Color(0.6, 0.95, 0.6)]
	return ["Holding", Color(0.8, 0.82, 0.78)]

func _card(i: int) -> Dictionary:
	while cards.size() <= i:
		var k = cards.size()
		# A card is a button with nothing of its own to show: the column draws every card itself, kind by
		# kind (see _draw). As a panel, three labels, an icon and a bar each, in that order, the texture
		# changed a dozen times a card, and each change is another draw call: 110 a picture for nine cards.
		var b = Button.new()
		b.custom_minimum_size = Vector2(CW, 38)
		b.focus_mode = Control.FOCUS_NONE
		var sb = StyleBoxFlat.new()
		sb.bg_color = Hud.BG
		sb.set_corner_radius_all(Hud.RADIUS)
		sb.border_color = Color(Hud.ACCENT.r, Hud.ACCENT.g, Hud.ACCENT.b, 0.0)
		sb.set_border_width_all(1)
		var sh = sb.duplicate()
		sh.bg_color = Color(0.14, 0.16, 0.17, 0.85)
		var none = StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, none)
		b.mouse_entered.connect(queue_redraw)
		b.mouse_exited.connect(queue_redraw)
		b.pressed.connect(func():
			# one click picks the squad; a second click on the same card straight after takes the view to it
			var now = Time.get_ticks_msec()
			var dbl = click_k == k and now - click_ms < 420
			click_k = k
			click_ms = now
			G.pc.select_squad(k, 1 if dbl else 0))
		add_child(b)
		cards.append({"b": b, "sb": sb, "sh": sh, "q": null, "icon": null, "top": "", "act": "", "act_col": Color(0.8, 0.8, 0.8), "frac": 0.0, "bar_col": Color(0.45, 0.85, 0.4, 0.9)})
	return cards[i]

func _process(dt: float) -> void:
	var hp0 = Time.get_ticks_usec()
	_process_all(dt)
	G.hp["squad cards"] = G.hp.get("squad cards", 0) + Time.get_ticks_usec() - hp0

func _process_all(dt: float) -> void:
	var show = G.started and G.player == null and not G.ui.menu_open() and not G.editor.active and not G.over and Hive.on == ""
	var qs = G.pc.my_squads() if show else []
	visible = show and not qs.is_empty()
	# beside the Menu button, unless that would run under the scores at the top (a narrow screen, or
	# bigger text): then under the Menu button
	if visible and G.ui.top_bar != null and is_instance_valid(G.ui.top_bar):
		var tb: Rect2 = G.ui.top_bar.get_global_rect()
		var want = Vector2(118, 12) if 118.0 + CW + 8.0 < tb.position.x else Vector2(12, 64)
		if position != want:
			position = want
	if not visible:
		return
	t -= dt
	if t > 0.0:
		return
	t = 0.25
	var n = mini(qs.size(), 9)
	head.text = ("+ " if folded else "- ") + "Squads (%d)" % qs.size()
	for i in range(n):
		var q = qs[i]
		var c = _card(i)
		c["b"].visible = not folded
		if folded:
			continue
		var alive = 0
		var hp = 0.0
		var sel = false
		for m in q["members"]:
			if is_instance_valid(m) and m.state != "dead":
				alive += 1
				hp += clampf(m.hp, 0.0, 100.0)
				if m in G.pc.selection:
					sel = true
		var total = maxi(alive, q.get("size0", q["members"].size()))
		q["size0"] = total
		c["icon"] = Icons.get_icon(icon_of(q))
		c["top"] = "%s %d/%d" % [kind_of(q), alive, total]
		var frac = hp / maxf(1.0, total * 100.0)
		c["bar_col"] = Color(0.45, 0.85, 0.4, 0.9) if frac > 0.6 else (Color(0.95, 0.75, 0.3, 0.9) if frac > 0.3 else Color(0.95, 0.35, 0.3, 0.9))
		c["frac"] = clampf(frac, 0.0, 1.0)
		var d = doing(q)
		c["act"] = d[0]
		c["act_col"] = d[1]
		c["sb"].border_color = Color(Hud.ACCENT.r, Hud.ACCENT.g, Hud.ACCENT.b, 0.95 if sel else 0.0)
		c["sh"].border_color = c["sb"].border_color
		c["q"] = q
		c["b"].tooltip_text = "Squad %d: click to select it (or press %d) · double-click to go to it · End cycles through squads in contact" % [i + 1, i + 1]
	for i in range(n, cards.size()):
		cards[i]["b"].visible = false
	queue_redraw()

# Every card, drawn by the column itself in passes: the panels, then everything that is a plain
# rectangle, then the little pictures (the same picture together), then the lettering.
func _draw() -> void:
	if folded or not visible:
		return
	var font = get_theme_default_font()
	var rects = []       # [Rect2, Color]
	var pics = []        # [Texture2D, Rect2, Color]
	var words = []       # [Vector2, String, size, Color, width]
	var a11 = font.get_ascent(11)
	var d11 = font.get_descent(11)
	var a14 = font.get_ascent(14)
	var d14 = font.get_descent(14)
	for i in range(cards.size()):
		var c = cards[i]
		var b: Button = c["b"]
		var q = c["q"]
		if not b.visible or q == null:
			continue
		var r = Rect2(b.position, b.size)
		draw_style_box(c["sh"] if b.is_hovered() else c["sb"], r)
		# the top line: number, what it is, how many, what it's doing
		words.append([Vector2(r.position.x + 5.0, r.position.y + (21.0 - a14 - d14) * 0.5 + a14), str(i + 1), 14, Color(1.0, 0.86, 0.4), -1.0])
		var tex: Texture2D = c["icon"]
		if tex != null:
			var ts = tex.get_size()
			var k = minf(28.0 / maxf(ts.x, 1.0), 12.0 / maxf(ts.y, 1.0))
			pics.append([tex, Rect2(r.position + Vector2(20.0 + (28.0 - ts.x * k) * 0.5, 4.5 + (12.0 - ts.y * k) * 0.5), ts * k), Color(1, 1, 1)])
		var base = r.position.y + (21.0 - a11 - d11) * 0.5 + a11
		var aw = font.get_string_size(c["act"], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		words.append([Vector2(r.end.x - 5.0 - aw, base), c["act"], 11, c["act_col"], -1.0])
		words.append([Vector2(r.position.x + 53.0, base), c["top"], 11, Color(0.92, 0.92, 0.88), maxf(10.0, r.size.x - 53.0 - 5.0 - aw - 5.0)])
		rects.append([Rect2(r.position.x + 3.0, r.end.y - 3.0, (r.size.x - 6.0) * c["frac"], 3.0), c["bar_col"]])
		# a row of the men in it: each one's weapon, and a pip for how he's doing
		var o = r.position + Vector2(18.0, 21.0)
		var x = 0.0
		for m in q["members"]:
			if not is_instance_valid(m):
				continue
			if x + 16.0 > r.size.x - 18.0:
				break
			var col = Color(0.92, 0.92, 0.88)
			var pip = Color(0.45, 0.9, 0.4)
			if m.state == "dead":
				col = Color(0.45, 0.45, 0.45, 0.6)
				pip = Color(0.3, 0.3, 0.3)
			elif m.state == "wounded":
				col = Color(1.0, 0.45, 0.4)
				pip = Color(1.0, 0.3, 0.25)
			elif m.hp < 35.0:
				pip = Color(1.0, 0.35, 0.3)
			elif m.hp < 70.0:
				pip = Color(1.0, 0.8, 0.3)
			var wid: String = m.wid if "wid" in m else "rifle"
			if m.cls == "medic":
				wid = "medic"
			pics.append([Icons.get_icon(wid), Rect2(o.x + x, o.y, 15, 6), col])
			rects.append([Rect2(o.x + x + 1, o.y + 8, 13, 3), Color(0, 0, 0, 0.5)])
			if m.state != "dead":
				rects.append([Rect2(o.x + x + 1, o.y + 8, 13.0 * clampf(m.hp / 100.0, 0.05, 1.0), 3), pip])
			x += 16.5
		# a vehicle crew's card has a fuel gauge on the right
		var cv = crew_vehicle(q)
		if cv != null and not cv.spec.get("static", false) and not cv.spec.get("air", false):
			var fx = r.end.x - 30.0
			var fc = Color(0.95, 0.75, 0.3) if cv.fuel > 0.2 else Color(1.0, 0.35, 0.3)
			words.append([Vector2(fx - 9.0, o.y + 9.0), "F", 8, Color(0.85, 0.85, 0.8), -1.0])
			rects.append([Rect2(fx, o.y + 4, 28, 4), Color(0, 0, 0, 0.5)])
			rects.append([Rect2(fx, o.y + 4, 28.0 * clampf(cv.fuel, 0.0, 1.0), 4), fc])
	for e in rects:
		draw_rect(e[0], e[1])
	pics.sort_custom(func(p, q2): return p[0].get_rid().get_id() < q2[0].get_rid().get_id())
	for e in pics:
		draw_texture_rect(e[0], e[1], false, e[2])
	# (the dark edge round the letters first, all of it, then the letters: the two come off different
	# sheets, and going back and forth between them was two draw calls a word)
	words.sort_custom(func(p, q2): return p[2] < q2[2])
	for e in words:
		draw_string_outline(font, e[0], e[1], HORIZONTAL_ALIGNMENT_LEFT, e[4], e[2], 4, Color(0, 0, 0, 0.8))
	for e in words:
		draw_string(font, e[0], e[1], HORIZONTAL_ALIGNMENT_LEFT, e[4], e[2], e[3])
