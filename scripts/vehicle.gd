class_name Vehicle
extends Node3D
# Jeeps (with a mounted machine gun), troop trucks and tanks. Arcade driving over the terrain,
# seats for the crew, AI drivers and gunners, damage, wrecks, and running people over.
# Local axes: +z is forward, +x is the vehicle's left, +y up.

const SPECS = {
	"jeep": {"name": "Jeep", "len": 4.2, "wid": 2.0, "speed": 15.0, "rev": 5.0, "accel": 7.0, "turn": 1.5, "hp": 520.0,
		"bullet": 0.35, "tracked": false, "standoff": 38.0,
		"seats": [
			{"o": Vector3(0.45, 1.12, 0.15), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.0, 2.0, -1.25), "role": "gunner", "pose": "stand", "face": 0.0, "turret": true},
			{"o": Vector3(-0.45, 1.12, 0.15), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(-0.5, 1.12, -0.85), "role": "pass", "pose": "sit", "face": 0.0}]},
	"truck": {"name": "Truck", "len": 7.2, "wid": 2.5, "speed": 11.0, "rev": 4.0, "accel": 4.5, "turn": 1.0, "hp": 650.0,
		"bullet": 0.3, "tracked": false, "standoff": 0.0,
		"seats": [
			{"o": Vector3(0.5, 1.6, 2.3), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.8, 1.62, -0.1), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.8, 1.62, -0.1), "role": "pass", "pose": "sit", "face": PI / 2.0},
			{"o": Vector3(0.8, 1.62, -1.0), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.8, 1.62, -1.0), "role": "pass", "pose": "sit", "face": PI / 2.0},
			{"o": Vector3(0.8, 1.62, -1.9), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.8, 1.62, -1.9), "role": "pass", "pose": "sit", "face": PI / 2.0},
			{"o": Vector3(0.8, 1.62, -2.8), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.8, 1.62, -2.8), "role": "pass", "pose": "sit", "face": PI / 2.0}]},
	"halftrack": {"name": "Half-track", "len": 6.2, "wid": 2.4, "speed": 10.5, "rev": 4.0, "accel": 4.5, "turn": 1.0, "hp": 900.0,
		"bullet": 0.12, "tracked": false, "standoff": 30.0, "gun": "mg",
		"seats": [
			{"o": Vector3(0.5, 1.55, 1.7), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.0, 2.05, 0.45), "role": "gunner", "pose": "stand", "face": 0.0, "turret": true},
			{"o": Vector3(0.75, 1.5, -0.4), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.75, 1.5, -0.4), "role": "pass", "pose": "sit", "face": PI / 2.0},
			{"o": Vector3(0.75, 1.5, -1.3), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.75, 1.5, -1.3), "role": "pass", "pose": "sit", "face": PI / 2.0},
			{"o": Vector3(0.75, 1.5, -2.2), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.75, 1.5, -2.2), "role": "pass", "pose": "sit", "face": PI / 2.0}]},
	"armoredcar": {"name": "Armoured car", "len": 5.2, "wid": 2.4, "speed": 16.0, "rev": 6.0, "accel": 6.5, "turn": 1.2, "hp": 1000.0,
		"bullet": 0.06, "tracked": false, "standoff": 40.0, "gun": "autocannon",
		"seats": [
			{"o": Vector3(0.5, 1.2, 1.3), "role": "driver", "pose": "hidden", "face": 0.0},
			{"o": Vector3(0.0, 2.1, -0.3), "role": "gunner", "pose": "hidden", "face": 0.0}]},
	"motorbike": {"name": "Motorbike", "len": 2.6, "wid": 1.9, "speed": 19.0, "rev": 4.0, "accel": 9.0, "turn": 2.0, "hp": 200.0,
		"bullet": 0.6, "tracked": false, "standoff": 30.0, "gun": "mg",
		"seats": [
			{"o": Vector3(-0.45, 1.25, -0.1), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.55, 1.0, 0.0), "role": "gunner", "pose": "sit", "face": 0.0}]},
	"artillery": {"name": "Field gun", "len": 4.5, "wid": 2.4, "speed": 0.0, "rev": 0.0, "accel": 0.0, "turn": 0.0, "hp": 600.0,
		"bullet": 0.15, "tracked": false, "standoff": 0.0, "static": true,
		"seats": [{"o": Vector3(0.9, 0.95, -1.6), "role": "gunner", "pose": "stand", "face": 0.0}]},
	"technical": {"name": "Technical", "len": 4.9, "wid": 2.0, "speed": 15.0, "rev": 5.0, "accel": 7.0, "turn": 1.4, "hp": 460.0,
		"bullet": 0.4, "tracked": false, "standoff": 34.0,
		"seats": [
			{"o": Vector3(0.45, 0.9, 0.45), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.0, 2.27, -1.45), "role": "gunner", "pose": "stand", "face": 0.0, "turret": true},
			{"o": Vector3(-0.45, 0.9, 0.45), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.6, 1.25, -1.9), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.6, 1.25, -1.9), "role": "pass", "pose": "sit", "face": PI / 2.0}]},
	"atgun": {"name": "Anti-tank gun", "len": 3.8, "wid": 2.0, "speed": 1.5, "rev": 1.0, "accel": 1.2, "turn": 0.4, "hp": 520.0,
		"bullet": 0.25, "tracked": false, "standoff": 80.0,
		"seats": [
			{"o": Vector3(0.0, 0.95, -2.35), "role": "driver", "pose": "push", "face": 0.0},
			{"o": Vector3(0.62, 0.95, -0.85), "role": "gunner", "pose": "stand", "face": 0.0}]},
	"dinghy": {"name": "Assault boat", "len": 5.2, "wid": 1.9, "speed": 6.5, "rev": 3.0, "accel": 3.0, "turn": 1.1, "hp": 260.0,
		"bullet": 0.7, "tracked": false, "standoff": 0.0, "boat": true,
		"seats": [
			{"o": Vector3(0.0, 0.95, -2.0), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.45, 0.8, 1.3), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(-0.45, 0.8, 1.3), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.45, 0.8, 0.4), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(-0.45, 0.8, 0.4), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.45, 0.8, -0.5), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(-0.45, 0.8, -0.5), "role": "pass", "pose": "sit", "face": 0.0}]},
	"heli": {"name": "Transport helicopter", "len": 11.0, "wid": 3.0, "speed": 26.0, "rev": 8.0, "accel": 8.0, "turn": 1.0, "hp": 700.0,
		"bullet": 0.3, "tracked": false, "standoff": 0.0, "air": true,
		"seats": [
			{"o": Vector3(0.3, 1.0, 2.75), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.78, 1.05, 1.2), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.78, 1.05, 1.2), "role": "pass", "pose": "sit", "face": PI / 2.0},
			{"o": Vector3(0.78, 1.05, 0.4), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.78, 1.05, 0.4), "role": "pass", "pose": "sit", "face": PI / 2.0},
			{"o": Vector3(0.78, 1.05, -0.4), "role": "pass", "pose": "sit", "face": -PI / 2.0},
			{"o": Vector3(-0.78, 1.05, -0.4), "role": "pass", "pose": "sit", "face": PI / 2.0}]},
	"gunship": {"name": "Gunship", "len": 10.0, "wid": 2.4, "speed": 30.0, "rev": 8.0, "accel": 9.0, "turn": 1.2, "hp": 900.0,
		"bullet": 0.2, "tracked": false, "standoff": 0.0, "air": true, "gun": "mg",
		"seats": [
			{"o": Vector3(0.0, 1.5, 1.6), "role": "driver", "pose": "hidden", "face": 0.0},
			{"o": Vector3(0.0, 1.5, 2.6), "role": "gunner", "pose": "hidden", "face": 0.0}]},
	"boat": {"name": "Landing craft", "len": 9.0, "wid": 3.4, "speed": 9.0, "rev": 4.0, "accel": 3.5, "turn": 0.6, "hp": 800.0,
		"bullet": 0.1, "tracked": false, "standoff": 0.0, "boat": true,
		"seats": [
			{"o": Vector3(0.0, 1.95, -3.8), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.9, 1.3, 2.0), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(-0.9, 1.3, 2.0), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.9, 1.3, 0.8), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(-0.9, 1.3, 0.8), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.9, 1.3, -0.4), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(-0.9, 1.3, -0.4), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.9, 1.3, -1.6), "role": "pass", "pose": "sit", "face": 0.0},
			{"o": Vector3(-0.9, 1.3, -1.6), "role": "pass", "pose": "sit", "face": 0.0}]},
	"nest": {"name": "MG nest", "len": 3.2, "wid": 3.2, "speed": 0.0, "rev": 0.0, "accel": 0.0, "turn": 0.0, "hp": 900.0,
		"bullet": 0.04, "tracked": false, "standoff": 0.0, "static": true,
		"seats": [{"o": Vector3(0.0, 0.95, -0.55), "role": "gunner", "pose": "stand", "face": 0.0, "turret": true}]},
	"mortar": {"name": "Mortar", "len": 1.6, "wid": 1.6, "speed": 0.0, "rev": 0.0, "accel": 0.0, "turn": 0.0, "hp": 260.0,
		"bullet": 0.5, "tracked": false, "standoff": 0.0, "static": true,
		"seats": [{"o": Vector3(0.75, 0.95, -0.2), "role": "gunner", "pose": "stand", "face": 0.0}]},
	"searchlight": {"name": "Searchlight", "len": 1.8, "wid": 1.8, "speed": 0.0, "rev": 0.0, "accel": 0.0, "turn": 0.0, "hp": 160.0,
		"bullet": 0.6, "tracked": false, "standoff": 0.0, "static": true, "gun": "light",
		"seats": [{"o": Vector3(-0.55, 0.0, -0.75), "role": "gunner", "pose": "stand", "face": 0.0, "turret": true}]},
	"aagun": {"name": "Anti-aircraft gun", "len": 3.0, "wid": 3.0, "speed": 0.0, "rev": 0.0, "accel": 0.0, "turn": 0.0, "hp": 700.0,
		"bullet": 0.1, "tracked": false, "standoff": 0.0, "static": true, "gun": "aa",
		"seats": [{"o": Vector3(0.0, 1.35, -0.55), "role": "gunner", "pose": "stand", "face": 0.0, "turret": true}]},
	"fighter": {"name": "Fighter", "len": 9.0, "wid": 10.0, "speed": 52.0, "rev": 24.0, "accel": 10.0, "turn": 1.0, "hp": 480.0,
		"bullet": 0.35, "tracked": false, "standoff": 0.0, "air": true, "plane": true,
		"seats": [{"o": Vector3(0.0, 1.55, 0.2), "role": "driver", "pose": "hidden", "face": 0.0}]},
	"bomber": {"name": "Dive bomber", "len": 11.0, "wid": 13.0, "speed": 42.0, "rev": 22.0, "accel": 8.0, "turn": 0.8, "hp": 650.0,
		"bullet": 0.3, "tracked": false, "standoff": 0.0, "air": true, "plane": true,
		"seats": [{"o": Vector3(0.0, 1.55, 0.8), "role": "driver", "pose": "hidden", "face": 0.0},
			{"o": Vector3(0.0, 1.5, -0.9), "role": "gunner", "pose": "hidden", "face": PI}]},
	"bridger": {"name": "Bridge layer", "len": 7.4, "wid": 3.3, "speed": 7.0, "rev": 3.0, "accel": 3.0, "turn": 0.8, "hp": 1300.0,
		"bullet": 0.0, "tracked": true, "standoff": 0.0,
		"seats": [{"o": Vector3(0.6, 1.0, 1.8), "role": "driver", "pose": "hidden", "face": 0.0}]},
	"supplytruck": {"name": "Supply truck", "len": 7.2, "wid": 2.5, "speed": 10.5, "rev": 4.0, "accel": 4.2, "turn": 1.0, "hp": 600.0,
		"bullet": 0.3, "tracked": false, "standoff": 0.0,
		"seats": [
			{"o": Vector3(0.5, 1.6, 2.3), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(-0.5, 1.6, 2.3), "role": "pass", "pose": "sit", "face": 0.0}]},
	"ammotruck": {"name": "Ammo truck", "len": 7.2, "wid": 2.5, "speed": 10.0, "rev": 4.0, "accel": 4.2, "turn": 1.0, "hp": 560.0,
		"bullet": 0.3, "tracked": false, "standoff": 0.0,
		"seats": [
			{"o": Vector3(0.5, 1.6, 2.3), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(-0.5, 1.6, 2.3), "role": "pass", "pose": "sit", "face": 0.0}]},
	"ambulance": {"name": "Ambulance", "len": 7.2, "wid": 2.5, "speed": 12.0, "rev": 4.0, "accel": 5.0, "turn": 1.0, "hp": 550.0,
		"bullet": 0.35, "tracked": false, "standoff": 0.0,
		"seats": [
			{"o": Vector3(0.5, 1.6, 2.3), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.6, 1.6, -0.5), "role": "pass", "pose": "hidden", "face": 0.0},
			{"o": Vector3(-0.6, 1.6, -0.5), "role": "pass", "pose": "hidden", "face": 0.0},
			{"o": Vector3(0.6, 1.6, -2.0), "role": "pass", "pose": "hidden", "face": 0.0},
			{"o": Vector3(-0.6, 1.6, -2.0), "role": "pass", "pose": "hidden", "face": 0.0}]},
	# a closed van with a tall mast of aerials that fills the enemy's radio with noise (Comms.jammed)
	"jammer": {"name": "Jamming truck", "len": 7.2, "wid": 2.5, "speed": 10.0, "rev": 4.0, "accel": 4.5, "turn": 1.0, "hp": 620.0,
		"bullet": 0.3, "tracked": false, "standoff": 0.0,
		"seats": [
			{"o": Vector3(0.5, 1.6, 2.3), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.0, 1.6, -1.0), "role": "pass", "pose": "hidden", "face": 0.0}]},
	"radar": {"name": "Command truck", "len": 7.2, "wid": 2.5, "speed": 10.0, "rev": 4.0, "accel": 4.5, "turn": 1.0, "hp": 750.0,
		"bullet": 0.3, "tracked": false, "standoff": 0.0,
		"seats": [
			{"o": Vector3(0.5, 1.6, 2.3), "role": "driver", "pose": "sit", "face": 0.0},
			{"o": Vector3(0.0, 1.6, -1.0), "role": "pass", "pose": "hidden", "face": 0.0}]},
	"tank": {"name": "Tank", "len": 6.6, "wid": 3.3, "speed": 7.5, "rev": 3.5, "accel": 3.5, "turn": 0.85, "hp": 1800.0,
		"bullet": 0.0, "tracked": true, "standoff": 50.0,
		"seats": [
			{"o": Vector3(0.6, 1.0, 1.6), "role": "driver", "pose": "hidden", "face": 0.0},
			{"o": Vector3(0.0, 2.25, -0.2), "role": "gunner", "pose": "hidden", "face": 0.0},
			{"o": Vector3(0.5, 2.35, -0.4), "role": "pass", "pose": "hatch", "face": 0.0, "turret": true},
			# infantry riding on the engine deck, legs over the side
			{"o": Vector3(1.05, 1.95, -1.6), "role": "pass", "pose": "sit", "face": -PI / 2.0, "rider": true},
			{"o": Vector3(-1.05, 1.95, -1.6), "role": "pass", "pose": "sit", "face": PI / 2.0, "rider": true},
			{"o": Vector3(1.05, 1.95, -2.5), "role": "pass", "pose": "sit", "face": -PI / 2.0, "rider": true},
			{"o": Vector3(-1.05, 1.95, -2.5), "role": "pass", "pose": "sit", "face": PI / 2.0, "rider": true}]},
}

const L_VEH = 8

var kind = "jeep"
var heavy = false        # a heavy tank: a tank with thicker armour, a bigger gun, and slower
var flame_fuel = 0.0     # a flame tank: seconds of flame left in the tanks
var flame_cd = 0.0
var spec: Dictionary
var team = 0
var pos = Vector3.ZERO
var yaw = 0.0
var pitch = 0.0
var roll = 0.0
var speed = 0.0
var hp = 400.0
var dead = false
var dead_t = 0.0
var seats: Array = []          # soldier or null per seat
var body: AnimatableBody3D
var turret: Node3D = null
var gun_pivot: Node3D = null
var wheels: Array = []
var turret_yaw = 0.0           # relative to the hull
var gun_pitch = 0.0
var fire_cd = 0.0
var loaded = "ap"        # the round in a tank gun's breech: "ap" or "he"
var ai_ammo = "ap"       # what the AI gunner wants for his present target
var cannon_cd = 0.0
var burst = 0
var burst_cd = 0.5
var aim_point = Vector3.ZERO
var player_inputs = {"thr": 0.0, "steer": 0.0, "fire": false, "aim": Vector3.ZERO}
# AI driving
var mission = null             # {"type": "deliver", "drop": Vector3, "exit": Vector3, "stage": 0, "wait": 0.0}
var path: Array = []
var path_i = 0
var path_t = 0.0
var goal = Vector3.ZERO
var stuck_t = 0.0
var reverse_t = 0.0
var crew_t = 0.0
var smoke_node = null
var engine_t = 0.0
# damage zones
var tracks_broken = false
var tyres = 0               # tyres shot out (wheeled vehicles)
var fix_by = null           # the crewman out fixing a track or a wheel
var hit_t = -99.0           # when it was last hit
var lights_on = false
var why = ""
var stop_t = 0.0
var wake_t = 0.0
var burn_t = 0.0
var lamps: Node3D = null
var sl_lamp: Node3D = null       # a searchlight's beam (see _searchlight)
var sl_spot: SpotLight3D = null
var sl_tgt = null
var sl_scan = 0.0
var sl_len = 90.0
var exh_t = 0.0
var cmd_near_t = 0.0
var squeal_t = 0.0
var mark_d = 0.0
var burning = false
var burn_smoke = 0
var burn_fx = 0.0
var bailed = false
# aircraft
var alt = 0.0                 # height above the ground
var air_vel = Vector3.ZERO
var rotor: Node3D = null
var orbit_a = 0.0
var life_t = -1.0             # gunships called in for a while
var ramp: Node3D = null
var doors: Array = []          # {"n", "open"/"shut" or "slide", "t", "c"}
var shells = 20                # mortar and field-gun rounds
var burst_n = 0                # rounds fired in this little shoot
var fuel = 1.0
var towing = null              # the vehicle we're pulling
var tracer_n = 0
var towed_by = null
var bomb_cd = 0.0
var bridge_laid = false
var fuel_said = false
var smoke_cd = 0.0
var radar_t = 0.0
var gun_heat = 0.0             # mounted machine guns overheat
var belt = 100                 # rounds left on the mounted MG's belt
var belt_t = 0.0               # changing the belt: the gunner's hands are busy
var load_t = 0.0               # a mortar round on its way into the tube
var load_target = null
var atload_t = 0.0             # the anti-tank gun's crew ramming the next round home
var round_mesh: MeshInstance3D = null
var supply_t = 0.0
var cmd = null                 # the commander's move order: drive here and wait

static var mats = {}

const VARIANTS = {
	"oldtank": {"base": "tank", "spec": {"name": "Old tank", "hp": 1350.0, "speed": 6.0, "accel": 2.8, "turn": 0.75}},
	"gunbus": {"base": "armoredcar", "spec": {"name": "Gun truck", "hp": 760.0, "speed": 13.0, "accel": 5.0, "bullet": 0.12}},
	"techaa": {"base": "technical", "spec": {"name": "Twin-gun technical", "hp": 500.0, "rof_k": 0.55}},
}

static func make(kind_: String, team_: int, p: Vector3, yaw_: float) -> Vehicle:
	var v = Vehicle.new()
	if kind_ == "heavytank":
		v.heavy = true
		v.kind = "tank"
		var hs = SPECS["tank"].duplicate(true)
		hs["name"] = "Heavy tank"
		hs["hp"] = 3400.0
		hs["speed"] = 5.2
		hs["rev"] = 2.4
		hs["accel"] = 2.4
		hs["turn"] = 0.6
		hs["len"] = 7.6
		hs["wid"] = 3.8
		for st in hs["seats"]:
			st["o"] = st["o"] * 1.16
		v.spec = hs
	elif kind_ == "flametank":
		# a tank with a flame projector in place of the gun: 26 m of burning fuel, a minute of it in the tanks,
		# and a machine gun for anything further off. It has to get close, and it's built to.
		v.kind = "tank"
		var fs = SPECS["tank"].duplicate(true)
		fs["name"] = "Flame tank"
		fs["hp"] = 2000.0
		fs["speed"] = 6.6
		fs["standoff"] = 16.0
		v.spec = fs
		v.set_meta("flame", true)
		v.flame_fuel = 60.0
	elif kind_ == "plough":
		v.kind = "tank"
		var ps = SPECS["tank"].duplicate(true)
		ps["name"] = "Mine plough tank"
		ps["hp"] = 2100.0
		ps["speed"] = 6.0
		v.spec = ps
		v.set_meta("plough", true)
	elif VARIANTS.has(kind_):
		# the militia's own vehicles: a base type that drives and fights the same way, with its own look
		var vd: Dictionary = VARIANTS[kind_]
		v.kind = vd["base"]
		var vs = SPECS[vd["base"]].duplicate(true)
		vs.merge(vd["spec"], true)
		v.spec = vs
		v.set_meta("variant", kind_)
	else:
		v.kind = kind_
		v.spec = SPECS[kind_]
	v.team = team_
	v.pos = p
	v.yaw = yaw_
	v.hp = v.spec["hp"]
	G.main.add_child(v)
	v._build()
	G.vehicles.append(v)
	if v.spec.get("plane", false):
		v.alt = 75.0
		v.pos.y = v._ground(p.x, p.z) + v.alt
		v.set_meta("dir", Vector3(sin(yaw_), 0, cos(yaw_)))
		v.set_meta("spd", v.spec["speed"])
		v.global_transform = Transform3D(Basis(Vector3.UP, yaw_), v.pos)
		v.body.global_transform = v.global_transform
	elif v.spec.get("air", false):
		v.alt = 35.0
		v.pos.y = v._ground(p.x, p.z) + v.alt
		v.global_transform = Transform3D(Basis(Vector3.UP, yaw_), v.pos)
		v.body.global_transform = v.global_transform
	else:
		v._place(0.0)
	if v.has_meta("plough"):
		VehExt.plough_blade(v)
	if v.has_meta("flame"):
		VehExt.flame_kit(v)
	return v

static func _m(key: String, c: Color) -> StandardMaterial3D:
	if not mats.has(key):
		var m = StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.85
		mats[key] = m
	return mats[key]

func _box(parent: Node3D, size: Vector3, at: Vector3, c: Color, collide: bool = false) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _m(c.to_html(), c)
	mi.position = at
	parent.add_child(mi)
	if collide:
		var cs = CollisionShape3D.new()
		var bs = BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = at
		body.add_child(cs)
	return mi

func _wheel(at: Vector3, r: float, w: float) -> void:
	var mi = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = w
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = _m("tyre", Color(0.08, 0.08, 0.08))
	mi.rotation.z = PI / 2.0
	var hub = Node3D.new()
	hub.position = at
	hub.add_child(mi)
	add_child(hub)
	wheels.append(hub)

func _build() -> void:
	body = AnimatableBody3D.new()
	body.collision_layer = L_VEH
	body.collision_mask = 0
	body.sync_to_physics = false
	body.set_meta("vehicle", self)
	G.main.add_child(body)
	VModel.build(self)
	_lod_scan()
	for s in spec["seats"]:
		seats.append(null)

func seat_xform(i: int) -> Transform3D:
	var sd = spec["seats"][i]
	var xf = global_transform
	if sd.get("turret", false) and turret != null:
		# turn with the gun, around the turret's pivot
		var tp: Vector3 = turret.position
		xf = global_transform * Transform3D(Basis(), tp) * Transform3D(Basis(Vector3.UP, turret_yaw), Vector3.ZERO) * Transform3D(Basis(), -tp)
	return Transform3D(xf.basis * Basis(Vector3.UP, sd["face"]), xf * sd["o"])

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

# A vehicle is well over a hundred separate pieces (rivets, handles, lamps, tools, track links...), every
# one a draw, and every one drawn again for the shadows. The small ones never cast a shadow (nobody can
# see a door handle's), and a long way from the view they aren't drawn at all.
var lod_small: Array = []
var lod_hidden: Array = []
var lod_t = 0.0

func _lod_scan() -> void:
	lod_small = []
	var stack: Array = [self]
	while not stack.is_empty():
		var nd = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and nd.mesh != null:
			var sz: Vector3 = nd.get_aabb().size * nd.scale.abs()
			var big = maxf(sz.x, maxf(sz.y, sz.z))
			if big < 0.7:
				nd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if big < 0.42 and nd.get_child_count() == 0:
				lod_small.append(nd)

func _lod_tick(dt: float) -> void:
	lod_t -= dt
	if lod_t > 0.0 or lod_small.is_empty():
		return
	lod_t = 0.5 + randf() * 0.2
	var cam = get_viewport().get_camera_3d()
	if cam == null:
		return
	var far = cam.global_position.distance_to(global_position) > float(G.settings["lod_dist"]) * 1.5
	if far and lod_hidden.is_empty():
		for m in lod_small:
			if is_instance_valid(m) and m.visible:
				m.visible = false
				lod_hidden.append(m)
	elif not far and not lod_hidden.is_empty():
		for m in lod_hidden:
			if is_instance_valid(m):
				m.visible = true
		lod_hidden = []

func driver():
	return seats[0]

# a supply lorry of the fleet has a closed cab: its driver isn't a separate target (he can't be seen or
# shot out of it, and he never climbs down), so the lorry is only ever stopped by wrecking the lorry
func sealed(i: int) -> bool:
	return i == 0 and has_meta("fleet")

func gunner():
	for i in range(seats.size()):
		if spec["seats"][i]["role"] == "gunner":
			return seats[i]
	return null

