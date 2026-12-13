class_name Career
# Your record across every battle you play (kept in user://career.cfg, apart from the settings) and the
# achievements earned along the way. Nothing is counted in the attract-mode battles behind the title
# screen, or in the automatic tests (bar --careertest, which uses a file of its own).

const ACH = [
	["first_win", "First victory", "Win a battle"],
	["ten_wins", "Veteran commander", "Win 10 battles"],
	["fifty_wins", "Old soldier", "Win 50 battles"],
	["flawless", "Not one lost", "Win a battle of at least 8 a side without your side losing a single man"],
	["light", "Light losses", "Win a battle of at least 8 a side losing fewer than a quarter as many men as the enemy"],
	["wave10", "Held the line", "Survive 10 waves of the dead"],
	["wave20", "Endless night", "Survive 20 waves of the dead"],
	["hive_take", "The town is ours", "Take a town as the horde"],
	["hive_hold", "The hive endures", "Hold the hive against the living"],
	["night", "Before first light", "Win a night assault"],
	["commander", "Eyes on the map", "Win a battle in Commander"],
	["campaign", "The war is won", "Win a campaign"],
	["kills100", "Marksman", "100 kills with your own hands, across all battles"],
	["kills1000", "Legend", "1,000 kills with your own hands"],
	["heads25", "Steady aim", "25 headshots of your own"],
	["tank", "Tank buster", "Destroy a tank yourself"],
	["taker", "Many faces", "Take over 25 soldiers"],
	["own_map", "Architect", "Play a battle on a map you made in the editor"],
	["snow", "Cold front", "Win a battle in the snowy village"],
	["sniper", "One shot", "Kill an enemy from 150 m or more yourself"],
]

static var data: Dictionary = {}
static var loaded = false
static var b_lost = 0            # this battle: men lost on the side you're on
static var b_kills = 0
static var pending: Array = []   # achievements waiting to be shown

static func _off() -> bool:
	if G.attract:
		return true
	var a = OS.get_cmdline_user_args()
	return not a.is_empty() and not a.has("--careertest")

static func _path() -> String:
	return "user://career_test.cfg" if OS.get_cmdline_user_args().has("--careertest") else "user://career.cfg"

static func load_data() -> void:
	if loaded:
		return
	loaded = true
	data = {"battles": 0, "wins": 0, "losses": 0, "kills": 0, "heads": 0, "deaths": 0, "taken": 0, "vehicles": 0,
		"best_wave": 0, "secs": 0.0, "maps": {}, "modes": {}, "ach": {}, "seen_ver": ""}
	var cf = ConfigFile.new()
	if cf.load(_path()) != OK:
		return
	for k in data.keys():
		data[k] = cf.get_value("career", k, data[k])

static func save() -> void:
	if not loaded:
		return
	var cf = ConfigFile.new()
	for k in data.keys():
		cf.set_value("career", k, data[k])
	cf.save(_path())

static func _bump(k: String, n = 1) -> void:
	load_data()
	data[k] = data.get(k, 0) + n

# your side: the living in a battle, the dead when you're playing the horde
static func my_team() -> int:
	return 1 if Hive.on != "" else 0

# ---------------------------------------------------------------- hooks from the game
static func battle_started() -> void:
	b_lost = 0
	b_kills = 0
	if _off():
		return
	load_data()
	var m: Dictionary = data["maps"]
	m[G.map_id] = int(m.get(G.map_id, 0)) + 1
	var md: Dictionary = data["modes"]
	md[G.mode] = int(md.get(G.mode, 0)) + 1
	if G.map_id.begins_with("custom"):
		unlock("own_map")
	save()