func _gun_far_behind() -> bool:
	if Obj.points.is_empty():
		return false
	# (an empty lorry or the command truck left at the back with nothing to do: a rifleman who climbed in
	# to drive it sat there for the rest of the battle. Two of the attackers' twelve men, at the third
	# flag in the valley)
	if kind in ["truck", "radar"] and mission == null and cmd == null and not has_meta("fleet") and G.mode in ["assault", "breakthrough"] and team == 0:
		var f0 = Obj.front(0)
		var riders = 0
		for i in range(1, seats.size()):
			if seats[i] != null:
				riders += 1
		return f0 >= 0 and riders == 0 and G.dist2d(pos, Obj.points[f0]["p"]) > 150.0
	if not spec.get("static", false) or kind == "aagun":
		return false
	if not (G.mode in ["assault", "breakthrough"] and team == 0):
		return false
	var f = Obj.front(0)
	if f < 0:
		return false
	return G.dist2d(pos, Obj.points[f]["p"]) > (230.0 if kind == "mortar" else (150.0 if kind == "atgun" else 115.0))

func gunner_seat() -> int:
	for i in range(seats.size()):
		if spec["seats"][i]["role"] == "gunner":
			return i
	return -1

func free_seat(prefer: String = "") -> int:
	if prefer != "":
		for i in range(seats.size()):
			if seats[i] == null and spec["seats"][i]["role"] == prefer:
				return i
	for i in range(seats.size()):
		if seats[i] == null:
			return i
	return -1

func capacity() -> int:
	return seats.size()

func has_gun() -> bool:
	return gun_pivot != null

func center() -> Vector3:
	return pos + Vector3(0, 1.0, 0)

# ---------------------------------------------------------------- placement on the ground
func _ground(x: float, z: float) -> float:
	if spec.get("boat", false):
		return maxf(G.world.ground_y(x, z), G.world.water_level(x, z) - 0.35)
	return G.world.drive_y(x, z)

# (for the watchdog: the last thing it ran up against - what it is, and whether the driving map knew)
func _note_push(col, o) -> void:
	if G.sim_time - float(get_meta("push_t", -9.0)) < 0.5:
		return
	set_meta("push_t", G.sim_time)
	var t = ""
	if col != null:
		var sz: Vector3 = col.hi - col.lo
		var on_map = G.world.vastar.is_point_solid(G.world.vnav_cell((col.lo.x + col.hi.x) * 0.5, (col.lo.z + col.hi.z) * 0.5))
		var kinds = []
		for m in ["board", "stairbar", "fort", "vault", "tree", "wreck", "site", "sandbag", "wire"]:
			if col.has_meta(m):
				kinds.append(m)
		t = "%s %.1fx%.1fx%.1f m tall %.2f (prop %d%s%s), on the driving map %s" % ["block" if kinds.is_empty() else "/".join(kinds), sz.x, sz.y, sz.z, col.hi.y - col.gy, col.prop, ", destructible" if col.dest else "", ", no_move" if col.no_move else "", str(on_map)]
	elif o != null:
		t = "vehicle %s%s, speed %.1f, why %s" % [o.kind, " (wreck)" if o.dead else "", o.speed, str(o.why)]
	set_meta("push_what", "%.0f s ago: %s" % [0.0, t])
	set_meta("push_when", G.sim_time)

func _place(dt: float) -> void:
	var f = forward()
	var l = Vector3(cos(yaw), 0, -sin(yaw))
	var hl = spec["len"] * 0.42
	var hw = spec["wid"] * 0.42
	var hf = _ground(pos.x + f.x * hl, pos.z + f.z * hl)
	var hb = _ground(pos.x - f.x * hl, pos.z - f.z * hl)
	var hL = _ground(pos.x + l.x * hw, pos.z + l.z * hw)
	var hR = _ground(pos.x - l.x * hw, pos.z - l.z * hw)
	var tp = -atan2(hf - hb, hl * 2.0)
	var tr = atan2(hL - hR, hw * 2.0)
	var k = 1.0 if dt <= 0.0 else minf(1.0, dt * 8.0)
	pitch = lerpf(pitch, tp, k)
	roll = lerpf(roll, tr, k)
	pos.y = maxf((hf + hb + hL + hR) * 0.25, _ground(pos.x, pos.z) - 0.1)
	if dt > 0.0:
		_suspension(dt)
	global_transform = Transform3D(Basis.from_euler(Vector3(pitch + sus_p, yaw, roll + sus_r)), pos)
	body.global_transform = global_transform

# the hull rocks on its springs: squats as it pulls away, dips its nose when it brakes, leans out on a
# turn, bounces over rough ground, and rocks back when the main gun fires
var sus_p = 0.0
var sus_pv = 0.0
var sus_r = 0.0
var sus_rv = 0.0
var sus_speed = 0.0
var sus_yaw = 0.0

func kick(p: float, r: float = 0.0) -> void:
	sus_pv += p
	sus_rv += r

func _suspension(dt: float) -> void:
	if spec.get("static", false) or spec.get("air", false) or spec.get("boat", false):
		return
	var tracked: bool = spec["tracked"]
	var soft = 0.55 if tracked else 1.0
	var acc = (speed - sus_speed) / dt
	sus_speed = speed
	var yr = G.wrap_a(yaw - sus_yaw) / dt
	sus_yaw = yaw
	# too fast across a steep slope, or flung round a tight turn: over it goes
	if not tracked and absf(speed) > 4.0 and can_flip() and G.started:
		var lean = absf(roll)
		var lat = absf(yr * speed)
		var light = kind in ["jeep", "motorbike", "technical"]
		var limit = 0.6 if light else 0.7
		var lat_lim = 24.0 if light else 30.0
		if lean > limit and randf() < dt * (lean - limit) * 6.0:
			G.bal_add("flip_slope")
			flip_over(signf(roll), randf() < 0.25, "")
			return
		if lat > lat_lim and randf() < dt * (lat - lat_lim) * 0.15:
			G.bal_add("flip_turn")
			flip_over(-signf(yr), randf() < 0.25, "")
			return
	var tgt_p = clampf(-acc * 0.014 * soft, -0.07, 0.07)
	var tgt_r = clampf(-yr * speed * 0.012 * soft, -0.06, 0.06)
	# rough ground off the road: little kicks, more the faster it goes
	if absf(speed) > 1.5 and randf() < dt * absf(speed) * 0.5 and not G.world.on_road(pos.x, pos.z):
		sus_pv += randf_range(-0.25, 0.25) * soft
		sus_rv += randf_range(-0.2, 0.2) * soft
	var stiff = 55.0 if tracked else 38.0
	var damp = 7.5 if tracked else 5.0
	sus_pv += ((tgt_p - sus_p) * stiff - sus_pv * damp) * dt
	sus_rv += ((tgt_r - sus_r) * stiff - sus_rv * damp) * dt
	sus_p = clampf(sus_p + sus_pv * dt, -0.12, 0.12)
	sus_r = clampf(sus_r + sus_rv * dt, -0.1, 0.1)

# ---------------------------------------------------------------- per physics tick
var step_n = 0                # (for the watchdog: steps taken, to tell a vehicle that isn't being stepped at all)

func step(dt: float) -> void:
	step_n += 1
	_lod_tick(dt)
	if not doors.is_empty():
		_doors_tick(dt)
	gun_heat = maxf(0.0, gun_heat - 0.12 * dt)
	if atload_t > 0.0:
		atload_t = maxf(0.0, atload_t - dt)
		if round_mesh != null and (atload_t <= 0.0 or gunner() == null):
			round_mesh.visible = false
		if gunner() == null:
			atload_t = 0.0
	if belt_t > 0.0:
		belt_t -= dt
		if belt_t <= 0.0:
			belt_t = 0.0
			belt = 100
	# a loading drill with nobody left on the gun stops where it is
	if load_t > 0.0 and gunner() == null:
		load_t = 0.0
		load_target = null
		if round_mesh != null:
			round_mesh.visible = false
	if kind == "radar" and not dead:
		VehExt.radar_tick(self, dt)
	if kind == "jammer" and not dead:
		VehExt.jammer_tick(self, dt)
	# mortars and field guns restock from nearby ammo crates, FOBs and supply dumps
	if (kind == "mortar" or kind == "artillery") and shells < 20:
		supply_t += dt
		if supply_t > 8.0:
			supply_t = 0.0
			for a in G.world.ammo_points:
				if (a["team"] == team or a["team"] < 0) and G.dist2d(a["p"], pos) < 40.0:
					shells = mini(20, shells + 4)
					break
	if dead:
		dead_t += dt
		speed = move_toward(speed, 0.0, 10.0 * dt)
		# (whatever it was towing is let go: the towed one only moves when its tower does, and a wrecked
		# tower never got round to unhitching it, so it sat frozen where it stopped until the wreck went)
		if towing != null:
			if is_instance_valid(towing):
				towing.towed_by = null
			towing = null
			VehExt._tow_bar(self, false)
		_flip_tick(dt)
		# wrecks stay where they died, smouldering, for a few minutes; ones blocking a road or a spawn
		# (or one too many on the map) get towed away sooner
		if not spec.get("plane", false):
			if not has_meta("wreck_life"):
				var blocking = G.world.near_road(pos.x, pos.z, 3.5)
				for t in range(G.team_count()):
					if G.dist2d(G.world.rally_point(t), pos) < 30.0:
						blocking = true
				set_meta("wreck_life", 25.0 if blocking else randf_range(150.0, 200.0))
			var life: float = get_meta("wreck_life")
			if life > 25.0 and dead_t > 25.0 and int(dead_t * 2.0) % 10 == 0:
				var wrecks = G.vehicles.filter(func(o): return o.dead and not o.spec.get("plane", false))
				if wrecks.size() > 8:
					wrecks.sort_custom(func(a, b): return a.dead_t > b.dead_t)
					if wrecks[0] == self:
						set_meta("wreck_life", dead_t)
						life = dead_t
			# the fire dies down after the first minute or so, the smoke goes on
			if dead_t < minf(life, 70.0) and int(dead_t * 60.0) % 9 == 0 and visible:
				G.fx.flame_puff(center() + Vector3(randf_range(-0.7, 0.7), 0.6, randf_range(-0.7, 0.7)), Vector3(0, 2.5, 0), 0.9)
			if dead_t > life - 5.0:
				position.y -= dt * 0.6
			if dead_t > life:
				remove()
				return
		if spec.get("plane", false):
			VehExt.plane_step(self, dt)
		return
	if burning:
		_burn_tick(dt)
		if dead:
			return
	if spec.get("air", false):
		_air_step(dt)
		return
	if towed_by != null and is_instance_valid(towed_by) and not towed_by.dead:
		_crew_tick(dt)
		return
	towed_by = null
	if spec.get("static", false):
		_weapons(dt)
		_crew_tick(dt)
		return
	var thr = 0.0
	var steer = 0.0
	var d = driver()
	if d != null and is_instance_valid(d) and d.state == "riding":
		if d.is_player:
			thr = player_inputs["thr"]
			steer = player_inputs["steer"]
		else:
			# the AI driver thinks every other tick (twice the time step when it does): a big saving with
			# a lot of vehicles about, and nobody can tell
			if G.builder:
				_drive_cache = [0.0, 0.0]
			else:
				# (on alternate calls, kept by the vehicle itself, and never left more than a quarter of a
				# second: it used to go by the parity of the physics frame, and a stuck jeep's driver was
				# found not to have thought at all for its last eight seconds, sitting at no throttle)
				_drive_flip = not _drive_flip
				if _drive_cache.is_empty() or _drive_flip or G.sim_time - _drive_t > 0.25:
					_drive_t = G.sim_time
					drive_n += 1
					_drive_cache = _ai_drive(dt * (1.0 if _drive_cache.is_empty() else 2.0))
			thr = _drive_cache[0]
			steer = _drive_cache[1]
	_trail_tick()
	# (for the watchdog: where it has been the last few seconds - x, heading, z - and what it was told)
	if G.sim_time - float(get_meta("wtrail_t", -9.0)) >= 1.0:
		set_meta("wtrail_t", G.sim_time)
		var wt: Array = get_meta("wtrail", [])
		# (zr: the line in _ai_drive that last stopped it, for a stuck report that shows "drive" at no throttle)
		var dd = driver()
		var dtag = "" if dd != null and is_instance_valid(dd) and dd.state == "riding" else ("/nodriver" if dd == null or not is_instance_valid(dd) else "/drv:" + str(dd.state))
		wt.append([Vector3(pos.x, rad_to_deg(wrapf(yaw, -PI, PI)), pos.z), (why if zr == 0 else "%s@%d" % [why, zr]) + "#%d%s" % [drive_n, dtag], thr, steer, speed])
		zr = 0
		drive_n = 0
		# (held at a standstill while it means to drive: what the driver saw, for the watchdog)
		if why == "drive" and thr == 0.0 and absf(speed) < 0.3 and StuckLog.dump:
			set_meta("held_dbg", "%.0f s: block %.1f q_wait %.1f | %s" % [G.sim_time, arc_block, float(get_meta("q_wait", 0.0)), str(get_meta("arc_dbg", "")).substr(0, 600)])
		if wt.size() > 8:
			wt.pop_front()
		set_meta("wtrail", wt)
	thr = VehExt.fuel_tick(self, dt, thr)
	if tracks_broken:
		thr = 0.0
		steer *= 0.3 if spec["tracked"] else 1.0
	elif tyres > 0:
		thr *= maxf(0.25, 1.0 - 0.25 * tyres)
	var top = spec["speed"] if thr >= 0.0 else spec["rev"]
	var target = thr * top
	if thr == 0.0:
		speed = move_toward(speed, 0.0, (12.0 if brake_hard else 6.0) * dt)
	elif signf(target) != signf(speed) and absf(speed) > 0.3:
		speed = move_toward(speed, 0.0, 12.0 * dt)
	elif absf(speed) > absf(target) + 0.5:
		# easing off for something ahead: that's the brake, not just lifting off (it used to take as long
		# to slow down as to speed up, and ran into the back of whatever it was slowing for)
		speed = move_toward(speed, target, maxf(spec["accel"], 5.5) * dt)
	else:
		speed = move_toward(speed, target, spec["accel"] * dt)
	var turn_k = 1.0 if spec["tracked"] or kind == "atgun" else clampf(absf(speed) / 4.0, 0.0, 1.0)
	var dir_k = -1.0 if speed < -0.1 else 1.0
	yaw += steer * spec["turn"] * turn_k * dir_k * dt
	var f = forward()
	var np = pos + f * speed * dt
	# walls, crates and other vehicles
	var bumped = false
	var r_ = spec["wid"] * 0.5
	var n = int(ceil(spec["len"] / spec["wid"]))
	for k in range(n + 1):
		var off = (float(k) / float(n) - 0.5) * (spec["len"] - spec["wid"])
		var c = np + f * off
		var res = G.world.push_out_circle(c, r_)
		if res[1] != null:
			var col = res[1]
			# tanks flatten crates and flimsy walls; anything fast smashes crates
			# hedges and bushes: anything with wheels or tracks pushes straight through and flattens them
			var hedge = col.prop == 2 and not col.has_meta("tree") and not spec.get("boat", false)
			if col.dest and (spec["tracked"] or hedge or _drives_through(col) or (col.prop == 1 and absf(speed) > 3.0 and not col.has_meta("tree"))):
				if col.has_meta("tree"):
					col.set_meta("fall", f * signf(speed if speed != 0.0 else 1.0))
				G.world.destroy_col(col)
				if hedge:
					G.fx.dust_cloud(c, 1.0)
				speed *= 0.85
				continue
			np += res[0] - c
			bumped = true
			_note_push(col, null)
	# other vehicles: each is a capsule along its length; overlapping capsules push apart
	var ra = spec["wid"] * 0.5
	var ha = maxf(0.0, spec["len"] * 0.5 - ra)
	var gh = ghosting()
	for o in G.vehicles:
		if o == self or (o.spec.get("air", false) and o.alt > 3.0) or spec.get("air", false):
			continue
		if absf(o.pos.x - np.x) > 14.0 or absf(o.pos.z - np.z) > 14.0:
			continue
		if (gh or o.ghosting()) and o.team == team and not o.dead:
			continue
		var rb = o.spec["wid"] * 0.5
		var hb = maxf(0.0, o.spec["len"] * 0.5 - rb)
		var fo = o.forward()
		var cl = _seg_closest(np - f * ha, np + f * ha, o.pos - fo * hb, o.pos + fo * hb)
		var dv = G.flat(cl[0] - cl[1])
		var dl = dv.length()
		var md = ra + rb + 0.15
		if dl < md:
			var nrm = dv / dl if dl > 0.01 else G.flat(np - o.pos).normalized()
			if nrm.length_squared() < 0.01:
				nrm = Vector3(1, 0, 0)
			# the one that's moving does the giving way; a parked or wrecked one stays put
			np += nrm * (md - dl)
			bumped = true
			_note_push(null, o)
	if bumped and absf(speed) > 3.0:
		speed *= 0.4
		G.audio.hit_tick(false)
	elif bumped:
		speed *= 0.8
	if not G.world.water.is_empty():
		var wet = G.world.in_water(np.x + f.x * spec["len"] * 0.4 * signf(speed if speed != 0.0 else 1.0), np.z + f.z * spec["len"] * 0.4 * signf(speed if speed != 0.0 else 1.0))
		if spec.get("boat", false):
			var nose = np + f * spec["len"] * 0.4 * signf(speed if speed != 0.0 else 1.0)
			if not wet and not G.world.open_sea(nose.x, nose.z) and G.world.ground_y(np.x, np.z) > G.world.water_level(np.x, np.z) - 0.2:
				np = pos       # run aground
				speed = 0.0
		elif wet:
			np = pos
			speed = 0.0
		if not spec.get("boat", false) and G.world.in_water(pos.x, pos.z):
			# went into the river (a bridge came down under it)
			destroy(null)
			return
	var b = G.world.bounds
	if mission == null:
		np.x = clampf(np.x, b.position.x + 3.0, b.end.x - 3.0)
		np.z = clampf(np.z, b.position.y + 3.0, b.end.y - 3.0)
	pos = np
	# boats leave a white wake behind them
	if spec.get("boat", false) and absf(speed) > 1.2:
		wake_t -= dt
		if wake_t <= 0.0:
			wake_t = 0.12
			var stern = pos - forward() * spec["len"] * 0.45 * signf(speed)
			var wl = G.world.water_level(stern.x, stern.z)
			G.fx.wake(Vector3(stern.x, wl, stern.z), -forward() * signf(speed), spec["wid"] * 0.45 * clampf(absf(speed) / 5.0, 0.5, 1.2))
			if randf() < 0.3:
				var bow = pos + forward() * spec["len"] * 0.45
				G.fx.splash(Vector3(bow.x, wl, bow.z), 0.3)
	_place(dt)
	if not spec.get("boat", false):
		VehExt.ground_tick(self, dt, thr)
	if towing != null or has_meta("tow_target") or has_meta("tow_bar"):
		VehExt.tow_tick(self, dt)
	_hit_people(f)
	for w in wheels:
		w.rotation.x += speed * dt / 0.45
	_weapons(dt)
	_crew_tick(dt)
	engine_t -= dt
	if engine_t <= 0.0 and driver() != null:
		engine_t = 0.35
		G.audio.engine(pos, absf(speed) / spec["speed"], spec["tracked"])
	if spec["tracked"] and absf(steer) > 0.55 and absf(speed) > 0.8:
		squeal_t -= dt
		if squeal_t <= 0.0:
			squeal_t = randf_range(1.2, 2.4)
			G.audio.squeal(pos)

func _hit_people(f: Vector3) -> void:
	var l = Vector3(cos(yaw), 0, -sin(yaw))
	var hl = spec["len"] * 0.5 + 0.25
	var hw = spec["wid"] * 0.5 + 0.25
	for s in G.soldiers:
		if s.vehicle == self or s.state == "riding":
			continue
		var p: Vector3 = s.pos if s.state == "alive" or s.state == "getup" else s.parts[0].global_position
		var rel = G.flat(p - pos)
		var a = rel.dot(f)
		var bb = rel.dot(l)
		if absf(a) > hl or absf(bb) > hw or absf(p.y - pos.y) > 2.0:
			continue
		if s.team == team and s.state == "alive":
			# our own people get bundled out of the way, never run down
			var side0 = l * (1.0 if bb >= 0.0 else -1.0)
			s.pos += side0 * (hw - absf(bb)) * 0.8
			s.pos = G.world.push_out_circle(s.pos, 0.33)[0]
			continue
		if (s.state == "alive" or s.state == "getup") and absf(speed) > 2.5 and s.team != team:
			# run over
			var dmg = speed * speed * 0.7
			var drv = driver()
			s.fall(2.0)
			s.push(1, f * speed * 0.9 * signf(speed) + Vector3(0, 2.5, 0), 0.6)
			Combat.hit_soldier(s, 1, s.chest(), f * signf(speed), dmg, drv if (drv != null and is_instance_valid(drv)) else null, 2.0)
		elif s.state == "alive":
			# shove aside
			var side = l * (1.0 if bb >= 0.0 else -1.0)
			s.pos += side * (hw - absf(bb)) * 0.5
			s.pos = G.world.push_out_circle(s.pos, 0.33)[0]

# ---------------------------------------------------------------- weapons
func _gun_dir() -> Vector3:
	if gun_pivot == null:
		return forward()
	return gun_pivot.global_transform.basis.z.normalized()

func muzzle() -> Vector3:
	if gun_pivot == null:
		return center()
	return gun_pivot.global_transform * Vector3(0, 0.02, {"jeep": 1.45, "nest": 1.3, "mortar": 1.15, "searchlight": 0.42, "halftrack": 1.35, "motorbike": 0.65, "armoredcar": 1.7, "artillery": 3.4, "gunship": 0.95, "atgun": 2.7, "technical": 1.45}.get(kind, 3.7))

func _weapons(dt: float) -> void:
	if G.builder:
		return
	fire_cd -= dt
	cannon_cd -= dt
	if turret == null:
		return
	var g = gunner()
	var controller = g
	var drv = driver()
	if g == null and drv != null and is_instance_valid(drv) and drv.is_player and kind in ["tank", "gunship", "armoredcar"]:
		controller = drv          # a lone player in a tank works the gun too
	if kind == "searchlight":
		_searchlight(controller if controller != null and is_instance_valid(controller) and controller.state == "riding" else null, dt)
		return
	if controller == null or not is_instance_valid(controller) or controller.state != "riding":
		return
	var want = null
	var shoot = false
	var use_cannon = false
	if controller.is_player:
		want = player_inputs["aim"]
		shoot = player_inputs["fire"]
		use_cannon = (kind == "tank" and not Input.is_key_pressed(KEY_SHIFT)) or kind == "armoredcar"
	else:
		var t = _ai_gun_target(controller)
		if t != null:
			want = t[0]
			use_cannon = t[1]
			shoot = true
			# (a new target for the cannon: the commander calls it, the gunner answers)
			if use_cannon and kind in Speech.TANKS:
				var lt = get_meta("crew_tgt", Vector3(1e9, 0, 0))
				if (want as Vector3).distance_to(lt) > 12.0:
					set_meta("crew_tgt", want)
					G.audio.speech.crew(self, "K|tank" if ai_ammo == "ap" else "K|inf", "K|ident" if ai_ammo == "ap" else "")
	if kind == "mortar" and load_t > 0.0:
		_mortar_load(controller, dt)
		return
	if kind == "mortar" or kind == "artillery":
		_mortar(controller, dt, want, shoot)
		return
	if kind == "atgun":
		_atgun(controller, dt, want, shoot)
		return
	# a flame tank: the projector for anything within 26 m while there's fuel, the machine gun beyond
	var flamer = has_meta("flame")
	if flamer and want != null:
		if controller.is_player:
			use_cannon = flame_fuel > 0.0 and not Input.is_key_pressed(KEY_SHIFT)
		else:
			use_cannon = flame_fuel > 0.0 and (want as Vector3).distance_to(muzzle()) < 26.0
	if want == null:
		# no target: watch where the enemy was last seen, or sweep the front
		var look = 0.0
		if not controller.is_player and controller.has_threat and G.sim_time - controller.seen_t < 30.0:
			var lt = global_transform.affine_inverse() * controller.threat
			look = atan2(lt.x, lt.z)
		elif not spec.get("air", false):
			look = sin(G.sim_time * 0.35 + float(get_instance_id() % 97)) * (0.9 if kind in ["jeep", "halftrack", "nest", "motorbike"] else 0.5)
		turret_yaw = turret_yaw + clampf(wrapf(look - turret_yaw, -PI, PI), -0.9 * dt, 0.9 * dt)
		gun_pitch = lerpf(gun_pitch, 0.0, dt)
		_apply_turret()
		return
	aim_point = want
	# rotate the turret toward the target at a limited speed
	var local = global_transform.affine_inverse() * want
	var ty = atan2(local.x, local.z) - turret.position.x * 0.0
	var rate = 1.1 if kind == "tank" else 3.5
	turret_yaw = turret_yaw + clampf(wrapf(ty - turret_yaw, -PI, PI), -rate * dt, rate * dt)
	var piv = gun_pivot.global_position
	var flat_d = G.dist2d(want, piv)
	var tp = atan2(want.y - piv.y, flat_d) - pitch * cos(turret_yaw)
	var pmax = 1.45 if kind == "aagun" else (0.9 if kind == "bomber" else 0.4)
	var pmin = -0.15 if kind in ["tank", "jeep", "technical"] else -0.35     # mounted guns can't point down into their own car
	gun_pitch = clampf(gun_pitch + clampf(tp - gun_pitch, -1.5 * dt, 1.5 * dt), pmin, pmax)
	_apply_turret()
	var err = absf(wrapf(ty - turret_yaw, -PI, PI))
	# (how far off the barrel may still be when an AI gunner fires: a fixed 0.08 rad - 4.6 degrees - was
	# 9 m wide of the man at 120 m, so the nests and jeeps fired while the turret was still swinging on to
	# him, and on the valley map 243 rounds at 60-250 m hit nothing. Now about a man's width at the range
	# for the machine gun, a few metres for a shell (it bursts); close in it stays as it was)
	var tol = 0.08
	if not controller.is_player:
		tol = clampf((4.0 if use_cannon else 1.2) / maxf(flat_d, 1.0), 0.012, 0.08)
		if absf(tp - gun_pitch) > tol * 1.5 and gun_pitch > pmin + 0.01 and gun_pitch < pmax - 0.01:
			return
	if not shoot or err > tol:
		return
	var dir = (want - muzzle()).normalized()
	if not controller.is_player:
		# (along where the barrel really points, and along where it's meant to: the turret can still be a
		# couple of degrees off when it fires, and a shell aimed past our men at 140 m went into one of them
		# standing a metre and a half off the line at 39 m)
		if AI.friendly_in_line(controller, muzzle(), _gun_dir(), muzzle().distance_to(want), ((6.5 if kind == "armoredcar" else (15.0 if heavy else 11.5)) if use_cannon else -1.0)) != null:
			return
		if AI.friendly_in_line(controller, muzzle(), dir, muzzle().distance_to(want), ((6.5 if kind == "armoredcar" else (15.0 if heavy else 11.5)) if use_cannon else -1.0)) != null:
			return
	if use_cannon and flamer:
		flame_cd -= dt
		if flame_cd <= 0.0:
			flame_cd = 0.06
			var fd = _gun_dir()
			# (not with one of our own in the fan)
			if not controller.is_player:
				for o in G.soldiers:
					if o.team == team and o.state != "dead" and not o.hidden_in_vehicle:
						var vv = o.chest() - muzzle()
						var tt = vv.dot(fd)
						if tt > 0.0 and tt < 28.0 and (vv - fd * tt).length() < 1.4 + tt * 0.14:
							return
			Combat.flame(controller, muzzle(), fd, 26.0, 1.6)
			flame_fuel -= 0.06
			if flame_fuel <= 0.0 and controller.is_player:
				G.ui.message("The flame tanks are empty: the machine gun only now")
	elif use_cannon and kind == "armoredcar":
		if cannon_cd <= 0.0:
			cannon_cd = 0.45
			Combat.launch_shell(self, controller, muzzle(), Combat.spread_dir(_gun_dir(), 0.008), 0.5, 140.0, 110.0)
			G.fx.muzzle(muzzle(), false)
			G.audio.shot(muzzle(), G.WEAPONS["atrifle"])
	elif use_cannon:
		# Armour-piercing for armour, high explosive for men, guns and houses. The loader puts in the next round
		# for what they were last firing at; a round of the wrong kind in the breech when the target changes is
		# taken out and the other put in, which costs 2.2 s.
		var want_ammo = "he"
		if kind == "tank":
			if controller.is_player:
				var ah = G.ray(muzzle(), muzzle() + _gun_dir() * 200.0, L_VEH | G.L_WORLD, [body.get_rid()])
				want_ammo = "ap" if not ah.is_empty() and ah.collider.has_meta("vehicle") and not ah.collider.get_meta("vehicle").spec.get("static", false) else "he"
			else:
				want_ammo = ai_ammo
		# (and for 6 s after a swap they fire what's in the breech rather than swap back: in the tank test, with
		# targets coming and going, a third of all the reloading was swapping rounds)
		if kind == "tank" and cannon_cd <= 0.0 and want_ammo != loaded and G.sim_time - float(get_meta("swap_t", -99.0)) > 6.0:
			set_meta("swap_t", G.sim_time)
			cannon_cd = 2.2
			loaded = want_ammo
			Tactics.events["ammo_swap"] = int(Tactics.events.get("ammo_swap", 0)) + 1
			if controller.is_player:
				G.ui.message("Loading %s" % ("armour-piercing" if want_ammo == "ap" else "high explosive"))
			elif randf() < 0.5:
				G.fx.callout(controller, G.pick(["Load AP!", "Armour-piercing, up!", "AP! Tank!"]) if want_ammo == "ap" else G.pick(["Load HE!", "High explosive!", "HE, infantry!"]))
			if not controller.is_player and kind in Speech.TANKS:
				G.audio.speech.crew(self, "K|ap" if want_ammo == "ap" else "K|he", "K|up")
			return
		if cannon_cd <= 0.0:
			cannon_cd = 5.5 if heavy else 4.5
			if not controller.is_player and kind in Speech.TANKS:
				if randf() < 0.5:
					G.audio.speech.crew(self, "K|fire", "K|otw")
				else:
					G.audio.speech.crew(self, "", "K|otw")
			var rnd = loaded if kind == "tank" else ""
			if rnd != "":
				Tactics.events[rnd + "_shot"] = int(Tactics.events.get(rnd + "_shot", 0)) + 1
			if heavy:
				Combat.launch_shell(self, controller, muzzle(), _gun_dir(), 2.0, 1050.0, 160.0, rnd)
			else:
				Combat.launch_shell(self, controller, muzzle(), _gun_dir(), 1.5, 650.0, 140.0, rnd)
			G.fx.muzzle(muzzle(), true)
			# the whole hull rocks back on its springs with the shot
			var lg = global_transform.basis.inverse() * _gun_dir()
			kick(lg.z * 0.9, -lg.x * 0.6)
			G.audio.boom(muzzle())
			Combat.shake = maxf(Combat.shake, 0.3 if controller.is_player else 0.0)
			# shoot and scoot: after a shot at armour an AI tank backs off a few metres out of the
			# spot it gave away, then comes forward again
			if not controller.is_player and spec["tracked"] and _armour_near(110.0) != null and driver() != null and not driver().is_player and cmd == null:
				set_meta("scoot_until", G.sim_time + 2.6)
	else:
		if not controller.is_player:
			if burst <= 0:
				burst_cd -= dt
				if burst_cd <= 0.0:
					burst = randi_range(6, 16)
					burst_cd = randf_range(0.6, 1.4)
					# Far off, at a man lying down or behind cover, long bursts were belts thrown away: on the
					# valley map Bravo's nests and jeeps fired 243 rounds in 90 s, nearly all at 100-150 m, and
					# hit nothing. Past 80 m at such a man: a short burst now and then, enough to keep his head
					# down; past 150 m (the gun reaches, but he's a speck behind a wall) nothing, unless he's
					# standing in the open.
					var dm = G.dist2d(want as Vector3, pos) if want != null else 0.0
					var tg = controller.vis_t
					var hid = tg != null and is_instance_valid(tg) and (tg.in_cover or tg.prone or tg.state != "alive")
					if dm > 150.0 and hid:
						burst = 0
						burst_cd = randf_range(1.5, 2.5)
						Tactics.events["mg_hold_far"] = int(Tactics.events.get("mg_hold_far", 0)) + 1
					elif dm > 80.0 and hid:
						burst = randi_range(3, 5)
						burst_cd = randf_range(2.0, 3.5)
						Tactics.events["mg_short_far"] = int(Tactics.events.get("mg_short_far", 0)) + 1
					elif dm > 80.0:
						burst = randi_range(5, 9)
						burst_cd = randf_range(1.0, 1.8)
				return
		# (an AI gunner whose rounds are going into the wall, the sandbags or the window frame right in
		# front of the barrel holds his fire for a few seconds instead of emptying the belt into it: the
		# mounted guns had no look at that at all, and their gunners were the men the watchdog caught
		# putting 15 rounds in 10 s into the wall in front of them)
		if not controller.is_player and fire_cd <= 0.0:
			if G.sim_time < float(get_meta("mg_wall_t", 0.0)):
				burst = 0
				return
			var mz: Vector3 = muzzle()
			var walled = int(controller.get_meta("mw_n", 0)) >= 5 and G.sim_time - float(controller.get_meta("mw_t", -99.0)) < 3.0
			if walled or not G.ray(mz, mz + _gun_dir() * 2.5, G.L_WORLD, [body.get_rid()]).is_empty():
				# (and walled in again straight after the pause - the same target from the same spot - he
				# stops trying for a good while, and a driver shifts the car: the 3 s pause on its own let a
				# jeep's gunner and a nest's put 5 rounds into the wall, wait, 5 more, the long test found,
				# 15 rounds every 10 s)
				var wn = (int(get_meta("mg_wall_n", 0)) + 1) if G.sim_time - float(get_meta("mg_wall_last", -99.0)) < 20.0 else 1
				set_meta("mg_wall_n", wn)
				set_meta("mg_wall_last", G.sim_time)
				set_meta("mg_wall_t", G.sim_time + (3.0 if wn < 2 else 12.0))
				if wn >= 2:
					var dr = driver()
					if not (kind in ["nest", "atgun"]) and dr != null and is_instance_valid(dr) and not dr.is_player and reverse_t <= 0.0 and not spec.get("air", false):
						reverse_t = 1.6
						set_meta("rev_steer", randf_range(-0.6, 0.6))
					if Combat.rlog:
						var wp = want as Vector3
						print("WLOG %s %s's gun (%s) walled in %d times running: target %.0f m off, %.1f m above the muzzle, the wall %s m from the barrel; holds 12 s%s" % [
							BugBox.clock(G.sim_time), kind, BugBox.who(controller), wn, wp.distance_to(mz), wp.y - mz.y,
							str(snappedf(mz.distance_to((G.ray(mz, mz + _gun_dir() * 6.0, G.L_WORLD, [body.get_rid()]) as Dictionary).get("position", mz + _gun_dir() * 6.0)), 0.1)),
							", backs up" if reverse_t > 0.0 else ""])
				controller.set_meta("mw_n", 0)
				burst = 0
				return
		if fire_cd <= 0.0:
			fire_cd = (0.085 if kind != "aagun" else 0.055) * spec.get("rof_k", 1.0)
			burst -= 1
			# a fresh belt every hundred rounds: the gunner opens the cover, lays the belt in and slaps it shut
			if belt_t > 0.0:
				return
			if belt <= 0 and kind != "aagun":
				belt_t = 3.4
				if controller.is_player:
					G.ui.message("Belt's empty: changing it…")
				elif randf() < 0.6:
					G.fx.callout(controller, ["Reloading!", "Changing belts!", "New belt!"])
				return
			belt -= 1
			gun_heat += 0.007 if kind != "aagun" else 0.004
			if gun_heat >= 1.0:
				# overheated: wait for the barrel to be swapped
				fire_cd = 5.0
				gun_heat = 0.35
				if controller.is_player:
					G.ui.message("Gun overheated, changing the barrel…")
				else:
					G.fx.callout(controller, ["Barrel's glowing! Changing it!", "Overheated!"])
				return
			var W = G.WEAPONS["hmg"]
			var spread = W["spread"] + (0.008 if absf(speed) > 1.0 else 0.0) + (0.02 if kind == "aagun" else 0.0)
			tracer_n += 1
			Combat.bright = tracer_n % 4 == 0
			Combat.shot_base = _gun_dir()
			Combat.shot_spread = spread
			if AI.shot_log != null and not controller.is_player and want != null:
				AI.shot_log.append([team, "mg on " + kind, G.dist2d(want, pos), true, "vehicle", controller.cls])
			Combat.fire_ray(controller, muzzle(), Combat.spread_dir(_gun_dir(), spread), W, true, [body.get_rid()])
			Combat.shot_base = Vector3.ZERO
			Combat.bright = false
			G.fx.muzzle(muzzle(), false)
			G.audio.shot(muzzle(), W)

# ---------------------------------------------------------------- the searchlight
# At night its crew sweeps the ground in front of it, slowly, back and forth. Anyone caught in the beam
# is lit up for both sides to see, and the light stays on him while it can; it also swings to where the
# crew last saw or heard the enemy. It gives itself away: the man working it can be seen from far off, so
# the other side shoots him and the light goes out. A player at it points it with the mouse.
const SL_REACH = 95.0
const SL_CONE = 0.09            # (about 5 degrees each side of the middle of the beam)

func _searchlight(c, dt: float) -> void:
	var on = c != null and not dead and G.main.is_night()
	if on != lights_on:
		lights_on = on
		if on and sl_lamp == null:
			sl_lamp = Lamp.make(gun_pivot, SL_REACH, 0.07, 0.3, false)
			sl_lamp.position = Vector3(0, 0, 0.42)
			sl_lamp.set_meta("mask", G.L_WORLD | G.L_VEH)
			sl_spot = SpotLight3D.new()
			sl_spot.spot_range = SL_REACH
			sl_spot.spot_angle = 6.0
			sl_spot.spot_attenuation = 0.6
			sl_spot.light_energy = 16.0
			sl_spot.light_color = Color(0.92, 0.95, 1.0)
			sl_spot.shadow_enabled = false
			sl_spot.rotation.y = PI
			sl_spot.position = Vector3(0, 0, 0.45)
			gun_pivot.add_child(sl_spot)
		if sl_lamp != null:
			sl_lamp.visible = on
			sl_spot.visible = on
		if not on:
			sl_tgt = null
			Combat.beams.erase(self)
	if not on:
		return
	var o = muzzle()
	var want = null
	if c.is_player:
		want = player_inputs["aim"]
	else:
		sl_scan -= dt
		if sl_scan <= 0.0:
			sl_scan = 0.3
			sl_tgt = _sl_find(o)
			if sl_tgt == null and c.has_threat and G.sim_time - c.seen_t < 20.0 and G.dist2d(c.threat, pos) < SL_REACH:
				set_meta("sl_look", c.threat)
		if sl_tgt != null and is_instance_valid(sl_tgt):
			want = sl_tgt.chest() if sl_tgt is Soldier else sl_tgt.center()
		elif has_meta("sl_look"):
			want = get_meta("sl_look")
			if G.sim_time - c.seen_t > 20.0:
				remove_meta("sl_look")
	var ty: float
	var tp: float
	if want == null:
		# the sweep: back and forth across the front, the beam landing 40-70 m out
		ty = sin(G.sim_time * 0.32 + float(get_instance_id() % 97)) * 0.95
		tp = -atan2(o.y - G.world.ground_y(o.x, o.z), 55.0 + 30.0 * (0.5 + 0.5 * sin(G.sim_time * 0.11 + float(get_instance_id() % 31)))) - pitch * cos(turret_yaw)
	else:
		var local = global_transform.affine_inverse() * want
		ty = atan2(local.x, local.z)
		tp = atan2(want.y - o.y, G.dist2d(want, o)) - pitch * cos(turret_yaw)
	var rate = 2.2 if c.is_player or sl_tgt != null else 0.7
	turret_yaw = turret_yaw + clampf(wrapf(ty - turret_yaw, -PI, PI), -rate * dt, rate * dt)
	gun_pitch = clampf(gun_pitch + clampf(tp - gun_pitch, -rate * dt, rate * dt), -0.45, 0.6)
	_apply_turret()
	# how far the beam gets before a wall stops it (a few times a second), for who it lights up
	if not Combat.beams.has(self) or Engine.get_physics_frames() % 8 == get_instance_id() % 8:
		var d = _gun_dir()
		var hit = G.ray(o + d * 0.5, o + d * SL_REACH, G.L_WORLD)
		sl_len = SL_REACH if hit.is_empty() else o.distance_to(hit.position)
		Combat.beams[self] = [o, d, sl_len]
	var cam = get_viewport().get_camera_3d()
	if cam != null:
		Lamp.update(sl_lamp, cam)

# an enemy in the beam (or very near it) that the light can see: it stays on him
func _sl_find(o: Vector3):
	var d = _gun_dir()
	if sl_tgt != null and is_instance_valid(sl_tgt) and (sl_tgt is Soldier and sl_tgt.state != "dead" or not (sl_tgt is Soldier) and not sl_tgt.dead):
		var p = sl_tgt.chest() if sl_tgt is Soldier else sl_tgt.center()
		if o.distance_to(p) < SL_REACH + 5.0 and G.ray(o, p, G.L_WORLD).is_empty():
			return sl_tgt
	var best = null
	var bd = 1e9
	for s in G.soldiers:
		if s.team == team or s.state == "dead" or s.pos.distance_squared_to(o) > SL_REACH * SL_REACH:
			continue
		var p = s.chest()
		var v = p - o
		var dist = v.length()
		if dist < 2.0 or dist > sl_len + 3.0:
			continue
		if v.normalized().dot(d) < cos(SL_CONE * 1.6):
			continue
		if dist < bd and G.ray(o, p, G.L_WORLD).is_empty():
			bd = dist
			best = s
	if best == null:
		for v in G.vehicles:
			if v.team == team or v.dead or v == self or v.pos.distance_squared_to(o) > SL_REACH * SL_REACH or v.spec.get("air", false):
				continue
			var w = v.center() - o
			if w.length() < sl_len + 4.0 and w.normalized().dot(d) > cos(SL_CONE * 2.0) and G.ray(o, v.center(), G.L_WORLD).is_empty():
				return v
	return best

# the anti-tank gun: only fires from a standstill, armour-piercing at tanks, high explosive at groups of infantry
func _atgun(g, dt: float, want, shoot: bool) -> void:
	if want == null:
		gun_pitch = lerpf(gun_pitch, 0.0, dt)
		_apply_turret()
		return
	aim_point = want
	var local = global_transform.affine_inverse() * want
	var ty = atan2(local.x, local.z)
	# a small traverse on the carriage; beyond that the crew heaves the trails round
	var lim = 0.55
	turret_yaw = clampf(turret_yaw + clampf(wrapf(ty - turret_yaw, -PI, PI), -0.9 * dt, 0.9 * dt), -lim, lim)
	if absf(wrapf(ty, -PI, PI)) > lim and absf(speed) < 0.2:
		yaw += clampf(wrapf(ty, -PI, PI), -0.35 * dt, 0.35 * dt)
		rotation.y = yaw
	var piv = gun_pivot.global_position
	var tp = atan2(want.y - piv.y, G.dist2d(want, piv))
	gun_pitch = clampf(gun_pitch + clampf(tp - gun_pitch, -1.0 * dt, 1.0 * dt), -0.12, 0.3)
	_apply_turret()
	if not shoot or absf(speed) > 0.3 or cannon_cd > 0.0 or atload_t > 0.0 or absf(wrapf(ty - turret_yaw, -PI, PI)) > 0.05:
		return
	if not g.is_player and (AI.friendly_in_line(g, muzzle(), (want - muzzle()).normalized(), muzzle().distance_to(want), 9.0) != null or AI.friendly_in_line(g, muzzle(), _gun_dir(), muzzle().distance_to(want), 9.0) != null):
		return      # one of ours in the way
	set_meta("fire_t", G.sim_time)
	# the breech opens, the case is thrown out, and the next round has to be fetched and rammed home
	atload_t = 2.3
	_make_round()
	var gdir = _gun_dir()
	var side = Vector3(gdir.z, 0, -gdir.x)
	G.fx.debris(gun_pivot.global_position - gdir * 0.6 + Vector3(0, 0.05, 0), -gdir * 3.5 + side * randf_range(-0.6, 0.6) + Vector3(0, 1.6, 0), 0.06, Color(0.78, 0.62, 0.3), Vector3(0.07, 0.07, 0.42))
	var ap = _at_target_is_vehicle
	cannon_cd = (3.6 if ap else 6.5) if not g.is_player else 2.5
	if ap:
		Combat.launch_shell(self, g, muzzle(), Combat.spread_dir(_gun_dir(), 0.004), 0.9, 820.0, 170.0)
	else:
		Combat.launch_shell(self, g, muzzle(), Combat.spread_dir(_gun_dir(), 0.012), 1.05, 120.0, 130.0)
	G.fx.muzzle(muzzle(), true)
	G.fx.dust_cloud(muzzle() - _gun_dir() * 0.4 + Vector3(0, -0.6, 0), 2.2)
	G.audio.boom(muzzle())
	if g.is_player:
		Combat.shake = maxf(Combat.shake, 0.25)
	elif randf() < 0.35:
		G.fx.callout(g, G.pick(["On the way!", "Fire!", "Reload, AP!", "Shot!"]) if ap else G.pick(["HE out!", "Fire!"]))

var _at_target_is_vehicle = false

# the nearest enemy armour (tanks, armoured cars, AT guns) this side knows about, within r
func _armour_near(r: float):
	var best = null
	var bd = r
	for o in G.vehicles:
		if o.team != team and o.team >= 0 and not o.dead and (o.spec["tracked"] or o.kind in ["armoredcar", "atgun"]) and not o.spec.get("air", false):
			var d = G.dist2d(o.pos, pos)
			if d < bd and not G.blocked(center() + Vector3(0, 1.0, 0), o.center() + Vector3(0, 0.6, 0)):
				bd = d
				best = o
	return best

# where an anti-tank gun sets up: behind the team's own line, picked once and moved only after a long quiet spell
func _at_post():
	if G.mode == "sandbox" or team < 0:
		return null
	var quiet = G.sim_time - get_meta("fire_t", -99.0) > 90.0
	if not has_meta("post") or (quiet and G.sim_time - get_meta("post_t", 0.0) > 150.0):
		var p: Vector3 = Reinforce.forward_drop(team)
		var home: Vector3 = G.world.rally_point(team)
		# no closer to the enemy than a third of the way out from home
		var cap = home.lerp(G.world.capture, 0.4)
		if G.dist2d(p, home) > G.dist2d(cap, home):
			p = cap
		set_meta("post", G.main._free_spot(p))
		set_meta("post_t", G.sim_time)
	return get_meta("post")

func _apply_turret() -> void:
	turret.rotation.y = turret_yaw
	if kind != "mortar" and kind != "artillery":
		gun_pivot.rotation.x = -gun_pitch

# mortars lob shells at enemies anyone on the team has spotted (or where the player clicks)
func _mortar(g, dt: float, want, shoot: bool) -> void:
	var target = null
	if g.is_player:
		if shoot and want != null:
			target = want
	elif cannon_cd > 0.0 or G.ceasefire:
		return
	else:
		cannon_cd = 1.0      # look for a target about once a second
		var best = 0
		# An enemy machine-gun nest (or anti-tank gun) whose crew someone on our side has
		# seen comes first: worth five men. In the valley the defenders' MG nests at each flag shot up
		# one attack after another, while the mortar behind the attackers dropped its rounds on riflemen.
		for v in G.vehicles:
			if v.team == team or v.dead or not (v.kind in ["nest", "atgun"]) or v.gunner() == null:
				continue
			var dv = G.dist2d(v.pos, pos)
			if dv < 30.0 or dv > (900.0 if kind == "artillery" else 240.0):
				continue
			var gn = v.gunner()
			var seen_v = false
			for f in G.soldiers:
				if f.team == team and f.state != "dead" and f.intel.has(gn) and G.sim_time - f.intel[gn]["t"] < 20.0:
					seen_v = true
					break
			if not seen_v:
				continue
			if not _own_near(v.pos, _shell_clear(v.pos)):
				best = 5
				target = v.pos
				break
		for o in G.soldiers:
			if o.team == team or o.state == "dead" or o.hidden_in_vehicle or G.near_spawn(o.pos):
				continue
			var d = G.dist2d(o.pos, pos)
			if d < (60.0 if kind == "artillery" else 30.0) or d > (900.0 if kind == "artillery" else 240.0):
				continue
			var spotted = false
			for f in G.soldiers:
				if f.team == team and f.state != "dead" and f.intel.has(o) and f.intel[o]["seen"] and G.sim_time - f.intel[o]["t"] < 8.0:
					spotted = true
					break
			if not spotted:
				continue
			var near_friend = false
			var clear_r = _shell_clear(o.pos)
			for f in G.soldiers:
				if f.team == team and f.state != "dead" and G.dist2d(f.pos, o.pos) < clear_r:
					near_friend = true
					break
			if near_friend:
				continue
			var n = 0
			for o2 in G.soldiers:
				if o2.team == o.team and o2.state != "dead" and G.dist2d(o2.pos, o.pos) < 10.0:
					n += 1
			if n > best:
				best = n
				target = o.pos
	if target == null:
		return
	if not g.is_player and ClassAI.roofed(target):
		return              # they're under a roof: the bombs would only burst on it
	if not g.is_player:
		cannon_cd = 0.0     # the search above held it a second; a target found fires now
	var local = global_transform.affine_inverse() * target
	turret_yaw = turret_yaw + clampf(wrapf(atan2(local.x, local.z) - turret_yaw, -PI, PI), -1.5 * dt, 1.5 * dt)
	_apply_turret()
	gun_pivot.rotation.x = -0.95 if kind == "mortar" else -0.5
	if cannon_cd > 0.0:
		return
	var arty = kind == "artillery"
	if shells <= 0:
		cannon_cd = 6.0
		if g.is_player:
			G.ui.message("Out of rounds. Bring the gun near an ammo crate, FOB or supply dump")
		elif randf() < 0.3:
			G.fx.callout(g, ["Out of rounds!", "Need more shells here!"])
		return
	shells -= 1
	cannon_cd = (9.0 if arty else 5.5) if not g.is_player else (5.0 if arty else 3.0)
	# an AI crew fires a few rounds and then stops to see what they did (a mortar used to drop a bomb every
	# five and a half seconds for as long as anyone was in view: half of all the explosions in a battle)
	if not g.is_player:
		burst_n += 1
		if burst_n >= (4 if arty else 3):
			burst_n = 0
			cannon_cd = randf_range(38.0, 55.0)
	if kind == "mortar":
		# the round goes in by hand: picked from the box, held over the tube, dropped, and the crew ducks
		load_t = 1.9
		load_target = target
		return
	_shoot_shell(g, target)