static func battle_ended(winner: int, secs: float) -> void:
	if _off():
		return
	load_data()
	_bump("battles")
	data["secs"] = float(data["secs"]) + secs
	var me = my_team()
	if winner == me:
		_bump("wins")
		unlock("first_win")
		if int(data["wins"]) >= 10:
			unlock("ten_wins")
		if int(data["wins"]) >= 50:
			unlock("fifty_wins")
		var foe_lost = Stats.teams[1 - me]["deaths"] if Stats.teams.size() > 1 else 0
		if G.team_size >= 8 and G.mode != "horde":
			if b_lost == 0:
				unlock("flawless")
			if foe_lost >= 8 and float(b_lost) < foe_lost * 0.25:
				unlock("light")
		if Hive.on == "attack":
			unlock("hive_take")
		elif Hive.on == "defend":
			unlock("hive_hold")
		if G.night_op:
			unlock("night")
		if G.mode == "commander":
			unlock("commander")
		if G.map_id == "snowvillage":
			unlock("snow")
	else:
		_bump("losses")
	save()

static func killed(victim, attacker, head: bool) -> void:
	if _off() or not G.started or G.over:
		return
	if victim.team == my_team():
		b_lost += 1
	if attacker != null and is_instance_valid(attacker) and attacker.is_player and attacker.team != victim.team:
		_bump("kills")
		b_kills += 1
		if head:
			_bump("heads")
		if int(data["kills"]) >= 100:
			unlock("kills100")
		if int(data["kills"]) >= 1000:
			unlock("kills1000")
		if int(data["heads"]) >= 25:
			unlock("heads25")
		if G.dist2d(attacker.pos, victim.pos) >= 150.0:
			unlock("sniper")
	if victim.is_player:
		_bump("deaths")

static func vehicle_destroyed(v, attacker) -> void:
	if _off() or attacker == null or not is_instance_valid(attacker) or not attacker.is_player:
		return
	if v.team == attacker.team:
		return
	_bump("vehicles")
	if v.kind in ["tank", "heavytank"]:
		unlock("tank")
	save()

static func took_over() -> void:
	if _off():
		return
	_bump("taken")
	if int(data["taken"]) >= 25:
		unlock("taker")

static func wave_survived(w: int) -> void:
	if _off():
		return
	load_data()
	if w > int(data["best_wave"]):
		data["best_wave"] = w
	if w >= 10:
		unlock("wave10")
	if w >= 20:
		unlock("wave20")
	save()

static func campaign_won() -> void:
	if _off():
		return
	unlock("campaign")

# ---------------------------------------------------------------- achievements
static func has(id: String) -> bool:
	load_data()
	return data["ach"].has(id)

static func unlock(id: String) -> void:
	load_data()
	if data["ach"].has(id):
		return
	data["ach"][id] = Time.get_unix_time_from_system()
	save()
	for a in ACH:
		if a[0] == id:
			pending.append(a)
			BugBox.note("achievement", a[1])
			break

static func name_of(id: String) -> String:
	for a in ACH:
		if a[0] == id:
			return a[1]
	return id

static func fav_map() -> String:
	load_data()
	var best = ""
	var bn = 0
	for k in data["maps"]:
		if int(data["maps"][k]) > bn:
			bn = int(data["maps"][k])
			best = k
	return best

# ---------------------------------------------------------------- what's new
# (shown once when the game has changed since you last opened it, and any time from the title screen)
const VERSION = "2026.12.19"
const NEWS = [
	"Soldiers shout out loud, in real voices: Americans for Alpha, Britons for Bravo, older and rougher men for the militia. Officers passing orders on sound as if they're on the radio",
	"An announcer calls the big moments in sandbox battles: first blood, a tank destroyed, a side breaking, the last man standing, who wins",
	"Commanding from above, you hear your squads on the radio: reporting in, pinned and asking for support, calling the guns",
	"New music: an orchestral title tune, and battle music that follows how hot the fighting gets. Tin hats fly off: a head hit or a blast close by sends a helmet spinning, and now and then a round glances off one",
	"Fixed: the Zombie horde setup, Record, What's new and four other panels opened see-through from the title screen; loading a saved battle doubled the MG nests; hold-fire and ambush orders didn't stop grenades",
	"Settings has switches for the shouts, the announcer and the radio chatter, and Try the sounds to hear each. Earlier: recorded sound effects, and Start a battle at one click",
]

static func news_due() -> bool:
	if _off():
		return false
	load_data()
	return str(data["seen_ver"]) != VERSION

static func news_seen() -> void:
	load_data()
	data["seen_ver"] = VERSION
	save()