func _shoot_shell(g, target: Vector3) -> void:
	var arty = kind == "artillery"
	# (and again as it goes: a mortar bomb takes a couple of seconds to load, and our men may have
	# moved up toward where it was meant for since the crew picked it)
	if not g.is_player:
		var cr = _shell_clear(target)
		for f in G.soldiers:
			if f.team == team and f.state != "dead" and G.dist2d(f.pos, target) < cr:
				shells += 1
				return
	var dist = G.dist2d(target, pos)
	G.fx.muzzle(muzzle(), true)
	G.audio.boom(muzzle())
	Combat.shell_at(target, (5.0 + dist * 0.03) if arty else (3.0 + dist * 0.05), (4.0 + dist / 160.0) if arty else (2.5 + dist / 90.0), g, 1.9 if arty else 1.2, team)
	Combat.strikes[-1]["src"] = "the %s" % kind
	if not g.is_player and randf() < 0.3:
		G.fx.callout(g, ["Round out!", "Shot over!", "Firing for effect!"])

# the round the loader carries in his hands: a finned mortar bomb or a brass anti-tank shell
func _make_round() -> void:
	if round_mesh != null:
		return
	round_mesh = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	var at = kind == "atgun"
	cm.top_radius = 0.035 if at else 0.045
	cm.bottom_radius = 0.045 if at else 0.055
	cm.height = 0.6 if at else 0.42
	round_mesh.mesh = cm
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(0.78, 0.62, 0.3) if at else Color(0.42, 0.46, 0.3)
	m.metallic = 0.5 if at else 0.0
	round_mesh.material_override = m
	round_mesh.visible = false
	add_child(round_mesh)

# the loading drill: where the round is through it, and the shot when it drops in
func _mortar_load(g, dt: float) -> void:
	var before = load_t
	load_t -= dt
	_make_round()
	var k = 1.0 - load_t / 1.9
	if load_target != null:
		var lt = global_transform.affine_inverse() * load_target
		turret_yaw = turret_yaw + clampf(wrapf(atan2(lt.x, lt.z) - turret_yaw, -PI, PI), -1.5 * dt, 1.5 * dt)
		_apply_turret()
	round_mesh.visible = k > 0.18 and k < 0.66
	# it fires the moment the round reaches the bottom of the tube
	if before > 0.55 and load_t <= 0.55 and load_target != null:
		round_mesh.visible = false
		_shoot_shell(g, load_target)
		if not g.is_player and randf() < 0.3:
			G.fx.callout(g, ["Round out!", "Shot over!", "Firing for effect!"])
	if load_t <= 0.0:
		load_t = 0.0
		load_target = null

# what should an AI gunner shoot at? returns [point, use_cannon] or null
func _ai_gun_target(g):
	if G.ceasefire:
		return null
	var best = null
	var bd = 1e9
	# enemy vehicles first for the cannon
	if kind == "tank" or kind == "armoredcar":
		for o in G.vehicles:
			if o.team != team and o.team >= 0 and not o.dead and o.pos.distance_to(pos) < 160.0 and not G.blocked(muzzle(), o.center()):
				var d = o.pos.distance_to(pos)
				if d < bd:
					bd = d
					best = [o.center(), true]
		if best != null:
			# (a gun or a nest is knocked out with high explosive; anything that moves on tracks or wheels, AP)
			ai_ammo = "ap"
			for o in G.vehicles:
				if o.center() == best[0] and (o.spec.get("static", false) or o.kind in ["atgun", "nest", "aagun", "mortar", "artillery"]):
					ai_ammo = "he"
			return best
	ai_ammo = "he"
	if kind == "aagun" or kind == "bomber":
		return VehExt.aa_target(self)
	if kind == "atgun":
		_at_target_is_vehicle = false
		for o in G.vehicles:
			if o.team != team and o.team >= 0 and not o.dead and not o.spec.get("air", false) and o.pos.distance_to(pos) < (85.0 if o.spec.get("static", false) or o.kind == "atgun" else 160.0) and not G.blocked(muzzle(), o.center()):
				var d = o.pos.distance_to(pos)
				if d < bd:
					bd = d
					best = [o.center(), true]
		if best != null:
			_at_target_is_vehicle = true
			return best
		var tg = g.vis_t
		if tg != null and is_instance_valid(tg) and tg.state != "dead" and tg.pos.distance_to(pos) > 20.0:
			var near = 0
			for o in G.soldiers_near(tg.pos):
				if o.team != team and o.state != "dead":
					near += 1
			if near >= 3 or (tg.in_cover and near >= 2):
				return [tg.chest(), false]
		return null
	var tgt = g.vis_t
	if tgt == null or not is_instance_valid(tgt) or tgt.state == "dead":
		# nobody to shoot: tanks and armoured cars knock down enemy positions in view
		if (kind == "tank" or kind == "armoredcar") and cannon_cd <= 0.0:
			var es = Build.enemy_site_near(team, pos, 110.0)
			if es != null and Build.sees(muzzle(), es[0]):
				return [es[1] + Vector3(0, 0.8, 0), true]
		return null
	var p = tgt.chest()
	var d2 = p.distance_to(pos)
	# (no shell where our own men are close to the target: the machine gun instead. An armoured car
	# shelled an enemy among its own infantry in the town and killed two of them, 2 and 4 m from the burst)
	if kind == "armoredcar":
		return [p, not _own_near(tgt.pos, 7.0)]
	if kind == "tank":
		# shell groups and soldiers in cover; machine gun the rest
		var near = 0
		for o in G.soldiers:
			if o.team != team and o.state != "dead" and o.pos.distance_to(tgt.pos) < 6.0:
				near += 1
		return [p, d2 > 18.0 and (near >= 2 or tgt.in_cover or cannon_cd <= 0.0) and not _own_near(tgt.pos, 7.0)]
	return [p, false]

# How far round a shell's aiming point our own men have to be clear of: where it can actually land (the
# scatter grows with the range - 13 m for a mortar at 200 m), plus its blast, plus a few metres for men
# moving while it's in the air. The old 14 m was less than the scatter alone at long range: of the men
# killed by their own side in four full runs of the test battles, one in five was killed by a shell,
# 0-8 m from where it burst and 50-230 m from the gun.
func _shell_clear(target: Vector3) -> float:
	var arty = kind == "artillery"
	var dist = G.dist2d(target, pos)
	var spread = (5.0 + dist * 0.03) if arty else (3.0 + dist * 0.05)
	return spread + (1.9 if arty else 1.2) * 7.0 + 4.0

func _own_near(p: Vector3, r: float) -> bool:
	var r2 = r * r
	for o in G.soldiers:
		if o.team == team and o.state != "dead" and o.vehicle == null and o.pos.distance_squared_to(p) < r2:
			return true
	return false

# ---------------------------------------------------------------- crew
func _crew_tick(dt: float) -> void:
	_bail_check()
	_recrew_check()
	_self_repair()
	_riders_tick()
	_lights_tick()
	for i in range(seats.size()):
		var s = seats[i]
		if s != null and (not is_instance_valid(s) or s.vehicle != self):
			if i == 0:
				# (for the watchdog: a driver dropped here, not by dismount - and why)
				var sv = s.vehicle if is_instance_valid(s) else null
				set_meta("drv_clean", [G.sim_time, int(get_meta("drv_clean", [0, 0])[1]) + 1, "freed" if not is_instance_valid(s) else "%s state %s seat %d, his vehicle %s" % [BugBox.who(s), str(s.state), s.seat, "none" if sv == null else ("%s #%d" % [str(sv.kind), sv.get_instance_id() % 100000])]])
			seats[i] = null
	# empty driver or gunner seats: a nearby friendly soldier with nothing better to do climbs in
	crew_t -= dt
	if crew_t > 0.0 or burning or bailed or (mission != null and not mission.get("type", "") in ["escort", "ferry"]):
		return
	# (quicker, and from further away, when it's the wheel that's empty: a jeep whose driver had been shot sat
	# 15-25 s waiting for someone to wander within 30 m)
	var no_drv = not spec.get("static", false) and seats.size() > 0 and seats[0] == null and spec["seats"][0]["role"] == "driver"
	crew_t = 1.5 if mission != null or no_drv else 3.0
	# An attacker's gun pit left far behind the fighting (the defenders' own nests and mortars at a flag
	# that has fallen): nobody sits in it waiting for an enemy that has gone. In the valley assault the
	# men who took flag A sat in its three emplacements for the rest of the battle, 130-260 m from the
	# next flag, while the attack on it ran short of riflemen.
	if _gun_far_behind():
		var gs = driver() if not spec.get("static", false) else gunner()
		if gs != null and is_instance_valid(gs) and not gs.is_player and gs.vis_t == null:
			gs.no_board_t = G.sim_time + 60.0
			gs.dismount(false)
			gs.decide_t = 0.0
		return
	for role in ["driver", "gunner"]:
		var si = -1
		for i in range(seats.size()):
			if seats[i] == null and spec["seats"][i]["role"] == role:
				si = i
		if si < 0:
			continue
		# someone already aboard slides over into the empty seat
		var moved = false
		for i in range(seats.size()):
			var ps = seats[i]
			if ps != null and is_instance_valid(ps) and not ps.is_player and spec["seats"][i]["role"] == "pass":
				ps.dismount(false)
				if ps.mount(self, si):
					G.fx.callout(ps, "I've got the wheel!" if role == "driver" else "On the gun!")
					moved = true
				break
		if moved:
			continue
		var best = null
		var bd = 50.0 if role == "driver" else 30.0
		for s in G.soldiers:
			if s.team == team and s.state == "alive" and not s.is_player and s.vehicle == null and s.task != "board" and s.task != "fixwheel" and not s.broken and s.vis_t == null and G.sim_time > s.no_board_t and s.order == null:
				var dd = G.dist2d(s.pos, pos)
				if dd < bd:
					bd = dd
					best = s
		if best != null:
			best.board_target = self
			best.task = "board"
			AI.release_cover(best)
			AI.go_to(best, pos, 5.0)
			G.fx.callout(best, G.pick(["I'll take the wheel!", "Manning the gun!", "Getting in!"]) if role == "gunner" else "I'll drive!")

func take_damage(amount: float, attacker, at: Vector3) -> void:
	if dead:
		return
	if Prod.has(team, "armour"):
		amount *= 0.67
	# armour is thickest at the front: a heavy round into the side goes through more easily, into the
	# back easier still
	if amount >= 60.0 and (spec["tracked"] or kind in ["armoredcar", "halftrack"]):
		var lpa = global_transform.affine_inverse() * at
		var fz = lpa.z / maxf(0.5, spec["len"] * 0.5)
		var sx = absf(lpa.x) / maxf(0.5, spec["wid"] * 0.5)
		if fz > 0.55 and sx < 0.85:
			amount *= 0.6
		elif fz < -0.55:
			amount *= 1.5
		else:
			amount *= 1.15
	# vehicles are tougher than a run of hits suggests: rifle fire and near misses chip at them, and it
	# takes a proper anti-tank weapon (or a lot of everything else) to finish one
	if amount < 900.0:
		amount *= 0.65 if amount < 60.0 else 0.8
	if has_meta("plough") and G.sim_time - get_meta("plough_t", -9.0) < 0.15:
		amount *= 0.08          # the plough takes the blast
	hit_t = G.sim_time
	if amount >= 60.0:
		heavy_t = G.sim_time
		if attacker != null and is_instance_valid(attacker):
			hit_from = attacker.pos
		else:
			hit_from = at
	# a round into a tyre: it goes flat and the vehicle limps
	if not spec["tracked"] and not spec.get("air", false) and not spec.get("static", false) and not spec.get("boat", false) and tyres < 4 and amount < 200.0:
		var lp = global_transform.affine_inverse() * at
		if lp.y < 1.0 and absf(lp.x) > spec["wid"] * 0.3 and randf() < 0.22:
			tyres += 1
			_flat_tyre(lp)
			if tyres == 1:
				G.ui.radio(team, "%s has a tyre shot out" % spec["name"])
	hp -= amount
	# where it was hit matters: tracks and running gear along the sides, the engine up front
	if amount >= 120.0 and not spec.get("air", false) and not spec.get("static", false):
		var local = global_transform.affine_inverse() * at
		if (spec["tracked"] or kind == "halftrack") and absf(local.x) > spec["wid"] * 0.36 and local.y < 1.3 and randf() < 0.5 and not tracks_broken:
			tracks_broken = true
			G.ui.radio(team, "%s tracks knocked out!" % spec["name"])
		if not burning and randf() < (0.2 if local.z > spec["len"] * 0.15 else 0.08):
			burning = true
			G.ui.radio(team, "%s on fire!" % spec["name"])
			if kind in Speech.TANKS:
				G.audio.speech.crew(self, "K|hit", "K|fire2", true)
		elif kind in Speech.TANKS and not dead:
			G.audio.speech.crew(self, "K|hit", "K|hit2", true)
	if amount >= 150.0 and (spec["tracked"] or kind == "armoredcar" or kind == "halftrack") and G.sim_time > smoke_cd and not dead:
		VehExt.pop_smoke(self, at)
	if amount >= 60.0 and not spec.get("plane", false):
		VehExt.dent(self, at)
		VehExt.soot(self, at)
		if hp < spec["hp"] * 0.55 and randf() < 0.3:
			VehExt.lose_door(self)
	# damage you can read from across the field: grey wisps from the engine when it's been hurt,
	# thick black smoke when it's badly hit
	if hp < spec["hp"] * 0.7 and not has_meta("dmg_smoke") and not spec.get("air", false):
		set_meta("dmg_smoke", G.fx.wreck_smoke(center() + forward() * spec["len"] * 0.3 + Vector3(0, 0.6, 0), self, Color(0.62, 0.62, 0.6, 0.35), 14))
	if hp < spec["hp"] * 0.35 and smoke_node == null:
		smoke_node = G.fx.wreck_smoke(center(), self)
	if hp <= 0.0:
		destroy(attacker)

func destroy(attacker) -> void:
	if dead:
		return
	Career.vehicle_destroyed(self, attacker)
	if not G.attract:
		G.audio.speech.on_vehicle(self)
		# the tank that did it: "Target! Cease fire." "Target destroyed!"
		var by = null
		if attacker != null and is_instance_valid(attacker):
			if attacker is Vehicle:
				by = attacker
			elif "vehicle" in attacker:
				by = attacker.vehicle
		if by != null and is_instance_valid(by) and by.kind in Speech.TANKS and by.team != team:
			G.audio.speech.crew(by, "K|kill", "K|kill2", true)
	dead = true
	hp = 0.0
	burning = false
	if sl_lamp != null:
		sl_lamp.visible = false
		sl_spot.visible = false
		Combat.beams.erase(self)
		lights_on = false
	G.fx.explosion(center(), 1.4)
	G.audio.boom(center())
	if smoke_node == null:
		G.fx.wreck_smoke(center(), self)
		smoke_node = true
	_wreck_paint(self)
	if kind in ["tank", "armoredcar"] and randf() < 0.45:
		VehExt.blow_turret(self)
	# what it was carrying goes up after it: a tank's shells, a truck's fuel and crates
	if not has_meta("flipped") and not spec.get("air", false):
		if kind in ["tank", "halftrack", "spg"] and randf() < 0.6:
			Combat.cook_off(center(), randi_range(1, 2), 0.55, 1.0, randf_range(1.5, 3.5))
		elif kind in ["supplytruck", "ammotruck"]:
			Combat.cook_off(center(), 3, 0.65, 2.0, 1.0)
		elif kind in ["truck", "technical", "jeep"] and randf() < 0.35:
			Combat.cook_off(center(), 1, 0.5, 0.8, randf_range(1.0, 2.5))
	if towing != null and is_instance_valid(towing):
		towing.towed_by = null
		towing = null
	if kind == "jammer":
		G.ui.radio(team, "Our jamming truck is gone: their radios are clear again")
		for t in range(G.team_count()):
			if t != team:
				G.ui.radio(t, "Enemy jamming truck destroyed! The radio's clear - call-ins are back on")
	if kind == "radar":
		G.ui.radio(team, "Our command truck is destroyed! We're blind out here")
		for t in range(G.team_count()):
			if t != team:
				G.ui.radio(t, "Enemy command truck destroyed")
		if team < Commander.timers.size():
			Commander.timers[team] = maxf(Commander.timers[team], 30.0)
	# shot down with height to spare: the crew bail out and come down under parachutes
	var bail = spec.get("plane", false) and alt > 22.0
	for i in range(seats.size()):
		var s = seats[i]
		if s != null and is_instance_valid(s) and bail and randf() < 0.8:
			s.dismount(true)
			s.start_chute(pos + Vector3(randf_range(-2, 2), -2.5, randf_range(-2, 2)))
			s.vel = G.flat(air_vel) * 0.12
			s.hp = minf(s.hp, randf_range(55.0, 100.0))
			G.fx.callout(s, ["Bailing out!", "I'm hit, I'm getting out!", "Eject! Eject!", "Going over the side!"])
			continue
		if s != null and is_instance_valid(s):
			var rider = spec["seats"][i].get("rider", false)
			s.dismount(true)
			# tank crews often get out of a brew-up alive, hurt and maybe on fire, and fight on as infantry
			if bail or randf() < (0.3 if rider else (0.55 if kind == "tank" else 0.5)):
				Combat.kill(s, attacker, false)
			else:
				s.hp = minf(s.hp, randf_range(30.0, 55.0))
				s.no_board_t = G.sim_time + 60.0
				if not rider:
					Wear.soot(s)          # out through the smoke: blackened face and hands, a scorched uniform
				# out of the wreck and into the nearest cover, then back in the fight with his rifle
				if not s.is_player:
					var threat: Vector3 = attacker.pos if attacker != null and is_instance_valid(attacker) else hit_from
					_scatter(s, threat)
					if randf() < 0.6:
						G.fx.callout(s, ["She's gone! Get to cover!", "I'm out! Where's the rest of the crew?", "Get down, get down!"])
	if attacker != null and is_instance_valid(attacker) and attacker.team != team:
		G.ui.feed(attacker, null, false, spec["name"])
	Stats.vehicle_lost(team)

# ---------------------------------------------------------------- rolling over
# a light vehicle thrown by a blast, or anything taken too fast across a steep slope, goes over onto
# its side (or right onto its roof). It's out of the fight; the crew crawl out, shaken and hurt.
var flip_k = -1.0
var flip_ang = 0.0
var flip_base = Transform3D()
var flip_rise = 0.0

const FLIPPABLE = ["jeep", "truck", "technical", "motorbike", "supplytruck", "ammotruck", "ambulance", "radar", "jammer", "armoredcar", "halftrack", "bridger"]

func can_flip() -> bool:
	return not dead and kind in FLIPPABLE and towed_by == null and not has_meta("flipped")

func flip_over(side: float, roof: bool, why: String = "") -> void:
	if not can_flip():
		return
	set_meta("flipped", true)
	G.bal_add("flip")
	flip_ang = signf(side if side != 0.0 else 1.0) * (PI if roof else PI * 0.5)
	flip_base = global_transform
	flip_rise = 1.6 if roof else spec["wid"] * 0.5
	flip_k = 0.0
	dead = true
	speed = 0.0
	if towing != null and is_instance_valid(towing):
		towing.towed_by = null
		towing = null
	G.fx.dust_cloud(pos + Vector3(0, 0.5, 0), spec["len"] * 0.6)
	G.audio.play(G.audio.s_crash if "s_crash" in G.audio else G.audio.s_hit, center(), 2.0, 0.6)
	set_meta("wreck_life", randf_range(150.0, 200.0))
	var who = []
	for i in range(seats.size()):
		var c = seats[i]
		if c != null and is_instance_valid(c):
			who.append(c)
	for c in who:
		c.dismount(true)
		c.hp -= randf_range(10.0, 45.0)
		c.no_board_t = G.sim_time + 60.0
		if c.hp <= 0.0:
			Combat.kill(c, null, false)
			continue
		c.fall(randf_range(1.5, 3.0))
		if not c.is_player:
			_scatter(c, pos - forward() * 10.0 if why == "" else hit_from)
			if randf() < 0.5:
				G.fx.callout(c, ["We're over! Get out, get out!", "Is everyone alright?", "Crawl out, quick!", "My head... where's my rifle?"])
	if team == 0 and G.mode == "commander":
		G.ui.radio(team, "%s has rolled over at %s" % [spec["name"], AI.grid_ref(pos)])
	Stats.vehicle_lost(team)

func _flip_tick(dt: float) -> void:
	if flip_k < 0.0 or flip_k >= 1.0:
		return
	flip_k = minf(1.0, flip_k + dt / 1.1)
	var e = flip_k * flip_k * (3.0 - 2.0 * flip_k)
	var axis = flip_base.basis.z.normalized()
	var hop = sin(flip_k * PI) * 0.6
	global_transform = Transform3D(Basis(axis, flip_ang * e) * flip_base.basis, flip_base.origin + Vector3(0, flip_rise * e + hop, 0))
	body.global_transform = global_transform
	if flip_k >= 1.0:
		G.fx.dust_cloud(pos + Vector3(0, 0.3, 0), spec["len"] * 0.7)
		G.audio.boom(center())

# a crewman out of a knocked-out vehicle: away from whoever did it, into cover, ready to fight on foot
func _scatter(guy, threat: Vector3) -> void:
	var away = G.flat(guy.pos - threat)
	if away.length_squared() < 0.01:
		away = -forward()
	away = away.normalized()
	(func():
		if not is_instance_valid(guy) or guy.state != "alive":
			return
		guy.threat = threat
		guy.has_threat = true
		var cp = AI.find_cover(guy, threat, "hold")
		if cp != null and G.dist2d(cp.p, guy.pos) < 30.0:
			AI.take_cover(guy, cp)
		else:
			AI.go_to(guy, guy.pos + away * 14.0, 5.8)
		guy.task = "flee"
		guy.flee_t = 5.0
		guy.decide_t = 4.0).call_deferred()

# closest points between segments a0-a1 and b0-b1 (on the ground plane)
static func _seg_closest(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> Array:
	var d1 = G.flat(a1 - a0)
	var d2 = G.flat(b1 - b0)
	var r = G.flat(a0 - b0)
	var a = d1.dot(d1)
	var e = d2.dot(d2)
	var f = d2.dot(r)
	var s = 0.0
	var t = 0.0
	if a < 1e-5 and e < 1e-5:
		return [a0, b0]
	if a < 1e-5:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c = d1.dot(r)
		if e < 1e-5:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b = d1.dot(d2)
			var den = a * e - b * b
			s = clampf((b * f - c * e) / den, 0.0, 1.0) if den > 1e-5 else 0.0
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	return [a0 + (a1 - a0) * s, b0 + (b1 - b0) * t]

func _wreck_paint(n: Node) -> void:
	for m in n.get_children():
		if m.has_meta("mark") or m is CPUParticles3D:
			continue        # bullet holes and soot keep their own look
		if m is MeshInstance3D:
			# scorched: every part keeps its own shade, blackened and rusted, so the wreck still reads as the vehicle it was
			var cur = m.material_override
			var c0 = cur.albedo_color if cur is StandardMaterial3D else Color(0.3, 0.3, 0.28)
			var burnt = c0.darkened(0.62).lerp(Color(0.32, 0.17, 0.09), 0.22 if randf() < 0.5 else 0.08)
			burnt.a = 1.0
			m.material_override = VModel.mat(burnt)
		if m.get_child_count() > 0:
			_wreck_paint(m)

# swing open the door nearest a seat for a moment
func open_door(i: int) -> void:
	if doors.is_empty() or i < 0 or i >= spec["seats"].size():
		return
	G.audio.door(pos)
	var o: Vector3 = spec["seats"][i]["o"]
	var best = null
	var bd = 1e9
	for d in doors:
		var c: Vector3 = d["c"]
		var dd = Vector2(c.x - o.x, c.z - o.z).length()
		if dd < bd:
			bd = dd
			best = d
	if best != null and bd < 3.0:
		best["t"] = 1.6

func _doors_tick(dt: float) -> void:
	for d in doors:
		if d["t"] > 0.0:
			d["t"] -= dt
		var n: Node3D = d["n"]
		if not is_instance_valid(n):
			continue
		if d.has("slide"):
			n.position.z = lerpf(n.position.z, d["c"].z + 0.7 - (d["slide"] if d["t"] > 0.0 else 0.0), minf(1.0, dt * 6.0))
		else:
			n.rotation.y = lerp_angle(n.rotation.y, d["open"] if d["t"] > 0.0 else d["shut"], minf(1.0, dt * 7.0))

func remove() -> void:
	for i in range(seats.size()):
		if seats[i] != null and is_instance_valid(seats[i]):
			seats[i].dismount(false)
	G.vehicles.erase(self)
	body.queue_free()
	queue_free()

# ---------------------------------------------------------------- AI driving
# the commander sends this vehicle somewhere: it drops whatever it was doing, drives there and waits
func command(p: Vector3) -> void:
	if spec.get("static", false) or spec.get("air", false) or dead:
		return
	if mission != null and mission.get("type", "") in ["escort", "supply"]:
		return          # convoys keep to their route
	if mission != null:
		mission = null
	cmd = Vector3(p.x, G.world.ground_y(p.x, p.z), p.z)
	if has_meta("parked_at"):
		remove_meta("parked_at")
	convoy = null
	path_t = 0.0
	stuck_t = 0.0
	if driver() != null and not driver().is_player:
		G.fx.callout(driver(), ["Moving!", "On our way.", "Roger, driving."])

func _set_goal(p: Vector3) -> void:
	if p.distance_to(goal) < 4.0 and path_t > 0.0 and not path.is_empty():
		return
	var same = p.distance_to(goal) < 4.0 and not path.is_empty()
	goal = p
	path_t = 4.0
	var np = _plan(p)
	if same and not _better(np):
		return          # nearly the same way as before: keep to it rather than dither between the two
	path = np
	path_i = 0

func _plan(p: Vector3) -> Array:
	if spec.get("boat", false):
		return G.world.find_path(pos, _leg(p))
	return G.world.find_vpath(pos, _leg(p), spec["tracked"], self)

func _path_left() -> float:
	var L = 0.0
	var prev = pos
	for i in range(path_i, path.size()):
		L += G.dist2d(prev, path[i])
		prev = path[i]
	return L

# switch to a new route only if the old one is blocked now or the new one is clearly shorter
func _better(np: Array) -> bool:
	if np.is_empty():
		return false
	if path_i >= path.size():
		return true
	var prev = pos
	for i in range(path_i, mini(path.size(), path_i + 4)):
		if not G.world.vseg_clear(prev, path[i]):
			return true
		prev = path[i]
	var L = 0.0
	prev = pos
	for q in np:
		L += G.dist2d(prev, q)
		prev = q
	return L < _path_left() * 0.85 - 4.0

# where to aim along the path: a point a little way ahead on it, so corners get rounded off
# into a curve instead of driven to and turned on the spot
# the point this far along the path from here
func _path_point(look: float) -> Vector3:
	if path_i >= path.size():
		return goal
	var prev = pos
	var acc = 0.0
	for i in range(path_i, path.size()):
		var q: Vector3 = path[i]
		var seg = G.dist2d(prev, q)
		if acc + seg >= look:
			return prev.lerp(q, (look - acc) / maxf(seg, 0.01))
		acc += seg
		prev = q
	return path[path.size() - 1]

func _pursuit() -> Vector3:
	var look = 5.0 + absf(speed) * (0.55 if spec["tracked"] else 0.8)
	var prev = pos
	var acc = 0.0
	for i in range(path_i, path.size()):
		var q: Vector3 = path[i]
		var seg = G.dist2d(prev, q)
		if acc + seg >= look:
			var k = (look - acc) / maxf(seg, 0.01)
			return prev.lerp(q, k)
		acc += seg
		prev = q
	return path[path.size() - 1]

# how sharp the next bend is and how far off: slow for it so the turn can be made
func _bend_speed() -> float:
	if path_i >= path.size() - 1:
		return 1.0
	var a: Vector3 = path[path_i]
	var b: Vector3 = path[path_i + 1]
	var d_in = G.flat(a - pos)
	var d_out = G.flat(b - a)
	if d_in.length_squared() < 0.5 or d_out.length_squared() < 0.5:
		return 1.0
	var turn = d_in.normalized().angle_to(d_out.normalized())
	var dist = d_in.length()
	if turn < 0.5 or dist > 22.0:
		return 1.0
	var k = clampf(1.0 - (turn - 0.5) * 0.5, 0.35, 1.0)
	return lerpf(k, 1.0, clampf((dist - 6.0) / 16.0, 0.0, 1.0))

# who gives way when two meet: the bigger one goes first
func rank() -> int:
	if kind == "tank":
		return 5
	if spec["tracked"]:
		return 4
	if kind in ["armoredcar", "apc"]:
		return 3
	if kind in ["truck", "supplytruck", "ammotruck", "ambulance", "radar", "jammer", "bridger"]:
		return 2
	return 1

# breadcrumbs: where this vehicle has been, for a convoy following it
var trail: Array = []
var convoy = null          # {"lead": vehicle, "k": place in the column}
var yield_t = 0.0

func _trail_tick() -> void:
	if trail.is_empty() or G.dist2d(trail[trail.size() - 1], pos) > 3.0:
		trail.append(pos)
		if trail.size() > 50:
			trail.pop_front()

# the spot in the column for a follower: k gaps back along the leader's track
func _convoy_spot():
	var L = convoy["lead"]
	if L == null or not is_instance_valid(L) or L.dead or L.driver() == null or L.cmd == null:
		convoy = null
		return null
	if G.dist2d(L.pos, L.cmd) < 22.0:
		convoy = null          # leader's there: everyone to their own spot
		return null
	var want = 13.0 * convoy["k"]
	var acc = 0.0
	var prev: Vector3 = L.pos
	for i in range(L.trail.size() - 1, -1, -1):
		var q: Vector3 = L.trail[i]
		acc += G.dist2d(prev, q)
		prev = q
		if acc >= want:
			return q
	return prev

func _leg(p: Vector3) -> Vector3:
	if G.dist2d(p, pos) > 90.0:
		return pos + G.flat(p - pos).normalized() * 75.0
	return p

func _steer_to(target: Vector3, dt: float) -> Array:
	var to = G.flat(target - pos)
	var ang = wrapf(atan2(to.x, to.z) - yaw, -PI, PI)
	var steer = clampf(ang * 2.0, -1.0, 1.0)
	var thr = 1.0 if absf(ang) < 0.9 else 0.35
	var L = to.length()
	if spec["tracked"]:
		# tracks turn on the spot: pivot first, then drive
		if absf(ang) > 0.9 and L < 30.0:
			thr = 0.12
		if absf(ang) > 2.4 and L < 14.0:
			thr = -1.0
			steer = -steer
	else:
		# wheels can't turn tighter than about 5 m: a mark off to the side or behind that's closer than that
		# gets a three-point turn (back up on opposite lock), never a circle round it
		var tight = 5.5 + spec["len"] * 0.3
		# each leg of the turn is carried through for a moment: flicking between forward and reverse
		# every frame left lorries rocking on the spot for half a minute
		var leg_t: float = get_meta("leg_t", 0.0)
		var leg: int = get_meta("leg", 0)
		if G.sim_time < leg_t and leg != 0 and not (leg < 0 and absf(ang) < 0.5):
			thr = 0.75 * leg
			steer = -steer if leg < 0 else steer
		elif absf(ang) > 1.1 and L < tight * 2.2 and G.sim_time > get_meta("no_rev_t", 0.0):
			thr = -0.75
			steer = -steer
			set_meta("leg", -1)
			set_meta("leg_t", G.sim_time + 1.8)
			# a third reverse leg inside 15 s: it's sawing at the spot; swing round forward on full lock instead
			var legs: Array = get_meta("legs", [])
			legs = legs.filter(func(t): return G.sim_time - t < 15.0)
			legs.append(G.sim_time)
			set_meta("legs", legs)
			if legs.size() >= 3:
				set_meta("no_rev_t", G.sim_time + 9.0)
				set_meta("legs", [])
		elif absf(ang) > 1.1 and L < tight * 2.2:
			thr = 0.5
			steer = signf(ang) if ang != 0.0 else 1.0
		elif absf(ang) > 1.2:
			thr = 0.55
			if leg < 0:
				set_meta("leg", 1)
				set_meta("leg_t", G.sim_time + 1.5)
		else:
			set_meta("leg", 0)
		# ease off for a sharp bend close by so the turn is tight
		if absf(ang) > 0.5 and L < 14.0 and thr > 0.0:
			thr = minf(thr, 0.45)
	return [thr, steer]

# where to let troops off: part way up toward their objective, short of known enemies
func rider_drop(obj: Vector3) -> Vector3:
	if G.sim_time < get_meta("drop_t", -99.0) and has_meta("drop_p"):
		return get_meta("drop_p")
	var home: Vector3 = G.world.rally_point(team)
	var p = Reinforce.forward_drop(team)
	if G.dist2d(p, home) < 20.0:
		# nobody up front yet: well forward of home toward the objective
		var to = G.flat(obj - home)
		p = home + to * 0.55 if to.length() > 60.0 else obj
	var ec = AI.team_intel_center(team)
	if ec != null and G.dist2d(ec, p) < 60.0:
		p = ec + G.flat(p - ec).normalized() * 60.0
	if G.dist2d(p, obj) > G.dist2d(pos, obj):
		p = pos            # already past it: let them off here
	p = G.main._free_spot(p)
	set_meta("drop_p", p)
	set_meta("drop_t", G.sim_time + 10.0)
	return p

func unload_riders() -> void:
	for i in range(1, seats.size()):
		var ps2 = seats[i]
		if ps2 != null and spec["seats"][i]["role"] == "pass" and not ps2.is_player and not spec["seats"][i].get("turret", false) and not spec["seats"][i].get("rider", false):
			ps2.dismount(false)
			ps2.no_board_t = G.sim_time + 40.0
	pass_stall = 0.0

var pass_stall = 0.0

var idle_empty = 0.0
var _drive_cache: Array = []

# what this vehicle simply pushes over rather than steering round: hedges and bushes, fences and loose
# props, and (for anything bigger than a jeep) young trees
func _drives_through(c) -> bool:
	if not c.dest or spec.get("boat", false) or spec.get("air", false):
		return false
	if c.prop == 2:
		return true
	# a fallen log or a fuel drum: a tank rolls over it, anything on wheels has to go round
	if c.has_meta("log") or c.has_meta("boom"):
		return spec["tracked"]
	if c.has_meta("tree"):
		return spec["tracked"] or (spec["len"] >= 4.5 and float(c.get_meta("tree")) < 5.5)
	return c.prop == 1 and spec["len"] >= 3.5

# parked near enough: once a lorry has stopped at its spot it stays put until the spot itself moves well
# away, instead of creeping at a spot it can't quite reach and sawing back and forth for minutes
# how far round from the nose a point is (radians)
func _off_nose(p: Vector3) -> float:
	var to = G.flat(p - pos)
	return absf(wrapf(atan2(to.x, to.z) - yaw, -PI, PI))

func _parked(target: Vector3, r: float) -> bool:
	if has_meta("parked_at"):
		var pa: Vector3 = get_meta("parked_at")
		if G.dist2d(target, pa) < maxf(14.0, float(get_meta("park_reach", 0.0))) and G.dist2d(pos, pa) < 3.0:
			return true
		remove_meta("parked_at")
		remove_meta("park_reach")
	# close enough, or close-ish and it's been trying for a while without getting any closer
	var d = G.dist2d(target, pos)
	# (a spot a few metres off to the side or behind: that's parked, not a reason for a three-point turn)
	if d < r or (d < r + 10.0 and stuck_n >= 1) or (d < r + 5.0 and _off_nose(target) > 1.0):
		set_meta("parked_at", pos)
		stuck_n = 0
		return true
	# near enough for long enough: a quarter of a minute within reach of the same spot without getting onto
	# it, and where it is will do (command trucks rocked back and forth 8 to 35 m from their spot for two
	# minutes at a time, never setting up, in one battle in five)
	var reach = r + (30.0 if kind == "radar" else 15.0)
	if not has_meta("near_tgt") or G.dist2d(get_meta("near_tgt"), target) > 4.0 or d > reach:
		set_meta("near_tgt", target)
		set_meta("near_since", G.sim_time)
	# (sooner when its own check has already found it making no headway: an anti-tank gun boxed in
	# between a wall and a block 10 m from its spot sawed back and forth there for 20 s and more)
	elif G.sim_time - float(get_meta("near_since")) > (12.0 if stuck_n >= 1 else 25.0) and absf(speed) < 2.5:
		set_meta("parked_at", pos)
		set_meta("park_reach", d + 4.0)
		set_meta("near_since", G.sim_time)
		stuck_n = 0
		G.bal_add("parked near")
		return true
	return false

func _ai_drive(dt: float) -> Array:
	why = "drive"
	path_t -= dt
	# a transport lorry with nobody left in the back and nothing to do clears off the map
	if mission == null and has_meta("transport"):
		var empty = true
		for i in range(1, seats.size()):
			if seats[i] != null:
				empty = false
		if empty and (absf(speed) < 0.6 or cmd == null):
			idle_empty += dt
		else:
			idle_empty = 0.0
		if idle_empty > 12.0:
			cmd = null
			mission = {"type": "deliver", "drop": pos, "exit": Reinforce.offmap(Reinforce.edge_near_hq(team)), "stage": 2, "wait": 0.0}
			if team == 0:
				G.ui.radio(0, "Empty truck heading back")
	# men sitting in the back of something that isn't going anywhere get out and walk
	if mission == null and seats.size() > 1 and kind != "ambulance":
		var aboard = false
		for i in range(1, seats.size()):
			if seats[i] != null and not seats[i].is_player and spec["seats"][i]["role"] == "pass" and not spec["seats"][i].get("turret", false) and not spec["seats"][i].get("rider", false):
				aboard = true
				break
		if aboard:
			pass_stall = pass_stall + dt if absf(speed) < 0.5 else maxf(0.0, pass_stall - dt * 2.0)
			# (not while it's still out past the edge of the map coming in: they'd be dropped in the hills)
			if (pass_stall > 12.0 or kind in ["radar", "jammer", "ammotruck", "supplytruck", "ambulance", "bridger"]) and G.world.bounds.grow(-6.0).has_point(Vector2(pos.x, pos.z)):
				unload_riders()
	var d = driver()
	var target = null
	if mission != null:
		target = _mission_target(dt)
		if target == null:
			why = "w1"
			zr = 1937
			return [0.0, 0.0]
		if spec.get("boat", false):
			zr = 2085
			return _steer_to(target, dt)
	elif detour != null and G.sim_time < detour_t and G.dist2d(detour, pos) > 6.0:
		target = detour
	elif cmd != null and convoy != null and _convoy_spot() != null:
		# in a column: keep station behind the vehicle in front, at its pace
		target = _convoy_spot()
		var gap = G.dist2d(target, pos)
		var CL = convoy["lead"]
		if gap < 4.0 or (G.dist2d(CL.pos, pos) < 9.0 + 4.0 * convoy["k"] and absf(CL.speed) < 1.0):
			why = "convoy"
			zr = 1949
			return [0.0, 0.0]
		if gap < 30.0 and G.world.vseg_clear(pos, target):
			var rr = _steer_to(target, dt)
			if gap < 9.0:
				rr[0] = minf(rr[0], 0.35)
			zr = 2101
			return rr
	elif cmd != null:
		target = cmd
		var dc = G.dist2d(cmd, pos)
		if dc < 16.0:
			cmd_near_t += dt
		else:
			cmd_near_t = 0.0
		if _parked(cmd, 4.5 + spec["len"] * 0.35) or cmd_near_t > 7.0:
			if cmd_near_t > 7.0 and not has_meta("parked_at"):
				set_meta("parked_at", pos)
			why = "w2"
			zr = 1966
			return [0.0, 0.0]
	elif kind == "ambulance":
		target = VehExt.medevac(self, dt)
		if target == null:
			why = "w3"
			zr = 1971
			return [0.0, 0.0]
	elif kind == "ammotruck" or kind == "supplytruck":
		var want_c = VehExt.ammo_spot(self) if kind == "ammotruck" else G.world.rally_point(team)
		# park in a free bay near the spot rather than on top of it
		if not has_meta("park_c") or G.dist2d(get_meta("park_c"), want_c) > 6.0 or not has_meta("park"):
			set_meta("park_c", want_c)
			G.world.park_spot(want_c, self, G.world.rally_point(team))
		# (no free bay found - the office map's narrow yard - leaves nothing set: the spot itself will do. It
		# was an error every frame, 2,884 of them in one battle)
		target = get_meta("park") if has_meta("park") and get_meta("park") != null else want_c
		if _parked(target, 4.5):
			why = "w4"
			zr = 1983
			return [0.0, 0.0]
	elif kind == "radar":
		target = VehExt.radar_spot(self)
		if _parked(target, 6.0):
			why = "w4"
			zr = 1988
			return [0.0, 0.0]
	elif kind == "jammer":
		target = VehExt.jammer_spot(self)
		if _parked(target, 6.0):
			why = "w4"
			zr = 1989
			return [0.0, 0.0]
	elif fuel < 0.15 and VehExt.fuel_stop(self) != null and G.dist2d(VehExt.fuel_stop(self), pos) > 12.0:
		target = VehExt.fuel_stop(self)
	elif kind == "bridger":
		if bridge_laid:
			why = "w5"
			zr = 1994
			return [0.0, 0.0]
		var bsite = VehExt.bridge_site(self)
		if bsite == null:
			why = "w6"
			zr = 1998
			return [0.0, 0.0]
		var bank: Vector3 = bsite[0]
		var bst: float = get_meta("bstuck", 0.0)
		if absf(speed) < 2.0 and G.dist2d(bank, pos) < 22.0:
			bst += dt
		else:
			bst = maxf(0.0, bst - dt * 0.3)
		set_meta("bstuck", bst)
		if G.dist2d(bank, pos) < 5.0 or (G.dist2d(bank, pos) < 22.0 and bst > 3.0):
			var want_yaw = atan2(bsite[1].x, bsite[1].z)
			var dy = wrapf(want_yaw - yaw, -PI, PI)
			if absf(dy) > 0.12:
				zr = 2163
				return [0.25, clampf(dy * 2.0, -1.0, 1.0)]
			var res = VehExt.lay_bridge(self)
			if not bridge_laid and res.begins_with("Drive"):
				zr = 2166
				return [0.5, 0.0]       # creep up to the edge
			why = "w7"
			zr = 2015
			return [0.0, 0.0]
		target = bank
	elif kind == "atgun" and G.sim_time - get_meta("fire_t", -99.0) < 25.0:
		why = "w8"
		zr = 2019
		return [0.0, 0.0]
	elif kind == "atgun" and _at_post() != null and G.dist2d(_at_post(), pos) < 5.0:
		# dug in at its post covering the approach: it waits there for armour rather than driving into the fight
		why = "w8"
		zr = 2023
		return [0.0, 0.0]
	elif kind == "atgun" and _at_post() != null:
		target = _at_post()
		# (within a few metres of it and getting no closer - boxed in between a wall and a block - where it
		# is will do: an anti-tank gun sawed back and forth 7 m from its post for 20 s and more, in two runs
		# of the test battles running. Its post was only ever "reached" from 5 m.)
		if _parked(target, 5.0):
			why = "w8"
			zr = 2025
			return [0.0, 0.0]
	else:
		var obj: Vector3 = AI.objective_for(d)
		var enemy = null
		var best = AI.best_intel(d)
		if best != null and G.sim_time - best["t"] < 15.0:
			enemy = best["p"]
		var stand = spec["standoff"]
		if enemy != null and stand > 0.0:
			var de = G.dist2d(enemy, pos)
			# a band either side of each line, so it doesn't flick between backing off, holding and closing in;
			# and once it's picked one it sticks with it for a few seconds (the enemy's position keeps moving a
			# little, and the tank was sawing back and forth on the spot, laying track on track)
			var hm_locked = G.sim_time < get_meta("hm_t", 0.0)
			if hm_locked and hold_mode == "hold" and de > stand * 0.42 and de < stand * 1.4:
				de = stand * 0.8
			elif hm_locked and hold_mode == "back" and de < stand * 0.9:
				de = stand * 0.3
			var was_mode = hold_mode
			if de < stand * (0.75 if hold_mode == "back" else 0.5):
				# too close: back away from the enemy
				hold_mode = "back"
				if was_mode != "back":
					set_meta("hm_t", G.sim_time + 4.0)
				target = pos + G.flat(pos - enemy).normalized() * 15.0
			elif de < stand * (1.25 if hold_mode == "hold" else 1.0):
				hold_mode = "hold"
				if was_mode != "hold":
					set_meta("hm_t", G.sim_time + 5.0)
				why = "w9"
				var armour = _armour_near(stand * 1.6) if spec["tracked"] else null
				if armour != null:
					if G.sim_time < get_meta("scoot_until", 0.0):
						zr = 2214
						return [-0.6, 0.0]
					# thick front plate toward the enemy tank: swing the hull to face it
					var to_a = G.flat(armour.pos - pos)
					var da = wrapf(atan2(to_a.x, to_a.z) - yaw, -PI, PI)
					if absf(da) > 0.22:
						zr = 2063
						return [0.0, clampf(da * 1.8, -1.0, 1.0)]
				zr = 2064
				return [0.0, 0.0]        # in a good firing position: hold
			else:
				hold_mode = ""
				target = enemy
		else:
			target = obj
		if hp < spec["hp"] * 0.3 and enemy != null:
			target = G.world.rally_point(team)
		# carrying troops (not the commander in his hatch, not men riding on the deck): take them where they're going
		var riders = 0
		for i in range(1, seats.size()):
			if seats[i] != null and spec["seats"][i]["role"] == "pass" and not spec["seats"][i].get("turret", false) and not spec["seats"][i].get("rider", false):
				riders += 1
		if riders > 0:
			for i in range(1, seats.size()):
				var ps = seats[i]
				if ps != null and spec["seats"][i]["role"] == "pass" and not ps.is_player and not spec["seats"][i].get("turret", false) and not spec["seats"][i].get("rider", false):
					target = rider_drop(AI.objective_for(ps))
					break
			# drop them a sensible way up, short of the fighting, then (a lorry) go back for more
			if G.dist2d(target, pos) < 12.0 or (enemy != null and G.dist2d(enemy, pos) < 55.0) or pass_stall > 8.0:
				unload_riders()
				if kind == "truck":
					cmd = G.main._free_spot(G.world.rally_point(team))
				why = "w10"
				zr = 2089
				return [0.0, 0.0]
		# there (or near enough): stay put until the target has moved well away, not the moment it shifts a metre
		var dt_ = G.dist2d(target, pos)
		if dt_ < 8.0 or (hold_mode == "there" and dt_ < 15.0):
			hold_mode = "there"
			why = "w11"
			zr = 2095
			return [0.0, 0.0]
		if hold_mode == "there":
			hold_mode = ""
		# armour doesn't drive into a built-up street on its own: wait for the infantry (and decide
		# that for a few seconds at a time, not every tick)
		if spec["tracked"] and enemy == null:
			if G.sim_time > enter_t:
				may_enter = Ops.tank_may_enter(self)
				enter_t = G.sim_time + (6.0 if may_enter else 4.0)
			if not may_enter:
				why = "w12"
				zr = 2106
				return [0.0, 0.0]
	_set_goal(target)
	# follow the path, aiming a little way ahead on it
	var aim: Vector3 = target
	while path_i < path.size() and G.dist2d(path[path_i], pos) < 4.0:
		path_i += 1
	# already nearer the next waypoint than this one is to it: this one's behind or beside us, skip it
	# (turning round to touch a corner we've cut is what makes a lorry shuffle back and forth)
	while path_i < path.size() - 1 and G.dist2d(path[path_i + 1], pos) < G.dist2d(path[path_i + 1], path[path_i]) and G.dist2d(path[path_i], pos) < 12.0:
		path_i += 1
	if path_i < path.size():
		aim = _pursuit()
	if path_t <= 0.0:
		path_t = 4.0
		var np = _plan(goal)
		if _better(np):
			path = np
			path_i = 0
	# the arc-scoring driver (below) does the driving; the older pile of rules after this line is kept
	# for comparison runs (--arc=0)
	if ARC_DRIVER:
		zr = 2288
		return _arc_wrap(aim, target, dt)
	var r = _steer_to(aim, dt)
	# ease off for a bend ahead (only when we're more or less lined up; a hard turn already goes slow),
	# but never so far that the engine can't move the thing
	if r[0] > 0.0:
		var to_aim = G.flat(aim - pos)
		var off = absf(wrapf(atan2(to_aim.x, to_aim.z) - yaw, -PI, PI))
		if off < 0.6:
			r[0] *= _bend_speed()
		r[0] = maxf(r[0], 0.3)
	# whiskers: veer away from walls just ahead
	if r[0] > 0.0:
		var f0 = forward()
		var front = pos + f0 * spec["len"] * 0.5 + Vector3(0, 0.8, 0)
		for side in [-1.0, 1.0]:
			var a = yaw + side * 0.45
			var wd = Vector3(sin(a), 0, cos(a))
			var off = Vector3(f0.z, 0, -f0.x) * side * -spec["wid"] * 0.45
			var wh = G.ray(front + off, front + off + wd * (4.0 + absf(speed) * 0.6), G.L_WORLD)
			if not wh.is_empty():
				# hedges, bushes, fences and saplings it'll just drive through: no swerving for those
				var wc = wh.collider.get_meta("col") if wh.collider.has_meta("col") else null
				if wc != null and _drives_through(wc):
					continue
				r[1] -= side * 0.8
		r[1] = clampf(r[1], -1.0, 1.0)
	# don't drive over friends
	var f = forward()
	var reach_f = spec["len"] + 6.0
	for s in G.soldiers:
		if absf(s.pos.x - pos.x) > reach_f or absf(s.pos.z - pos.z) > reach_f:
			continue
		if s.team == team and s.state == "alive" and s.vehicle == null:
			var rel = G.flat(s.pos - pos)
			var a = rel.dot(f) * signf(r[0] if r[0] != 0.0 else 1.0)
			if a > 0.0 and a < spec["len"] * 0.5 + 5.0 and absf(rel.dot(Vector3(f.z, 0, -f.x))) < spec["wid"] * 0.5 + 0.8:
				# our own men in the way step aside (the driver waits only for you, or a man who can't move)
				if not s.is_player and s.vault == null and not s.prone and s.dragging == null:
					# a man just standing there in the road is told to step out of it
					if s.move_target == null and G.sim_time > s.get_meta("clear_t", -9.0):
						s.set_meta("clear_t", G.sim_time + 4.0)
						var sdir = Vector3(f.z, 0, -f.x) * (1.0 if rel.dot(Vector3(f.z, 0, -f.x)) >= 0.0 else -1.0)
						AI.go_to(s, s.pos + sdir * (spec["wid"] * 0.5 + 3.0), 4.0)
					if true:
						var sd = rel.dot(Vector3(f.z, 0, -f.x))
						s.pos += Vector3(f.z, 0, -f.x) * (1.0 if sd >= 0.0 else -1.0) * 0.07
						s.pos = G.world.push_out_circle(s.pos, 0.33)[0]
					if a < spec["len"] * 0.5 + 1.5:
						zr = 2336
						return [minf(r[0], 0.15), r[1]]
					continue
				# a man who can't move out of the way (lying down, climbing, carrying someone, you): wait a
				# little, then find a way round him rather than sit there for ever
				var fw_t = get_meta("fw_t", 0.0) + dt
				set_meta("fw_t", fw_t)
				if fw_t > 3.0:
					set_meta("fw_t", 0.0)
					_plan_detour()
				zr = 2184
				return [0.0, r[1]]
	# other vehicles (and wrecks) in the way: steer round them; nose to nose, one of them gives way
	var lv = Vector3(cos(yaw), 0, -sin(yaw))
	var dsg = signf(r[0]) if r[0] != 0.0 else 1.0
	var ghost = ghosting()
	for o in G.vehicles:
		if o == self or (o.spec.get("air", false) and o.alt > 3.0):
			continue
		if ghost and o.team == team and not o.dead:
			continue
		var rel = G.flat(o.pos - pos)
		var a2 = rel.dot(f) * dsg
		var lat = rel.dot(lv)
		var reach = (spec["len"] + o.spec["len"]) * 0.5 + 5.0
		var half = (spec["wid"] + o.spec["wid"]) * 0.5 + 1.0
		if a2 > 0.0 and a2 < reach and absf(lat) < half:
			r[1] = clampf(r[1] - signf(lat if lat != 0.0 else 1.0) * 0.9 * dsg, -1.0, 1.0)
			var close = a2 < (spec["len"] + o.spec["len"]) * 0.5 + 1.0
			if close and not o.dead and o.team == team and absf(o.speed) > 0.2:
				var mine = rank()
				var theirs = o.rank()
				# only one that's actually coming at us is worth stopping for; one driving off ahead (or
				# across) we just ease off behind
				var o_to_me = G.flat(pos - o.pos).normalized()
				var coming = o.forward().dot(o_to_me) * signf(o.speed) > 0.3
				var waited: float = get_meta("yield_sum", 0.0)
				if not coming:
					r[0] = minf(absf(r[0]), 0.4) * dsg
				elif waited > 6.0:
					# given way long enough: slip past instead
					set_meta("ghost_t", G.sim_time + 4.0)
					set_meta("yield_sum", 0.0)
				elif theirs > mine or (theirs == mine and get_instance_id() > o.get_instance_id()):
					# the smaller one gives way: nose to nose it backs off a little, either way it waits
					if f.dot(o.forward()) < -0.4 and reverse_t <= 0.0 and yield_t <= 0.0:
						reverse_t = 1.1
					yield_t = 2.5
					r[0] = minf(absf(r[0]), 0.1) * dsg
	if yield_t > 0.0:
		yield_t -= dt
		set_meta("yield_sum", get_meta("yield_sum", 0.0) + dt)
	else:
		set_meta("yield_sum", maxf(0.0, get_meta("yield_sum", 0.0) - dt * 0.5))
	# unstick: if we want to move but aren't, back up for a moment
	if reverse_t > 0.0:
		reverse_t -= dt
		# never back over our own men
		for s2 in G.soldiers:
			if s2.team == team and s2.state != "dead" and s2.vehicle == null:
				var rel2 = G.flat(s2.pos - pos)
				if rel2.dot(f) < 0.0 and rel2.dot(f) > -(spec["len"] * 0.5 + 4.0) and absf(rel2.dot(lv)) < spec["wid"] * 0.5 + 1.0:
					reverse_t = 0.0
					zr = 2236
					return [0.0, r[1]]
		if has_meta("rev_steer") and reverse_t > 0.0:
			zr = 2401
			return [-1.0, get_meta("rev_steer")]
		remove_meta("rev_steer")
		zr = 2403
		return [-1.0, -r[1]]
	if absf(r[0]) > 0.12 and absf(speed) < 0.6 and yield_t <= 0.0:
		stuck_t += dt
		if stuck_t > 1.6:
			stuck_t = 0.0
			stuck_n += 1
			if r[0] < 0.0:
				# backing into something: pull forward on full lock instead and try the turn the other way
				set_meta("leg", 1)
				set_meta("leg_t", G.sim_time + 2.5)
				reverse_t = 0.0
			else:
				_jam_sort(f, lv, dsg)
	else:
		stuck_t = 0.0
	# really wedged (or off the map): slide to the nearest open ground and carry on
	prog_t += dt
	if prog_t > 10.0:
		prog_t = 0.0
		var moved = G.dist2d(pos, prog_p)
		prog_p = pos
		var b = G.world.bounds
		var outside = pos.x < b.position.x or pos.x > b.end.x or pos.z < b.position.y or pos.z > b.end.y
		# sitting still for ten seconds when it means to be going somewhere counts as stuck as well
		if moved < 3.0 and why == "drive" and G.dist2d(goal, pos) > 12.0:
			stuck_n = maxi(stuck_n, 3)
			StuckLog.vehicle(self)
		# creeping back and forth a metre at a time counts as stuck too
		if (moved < 5.0 and stuck_n >= 3) or (outside and moved < 3.0):
			stuck_n = 0
			_unwedge()
			_plan_detour()
			# jammed in with our own vehicles: for a few seconds it slips past them (it can't
			# untangle a knot of lorries by reversing and nosing in again)
			for o in G.vehicles:
				if o != self and o.team == team and not o.dead and G.dist2d(o.pos, pos) < (spec["len"] + o.spec["len"]) * 0.5 + 6.0:
					set_meta("ghost_t", G.sim_time + 6.0)
					G.bal_add("ghost")
					break
		elif moved < 5.0 and stuck_n >= 1:
			_plan_detour()
		elif moved >= 5.0:
			stuck_n = 0
	zr = 2446
	return r

# ---------------------------------------------------------------- the driver's brain
# One decision instead of a pile of rules pulling the wheel different ways. A few times a second the
# driver imagines a handful of ways to drive the next two and a half seconds (flat out, slowly, hard
# over either way, backing up), each as the curve this vehicle would really follow with its own
# turning circle. Any that would hit a wall, a wreck, another vehicle or one of his own men are thrown
# out; of the rest he takes the one that ends up nearest to where he's going, pointing the right way.
static var ARC_DRIVER = true
static var ARC_PROG = true
static var arc_us = 0           # (for the tests: time spent in the driver's thinking, and how many times)
static var arc_n = 0      # judge each way by how far along the path it gets (--arcprog=0: by a point down it, as before)
var arc_t = 0.0

# ---------------------------------------------------------------- supply lorries keep to their line
# A supply or ammunition lorry on a run doesn't pick its way like a tank: it follows the route it was given
# (the right-hand side of the road wherever there is one) like a tram on its rails, slows for bends, and
# stops for anything on its line and waits for it to clear. It never swerves round things, which is where
# nearly all the collisions and wedged lorries came from. Only when something has sat on its line for a
# while (a wreck, a gun parked in the road) does it drive round the ordinary way, then pick its line up again.
var rail_off_t = 0.0
var rail_wait = 0.0
var rail_t = 0.0
var rail_gap = 1e9
var rail_static = false
var rail_parked = false     # what's in the way has stopped there on purpose

func _on_rails() -> bool:
	zr = 2471
	return RAILS and mission != null and mission.get("type", "") == "supply" and (kind == "supplytruck" or kind == "ammotruck") \
		and G.sim_time >= rail_off_t and path.size() > 0 and not ghosting()

static var RAILS = true
static var WATCH = true        # (--watch=0 in the crash test: the lorry watchdog off, to compare)
var rail_man = null
var rail_ask_t = 0.0

# how many metres of its line ahead are clear (and whether what's on it is standing still)
func _rail_look() -> void:
	var W = G.world
	var half_w: float = spec["wid"] * 0.5
	var half_l: float = spec["len"] * 0.5
	var reach = speed * speed / 10.0 + 14.0
	var g: AStarGrid2D = W.vastar
	var use_grid = g.region.size.x == W.VW
	var on_steep = use_grid and W.veh_on_steep(pos.x, pos.z)
	var near_v: Array = []
	for o in G.vehicles:
		if o == self or (o.spec.get("air", false) and o.alt > 3.0) or towing == o:
			continue
		if absf(o.pos.x - pos.x) < reach + 8.0 and absf(o.pos.z - pos.z) < reach + 8.0:
			near_v.append(o)
	var near_s: Array = []
	for o in G.soldiers_near(pos):
		if o.state == "alive" and o.vehicle == null and o.team == team and G.dist2d(o.pos, pos) < reach + 3.0:
			near_s.append(o)
	rail_gap = 1e9
	rail_static = false
	rail_parked = false
	rail_man = null
	var d = half_l + 0.6
	while d < reach + half_l:
		var q = _path_point(d)
		for o in near_v:
			var of: Vector3 = o.forward()
			var ohl: float = maxf(0.0, o.spec["len"] * 0.5 - o.spec["wid"] * 0.5)
			var rr: float = half_w + o.spec["wid"] * 0.5 + 0.45
			for k in [-1.0, 0.0, 1.0]:
				var c: Vector3 = o.pos + of * ohl * k
				var dx = c.x - q.x
				var dz = c.z - q.z
				if dx * dx + dz * dz < rr * rr:
					rail_gap = d - half_l
					rail_static = o.dead or absf(o.speed) < 0.4
					# (one that has stopped there on purpose - unloading, parked, waiting for orders - isn't going to
					# move off: supply lorries sat behind one unloading on the road for half a minute and more)
					rail_parked = o.dead or (absf(o.speed) < 0.4 and str(o.why).begins_with("w"))
					return
		for o in near_s:
			var dx2 = o.pos.x - q.x
			var dz2 = o.pos.z - q.z
			if dx2 * dx2 + dz2 * dz2 < (half_w + 0.55) * (half_w + 0.55):
				rail_gap = d - half_l
				rail_static = o.vel.length() < 0.3
				rail_man = o
				return
		if use_grid and d < 16.0 and d > half_l + 1.5 and W.veh_blocked_at(q.x, q.z, half_w + 0.1, g, true, on_steep):
			rail_gap = d - half_l
			rail_static = true
			return
		d += 1.8

func _rail_drive(final: Vector3, dt: float) -> Array:
	odo += absf(speed) * dt
	while path_i < path.size() - 1 and G.dist2d(path[path_i], pos) < 4.5:
		path_i += 1
	rail_t -= dt
	if rail_t <= 0.0:
		rail_t = 0.13
		_rail_look()
	var aim = _path_point(4.0 + absf(speed) * 0.55)
	var to = G.flat(aim - pos)
	var herr = wrapf(atan2(to.x, to.z) - yaw, -PI, PI)
	var top: float = spec["speed"]
	# slower into a bend, easing down to a stop on the mark, and no faster than it can pull up for what's ahead
	var v_ok = top * clampf(1.0 - absf(herr) * 0.9, 0.3, 1.0)
	v_ok = minf(v_ok, sqrt(2.0 * 3.0 * maxf(G.dist2d(final, pos) - 1.5, 0.0)) + 1.2)
	if rail_gap < 1e8:
		v_ok = minf(v_ok, sqrt(2.0 * 5.0 * maxf(rail_gap - 3.0, 0.0)))
	var held = rail_gap < 3.6
	# (a man of ours standing on the line is asked to step off it, rather than waited for)
	if WATCH and held and rail_man != null and is_instance_valid(rail_man) and rail_wait > 1.0 and G.sim_time > rail_ask_t:
		rail_ask_t = G.sim_time + 3.0
		if rail_man.state == "alive" and not rail_man.is_player and rail_man.move_target == null and rail_man.task != "post":
			var fw = forward()
			var side = Vector3(fw.z, 0, -fw.x)
			if side.dot(rail_man.pos - pos) < 0.0:
				side = -side
			AI.release_cover(rail_man)
			AI.go_to(rail_man, rail_man.pos + side * 4.0, 3.5)
	brake_hard = held and speed > 1.0
	if held and absf(speed) < 0.5:
		rail_wait += dt
	else:
		rail_wait = maxf(0.0, rail_wait - dt * 2.0)
	# something's sat on its line and isn't going anywhere, or the line doubles back behind it: round it
	# the ordinary way for a bit
	if (rail_wait > (1.5 if rail_parked else (5.0 if rail_static else 12.0))) or (absf(herr) > 1.75 and absf(speed) < 1.5):
		rail_off_t = G.sim_time + (14.0 if rail_wait > 1.0 else 6.0)
		rail_wait = 0.0
		arc_t = 0.0
		if absf(herr) <= 1.75:
			_plan_detour()
	var thr = 0.0 if (held or v_ok < 0.35) else clampf(v_ok / top, 0.12, 1.0)
	arc_pick = [thr, clampf(herr * 2.4, -1.0, 1.0)]
	arc_block = 0.0
	zr = 2578
	return [arc_pick[0], arc_pick[1]]

# A supply lorry that hasn't got anywhere: it's taken off its line and left to the ordinary driver, with
# its back-out-and-go-round, for a good while; and if that doesn't shift it either, it's let through
# whatever is holding it. (On its line it would wait for something in the way, be let off for a few
# seconds, come back, and wait again, for ever.)
var sup_p = Vector3.ZERO
var sup_t = 0.0
var sup_lv = 0
func _supply_watch(final: Vector3, dt: float) -> void:
	if mission == null or mission.get("type", "") != "supply" or not WATCH:
		return
	sup_t += dt
	if G.dist2d(pos, sup_p) > 5.0:
		sup_p = pos
		sup_t = 0.0
		sup_lv = 0
	elif sup_t > (14.0 if sup_lv == 0 else 20.0) and G.dist2d(final, pos) > 10.0:
		sup_t = 0.0
		sup_lv += 1
		rail_off_t = G.sim_time + 45.0
		rail_wait = 0.0
		if sup_lv >= 2:
			set_meta("ghost_t", G.sim_time + 9.0)
		_unwedge()
		_plan_detour()

func _arc_wrap(aim: Vector3, final: Vector3, dt: float) -> Array:
	_supply_watch(final, dt)
	if _on_rails():
		prog_t = 0.0
		prog_p = pos
		odo_p = odo         # (else the report's "since its last check" counted everything driven on rails)
		stuck_t = 0.0
		bump_t = 0.0
		zr = 2613
		return _rail_drive(final, dt)
	var t_us = Time.get_ticks_usec()
	var r = _arc_drive(aim, final, dt)
	arc_us += Time.get_ticks_usec() - t_us
	arc_n += 1
	# with infantry, in close country: wait for them to come up, then go in at their pace
	if r[0] > 0.0:
		if G.sim_time < float(get_meta("inf_wait", 0.0)):
			r[0] = 0.0
			prog_t = 0.0
			prog_p = pos
			stuck_t = 0.0
			bump_t = 0.0
			zr = 2623
			return r
		elif G.sim_time < float(get_meta("inf_pace", 0.0)):
			r[0] = minf(r[0], 0.38)
	prog_t += dt
	circ_yaw += absf(wrapf(yaw - circ_last, -PI, PI))
	circ_last = yaw
	if prog_t > 10.0:
		prog_t = 0.0
		# going round in circles: more than a full turn in ten seconds and no nearer the goal. A mark inside
		# its own turning circle can only be orbited (lorries with the wheel hard over went round one for a
		# minute or more, far enough each lap that the check below never saw them as stuck): back straight
		# out, so the mark is in front of it again, and look for the way afresh
		var gd = G.dist2d(goal, pos)
		if circ_yaw > TAU * 1.1 and gd > prog_gd - 6.0 and why == "drive" and gd > 8.0:
			circ_n += 1
			set_meta("circled", int(get_meta("circled", 0)) + 1)
			arc_pick = [-0.7, 0.0]
			arc_hold = 2.2
			arc_t = 0.0
			remove_meta("no_rev_t")
			path_t = 0.0
			if circ_n >= 2:
				circ_n = 0
				StuckLog.vehicle(self)
				_plan_detour()
		elif circ_yaw < TAU * 0.5:
			circ_n = 0
		circ_yaw = 0.0
		# no nearer in half a minute of trying: backing and filling in a street too narrow to turn in, a few
		# metres each way, moves it too far for the check below to call it stuck, and a lorry rocked like
		# that for minutes. It gets the same as a stuck one
		if why == "drive" and gd > 12.0 and gd > prog_gd - 5.0 and G.dist2d(goal, prog_goal) < 10.0:
			noprog_n += 1
			if noprog_n >= 3:
				noprog_n = 0
				StuckLog.vehicle(self)
				G.bal_add("no progress")
				set_meta("noprog_n_total", int(get_meta("noprog_n_total", 0)) + 1)
				_unwedge()
				_plan_detour()
		else:
			noprog_n = 0
		prog_gd = gd
		prog_goal = goal
		var moved_little = G.dist2d(pos, prog_p) < minf(3.0, spec["speed"] * 1.2) and why == "drive" and G.dist2d(goal, pos) > 12.0
		set_meta("prog_last", "moved %.1f m, wheels %.0f m, why %s, goal %.0f m off, unwedged %d" % [G.dist2d(pos, prog_p), odo - odo_p, why, G.dist2d(goal, pos), int(get_meta("unw_n", 0))])
		if moved_little and odo - odo_p < 30.0:
			StuckLog.vehicle(self)
			_unwedge()
			_plan_detour()
			dither_n = 0
		elif moved_little:
			# (going back and forth in the same few metres - a jeep, a half-track and a tank in a knot, each
			# backing and filling for the others - has the wheels turning, so the check above let it be:
			# twice running, it's stuck all the same)
			dither_n += 1
			if dither_n >= 2:
				dither_n = 0
				StuckLog.vehicle(self)
				_unwedge()
				_plan_detour()
		else:
			dither_n = 0
		prog_p = pos
		odo_p = odo
	zr = 2688
	return r
var dither_n = 0
var circ_yaw = 0.0        # how far it has turned since the last check
var circ_last = 0.0
var circ_n = 0
var prog_gd = 0.0         # how far from its goal it was at the last check
var prog_goal = Vector3.ZERO
var noprog_n = 0
var arc_pick: Array = [0.0, 0.0]
var brake_hard = false     # every way on is shut and it's still rolling: stand on the brake
var arc_block = 0.0        # how long every way forward has been shut
var arc_hold = 0.0         # carrying a reverse through, so it doesn't dither

const ARC_FWD = [[1.0, 0.0], [1.0, 0.2], [1.0, -0.2], [1.0, 0.45], [1.0, -0.45], [1.0, 1.0], [1.0, -1.0], [0.4, 0.0], [0.4, 1.0], [0.4, -1.0]]
const ARC_PIVOT = [[0.12, 1.0], [0.12, -1.0]]
const ARC_REV = [[-0.7, 0.0], [-0.7, 1.0], [-0.7, -1.0]]

func _arc_drive(aim: Vector3, final: Vector3, dt: float) -> Array:
	arc_t -= dt
	if arc_hold > 0.0:
		arc_hold -= dt
	if arc_t > 0.0:
		zr = 2710
		return _arc_out(dt)
	arc_t = 0.13
	var W = G.world
	var tracked: bool = spec["tracked"]
	var g: AStarGrid2D = W.tastar if tracked else W.vastar
	# a corner of the path it can already see past is dropped: turning back to touch a point it has
	# cut inside of is how a lorry ends up going round and round one
	if g.region.size.x == W.VW:
		while path_i < path.size() - 1 and G.dist2d(path[path_i], pos) < 16.0 and W._vwalk_line(W.vnav_cell(pos.x, pos.z), W.vnav_cell(path[path_i + 1].x, path[path_i + 1].z), g, not tracked):
			path_i += 1
		if path_i < path.size():
			aim = _pursuit()
	# (boxed in on the map of what's solid, which is coarse, for a second and a half: trust the bumper instead)
	var use_grid = g.region.size.x == W.VW
	var real_only = arc_block >= 2.5
	var on_steep = use_grid and W.veh_on_steep(pos.x, pos.z)
	var half_w: float = spec["wid"] * 0.5
	var half_l: float = spec["len"] * 0.5
	# already pressed up against something (a gun dug in among its sandbags, a lorry parked hard by a
	# wall): the first metre of any move is allowed, or it could never pull clear
	var embedded = use_grid and W.veh_blocked_at(pos.x, pos.z, half_w + 0.2, g, real_only, on_steep)
	# what's about: other vehicles (as a few discs along their length, and where a moving one will be in a
	# second), and our own men on foot
	var obs: Array = []
	var ghost = ghosting()
	for o in G.vehicles:
		if o == self or (o.spec.get("air", false) and o.alt > 3.0):
			continue
		if absf(o.pos.x - pos.x) > 34.0 or absf(o.pos.z - pos.z) > 34.0:
			continue
		var of: Vector3 = o.forward()
		var ohl: float = maxf(0.0, o.spec["len"] * 0.5 - o.spec["wid"] * 0.5)
		# (a bit more room than the bare outline: the discs round off the corners, and passing a wreck at
		# speed with nothing to spare was clipping them)
		var orad: float = o.spec["wid"] * 0.5 + (0.6 if absf(speed) > 4.0 else 0.4)
		if ghost and o.team == team and not o.dead:
			# squeezing past our own after a long jam: it may brush by closer than it should, but it doesn't
			# drive straight through the middle of them (it used to ignore them altogether)
			if absf(o.speed) > 1.0:
				continue
			orad = o.spec["wid"] * 0.28
		for kk in [-1.0, 0.0, 1.0]:
			var q: Vector3 = o.pos + of * ohl * kk
			# (one we're already rubbing against doesn't count, or we could never pull away from it)
			if G.dist2d(q, pos) > half_w + orad + 0.2:
				obs.append([q, orad, not o.dead and o.team == team])
		if absf(o.speed) > 1.0 and not o.dead:
			obs.append([o.pos + of * o.speed * 1.0, orad, true])
			# one coming the other way closes fast: look further down its road
			if of.dot(forward()) < -0.5:
				obs.append([o.pos + of * o.speed * 2.0, orad, true])
	# things it has actually run up against in the last few seconds (a post, a low wall, a stump: whatever
	# the coarse map didn't show)
	for i in range(arc_bumps.size() - 1, -1, -1):
		if G.sim_time > arc_bumps[i][2]:
			arc_bumps.remove_at(i)
		elif G.dist2d(arc_bumps[i][0], pos) > half_w + arc_bumps[i][1] + 0.05:
			# (one it's sitting on top of doesn't count, or a small vehicle is shut in by its own memory)
			obs.append([arc_bumps[i][0], arc_bumps[i][1], false])
	var f0 = forward()
	var men: Array = []
	for s in G.soldiers:
		if absf(s.pos.x - pos.x) > 16.0 or absf(s.pos.z - pos.z) > 16.0:
			continue
		if s.team != team or s.state == "dead" or s.vehicle != null:
			continue
		men.append(s)
		# (a man standing right against the side doesn't shut every way out: only one in the path does)
		# (and after a wait for them, our own men don't shut it at all: it edges through at a crawl and they
		# are bundled out of the way, as they always are, never run down. Jeeps sat among eight of their
		# own infantry for half a minute, waiting for men who were busy fighting to step aside)
		if G.dist2d(s.pos, pos) > half_w + 0.8 and G.sim_time >= float(get_meta("men_pass_t", 0.0)):
			obs.append([s.pos, 0.55, true])
	var b: Rect2 = W.bounds
	var inside_map = b.has_point(Vector2(pos.x, pos.z))
	var start_solid = use_grid and g.is_point_solid(W.vnav_cell(pos.x, pos.z))
	var turn: float = spec["turn"]
	var cands: Array = ARC_FWD.duplicate()
	var spins = tracked or kind == "atgun"      # (a gun's crew swing it round by the trail where it stands)
	if spins:
		cands.append_array(ARC_PIVOT)
	cands.append_array(ARC_REV)
	var best = null
	var bs = -1e9
	var H = 0.3
	# where it's making for: a point well down the path (as far as it could get in a couple of seconds),
	# and the nearer point the path runs through on the way
	var far: Vector3 = _path_point(clampf(spec["speed"] * 2.0, 10.0, 26.0)) if path_i < path.size() else final
	# (but one it can see: a point well down a path that bends round the end of a bank or a building is
	# on the far side of it, and aiming at that drags the nose into the bank - a jeep sent round the end
	# of one went back and forth and round and round in front of it for a minute. The look is cut back
	# until the way to it is open)
	if use_grid and path_i < path.size():
		var look = clampf(spec["speed"] * 2.0, 10.0, 26.0)
		var pc = W.vnav_cell(pos.x, pos.z)
		while look > 5.0 and not W._vwalk_line(pc, W.vnav_cell(far.x, far.z), g, false):
			look *= 0.65
			far = _path_point(look)
	# on a road: keep to the right-hand side of it
	var lane: Array = []
	if not W.roads.is_empty() and G.dist2d(final, pos) > 18.0:
		var tf = G.flat(far - pos)
		if tf.length() > 3.0:
			tf = tf.normalized()
			far = W.lane_point(far, tf, half_w)
			aim = W.lane_point(aim, tf, half_w)
			lane = W.lane_of(pos, tf, half_w)
	var lane_x: bool = lane[0] if not lane.is_empty() else true
	# the path ahead as a string of points a metre and a half apart, each with how far along it is and which
	# way the path runs there. Each way it might drive is judged by the furthest point along this it ends up
	# beside, less how far off to the side of it it is. (It was judged by how near it came to one point a
	# little way down the path - cut back to one it could see, which in a street could be 4 m off - and how
	# well it pointed at that point at the end. Flat out, every way went past that point and finished
	# facing away from it, so a crawl scored best: lorries and tanks went down open streets at a walk, and
	# took two and more times as long as they needed to get anywhere)
	var pp: Array = []
	if ARC_PROG and path_i < path.size():
		var reach = spec["speed"] * 2.4 + 8.0
		var prev = pos
		var acc = 0.0
		var carry = 0.0
		for i in range(path_i, path.size()):
			var q: Vector3 = path[i]
			var seg = G.dist2d(prev, q)
			if seg < 0.01:
				continue
			var dirq = G.flat(q - prev) / seg
			var s = carry
			while s < seg and acc + s <= reach:
				pp.append([prev + dirq * s, acc + s, dirq])
				s += 1.5
			carry = s - seg
			acc += seg
			prev = q
			if acc > reach:
				break
		if acc <= reach and not pp.is_empty():
			pp.append([prev, acc, pp[pp.size() - 1][2]])
	var d0 = G.dist2d(far, pos)
	var to0 = G.flat(far - pos)
	var herr = absf(wrapf(atan2(to0.x, to0.z) - yaw, -PI, PI))
	# (straight back into reverse only if the last one swung the nose round usefully: a turn in a tight
	# place takes a few goes, rocking on the spot is something else)
	# (how far the nose is off the way the path sets out: what a turn in a tight place has to put right)
	var to_n = G.flat(aim - pos)
	var herr_n = absf(wrapf(atan2(to_n.x, to_n.z) - yaw, -PI, PI)) if to_n.length() > 1.0 else herr
	var rev_ok = G.sim_time >= get_meta("no_rev_t", 0.0) or herr_n < float(get_meta("rev_herr", 9.0)) - 0.35
	var dbg: Array = []
	# a point inside its own turning circle can't be driven to at this speed, only orbited: slow down
	# (the circle shrinks), and if it's inside even the tightest circle, that's a job for reverse
	var rt0 = Vector3(f0.z, 0, -f0.x)
	var side0 = 1.0 if to0.dot(rt0) >= 0.0 else -1.0
	var r_now = maxf(absf(speed), 4.0) / maxf(turn, 0.1)
	var r_min = 4.0 / maxf(turn, 0.1)
	var no_fast = not spins and herr > 0.5 and G.dist2d(pos + rt0 * side0 * r_now, far) < r_now * 0.95
	var tight = not spins and herr > 0.8 and G.dist2d(pos + rt0 * side0 * r_min, far) < r_min * 0.9
	var fwd_best = -1e9
	var best_hit = 1e9         # how far along the chosen way before it would run into something
	var rev_best = -1e9
	var rev_cd = null
	var queued = false     # a way on is shut only by one of our own vehicles or men, who'll move
	for cd in cands:
		var thr: float = cd[0]
		var st: float = cd[1]
		if no_fast and thr > 0.9:
			continue
		var top: float = spec["speed"] if thr >= 0.0 else spec["rev"]
		var sp: float = speed
		var y: float = yaw
		var p: Vector3 = pos
		var free = 2.4
		var lat_e = pos.z if lane_x else pos.x
		var by_mover = false
		var dmin = d0
		var tmin = 0.0
		var nmin = 1e9
		var trav = 0.0
		var pbest = -1e9       # the most made along the path at any moment on the way (less how far off it)
		var phead = 1.0        # and how it was pointing then
		var pk = 0
		var npp = pp.size() if thr > 0.0 else 0
		for i in range(8):
			var tgt = thr * top
			if signf(tgt) != signf(sp) and absf(sp) > 0.3:
				sp = move_toward(sp, 0.0, 12.0 * H)
			elif absf(sp) > absf(tgt) + 0.5:
				sp = move_toward(sp, tgt, maxf(spec["accel"], 5.5) * H)
			else:
				sp = move_toward(sp, tgt, spec["accel"] * H)
			trav += absf(sp) * H
			var tk = 1.0 if spins else clampf(absf(sp) / 4.0, 0.0, 1.0)
			y += st * turn * tk * (-1.0 if sp < -0.1 else 1.0) * H
			var fw = Vector3(sin(y), 0, cos(y))
			p += fw * sp * H
			var lead = p + fw * half_l * 0.7 * (1.0 if sp >= 0.0 else -1.0)
			var hit = false
			if use_grid and not (embedded and i < 3):
				if W.veh_blocked_at(lead.x, lead.z, half_w + 0.2, g, real_only, on_steep) or W.veh_blocked_at(p.x, p.z, half_w + 0.2, g, real_only, on_steep):
					hit = true
			if not hit and inside_map and not b.has_point(Vector2(lead.x, lead.z)) and b.has_point(Vector2(final.x, final.z)):
				hit = true
			if not hit:
				# (nose, middle and tail: on a turn the back end swings out, and it was clipping what the
				# front had cleared)
				var tail = p - fw * half_l * 0.7 * (1.0 if sp >= 0.0 else -1.0)
				var check_tail = half_l > half_w * 1.6 and absf(st) > 0.1 and i >= 1
				for ob in obs:
					var op: Vector3 = ob[0]
					var rr: float = half_w + ob[1]
					var dx = op.x - lead.x
					var dz = op.z - lead.z
					if dx * dx + dz * dz < rr * rr:
						hit = true
						by_mover = ob[2]
						break
					dx = op.x - p.x
					dz = op.z - p.z
					if dx * dx + dz * dz < rr * rr:
						hit = true
						by_mover = ob[2]
						break
					if check_tail:
						dx = op.x - tail.x
						dz = op.z - tail.z
						rr -= 0.25
						if dx * dx + dz * dz < rr * rr:
							hit = true
							by_mover = ob[2]
							break
			if hit:
				free = i * H
				break
			if i == 2:
				lat_e = p.z if lane_x else p.x
			if npp >= 2 and i % 2 == 1:
				# (the nearest of the points along the path, looked for a little way either side of the last one;
				# every other step is plenty)
				var db = 1e9
				var kb = pk
				for k in range(maxi(0, pk - 3), mini(npp, pk + 9)):
					var q: Vector3 = pp[k][0]
					var dd = (q.x - p.x) * (q.x - p.x) + (q.z - p.z) * (q.z - p.z)
					if dd < db:
						db = dd
						kb = k
				pk = kb
				var pv = float(pp[kb][1]) - sqrt(db) - (i + 1) * H * 0.3
				if pv > pbest:
					pbest = pv
					var tdir: Vector3 = pp[kb][2]
					phead = cos(wrapf(atan2(tdir.x, tdir.z) - y, -PI, PI))
			var df = G.dist2d(far, p)
			if df < dmin - 0.01:
				dmin = df
				tmin = (i + 1) * H
			nmin = minf(nmin, G.dist2d(aim, p))
		# something in the way further on, and it's going too fast to stop short of it: that way's shut too
		# (it used to count a way as open until the thing was three-quarters of a second off, far too late
		# for a lorry doing forty)
		if free < 2.4 and thr > 0.0 and speed > 2.5 and trav < speed * speed / 20.0 + 1.6:
			if by_mover:
				queued = true
			if StuckLog.dump:
				dbg.append("%.1f/%.1f:B%.1f" % [thr, st, free])
			continue
		if free < 0.75 and absf(thr) >= 0.2:
			if by_mover and thr > 0.0:
				queued = true
			if StuckLog.dump:
				dbg.append("%.1f/%.1f:X%.1f" % [thr, st, free])
			continue
		# how much nearer it gets (and how soon), how well it's pointing when it's done, how close it
		# keeps to the path, and how much room it has
		var to_far = G.flat(far - p)
		var head = cos(wrapf(atan2(to_far.x, to_far.z) - y, -PI, PI)) if to_far.length() > 2.0 else 1.0
		var sc = (d0 - dmin) - tmin * 0.3 + head * 3.0 - minf(nmin, 8.0) * 0.4 - (2.4 - free) * 2.0
		if npp >= 2 and pbest > -1e8:
			sc = pbest * 0.6 + phead * 3.0 - (2.4 - free) * 2.0
		if not lane.is_empty() and thr > 0.0:
			# (judged a second in, not at the end: a small pull to the right now, straightened up after)
			sc -= minf(absf(lat_e - lane[1]), 6.0) * 1.4
		if absf(thr - arc_pick[0]) < 0.05 and absf(st - arc_pick[1]) < 0.05:
			sc += 1.0
		if StuckLog.dump:
			dbg.append("%.1f/%.1f:%.1f(f%.1f)" % [thr, st, sc, free])
		if thr < 0.0:
			# backing up is judged on where it leaves the nose pointing and the room behind, not on ground made
			var to_a = G.flat(aim - p)
			var head_n = cos(wrapf(atan2(to_a.x, to_a.z) - y, -PI, PI)) if to_a.length() > 1.0 else head
			sc = head_n * 3.0 - (2.4 - free) * 2.0 + (1.0 if absf(st - arc_pick[1]) < 0.05 and arc_pick[0] < 0.0 else 0.0)
			if sc > rev_best:
				rev_best = sc
				rev_cd = cd
			continue
		if sc > fwd_best:
			fwd_best = sc
			best = cd
			best_hit = trav if free < 2.4 else 1e9
	# backing up is for when going forward gets it nowhere: every way on is shut, or the best of them
	# leaves it pointing the wrong way with no ground made (a turn there's no room for). Once started
	# it's carried through, and it doesn't go straight back into reverse after
	bs = fwd_best
	if rev_cd != null:
		if arc_hold > 0.0 and arc_pick[0] < 0.0:
			best = rev_cd
			bs = rev_best
		elif arc_pick[0] < 0.0 and herr > 1.6 and (best == null or fwd_best < -1.5) and not queued:
			# backing out of somewhere there's no room to turn in (a street, a yard): keep backing
			# until there is
			best = rev_cd
			bs = rev_best
		elif best == null and (queued or arc_block < 0.7) and arc_block < 3.0:
			pass      # held up behind our own (or only just stopped): wait a moment, don't back away and come again
		# (but not for ever: men standing about the HQ counted as traffic that would clear, and lorries
		# and jeeps sat nose-in against the buildings there for minutes with room to back out behind them)
		elif rev_ok and (best == null or ((fwd_best < -1.5 or tight) and rev_best > fwd_best + 1.0 and absf(speed) < 3.5)):
			best = rev_cd
			bs = rev_best
	# (backing up is the better move but it's going too fast to: it pulls up first. A jeep sent to a mark
	# round the end of a steep bank went round and round in front of it for a minute at 20 km/h, reverse
	# scoring best every time and never allowed because it never slowed below 3.5 m/s)
	var slow_for_rev = rev_cd != null and best != null and best[0] > 0.0 and rev_ok and not queued and arc_hold <= 0.0 \
		and (fwd_best < -1.5 or tight) and rev_best > fwd_best + 1.0 and absf(speed) >= 3.5
	# our own men in the road are told to clear it
	for s in men:
		var rel = G.flat(s.pos - pos)
		var ahead = rel.dot(f0) * (1.0 if speed >= -0.1 else -1.0)
		var lat = rel.dot(Vector3(f0.z, 0, -f0.x))
		if ahead > 0.0 and ahead < half_l + 7.0 and absf(lat) < half_w + 1.0 and not s.is_player and s.vault == null and not s.prone and s.dragging == null:
			if s.move_target == null and G.sim_time > s.get_meta("clear_t", -9.0):
				s.set_meta("clear_t", G.sim_time + 4.0)
				AI.go_to(s, s.pos + Vector3(f0.z, 0, -f0.x) * (1.0 if lat >= 0.0 else -1.0) * (half_w + 3.0), 4.0)
	if StuckLog.dump:
		if G.sim_time > float(get_meta("tr_t", 0.0)):
			set_meta("tr_t", G.sim_time + 1.0)
			var tr: Array = get_meta("trail", [])
			tr.append("(%.0f,%.0f|%s%.0f)" % [pos.x, pos.z, why.substr(0, 2), G.dist2d(goal, pos)])
			if tr.size() > 14:
				tr.pop_front()
			set_meta("trail", tr)
		set_meta("arc_dbg", "herr=%.1f d0=%.0f obs=%d men=%d grid=%s | %s" % [herr, d0, obs.size(), men.size(), str(use_grid), " ".join(dbg)])
	# no way on, close to where it's going: near enough will do (the parking rules take it from there)
	if (best == null or best[0] < 0.0) and G.dist2d(final, pos) < 22.0:
		stuck_n = maxi(stuck_n, 1)
	brake_hard = (best == null and absf(speed) > 1.0) or slow_for_rev
	if best == null and queued and not men.is_empty():
		set_meta("q_wait", float(get_meta("q_wait", 0.0)) + 0.13)
		if float(get_meta("q_wait")) > 3.0:
			set_meta("q_wait", 0.0)
			set_meta("men_pass_t", G.sim_time + 5.0)
			arc_t = 0.0
			G.bal_add("eased through own men")
	elif best != null:
		set_meta("q_wait", 0.0)
	if best == null:
		# every way is shut: stop, and if it stays shut find another way round. One of our own parked in
		# the road is asked to pull over; only after a long wait does it squeeze by regardless
		arc_block += 0.13
		arc_pick = [0.0, 0.0]
		if arc_block > 2.0 and int(arc_block / 0.13) % 16 == 0:
			_plan_detour()
			_ask_way()
		if arc_block > 7.0:
			for o in G.vehicles:
				if o != self and o.team == team and not o.dead and G.dist2d(o.pos, pos) < (spec["len"] + o.spec["len"]) * 0.5 + 5.0:
					set_meta("ghost_t", G.sim_time + 4.0)
					G.bal_add("ghost")
					arc_block = 0.0
					break
		zr = 3026
		return _arc_out(dt)
	if best[0] > 0.0:
		arc_block = maxf(0.0, arc_block - 0.26)
	elif best[0] < 0.0:
		if arc_hold <= 0.0 and arc_pick[0] >= 0.0:
			arc_hold = 2.4 if herr_n > 1.2 else 1.6
			set_meta("no_rev_t", G.sim_time + 4.0)
			set_meta("rev_herr", herr_n)
	arc_pick = [best[0], best[1]]
	if slow_for_rev:
		arc_pick[0] = 0.0
	# the way it's taking runs into something further on: no faster than it can pull up short of it
	if best[0] > 0.0 and best_hit < 1e8:
		var v_ok = sqrt(2.0 * 5.0 * maxf(best_hit - 2.5, 0.3))
		arc_pick[0] = minf(arc_pick[0], maxf(0.22, v_ok / maxf(spec["speed"], 1.0)))
	# slipping past our own in a jam is done at a crawl, not a run
	if best[0] > 0.0 and (ghost or G.sim_time < float(get_meta("men_pass_t", 0.0))):
		arc_pick[0] = minf(arc_pick[0], 0.3)
	# nearly there: ease off so it stops on the mark instead of overshooting and turning back
	var dfin = G.dist2d(final, pos)
	if dfin < 7.0 and arc_pick[0] > 0.0:
		arc_pick[0] = minf(arc_pick[0], maxf(0.35, dfin / 7.0))
	zr = 3048
	return _arc_out(dt)

var arc_bumps: Array = []     # [where, radius, until]
var zr = 0                    # (for the watchdog: which early stop in _ai_drive it last took)
var drive_n = 0               # (for the watchdog: how many times the driver thought since the last trail sample)
var _drive_flip = false
var _drive_t = -9.0
var odo = 0.0                 # ground covered (a wide turn that comes back on itself isn't being stuck)
var odo_p = 0.0
var bump_t = 0.0

func _arc_out(dt: float) -> Array:
	var r = [arc_pick[0], arc_pick[1]]
	odo += absf(speed) * dt
	# foot down and going nowhere: it's up against something. Remember where, so the next look at the
	# ways on steers round it (or backs off it) instead of pushing at it
	var top_now: float = (spec["speed"] if r[0] > 0.0 else spec["rev"]) * absf(r[0])
	if absf(r[0]) > 0.3 and absf(speed) < minf(1.0, top_now * 0.3) and fuel > 0.0 and not tracks_broken:
		bump_t += dt
		if bump_t > 1.1:
			bump_t = 0.0
			var sg = 1.0 if r[0] > 0.0 else -1.0
			arc_bumps.append([pos + forward() * sg * (spec["len"] * 0.5 + 0.9), clampf(spec["len"] * 0.5 + 0.8 - spec["wid"] * 0.5, 0.35, 1.0), G.sim_time + 9.0])
			if arc_bumps.size() > 6:
				arc_bumps.pop_front()
			remove_meta("no_rev_t")
			arc_hold = 0.0
			arc_t = 0.0
	else:
		bump_t = 0.0
	# wants to move and isn't: that's stuck (the ten-second check below does the rest)
	if absf(r[0]) > 0.12 and absf(speed) < 0.5:
		stuck_t += dt
		if stuck_t > 2.0:
			stuck_t = 0.0
			stuck_n += 1
	else:
		stuck_t = 0.0
	zr = 3083
	return r

var stuck_n = 0

# one of our own standing in the road ahead with its driver aboard and nowhere it has to be: ask it to pull over
func _ask_way() -> void:
	var f = forward()
	var lv = Vector3(f.z, 0, -f.x)
	var blk = null
	var bd = 1e9
	for o in G.vehicles:
		if o == self or o.dead or o.team != team or (o.spec.get("air", false) and o.alt > 3.0) or o.spec.get("static", false):
			continue
		var rel = G.flat(o.pos - pos)
		var a2 = rel.dot(f)
		if a2 > -1.0 and a2 < (spec["len"] + o.spec["len"]) * 0.5 + 6.0 and absf(rel.dot(lv)) < (spec["wid"] + o.spec["wid"]) * 0.5 + 1.5 and rel.length() < bd:
			bd = rel.length()
			blk = o
	if blk == null or blk.driver() == null or absf(blk.speed) > 0.3 or blk.mission != null or G.sim_time < blk.detour_t:
		return
	if blk.cmd != null and G.dist2d(blk.cmd, blk.pos) > 5.0:
		return
	var bl = Vector3(cos(blk.yaw), 0, -sin(blk.yaw))
	var push = bl * (signf(G.flat(blk.pos - pos).dot(bl)) if absf(G.flat(blk.pos - pos).dot(bl)) > 0.3 else 1.0)
	blk.detour = G.main._free_spot(blk.pos + push * (blk.spec["wid"] + 5.0) + blk.forward() * 4.0)
	blk.detour_t = G.sim_time + 8.0
	blk.path_t = 0.0

func ghosting() -> bool:
	return has_meta("ghost_t") and G.sim_time < float(get_meta("ghost_t"))

# stuck against another vehicle: sort it out between the two instead of both backing up and nosing in
# again together. A parked one with a driver shuffles out of the road; of two that both want to move,
# the smaller backs off at an angle while the bigger waits; a wreck or an empty truck gets driven round.
func _jam_sort(f: Vector3, lv: Vector3, dsg: float) -> void:
	var blk = null
	var bd = 1e9
	for o in G.vehicles:
		if o == self or (o.spec.get("air", false) and o.alt > 3.0):
			continue
		var rel = G.flat(o.pos - pos)
		var a2 = rel.dot(f) * dsg
		var lat = rel.dot(lv)
		if a2 > -1.0 and a2 < (spec["len"] + o.spec["len"]) * 0.5 + 3.0 and absf(lat) < (spec["wid"] + o.spec["wid"]) * 0.5 + 1.2 and rel.length() < bd:
			bd = rel.length()
			blk = o
	if blk == null:
		reverse_t = 1.4
		return
	# second time jammed against one of our own: just slip past it (two lorries can back and nose in
	# at each other for ever)
	if blk.team == team and not blk.dead and stuck_n >= 2:
		set_meta("ghost_t", G.sim_time + 5.0)
		G.bal_add("ghost")
		return
	var rel_b = G.flat(blk.pos - pos)
	var away_side = -signf(rel_b.dot(lv)) if absf(rel_b.dot(lv)) > 0.2 else (1.0 if get_instance_id() % 2 == 0 else -1.0)
	var drv = blk.driver()
	var idle = drv != null and not blk.dead and blk.team == team and absf(blk.speed) < 0.3 and blk.mission == null and (blk.cmd == null or G.dist2d(blk.cmd, blk.pos) < 5.0) and not blk.spec.get("static", false)
	if idle:
		# the parked one moves over to let us by
		var bl = Vector3(cos(blk.yaw), 0, -sin(blk.yaw))
		var push = bl * (signf(G.flat(blk.pos - pos).dot(bl)) if absf(G.flat(blk.pos - pos).dot(bl)) > 0.3 else 1.0)
		var spot = G.main._free_spot(blk.pos + push * (blk.spec["wid"] + 5.0) + blk.forward() * 4.0)
		blk.detour = spot
		blk.detour_t = G.sim_time + 8.0
		blk.path_t = 0.0
		yield_t = 2.5
		return
	if blk.dead or drv == null or blk.team != team or blk.spec.get("static", false):
		# nothing that will move: back off a touch and go round it
		reverse_t = 1.2
		set_meta("rev_steer", -away_side * dsg)
		_plan_detour()
		return
	var mine = rank()
	var theirs = blk.rank()
	if theirs > mine or (theirs == mine and get_instance_id() > blk.get_instance_id()):
		reverse_t = 2.2
		set_meta("rev_steer", -away_side * dsg)     # backing up with the wheel over opens a gap beside him
		blk.yield_t = 0.0
		blk.stuck_t = 0.0
	else:
		yield_t = 1.8          # the other one is clearing out of our way

var hold_mode = ""         # "", "back", "hold", "there": which side of each line we were on last
var may_enter = true
var enter_t = 0.0
var prog_t = 0.0
var prog_p = Vector3.ZERO

# boxed in (a narrow street, a jam, a wreck): try another way for a while, through open ground to one side;
# and troops in the back get out and carry on on foot rather than sit in a jam
var detour = null
var detour_t = 0.0

func _plan_detour() -> void:
	var to = G.flat(goal - pos)
	if to.length_squared() < 1.0:
		to = forward()
	to = to.normalized()
	var best = null
	for k in range(16):
		var a = (0.9 + 0.25 * k) * (1.0 if k % 2 == 0 else -1.0)
		var q = pos + to.rotated(Vector3.UP, a) * (18.0 + 2.0 * k)
		if G.world.inside_any(q.x, q.z, spec["wid"] * 0.8) or G.world.in_water(q.x, q.z):
			continue
		var b = G.world.bounds
		if q.x < b.position.x + 8.0 or q.x > b.end.x - 8.0 or q.z < b.position.y + 8.0 or q.z > b.end.y - 8.0:
			continue
		best = q
		break
	if best != null:
		detour = best
		detour_t = G.sim_time + 14.0
		path_t = 0.0
	if mission == null and kind != "ambulance":
		for i in range(1, seats.size()):
			var ps = seats[i]
			if ps != null and is_instance_valid(ps) and spec["seats"][i]["role"] == "pass" and not ps.is_player:
				ps.dismount(false)
				ps.no_board_t = G.sim_time + 30.0

func _unwedge() -> void:
	var b = G.world.bounds
	var best = null
	var c = Vector3(clampf(pos.x, b.position.x + 6.0, b.end.x - 6.0), 0, clampf(pos.z, b.position.y + 6.0, b.end.y - 6.0))
	# look first in the direction it's trying to go (straight on, then fanning out to either side), so
	# it comes out past whatever had it pinned instead of back where it started
	var to = G.flat(goal - pos)
	var ga = atan2(to.z, to.x) if to.length_squared() > 1.0 else randf() * TAU
	for k in range(36):
		var fan = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, PI][k % 8]
		var a = ga + fan if k < 32 else randf() * TAU
		var q = c + Vector3(cos(a), 0, sin(a)) * (4.0 + (k / 8) * 3.0)
		var clear = not G.world.inside_any(q.x, q.z, spec["wid"] * 0.6) and not G.world.in_water(q.x, q.z)
		# the whole length has to fit there, not just the middle
		if clear:
			var fq = Vector3(cos(a), 0, sin(a))
			for e in [-0.45, 0.45]:
				var qq = q + fq * spec["len"] * e
				if G.world.inside_any(qq.x, qq.z, spec["wid"] * 0.5):
					clear = false
		for o in G.vehicles:
			if o != self and G.dist2d(o.pos, q) < (spec["len"] + o.spec["len"]) * 0.5 + 1.0:
				clear = false
		if clear and q.x > b.position.x + 4.0 and q.x < b.end.x - 4.0 and q.z > b.position.y + 4.0 and q.z < b.end.y - 4.0:
			best = q
			break
	if best == null:
		set_meta("unw_fail", int(get_meta("unw_fail", 0)) + 1)
		return
	set_meta("unw_n", int(get_meta("unw_n", 0)) + 1)
	var fa = G.flat(goal - best)
	if fa.length_squared() > 1.0:
		yaw = atan2(fa.x, fa.z)
	pos = Vector3(best.x, _ground(best.x, best.z), best.z)
	speed = 0.0
	G.bal_add("unwedge")
	path = []
	path_t = 0.0
	_place(0.0)

func _mission_target(dt: float):
	var m = mission
	if m.get("type", "") == "escort":
		m["go_t"] = m.get("go_t", 0.0) + dt
		return Modes.escort_target(self, m)
	if m.get("type", "") == "route":
		return Scripted.route_target(self, m)
	if m.get("type", "") == "ferry":
		return Ferry.target(self, dt)
	if spec.get("boat", false) and m["stage"] == 0 and (absf(speed) < 0.3 and G.dist2d(pos, m["drop"]) < 40.0 and m.get("go_t", 0.0) > 6.0):
		m["drop"] = pos     # beached short of the mark: unload here
	m["go_t"] = m.get("go_t", 0.0) + dt
	if spec.get("boat", false) and ramp != null:
		ramp.rotation.x = lerpf(ramp.rotation.x, 1.3 if m["stage"] == 1 else 0.0, dt * 3.0)
	# held up on the way (traffic, wrecks, a blocked road) or taking far too long: everyone out here
	if m["stage"] == 0 and not spec.get("air", false) and not spec.get("boat", false) and m.get("type", "") != "supply":
		if absf(speed) < 0.5:
			m["slow_t"] = m.get("slow_t", 0.0) + dt
		else:
			m["slow_t"] = maxf(0.0, m.get("slow_t", 0.0) - dt * 0.5)
		if (m["slow_t"] > 6.0 and m["go_t"] > 8.0) or m["go_t"] > 110.0:
			m["drop"] = pos
	if m["stage"] == 0 and m.get("type", "") == "supply":
		if absf(speed) < 0.5:
			m["slow_t"] = m.get("slow_t", 0.0) + dt
		else:
			m["slow_t"] = maxf(0.0, m.get("slow_t", 0.0) - dt * 0.5)
		if m["slow_t"] > 7.0 and G.dist2d(pos, m["drop"]) < 30.0:
			m["drop"] = pos
	if m["stage"] == 0:
		var inb: Rect2 = G.world.bounds.grow(-10.0)
		if not inb.has_point(Vector2(m["drop"].x, m["drop"].z)):
			# a drop point out past the edge (stuck coming in): bring it inside the map
			m["drop"] = G.main._free_spot(Vector3(clampf(m["drop"].x, inb.position.x, inb.end.x), 0, clampf(m["drop"].z, inb.position.y, inb.end.y)))
		var dd = G.dist2d(pos, m["drop"])
		if (dd < 6.0 or (dd < 11.0 and _off_nose(m["drop"]) > 1.0)) and G.world.bounds.grow(-6.0).has_point(Vector2(pos.x, pos.z)):
			if absf(speed) > 0.4 and not spec.get("air", false):
				return null          # roll to a stop before anyone gets out
			m["stage"] = 1
			m["wait"] = 5.0
			if m.get("type", "") == "supply":
				var st = m["site"]
				if st != null and not st["dead"] and st.get("ammo") != null:
					st["ammo"]["stock"] = minf(160.0, st["ammo"]["stock"] + 100.0)
					if has_meta("cargo"):
						get_meta("cargo").visible = false
					m["wait"] = 6.0
					G.ui.radio(team, "Supplies delivered to the %s" % st["name"])
				if m.get("fleet", false) and team < Logistics.delivered.size():
					Logistics.delivered[team] += 1
				if m.get("pts", 0) > 0 and st != null and not st["dead"]:
					Support._pay(team, m["pts"])
					G.ui.radio(team, "Convoy got through: +%d supply" % m["pts"])
					m["pts"] = 0
					if has_meta("cargo"):
						get_meta("cargo").visible = false
			for i in range(1, seats.size()):
				var s = seats[i]
				if s != null and is_instance_valid(s):
					s.dismount(false)
			if driver() != null:
				G.fx.callout(driver(), ["Everybody out!", "Go, go, go!", "Unload!"])
			return null
		return m["drop"]
	if m["stage"] == 1:
		m["wait"] -= dt
		if m["wait"] <= 0.0:
			m["stage"] = 2
		return null
	# a supply truck of the fleet goes back to HQ to load up again
	if m.get("fleet", false):
		if G.dist2d(pos, m["exit"]) < 8.0 or (G.dist2d(pos, m["exit"]) < 13.0 and _off_nose(m["exit"]) > 1.0):
			Logistics.arrived_home(self)
			return null
		return m["exit"]
	# heading home: once it's well clear (or stuck, or taking too long) it simply drives off the map
	m["exit_t"] = m.get("exit_t", 0.0) + dt
	if absf(speed) < 0.5:
		m["xslow"] = m.get("xslow", 0.0) + dt
	else:
		m["xslow"] = 0.0
	# gone once it's off the edge of the map; if it's stuck on the way, only once nobody's watching
	var cam = get_viewport().get_camera_3d()
	var unseen = cam == null or cam.global_position.distance_to(pos) > 150.0 or (-cam.global_transform.basis.z).dot((pos - cam.global_position).normalized()) < 0.2
	var bb: Rect2 = G.world.bounds
	var ex: Vector3 = m["exit"]
	var edge_in = Vector3(clampf(ex.x, bb.position.x + 4.0, bb.end.x - 4.0), ex.y, clampf(ex.z, bb.position.y + 4.0, bb.end.y - 4.0))
	var edge_d = minf(minf(pos.x - bb.position.x, bb.end.x - pos.x), minf(pos.z - bb.position.y, bb.end.y - pos.z))
	var at_edge = edge_d < 14.0
	if Reinforce.outside_map(pos, 6.0) or G.dist2d(pos, m["exit"]) < 6.0 or ((m["exit_t"] > 60.0 or m["xslow"] > 8.0) and unseen) or (at_edge and m["xslow"] > 4.0) or m["exit_t"] > 150.0:
		var d = driver()
		remove()
		if d != null and is_instance_valid(d):
			G.soldiers.erase(d)
			d.queue_free()
		return null
	# out to the edge by the way the map allows, then straight off it
	if G.dist2d(pos, edge_in) > 10.0 and not at_edge:
		return edge_in
	return m["exit"]

# ---------------------------------------------------------------- back to her once it's quiet
# A crew that got out of a vehicle that was stuck, badly holed or on fire - but not destroyed - goes back to it
# once nothing heavy has hit her for 25 s and the fire is out: the ones still alive, close by (70 m) and not in
# a fight of their own walk back, patch her up for a few seconds (the track back on, the tyres, enough of the
# damage to move) and climb back in (AI.decide's "recrew").
func _note_crew() -> void:
	var c = []
	for s in seats:
		if s != null and is_instance_valid(s) and not s.is_player:
			c.append(s)
	set_meta("bail_crew", c)

func _recrew_check() -> void:
	if not bailed or dead or burning or not has_meta("bail_crew") or G.sim_time - heavy_t < 25.0 or G.sim_time < float(get_meta("recrew_cd", 0.0)):
		return
	set_meta("recrew_cd", G.sim_time + 1.5)
	var any = false
	for c in get_meta("bail_crew"):
		if not is_instance_valid(c) or c.state != "alive" or c.is_player or c.vehicle != null or c.broken:
			continue
		any = true
		# (an enemy in sight far off doesn't keep him from it: in the first test run not one crew went back,
		# every man of them having somebody in view somewhere)
		if c.task == "recrew" or G.dist2d(c.pos, pos) > 70.0:
			continue
		if c.vis_t != null and is_instance_valid(c.vis_t) and c.vis_t.state != "dead" \
				and (G.dist2d(c.vis_t.pos, c.pos) < 45.0 or G.dist2d(c.vis_t.pos, pos) < 45.0):
			continue
		Tactics.events["recrew_go"] = int(Tactics.events.get("recrew_go", 0)) + 1
		AI.release_cover(c)
		c.task = "recrew"
		c.board_target = self
		c.no_board_t = 0.0
		c.remove_meta("recrew_t")
		AI.go_to(c, pos + G.flat(c.pos - pos).normalized() * (spec["wid"] * 0.5 + 1.2), 4.8)
		if randf() < 0.5:
			G.fx.callout(c, ["It's gone quiet, back to the tank!", "She's not finished, let's get her going!", "Back to the wagon!"])
	if not any:
		remove_meta("bail_crew")

# ---------------------------------------------------------------- engine fires and bailing out
var heavy_t = -99.0          # last time something big hit her
var hit_from = Vector3.ZERO
const SOFT_KINDS = ["supplytruck", "ammotruck", "truck", "ambulance", "radar", "jammer", "jeep", "bridger"]

# stuck (track off, wheels shot) or badly holed, and still being hit by something heavy: the crew don't
# sit there waiting for the next one, they get out and run for cover away from whoever's firing
func _bail_check() -> void:
	if bailed or dead or burning or spec.get("static", false) or spec.get("air", false) or spec.get("boat", false) or has_meta("fleet"):
		return
	if G.sim_time - heavy_t > 4.0:
		return
	var stuck = tracks_broken or tyres >= 3 or (absf(speed) < 0.4 and fix_by != null)
	var wrecked = hp < spec["hp"] * 0.25
	if not (stuck or wrecked):
		return
	if not (spec["tracked"] or kind in ["armoredcar", "halftrack", "jeep", "truck", "technical", "supplytruck", "ammotruck", "ambulance", "radar", "jammer"]):
		return
	bailed = true
	Tactics.events["bail"] += 1
	_note_crew()
	var threat: Vector3 = hit_from
	for i in range(seats.size()):
		var s = seats[i]
		if s == null or not is_instance_valid(s) or s.is_player:
			continue
		s.dismount(false)
		s.no_board_t = G.sim_time + 60.0
		var away = G.flat(s.pos - threat)
		if away.length_squared() < 0.01:
			away = -forward()
		var guy = s
		(func():
			if not is_instance_valid(guy) or guy.state != "alive":
				return
			guy.threat = threat
			guy.has_threat = true
			var cp = AI.find_cover(guy, threat, "hold")
			if cp != null and G.dist2d(cp.p, guy.pos) < 30.0:
				AI.take_cover(guy, cp)
			else:
				AI.go_to(guy, guy.pos + away.normalized() * 16.0, 5.8)
			guy.task = "flee"
			guy.flee_t = 6.0).call_deferred()
		s.decide_t = 5.0
		G.fx.callout(s, ["We're hit, bail out!", "Out, out, she's done!", "Get clear of her!"])
	if team == 0:
		G.ui.radio(0, "%s crew bailing out!" % spec["name"])

func _burn_tick(dt: float) -> void:
	hp -= 8.0 * dt
	# most fires burn themselves out (or the crew beats them out) unless she's already badly hurt
	if burn_t > get_meta("burn_len", 0.0) and hp > spec["hp"] * 0.2:
		if not has_meta("burn_len"):
			set_meta("burn_len", randf_range(14.0, 28.0))
		else:
			burning = false
			burn_t = 0.0
			remove_meta("burn_len")
			G.ui.radio(team, "%s: the fire's out" % spec["name"])
			return
	burn_fx -= dt
	if burn_fx <= 0.0:
		burn_fx = 0.15
		# flames licking up from where the engine is (not one big ball of light over the bonnet), and
		# black smoke rolling off them
		var fwd = forward()
		var at: Vector3 = pos + fwd * spec["len"] * 0.28 + Vector3(randf_range(-0.45, 0.45), (center().y - pos.y) + 0.45 + randf_range(-0.1, 0.15), randf_range(-0.45, 0.45))
		G.fx.flame_puff(at, Vector3(randf_range(-0.3, 0.3), 2.4, randf_range(-0.3, 0.3)), 0.55)
		burn_smoke -= 1
		if burn_smoke <= 0:
			burn_smoke = 4
			G.fx._one_shot_smoke(at + Vector3(0, 0.7, 0), Color(0.1, 0.095, 0.09, 0.55), 2, 2.6, 0.7, 2.4, false)
	burn_t += dt
	if not bailed and (hp < spec["hp"] * 0.4 or (spec["tracked"] and burn_t > 3.0)):
		bailed = true
		if kind in Speech.TANKS:
			G.audio.speech.crew(self, "K|bail", "K|bail2", true)
		_note_crew()
		for i in range(seats.size()):
			var s = seats[i]
			if s != null and is_instance_valid(s):
				s.dismount(false)
				s.hp = minf(s.hp, 70.0)
				s.no_board_t = G.sim_time + 90.0
				if not s.is_player:
					if randf() < 0.3:
						s.ignite(null)
					# get clear of her before she goes up, then carry on as infantry
					var away = G.flat(s.pos - pos)
					if away.length_squared() < 0.01:
						away = Vector3(1, 0, 0)
					var dest = s.pos + away.normalized() * 14.0 - forward() * 4.0
					(func(): if is_instance_valid(s) and s.state == "alive": AI.go_to(s, dest, 5.6)).call_deferred()
					s.decide_t = 4.0
					G.fx.callout(s, ["Bail out! Bail out!", "She's gonna blow!", "Get out, get out!"])
	if hp <= 0.0:
		destroy(null)

func _flat_tyre(lp: Vector3) -> void:
	var best = null
	var bd = 1e9
	for w in wheels:
		if not is_instance_valid(w) or w.has_meta("flat"):
			continue
		var d = (w.position - lp).length()
		if d < bd:
			bd = d
			best = w
	if best != null:
		best.set_meta("flat", true)
		best.position.y -= 0.13       # sitting on the rim

func _fix_tyres() -> void:
	tyres = 0
	for w in wheels:
		if is_instance_valid(w) and w.has_meta("flat"):
			w.remove_meta("flat")
			w.position.y += 0.13

# a thrown track or a flat: a crewman climbs out (under fire if need be) and fixes it, then gets back in
func _self_repair() -> void:
	if dead or not (tracks_broken or tyres > 0 or (hp < spec["hp"] * 0.4 and not burning)) or spec.get("air", false) or spec.get("static", false):
		return
	# lorries and other soft vehicles drive on with a holed body or one flat: the driver is the only
	# crewman, and him getting out stops the whole run; only two or more flats are worth a wheel change
	if kind in SOFT_KINDS and not tracks_broken and tyres < 2:
		return
	if fix_by != null and is_instance_valid(fix_by) and fix_by.state == "alive" and fix_by.task == "fixwheel":
		return
	fix_by = null
	# (not again straight after a repair was given up under fire: a jeep's driver was sent out, came under
	# fire, gave up, climbed back in and was sent out again three seconds later, over and over, so the jeep
	# sat with nobody at the wheel for two minutes)
	if G.sim_time < float(get_meta("fix_cd", 0.0)):
		return
	if G.sim_time - get_meta("broke_t", G.sim_time) < 0.0:
		return
	if not has_meta("broke_t"):
		set_meta("broke_t", G.sim_time + (16.0 if has_meta("fleet") else 3.0))
		return
	if has_meta("fleet"):
		# (the fleet's driver stays in his cab: the wheel is changed where it stands after a wait)
		remove_meta("broke_t")
		_fix_tyres()
		tracks_broken = false
		return
	var pick = null
	for i in range(seats.size() - 1, -1, -1):
		var c = seats[i]
		if c != null and is_instance_valid(c) and not c.is_player and c.state == "riding" and not spec["seats"][i].get("rider", false):
			pick = c
			break
	if pick == null:
		return
	remove_meta("broke_t")
	if ClassAI.threatened(pick):
		set_meta("fix_cd", G.sim_time + 20.0)     # nobody gets out to change a wheel with the enemy on him
		return
	# Two tries in a minute and a half, then it drives on as it is for a minute. (The next stuck jeep in
	# the test battles, at 37% with a flat, had nobody at the wheel at any of its last eight one-second
	# looks: the driver kept being sent out to it and coming back in, without the repair ever finishing.)
	var tries: Array = get_meta("fix_tries", []).filter(func(tt): return G.sim_time - tt < 90.0)
	if tries.size() >= 2:
		set_meta("fix_tries", [])
		set_meta("fix_cd", G.sim_time + 60.0)
		return
	tries.append(G.sim_time)
	set_meta("fix_tries", tries)
	pick.dismount(false)
	pick.task = "fixwheel"
	pick.board_target = self
	pick.build_t = 0.0
	fix_by = pick
	G.fx.callout(pick, G.pick(["I'll fix the track, cover me!", "Getting out to fix it!", "Cover me, I'm on the wheel!"]) if spec["tracked"] else G.pick(["Changing the tyre, cover me!", "Flat! I'll fix it!"]))

# infantry riding on the deck jump off as soon as there's shooting
func _riders_tick() -> void:
	var any = false
	for i in range(seats.size()):
		if seats[i] != null and spec["seats"][i].get("rider", false):
			any = true
	if not any:
		return
	# riders hang on through scattered fire and only jump down when it gets close: the tank stops for
	# a while, takes a heavy hit, is badly hurt, or someone on the deck sees the enemy close by
	stop_t = stop_t + G.DT if absf(speed) < 0.4 else 0.0
	var contact = G.sim_time - heavy_t < 3.0 or stop_t > 5.0 or hp < spec["hp"] * 0.5
	if not contact:
		for c in seats:
			if c != null and is_instance_valid(c) and c.vis_t != null and is_instance_valid(c.vis_t) and G.dist2d(c.vis_t.pos, pos) < 30.0:
				contact = true
				break
	if not contact:
		return
	for i in range(seats.size()):
		var r = seats[i]
		if r != null and is_instance_valid(r) and spec["seats"][i].get("rider", false) and not r.is_player:
			r.dismount(false)
			r.no_board_t = G.sim_time + 30.0
			r.decide_t = 0.0
	if randf() < 0.7 and driver() != null:
		G.fx.callout(driver(), ["Riders off! Contact!", "Everybody off the deck!", "Dismount, dismount!"])

# headlights at night while driving out of contact; dark again as soon as there's shooting about
func _lights_tick() -> void:
	if kind == "searchlight":
		return          # (its own beam: see _searchlight)
	var want = G.main.is_night() and not dead and driver() != null and not spec.get("air", false) and not spec.get("static", false) \
		and not spec.get("boat", false) and G.sim_time - hit_t > 25.0
	if has_meta("force_light"):
		want = true
	if want:
		for c in seats:
			if c != null and is_instance_valid(c) and c.vis_t != null:
				want = false
				break
	if want == lights_on:
		return
	lights_on = want
	if want and lamps == null:
		lamps = VehExt.headlamps(self)
	if lamps != null:
		lamps.visible = want

func repair(amount: float) -> void:
	hp = minf(spec["hp"], hp + amount)
	_clear_damage_smoke()
	if hp > spec["hp"] * 0.5:
		burning = false
		tracks_broken = false
		bailed = false

# repaired well enough: the smoke stops
func _clear_damage_smoke() -> void:
	if hp >= spec["hp"] * 0.7 and has_meta("dmg_smoke"):
		var d = get_meta("dmg_smoke")
		if is_instance_valid(d):
			d.queue_free()
		remove_meta("dmg_smoke")
	if hp >= spec["hp"] * 0.45 and smoke_node is Node and is_instance_valid(smoke_node) and not dead:
		smoke_node.queue_free()
		smoke_node = null

# ---------------------------------------------------------------- aircraft
func _air_step(dt: float) -> void:
	if spec.get("plane", false):
		VehExt.plane_step(self, dt)
		return
	if rotor != null:
		rotor.rotation.y += dt * (18.0 if not dead else 4.0)
		if has_meta("tail_rotor"):
			get_meta("tail_rotor").rotation.x += dt * (40.0 if not dead else 6.0)
	var gy = _ground(pos.x, pos.z)
	if dead:
		# going down
		alt = maxf(0.0, alt - 11.0 * dt)
		yaw += 2.5 * dt
		pos += air_vel * dt
		air_vel *= 0.98
		pos.y = gy + alt
		global_transform = Transform3D(Basis.from_euler(Vector3(0.3, yaw, 0.4)), pos)
		body.global_transform = global_transform
		if alt <= 0.0 and air_vel.length() > 0.1:
			G.fx.explosion(pos + Vector3(0, 1, 0), 1.6)
			G.audio.boom(pos)
			air_vel = Vector3.ZERO
		return
	var fwd = 0.0
	var turn = 0.0
	var climb = 0.0
	var d = driver()
	if d != null and is_instance_valid(d) and d.state == "riding":
		if d.is_player:
			fwd = player_inputs["thr"]
			turn = player_inputs["steer"]
			climb = player_inputs.get("climb", 0.0)
		else:
			var r = _ai_fly(dt)
			fwd = r[0]
			turn = r[1]
			climb = r[2]
	else:
		climb = -0.6     # nobody flying it: settle to the ground
	yaw += turn * spec["turn"] * dt
	var f = forward()
	var want_v = f * fwd * (spec["speed"] if fwd >= 0.0 else spec["rev"])
	air_vel = air_vel.move_toward(want_v, spec["accel"] * dt)
	var np = pos + air_vel * dt
	var b = G.world.bounds
	if mission == null and life_t < 0.0:
		np.x = clampf(np.x, b.position.x - 60.0, b.end.x + 60.0)
		np.z = clampf(np.z, b.position.y - 60.0, b.end.y + 60.0)
	alt = clampf(alt + climb * 8.0 * dt, 0.0, 90.0)
	# don't fly through the scenery: keep the whole airframe (rotor included) above anything nearby
	var floor_y = gy
	for c in G.world.cols_in_rect(np.x - 6.5, np.z - 6.5, np.x + 6.5, np.z + 6.5):
		if c.alive:
			floor_y = maxf(floor_y, c.hi.y + 0.4)
	if floor_y > gy + 0.5:
		if gy + alt < floor_y:
			# something tall ahead: stop and climb over it rather than sliding through
			np = Vector3(pos.x, np.y, pos.z)
			air_vel *= 0.5
			alt = minf(alt + 12.0 * dt, 90.0)
	pos = Vector3(np.x, gy + alt, np.z)
	var lv = global_transform.basis.inverse() * air_vel
	pitch = lerpf(pitch, clampf(lv.z * 0.012, -0.3, 0.3), dt * 3.0)
	roll = lerpf(roll, clampf(-turn * 0.25, -0.35, 0.35), dt * 3.0)
	global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), pos)
	body.global_transform = global_transform
	if turret != null:
		_weapons(dt)
	if kind == "gunship":
		_gunship_rockets(dt)
	_crew_tick(dt)
	engine_t -= dt
	if engine_t <= 0.0:
		engine_t = 0.25
		G.audio.air_engine(get_instance_id(), pos, "heli")
	if life_t > 0.0:
		life_t -= dt
		if life_t <= 0.0 and mission == null:
			mission = {"type": "leave", "exit": Reinforce.entry_point(team) + Vector3(0, 0, 0) * 1.0, "stage": 3, "wait": 0.0, "drop": pos}
			if kind == "gunship":
				G.audio.speech.pilot(team, "ship#1")

# an open, flat patch for a helicopter to set down on, near the wanted spot
static func find_lz(want: Vector3) -> Vector3:
	var W = G.world
	for k in range(30):
		var r = 0.0 if k == 0 else 4.0 + k * 1.6
		var a = k * 2.4
		var p = want + Vector3(cos(a), 0, sin(a)) * r
		if p.x < W.bounds.position.x + 12.0 or p.x > W.bounds.end.x - 12.0 or p.z < W.bounds.position.y + 12.0 or p.z > W.bounds.end.y - 12.0:
			continue
		var g0 = W.ground_y(p.x, p.z)
		var clear = not W.in_water(p.x, p.z)
		if clear:
			for c in W.cols_in_rect(p.x - 8.0, p.z - 8.0, p.x + 8.0, p.z + 8.0):
				if c.alive and c.hi.y > g0 + 0.4:
					clear = false
					break
		if clear:
			for v in G.vehicles:
				if not v.dead and G.dist2d(v.pos, p) < 9.0 and not v.spec.get("air", false):
					clear = false
					break
		if clear and absf(W.ground_y(p.x + 5.0, p.z) - g0) < 1.2 and absf(W.ground_y(p.x, p.z + 5.0) - g0) < 1.2:
			return Vector3(p.x, g0, p.z)
	return want

func landed() -> bool:
	return spec.get("air", false) and alt < 1.0 and air_vel.length() < 1.0

# AI pilots: transports deliver troops; gunships circle over the enemy
func _ai_fly(dt: float) -> Array:
	var target: Vector3
	var want_alt = 38.0
	if mission != null:
		var m = mission
		if m["stage"] == 0:
			if not m.get("lz_ok", false):
				m["drop"] = find_lz(m["drop"])
				m["lz_ok"] = true
			target = m["drop"]
			var dd = G.dist2d(pos, target)
			# come in high, slow to a hover over the landing zone, then straight down
			if dd < 7.0:
				want_alt = 0.0
			elif dd < 40.0:
				want_alt = 14.0
			if dd < 7.0 and alt < 1.2:
				m["stage"] = 1
				m["wait"] = 3.0
				for i in range(1, seats.size()):
					var s = seats[i]
					if s != null and is_instance_valid(s):
						s.dismount(false)
				if driver() != null:
					G.fx.callout(driver(), ["Go, go! Out!", "LZ is hot, move!", "Everybody off!"])
				return [0.0, 0.0, -1.0]
		elif m["stage"] == 1:
			m["wait"] -= dt
			if m["wait"] <= 0.0:
				m["stage"] = 2
			return [0.0, 0.0, -1.0]
		else:
			target = m["exit"]
			if alt < 16.0:
				return [0.0, 0.0, 1.0]       # lift off before moving away
			if G.dist2d(pos, target) < 30.0:
				var dr = driver()
				remove()
				if dr != null and is_instance_valid(dr):
					G.soldiers.erase(dr)
					dr.queue_free()
				return [0.0, 0.0, 0.0]
	else:
		# gunship: orbit what the team knows about the enemy, otherwise the objective
		var c = Commander._enemy_center(team)
		if c == null:
			c = G.world.capture
		orbit_a += dt * 0.25
		target = c + Vector3(cos(orbit_a), 0, sin(orbit_a)) * 55.0
		want_alt = 42.0
		if hp < spec["hp"] * 0.35:
			target = G.world.spawn[team]
			want_alt = 20.0
	var to = G.flat(target - pos)
	var ang = wrapf(atan2(to.x, to.z) - yaw, -PI, PI)
	var fwd = clampf(to.length() / 30.0, 0.0, 1.0) * (1.0 if absf(ang) < 1.2 else 0.3)
	if mission != null and mission["stage"] == 0 and to.length() < 40.0:
		fwd = clampf(to.length() / 22.0, 0.0, 0.6)
		if to.length() < 7.0:
			fwd = 0.0
			air_vel = air_vel.move_toward(Vector3.ZERO, 6.0 * dt)
	var climb = clampf((want_alt - alt) / 6.0, -1.0, 1.0)
	return [fwd, clampf(ang * 1.5, -1.0, 1.0), climb]

var rocket_cd = 4.0

func _gunship_rockets(dt: float) -> void:
	rocket_cd -= dt
	if rocket_cd > 0.0 or G.ceasefire:
		return
	var p = null
	var d = driver()
	if d != null and is_instance_valid(d) and d.is_player:
		if Input.is_key_pressed(KEY_SHIFT) and player_inputs["fire"]:
			p = player_inputs["aim"]
	else:
		p = ClassAI.artillery_target(team, pos, 25.0)
	if p == null:
		return
	rocket_cd = 6.0 if (d == null or not d.is_player) else 1.2
	var shooter = d if d != null and is_instance_valid(d) else gunner()
	if shooter == null:
		return
	# (none along the line or near where they'll land: a gunship's rocket killed one of our own 1 m from
	# where it burst, 139 m out - the target was picked with nobody near it, but the line to it wasn't looked at)
	if not shooter.is_player:
		var o0: Vector3 = global_transform * Vector3(0, 1.15, 1.5)
		if AI.friendly_in_line(shooter, o0, (p - o0).normalized(), o0.distance_to(p), 12.0) != null:
			rocket_cd = 2.0
			return
	for side in [-1.0, 1.0]:
		var o = global_transform * Vector3(side * 1.3, 1.15, 1.5)
		Combat.launch_rocket(shooter, o, Combat.spread_dir((p - o).normalized(), 0.03), self, p)
